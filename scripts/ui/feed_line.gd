class_name FeedLine
extends PanelContainer
## One line at the top right: names and little pictures next to each other.

const YOURS := Color(0.13, 0.15, 0.22, 0.88)
const FAINT := Color(1.0, 1.0, 1.0, 0.7)
const LETTERS := 21

var age := 0.0

var _row := HBoxContainer.new()


func _init(stands_out := false) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = YOURS if stands_out else SignPainter.BACK
	box.set_corner_radius_all(6)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	if stands_out:
		box.set_border_width_all(2)
		box.border_color = Color(1.0, 1.0, 1.0, 0.9)
	add_theme_stylebox_override("panel", box)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)


func _add_words(text: String, color: Color) -> void:
	var label := Label.new()
	label.theme_type_variation = &"HudSmall"
	label.add_theme_font_size_override("font_size", LETTERS)
	label.text = text
	label.modulate = color
	_row.add_child(label)


## Whoever draws the picture gets the control to draw on first.
func _add_picture(how_big: Vector2, draws: Callable) -> void:
	var on := Control.new()
	on.custom_minimum_size = how_big
	on.size_flags_vertical = SIZE_SHRINK_CENTER
	on.mouse_filter = MOUSE_FILTER_IGNORE
	on.draw.connect(func() -> void: draws.call(on))
	_row.add_child(on)
