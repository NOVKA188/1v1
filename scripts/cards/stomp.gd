class_name Stomp
extends Card


func _init() -> void:
	title = "Stomp"
	color = Color("ff7043")


func line() -> String:
	return "A dash down throws everybody near you away"


func add_to(perks: Perks) -> void:
	perks.stomps = true


## The same wave as with the ability, but it neither has to rest nor lifts them off the floor.
static func land(who: Fighter) -> void:
	var wave := who.abilities.find_custom(func(ability: Ability) -> bool: return ability is Shockwave)
	if wave >= 0:
		var use := AbilityUse.new(who.middle(), who.middle() + Vector3.UP)
		use.number = wave
		who.begin_use(use)


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_line(Vector2(12.0, 1.0), Vector2(12.0, 10.0), ink, 3.0, true)
	on.draw_colored_polygon([Vector2(6.4, 8.6), Vector2(17.6, 8.6), Vector2(12.0, 16.0)], ink)
	on.draw_rect(Rect2(6.0, 18.6, 12.0, 2.6), ink)
	for side: float in [-1.0, 1.0]:
		on.draw_line(Vector2(12.0 + side * 8.0, 17.4), Vector2(12.0 + side * 11.0, 11.4), ink, 2.2, true)
