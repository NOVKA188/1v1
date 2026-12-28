class_name MainSwitch
extends Chore
## The main switch, as far from the elevator as it gets. It only moves once everything else on the
## floor is done, and it is heavy: the fewer of you pull at it, the longer it takes. With it the
## power is back, and the floor begins to fall away.

## Seconds with everybody there who can stand, and the least of that pace with fewer of them.
const SECONDS := 4.0
const LEAST := 0.35
const GOES_BACK := 0.5
## The colour of its lamp before it moves at all.
const NOT_YET := Color("8c2a20")
const HANDLE := Color("c23a2c")
## Which way its lever points at first and in the end, in radians.
const LEVER := Vector2(-0.8, 0.8)
const LAMP_AT := Vector3(0.0, 2.35, 0.0)

## Everything else is done.
var is_next := false

var _lever := Node3D.new()
var _sign: MeshInstance3D
var _light: OmniLight3D
var _ring: MeshInstance3D
var _moves: AudioStreamPlayer3D
var _is_moving := false


func _init(what: ErrandPlan.Job) -> void:
	super(what)
	var size := ErrandPlan.SWITCH
	PlainShapes.box(self, Vector3(size.x * 0.8, 0.08, size.z * 0.7), Vector3(0.0, size.y + 0.04, 0.0), PlainShapes.painted(DARK))
	_lever.position = Vector3(0.0, size.y + 0.08, 0.1)
	add_child(_lever)
	for side: float in [-1.0, 1.0]:
		PlainShapes.box(_lever, Vector3(0.07, 0.62, 0.1), Vector3(side * 0.24, 0.31, 0.0), PlainShapes.painted(STEEL))
	PlainShapes.box(_lever, Vector3(0.66, 0.1, 0.1), Vector3(0.0, 0.64, 0.0), PlainShapes.glinting(HANDLE))
	PlainShapes.box(self, Vector3(0.1, LAMP_AT.y - size.y, 0.1), Vector3(0.0, (LAMP_AT.y + size.y) * 0.5, -size.z * 0.4), PlainShapes.painted(DARK))
	_sign = PlainShapes.box(self, Vector3(0.5, 0.16, 0.16), LAMP_AT + Vector3.FORWARD * size.z * 0.4, PlainShapes.shining(NOT_YET))
	_light = PlainShapes.lamp(self, NOT_YET, 7.0, 0.5, LAMP_AT)
	_ring = Rescue.new_ring(TO_DO)
	_ring.position = Vector3(0.0, Rescue.HEIGHT, ErrandPlan.STANDS[ErrandPlan.Kind.SWITCH])
	_ring.visible = false
	add_child(_ring)
	_moves = PlainShapes.voice(self, preload("res://audio/switch_loop.wav"), -4.0, 6.0)
	_lever.rotation.x = LEVER.x


func step(errand: Errand, living: Array[Fighter], delta: float) -> void:
	if is_done():
		return
	if errand.is_down_to_switch() != is_next:
		is_next = not is_next
		_ring.visible = is_next
		_shine(TO_DO if is_next else NOT_YET)
	var hands := living.filter(func(who: Fighter) -> bool: return is_close(who, job.stand(), Rescue.REACH)).size() if is_next else 0
	_is_moving = hands > 0
	if not _is_moving:
		progress = maxf(progress - delta / SECONDS * GOES_BACK, 0.0)
		return
	progress = minf(progress + delta / SECONDS * maxf(float(hands) / living.size(), LEAST), 1.0)
	if progress >= 1.0 and errand.decides:
		errand.turn(self, State.DONE, null, position)


func turn_to(next: State, who: Fighter, at: Vector3, quietly := false) -> void:
	super(next, who, at, quietly)
	_is_moving = false
	progress = 1.0
	_ring.visible = false
	_shine(READY)
	if not quietly:
		Effects.sound(self, job.at + Vector3.UP, preload("res://audio/switch_thrown.wav"), 2.0)


func _shine(color: Color) -> void:
	_sign.material_override = PlainShapes.shining(color)
	_light.light_color = color


func _process(_delta: float) -> void:
	if _moves.playing != _is_moving:
		_moves.playing = _is_moving
	_moves.pitch_scale = 0.8 + 0.5 * progress
	_lever.rotation.x = lerpf(LEVER.x, LEVER.y, progress)
	if _ring.visible:
		_ring.set_instance_shader_parameter(&"filled", progress)
