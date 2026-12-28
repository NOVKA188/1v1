class_name PlainShapes
## What the things on the floors below are made of: a few boxes and wheels in plain colours. Those
## of the same colour share what they look like, so the graphics card knows all of it soon, and it
## draws all boxes of the same size and colour at once.

const GLINT := 0.14

static var _boxes: Dictionary[Vector3, BoxMesh] = {}
static var _looks: Dictionary[Color, StandardMaterial3D] = {}
static var _lights: Dictionary[Color, StandardMaterial3D] = {}
static var _glints: Dictionary[Color, StandardMaterial3D] = {}


static func box(under: Node3D, size: Vector3, at: Vector3, look: Material) -> MeshInstance3D:
	if not _boxes.has(size):
		_boxes[size] = BoxMesh.new()
		_boxes[size].size = size
	return shape(under, _boxes[size], at, look)


## It stands on its flat side.
static func wheel(under: Node3D, radius: float, thick: float, at: Vector3, look: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thick
	mesh.radial_segments = 20
	mesh.rings = 1
	return shape(under, mesh, at, look)


static func shape(under: Node3D, mesh: Mesh, at: Vector3, look: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(part)
	return part


## A light without shadows, for whatever is right next to it.
static func lamp(under: Node3D, color: Color, reach: float, energy: float, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.light_specular = 0.0
	light.position = at
	under.add_child(light)
	return light


## Something that can be heard from there. It keeps its volume for so many metres.
static func voice(under: Node3D, stream: AudioStream, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = volume_db
	sound.max_db = volume_db
	sound.unit_size = reach
	under.add_child(sound)
	return sound


static func painted(color: Color) -> StandardMaterial3D:
	if not _looks.has(color):
		_looks[color] = StandardMaterial3D.new()
		_looks[color].albedo_color = color
		_looks[color].metallic_specular = 0.2
	return _looks[color]


## Shows a little in the dark, too, so that somebody finds it.
static func glinting(color: Color) -> StandardMaterial3D:
	if not _glints.has(color):
		_glints[color] = painted(color).duplicate()
		_glints[color].emission_enabled = true
		_glints[color].emission = color
		_glints[color].emission_energy_multiplier = GLINT
	return _glints[color]


## Shines by itself.
static func shining(color: Color) -> StandardMaterial3D:
	if not _lights.has(color):
		_lights[color] = StandardMaterial3D.new()
		_lights[color].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lights[color].albedo_color = color
	return _lights[color]
