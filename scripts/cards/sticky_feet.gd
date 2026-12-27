class_name StickyFeet
extends Card

@export_range(0, 10, 1) var kicks := 3
@export_range(1.0, 5.0, 0.1, "suffix:×") var longer := 2.0


func _init() -> void:
	title = "Sticky feet"
	color = Color("ffd23f")


func line() -> String:
	return "%d more kicks off walls, and walls hold you longer" % kicks


func help() -> Dictionary:
	return {
		kicks = "So many more wall kicks before you must land again",
		longer = "You hang on walls and run along them this many times as long",
	}


func add_to(perks: Perks) -> void:
	perks.kicks += kicks
	perks.grip *= longer


## Up between two walls.
func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_rect(Rect2(1.4, 1.6, 2.8, 20.8), ink)
	on.draw_rect(Rect2(19.8, 1.6, 2.8, 20.8), ink)
	on.draw_polyline(PackedVector2Array([Vector2(7.0, 21.6), Vector2(17.2, 16.2), Vector2(7.0, 10.8), Vector2(13.4, 7.2)]), ink, 2.4, true)
	on.draw_colored_polygon([Vector2(17.8, 4.4), Vector2(10.6, 4.4), Vector2(14.2, 11.0)], ink)
