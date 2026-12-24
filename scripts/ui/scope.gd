extends Control
## What you see around the picture while you look through a scope: a round window with
## thin lines to aim with. The arc in its rim fills up until the next shot is ready.

## Share of the screen's height.
const WINDOW := 0.455
const COVER := Color("0b0e16")
const RIM := Color("232a3a")
const LINE := Color(0.05, 0.065, 0.1, 0.85)
const FAINT := Color(1.0, 1.0, 1.0, 0.12)
## The lines stop this far from the middle, and get thick this far out.
const GAP := 14.0
const THICK_FROM := 0.52
## Small marks along the lines, as a share of the way out.
const MARKS := [0.13, 0.26, 0.39]

@onready var _player: Player = owner.player


func _process(_delta: float) -> void:
	visible = _player.is_scoped()
	if visible:
		queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	var radius := size.y * WINDOW
	_cover(middle, radius)
	_lines(middle, radius)
	_ready_arc(middle, radius - 13.0)

	var gun := _player.gun()
	draw_circle(middle, 3.0, Color(1.0, 1.0, 1.0, 0.9), true, -1.0, true)
	draw_circle(middle, 2.0, gun.color.darkened(0.35), true, -1.0, true)
	var words := ("%.2f×" % gun.zoom).replace("0×", "×").replace(".0×", "×")
	var place := middle + Vector2.from_angle(-PI * 0.75) * (radius + 26.0)
	draw_string(get_theme_font("font", "HudText"), place - Vector2(80.0, 0.0), words,
			HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 26, Color(1.0, 1.0, 1.0, 0.6))


## Everything outside of a circle.
func _cover(middle: Vector2, radius: float) -> void:
	var box := Rect2(middle, Vector2.ZERO).grow(radius)
	draw_rect(Rect2(0.0, 0.0, size.x, box.position.y), COVER)
	draw_rect(Rect2(0.0, box.end.y, size.x, size.y - box.end.y), COVER)
	draw_rect(Rect2(0.0, 0.0, box.position.x, size.y), COVER)
	draw_rect(Rect2(box.end.x, 0.0, size.x - box.end.x, size.y), COVER)
	# A ring wide enough to reach the corners of that box.
	var width := radius * 0.44
	draw_arc(middle, radius + width * 0.5, 0.0, TAU, 128, COVER, width)
	for i in 5:
		draw_arc(middle, radius - 2.0 - i * 4.0, 0.0, TAU, 128, Color(COVER, 0.5 - i * 0.1), 4.0)
	draw_arc(middle, radius + 3.0, 0.0, TAU, 128, RIM, 6.0, true)


func _lines(middle: Vector2, radius: float) -> void:
	for i in 4:
		var way := Vector2.UP.rotated(i * PI * 0.5)
		var aside := way.orthogonal()
		draw_line(middle + way * GAP, middle + way * radius * THICK_FROM, LINE, 1.5)
		draw_line(middle + way * radius * THICK_FROM, middle + way * radius, LINE, 5.0)
		for share: float in MARKS:
			var at := middle + way * radius * share
			draw_line(at - aside * 4.0, at + aside * 4.0, LINE, 1.5)


func _ready_arc(middle: Vector2, radius: float) -> void:
	var gun := _player.gun()
	var guns := _player.guns
	var share := 1.0 - clampf(guns.fire_wait[guns.current] * gun.fire_rate, 0.0, 1.0)
	if guns.loaded[guns.current] == 0:
		share = 0.0
	var from := PI * 0.75
	draw_arc(middle, radius, from, from + PI * 0.5, 48, FAINT, 5.0, true)
	if share > 0.0:
		var color := gun.color if share == 1.0 else Color(gun.color, 0.55)
		draw_arc(middle, radius, from, from + PI * 0.5 * share, 48, color, 5.0, true)
