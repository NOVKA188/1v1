class_name Elevator
extends Node3D
## The cabin that takes everybody down. It never moves itself: while its gate is shut, the wall
## of a shaft goes by in front of it, and behind that wall one floor is swapped for the next.
##
## Down there it has no power. Once it gets some, it can go on at once, and its siren tells everybody
## where to run.
##
## Nobody can get hurt on the way, and on most rides nobody can be quite sure of that.

## It has arrived, and the gate begins to open.
signal arrived
## Everybody on board feels it, from 0 to 1.
signal jolted(strength: float)

## What happens on the way: nothing, it hangs in the dark while something is at the gate, something
## runs over its roof, it hangs right in front of somebody, or the wall of the shaft ends.
enum Ride { CALM, STUCK, STEPS, SOMEBODY, PAST_IT }

const GROUP := &"elevators"
const GATE_TIME := 0.7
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
const BRIGHT := 0.65
## The siren gets louder and quieter once in so many seconds, and it is heard on the whole floor.
const SIREN_DB := -13.0
const SIREN_TURN := 4.0
const SIREN_REACH := 26.0
const EMERGENCY := Color("ff3a28")
const EMERGENCY_GLOW := 0.5
## How high it hums while it waits, as a share.
const IDLES := 0.6
## How quickly the light goes and comes, per second.
const FADES := 5.0
## It hangs in the shaft for this part of the ride, from and to, so the ride takes that many seconds
## longer. Somebody who is there can be seen for this part of it.
const HANGS := Vector2(0.38, 0.68)
const HANGS_FOR := 2.5
const SEEN := Vector2(0.46, 0.58)
const AT_GATE := Vector3(0.0, 1.6, -2.9)
const GOES_QUICKLY := 26.0
## The light is back a little before it goes on.
const LIGHT_AGAIN := 0.05
## The same where the wall ends: when it hangs there, and how many seconds longer the ride takes. When
## that wakes what is there, and the floors that such a ride can go to, because nobody should expect it
## at once or have to wait for it.
const HANGS_THERE := Vector2(0.38, 0.75)
const HANGS_THERE_FOR := 5.5
const WAKES_IT := 0.47
const GOES_PAST_IT := Vector2i(3, 5)
## When something runs over the roof, and for how many seconds. With its last step it is gone.
const RUNS_AT := 0.32
const RUNS := 1.95
const LAST_STEP := 1.25
const ROOF := preload("res://audio/roof_steps.wav")
const AT_THE_GATE := Unseen.SCRATCHES

## How bright its own light is while its gate is shut and it does not move yet, from 0 to 1.
const HOLDS_STILL := 0.06
## Where it hangs if there is no door, as a share of its way.
const HALFWAY := 0.5

## From 0 while it is shut to 1.
var gate_open := 0.0
## Seconds that the ride takes, and that are left of it. 0 while it stands.
var ride_time := 0.0
var ride_left := 0.0
## Seconds until it begins to move.
var wait_left := 0.0
var has_power := true
var shaft := Shaft.new()
var beyond := Beyond.new(shaft, Shaft.height_at(HALFWAY))

var _what := Ride.CALM
var _progress_before := 0.0
var _wants_open := false
var _halves: Array[AnimatableBody3D] = []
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
var _siren := PlainShapes.voice(self, preload("res://audio/siren_loop.wav"), SIREN_DB, SIREN_REACH)
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_build_cabin()
	_build_gate()
	shaft.position.z = -3.3
	shaft.hide()
	add_child(shaft)
	add_child(beyond)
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


## The first one is always calm. After that each of them comes once, and every run has another order.
static func ride_to(number: int, seed_number: int) -> Ride:
	if number == 1:
		return Ride.CALM
	var chance := RandomNumberGenerator.new()
	chance.seed = hash([seed_number, "rides"])
	var rides: Array = Ride.values()
	rides.erase(Ride.PAST_IT)
	var order: Array[Ride] = []
	while rides:
		order.append(rides.pop_at(chance.randi() % rides.size()))
	order.insert(chance.randi_range(GOES_PAST_IT.x, GOES_PAST_IT.y) - 2, Ride.PAST_IT)
	return order[(number - 2) % order.size()]


## Takes that many seconds until the gate opens again, and so many more if something holds it for a
## moment before it goes down.
func ride(seconds: float, what := Ride.CALM, waits := 0.0) -> void:
	_what = what
	wait_left = waits
	_progress_before = 0.0
	shaft.stranger.hide()
	shaft.tear(what == Ride.PAST_IT)
	beyond.vanish()
	has_power = true
	_siren.stop()
	_wants_open = false
	if gate_open > 0.0:
		_gate_sound.play()
	ride_time = seconds + (HANGS_THERE_FOR if what == Ride.PAST_IT else HANGS_FOR if _stops() else 0.0)
	ride_left = ride_time
	_hum.pitch_scale = 1.0
	_hum.play()
	if holds_still():
		_hum.stop()


func holds_still() -> bool:
	return wait_left > 0.0


func is_riding() -> bool:
	return ride_left > 0.0


## How much of the ride is over, from 0 to 1.
func progress() -> float:
	return 1.0 - ride_left / ride_time if ride_time > 0.0 else 1.0


## Nobody can see the floor right now, so it can be swapped.
func is_covered() -> bool:
	return is_riding() and progress() > COVERED.x and progress() < COVERED.y


func hangs() -> bool:
	return is_riding() and _stops() and progress() > _hangs().x and progress() < _hangs().y


## For which part of the ride, from and to.
func _hangs() -> Vector2:
	return HANGS_THERE if _what == Ride.PAST_IT else HANGS


func _stops() -> bool:
	return _what in [Ride.STUCK, Ride.SOMEBODY, Ride.PAST_IT]


## Not even the light that you carry works.
func is_dark() -> bool:
	return hangs() and progress() < _hangs().y - LIGHT_AGAIN


## Something takes the last of its power away.
func lose_power() -> void:
	has_power = false
	_glow = 1.0
	Effects.sound(self, Vector3(0.0, 2.0, -1.0), preload("res://audio/lights_out.wav"), 0.0)


## There is power again, so it waits for everybody.
func start_up() -> void:
	has_power = true
	_hum.pitch_scale = IDLES
	_hum.play()
	_siren.play()
	call_back(true)


## How loud the siren is after so many seconds, from 0 to 1.
static func swell(seconds: float) -> float:
	return 0.5 - 0.5 * cos(TAU * seconds / SIREN_TURN)


## How bright it is in there right now, from 0 to 1.
func light() -> float:
	return clampf(_glow, 0.0, 1.0)


## Everybody can go, and it waits.
func call_back(on: bool) -> void:
	_call_light.albedo_color = CALLS if on else HOLDS
	if on:
		_bell.play()


func _is_run_over() -> bool:
	return _what == Ride.STEPS and progress() > RUNS_AT and progress() < RUNS_AT + RUNS / ride_time


static func holds(at: Vector3) -> bool:
	return absf(at.x) < ABOARD and absf(at.z) < ABOARD


func open() -> void:
	_wants_open = true
	_gate_sound.play()


func _physics_process(delta: float) -> void:
	_time += delta
	if holds_still():
		wait_left -= delta
		if not holds_still():
			_hum.play()
			_jolt(0.8, 0.0)
	elif ride_left > 0.0:
		ride_left = maxf(ride_left - delta, 0.0)
		_let_it_happen()
		if ride_left == 0.0:
			_hum.stop()
			_bell.play()
			open()
			arrived.emit()
	gate_open = move_toward(gate_open, 1.0 if _wants_open else 0.0, delta / GATE_TIME)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_halves[i].position.x = side * (RoomPlan.DOOR * 0.25 + smoothstep(0.0, 1.0, gate_open) * RoomPlan.DOOR * 0.5)
	shaft.visible = is_riding() and not holds_still()
	if shaft.visible:
		shaft.go_to(_share_of_way())
	_look_beyond()
	_shine(delta)


## It starts and stops softly, unless something stops it: then it hangs in front of the last door
## that it comes by. Where the wall ends, it is as if something held it.
func _share_of_way() -> float:
	var at := progress()
	if not _stops():
		return smoothstep(0.02, 0.98, at)
	var stop := Shaft.share_until(Shaft.DOORS.size() - 1) if _what == Ride.SOMEBODY else HALFWAY
	var hangs_at := _hangs()
	if at < hangs_at.x:
		return stop * (smoothstep(0.0, hangs_at.x, at) if _what == Ride.PAST_IT else pow(at / hangs_at.x, 1.5))
	return lerpf(stop, 1.0, smoothstep(hangs_at.y, 0.98, at))


func _look_beyond() -> void:
	var is_there := shaft.visible and shaft.is_open()
	if is_there != beyond.visible:
		if is_there:
			beyond.appear()
		else:
			beyond.vanish()
	beyond.lamp = light()
	beyond.torch = 0.0 if is_dark() else 1.0


## Whatever begins at a certain point of the ride.
func _let_it_happen() -> void:
	match _what:
		Ride.STUCK, Ride.SOMEBODY:
			if _passes(HANGS.x):
				_hum.stop()
				_jolt(0.8, 0.0)
			elif _passes(HANGS.y):
				_hum.play()
				_jolt(0.4, -5.0)
			elif _passes(SEEN.x) and _what == Ride.STUCK:
				_play(AT_THE_GATE, 4.0)
			elif _passes(SEEN.x):
				shaft.show_stranger()
				_play(preload("res://audio/sting.wav"), -2.0)
			elif _passes(SEEN.y):
				shaft.stranger.hide()
		Ride.STEPS:
			if _passes(RUNS_AT):
				_run_over_roof()
			elif _passes(RUNS_AT + LAST_STEP / ride_time):
				jolted.emit(0.3)
		Ride.PAST_IT:
			if _passes(HANGS_THERE.x):
				_hum.stop()
				_jolt(0.35, -9.0)
			elif _passes(WAKES_IT):
				beyond.wake()
				jolted.emit(0.5)
			elif _passes(HANGS_THERE.y):
				_hum.play()
				_jolt(0.6, -4.0)
	_progress_before = progress()


func _passes(share: float) -> bool:
	return _progress_before < share and progress() >= share


func _jolt(strength: float, volume_db: float) -> void:
	_play(preload("res://audio/cabin_jolts.wav"), volume_db)
	jolted.emit(strength)


func _play(what: AudioStream, volume_db: float) -> void:
	Effects.sound(self, AT_GATE, what, volume_db)


## From one corner to the other.
func _run_over_roof() -> void:
	var corner := Vector3(-1.8, HEIGHT + 0.3, 1.8)
	var steps := Effects.sound(self, corner, ROOF, 3.0)
	steps.create_tween().tween_property(steps, ^"position", corner * Vector3(-1.0, 1.0, -1.0), LAST_STEP)


## On the way the light is not quite even.
func _shine(delta: float) -> void:
	var wanted := 1.0 if has_power else 0.0
	var pace := FADES
	if holds_still():
		wanted = HOLDS_STILL
	elif is_riding():
		wanted += 0.13 * sin(_time * 17.0) * sin(_time * 7.3)
		if hangs() or _is_run_over():
			pace = GOES_QUICKLY
			wanted = 0.0 if is_dark() else 0.55 + 0.45 * signf(sin(_time * 31.0) + 0.7)
	_glow = lerpf(_glow, wanted, 1.0 - exp(-pace * delta))
	_light.light_energy = BRIGHT * _glow
	_red_light.light_energy = 0.0 if holds_still() else EMERGENCY_GLOW * (1.0 - clampf(_glow, 0.0, 1.0))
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
