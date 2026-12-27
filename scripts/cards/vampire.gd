class_name Vampire
extends Card

@export_range(0.0, 100.0, 1.0, "suffix:%") var share := 25.0


func _init() -> void:
	title = "Vampire"
	color = Color("ff5470")
	most = 2


func line() -> String:
	return "%d %% of the damage you do heals you" % share


func help() -> Dictionary:
	return {share = "You get this share of the health that your hits take from others"}


func add_to(perks: Perks) -> void:
	perks.thirst += share / 100.0


## Two fangs, and a drop on one of them.
func _draw(on: CanvasItem, ink: Color) -> void:
	var lip := PackedVector2Array()
	for i in 17:
		var x := i / 16.0
		lip.append(Vector2(1.6 + 20.8 * x, 6.6 - 3.0 * sin(PI * x)))
	on.draw_polyline(lip, ink, 2.6, true)
	for x: float in [7.0, 17.0]:
		on.draw_colored_polygon([Vector2(x - 3.0, 6.0), Vector2(x + 3.0, 6.0), Vector2(x, 15.6)], ink)
	on.draw_circle(Vector2(17.0, 20.6), 2.0, ink, true, -1.0, true)
	on.draw_colored_polygon([Vector2(15.2, 19.8), Vector2(18.8, 19.8), Vector2(17.0, 16.8)], ink)
