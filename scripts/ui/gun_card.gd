class_name GunCard
extends ChoiceCard
## One gun on the menu's page where you choose three of them, or one of the blades, of which
## you choose one.

## The gun turns this far to both sides, in radians, and this fast.
const SWING := 0.5
const PACE := 0.7
const TILT := 0.22
## Empty space around the gun, as a share of its length.
const MARGIN := 1.12

var gun: Gun

var _model: GunModel
var _camera := Camera3D.new()
var _view := SubViewport.new()
var _time := 0.0


func _init(shown: Gun) -> void:
	gun = shown
	var keys: Array[String] = ["{gun_1}", "{gun_2}", "{gun_3}"]
	if gun is Blade:
		keys = ["{all knife}"]
	super(gun.title, gun.color, gun.role, _picture(), keys)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_model.rotation = Vector3(0.0, sin(_time * PACE) * SWING, 0.0)


## The gun in a small world of its own.
func _picture() -> Control:
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_model = gun.model.instantiate()
	_view.add_child(_model)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.01
	_camera.far = 10.0
	_view.add_child(_camera)

	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.resized.connect(func() -> void: _aim_camera(frame.size))
	frame.add_child(_view)
	return frame


## Guns from their side and a little above, the blade from where its owner sees it.
func _aim_camera(frame: Vector2) -> void:
	if frame.x < 2.0 or frame.y < 2.0:
		return
	var box := _model.extent()
	var is_blade := gun is Blade
	var from := Vector3.BACK if is_blade else Vector3.RIGHT.rotated(Vector3.BACK, TILT)
	var length := box.size.x if is_blade else box.size.z
	_camera.look_at_from_position(box.get_center() + from * 4.0, box.get_center())
	_camera.size = maxf(box.size.y * 1.3, length * MARGIN * frame.y / frame.x)


func _is_at(place: int) -> bool:
	return (Settings.loadout.blade if gun is Blade else Settings.loadout.guns[place]) == gun.title


func _put_at(place: int) -> void:
	if gun is Blade:
		Settings.change(Settings.loadout, &"blade", gun.title)
	else:
		Settings.change(Settings.loadout, &"guns", Settings.loadout.with(gun.title, place))


func _sum_up() -> String:
	var bat := gun as BaseballBat
	if bat:
		return Settings.keys.fill_in("%d damage, throws at %s m/s, %s/\u2060s, reaches %s m. Heavy with {zoom}: %d and %s m/s" % [
				bat.damage, Words.number(bat.push), Words.number(bat.fire_rate), Words.number(bat.reach), bat.heavy_damage,
				Words.number(bat.heavy_push)])
	var blade := gun as Blade
	if blade:
		return Settings.keys.fill_in("%d damage, %s from behind, %s/\u2060s, reaches %s m. Heavy with {zoom}: %d after %s s" % [
				blade.damage, Words.number(blade.damage * blade.behind_bonus), Words.number(blade.fire_rate),
				Words.number(blade.reach), blade.heavy_damage, Words.number(blade.heavy_delay)])
	var many: int = gun.pellets if gun is RayGun else 1
	var head: float = gun.head_bonus if gun is RayGun else 1.0
	var is_alone := Settings.rules.mode == MatchRules.Mode.ABILITIES
	var pace := gun.pace_alone if is_alone else 1.0
	var damage := gun.damage * (gun.might_alone if is_alone else 1.0)
	# The sign after the stroke keeps a line from breaking there.
	return "%s%s damage%s, %s/\u2060s, %d shots, %s s to load%s" % [
			"%d × " % many if many > 1 else "", Words.number(damage), ", %s to the head" % Words.number(damage * head) if head > 1.0 else "",
			Words.number(gun.fire_rate * pace), gun.shots, Words.number(gun.reload_time / pace), " each" if gun.loads_singly else ""]
