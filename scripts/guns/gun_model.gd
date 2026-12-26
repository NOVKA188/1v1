class_name GunModel
extends Node3D
## How a gun looks: a few plain shapes. The hand holds it at the origin and it
## points along -z.

## Where your own hand holds a gun, seen from your eyes, and where the elbow is when the hand
## moves around, seen from there. That is also where your own fist is on it.
const IN_YOUR_HAND := Vector3(0.27, -0.265, -0.7)
const ELBOW := Vector3(0.16, -0.42, 0.62)
const FIST := Vector3(0.0, -0.055, 0.03)

## Off for the gun in the hands of your own shadow.
var can_flash := true
## So many pixels are added on each side in the small picture of the kill feed, if it would be
## too thin there to tell what it is.
var stouter := 0.0

var _flash: MuzzleFlash
## What its parts are made of, while they look like something else.
var _own: Dictionary[MeshInstance3D, Material] = {}

@onready var _parts: Array[Node] = find_children("*", "MeshInstance3D")
@onready var _muzzle: Node3D = find_child("Muzzle")


func _ready() -> void:
	_flash = MuzzleFlash.new()
	_muzzle.add_child(_flash)
	_parts.append(_flash)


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


## Shows all of it side by side, so that you can paint it.
func spread_out() -> void:
	pass


## What lies between its two sides, which look the same.
func mirror() -> Plane:
	return Plane(Vector3.RIGHT, 0.0)


## Where the hand is, seen from where the model was put.
func hand() -> Vector3:
	return Vector3.ZERO


## The same for your own fist, which you see the end of.
func fist() -> Vector3:
	return FIST


func elbow() -> Vector3:
	return ELBOW


## For what a figure wears at its hips. Tells where they are, seen from where the model was
## put, and how high above the floor.
func hang(_hips: Transform3D, _height: float) -> void:
	pass


## Whatever cuts goes through the air like a sheet. This is the side that points out of it
## for whoever looks from there. If nothing cuts, it is one from the left to the right.
func side_of_cut(_eye: Vector3) -> Vector3:
	return Vector3.DOWN


func flash(gun: Gun, bullets := 1) -> void:
	if can_flash:
		_flash.burst(gun, 1.0, bullets)


## Everything at once that it only shows while somebody uses it, for so many seconds.
func show_use(gun: Gun, seconds: float) -> void:
	for part: Node3D in find_children("*", "Node3D"):
		part.show()
	_flash.burst(gun, seconds / MuzzleFlash.SECONDS)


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


## All of it looks like that from now on. With null, it looks like itself again.
func turn_into(material: Material) -> void:
	for part: MeshInstance3D in _parts:
		if part != _flash:
			if part not in _own:
				_own[part] = part.material_override
			part.material_override = material if material else _own[part]


## So much is left to see of everything in there, from 0 to 1.
static func fade(there: Node3D, left: float) -> void:
	for part: GeometryInstance3D in there.find_children("*", "GeometryInstance3D", true, false):
		part.transparency = 1.0 - left
