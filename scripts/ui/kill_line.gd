class_name KillLine
extends PanelContainer
## One line of the kill feed: who, with what, and whom.

const BACK := Color(0.08, 0.095, 0.14, 0.62)
const YOURS := Color(0.13, 0.15, 0.22, 0.88)
const GOLD := Color("ffc53d")
const FAINT := Color(1.0, 1.0, 1.0, 0.7)
const LETTERS := 21
const MARK := Vector2(22.0, 24.0)
const SCOPE := Vector2(26.0, 26.0)
const PLACE := Vector2(26.0, 26.0)
const ROCKET := Vector2(46.0, 18.0)
const LAVA := Color("ff7a2e")
const WATER := Color("6cc7e4")

var age := 0.0


## Nobody did it if they blew themselves up or fell somewhere. Then there is only the one name.
## A gun without a picture is the one that the rockets of a dodgeball match belong to.
func _init(killer: String, killer_color: Color, picture: GunPicture, hit: Hit, victim: String, victim_color: Color, is_yours: bool) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = YOURS if is_yours else BACK
	box.set_corner_radius_all(6)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	if is_yours:
		box.set_border_width_all(2)
		box.border_color = Color(1.0, 1.0, 1.0, 0.9)
	add_theme_stylebox_override("panel", box)

	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	if killer:
		row.add_child(_name(killer, killer_color))
	if picture:
		var shape := TextureRect.new()
		shape.texture = picture.get_texture()
		shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shape.custom_minimum_size = picture.shown
		shape.size_flags_vertical = SIZE_SHRINK_CENTER
		shape.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(shape)
	elif hit.ability:
		row.add_child(_drawn(PLACE, hit.ability.draw_icon.bind(PLACE * 0.5, PLACE.x, FAINT)))
	elif hit.gun:
		row.add_child(_drawn(ROCKET, _draw_rocket))
	if hit.is_unscoped:
		row.add_child(_drawn(SCOPE, _draw_no_scope))
		row.add_child(_name("No scope", GOLD))
	if hit.is_sent_back():
		row.add_child(_drawn(MARK, _draw_sent_back))
	elif hit.is_special:
		row.add_child(_drawn(MARK, _draw_mark.bind(hit.gun is Blade)))
	if hit.place == DeadlyPlace.Kind.VOID:
		row.add_child(_drawn(PLACE, _draw_fall))
	elif hit.place == DeadlyPlace.Kind.LAVA:
		row.add_child(_drawn(PLACE, _draw_lava))
	elif hit.place == DeadlyPlace.Kind.SHARKS:
		row.add_child(_drawn(PLACE, _draw_shark))
	row.add_child(_name(victim, victim_color))


func _name(text: String, color: Color) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HudSmall"
	label.add_theme_font_size_override("font_size", LETTERS)
	label.text = text
	label.modulate = color if color == GOLD else Seat.text_color(color)
	return label


## A little picture. Whoever draws it gets the control to draw on first.
func _drawn(how_big: Vector2, draws: Callable) -> Control:
	var on := Control.new()
	on.custom_minimum_size = how_big
	on.size_flags_vertical = SIZE_SHRINK_CENTER
	on.mouse_filter = MOUSE_FILTER_IGNORE
	on.draw.connect(func() -> void: draws.call(on))
	return on


## On its way to whoever stands on the right.
static func _draw_rocket(on: Control) -> void:
	var nose := PackedVector2Array([Vector2(33.0, 3.5), Vector2(39.5, 5.0), Vector2(46.0, 9.0), Vector2(39.5, 13.0), Vector2(33.0, 14.5)])
	on.draw_colored_polygon(nose, FAINT)
	on.draw_rect(Rect2(9.0, 3.5, 22.0, 11.0), FAINT)
	on.draw_colored_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(7.0, 3.5), Vector2(7.0, 14.5), Vector2(0.0, 18.0)]), FAINT)


## A scope, crossed out.
static func _draw_no_scope(on: Control) -> void:
	var middle := SCOPE * 0.5
	on.draw_arc(middle, 9.5, 0.0, TAU, 32, FAINT, 2.5, true)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		on.draw_line(middle + way * 3.0, middle + way * 12.5, FAINT, 2.0, true)
	on.draw_line(middle + Vector2(-11.0, 11.0), middle + Vector2(11.0, -11.0), GOLD, 3.5, true)


## A small figure. Its head is gold if that was hit, or there is a gold blade in its back.
static func _draw_mark(on: Control, from_behind: bool) -> void:
	var shoulders := PackedVector2Array([Vector2(4.0, 23.0)])
	for i in 13:
		shoulders.append(Vector2(13.0, 22.0) + Vector2.from_angle(PI + PI * i / 12.0) * Vector2(9.0, 7.5))
	shoulders.append(Vector2(22.0, 23.0))
	on.draw_colored_polygon(shoulders, FAINT)
	on.draw_circle(Vector2(13.0, 7.0), 6.0, FAINT if from_behind else GOLD, true, -1.0, true)
	if from_behind:
		on.draw_colored_polygon([Vector2(-3.0, 13.5), Vector2(12.0, 18.5), Vector2(-3.0, 21.5), Vector2(0.5, 17.8)], GOLD)


## An arrow that came from them, turned around and goes back.
static func _draw_sent_back(on: Control) -> void:
	var line := PackedVector2Array([Vector2(21.0, 19.5)])
	for i in 13:
		line.append(Vector2(8.5, 13.0) + Vector2.from_angle(PI * 0.5 + PI * i / 12.0) * 6.5)
	line.append(Vector2(14.0, 6.5))
	on.draw_polyline(line, GOLD, 3.4, true)
	on.draw_colored_polygon(PackedVector2Array([Vector2(13.5, 0.0), Vector2(22.5, 6.5), Vector2(13.5, 13.0)]), GOLD)


## Somebody falls head first, with arms and legs in the air.
static func _draw_fall(on: Control) -> void:
	for limb: Array in [[Vector2(14.5, 14.5), Vector2(11.0, 8.0), 5.5], [Vector2(11.5, 8.0), Vector2(14.5, 1.5), 2.8],
			[Vector2(10.5, 8.0), Vector2(4.5, 4.0), 2.8], [Vector2(15.0, 13.5), Vector2(21.5, 9.0), 2.6],
			[Vector2(13.5, 15.0), Vector2(6.0, 16.5), 2.6]]:
		on.draw_line(limb[0], limb[1], FAINT, limb[2], true)
	on.draw_circle(Vector2(17.5, 20.0), 4.2, FAINT, true, -1.0, true)


## A drop over the waves it comes from.
static func _draw_lava(on: Control) -> void:
	var drop := PackedVector2Array([Vector2(13.0, 0.0)])
	for i in 13:
		drop.append(Vector2(13.0, 8.0) + Vector2.from_angle(-0.35 + (PI + 0.7) * i / 12.0) * 4.2)
	on.draw_colored_polygon(drop, GOLD)
	_draw_waves(on, LAVA)


## A fin over the waves.
static func _draw_shark(on: Control) -> void:
	on.draw_colored_polygon(PackedVector2Array([Vector2(4.0, 14.5), Vector2(9.0, 7.0), Vector2(18.5, 0.5),
			Vector2(17.5, 7.5), Vector2(20.5, 14.5)]), FAINT)
	_draw_waves(on, WATER)


static func _draw_waves(on: Control, color: Color) -> void:
	for height: float in [18.0, 23.5]:
		var wave := PackedVector2Array()
		for i in 25:
			wave.append(Vector2(1.0 + i, height + sin(i * TAU / 12.0) * 1.8))
		on.draw_polyline(wave, color, 2.8, true)
