@tool
class_name DeadlyPlace
extends Node3D
## A part of an arena that nobody gets out of: a drop without an end, lava, or a pool full of
## sharks. Whoever's feet get into it is dead at once.
##
## The origin is the middle of its top side. It draws itself: lava glows, a drop is full of
## clouds, and in a pool fins go round. Leave out any floor below it, and nobody ever sees or
## meets one.

enum Kind { NONE, VOID, LAVA, SHARKS }

const GROUP := &"deadly_places"
const LAVA := preload("res://scripts/arena/lava.gdshader")
const CLOUDS := preload("res://scripts/arena/clouds.gdshader")
const GLOW := preload("res://scripts/arena/arena_pad_glow.gdshader")
## Loaded when they are needed, like the sound of a gate.
const SOUNDS := {
	Kind.VOID: "res://audio/abyss_loop.wav", Kind.LAVA: "res://audio/lava_loop.wav", Kind.SHARKS: "res://audio/water_loop.wav",
}
const LOUDNESS := {Kind.VOID: -9.0, Kind.LAVA: -7.0, Kind.SHARKS: -13.0}
## Metres from which on you can hear it.
const AUDIBLE := 18.0

const LAVA_LIGHT := Color("ff7426")
const CLOUD := Color("fff0e4")
const FOAM := Color("cdebf2")
## Water is drawn like lava, in other colours and with thinner lines.
const WATER := {&"crust": Color("1d4c6b"), &"glow": Color("33718f"), &"hot": Color("74b3c7"), &"plate": 2.7, &"gap": 0.045}
## The same where nobody has changed it for years, and there is no sun.
const OLD_WATER := {&"crust": Color("081113"), &"glow": Color("102023"), &"hot": Color("1f3a3d"), &"plate": 3.4, &"gap": 0.03}
## Lava shines up the walls around it, this many metres high, and throws up embers.
const GLOW_HEIGHT := 2.6
const EMBERS_PER_AREA := 0.4
## The layers of the clouds: how high over the top of the place, and how closed. Whoever is
## in the last one is out of sight.
const LAYERS := [[2.6, 0.36], [1.6, 0.44], [0.6, 0.52], [-0.6, 0.62], [-2.0, 1.2]]
## The sharks swim round along the edge of their pool, that far from it, at this speed in
## m/s. Fewer than three would not be worth it.
const FINS_PER_AREA := 0.01
const SHORE := 1.5
const SWIMS := 3.2
const BEND := 5.0

@export var kind := Kind.VOID
## The height goes down from the origin. Make it a few metres at least, so that nobody
## falls through it between two ticks.
@export var size := Vector3(10.0, 4.0, 10.0)
## How far the clouds go on beyond the place, for a view without an end.
@export var clouds_reach := 0.0
## A drop with nothing in it but the dark.
@export var is_bare := false
## Water that is black.
@export var is_old := false
## What colour the clouds are in the light and in the shade.
@export var clouds_light := Color(1.0, 0.93, 0.87)
@export var clouds_shade := Color(0.8, 0.69, 0.74)

static var _by_space := {}

var _light: OmniLight3D
var _sound: AudioStreamPlayer3D
var _time := 0.0
var _fins: Array[Node3D] = []
var _round := Curve3D.new()


## All of them in an arena, for whoever thinks about moving around in it.
static func in_space(space: RID) -> Array[DeadlyPlace]:
	if not _by_space.has(space):
		var none: Array[DeadlyPlace] = []
		_by_space[space] = none
	return _by_space[space]


func _enter_tree() -> void:
	in_space(get_world_3d().space).append(self)


func _exit_tree() -> void:
	in_space(get_world_3d().space).erase(self)


func _ready() -> void:
	add_to_group(GROUP)
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	if kind == Kind.LAVA:
		_add_sheet(LAVA, 0.0, Vector2(size.x, size.z))
		_add_glow()
		_add_embers()
		_light = OmniLight3D.new()
		_light.light_color = LAVA_LIGHT
		_light.omni_range = maxf(size.x, size.z) * 0.5 + 6.0
		_light.light_specular = 0.0
		_light.position.y = 1.2
		add_child(_light, false, Node.INTERNAL_MODE_BACK)
	elif kind == Kind.VOID and not is_bare:
		for layer: Array in LAYERS:
			var sheet := _add_sheet(CLOUDS, layer[0], Vector2(size.x, size.z) + Vector2.ONE * clouds_reach * 2.0)
			sheet.set_shader_parameter(&"cover", layer[1])
			sheet.set_shader_parameter(&"light", clouds_light)
			sheet.set_shader_parameter(&"shade", clouds_shade)
			if clouds_reach > 0.0:
				sheet.set_shader_parameter(&"ends_at", clouds_reach)
				sheet.set_shader_parameter(&"fades_from", clouds_reach * 0.7)
	elif kind == Kind.SHARKS:
		var water := _add_sheet(LAVA, 0.0, Vector2(size.x, size.z))
		var colors := OLD_WATER if is_old else WATER
		for what: StringName in colors:
			water.set_shader_parameter(what, colors[what])
		_add_fins()
	if Engine.is_editor_hint() or not SOUNDS.has(kind):
		return
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load(SOUNDS[kind])
	_sound.volume_db = LOUDNESS[kind]
	_sound.max_db = LOUDNESS[kind]
	_sound.unit_size = 4.0
	_sound.max_distance = AUDIBLE
	add_child(_sound, false, Node.INTERNAL_MODE_BACK)
	_sound.play()


func _process(delta: float) -> void:
	_time += delta
	if _light:
		_light.light_energy = 2.6 + 0.35 * sin(_time * 2.1) + 0.2 * sin(_time * 5.3)
	for i in _fins.size():
		_swim(i)
	var ears := get_viewport().get_camera_3d() if _sound else null
	if ears:
		# It sounds from wherever it is closest.
		var at := to_local(ears.global_position)
		_sound.position = Vector3(
				clampf(at.x, size.x * -0.5, size.x * 0.5), 0.0, clampf(at.z, size.z * -0.5, size.z * 0.5))


func holds(feet: Vector3) -> bool:
	var inside := to_local(feet)
	return (absf(inside.x) < size.x * 0.5 and absf(inside.z) < size.z * 0.5
			and inside.y < 0.0 and inside.y > -size.y)


## What somebody whose feet are there dies of. They are in the same arena as that node.
static func kind_at(feet: Vector3, near: Node3D) -> Kind:
	for place: DeadlyPlace in Nearby.all(GROUP, near):
		if place.holds(feet):
			return place.kind
	return Kind.NONE


## Whether somebody who falls from there ends in this place, unless a floor catches them.
func lies_below(at: Vector3) -> bool:
	return is_near(at, 0.0)


## The same for anybody who is that many metres closer.
func is_near(at: Vector3, metres: float) -> bool:
	var inside := to_local(at)
	return (absf(inside.x) < size.x * 0.5 + metres and absf(inside.z) < size.z * 0.5 + metres
			and inside.y > -size.y)


func _add_glow() -> void:
	var corners := PackedVector3Array()
	var sides: Array[Vector3] = [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]
	var h := (size * 0.5 - Vector3.ONE * 0.02) * Vector3(1.0, 0.0, 1.0)
	var up := Vector3.UP * GLOW_HEIGHT * 0.5
	for i in 4:
		var a := sides[i] * h
		var b := sides[(i + 1) % 4] * h
		corners.append_array([a - up, b - up, b + up, a - up, b + up, a + up])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var veil := MeshInstance3D.new()
	veil.mesh = mesh
	veil.material_override = ShaderMaterial.new()
	veil.material_override.shader = GLOW
	veil.material_override.set_shader_parameter(&"color", LAVA_LIGHT)
	veil.material_override.set_shader_parameter(&"height", GLOW_HEIGHT)
	veil.material_override.set_shader_parameter(&"strength", 0.85)
	veil.position.y = GLOW_HEIGHT * 0.5
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil, false, Node.INTERNAL_MODE_BACK)


func _add_embers() -> void:
	var ember := BoxMesh.new()
	ember.size = Vector3.ONE * 0.05
	ember.material = StandardMaterial3D.new()
	ember.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.material.albedo_color = LAVA_LIGHT.lerp(Color("ffd060"), 0.5)
	var embers := CPUParticles3D.new()
	embers.mesh = ember
	embers.amount = maxi(roundi(size.x * size.z * EMBERS_PER_AREA), 6)
	embers.lifetime = 3.0
	embers.preprocess = 3.0
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(size.x * 0.48, 0.0, size.z * 0.48)
	embers.direction = Vector3.UP
	embers.spread = 18.0
	embers.gravity = Vector3.UP * 0.35
	embers.initial_velocity_min = 0.5
	embers.initial_velocity_max = 1.4
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.3
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers, false, Node.INTERNAL_MODE_BACK)


func _add_fins() -> void:
	var half := Vector2(size.x, size.z) * 0.5 - Vector2.ONE * SHORE
	var bend := minf(BEND, minf(half.x, half.y))
	var way := Vector2.RIGHT
	for corner: Vector2 in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var next := Vector2(-way.y, way.x)
		_round.add_point(_lying(corner * half - way * bend), Vector3.ZERO, _lying(way * bend * 0.55))
		_round.add_point(_lying(corner * half + next * bend), _lying(next * bend * -0.55))
		way = next
	_round.closed = true
	var foam := BoxMesh.new()
	foam.size = Vector3(0.05, 0.01, 1.5)
	foam.material = StandardMaterial3D.new()
	foam.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.material.albedo_color = FOAM
	for i in maxi(roundi(size.x * size.z * FINS_PER_AREA), 3):
		var fin := Node3D.new()
		var look := Shark.part(Shark.fin_mesh())
		look.position.y = 0.3
		fin.add_child(look)
		for side: float in [-1.0, 1.0]:
			var wake := MeshInstance3D.new()
			wake.mesh = foam
			wake.position = Vector3(side * 0.28, 0.01, 1.0)
			wake.rotation.y = side * 0.3
			fin.add_child(wake)
		add_child(fin, false, Node.INTERNAL_MODE_BACK)
		_fins.append(fin)


## Each of them is a little faster or slower than the next, so they never look like a wheel.
func _swim(number: int) -> void:
	var length := _round.get_baked_length()
	var gone := _time * SWIMS * (0.85 + 0.3 * fposmod(number * 0.618, 1.0)) + length * number / _fins.size()
	var here := _round.sample_baked(fposmod(gone, length))
	var ahead := _round.sample_baked(fposmod(gone + 0.6, length))
	_fins[number].position = here + Vector3.UP * 0.06 * sin(_time * 1.7 + number * 2.1)
	_fins[number].rotation.y = atan2(here.x - ahead.x, here.z - ahead.z)


static func _lying(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)


func _add_sheet(shader: Shader, height: float, extent: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	var plane := PlaneMesh.new()
	plane.size = extent
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = material
	sheet.position.y = height
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The layers are drawn from the lowest to the highest.
	sheet.sorting_offset = height * 10.0
	add_child(sheet, false, Node.INTERNAL_MODE_BACK)
	return material
