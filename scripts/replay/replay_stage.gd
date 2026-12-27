class_name ReplayStage
extends SubViewport
## Plays a recording in a world of its own, so that the match can go on in the other one.
##
## Nothing is ever drawn in here. While somebody watches, the window shows this world
## instead of the one of the match, and this one is all you hear.

signal somebody_died(who: Fighter, hit: Hit)
signal somebody_picked(who: Fighter, card: int)
## It shows what somebody else sees, or the same one from another side.
signal watched(who: Actor)
## The window shows something else again.
signal left

const What := Recording.What
## What somebody does happens on their own time, see _late. What is done to them happens on
## that of whoever you watch.
const OWN_DOINGS := [What.MOVE, What.SHOT, What.LOAD, What.BURST, What.GESTURE, What.ABILITY, What.ABILITY_OVER, What.TURN,
	What.CARDS]
## Ticks per second in which being late may change without anybody noticing.
const CATCH_UP := 12.0
## Nothing takes longer to load or to come back, in ticks.
const LONGEST_WAIT := 120 * 120
## There is news of a rocket at least this often, in ticks. Without any it is gone.
const NEWS := 60
const ACTOR := preload("res://scenes/actor.tscn")
const VIEW := preload("res://scenes/player_view.tscn")

var recording: Recording
## Where it is, in ticks of the recording.
var at := 0.0
## What everybody here plays by.
var tuning := MoveTuning.new()
var rules := MatchRules.new()
var arsenal: Array[Gun] = []
var abilities: Array[Ability] = []
var deck: Array[Card] = []
## Whoever you look through the eyes of. Null while nobody watches.
var star: Actor

var _arena: Node3D
## Null unless the arena has a ring for sumo. And the last event of a round there, if there is any.
var _rim: BreakingRim
var _round := []
var _map := -1
## The actors, and everything that their shots leave behind.
var _cast := Node3D.new()
## By the number of their role.
var _actors: Dictionary[int, Actor] = {}
var _dodgeball := Dodgeball.new()
## Ticks by which each role is shown late. In an online match, everybody saw the others a
## moment ago. So whoever you watch would miss, unless you see the others where they did.
var _late: Dictionary[int, float] = {}
## All that died of the one you watch.
var _kills: Array[Array] = []
## For flying around without being anybody.
var _camera := Camera3D.new()
## The window that shows this world right now.
var _window: Viewport

## Whichever is in a window right now.
static var shown: ReplayStage


func _init() -> void:
	own_world_3d = true
	size = Vector2i(2, 2)
	render_target_update_mode = UPDATE_DISABLED
	gui_disable_input = true
	_cast.name = "Cast"
	add_child(_cast)
	_cast.add_child(_dodgeball)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)


func _ready() -> void:
	set_physics_process(false)


func _exit_tree() -> void:
	leave()


## Takes a moment, so it is better done before anybody waits for it.
func bring_arena(map: MatchRules.Map) -> void:
	if map == _map:
		return
	_map = map
	if _arena:
		_arena.free()
	_arena = load(Match.MAPS[map] + ".tscn").instantiate()
	add_child(_arena)
	_rim = BreakingRim.near(_cast)


## Shows a recording from that time on.
func play(what: Recording, from: float) -> void:
	bring_arena(what.map)
	if what != recording:
		for actor: Actor in _actors.values():
			actor.free()
		_actors.clear()
		_late.clear()
		star = null
		recording = what
	hold(false)
	_dodgeball.launcher = Dodgeball.launcher_among(arsenal)
	jump_to(from)
	for role: int in _actors:
		_dress(role)


## Goes on from another moment.
func jump_to(when: float) -> void:
	at = when
	_dodgeball.begin(true, false)
	for child in _cast.get_children():
		if not (child is Actor or child is Dodgeball):
			child.free()
	_bring_actors()
	_find_kills()
	for role: int in _actors:
		_actors[role].cards = _cards_of(role)
		_actors[role].jump_to(recording.look(role, _time_of(role)))
	for pack: HealthPack in _packs():
		pack.renew()
	_put_packs()
	_round = recording.last_of(What.ROUND, at)
	_show_rim()
	for event in recording.between(at - LONGEST_WAIT, at):
		_go_on_with(event)
	var chase := recording.last_of(What.CHASE, at)
	if chase and at - chase[0] < NEWS:
		_show(chase)


## Time stands still, but you can still look around.
func hold(still: bool) -> void:
	set_physics_process(not still)
	_cast.process_mode = PROCESS_MODE_DISABLED if still else PROCESS_MODE_INHERIT


func is_dodgeball() -> bool:
	return recording.is_dodgeball()


func is_held() -> bool:
	return _cast.process_mode == PROCESS_MODE_DISABLED


func stop() -> void:
	leave()
	set_physics_process(false)
	_look_away()
	_dodgeball.begin(true, false)
	for child in _cast.get_children():
		if child != _dodgeball:
			child.free()
	_actors.clear()
	recording = null


## The window shows this world from now on, through the eyes of the star.
func show_in(window: Viewport) -> void:
	if shown:
		shown.leave()
	shown = self
	_window = window
	window.audio_listener_enable_3d = false
	audio_listener_enable_3d = true
	RenderingServer.viewport_set_scenario(window.get_viewport_rid(), find_world_3d().scenario)
	_show_camera()


## The window shows its own world again.
func leave() -> void:
	if _window == null:
		return
	RenderingServer.viewport_set_scenario(_window.get_viewport_rid(), _window.find_world_3d().scenario)
	var camera := _window.get_camera_3d()
	if camera:
		RenderingServer.viewport_attach_camera(_window.get_viewport_rid(), camera.get_camera_rid())
	audio_listener_enable_3d = false
	_window.audio_listener_enable_3d = true
	_window = null
	shown = null
	left.emit()


func is_shown() -> bool:
	return _window != null


func watch(role: int, from_behind := false) -> void:
	var who: Actor = _actors.get(role)
	if who == null:
		return
	if who != star:
		_look_away()
		star = who
		star.get_node("Sounds").own = true
		star.get_node("Effects").own = true
	star.is_from_behind = from_behind
	if star.view == null:
		star.view = VIEW.instantiate()
		star.add_child(star.view)
		star.view.paint(star.color())
		# It moves on even while time stands still, or you would look from nowhere.
		star.view.process_mode = PROCESS_MODE_ALWAYS
	_find_kills()
	_show_camera()
	watched.emit(star)


## You are nobody, and look from there.
func fly(from: Transform3D) -> void:
	_look_away()
	_find_kills()
	_camera.global_transform = from
	_show_camera()
	watched.emit(null)


## The one you look through right now.
func camera() -> Camera3D:
	return star.view.camera() if star else _camera


func actor(role: int) -> Actor:
	return _actors.get(role)


func name_of(who: Fighter) -> String:
	return who.title


func _physics_process(delta: float) -> void:
	var before := at
	at += delta * Recording.SECOND
	_bring_actors()
	for role: int in _actors:
		var was := before - _late[role]
		_late[role] = move_toward(_late[role], _lateness(role), CATCH_UP * delta)
		_actors[role].follow(recording.look(role, _time_of(role)), delta)
		for event in recording.between(was, _time_of(role)):
			if event[2] == role and event[1] in OWN_DOINGS:
				_show(event)
	for event in recording.between(before, at):
		if event[1] not in OWN_DOINGS:
			_show(event)
	_show_rim()


# --- Everybody on their own time ------------------------------------------


func _time_of(role: int) -> float:
	return at - _late[role]


## The eyes have changed, or the time.
func _find_kills() -> void:
	_kills.clear()
	if star:
		_kills = recording.deaths().filter(func(death: Array) -> bool: return death[3] == star.role)
	for role: int in _actors:
		_late[role] = _lateness(role)


## How late the star saw them, as far as the kill next to this moment tells.
func _lateness(role: int) -> float:
	var nearest := INF
	var late := 0.0
	for death in _kills:
		if death[2] == role and absf(death[0] - at) < nearest:
			nearest = absf(death[0] - at)
			late = death[10]
	return late


# --- The cast -------------------------------------------------------------


## Everybody gets ready the first time they are needed.
func _bring_actors() -> void:
	for role in recording.roles.size():
		if _actors.has(role) or recording.look(role, at) == null:
			continue
		var new: Actor = ACTOR.instantiate()
		new.role = role
		new.title = recording.roles[role].title
		new.is_person = recording.roles[role].is_person
		new.seat = recording.roles[role].seat
		new.tuning = tuning
		new.rules = rules
		new.arsenal = arsenal
		new.abilities = abilities
		new.deck = deck
		_actors[role] = new
		_dress(role)
		_late[role] = _lateness(role)
		_cast.add_child(new)
		new.cards = _cards_of(role)
		new.picked.connect(func(card: int) -> void: somebody_picked.emit(new, card))
		new.jump_to(recording.look(role, _time_of(role)))


## All that they had picked by then.
func _cards_of(role: int) -> PackedInt32Array:
	var last := recording.last_cards(role, _time_of(role))
	return last[3] if last and Deck.is_fair(deck, last[3]) else PackedInt32Array()


## In the paint that they had, unless you do not want to see that of others.
func _dress(role: int) -> void:
	var paint := recording.roles[role].paintwork
	if role != recording.own and not Settings.options.paint_of_others:
		paint = Paintwork.new()
	if _actors[role].paintwork != paint:
		_actors[role].paintwork = paint


func _look_away() -> void:
	if star == null:
		return
	star.view.free()
	star.view = null
	star.get_node("Sounds").own = false
	star.get_node("Effects").own = false
	star.get_node("Body").shadow_only = false
	star = null


func _show_camera() -> void:
	camera().make_current()
	if _window:
		RenderingServer.viewport_attach_camera(_window.get_viewport_rid(), camera().get_camera_rid())


# --- What happens ---------------------------------------------------------


func _show(event: Array) -> void:
	if event[1] == What.PACK:
		_take_pack(event)
	elif event[1] == What.PACKS:
		_put_packs()
	elif event[1] == What.ROUND:
		_round = event
	var who: Actor = _actors.get(event[2])
	if who == null:
		return
	match event[1]:
		What.MOVE:
			who.show_move(event[3], event[4])
		What.SHOT when _is_gun(event[3]):
			who.show_shot(event[3], event[4], event[5], event[6], event[7], event[8], event[9])
		What.LOAD when _is_gun(event[3]):
			who.show_loading(event[3], event[4], event[5])
		What.BURST:
			who.show_burst(event[3], event[4])
		What.GESTURE when _is_gun(event[3]):
			who.show_gesture(event[4], event[3])
		What.ABILITY when _is_ability(event[3]):
			who.show_ability(event[3], event[4], event[5])
		What.ABILITY_OVER:
			who.show_end_of_ability(event[3], event[4], event[5])
		What.TURN when _actors.has(event[3]):
			who.show_turn(_actors[event[3]], event[4], event[5], event[6], event[7])
		What.CARDS when Deck.is_fair(deck, event[3]):
			who.show_cards(event[3])
		What.CHASE:
			var now := DodgeRocket.Course.new()
			now.by = who
			now.after = _actors.get(event[3])
			now.at = event[4]
			now.velocity = event[5]
			now.age = event[6]
			now.is_turned = event[7]
			now.is_on_to_them = event[8]
			now.pace = event[9]
			_dodgeball.hear(0, now, _seconds_since(event))
		What.WOUND when not who.down:
			var hit := _hit(who, event[3], event[4], event[7])
			hit.amount = event[5]
			hit.is_special = event[6]
			who.was_hit.emit(hit)
			if hit.shooter != who:
				hit.shooter.landed_hit.emit(who, hit)
		What.DEATH when not who.down:
			var last := _hit(who, event[3], event[4], event[6])
			last.push = event[5]
			last.is_special = event[7]
			last.is_unscoped = event[8]
			last.place = event[9]
			who.health = 0.0
			who.die(last)
			somebody_died.emit(who, last)


func _hit(who: Actor, by: int, cause: int, from: Vector3) -> Hit:
	var hit := Hit.new()
	hit.shooter = _actors.get(by, who)
	hit.set_cause(cause, arsenal, abilities)
	hit.from = from
	return hit


func _is_gun(number: int) -> bool:
	return number in range(arsenal.size())


func _is_ability(number: int) -> bool:
	return number in range(abilities.size())


## Something that began a while ago and may not be over yet.
func _go_on_with(event: Array) -> void:
	if event[1] == What.PACK:
		_take_pack(event)
	var who: Actor = _actors.get(event[2])
	if who == null:
		return
	match event[1]:
		What.LOAD when event[3] == who.guns.current:
			who.show_loading(event[3], event[4], event[5])
			who.guns.load_left = maxf(who.guns.load_left - _seconds_since(event) * who.pace(), 0.0)
		What.ABILITY when _is_ability(event[3]):
			who.keep_using(event[3], event[4], event[5], _seconds_since(event))
		What.ABILITY_OVER:
			who.leave_off(event[3])
		What.DEATH:
			who.leave_off_all()


## Only while the match had any. Older files just know the rules it began with.
func _put_packs() -> void:
	var last := recording.last_of(What.PACKS, at)
	for pack: HealthPack in _packs():
		pack.visible = last[3] if last else rules.health_packs


## How much of the ring is left follows from when the round began and when it was over.
func _show_rim() -> void:
	if _rim == null:
		return
	if _round.is_empty():
		_rim.go_to(0.0)
	elif _round[3] < 0:
		_rim.go_to(_seconds_since(_round))
	else:
		var took: float = _round[3] / Recording.SECOND
		_rim.go_to(took + _seconds_since(_round), took)


func _take_pack(event: Array) -> void:
	var packs := _packs()
	if event[3] in range(packs.size()) and _seconds_since(event) < packs[event[3]].back_after:
		packs[event[3]].go_away(_seconds_since(event))


func _seconds_since(event: Array) -> float:
	return (at - event[0]) / Recording.SECOND


func _packs() -> Array[Node]:
	return Nearby.all(HealthPack.GROUP, _cast)
