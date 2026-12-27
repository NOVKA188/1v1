class_name BouncingShots
extends Card

@export_range(1, 5, 1) var bounces := 1


func _init() -> void:
	title = "Bouncing shots"
	color = Color("9be86a")
	most = 2


func line() -> String:
	return "Shots come off walls %s" % ("once" if bounces == 1 else "%d times" % bounces)


func help() -> Dictionary:
	return {bounces = "How many walls a shot comes off. Rockets and bolts still go off on the floor"}


func add_to(perks: Perks) -> void:
	perks.bounces += bounces


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_rect(Rect2(19.4, 1.6, 3.0, 20.8), ink)
	on.draw_polyline(PackedVector2Array([Vector2(3.0, 20.8), Vector2(17.6, 12.4), Vector2(7.0, 6.2)]), ink, 2.4, true)
	on.draw_colored_polygon([Vector2(1.6, 3.0), Vector2(9.6, 2.8), Vector2(5.8, 9.6)], ink)
