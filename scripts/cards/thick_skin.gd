class_name ThickSkin
extends Card

@export_range(0.0, 100.0, 1.0, "suffix:%") var more_health := 30.0
@export_range(0.0, 30.0, 1.0, "suffix:%") var slower := 5.0


func _init() -> void:
	title = "Thick skin"
	color = Color("ff7b7b")
	most = 2


func line() -> String:
	return "%d %% more health, but %d %% slower" % [more_health, slower]


func help() -> Dictionary:
	return {
		more_health = "You start each life with this much more health",
		slower = "And you run, hop and slide this much slower",
	}


func add_to(perks: Perks) -> void:
	perks.health += more_health / 100.0
	perks.haste -= slower / 100.0


## A heart with a cross in it.
func _draw(on: CanvasItem, ink: Color) -> void:
	var heart := PackedVector2Array()
	for i in 40:
		var turn := TAU * i / 40.0
		var up := 13.0 * cos(turn) - 5.0 * cos(2.0 * turn) - 2.0 * cos(3.0 * turn) - cos(4.0 * turn)
		heart.append(Vector2(12.0 + 0.66 * 16.0 * pow(sin(turn), 3.0), 11.4 - 0.68 * up))
	on.draw_colored_polygon(heart, ink)
	var gap := Color(0.08, 0.095, 0.14, ink.a)
	on.draw_rect(Rect2(10.7, 6.6, 2.6, 9.0), gap)
	on.draw_rect(Rect2(7.5, 9.8, 9.0, 2.6), gap)
