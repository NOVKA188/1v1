class_name KillLine
extends PanelContainer
## One line of the kill feed: who, with what, and whom.

const BACK := Color(0.08, 0.095, 0.14, 0.62)
const YOURS := Color(0.13, 0.15, 0.22, 0.88)
const GOLD := Color("ffc53d")
const FAINT := Color(1.0, 1.0, 1.0, 0.7)
const LETTERS := 21
const MARK := Vector2(22.0, 24.0)

var age := 0.0


## Nobody did it if they blew themselves up. Then there is only the one name.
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
	if hit.is_special:
		var mark := Control.new()
		mark.custom_minimum_size = MARK
		mark.size_flags_vertical = SIZE_SHRINK_CENTER
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.draw.connect(_draw_mark.bind(mark, hit.gun is Karambit))
		row.add_child(mark)
	row.add_child(_name(victim, victim_color))


func _name(text: String, color: Color) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HudSmall"
	label.add_theme_font_size_override("font_size", LETTERS)
	label.text = text
	label.modulate = color.lerp(Color.WHITE, 0.3)
	return label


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
