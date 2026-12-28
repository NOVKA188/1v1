class_name Generator
extends Chore
## A generator that somebody has to start. That takes a while in which they have to stay next to
## it, and everybody around can hear it. More people are faster, and if nobody is there it goes
## back again.

const SECONDS := 8.0
## Everybody else who helps adds that much.
const MORE_HANDS := 0.5
const GOES_BACK := 0.33
## While somebody starts it, it is heard this far away, in metres, once in so many seconds.
const NOISE := 20.0
const TURNS := 1.5

var _wheel_part: MeshInstance3D
var _sign: MeshInstance3D
var _light: OmniLight3D
var _ring: MeshInstance3D
var _starts: AudioStreamPlayer3D
var _runs: AudioStreamPlayer3D
var _next_noise := 0.0
var _pace := 0.0
var _is_turning := false


func _init(what: ErrandPlan.Job) -> void:
	super(what)
	var size := ErrandPlan.GENERATOR
	_wheel_part = PlainShapes.wheel(self, 0.4, 0.12, Vector3(-0.5, 0.62, size.z + 0.07), PlainShapes.painted(STEEL))
	_wheel_part.rotation.x = PI * 0.5
	PlainShapes.box(_wheel_part, Vector3(0.62, 0.1, 0.13), Vector3.ZERO, PlainShapes.painted(DARK))
	PlainShapes.box(self, Vector3(0.62, 0.62, 0.05), Vector3(0.5, 0.62, size.z + 0.03), PlainShapes.painted(DARK))
	_sign = PlainShapes.box(self, Vector3(0.42, 0.14, 0.04), Vector3(0.5, 0.78, size.z + 0.07), PlainShapes.shining(TO_DO))
	PlainShapes.wheel(self, 0.09, 0.7, Vector3(0.75, size.y + 0.35, 0.3), PlainShapes.painted(DARK))
	_light = PlainShapes.lamp(self, TO_DO, 5.0, 0.9, Vector3(0.5, 1.0, size.z + 0.6))
	_ring = Rescue.new_ring(TO_DO)
	_ring.position = Vector3(0.0, Rescue.HEIGHT, ErrandPlan.STANDS[ErrandPlan.Kind.GENERATOR])
	add_child(_ring)
	_starts = PlainShapes.voice(self, preload("res://audio/generator_starts.wav"), 0.0, 10.0)
	_runs = PlainShapes.voice(self, preload("res://audio/generator_runs.wav"), -5.0, 7.0)


func step(errand: Errand, living: Array[Fighter], delta: float) -> void:
	if is_done():
		return
	var hands := living.filter(func(who: Fighter) -> bool: return who.burden == null and is_close(who, job.stand(), Rescue.REACH)).size()
	_is_turning = hands > 0
	if not _is_turning:
		progress = maxf(progress - delta / SECONDS * GOES_BACK, 0.0)
		return
	progress = minf(progress + delta / SECONDS * (1.0 + MORE_HANDS * (hands - 1)), 1.0)
	_next_noise -= delta
	if _next_noise <= 0.0:
		_next_noise = TURNS
		errand.heard.emit(job.at, NOISE)
	if progress >= 1.0 and errand.decides:
		errand.turn(self, State.DONE, null, position)


func turn_to(next: State, who: Fighter, at: Vector3, quietly := false) -> void:
	super(next, who, at, quietly)
	_is_turning = false
	progress = 1.0
	_ring.visible = false
	_sign.material_override = PlainShapes.shining(READY)
	_light.light_color = READY
	_runs.play()
	if not quietly:
		Effects.sound(self, job.at + Vector3.UP, preload("res://audio/generator_on.wav"), 0.0)


func _process(delta: float) -> void:
	if _starts.playing != _is_turning:
		_starts.playing = _is_turning
	# It gets faster until it runs by itself.
	_starts.pitch_scale = 0.75 + 0.5 * progress
	var wanted := 14.0 if is_done() else 3.0 + 9.0 * progress if _is_turning else 0.0
	_pace = lerpf(_pace, wanted, 1.0 - exp(-3.0 * delta))
	_wheel_part.rotate_object_local(Vector3.UP, _pace * delta)
	if _ring.visible:
		_ring.set_instance_shader_parameter(&"filled", progress)
