class_name Timeline
extends Control
## The length of a replay as a line, with a mark for each kill. A click or a drag goes to
## that moment.

signal picked(at: float)

const LINE := 6.0
const KNOB := 8.0
const MARK := 5.0
const BACK := Color(1.0, 1.0, 1.0, 0.16)
const DONE := Color("f0b445")
## So close to a mark, the mouse means it.
const NEAR := 8.0


class Mark:
	var at := 0.0
	var color := Color.WHITE
	var text := ""


var marks: Array[Mark] = []
var start := 0.0
var end := 1.0
var at := 0.0:
	set(value):
		at = value
		queue_redraw()


func _draw() -> void:
	var height := size.y * 0.5 + MARK
	draw_line(Vector2(KNOB, height), Vector2(size.x - KNOB, height), BACK, LINE, true)
	draw_line(Vector2(KNOB, height), Vector2(_place(at), height), DONE, LINE, true)
	for mark in marks:
		var x := _place(mark.at)
		draw_line(Vector2(x, height), Vector2(x, height - 13.0), mark.color, 2.0, true)
		draw_circle(Vector2(x, height - 15.0), MARK, mark.color, true, -1.0, true)
	draw_circle(Vector2(_place(at), height), KNOB, Color.WHITE, true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	var is_click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var is_drag: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if is_click or is_drag:
		picked.emit(_time(event.position.x))
		accept_event()


func _get_tooltip(spot: Vector2) -> String:
	for mark in marks:
		if absf(_place(mark.at) - spot.x) < NEAR:
			return mark.text
	return clock(_time(spot.x) - start)


## Minutes and seconds.
static func clock(ticks: float) -> String:
	var seconds := int(maxf(ticks, 0.0) / Recording.SECOND)
	return "%d:%02d" % [seconds / 60, seconds % 60]


func _place(when: float) -> float:
	return remap(clampf(when, start, end), start, maxf(end, start + 1.0), KNOB, size.x - KNOB)


func _time(x: float) -> float:
	return clampf(remap(x, KNOB, size.x - KNOB, start, end), start, end)
