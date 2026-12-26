class_name GunPicture
extends SubViewport
## A small picture of a gun as one plain light shape. It is taken once, from the gun's own
## model, so every new gun has one without anybody drawing it.

## Pixels for each metre of a gun, on a screen 900 pixels high. Very short and very long
## guns are drawn a bit bigger and smaller.
const PER_METRE := 74.0
const SHORTEST := 36.0
const LONGEST := 68.0
const TALLEST := 26.0
## More pixels than that, for bigger screens.
const FINE := 2.0
const MARGIN := 1.06

## How big it is meant to be shown.
var shown := Vector2.ZERO

var _gun: Gun
var _model: GunModel


func _init(gun: Gun) -> void:
	_gun = gun
	_model = gun.model.instantiate()
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = UPDATE_ONCE
	add_child(_model)


## Guns from their right side, and a blade with its ring on the right.
func _ready() -> void:
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		part.material_override = light

	var box := _model.extent()
	var is_blade := _gun is Blade
	var area := Vector2(box.size.x if is_blade else box.size.z, box.size.y)
	area = area.max(Vector2(0.01, 0.01))
	var pixels := minf(clampf(area.x * PER_METRE, SHORTEST, LONGEST) / area.x, TALLEST / area.y)
	light.grow = _model.stouter > 0.0
	light.grow_amount = _model.stouter / pixels
	shown = (area * pixels * MARGIN + Vector2.ONE * 2.0 * _model.stouter).ceil()
	size = Vector2i(shown * FINE)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = shown.y / pixels
	camera.near = 0.01
	add_child(camera)
	var middle := box.get_center()
	camera.look_at_from_position(middle + (Vector3.BACK if is_blade else Vector3.RIGHT) * 4.0, middle)
