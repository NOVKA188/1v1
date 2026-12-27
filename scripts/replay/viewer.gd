class_name Viewer
extends CanvasLayer
## Lets you watch a replay: stop it, jump around in it, slow it down, and look out of
## anybody's eyes or fly around on your own.

signal closed

## Seconds for the arrow keys.
const STEP := 5.0
## It goes to this many seconds before a kill.
const LEAD := 2.5
## Coming from shortly after a kill, the way back leads to the one before it.
const JUST_NOW := 1.0
const SPEEDS := {"1/4": 0.25, "1/2": 0.5, "1": 1.0, "2": 2.0, "4": 4.0}
## Metres per second while you fly on your own, and how much the mouse wheel changes it.
const FLIGHT := 12.0
const FASTER := 1.25
## Metres. Right at their eyes, you would look at the inside of their head.
const STEP_BACK := 2.0
## Pixels.
const BAR := 128.0
const HINT := "Space: stop    Left and Right: 5 seconds    Up and Down: kills    Numbers: whose eyes    {switch_view}: from behind    F: fly    H: hide all this    Esc: back"
const FLIGHT_HINT := "Hold the right mouse button to look around    {move_forward} {move_left} {move_back} {move_right}: fly    Mouse wheel: how fast    Numbers: whose eyes    H: hide all this    Esc: back"

var recording: Recording
## Nobody can slow down a match with friends that goes on behind it.
var is_match_on := false
var stage := ReplayStage.new()
## What the kill feed asks for.
var game: ReplayStage:
	get:
		return stage
var player: Fighter:
	get:
		return stage.star

var _sight: Sight
var _flight := FLIGHT
var _from_behind := false
## Buttons for everybody who is there, by the numbers of their roles.
var _eyes: Dictionary[int, Button] = {}
var _shown_score := PackedInt32Array()
## How many events there were when the marks were made.
var _marked := 0
var _other_space := RID()


## The kill feed needs the guns when it gets ready.
func _enter_tree() -> void:
	_play_by_their_values()


func _ready() -> void:
	# The menu has stopped everything, but in here the world has to go on. Only that of the
	# match stands still.
	_other_space = get_viewport().find_world_3d().space
	if get_tree().paused:
		PhysicsServer3D.set_active(true)
		PhysicsServer3D.space_set_active(_other_space, false)
	add_child(stage)
	stage.watched.connect(_on_watched)
	stage.play(recording, recording.start)
	stage.show_in(get_viewport())
	# Whoever died in there wanted to be the one you watch first.
	_watch(recording.own)
	%Map.text = String(MatchRules.Map.find_key(recording.map)).capitalize()
	_fill_speeds()
	%Stop.pressed.connect(func() -> void: _hold(not stage.is_held()))
	%Back.pressed.connect(_step.bind(-STEP))
	%On.pressed.connect(_step.bind(STEP))
	%LastKill.pressed.connect(_go_to_kill.bind(-1))
	%NextKill.pressed.connect(_go_to_kill.bind(1))
	%Behind.toggled.connect(_look_from_behind)
	%Fly.pressed.connect(_fly)
	%Close.pressed.connect(closed.emit)
	%Timeline.picked.connect(_jump)


func _exit_tree() -> void:
	stage.stop()
	PhysicsServer3D.space_set_active(_other_space, true)
	PhysicsServer3D.set_active(not get_tree().paused)
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if recording.events.size() != _marked:
		_mark_kills()
	# A match that still goes on gets longer.
	%Timeline.start = recording.start
	%Timeline.end = recording.length
	%Timeline.at = stage.at
	%Clock.text = "%s / %s" % [Timeline.clock(stage.at - recording.start), Timeline.clock(recording.length - recording.start)]
	if stage.at >= recording.length and not stage.is_held():
		_hold(true)
	_show_who_is_there()
	if stage.star == null:
		_steer(delta / Engine.time_scale)


## Runs ahead of the menu, which is still there behind this.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(event.screen_relative)
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventKey and event.pressed:
		_on_key(event)


func _on_key(event: InputEventKey) -> void:
	var number: int = event.keycode - KEY_1
	if event.is_action("menu"):
		get_viewport().set_input_as_handled()
		closed.emit()
		return
	if event.is_action("switch_view") and not event.echo:
		if stage.star:
			%Behind.button_pressed = not %Behind.button_pressed
	elif number in range(_eyes.size()):
		_watch(_eyes.keys()[number])
	else:
		match event.keycode:
			KEY_SPACE when not event.echo:
				_hold(not stage.is_held())
			KEY_LEFT:
				_step(-STEP)
			KEY_RIGHT:
				_step(STEP)
			KEY_UP:
				_go_to_kill(1)
			KEY_DOWN:
				_go_to_kill(-1)
			KEY_F:
				_fly()
			KEY_H when not event.echo:
				$Screen/Bar.visible = not $Screen/Bar.visible
				$Screen/About.visible = $Screen/Bar.visible
				_make_room()
			_:
				return
	get_viewport().set_input_as_handled()


func _on_mouse_button(event: InputEventMouseButton) -> void:
	if stage.star:
		return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
		MOUSE_BUTTON_WHEEL_UP:
			_flight *= FASTER
		MOUSE_BUTTON_WHEEL_DOWN:
			_flight /= FASTER


# --- Time -----------------------------------------------------------------


func _hold(still: bool) -> void:
	if not still and stage.at >= recording.length:
		_jump(recording.start)
	stage.hold(still)
	%Stop.shows = SignButton.Sign.PLAY if still else SignButton.Sign.PAUSE


func _step(seconds: float) -> void:
	_jump(stage.at + seconds * Recording.SECOND)


func _jump(at: float) -> void:
	stage.jump_to(clampf(at, recording.start, recording.length))
	%KillFeed.clear()


## Shortly before the next kill, or before the last one.
func _go_to_kill(way: int) -> void:
	var lead := LEAD * Recording.SECOND
	var kills := recording.deaths().filter(func(death: Array) -> bool:
		if way > 0:
			return death[0] - lead > stage.at + 1.0
		return death[0] - lead < stage.at - JUST_NOW * Recording.SECOND)
	if kills:
		_jump(kills[0 if way > 0 else -1][0] - lead)
		_hold(false)


func _set_speed(speed: float) -> void:
	Engine.time_scale = speed
	AudioServer.playback_speed_scale = speed


# --- Whose eyes -----------------------------------------------------------


func _watch(role: int) -> void:
	if stage.actor(role):
		stage.watch(role, _from_behind)


func _look_from_behind(on: bool) -> void:
	_from_behind = on
	if stage.star:
		stage.watch(stage.star.role, on)


## Starts from where you look right now, or a step behind whoever you watched.
func _fly() -> void:
	var turn := stage.camera().global_rotation
	var look := Basis.from_euler(Vector3(turn.x, turn.y, 0.0))
	var place := stage.camera().global_position
	if stage.star and not stage.star.view.is_behind():
		var free := Trace.line(stage.star, place, place + look.z * STEP_BACK, null, 0.0, false).distance
		place += look.z * maxf(free - PlayerView.CAMERA_SIZE, 0.0)
	stage.fly(Transform3D(look, place))


func _turn(counts: Vector2) -> void:
	var camera := stage.camera()
	var turn := counts * deg_to_rad(Settings.options.mouse_sensitivity * Player.DEGREES_PER_COUNT)
	camera.rotation.y -= turn.x
	camera.rotation.x = clampf(camera.rotation.x - turn.y, -Player.MAX_PITCH, Player.MAX_PITCH)


func _steer(seconds: float) -> void:
	var way := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera := stage.camera()
	camera.position += camera.basis * Vector3(way.x, 0.0, way.y) * _flight * seconds


## Everything that is only true for one pair of eyes.
func _on_watched(star: Actor) -> void:
	%Hint.text = Settings.keys.fill_in(HINT if star else FLIGHT_HINT)
	%Behind.disabled = star == null
	if _sight and _sight.player == star:
		return
	if _sight:
		_sight.queue_free()
		_sight = null
	if star:
		_sight = preload("res://scenes/ui/sight.tscn").instantiate()
		_sight.player = star
		$Screen.add_child(_sight)
		$Screen.move_child(_sight, 0)
		_make_room()


# --- What is on the screen ------------------------------------------------


## The health and the gun of whoever you watch stand above the bar.
func _make_room() -> void:
	if _sight:
		_sight.get_node("Vitals").position.y = -BAR if $Screen/Bar.visible else 0.0


func _show_who_is_there() -> void:
	var there: Array[int] = []
	for role in recording.roles.size():
		if recording.look(role, stage.at):
			there.append(role)
	there.sort_custom(func(a: int, b: int) -> bool: return recording.roles[a].seat < recording.roles[b].seat)
	var score := recording.score(stage.at)
	if there != _eyes.keys():
		_fill_eyes(there)
		_fill_score(there, score)
	elif score != _shown_score:
		_fill_score(there, score)
	# They have left, so there is nothing to see through their eyes any more.
	if stage.star and there and stage.star.role not in there:
		_watch(there[0])
	for role: int in _eyes:
		_eyes[role].set_pressed_no_signal(stage.star != null and stage.star.role == role)
	%Fly.set_pressed_no_signal(stage.star == null)


## A button for everybody, in the order of their seats.
func _fill_eyes(there: Array[int]) -> void:
	_eyes.clear()
	for old in %Eyes.get_children():
		old.queue_free()
	for role in there:
		var button := Button.new()
		button.text = "%d  %s" % [_eyes.size() + 1, recording.roles[role].title]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = &"Choice"
		button.add_theme_color_override("font_color", Seat.text_color(Seat.COLORS[recording.roles[role].seat]))
		button.pressed.connect(_watch.bind(role))
		%Eyes.add_child(button)
		_eyes[role] = button


func _fill_score(there: Array[int], score: PackedInt32Array) -> void:
	_shown_score = score
	for old in %Score.get_children():
		old.queue_free()
	for number in there:
		var role := recording.roles[number]
		var line := Label.new()
		line.theme_type_variation = &"HudText"
		line.text = "%s %d" % [role.title, score[role.seat * Tally.COUNTED]]
		line.modulate = Seat.text_color(Seat.COLORS[role.seat])
		%Score.add_child(line)


func _mark_kills() -> void:
	_marked = recording.events.size()
	%Timeline.marks.clear()
	for death in recording.deaths():
		var mark := Timeline.Mark.new()
		var by: int = death[3] if Recording.is_kill(death) else death[2]
		mark.at = death[0]
		mark.color = Seat.text_color(Seat.COLORS[recording.roles[by].seat])
		mark.text = "%s  %s" % [Timeline.clock(death[0] - recording.start), recording.tell(death, stage.arsenal, stage.abilities)]
		%Timeline.marks.append(mark)


func _fill_speeds() -> void:
	var group := ButtonGroup.new()
	for title: String in SPEEDS:
		var button := Button.new()
		button.text = title
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = &"Choice"
		button.button_pressed = SPEEDS[title] == 1.0
		button.disabled = is_match_on
		button.pressed.connect(_set_speed.bind(SPEEDS[title]))
		%Speeds.add_child(button)
	if is_match_on:
		%Speeds.tooltip_text = "Not while you play with friends"


## Their guns and rules, not those that are in use here now.
func _play_by_their_values() -> void:
	var then := Settings.with_values(recording.values)
	stage.tuning = then.movement
	stage.rules = then.match
	for gun in Settings.guns:
		stage.arsenal.append(then[gun.title.to_lower()])
	for ability in Settings.abilities:
		stage.abilities.append(then[ability.title.to_lower()])
	stage.deck = Settings.cards_with(then)
