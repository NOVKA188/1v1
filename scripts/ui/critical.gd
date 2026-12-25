extends ColorRect
## Turns the screen red while you are almost dead, and the more so the less health is left.
## It swells and fades like a slow heartbeat.

## Below this much health.
const CRITICAL := 20.0
## How red it is right below that, as a share of how red it gets in the end.
const LEAST := 0.6
const FADE_SECONDS := 0.3
const BEATS_A_SECOND := 1.2
## This share of it comes and goes with each beat.
const SWELL := 0.3

var strength := 0.0

var _beat := 0.0

@onready var _player: Fighter = owner.player


func _process(delta: float) -> void:
	strength = move_toward(strength, _danger(), delta / FADE_SECONDS)
	visible = strength > 0.0
	_beat = fposmod(_beat + delta * BEATS_A_SECOND, 1.0) if visible else 0.0
	modulate.a = strength * (1.0 - SWELL * (0.5 - 0.5 * cos(_beat * TAU)))


func _danger() -> float:
	if _player.down or _player.health >= CRITICAL:
		return 0.0
	return lerpf(1.0, LEAST, _player.health / CRITICAL)
