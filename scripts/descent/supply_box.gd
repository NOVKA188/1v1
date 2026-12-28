class_name SupplyBox
extends HealthPack
## Shots or health on a floor below. There is only one of each, and it is for whoever takes it.

## As many boxes of shots as somebody can carry for each gun.
const MOST := 3
const SHOTS := Color("ffc53d")
const TIPS := Color("fff1c9")

var kind := FloorPlan.Supply.AMMO


func _init(what: FloorPlan.Supply) -> void:
	kind = what
	width = 1.0


func _ready() -> void:
	super()
	if kind == FloorPlan.Supply.AMMO:
		_taken.stream = load("res://audio/ammo_box.wav")
		_show_shots()


## Nobody brings another one.
func go_away(ago := 0.0) -> void:
	super(ago)
	wait_left = INF
	_ring.visible = false


## Another one lies there after all.
func come_back() -> void:
	renew()
	_ring.visible = true


func is_there() -> bool:
	return wait_left == 0.0


func _helps(fighter: Fighter) -> bool:
	return fighter.restock(MOST) if kind == FloorPlan.Supply.AMMO else super(fighter)


## Three of them side by side instead of the cross.
func _show_shots() -> void:
	for part in _cross.get_children():
		part.free()
	for i in 3:
		var x := (i - 1) * 0.2
		var case := CylinderMesh.new()
		case.top_radius = 0.075
		case.bottom_radius = 0.075
		case.height = 0.3
		_add_shape(case, Vector3(x, -0.04, 0.0), SHOTS)
		var tip := CylinderMesh.new()
		tip.top_radius = 0.02
		tip.bottom_radius = 0.065
		tip.height = 0.14
		_add_shape(tip, Vector3(x, 0.18, 0.0), TIPS)


func _add_shape(mesh: PrimitiveMesh, at: Vector3, color: Color) -> void:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.position = at
	shape.material_override = ShaderMaterial.new()
	shape.material_override.shader = PLAIN_SHADER
	shape.material_override.set_shader_parameter("color", color)
	_cross.add_child(shape)
