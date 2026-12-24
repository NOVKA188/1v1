class_name GunModel
extends Node3D
## How a gun looks: a few plain shapes. The hand holds it at the origin and it
## points along -z.

const FLASH_SECONDS := 0.045

## Off for the gun in the hands of your own shadow.
var can_flash := true

var _flash: MeshInstance3D
var _flash_left := 0.0

@onready var _parts: Array[Node] = find_children("*", "MeshInstance3D")
@onready var _muzzle: Node3D = find_child("Muzzle")


func _ready() -> void:
	# A diamond, long side forward.
	var diamond := SphereMesh.new()
	diamond.radius = 0.06
	diamond.height = 0.12
	diamond.radial_segments = 4
	diamond.rings = 1
	var material := ShaderMaterial.new()
	material.shader = _parts[0].material_override.shader
	_flash = MeshInstance3D.new()
	_flash.mesh = diamond
	_flash.material_override = material
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	_muzzle.add_child(_flash)
	_parts.append(_flash)


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash.visible = false
		set_process(false)


## For a model that follows what its fighter does.
func belong_to(_fighter: Fighter) -> void:
	pass


## The same for one that moves by itself.
func step(_delta: float) -> void:
	pass


## Moves its parts to where they belong between two shots and while it is being loaded.
func work(_state: GunState, _gun: Gun) -> void:
	pass


## Where the left hand helps out, seen from where the model was put. Vector3.INF while
## it is free.
func helping_hand() -> Vector3:
	return Vector3.INF


## How far the left hand has come to help, from 0 to 1.
func help() -> float:
	return 0.0


## The space it takes up, for a picture of it.
func extent() -> AABB:
	var all := AABB()
	for part: MeshInstance3D in find_children("*", "MeshInstance3D"):
		var at := part.transform
		var above := part.get_parent()
		var is_shown := part.visible
		while above != self:
			at = above.transform * at
			is_shown = is_shown and above.visible
			above = above.get_parent()
		if not is_shown:
			continue
		var box := at * part.mesh.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all


## Where the hand is, seen from where the model was put.
func hand() -> Vector3:
	return Vector3.ZERO


## The flash of a shot, in a pale shade of the gun's own colour.
func flash(gun: Gun) -> void:
	_flash.material_override.set_shader_parameter(&"color", gun.color.lerp(Color.WHITE, 0.55))
	_flash.visible = can_flash
	_flash.rotation.z = randf_range(0.0, PI)
	_flash.scale = Vector3(1.0, 1.0, 2.2) * randf_range(0.8, 1.1) * lerpf(0.8, 1.7, gun.heft)
	_flash_left = FLASH_SECONDS
	set_process(true)


## Where shots come out.
func muzzle() -> Vector3:
	return _muzzle.global_position


## Draws the gun in front of everything, for your own hands. The zoom makes it
## that much bigger on screen than the camera would.
func show_close_up(zoom: float) -> void:
	for part: MeshInstance3D in _parts:
		part.set_instance_shader_parameter(&"close_up", zoom)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func cast_shadows(how: GeometryInstance3D.ShadowCastingSetting) -> void:
	for part: MeshInstance3D in _parts:
		if part != _flash:
			part.cast_shadow = how
