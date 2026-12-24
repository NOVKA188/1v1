extends CanvasLayer
## Shows speed, what each move just gained, and the controls.

const Event := PlayerMover.Event

const ACCENT := Color("f0b445")
const CALLOUT_SECONDS := 1.1
const MAX_CALLOUTS := 3
const NAMES := {
	Event.SLIDE: "Slide",
	Event.SLIDE_JUMP: "Slide jump",
	Event.EDGE: "Edge boost",
	Event.PERFECT_EDGE: "Perfect edge",
	Event.WALL_RUN: "Wall run",
	Event.KICK: "Wall kick",
	Event.JUMP_PAD: "Jump pad",
	Event.SPEED_TILE: "Speed tile",
	Event.DASH: "Dash",
}
## The amount of these is the new speed, not what they added. They say something
## even when they add nothing.
const NEW_SPEED := [Event.WALL_RUN, Event.KICK]

@export var game: Match
@export var player: Player

var _top_speed := 0.0
var _jumped_from := Vector3.INF
var _last_jump := 0.0
var _speed_before := 0.0
## Hops in a row, the speed they started from and the callout that counts them.
var _hops := 0
var _hops_from := 0.0
var _hop_label: Label
## The key list as written in the scene, before the keys' names are put in.
var _key_texts := {}

@onready var _speed: Label = %Speed
@onready var _bar: ProgressBar = %Bar
@onready var _records: Label = %Records
@onready var _callouts: VBoxContainer = %Callouts
@onready var _controls: Control = %Controls
@onready var _fps: Label = %Fps


func _ready() -> void:
	player.happened.connect(_on_happened)
	player.spawned.connect(_on_spawned)
	for label: Label in _controls.find_children("*", "Label"):
		_key_texts[label] = label.text
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("key_list"):
		Settings.change(Settings.options, &"show_controls", not Settings.options.show_controls)


func _physics_process(_delta: float) -> void:
	_speed_before = player.state.lasting(player.state.flat_speed())
	_top_speed = maxf(_top_speed, _speed_before)
	# Numbers that change every frame are a blur. Ten times a second is readable.
	if Engine.get_physics_frames() % (Engine.physics_ticks_per_second / 10) == 0:
		_speed.text = "%.1f" % player.state.flat_speed()
		_records.text = "Top %.1f     Last jump %.1f m" % [_top_speed, _last_jump]
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _process(_delta: float) -> void:
	_bar.value = player.state.flat_speed()
	var fast := player.state.flat_speed() > Settings.tuning.run_speed + 0.3
	_bar.modulate = ACCENT if fast else Color.WHITE


func _on_happened(event: Event, amount: float) -> void:
	match event:
		Event.JUMP, Event.SLIDE_JUMP, Event.KICK, Event.JUMP_PAD:
			_jumped_from = player.state.position
			_hops = 0
			_hops_from = player.state.flat_speed()
		Event.HOP:
			_jumped_from = player.state.position
			_count_hop()
		Event.LAND:
			if _jumped_from != Vector3.INF:
				var flight := player.state.position - _jumped_from
				_last_jump = Vector2(flight.x, flight.z).length()
			_jumped_from = Vector3.INF

	if event in NEW_SPEED:
		_call_out(NAMES[event], amount - _speed_before)
	elif event == Event.JUMP_PAD:
		_call_out(NAMES[event], 0.0)
	elif NAMES.has(event) and amount >= 0.5:
		_call_out(NAMES[event], amount, event == Event.PERFECT_EDGE)


## One callout counts a whole chain of hops and the speed they gained together.
func _count_hop() -> void:
	_hops += 1
	if is_instance_valid(_hop_label):
		_hop_label.free()
	_hop_label = _call_out(
			"1 hop" if _hops == 1 else "%d hops" % _hops,
			player.state.flat_speed() - _hops_from)


func _call_out(what: String, gained: float, special := false) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HudCallout"
	label.text = "%s  +%.1f" % [what, gained] if gained >= 0.5 else what
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if special:
		label.modulate = ACCENT
	_callouts.add_child(label)
	if _callouts.get_child_count() > MAX_CALLOUTS:
		_callouts.get_child(0).free()

	var fade := label.create_tween()
	fade.tween_interval(CALLOUT_SECONDS * 0.6)
	fade.tween_property(label, "modulate:a", 0.0, CALLOUT_SECONDS * 0.4)
	fade.tween_callback(label.queue_free)
	return label


func _on_spawned() -> void:
	_top_speed = 0.0
	_last_jump = 0.0
	_jumped_from = Vector3.INF
	_hops = 0


func _on_settings_changed() -> void:
	_controls.visible = Settings.options.show_controls
	_bar.max_value = Settings.tuning.soft_cap
	%RunMark.anchor_left = Settings.tuning.run_speed / Settings.tuning.soft_cap
	%RunMark.anchor_right = %RunMark.anchor_left
	for label: Label in _key_texts:
		label.text = Settings.keys.fill_in(_key_texts[label])
