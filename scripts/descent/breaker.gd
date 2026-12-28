class_name Breaker
extends Chore
## A big switch on a wall. Whoever comes close throws it. It only holds if all of them on this floor
## are thrown shortly after one another, or all of them fall back.

const REACH := 1.25
const HIGH := 1.35
## How far the lever turns to each side, in radians, and how quickly, per second.
const SWING := 0.85
const PACE := 16.0

var _lever := Node3D.new()
var _sign: MeshInstance3D
var _light: OmniLight3D


func _init(what: ErrandPlan.Job) -> void:
	super(what)
	PlainShapes.box(self, Vector3(0.7, 1.0, 0.16), Vector3(0.0, HIGH, 0.08), PlainShapes.painted(DARK))
	PlainShapes.box(self, Vector3(0.14, 0.62, 0.05), Vector3(0.0, HIGH - 0.08, 0.17), PlainShapes.painted(STEEL))
	_sign = PlainShapes.box(self, Vector3(0.42, 0.1, 0.05), Vector3(0.0, HIGH + 0.38, 0.17), PlainShapes.shining(TO_DO))
	_lever.position = Vector3(0.0, HIGH - 0.08, 0.17)
	_lever.rotation.x = -SWING
	add_child(_lever)
	PlainShapes.box(_lever, Vector3(0.07, 0.07, 0.4), Vector3(0.0, 0.0, 0.2), PlainShapes.painted(STEEL))
	PlainShapes.box(_lever, Vector3(0.34, 0.09, 0.09), Vector3(0.0, 0.0, 0.42), PlainShapes.shining(Color("e8503c")))
	_light = PlainShapes.lamp(self, TO_DO, 5.0, 0.9, Vector3(0.0, HIGH + 0.4, 0.7))


func step(errand: Errand, living: Array[Fighter], _delta: float) -> void:
	if errand.decides and state == State.WAITS and errand.breakers_move():
		if living.any(func(who: Fighter) -> bool: return who.burden == null and is_close(who, job.stand(), REACH)):
			errand.turn(self, State.DONE, null, position)


func turn_to(next: State, who: Fighter, at: Vector3, quietly := false) -> void:
	super(next, who, at, quietly)
	_sign.material_override = PlainShapes.shining(READY if is_done() else TO_DO)
	_light.light_color = READY if is_done() else TO_DO
	if not quietly:
		var sound: AudioStream = preload("res://audio/breaker_on.wav") if is_done() else preload("res://audio/breaker_off.wav")
		Effects.sound(self, job.at + Vector3.UP * HIGH, sound, 2.0)


## Up while it waits, down while it holds.
func _process(delta: float) -> void:
	_lever.rotation.x = lerpf(_lever.rotation.x, SWING if is_done() else -SWING, 1.0 - exp(-PACE * delta))
