extends SceneTree
## Lets real games fight each other over the real network of this PC, and compares what
## they saw. The other tests only use a pretend network. From the project folder:
##   godot --headless -s tests/real_games.gd
## That is two of them. With "-- 5" at the end it is five, all against all, in the amusement
## park, and each begins on the roller coaster.
## With "-- 2 abilities" they have those, too, with "-- 2 dodgeball" only bats and a rocket, with
## "-- 2 cards" everybody picks a card after each death, with "-- 2 sumo" they push each other
## off a ring, and with "-- 2 descent" they go down through the floors below together.
## It takes over a minute, because they have to run at the speed they have for people.

const Tests := preload("res://tests/run_tests.gd")
## What each game saw goes into one of these.
const RESULT := "user://real_game_%d.txt"
## Seconds. All games go by the same clock, because a busy PC may run one of them slower.
const FIGHT := 60.0
## Long enough for the last grenade to go off, and for whoever it hits to be back. With cards that
## takes longer, and whoever gets killed may leave one more grenade behind. In sumo somebody may
## stand on what is just about to break off.
const CALM := 7.0
const LONGER_CALM := {"cards": 13.0, "sumo": 10.0}
## Between them they carry everything.
const GUNS := [
	["Rifle", "Rocket launcher", "Grenade launcher"],
	["Shotgun", "Rail gun", "Plasma gun"],
	["Desert Eagle", "Revolver", "Shotgun"],
	["Rail gun", "Rocket launcher", "Rifle"],
	["Plasma gun", "Grenade launcher", "Desert Eagle"],
]
const BLADES := ["Baseball bat", "Katana", "Butterfly knife", "Karambit"]
const KEYS := ["gun_1", "gun_2", "gun_3", "knife"]
## What they can play instead of a match with guns, and where. They run straight at each other, so
## on the island in the void, some matches with cards ended without a single kill.
const OTHERS := {
	"abilities": [MatchRules.Mode.ABILITIES, MatchRules.Map.OCTAGON],
	"dodgeball": [MatchRules.Mode.DODGEBALL, MatchRules.Map.LAUNCH_SITE],
	"cards": [MatchRules.Mode.CARDS, MatchRules.Map.OCTAGON],
	"sumo": [MatchRules.Mode.SUMO, MatchRules.Map.SKY_PILLAR],
	"descent": [MatchRules.Mode.DESCENT, MatchRules.Map.FIGURE_EIGHT],
}
## Below, they would not get far in a minute. So something goes by below as soon as one of them is
## out of the elevator, and after so many seconds, the Stalker comes for them, both much sooner than
## they would by themselves. Then everything on the first floor is done, and they have to run. A while
## later the elevator goes right to the bottom.
const FOLLOWED := 10.0
const FIRST_FLOOR := 22.0
const TO_THE_BOTTOM := 45.0
## They shoot at monsters that are this close, in metres.
const IN_RANGE := 18.0
## Each goes through all of these, and starts with another pair. This many seconds later
## comes the next, with a new life.
const ABILITIES := [["Grapple", "Swap"], ["Cloak", "Barrier"], ["Shockwave", "Rewind"], ["Blink", "Overdrive"]]
const NEXT_PAIR := 15.0
## The first guest is the admin. Everybody gets a pair of keys that only exists for this
## test, and in the middle of the fight that guest opens the console and types this.
const KEY_FILE := "user://real_games.key"
const ORDERS := {10.0: "rail damage 45", 15.0: "run speed 10.5", 20.0: "reset rail", 25.0: "rocket damage 60"}
## So much health may somebody's wounds have closed by until another game hears of it.
const MENDED := 5.0
## A rocket that ends closer than this to the middle of somebody has got them, in metres.
const AT_THEM := 2.5
## Two games may show the ring of somebody who is down this far apart, in metres. It is much wider.
const SAME_RING := 0.5
const WANTED := {"rocket launcher": {"damage": 60.0}, "movement": {"run_speed": 10.5}}

## 0 is the host.
var _number := 0
## One of those above, or nothing.
var _kind := ""
## Knows when to swing at the rocket.
var _batter: Batter
## Uses that found nothing, like a grapple in the open. Nobody else hears of those.
var _in_vain := 0
## Monsters that somebody got, from the first run to the last.
var _slain := 0
## What has been done on the floors below, who has carried what, and which floors have fallen away
## behind them, as far as this game knows.
var _done := {}
var _has_stirred := false
var _is_followed := false
var _game: Variant
var _player: Variant
var _online: Variant
var _mistakes := Tests.Mistakes.new()
var _random := RandomNumberGenerator.new()
var _aside := 0
var _aim_error := Vector3.ZERO


## The first game hosts and starts the others, which get their number and the code to join
## with.
func _initialize() -> void:
	OS.add_logger(_mistakes)
	var words := Array(OS.get_cmdline_user_args())
	for kind: String in OTHERS:
		if kind in words:
			_kind = kind
			words.erase(kind)
	var count := int(words[0]) if words else 2
	if words.size() > 1:
		_number = int(words[1])
	await process_frame
	var settings: Variant = root.get_node("Settings")
	Tests.use_other_settings(settings, "user://real_game_%d.cfg" % _number)
	settings.admin = _admin()
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	_game = current_scene
	_player = _game.get_node("Player")
	_player.used.connect(func(use: AbilityUse) -> void: _in_vain += int(not use.found))
	_game.descent.slain.connect(func(_who: Monster, hit: Hit) -> void: _slain += int(hit != null))
	_online = root.get_node("Online")
	settings.rules.kills_to_win = 50
	settings.rules.opponents = 0
	if count > 2:
		settings.rules.map = MatchRules.Map.COASTER_PARK
	if _kind:
		settings.rules.mode = OTHERS[_kind][0]
		settings.rules.map = OTHERS[_kind][1]
	# It only has to see whether there is room for a dash, not to find a way.
	_batter = Batter.new(_player, BotSkill.of(MatchRules.Opponent.HARD), Pilot.new(_player.get_world_3d().space, null))
	_take_pair(settings, 0.0)
	settings.change(settings.loadout, &"guns", PackedStringArray(GUNS[_number]))
	settings.change(settings.loadout, &"blade", BLADES[_number % BLADES.size()])
	_paint(settings.paintwork)

	if _number == 0:
		_online.host()
		await _until(func() -> bool: return _online.code_text() != "")
		for number in range(1, count):
			DirAccess.remove_absolute(RESULT % number)
			OS.create_process(OS.get_executable_path(), ["--headless", "--path",
					ProjectSettings.globalize_path("res://"), "-s", "tests/real_games.gd", "--",
					str(count), str(number), _online.code_text()] + ([_kind] if _kind else []))
	else:
		_online.join_by(words[2])
	if not await _until(func() -> bool: return _online.is_playing() and _game.others().size() == count - 1):
		print("They did not all find each other")
		quit(1)
		return

	_game.get_node("Menu")._set_open(false)
	if count > 2 and not _kind:
		var rail: ArenaRail = _game.arena.find_child("RailLoop", true, false)
		_player.state.position = rail.place(rail.length * _number / count) + Vector3.UP * 0.3
	var silence := 0.0
	var orders := ORDERS.duplicate() if _number == 1 else {}
	var began := Time.get_ticks_msec()
	var seconds := 0.0
	var ticks := 0
	var end: float = FIGHT + LONGER_CALM.get(_kind, CALM)
	var goes_down := _kind == "descent" and _number == count - 1
	while seconds < end:
		if seconds < FIGHT:
			if _kind == "descent":
				_hunt(ticks)
				_hurry(seconds)
				_watch_what_happens()
			else:
				_fight(ticks)
				_bat()
			_take_pair(settings, seconds)
			if orders and seconds > orders.keys()[0]:
				var next: float = orders.keys()[0]
				_order(orders[next])
				orders.erase(next)
		else:
			_let_go()
			if goes_down:
				_go_down()
				goes_down = false
		await physics_frame
		ticks += 1
		seconds = (Time.get_ticks_msec() - began) / 1000.0
		if not _online.is_playing() or _game.others().size() < count - 1:
			print("They lost touch after %.1f s, at %.0f %% of the speed" % [seconds, ticks / seconds / 1.2])
			quit(1)
			return
		silence = maxf(silence, _slowest(func(link: Link) -> float: return link.silence))
	var seen := {
		seat = _player.seat,
		fighters = _what_is_seen(),
		rules = settings.shared_changes(),
		ping = _slowest(func(link: Link) -> float: return link.ping),
		silence = silence,
		speed = ticks / seconds / 120.0,
		misses = _misses_in_replay(),
		ends = _ends_of_rockets(),
		rounds = _rounds_in_replay(),
		below = _what_is_below(),
		mistakes = _mistakes.take(),
	}

	if _number == 0:
		var all: Array = [seen]
		for number in range(1, count):
			await _until(func() -> bool: return FileAccess.file_exists(RESULT % number))
			all.append(str_to_var(FileAccess.get_file_as_string(RESULT % number)))
		var problems := _compare(all)
		for problem in problems:
			print("  ", problem)
		quit(0 if problems.is_empty() else 1)
	else:
		# Under another name at first, so that the host never finds half of it.
		var file := FileAccess.open(RESULT % _number + ".new", FileAccess.WRITE)
		file.store_string(var_to_str(seen))
		file.close()
		DirAccess.rename_absolute(RESULT % _number + ".new", RESULT % _number)
		await _until(func() -> bool: return not _online.is_playing())
		quit()


## The host makes the keys, but only the first guest has the private one.
func _admin() -> Admin:
	if _number == 0:
		var pair := Crypto.new().generate_rsa(2048)
		pair.save(KEY_FILE)
		pair.save(KEY_FILE + ".public", true)
	var admin := Admin.new(FileAccess.get_file_as_string(KEY_FILE + ".public"))
	if _number == 1:
		admin.look_for_key("res://", KEY_FILE)
	return admin


func _order(line: String) -> void:
	_press_key(KEY_F1)
	await physics_frame
	_game.get_node("Console")._type(line)
	_press_key(KEY_ENTER)
	await physics_frame
	_press_key(KEY_F1)


func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


func _until(happened: Callable) -> bool:
	for tick in 40 * 120:
		if happened.call():
			return true
		await physics_frame
	return false


func _slowest(number_of: Callable) -> float:
	return _online.links.values().map(number_of).max()


## Runs and dashes at whoever is nearest and around, and shoots badly with one gun after
## the other. A blade attacks and strikes hard in turns.
func _fight(tick: int) -> void:
	var target: Variant = _nearest()
	if target == null:
		return
	if tick % 40 == 0:
		_aside = _random.randi_range(-1, 1)
		_aim_error = Vector3(_random.randfn(0.0, 0.35), _random.randfn(0.0, 0.3), _random.randfn(0.0, 0.35))
	for i in KEYS.size():
		_hold(KEYS[i], tick % 320 == i * 80 or i == 3 and tick % 320 == 300)
	var is_close: bool = _player.gun() is Blade
	var there: Vector3 = target.middle() + _aim_error - _player.eyes()
	_player.yaw = lerp_angle(_player.yaw, atan2(-there.x, -there.z), 0.2)
	_player.pitch = lerpf(_player.pitch, asin(there.normalized().y), 0.2)
	_hold("move_left", _aside < 0)
	_hold("move_right", _aside > 0)
	_hold("move_forward", there.length() > (1.5 if is_close else 6.0))
	_hold("dash", tick % 170 == 0)
	_hold("zoom", is_close and tick % 640 < 320)
	_hold("jump", tick % 90 < 40)
	_hold("fire", tick % 240 < 200 and not Input.is_action_pressed("zoom")
			and Trace.is_clear(_player, _player.eyes(), target.middle()))
	for place in Loadout.ABILITIES:
		_hold("ability_%d" % (place + 1), _kind in ["abilities", "cards"] and (tick + place * 90) % 180 < 60)


## Turns to the rocket of a dodgeball match when it comes, and sends it to whoever is nearest.
func _bat() -> void:
	_batter.look_out(1.0 / Engine.physics_ticks_per_second)
	var target: Variant = _nearest()
	if not _batter.is_busy() or target == null:
		return
	var way := _batter.way(target.middle())
	_player.yaw = atan2(-way.x, -way.z)
	_player.pitch = asin(way.y)
	var trigger := GunCommand.new()
	_batter.swing(trigger)
	_hold("fire", trigger.fire)
	_hold("zoom", trigger.second)
	_hold("ability_1", _batter.dashes())


## Shoots at the closest monster in sight, and else goes on through all rooms between.
func _hunt(tick: int) -> void:
	var descent: Descent = _game.descent
	for action: String in ["fire", "move_forward", "move_left", "move_right", "jump"]:
		_hold(action, false)
	if _player.down or descent.phase not in [Descent.Phase.HUNT, Descent.Phase.CLEAR]:
		return
	for i in KEYS.size():
		_hold(KEYS[i], tick % 960 == i * 240)
	_hold("reload", tick % 480 == 470)
	if descent.is_run():
		_run()
		return
	var prey := _closest_monster()
	var fallen: Array = _game.others().filter(func(who: Variant) -> bool: return who.down)
	var goal := descent.rescue.place_of(fallen[0]) if fallen else _next_place(prey)
	var there: Vector3 = _next_corner(goal) - _player.eyes()
	var gap := 0.6
	if prey and prey.middle().distance_to(_player.eyes()) < IN_RANGE and Trace.is_clear(_player, _player.eyes(), prey.middle()):
		if not fallen:
			there = prey.middle() - _player.eyes()
			gap = 5.0
			_hold("move_left", tick % 160 < 80)
			_hold("move_right", tick % 160 >= 80)
		_hold("fire", tick % 200 < 170)
	_player.pitch = lerpf(_player.pitch, asin(there.normalized().y) if Input.is_action_pressed("fire") else 0.0, 0.2)
	_go(there, gap)
	_hold("jump", tick % 240 < 12)


func _go(there: Vector3, gap: float) -> void:
	_player.yaw = lerp_angle(_player.yaw, atan2(-there.x, -there.z), 0.2)
	_hold("move_forward", Vector2(there.x, there.z).length() > gap)


## The floor falls right behind them, so nothing else matters. If a monster got both of them here, a
## new run would begin, and nobody would see how this one ends.
func _run() -> void:
	_player.health = _player.most_health()
	_go(_next_corner(Vector3.ZERO) - _player.eyes(), 0.6)


## The host looks for monsters, and everybody else does what there is to do.
func _next_place(prey: Monster) -> Vector3:
	var descent: Descent = _game.descent
	if _player.burden:
		return Switchboard.STANDS
	var open := descent.errand.chores.filter(func(chore: Chore) -> bool: return chore.state == Chore.State.WAITS)
	if _number > 0 and open:
		return open[0].position if open[0] is Fuse else open[0].job.stand()
	return prey.position if prey and descent.phase == Descent.Phase.HUNT else Vector3.ZERO


func _closest_monster() -> Monster:
	var best: Monster = null
	for one: Monster in _game.descent.lair.monsters.values():
		if not one.down and (best == null or one.position.distance_to(_player.position) < best.position.distance_to(_player.position)):
			best = one
	return best


func _next_corner(goal: Vector3) -> Vector3:
	var ways: Ways = _game.descent.ways
	if ways.is_open(_player.position, goal, false):
		return goal
	for corner in ways.between(_player.position, goal, false).slice(1):
		if corner.distance_to(Vector2(_player.position.x, _player.position.z)) > 0.6:
			return Vector3(corner.x, 0.0, corner.y)
	return goal


func _hurry(seconds: float) -> void:
	var descent: Descent = _game.descent
	if _number > 0 or descent.phase not in [Descent.Phase.HUNT, Descent.Phase.CLEAR] or descent.plan.is_bottom():
		return
	if seconds > TO_THE_BOTTOM:
		descent.go_down_to(FloorPlan.FLOORS + 1, _game.everybody().size())
	elif descent.phase == Descent.Phase.CLEAR:
		pass
	elif seconds > FIRST_FLOOR and descent.number == 1:
		for chore in descent.errand.chores:
			if not chore.is_done():
				descent.errand.turn(chore, Chore.State.DONE, null, chore.position)
	elif not _has_stirred:
		descent.lair.stir()
		_has_stirred = descent.lair.beneath != null
	elif seconds > FOLLOWED and not _is_followed:
		_is_followed = true
		descent.lair.send_stalker()._come_for(_player)


func _watch_what_happens() -> void:
	var descent: Descent = _game.descent
	if descent.lair and descent.lair.stalker() and descent.lair.stalker().is_here:
		_done["somebody who follows them on floor %d" % descent.number] = true
	if descent.lair and descent.lair.beneath:
		_done["something below floor %d" % descent.number] = true
	if descent.collapse and descent.collapse.is_over():
		_done["nothing left of floor %d" % descent.collapse._plan.number] = true
	for chore: Chore in descent.errand.chores if descent.errand else []:
		if chore.state != Chore.State.WAITS:
			var by: String = "in the hands of " + Seat.NAMES[chore.holder.seat] if is_instance_valid(chore.holder) else "done"
			_done["%d on floor %d %s" % [descent.errand.chores.find(chore), descent.errand.plan.number, by]] = true


func _take_pair(settings: Variant, seconds: float) -> void:
	var pair := PackedStringArray(ABILITIES[(_number + int(seconds / NEXT_PAIR)) % ABILITIES.size()])
	if settings.loadout.abilities != pair:
		settings.change(settings.loadout, &"abilities", pair)


func _nearest() -> Variant:
	var nearest: Variant = null
	for who: Variant in _game.others():
		if not who.down and (nearest == null
				or who.position.distance_to(_player.position) < nearest.position.distance_to(_player.position)):
			nearest = who
	return nearest


func _hold(action: String, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on:
		Input.action_release(action)


## Nobody gets off a roller coaster without the key to slide, and no rocket may get somebody
## while the games already look at the score. Nor may the floor go from under them, or any
## monster go on.
func _let_go() -> void:
	_game.dodgeball.stop()
	if _kind == "descent" and _number == 0 and _game.descent.lair:
		_game.descent.lair._is_open = false
	if _kind == "sumo":
		_game.sumo.rim().hold()
	for action in InputMap.get_actions():
		if action != &"slide" or _player.state.on_ground():
			Input.action_release(action)
	if _player.state.mode == MoveState.Mode.RAIL:
		Input.action_press(&"slide")


## In the end one of them lies there for sure, as long as somebody is left who could help.
func _go_down() -> void:
	if not _player.down and _game.others().any(func(who: Variant) -> bool: return not who.down):
		var bite := Hit.new()
		bite.shooter = _player
		bite.amount = 1000.0
		bite.from = _player.position + Vector3.FORWARD
		bite.monster = MonsterKind.CRAWLER
		_player.take(bite)


## Everybody has something else on them, as much as after a few minutes of painting.
func _paint(paintwork: Paintwork) -> void:
	_random.seed = _number
	for file: String in [Paintwork.FIGURE, "res://scenes/guns/rifle.tscn"]:
		var painter := Painter.new(PaintSheet.of(file), paintwork.painting_for(file))
		var box := painter.sheet.extent()
		for i in 60:
			var way := Vector3(_random.randfn(), _random.randfn(), _random.randfn()).normalized()
			var hit := painter.meet(box.position + box.size * Vector3(_random.randf(), _random.randf(), _random.randf()) - way * 10.0, way)
			if hit:
				painter.dab(hit.point, hit.normal, box.size.length() * 0.04, Color.from_hsv(_random.randf(), 0.8, 0.9))


## Everybody in the match, by their seats.
func _what_is_seen() -> Dictionary:
	var fighters := {}
	for who: Variant in _game.everybody():
		var tally: Tally = _game.tally_of(who)
		fighters[who.seat] = {
			place = who.position,
			down = who.down,
			ring = _game.descent.rescue.place_of(who),
			health = who.health,
			counts = tally.counts(),
			accuracy = tally.accuracy(),
			used = who.uses.count - (_in_vain if who == _player else 0),
			cards = who.cards,
			mends = who.health < who.most_health() and who.perks.healing > 0.0,
			paint = who.paintwork.to_bytes().hex_encode().md5_text() if not who.paintwork.is_blank() else "none",
		}
	return fighters


## In a replay, a deadly bullet has to go through whoever it kills. This is how far it
## passes by the middle of their body, for each of them. Nobody sees the others where they
## are right now, so this only works if the replay knows who saw what.
func _misses_in_replay() -> Array[float]:
	var recording: Recording = _game.recorder.recording
	var misses: Array[float] = []
	for death in recording.deaths():
		if not Recording.is_kill(death) or not _game.arsenal[death[4]] is RayGun or _game.arsenal[death[4]] is Shotgun:
			continue
		var shot := recording.last_before(death[0] + 1.0, func(event: Array) -> bool:
			return event[1] == Recording.What.SHOT and event[2] == death[3])
		var victim := recording.look(death[2], death[0] - death[10])
		var height := PlayerMover.LOW_HEIGHT if victim.low else PlayerMover.STAND_HEIGHT
		var near := Geometry3D.get_closest_points_between_segments(shot[5], shot[5] + shot[6] * 200.0,
				victim.position, victim.position + Vector3.UP * height)
		misses.append(near[0].distance_to(near[1]))
	return misses


## How far from the middle of whoever it got the rocket of a dodgeball match has ended, in the
## replay of this game.
func _ends_of_rockets() -> Array[float]:
	var recording: Recording = _game.recorder.recording
	var ends: Array[float] = []
	for death in recording.deaths():
		if not recording.is_dodgeball() or not _game.arsenal[death[4]] is RocketLauncher:
			continue
		# Word of its end may come in a little later than word of the death, but long before the
		# next rocket.
		var end := recording.last_before(death[0] + Recording.SECOND * 0.5, func(event: Array) -> bool:
			return event[1] == Recording.What.CHASE and event[3] < 0)
		var victim := recording.look(death[2], death[0])
		ends.append(end[4].distance_to(victim.position + Vector3.UP * PlayerMover.STAND_HEIGHT * 0.5) if end else INF)
	return ends


## How many rounds of a sumo match have been won, in the replay of this game.
func _rounds_in_replay() -> int:
	return _game.recorder.recording.events.filter(func(event: Array) -> bool:
		return event[1] == Recording.What.ROUND and event[3] >= 0).size()


## Which floor it is, what has been done, who is gone, which boxes are empty, and where everybody
## is who is awake.
func _what_is_below() -> Dictionary:
	var descent: Descent = _game.descent
	if not descent.is_on():
		return {}
	var gone := descent.what_is_gone()
	gone[0].sort()
	var places := {}
	for one: Monster in descent.lair.monsters.values() if descent.lair else []:
		if one.is_awake():
			places[one.number] = one.position
	var done := _done.keys()
	done.sort()
	return {number = descent.number, phase = descent.phase, plan = descent.seed_number, gone = gone, done = done, places = places, slain = _slain}


func _compare_below(all: Array) -> Array[String]:
	var problems: Array[String] = []
	var truth: Dictionary = all[0].below
	var off := 0.0
	for own: Dictionary in all.slice(1):
		for what: String in ["number", "phase", "plan", "gone", "done", "slain"]:
			if own.below[what] != truth[what]:
				problems.append("%s sees another %s below, %s and not %s" % [Seat.NAMES[own.seat], what, own.below[what], truth[what]])
		for id: int in truth.places:
			off = maxf(off, truth.places[id].distance_to(own.below.places.get(id, Vector3.INF)))
	print("Below, they got %d monsters and are on floor %d, where %d are awake, and one stands up to %.1f cm away from where the host sees it" % [
			truth.slain, truth.number, truth.places.size(), off * 100.0])
	print("What they did there: %s" % ", ".join(truth.done))
	if truth.slain == 0:
		problems.append("Not one monster fell")
	if truth.done.size() < 2:
		problems.append("Nothing got done, or nobody followed them")
	if "something below floor 1" not in truth.done:
		problems.append("Nothing went by below them")
	if "nothing left of floor 1" not in truth.done:
		problems.append("They did not get back to the elevator")
	if off > 0.1:
		problems.append("They see the monsters in the wrong place")
	if truth.number <= FloorPlan.FLOORS and truth.phase != Descent.Phase.OVER:
		problems.append("They did not get to the bottom")
	return problems


## Each game knows best about its own player, and the host about the score.
func _compare(all: Array) -> Array[String]:
	if not all.all(func(seen: Variant) -> bool: return seen is Dictionary):
		return ["Not every game got to the end"]
	var problems: Array[String] = []
	var kills := 0
	var off := 0.0
	for own: Dictionary in all:
		var seat: int = own.seat
		var truth: Dictionary = own.fighters[seat]
		problems.append_array(own.mistakes)
		kills += all[0].fighters[seat].counts[1]
		print("%s: health %.2f, accuracy %s, %d cards, %d uses of an ability, and points, kills, deaths, assists: %s" % [
				Seat.NAMES[seat], truth.health, truth.accuracy, truth.cards.size(), truth.used, all[0].fighters[seat].counts])
		for other: Dictionary in all:
			var there: Dictionary = other.fighters[seat]
			var whom := "%s's game, about %s" % [Seat.NAMES[other.seat], Seat.NAMES[seat]]
			if there.down != truth.down:
				problems.append("%s: %s" % [whom, "still on two feet" if truth.down else "down"])
			# Whoever is down sends no more pictures, so the others last saw them a moment before.
			if truth.down:
				if there.ring.distance_to(truth.ring) > SAME_RING:
					problems.append("%s: another place to help them up" % whom)
			else:
				off = maxf(off, there.place.distance_to(truth.place))
				if absf(there.health - truth.health) > (MENDED if truth.mends else 0.01):
					problems.append("%s: another health, %.2f" % [whom, there.health])
			if there.counts != all[0].fighters[seat].counts:
				problems.append("%s: another score, %s" % [whom, there.counts])
			if there.used != truth.used:
				problems.append("%s: another number of abilities used, %d and not %d" % [whom, there.used, truth.used])
			if there.cards != truth.cards:
				problems.append("%s: other cards, %s and not %s" % [whom, there.cards, truth.cards])
			if there.accuracy != truth.accuracy:
				problems.append("%s: another accuracy, %s" % [whom, there.accuracy])
			if there.paint != truth.paint or there.paint == "none":
				problems.append("%s: another paint" % whom)
		for section: String in own.rules:
			for number: String in ["kills_to_win", "opponents", "map", "mode"]:
				own.rules[section].erase(number)
			if own.rules[section] != WANTED.get(section, {}):
				problems.append("%s's game: the %s is not what the admin wanted, %s" % [
						Seat.NAMES[seat], section, own.rules[section]])
		# With more of them, nobody gets one for their own fault.
		if _kind == "cards" and all.size() == 2 and truth.cards.size() != all[0].fighters[seat].counts[2]:
			problems.append("%s did not get a card for each death" % Seat.NAMES[seat])
	if kills == 0 and _kind != "descent":
		problems.append("Nobody got killed")
	print("Somebody stands up to %.1f cm away from where another game sees them" % (off * 100.0))
	if off > 0.1:
		problems.append("They see each other in the wrong place")
	var misses := []
	for seen: Dictionary in all:
		misses.append_array(seen.misses)
	misses.sort()
	print("In the replays, deadly bullets pass by the middle of the body by (m): %s" % [misses])
	if _kind == "dodgeball":
		var ends := []
		for seen: Dictionary in all:
			ends.append_array(seen.ends)
		ends.sort()
		print("There, the rocket ends so far from the middle of whoever it got (m): %s" % [ends])
		# Now and then the last pictures of somebody come in late, and they are seen further back.
		if ends.is_empty() or ends[ends.size() * 3 / 4] > AT_THEM:
			problems.append("The replays do not show how the rocket gets somebody")
	if _kind == "sumo":
		var rounds: Array = all.map(func(seen: Dictionary) -> int: return seen.rounds)
		var points: int = all[0].fighters.values().reduce(func(sum: int, who: Dictionary) -> int: return sum + who.counts[0], 0)
		print("Rounds in the replays: %s, and points: %d" % [rounds, points])
		if rounds.any(func(count: int) -> bool: return count != points):
			problems.append("There is not one point for each round")
	if _kind == "descent":
		problems.append_array(_compare_below(all))
	print("A guest is the admin and wanted %s" % ", ".join(ORDERS.values()))
	var ping: float = all.map(func(seen: Dictionary) -> float: return seen.ping).max()
	var silence: float = all.map(func(seen: Dictionary) -> float: return seen.silence).max()
	print("Ping %.0f ms, and never silent for longer than %.0f ms" % [ping * 1000.0, silence * 1000.0])
	print("The slowest game ran at %.0f %% of the speed" % (all.map(func(seen: Dictionary) -> float: return seen.speed).min() * 100.0))
	if silence > 1.0:
		problems.append("They were out of touch for a while")
	return problems
