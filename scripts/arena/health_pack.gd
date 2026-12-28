@tool
class_name HealthPack
extends Node3D
## Gives health to whoever touches it, and comes back after a while. The ring on
## the floor fills up until then, so everybody can see how long it takes.

signal taken(by: Fighter)
## Somebody took it, here or in the game of a friend.
signal gone

const GROUP := &"health_packs"
const RING_SHADER := preload("res://scripts/arena/health_pack_ring.gdshader")
const PLAIN_SHADER := preload("res://scripts/guns/gun_model.gdshader")
const THICKNESS := 0.04
const TURN := 1.6
## Seconds after which the sound of it comes too late.
const STILL_HEARD := 1.0
const BOB := 0.05

## In percent of the health everybody starts with.
@export_range(5.0, 200.0, 5.0, "suffix:%") var amount := 50.0
## It never fills anybody up beyond this, counted the same way.
@export_range(100.0, 200.0, 5.0, "suffix:%") var most := 100.0
@export_range(1.0, 120.0, 1.0, "suffix:s") var back_after := 20.0
@export_range(0.5, 3.0, 0.1, "suffix:m") var width := 1.1:
	set(value):
		width = value
		_rebuild()

## Seconds until it is back. 0 while it is there, and INF if it never comes back.
var wait_left := 0.0

var _ring: MeshInstance3D
var _cross: Node3D
var _taken := AudioStreamPlayer3D.new()
var _back := AudioStreamPlayer3D.new()
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_ring = MeshInstance3D.new()
	_cross = Node3D.new()
	_taken.stream = preload("res://audio/heal.wav")
	_taken.volume_db = -8.0
	_taken.max_db = _taken.volume_db
	_back.stream = preload("res://audio/heal_back.wav")
	_back.volume_db = -14.0
	_back.max_db = _back.volume_db
	_back.unit_size = 20.0
	for part: Node3D in [_ring, _cross, _taken, _back]:
		add_child(part, false, Node.INTERNAL_MODE_BACK)
	_rebuild()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not visible:
		return
	if wait_left > 0.0:
		wait_left -= delta
		if wait_left <= 0.0:
			renew()
			_back.play()
		return
	for fighter: Fighter in Nearby.all(Fighter.GROUP, self):
		if _touches(fighter) and _helps(fighter):
			go_away()
			taken.emit(fighter)
			return


func _process(delta: float) -> void:
	_time += delta
	_cross.position.y = width * 0.75 + sin(_time * 2.4) * BOB
	_cross.rotation.y = _time * TURN
	var goal := 0.0 if wait_left > 0.0 else 1.0
	_cross.scale = Vector3.ONE * move_toward(_cross.scale.x, maxf(goal, 0.001), delta * 6.0)
	_cross.visible = _cross.scale.x > 0.01
	_ring.set_instance_shader_parameter(&"filled", 1.0 - maxf(wait_left, 0.0) / back_after)


## Gives them what it has. Returns false if they have no use for it.
func _helps(fighter: Fighter) -> bool:
	return fighter.heal(gain_for(fighter))


## Somebody took it, that many seconds ago.
func go_away(ago := 0.0) -> void:
	wait_left = maxf(back_after - ago, 0.01)
	if ago < STILL_HEARD:
		_taken.play()
	gone.emit()


## Puts it back at once.
func renew() -> void:
	wait_left = 0.0


## How much health this fighter would get from it.
func gain_for(fighter: Fighter) -> float:
	var start := fighter.most_health() / 100.0
	return clampf(start * most - fighter.health, 0.0, start * amount)


func _touches(fighter: Fighter) -> bool:
	var gap := fighter.position - global_position
	return (not fighter.down and Vector2(gap.x, gap.z).length() < width * 0.5 + PlayerMover.RADIUS
			and gap.y > -1.5 and gap.y < width)


func _rebuild() -> void:
	if _ring == null:
		return
	var disc := CylinderMesh.new()
	disc.top_radius = width * 0.5
	disc.bottom_radius = width * 0.5
	disc.height = THICKNESS
	_ring.mesh = disc
	_ring.position.y = THICKNESS * 0.5
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.material_override = ShaderMaterial.new()
	_ring.material_override.shader = RING_SHADER
	_ring.material_override.set_shader_parameter("radius", width * 0.5)

	for bar in _cross.get_children():
		bar.free()
	var white := _painted(Color.WHITE)
	var long := width * 0.62
	var thick := width * 0.2
	for size: Vector3 in [Vector3(long, thick, thick), Vector3(thick, long, thick)]:
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		bar.mesh.size = size
		bar.material_override = white
		_cross.add_child(bar)


func _painted(color: Color) -> Material:
	var look := ShaderMaterial.new()
	look.shader = PLAIN_SHADER
	look.set_shader_parameter("color", color)
	return look
