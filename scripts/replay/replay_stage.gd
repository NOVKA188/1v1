class_name ReplayStage
extends SubViewport
## Plays a recording in a world of its own, so that the match can go on in the other one.
##
## Nothing is ever drawn in here. While somebody watches, the window shows this world
## instead of the one of the match, and this one is all you hear.

signal somebody_died(who: Fighter, hit: Hit)
## It shows what somebody else sees, or the same one from another side.
signal watched(who: Actor)

const What := Recording.What
const ACTOR := preload("res://scenes/actor.tscn")
const VIEW := preload("res://scenes/player_view.tscn")

var recording: Recording
## Where it is, in ticks of the recording.
var at := 0.0
## What everybody here plays by.
var tuning := MoveTuning.new()
var rules := MatchRules.new()
var arsenal: Array[Gun] = []
## Whoever you look through the eyes of. Null while nobody watches.
var star: Actor

var _arena: Node3D
var _map := -1
## The actors, and everything that their shots leave behind.
var _cast := Node3D.new()
## By the number of their role.
var _actors: Dictionary[int, Actor] = {}
## The window that shows this world right now.
var _window: Viewport


func _init() -> void:
	own_world_3d = true
	size = Vector2i(2, 2)
	render_target_update_mode = UPDATE_DISABLED
	gui_disable_input = true
	_cast.name = "Cast"
	add_child(_cast)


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


## Shows a recording from that time on.
func play(what: Recording, from: float) -> void:
	bring_arena(what.map)
	if what != recording:
		for actor: Actor in _actors.values():
			actor.free()
		_actors.clear()
		star = null
		recording = what
	set_physics_process(true)
	jump_to(from)


## Goes on from another moment.
func jump_to(when: float) -> void:
	at = when
	for child in _cast.get_children():
		if not child is Actor:
			child.free()
	_bring_actors()
	for role: int in _actors:
		_actors[role].jump_to(recording.look(role, at))
		_go_on_loading(_actors[role])
	var packs := _packs()
	for i in packs.size():
		var taken := recording.last_before(at, func(event: Array) -> bool:
			return event[1] == What.PACK and event[3] == i)
		packs[i].renew()
		if taken and _seconds_since(taken) < packs[i].back_after:
			packs[i].go_away(_seconds_since(taken))


func stop() -> void:
	leave()
	set_physics_process(false)
	_look_away()
	for child in _cast.get_children():
		child.free()
	_actors.clear()
	recording = null


## The window shows this world from now on, through the eyes of the star.
func show_in(window: Viewport) -> void:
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
	_show_camera()
	watched.emit(star)


func actor(role: int) -> Actor:
	return _actors.get(role)


func name_of(who: Fighter) -> String:
	return who.title


func _physics_process(delta: float) -> void:
	var before := at
	at += delta * Recording.SECOND
	_bring_actors()
	for role: int in _actors:
		_actors[role].follow(recording.look(role, at), delta)
	for event in recording.between(before, at):
		_show(event)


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
		_actors[role] = new
		_cast.add_child(new)
		new.jump_to(recording.look(role, at))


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
	if _window and star:
		RenderingServer.viewport_attach_camera(_window.get_viewport_rid(), star.view.camera().get_camera_rid())


# --- What happens ---------------------------------------------------------


func _show(event: Array) -> void:
	if event[1] == What.PACK:
		_packs()[event[3]].go_away()
		return
	var who: Actor = _actors.get(event[2])
	if who == null:
		return
	match event[1]:
		What.MOVE:
			who.show_move(event[3], event[4])
		What.SHOT:
			who.show_shot(event[3], event[4], event[5], event[6], event[7], event[8])
		What.LOAD:
			who.show_loading(event[3], event[4], event[5])
		What.BURST:
			who.show_burst(event[3], event[4])
		What.KNIFE:
			who.show_knife(event[3])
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


func _hit(who: Actor, by: int, gun: int, from: Vector3) -> Hit:
	var hit := Hit.new()
	hit.shooter = _actors.get(by, who)
	hit.gun = arsenal[gun] if gun in range(arsenal.size()) else null
	hit.from = from
	return hit


## Whatever they were loading back then.
func _go_on_loading(who: Actor) -> void:
	var last := recording.last_before(at, func(event: Array) -> bool:
		return event[1] == What.LOAD and event[2] == who.role)
	if last and last[3] == who.guns.current and last[5]:
		who.show_loading(last[3], last[4], true)
		who.guns.load_left = maxf(who.guns.load_left - _seconds_since(last), 0.0)


func _seconds_since(event: Array) -> float:
	return (at - event[0]) / Recording.SECOND


func _packs() -> Array[Node]:
	return Nearby.all(HealthPack.GROUP, _cast)
