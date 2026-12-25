class_name SwapBall
extends Node3D
## The ball of a swap on its way. It only shows where that is.

const SIZE := 0.2
## A piece of its tail every so many ticks.
const EVERY := 2
const TAIL_SECONDS := 0.22
const TAIL := 0.09
## It flies from the eyes, but comes out of the free hand. After this many seconds the two
## ways have met.
const JOIN_TIME := 0.15

var _swap: Swap
var _who: Fighter
var _use: AbilityUse
var _from_hand := Vector3.ZERO
var _ticks := 0
var _last := Vector3.ZERO
var _look := MeshInstance3D.new()


func _init(swap: Swap, who: Fighter, use: AbilityUse) -> void:
	_swap = swap
	_who = who
	_use = use
	var ball := SphereMesh.new()
	ball.radius = SIZE
	ball.height = SIZE * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = swap.color.lerp(Color.WHITE, 0.25)
	_look.mesh = ball
	_look.material_override = material
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)


func _ready() -> void:
	_from_hand = _who.free_hand() - _use.from
	_last = _place()
	global_position = _last
	reset_physics_interpolation()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_who):
		return
	var at := _place()
	# Another game may not have said yet that it met something here.
	at = Trace.line(self, _last, at, _who, 0.0, false).point
	global_position = at
	_ticks += 1
	if _ticks % EVERY == 0:
		Effects.streak(self, _last, at, _swap.color, TAIL, TAIL_SECONDS)
		_last = at


func _place() -> Vector3:
	return _swap.place_after(_use, _use.seconds) + _from_hand * maxf(1.0 - _use.seconds / JOIN_TIME, 0.0)
