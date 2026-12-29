class_name Descent
extends Node3D
## Runs a match on the floors below, in which all of you are on the same side. An elevator takes
## you from one floor to the next. Each one is dark and full of monsters, and takes the elevator
## its power. Once somebody brings it back, the floor falls away behind you, and all of you have to
## run. At the bottom waits the biggest of all, or so it seems.
##
## In an online match the host decides what happens to the elevator, to the errand and to the
## monsters. Every game builds the same floors by itself, because all that it takes is a few
## numbers. What the others hear is a Word whenever the host turns to something else, and what
## happens on a floor.

enum Phase { OFF, RIDE, HUNT, CLEAR, OVER }

signal turned(to: Phase)
## All of the next floor is there, with everybody who lives on it.
signal furnished
## A monster is gone, and perhaps somebody did it, or there is no hit.
signal slain(who: Monster, hit: Hit)
## The lair of a floor is there, before anybody has moved in.
signal dug(lair: Lair)
## All of you are down, or the biggest of them is.
signal ended(is_won: bool)

const PLACE := "res://scenes/arena/depths.tscn"
## Seconds from one floor to the next, and to the first one.
const RIDE := 7.0
const FIRST_RIDE := 5.0
## After a run the elevator hangs there for so many seconds first, while all that is left falls.
const HOLDS_STILL := 2.6
## So many seconds after the gate has opened the elevator goes dark.
const GOES_DARK := 1.6
## Everybody has to be on board for that long.
const WAITS := 0.8
## Nobody could help any more for that long.
const GIVES_UP := 1.5
## Everybody starts with so many boxes of shots for each gun, besides what is in it.
const BOXES := 2
## On the way down everybody gets back to this share of their health, if they had less.
const RESTED := 0.5
## How often somebody can go down on one floor and still find more for it on the next.
const MOST_HELP := 2
## One part of the next floor comes in so many ticks.
const BUILDS := 2
## Seconds for which the lamps are out when some more of them come, and how weak the light that
## you carry is then. In a dark elevator it goes out, and it does that quickly, per second.
const DARK := 1.3
const WEAK := 0.25
const QUICKLY := 9.0
## When something is suddenly not there any more, all light goes out for so many seconds.
const BLINK := 0.3
## While something looks at you, so much of the light that you carry is gone.
const LOOKED_AT := 0.7


## How far a run has come, for the other games.
class Word:
	var seed_number := 0
	var number := 0
	var people := 1
	var help := 0
	var phase := Phase.OFF
	var is_won := false
	var time := 0.0
	## So many rooms of the way out are gone.
	var fallen := 0


var phase := Phase.OFF
## Which floor it is, counted down from the top.
var number := 0
var seed_number := 0
var people := 1
## How much more than usual there is to find on this floor, because things went badly on the last.
var help := 0
var is_won := false
## Seconds since the first ride began, until it is over.
var time := 0.0
var plan: FloorPlan
## The rooms of this floor that any of you have been in.
var seen: Dictionary[RoomPlan, bool] = {}
var built: BuiltFloor
var ways: Ways
var errand: Errand
var lair: Lair
var collapse: Collapse
var awakening: Awakening
var elevator: Elevator
var rescue := Rescue.new()
var hush := Hush.new()
var murk := Murk.new()
## Tells the time in the pictures that come from the host.
var their_clock := Callable()

var _decides := false
## By the ids of those who carry them, because somebody may leave.
var _torches: Dictionary[int, Torch] = {}
## Seconds for which nothing has kept you here any more.
var _ready_for := 0.0
var _hopeless_for := 0.0
var _dark_left := 0.0
var _blink_left := 0.0
## Seconds since the last thing was done on this floor.
var _alarm_for := 0.0
## How often somebody went down on this floor.
var _downs := 0
## Monsters that are gone from this floor, boxes that are empty and lamps that are broken, by their numbers.
var _gone: Dictionary[int, bool] = {}
var _taken := PackedInt32Array()
var _broken := PackedInt32Array()
## What the host is up to by now, while the ride here is not over yet: whether everybody is on
## their way back already, how much of the floor is gone, and what there is left to do.
var _host_phase := Phase.OFF
var _host_fallen := 0
var _host_errand: Errand.News


func _ready() -> void:
	add_child(rescue)
	add_child(hush)
	add_child(murk)
	rescue.went_down.connect(func(who: Fighter) -> void:
		_downs += 1
		Effects.sound(self, rescue.place_of(who), preload("res://audio/went_down.wav")))
	rescue.got_up.connect(func(who: Fighter, _helper: Fighter) -> void:
		Effects.sound(self, who.position, preload("res://audio/got_up.wav")))


func is_on() -> bool:
	return phase != Phase.OFF


## A new run, from the top. Only one game decides, and the others hear of it.
func begin(is_descent: bool, decides: bool) -> void:
	_leave_floor()
	rescue.stop()
	_decides = decides
	_downs = 0
	number = 0
	time = 0.0
	is_won = false
	elevator = Nearby.all(Elevator.GROUP, self).front() if is_descent else null
	if elevator == null:
		_turn_to(Phase.OFF)
		_put_torches_away()
		hush.stop()
		murk.stop()
		return
	if not elevator.jolted.is_connected(_on_jolted):
		elevator.jolted.connect(_on_jolted)
	hush.begin()
	murk.begin()
	for who in everybody():
		if who.decides_hits():
			who.ration(BOXES)
	if decides:
		seed_number = randi() & 0xffffff
		go_down_to(1, everybody().size())
	else:
		_turn_to(Phase.RIDE)


## Nothing goes on until the next run.
func stop() -> void:
	if phase not in [Phase.OFF, Phase.OVER]:
		_turn_to(Phase.OVER)


## What the middle of the screen says while somebody is down.
func what_comes(who: Fighter) -> String:
	if phase == Phase.OVER or rescue.is_hopeless(everybody()):
		return "Nobody is left to help you"
	if rescue.is_strong(who, everybody()):
		return "You get up in %.1f" % ((1.0 - rescue.progress_of(who)) * Rescue.ALONE)
	if rescue.helper_of(who):
		return "Up in %.1f" % ((1.0 - rescue.progress_of(who)) * Rescue.SECONDS)
	return "Somebody has to stand next to you"


## What there is to do right now, for the top of the screen.
func what_to_do() -> String:
	match phase:
		Phase.HUNT:
			return "The Giant" if plan.is_bottom() else errand.what_to_do()
		Phase.CLEAR:
			return "" if plan.is_bottom() else "Run to the elevator"
	return ""


## The same in more words, for whoever has just got there.
func orders() -> String:
	return "Kill the Giant" if plan.is_bottom() else errand.orders()


func is_run() -> bool:
	return phase == Phase.CLEAR and not plan.is_bottom()


## The main switch is all that is left to do.
func is_down_to_switch() -> bool:
	return phase == Phase.HUNT and not plan.is_bottom() and errand.is_down_to_switch()


## Null if there is none on this floor.
func giant() -> Giant:
	for one: Monster in lair.monsters.values() if lair and plan.is_bottom() else []:
		if one is Giant:
			return one
	return null


func everybody() -> Array[Fighter]:
	var found: Array[Fighter] = []
	found.assign(Nearby.all(Fighter.GROUP, self))
	return found


func _turn_to(next: Phase) -> void:
	phase = next
	_ready_for = 0.0
	_hopeless_for = 0.0
	turned.emit(phase)


func _physics_process(delta: float) -> void:
	if not is_on():
		return
	_hand_out_torches()
	_shine(delta)
	rescue.step(everybody(), delta)
	match phase:
		Phase.RIDE:
			_go_on_with_ride()
		Phase.HUNT when plan.is_bottom():
			if _decides and lair.left() == 0:
				_find_it_clear()
		Phase.HUNT:
			_run_errand(delta)
		Phase.CLEAR:
			if not plan.is_bottom():
				collapse.step(_living(), delta)
				_pull_out_whoever_is_down()
			_wait_for_everybody(delta)
	if phase in [Phase.HUNT, Phase.CLEAR]:
		time += delta
		built.doorman.step(everybody(), lair.monsters.values(), delta)
		_look_around()
		_look_for_hope(delta)


# --- From floor to floor --------------------------------------------------


func _run_errand(delta: float) -> void:
	if elevator.has_power and lair.time > GOES_DARK:
		elevator.lose_power()
		hush.hold_breath()
	errand.step(_living(), delta)
	if _decides and errand.is_done():
		_find_it_clear()


## Whoever is down where the floor cracks lies in the next room instead, so a friend can get there.
func _pull_out_whoever_is_down() -> void:
	for who in everybody():
		if who.down and collapse.is_lost(rescue.place_of(who)):
			rescue.hear_place(who, collapse.place_left(who.seat))


## Everybody who can stand has to be on board. Once nothing is left of the floor, there is nobody
## to wait for.
func _wait_for_everybody(delta: float) -> void:
	var is_ready := plan.is_bottom() or collapse.is_over() and _living() or _is_everybody_on_board()
	_ready_for = _ready_for + delta if is_ready else 0.0
	if _decides and _ready_for >= (Awakening.ENDS if plan.is_bottom() else WAITS):
		_leave()


func _leave() -> void:
	if plan.is_bottom():
		_finish(true)
	else:
		go_down_to(number + 1, everybody().size())


## The gate shuts, and the next floor is on its way.
func go_down_to(next: int, how_many: int) -> void:
	var waits := HOLDS_STILL if is_run() else 0.0
	number = next
	people = how_many
	if _decides:
		help = mini(_downs, MOST_HELP)
	_downs = 0
	_gone = {}
	_taken.clear()
	_broken.clear()
	_host_phase = Phase.RIDE
	_host_fallen = 0
	_host_errand = null
	seen.clear()
	if lair:
		lair.shut_out()
		collapse.let_go()
	plan = FloorPlan.of(seed_number, number, people, Lair.CROWD[Lair.level_of(everybody()[0].rules)], help)
	elevator.call_back(false)
	elevator.show_floor(number)
	elevator.ride(FIRST_RIDE if number == 1 else RIDE, Elevator.ride_to(number, seed_number), waits)
	rescue.begin_floor()
	for who in everybody():
		if who.decides_hits():
			_take_along(who)
	_turn_to(Phase.RIDE)


## Nobody stays behind, whether they can stand or not.
func _take_along(who: Fighter) -> void:
	if who.down:
		who.yaw = who.spawn.global_rotation.y
		who.pitch = 0.0
		who.get_up(who.spawn.global_position, RESTED)
	elif not Elevator.holds(who.position):
		who.put_at(who.spawn.global_position)
	who.heal(maxf(who.most_health() * RESTED - who.health, 0.0))


## While nobody can see it, the old floor goes and the next one comes, one part at a time: its
## rooms, the ways through them, what there is to do, and then whoever lives there.
func _go_on_with_ride() -> void:
	if elevator.is_covered() and not _is_right_floor():
		_change_floor()
	elif _is_right_floor() and not _is_furnished() and Engine.get_physics_frames() % BUILDS == 0:
		_build_next()
	if not elevator.is_riding() and number > 0:
		if not _is_right_floor():
			_change_floor()
		while not _is_furnished():
			_build_next()
		lair.open()
		_turn_to(Phase.HUNT)
		if _host_errand:
			errand.hear(_host_errand, true)
		if _host_phase == Phase.CLEAR:
			_find_it_clear(_host_fallen)


## The Giant is dead, or somebody has thrown the main switch. Then the floor begins to fall away,
## and that may have gone on for a while.
func _find_it_clear(already_fallen := 0) -> void:
	if plan.is_bottom():
		murk.lifts = true
		awakening = Awakening.new(plan.middle_of_hall(), FloorPlan.HALL_HEIGHT, murk)
		built.add_child(awakening)
	else:
		elevator.start_up()
		lair.rouse()
		collapse.begin(already_fallen)
	_turn_to(Phase.CLEAR)


func _is_right_floor() -> bool:
	return built != null and built.plan == plan


func _is_furnished() -> bool:
	return built.is_finished() and ways.is_finished() and errand.is_finished() and lair.is_finished()


func _change_floor() -> void:
	_leave_floor()
	built = BuiltFloor.new(plan)
	add_child(built)
	murk.built = built
	hush.built = built
	ways = Ways.new(plan)
	errand = Errand.new(plan, ways, _decides)
	errand.heard.connect(func(at: Vector3, how_far: float) -> void: lair.hear(at, how_far))
	errand.stepped.connect(_on_stepped)
	built.add_child(errand)
	lair = Lair.new(plan, ways)
	lair.doorman = built.doorman
	lair.built = built
	lair.harm = Lair.HARM[Lair.level_of(everybody()[0].rules)]
	lair.decides = _decides
	lair.their_clock = their_clock
	lair.gone = _gone
	lair.lost.connect(slain.emit)
	lair.sprung.connect(go_dark)
	lair.blinked.connect(func() -> void: _blink_left = BLINK)
	lair.refilled.connect(built.refill)
	built.add_child(lair)
	hush.lair = lair
	collapse = Collapse.new(built, ways, errand, lair)
	collapse.decides = _decides
	collapse.hurries = Collapse.HURRIES[Lair.level_of(everybody()[0].rules)]
	collapse.fell.connect(func(room: RoomPlan) -> void: seen.erase(room))
	built.add_child(collapse)
	dug.emit(lair)


func _build_next() -> void:
	if not built.is_finished():
		built.build_next()
	elif not ways.is_finished():
		ways.build_next()
	elif not errand.is_finished():
		errand.build_next()
	else:
		lair.build_next()
	if _is_furnished():
		for i in _taken:
			built.supplies[i].go_away(INF)
		built.break_lamps(_broken)
		if not plan.is_bottom():
			collapse.prepare()
		Effects.look_over(built, plan.box())
		furnished.emit()


func _leave_floor() -> void:
	if built:
		built.free()
		built = null
		errand = null
		lair = null
		collapse = null
		awakening = null
		murk.built = null
		hush.built = null
		hush.lair = null


func _look_around() -> void:
	for who in everybody():
		var room := plan.room_at(who.position)
		if room and not plan.is_gone(room):
			seen[room] = true


## Something else is done, and not for the first time. That brings some light back, and some more
## monsters. With the main switch it is over, and all of you have to run.
func _on_stepped(how_many: int) -> void:
	if not errand.is_done():
		lair.send(how_many)


func _living() -> Array[Fighter]:
	return everybody().filter(func(who: Fighter) -> bool: return not who.down)


func _is_everybody_on_board() -> bool:
	var living := _living()
	return living and living.all(func(who: Fighter) -> bool: return Elevator.holds(who.position))


## Once nobody is left who could help anybody, it is over.
func _look_for_hope(delta: float) -> void:
	_hopeless_for = _hopeless_for + delta if rescue.is_hopeless(everybody()) else 0.0
	if _decides and _hopeless_for >= GIVES_UP:
		_finish(false)


func _finish(won: bool) -> void:
	is_won = won
	_turn_to(Phase.OVER)
	ended.emit(won)


# --- Between games --------------------------------------------------------


func word() -> Word:
	var said := Word.new()
	said.seed_number = seed_number
	said.number = number
	said.people = people
	said.help = help
	said.phase = phase
	said.is_won = is_won
	said.time = time
	said.fallen = collapse.fallen if collapse else 0
	return said


## Monsters that are gone, boxes that are empty and lamps that are broken, for somebody who comes later.
func what_is_gone() -> Array[PackedInt32Array]:
	var empty := PackedInt32Array()
	for i in built.supplies.size() if built else 0:
		if not built.supplies[i].is_there():
			empty.append(i)
	return [PackedInt32Array(_gone.keys()), empty, built.broken_lamps() if built else PackedInt32Array()]


## The host's game has turned to something else, or it tells a newcomer how things are.
func hear(said: Word) -> void:
	if not is_on() or _decides:
		return
	time = said.time
	if said.number != number or said.phase == Phase.RIDE:
		seed_number = said.seed_number
		help = said.help
		go_down_to(said.number, said.people)
	_host_phase = said.phase
	_host_fallen = said.fallen
	if said.phase == Phase.OVER:
		is_won = said.is_won
		_turn_to(Phase.OVER)
	elif said.phase == Phase.CLEAR and phase == Phase.HUNT:
		_find_it_clear(said.fallen)


## The next room cracks or falls in the host's game.
func hear_of_rift(cracked: int, fallen: int) -> void:
	_host_fallen = maxi(_host_fallen, fallen)
	if is_run():
		collapse.hear(cracked, fallen)


## Something has become of what there is to do. On the way there, it has to wait.
func hear_errand(news: Errand.News) -> void:
	if phase in [Phase.HUNT, Phase.CLEAR]:
		errand.hear(news)
	else:
		_host_errand = news


func hear_what_is_gone(monsters: PackedInt32Array, boxes: PackedInt32Array, lamps: PackedInt32Array) -> void:
	for id in monsters:
		_gone[id] = true
	_taken = boxes
	_broken = lamps


## A monster fell in the host's game, perhaps behind the elevator that has just left. The hit is null
## if nobody did it.
func hear_of_end(floor_number: int, id: int, hit: Hit) -> void:
	var one: Monster = lair.monsters.get(id) if lair and lair.plan.number == floor_number else null
	if one and not one.down:
		one.die(hit)
	if floor_number == number:
		_gone[id] = true


## Somebody in another game has hit a monster.
func hear_of_wound(id: int, hit: Hit) -> void:
	if _decides and lair and lair.monsters.has(id):
		lair.monsters[id].take(hit)


# --- Light ----------------------------------------------------------------


func go_dark() -> void:
	_dark_left = DARK
	hush.hold_breath()
	Effects.sound(self, Vector3.UP * 2.0, preload("res://audio/lights_out.wav"), 2.0)


## All lamps go out for a moment, and even the light that you carry gets weak.
func _shine(delta: float) -> void:
	_dark_left -= delta
	_blink_left -= delta
	var power := 0.0 if _dark_left > 0.0 or _blink_left > 0.0 else 1.0
	var stalker := lair.stalker() if lair else null
	_alarm_for = _alarm_for + delta if phase == Phase.CLEAR and not plan.is_bottom() else 0.0
	if built:
		built.shine(power, errand, _alarm_for)
		built.cabin_light = elevator.light()
	var beneath := lair.beneath if lair else null
	for room in built.lamps if stalker else []:
		built.lamps[room].power *= stalker.light_left(room.middle)
	for room in built.lamps if beneath else []:
		built.lamps[room].power *= beneath.light_left(room.middle)
	for room in built.lamps if awakening else []:
		built.lamps[room].power *= awakening.light_left()
	if awakening and awakening.light_left() == 0.0:
		hush.hold_breath()
	for torch: Torch in _torches.values():
		torch.spared = 0.0 if _blink_left > 0.0 else 1.0
		if stalker and is_instance_valid(torch.who):
			torch.spared *= stalker.light_left(torch.who.position)
		if beneath and is_instance_valid(torch.who):
			torch.spared *= beneath.torch_left(torch.who.position)
		if awakening:
			torch.spared *= awakening.torch_left()
		if built and torch.who == hush.who:
			torch.spared *= 1.0 - LOOKED_AT * built.presence()
		if elevator.is_dark():
			torch.power = move_toward(torch.power, 0.0, delta * QUICKLY)
		else:
			torch.power = move_toward(torch.power, WEAK if _dark_left > 0.0 else 1.0, delta * 4.0)


func _on_jolted(strength: float) -> void:
	for who in everybody():
		if Elevator.holds(who.position):
			who.shaken.emit(strength)


func _hand_out_torches() -> void:
	for id: int in _torches.keys():
		if not is_instance_id_valid(id):
			_torches[id].queue_free()
			_torches.erase(id)
	for who in everybody():
		var id := who.get_instance_id()
		if not _torches.has(id):
			_torches[id] = Torch.new(who, who.own_camera())
			add_child(_torches[id])
			if who.own_camera():
				murk.torch = _torches[id]
				hush.who = who


func _put_torches_away() -> void:
	for torch: Torch in _torches.values():
		torch.queue_free()
	_torches.clear()
