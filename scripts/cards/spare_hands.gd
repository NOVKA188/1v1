class_name SpareHands
extends Card


func _init() -> void:
	title = "Spare hands"
	color = Color("c9a2ff")


func line() -> String:
	return "Guns you put away load themselves"


func add_to(perks: Perks) -> void:
	perks.has_spare_hands = true


## Three cartridges that nobody holds, and an arrow that goes around them.
func _draw(on: CanvasItem, ink: Color) -> void:
	for i in 3:
		var x := 6.4 + i * 4.2
		on.draw_rect(Rect2(x, 10.2, 2.8, 6.4), ink)
		on.draw_circle(Vector2(x + 1.4, 10.0), 1.4, ink, true, -1.0, true)
	on.draw_arc(Vector2(12.0, 12.0), 10.0, -PI * 0.3, PI * 1.2, 36, ink, 2.0, true)
	on.draw_colored_polygon([Vector2(12.4, 2.6), Vector2(20.0, 7.4), Vector2(20.2, 0.2)], ink)
