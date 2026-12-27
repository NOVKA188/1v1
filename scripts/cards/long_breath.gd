class_name LongBreath
extends Card

@export_range(1.0, 5.0, 0.1, "suffix:×") var faster := 2.0


func _init() -> void:
	title = "Long breath"
	color = Color("5fe0b0")


func line() -> String:
	return "Stamina comes back %s as fast" % ("twice" if faster == 2.0 else "%s times" % Words.number(faster))


func help() -> Dictionary:
	return {faster = "Your stamina bar fills up this many times as fast"}


func add_to(perks: Perks) -> void:
	perks.rest *= faster


## The bar fills up again.
func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_rect(Rect2(2.0, 15.4, 20.0, 5.6), ink, false, 1.8, true)
	on.draw_rect(Rect2(4.2, 17.5, 11.0, 1.4), ink)
	on.draw_arc(Vector2(12.0, 8.4), 5.2, -PI * 0.2, PI * 1.35, 24, ink, 2.2, true)
	on.draw_colored_polygon([Vector2(12.4, 5.6), Vector2(18.6, 7.8), Vector2(17.6, 1.2)], ink)
