class_name DoubleDash
extends Card

@export_range(1, 4, 1) var dashes := 1
@export_range(0.0, 90.0, 1.0, "suffix:%") var easier := 30.0


func _init() -> void:
	title = "Double dash"
	color = Color("4fc3ff")


func line() -> String:
	var more := "One more dash in the air" if dashes == 1 else "%d more dashes in the air" % dashes
	return more + ", and each tires you less" if easier > 0.0 else more


func help() -> Dictionary:
	return {
		dashes = "So many more dashes before you must land again",
		easier = "Each dash takes this much less of your stamina",
	}


func add_to(perks: Perks) -> void:
	perks.dashes += dashes
	perks.effort *= 1.0 - easier / 100.0


func _draw(on: CanvasItem, ink: Color) -> void:
	for i in 2:
		var x := 9.4 + i * 7.6
		on.draw_polyline(PackedVector2Array([Vector2(x - 4.4, 5.6), Vector2(x + 2.6, 12.0), Vector2(x - 4.4, 18.4)]), ink, 3.0, true)
	for y: float in [8.6, 15.4]:
		on.draw_line(Vector2(0.8, y), Vector2(4.4, y), Color(ink, ink.a * 0.6), 1.8, true)
