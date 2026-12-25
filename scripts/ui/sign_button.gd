class_name SignButton
extends Button
## A button with a drawn sign on it instead of words.

enum Sign { PLAY, PAUSE, BACK, ON, LAST_KILL, NEXT_KILL }

const COLOR := Color("eef1f7")
const HALF := 8.0

@export var shows := Sign.PLAY:
	set(value):
		shows = value
		queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	match shows:
		Sign.PLAY:
			_draw_arrow(middle + Vector2.RIGHT, 1.0)
		Sign.PAUSE:
			for side: float in [-1.0, 1.0]:
				draw_rect(Rect2(middle + Vector2(side * 4.5 - 2.0, -HALF), Vector2(4.0, HALF * 2.0)), COLOR)
		Sign.BACK, Sign.ON:
			var way := -1.0 if shows == Sign.BACK else 1.0
			for step: float in [-4.5, 4.5]:
				_draw_arrow(middle + Vector2.RIGHT * step, way * 0.75)
		Sign.LAST_KILL, Sign.NEXT_KILL:
			var way := -1.0 if shows == Sign.LAST_KILL else 1.0
			_draw_arrow(middle - Vector2(way * 3.0, 0.0), way)
			draw_rect(Rect2(middle + Vector2(way * 8.0 - 1.5, -HALF), Vector2(3.0, HALF * 2.0)), COLOR)


func _draw_arrow(middle: Vector2, way: float) -> void:
	var half := HALF * absf(way)
	var tip := middle + Vector2(half * signf(way), 0.0)
	var back := middle - Vector2(half * 0.8 * signf(way), 0.0)
	draw_colored_polygon([tip, back + Vector2.UP * half, back + Vector2.DOWN * half], COLOR)
