extends CanvasLayer
## Shows how fast you are and how far you jump, but not on the floors below. There it would only
## take your eyes off the dark.

const Event := PlayerMover.Event

const ACCENT := Color("f0b445")

@export var game: Match
@export var player: Player

## A replay is on, so there is only room for what is about the match.
var gives_way := false

var _top_speed := 0.0
var _jumped_from := Vector3.INF
var _last_jump := 0.0

@onready var _speed: Label = %Speed
@onready var _bar: ProgressBar = %Bar
@onready var _records: Label = %Records
@onready var _fps: Label = %Fps


func _enter_tree() -> void:
	$Screen/Sight.player = player


func _ready() -> void:
	player.happened.connect(_on_happened)
	player.spawned.connect(_on_spawned)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	$Screen/Choice.visibility_changed.connect(_make_room)


func _physics_process(_delta: float) -> void:
	_top_speed = maxf(_top_speed, player.state.lasting(player.state.flat_speed()))
	# Numbers that change every frame are a blur. Ten times a second is readable.
	if Engine.get_physics_frames() % (Engine.physics_ticks_per_second / 10) == 0:
		_speed.text = "%.1f" % player.state.flat_speed()
		_records.text = "Top %.1f     Last jump %.1f m" % [_top_speed, _last_jump]
		_fps.text = "%d fps" % Engine.get_frames_per_second()


func _process(_delta: float) -> void:
	_bar.value = player.state.flat_speed()
	var fast := player.state.flat_speed() > Settings.tuning.run_speed * player.perks.haste + 0.3
	_bar.modulate = ACCENT if fast else Color.WHITE


func give_way(to_replay: bool) -> void:
	gives_way = to_replay
	_make_room()


## Whoever chooses a card is down, and does not need any of this either.
func _make_room() -> void:
	var is_there: bool = not gives_way and not $Screen/Choice.visible
	for part: Control in [%Sight, $Screen/Reveal, $Screen/Rocket, $Screen/Guns, $Screen/Abilities]:
		part.visible = is_there
	$Screen/Meter.visible = is_there and not Settings.rules.is_together()


func _on_happened(event: Event, _amount: float) -> void:
	match event:
		Event.JUMP, Event.HOP, Event.SLIDE_JUMP, Event.KICK, Event.JUMP_PAD:
			_jumped_from = player.state.position
		Event.LAND:
			if _jumped_from != Vector3.INF:
				var flight := player.state.position - _jumped_from
				_last_jump = Vector2(flight.x, flight.z).length()
			_jumped_from = Vector3.INF


func _on_spawned() -> void:
	_top_speed = 0.0
	_last_jump = 0.0
	_jumped_from = Vector3.INF
	# Cards may have made them faster.
	_on_settings_changed()


func _on_settings_changed() -> void:
	_bar.max_value = Settings.tuning.soft_cap * player.perks.haste
	%RunMark.anchor_left = Settings.tuning.run_speed / Settings.tuning.soft_cap
	%RunMark.anchor_right = %RunMark.anchor_left
	_make_room()
