extends Node
## A sound for every move, plus slide and wind noise that follow your speed.

const Event := PlayerMover.Event

## Falls softer than this make no sound.
const QUIET_LANDING := 2.0
const HARD_LANDING := 20.0
const WIND_STARTS := 9.0
const WIND_FULL := 22.0

@onready var _player: Player = get_parent()
@onready var _steps_heard := 0
@onready var _loudest_scrape: float = $SlideLoop.volume_linear
@onready var _loudest_wind: float = $Wind.volume_linear
@onready var _land_volume: float = $Land.volume_linear


func _ready() -> void:
	_player.happened.connect(_on_happened)
	for loop: AudioStreamPlayer in [$SlideLoop, $Wind]:
		loop.volume_linear = 0.0
		loop.play()


func _process(delta: float) -> void:
	var s := _player.state
	var speed := s.velocity.length()

	var scrape := 0.0
	if s.mode == MoveState.Mode.SLIDE:
		scrape = clampf(speed / 14.0, 0.2, 1.0)
		$SlideLoop.pitch_scale = remap(clampf(speed, 4.0, 22.0), 4.0, 22.0, 0.8, 1.25)
	_fade($SlideLoop, scrape * _loudest_scrape, delta * 8.0 * _loudest_scrape)

	var wind := clampf(inverse_lerp(WIND_STARTS, WIND_FULL, speed), 0.0, 1.0)
	$Wind.pitch_scale = lerpf(0.9, 1.3, wind)
	_fade($Wind, wind * _loudest_wind, delta * 3.0 * _loudest_wind)

	if int(_player.steps) != _steps_heard:
		_steps_heard = int(_player.steps)
		if not s.low:
			$Step.play()


func _on_happened(event: Event, amount: float) -> void:
	match event:
		Event.JUMP:
			_play($Jump)
		Event.HOP:
			# Every hop of a good chain sounds a little higher than the last.
			_play($Jump, remap(clampf(_player.state.flat_speed(), 9.0, 20.0), 9.0, 20.0, 1.0, 1.4))
		Event.SLIDE_JUMP:
			_play($Jump, 1.15)
		Event.EDGE:
			_play($Edge)
		Event.PERFECT_EDGE:
			_play($PerfectEdge)
		Event.LAND:
			if amount > QUIET_LANDING:
				var weight := clampf(amount / HARD_LANDING, 0.2, 1.0)
				$Land.volume_linear = _land_volume * weight
				_play($Land, lerpf(1.25, 0.9, weight))
		Event.BUMP:
			$Land.volume_linear = _land_volume * clampf(amount / HARD_LANDING, 0.2, 1.0)
			_play($Land, 1.35)
		Event.SLIDE:
			_play($Slide)
		Event.LATCH:
			_play($Latch)
		Event.WALL_RUN:
			_play($Latch, 1.35)
		Event.KICK:
			_play($Kick)
		Event.JUMP_PAD:
			_play($Pad)
		Event.SPEED_TILE:
			_play($Tile)


## The same sound twice in a row gets tiring, so each one varies a little.
func _play(sound: AudioStreamPlayer, pitch := 1.0) -> void:
	sound.pitch_scale = pitch * randf_range(0.96, 1.04)
	sound.play()


func _fade(sound: AudioStreamPlayer, goal: float, step: float) -> void:
	sound.volume_linear = move_toward(sound.volume_linear, goal, step)
