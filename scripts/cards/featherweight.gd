class_name Featherweight
extends Card

@export_range(0.0, 50.0, 1.0, "suffix:%") var faster := 15.0
@export_range(0.0, 50.0, 1.0, "suffix:%") var less_health := 20.0


func _init() -> void:
	title = "Featherweight"
	color = Color("ffe08a")
	most = 2


func line() -> String:
	return "%d %% faster, but %d %% less health" % [faster, less_health]


func help() -> Dictionary:
	return {
		faster = "You run, hop and slide this much faster",
		less_health = "And you start each life with this much less health",
	}


func add_to(perks: Perks) -> void:
	perks.haste += faster / 100.0
	perks.health -= less_health / 100.0


func _draw(on: CanvasItem, ink: Color) -> void:
	var vane := PackedVector2Array([Vector2(6.4, 17.6)])
	for point: Vector2 in [Vector2(5.4, 12.0), Vector2(8.6, 6.4), Vector2(14.6, 2.6), Vector2(21.6, 2.0),
			Vector2(21.2, 8.8), Vector2(17.4, 14.6), Vector2(12.0, 18.0)]:
		vane.append(point)
	on.draw_colored_polygon(vane, ink)
	on.draw_line(Vector2(2.4, 21.6), Vector2(7.4, 16.6), ink, 2.2, true)
	on.draw_line(Vector2(8.6, 15.4), Vector2(17.0, 7.0), Color(0.08, 0.095, 0.14, ink.a), 1.6, true)
