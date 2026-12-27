class_name QuickHands
extends Card

@export_range(0.0, 100.0, 1.0, "suffix:%") var faster := 15.0


func _init() -> void:
	title = "Quick hands"
	color = Color("ff9d4d")
	most = 2


func line() -> String:
	return "Shoot, load and swap %d %% faster" % faster


func help() -> Dictionary:
	return {faster = "You fire, load, swap and strike this much faster"}


func add_to(perks: Perks) -> void:
	perks.hands += faster / 100.0


## A stopwatch on the run.
func _draw(on: CanvasItem, ink: Color) -> void:
	var middle := Vector2(14.2, 13.4)
	on.draw_arc(middle, 7.6, 0.0, TAU, 40, ink, 2.4, true)
	on.draw_rect(Rect2(12.4, 1.4, 3.6, 3.0), ink)
	on.draw_line(middle, middle + Vector2(3.0, -4.0), ink, 2.2, true)
	for y: float in [8.8, 13.4, 18.0]:
		on.draw_line(Vector2(0.8, y), Vector2(4.6 - absf(y - 13.4) * 0.12, y), ink, 1.8, true)
