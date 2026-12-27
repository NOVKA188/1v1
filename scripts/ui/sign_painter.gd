class_name SignPainter
## What the little signs on the screen are made of: boxes with round corners, words, and
## the pictures of cards.

const BACK := Color(0.08, 0.095, 0.14, 0.62)
const INK := Color(0.08, 0.095, 0.14)
const ROUND := 8.0
## So much of its box a card's picture fills.
const PICTURE := 0.68
const COUNT := 15


static func box(on: Control, where: Rect2, color: Color, rim := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(minf(ROUND, where.size.y * 0.5)))
	if rim.a > 0.0:
		style.set_border_width_all(2)
		style.border_color = rim
	on.draw_style_box(style, where)


static func words(on: Control, middle: Vector2, text: String, letters: int, color: Color) -> void:
	var font := on.get_theme_font("font", "HudSmall")
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
	var at := middle + Vector2(-size.x * 0.5, (font.get_ascent(letters) - font.get_descent(letters)) * 0.5)
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 6, Color(INK, 0.7 * color.a))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


## A number tells how many of them somebody has, unless it is only one.
static func card(on: Control, where: Rect2, which: Card, count := 1) -> void:
	box(on, where, BACK)
	which.draw_icon(on, where.get_center(), where.size.x * PICTURE, which.color)
	if count > 1:
		words(on, where.end - Vector2(7.0, 8.0), str(count), COUNT, Color.WHITE)
