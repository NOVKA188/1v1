class_name GunCard
extends PanelContainer
## One gun on the menu's page where you choose three of them, or one of the blades, of which
## you choose one: how it looks, what it is good for, and a button for each place you can
## put it in.

const PICTURE := Vector2(0.0, 78.0)
## The gun turns this far to both sides, in radians, and this fast.
const SWING := 0.5
const PACE := 0.7
const TILT := 0.22
## Empty space around the gun, as a share of its length.
const MARGIN := 1.12
const UNUSED := 0.62

var gun: Gun
var places: Array[Button] = []

var _model: GunModel
var _camera := Camera3D.new()
var _view := SubViewport.new()
var _numbers := Label.new()
var _time := 0.0


func _init(shown: Gun) -> void:
	gun = shown
	theme_type_variation = &"Box"
	size_flags_horizontal = SIZE_EXPAND_FILL
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	add_child(lines)
	lines.add_child(_picture())
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	lines.add_child(words)

	var title := Label.new()
	title.text = gun.title
	title.add_theme_color_override("font_color", gun.color.lerp(Color.WHITE, 0.25))
	words.add_child(title)
	for label: Label in [_line(gun.role), _numbers]:
		label.theme_type_variation = &"Dim"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		words.add_child(label)
	words.get_child(1).size_flags_vertical = SIZE_EXPAND_FILL
	lines.add_child(_buttons())


func _ready() -> void:
	Settings.changed.connect(_show)
	_show()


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
	frame.custom_minimum_size = PICTURE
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


func _buttons() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for place in (1 if gun is Blade else Loadout.SIZE):
		var button := Button.new()
		button.theme_type_variation = &"Choice"
		button.toggle_mode = true
		button.clip_text = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(_put_in.bind(place))
		row.add_child(button)
		places.append(button)
	return row


func _put_in(place: int) -> void:
	if gun is Blade:
		Settings.change(Settings.loadout, &"blade", gun.title)
	else:
		Settings.change(Settings.loadout, &"guns", Settings.loadout.with(gun.title, place))
	_show()


func _show() -> void:
	_numbers.text = _sum_up()
	var used := false
	for place in places.size():
		var is_here := (Settings.loadout.blade if gun is Blade else Settings.loadout.guns[place]) == gun.title
		places[place].set_pressed_no_signal(is_here)
		places[place].text = Settings.keys.fill_in("{all knife}" if gun is Blade else "{gun_%d}" % (place + 1))
		used = used or is_here
	self_modulate.a = 1.0 if used else UNUSED


func _sum_up() -> String:
	var blade := gun as Blade
	if blade:
		return Settings.keys.fill_in("%d damage a %s, %s from behind, %s/\u2060s, reaches %s m. A heavy strike with {zoom}: %d after %s s. {all knife} again %s." % [
				blade.damage, blade.attack, _short(blade.damage * blade.behind_bonus), _short(blade.fire_rate),
				_short(blade.reach), blade.heavy_damage, _short(blade.heavy_delay), blade.trick])
	var many: int = gun.pellets if gun is RayGun else 1
	var head: float = gun.head_bonus if gun is RayGun else 1.0
	# The sign after the stroke keeps a line from breaking there.
	return "%s%d damage%s, %s/\u2060s, %d shots, %s s to load%s" % [
			"%d × " % many if many > 1 else "", gun.damage, ", %s to the head" % _short(gun.damage * head) if head > 1.0 else "",
			_short(gun.fire_rate), gun.shots, _short(gun.reload_time), " each" if gun.loads_singly else ""]


func _short(number: float) -> String:
	return ("%.2f" % number).trim_suffix("0").trim_suffix(".0").trim_suffix(".")


func _line(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
