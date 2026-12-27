class_name QuickHealer
extends Card

@export_range(0.5, 10.0, 0.5, "suffix:s") var after := 3.0
@export_range(0.0, 100.0, 1.0, "suffix:%") var share := 10.0


func _init() -> void:
	title = "Quick healer"
	color = Color("8df0ff")


func line() -> String:
	return "After %s s without a hit, your wounds close" % Words.number(after)


func help() -> Dictionary:
	return {
		after = "Your health begins to come back this long after the last hit",
		share = "This share of all your health comes back each second",
	}


func add_to(perks: Perks) -> void:
	perks.heals_after = minf(perks.heals_after, after)
	perks.healing += share / 100.0


## A plaster.
func _draw(on: CanvasItem, ink: Color) -> void:
	var along := Vector2(1.0, -1.0).normalized()
	var across := Vector2(1.0, 1.0).normalized()
	var middle := Vector2(12.0, 12.0)
	on.draw_line(middle - along * 7.4, middle + along * 7.4, ink, 9.4, true)
	for side: float in [-1.0, 1.0]:
		on.draw_circle(middle + along * 7.2 * side, 4.7, ink, true, -1.0, true)
	var gap := Color(0.08, 0.095, 0.14, ink.a)
	for x: float in [-1.6, 1.6]:
		for y: float in [-1.6, 1.6]:
			on.draw_circle(middle + along * x + across * y, 0.95, gap, true, -1.0, true)
	for side: float in [-4.4, 4.4]:
		on.draw_line(middle + along * side - across * 4.4, middle + along * side + across * 4.4, gap, 1.0, true)
