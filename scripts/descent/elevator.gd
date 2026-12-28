class_name Elevator
extends Node3D
## The cabin that takes everybody down. It never moves itself: while its gate is shut, the wall
## of a shaft goes by in front of it, and behind that wall one floor is swapped for the next.
##
## Down there it has no power. Once it gets some, it takes a while until it can go on. Its siren
## tells everybody where to run.

## It has arrived, and the gate begins to open.
signal arrived

const GROUP := &"elevators"
const GATE_TIME := 0.7
## Metres that the wall of the shaft goes up on the way, and how thick it is.
const WAY := 34.0
const HEIGHT := RoomPlan.DOOR_HEIGHT
## The shaft covers the whole door for this part of the ride, from and to.
const COVERED := Vector2(0.25, 0.75)
## Whoever is this far inside is on board, in metres from the middle.
const ABOARD := 2.45
const BAR := 0.06
const BARS := 7
const CABIN_LIGHT := Color("ffe2b8")
const CALLS := Color("3ee08a")
const HOLDS := Color("e8604c")
## The light in the cabin with power, and a red one that is left without.
const BRIGHT := 0.9
## The siren gets louder and quieter once in so many seconds, and it is heard on the whole floor.
const SIREN_TURN := 4.0
const SIREN_REACH := 26.0
const EMERGENCY := Color("ff3a28")
const EMERGENCY_GLOW := 0.5
## How quickly the light goes and comes, per second.
const FADES := 5.0

## From 0 while it is shut to 1.
var gate_open := 0.0
## Seconds that the ride takes, and that are left of it. 0 while it stands.
var ride_time := 0.0
var ride_left := 0.0
var has_power := true
## Seconds that it takes to start, and that are left of that. 0 if it does not.
var start_time := 0.0
var start_left := 0.0

var _wants_open := false
var _halves: Array[AnimatableBody3D] = []
var _shaft := Node3D.new()
var _light := OmniLight3D.new()
var _red_light := OmniLight3D.new()
var _lamp_look := StandardMaterial3D.new()
## How bright it is in there, from 0 to 1.
var _glow := 1.0
var _label := Label3D.new()
var _call_light := StandardMaterial3D.new()
var _hum := AudioStreamPlayer3D.new()
var _gate_sound := AudioStreamPlayer3D.new()
var _bell := AudioStreamPlayer3D.new()
var _siren := PlainShapes.voice(self, preload("res://audio/siren_loop.wav"), -5.0, SIREN_REACH)
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_build_cabin()
	_build_gate()
	_build_shaft()
	_light.light_color = CABIN_LIGHT
	_light.omni_range = 7.0
	_light.light_specular = 0.0
	_light.position = Vector3(0.0, HEIGHT - 0.5, 0.0)
	add_child(_light)
	_red_light.light_color = EMERGENCY
	_red_light.omni_range = 6.0
	_red_light.light_specular = 0.0
	_red_light.light_energy = 0.0
	_red_light.position = Vector3(0.0, HEIGHT - 0.6, 1.8)
	add_child(_red_light)
	_label.position = Vector3(0.0, HEIGHT - 0.42, -2.36)
	_label.font_size = 96
	_label.pixel_size = 0.004
	_label.modulate = Color("ffb27a")
	_label.shaded = false
	add_child(_label)
	for sound: Array in [[_hum, "res://audio/elevator_loop.wav", -10.0], [_gate_sound, "res://audio/elevator_gate.wav", -6.0], [_bell, "res://audio/elevator_bell.wav", -4.0]]:
		sound[0].stream = load(sound[1])
		sound[0].volume_db = sound[2]
		sound[0].max_db = sound[2]
		sound[0].unit_size = 12.0
		sound[0].position = Vector3(0.0, 2.0, -2.0)
		add_child(sound[0])
	_siren.position = Vector3(0.0, HEIGHT, -4.0)


## The number of the floor that it goes to, or stands at.
func show_floor(number: int) -> void:
	_label.text = "-%d" % number if number > 0 else ""


## Takes that many seconds until the gate opens again.
func ride(seconds: float) -> void:
	has_power = true
	start_left = 0.0
	_siren.stop()
	_wants_open = false
	if gate_open > 0.0:
		_gate_sound.play()
	ride_time = seconds
	ride_left = seconds
	_hum.pitch_scale = 1.0
	_hum.play()


func is_riding() -> bool:
	return ride_left > 0.0


## How much of the ride is over, from 0 to 1.
func progress() -> float:
	return 1.0 - ride_left / ride_time if ride_time > 0.0 else 1.0


## Nobody can see the floor right now, so it can be swapped.
func is_covered() -> bool:
	return is_riding() and progress() > COVERED.x and progress() < COVERED.y


## Something takes the last of its power away.
func lose_power() -> void:
	has_power = false
	_glow = 1.0
	Effects.sound(self, Vector3(0.0, 2.0, -1.0), preload("res://audio/lights_out.wav"), 0.0)


## There is power again. It takes so many seconds until it can go on, or no time worth waiting for.
func start_up(seconds: float) -> void:
	has_power = true
	start_time = maxf(seconds, 0.01)
	start_left = start_time
	_hum.pitch_scale = 0.4
	_hum.play()
	_siren.play()


## How loud the siren is after so many seconds, from 0 to 1.
static func swell(seconds: float) -> float:
	return 0.5 - 0.5 * cos(TAU * seconds / SIREN_TURN)


## How bright it is in there right now, from 0 to 1.
func light() -> float:
	return clampf(_glow, 0.0, 1.0)


func is_starting() -> bool:
	return start_left > 0.0


## Everybody can go, and it waits.
func call_back(on: bool) -> void:
	_call_light.albedo_color = CALLS if on else HOLDS
	if on:
		_bell.play()


static func holds(at: Vector3) -> bool:
	return absf(at.x) < ABOARD and absf(at.z) < ABOARD


func open() -> void:
	_wants_open = true
	_gate_sound.play()


func _physics_process(delta: float) -> void:
	_time += delta
	if ride_left > 0.0:
		ride_left = maxf(ride_left - delta, 0.0)
		if ride_left == 0.0:
			_hum.stop()
			_bell.play()
			open()
			arrived.emit()
	if start_left > 0.0:
		start_left = maxf(start_left - delta, 0.0)
		_hum.pitch_scale = lerpf(1.0, 0.4, start_left / start_time)
		if start_left == 0.0:
			_hum.stop()
			call_back(true)
	gate_open = move_toward(gate_open, 1.0 if _wants_open else 0.0, delta / GATE_TIME)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_halves[i].position.x = side * (RoomPlan.DOOR * 0.25 + smoothstep(0.0, 1.0, gate_open) * RoomPlan.DOOR * 0.5)
	_move_shaft()
	_shine(delta)


## It starts and stops softly.
func _move_shaft() -> void:
	_shaft.visible = is_riding()
	if is_riding():
		_shaft.position.y = -WAY + smoothstep(0.02, 0.98, progress()) * (WAY + HEIGHT)


## On the way the light is not quite even, and while it starts it comes and goes.
func _shine(delta: float) -> void:
	var wanted := 1.0 if has_power else 0.0
	if is_riding():
		wanted += 0.13 * sin(_time * 17.0) * sin(_time * 7.3)
	elif is_starting():
		wanted = (1.0 - start_left / start_time) * (0.6 + 0.4 * signf(sin(_time * 23.0) + sin(_time * 7.1)))
	_glow = lerpf(_glow, wanted, 1.0 - exp(-FADES * delta))
	_light.light_energy = BRIGHT * _glow
	_red_light.light_energy = EMERGENCY_GLOW * (1.0 - clampf(_glow, 0.0, 1.0))
	_lamp_look.albedo_color = CABIN_LIGHT * (0.06 + 0.94 * clampf(_glow, 0.0, 1.0))


# --- What it is made of ---------------------------------------------------


func _block(under: Node3D, at: Vector3, size: Vector3, color: Color) -> ArenaBlock:
	var block := RoomPiece.new(at, size, color).to_block()
	under.add_child(block)
	return block


func _build_cabin() -> void:
	var painter := ArenaPainter.new()
	var wall := Color("6b6257")
	var ground := _block(painter, Vector3(0.0, -0.5, 0.25), Vector3(7.0, 0.5, 6.5), Color("4b4741"))
	ground.pattern = ArenaBlock.Pattern.BOARDS
	ground.accent = Color("38342f")
	_block(painter, Vector3(0.0, HEIGHT, 0.0), Vector3(7.0, 0.5, 7.0), Color("443f39"))
	for part: Array in [[Vector3(-3.0, 0.0, 0.25), Vector3(1.0, HEIGHT, 6.5)], [Vector3(3.0, 0.0, 0.25), Vector3(1.0, HEIGHT, 6.5)],
			[Vector3(0.0, 0.0, 3.0), Vector3(5.0, HEIGHT, 1.0)]]:
		var side := _block(painter, part[0], part[1], wall)
		side.pattern = ArenaBlock.Pattern.BEAMS
		side.accent = Color("4c453d")
	for side: float in [-1.0, 1.0]:
		_block(painter, Vector3(side * 2.0, 0.0, -2.55), Vector3(1.0, HEIGHT, 0.3), wall)
	_block(painter, Vector3(0.0, HEIGHT - 0.7, -2.55), Vector3(3.0, 0.7, 0.3), wall)
	add_child(painter)
	var lamp := MeshInstance3D.new()
	lamp.mesh = BoxMesh.new()
	lamp.mesh.size = Vector3(1.2, 0.06, 1.2)
	lamp.position.y = HEIGHT - 0.03
	_lamp_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.material_override = _lamp_look
	add_child(lamp)
	PlainShapes.box(self, Vector3(0.5, 0.1, 0.06), Vector3(0.0, HEIGHT - 0.35, 2.46), PlainShapes.shining(EMERGENCY))
	# Next to the door, so it can be seen from inside and from the first room.
	_call_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_call_light.albedo_color = HOLDS
	for z: float in [-2.38, -3.54]:
		var button := MeshInstance3D.new()
		button.mesh = BoxMesh.new()
		button.mesh.size = Vector3(0.16, 0.16, 0.05)
		button.position = Vector3(1.75, 1.3, z)
		button.material_override = _call_light
		add_child(button)


## Two halves made of bars. Nothing gets through, but everybody can see what is behind.
func _build_gate() -> void:
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("8a8378")
	look.metallic_specular = 0.2
	for i in 2:
		var half := AnimatableBody3D.new()
		half.sync_to_physics = false
		half.collision_layer = PlayerMover.WORLD_LAYER
		half.position = Vector3(0.0, 0.0, -2.86)
		var wide := RoomPlan.DOOR * 0.5
		var solid := CollisionShape3D.new()
		solid.shape = BoxShape3D.new()
		solid.shape.size = Vector3(wide, HEIGHT, 0.2)
		solid.position.y = HEIGHT * 0.5
		half.add_child(solid)
		for bar in BARS:
			var x := lerpf(-wide * 0.5 + BAR * 0.5, wide * 0.5 - BAR * 0.5, bar / (BARS - 1.0))
			_add_bar(half, Vector3(x, HEIGHT * 0.5, 0.0), Vector3(BAR, HEIGHT, BAR), look)
		for y: float in [0.1, 1.2, HEIGHT - 0.75]:
			_add_bar(half, Vector3(0.0, y, 0.0), Vector3(wide, BAR, BAR * 0.8), look)
		_halves.append(half)
		add_child(half)


func _add_bar(half: Node3D, at: Vector3, size: Vector3, look: Material) -> void:
	var bar := MeshInstance3D.new()
	bar.mesh = BoxMesh.new()
	bar.mesh.size = size
	bar.position = at
	bar.material_override = look
	half.add_child(bar)


## A long wall with a lamp every few metres. It is only there to be looked at.
func _build_shaft() -> void:
	var painter := ArenaPainter.new()
	for part: RoomPiece in _parts_of_shaft():
		painter.add_child(part.to_block())
	_shaft.add_child(painter)
	_shaft.position.z = -3.3
	_shaft.hide()
	add_child(_shaft)


func _parts_of_shaft() -> Array[RoomPiece]:
	var parts: Array[RoomPiece] = []
	var wall := RoomPiece.new(Vector3.ZERO, Vector3(5.0, WAY, 0.2), Color("4a4540")).with_pattern(ArenaBlock.Pattern.SLABS, Color("332f2b"))
	wall.solid = false
	parts.append(wall)
	var y := 3.0
	while y < WAY - 1.0:
		parts.append(RoomPiece.new(Vector3(0.0, y, 0.12), Vector3(1.8, 0.16, 0.06), Color("ffcf8a")).as_light(0.9))
		y += 5.0
	return parts
