class_name Murk
extends Node3D
## The fog on the floors below. It hides what is further away, takes on the light of the lamp in
## the room that you are in, and glows where you point your light. In an alarm it is red, and so is
## everything else. It is the plainest kind of fog there is, so it costs next to nothing. Nothing
## behind it is drawn at all, which makes up for how big the floors are.

## Where it begins and where it hides everything, in metres, and how quickly it gets thick.
const FROM := 1.0
const TO := 18.0
const CURVE := 0.75
## The same in the hall at the bottom, where somebody big has to be seen from far away.
const FROM_BELOW := 3.0
const TO_BELOW := 40.0
## Once the biggest of them is dead, it lifts until you can see this far, in so many seconds.
const LIFTS_TO := 70.0
const LIFTS_FOR := 3.0
## From this far away not even eyes can be seen any more.
const HIDES := 16.0
## How much of its colour there is without a lamp and right below one.
const DARK := 0.011
const LIT := 0.12
## How far it turns red in an alarm.
const REDDENS := 0.85
## The faint light that is everywhere, and how bright it gets in an alarm while the siren is loud.
const FAINT := Color(0.5, 0.6, 0.85)
const FAINTLY := 0.03
const ALARMING := 0.6
## How much of the light that you carry comes back from it.
const GLOW := 0.05
## Whatever shines by itself so that it can be told apart in any light, such as your gun, is only
## this bright in the dark. So much more it gets from a lamp, from a wall right in front of you,
## and from a shot.
const DIM := 0.14
const BY_LAMP := 0.55
const BY_WALL := 0.2
const BY_SHOT := 0.8
## How quickly it follows the light, per second.
const PACE := 8.0
## The camera sees this much further than the fog lets it, in metres, and what catches the last
## of it stands in between.
const BEYOND := 1.0

## The floor that it lies on, or null while there is none.
var built: BuiltFloor:
	set(floor_there):
		built = floor_there
		lifts = false
		if built and _air:
			_spread()
## The light that you carry.
var torch: Torch
## There is nobody left to be afraid of.
var lifts := false
## How bright all of it is on the screen, which is up to whoever plays, and what is left of that at the
## very end.
var brightness := 1.0:
	set(share):
		brightness = share
		if _air:
			_air.tonemap_exposure = brightness * dims
var dims := 1.0:
	set(share):
		dims = share
		brightness = brightness
## What the skins of all guns and figures take on right now.
var shade := Color.WHITE

var _air: Environment
var _camera: Camera3D
var _saw_as_far := 0.0
var _light := 0.0
var _red := 0.0
## Shines at the camera from ahead and on nothing else. That is what the fog glows from.
var _halo := DirectionalLight3D.new()
## Where nothing is left to see, there still has to be fog.
var _backdrop := MeshInstance3D.new()


func _ready() -> void:
	process_priority = 101
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	_halo.light_cull_mask = 0
	_halo.shadow_enabled = false
	add_child(_halo)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 16
	ball.rings = 8
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color.BLACK
	look.cull_mode = BaseMaterial3D.CULL_FRONT
	ball.material = look
	_backdrop.mesh = ball
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)
	stop()


func begin() -> void:
	_air = get_world_3d().environment
	dims = 1.0
	visible = true
	set_process(_air != null)


func stop() -> void:
	visible = false
	set_process(false)
	_look_through(null)
	if _air:
		_air.tonemap_exposure = 1.0
	_air = null
	_light_up(Color.WHITE)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or built == null:
		return
	_look_through(camera)
	global_position = camera.global_position
	if lifts:
		_air.fog_depth_end = move_toward(_air.fog_depth_end, LIFTS_TO, (LIFTS_TO - TO_BELOW) / LIFTS_FOR * delta)
	_backdrop.scale = Vector3.ONE * (_air.fog_depth_end + BEYOND * 0.5)
	var share := 1.0 - exp(-PACE * delta)
	_light = lerpf(_light, built.light_at(global_position), share)
	_red = lerpf(_red, REDDENS if built.is_alarm else 0.0, share)
	var color := built.plan.theme.fog.lerp(DepthLamp.ALARM, _red) * lerpf(DARK, LIT, _light)
	_air.fog_light_color = color
	_air.background_color = color
	_air.ambient_light_color = FAINT.lerp(DepthLamp.ALARM, _red / REDDENS)
	_air.ambient_light_energy = lerpf(FAINTLY, ALARMING * built.swell, _red / REDDENS)
	_glow_from(camera)
	var tint := Color.WHITE.lerp(built.plan.theme.lamp, _light).lerp(DepthLamp.ALARM, _red * built.swell)
	_light_up(tint * (DIM + BY_LAMP * maxf(_light, _red * built.swell) + _light_of_torch()))


## How thick it is depends on the floor.
func _spread() -> void:
	_air.fog_depth_begin = FROM_BELOW if built.plan.is_bottom() else FROM
	_air.fog_depth_end = _reach()
	_air.fog_depth_curve = CURVE
	_halo.light_color = Torch.COLOR * built.plan.theme.fog
	MonsterBody.set_fog(_air.fog_depth_begin, _air.fog_depth_end, CURVE)


func _reach() -> float:
	return TO_BELOW if built.plan.is_bottom() else TO


## Only your own light, and only as long as you look along it.
func _glow_from(camera: Camera3D) -> void:
	var ahead := -camera.global_basis.z
	var power := 0.0
	if is_instance_valid(torch) and torch.visible:
		power = torch.shines * maxf(ahead.dot(-torch.global_basis.z), 0.0)
	_air.fog_sun_scatter = GLOW * power
	_halo.global_basis = camera.global_basis.orthonormalized().rotated(camera.global_basis.y.normalized(), PI)


func _light_of_torch() -> float:
	return torch.bounces * torch.shines * BY_WALL + torch.flash * BY_SHOT if is_instance_valid(torch) else 0.0


func _light_up(color: Color) -> void:
	shade = color
	RenderingServer.global_shader_parameter_set(&"light_around", color)


## It does not see further than the fog lets it. The last one sees as far as before.
func _look_through(camera: Camera3D) -> void:
	if camera != _camera:
		if is_instance_valid(_camera):
			_camera.far = _saw_as_far
		_camera = camera
		_saw_as_far = camera.far if camera else 0.0
	if camera:
		camera.far = _air.fog_depth_end + BEYOND
