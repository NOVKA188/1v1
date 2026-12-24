extends WorkingModel
## The slide jumps back with every shot. After the last one it stays there, until a new
## magazine is in.

const SLIDE_WAY := 0.075

@onready var _magazine: Node3D = $Held/Magazine
@onready var _magazine_rest := _magazine.position
@onready var _slide: Node3D = $Held/Slide
@onready var _slide_rest := _slide.position
@onready var _hammer: Node3D = $Held/Hammer


func _ready() -> void:
	super()
	_tilt = Vector3(26.0, 12.0, -30.0)


func _show(rested: float, filled: float, loaded: int) -> void:
	_change(_magazine, _magazine_rest, -_magazine.basis.y, filled)
	var back := _between(-0.02, 0.05, 0.12, 0.42, rested)
	if filled < 1.0:
		back = 1.0 - smoothstep(0.9, 0.93, filled)
	elif loaded == 0 and rested > 0.05:
		back = 1.0
	_slide.position = _slide_rest + Vector3.BACK * SLIDE_WAY * back
	_hammer.rotation.x = 0.9 * maxf(back, 0.25)
	if filled > 0.7 and filled < 0.92:
		_hold(_slide.position + Vector3(-0.035, 0.0, 0.05))
