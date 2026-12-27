class_name PartingGift
extends Card
## Every game leaves the grenades there by itself when it hears that somebody died. So all of
## them get numbers that no other shot has, and that are the same everywhere.

## Other shots do not count up to here in a lifetime. Friends count lives up to 255.
const FIRST := 1 << 24
const MOST := 16
## They hop up a little, in m/s, and fall next to each other.
const UP := 5.0
const ASIDE := 2.2

@export_range(1, 5, 1) var grenades := 1


func _init() -> void:
	title = "Parting gift"
	color = Color("ff8fd8")
	most = 3


func line() -> String:
	return "You leave a grenade behind when you die" if grenades == 1 else "You leave %d grenades behind when you die" % grenades


func help() -> Dictionary:
	return {grenades = "How many grenades drop where you die"}


func add_to(perks: Perks) -> void:
	perks.gifts += grenades


## Leaves them where that fighter has just died.
static func drop(who: Fighter) -> void:
	var launcher := who.arsenal.find_custom(func(gun: Gun) -> bool: return gun is GrenadeLauncher)
	if launcher < 0:
		return
	var count := mini(who.perks.gifts, MOST)
	for i in count:
		var aside := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count) * (ASIDE if count > 1 else 0.0)
		var grenade := Projectile.new(who.arsenal[launcher], who, Vector3.UP * UP + aside, FIRST + (who.life & 255) * MOST + i)
		who.get_parent().add_child(grenade)
		grenade.place(who.middle(), who.middle())


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_rect(Rect2(3.6, 12.6, 7.2, 9.4), ink)
	on.draw_rect(Rect2(13.2, 12.6, 7.2, 9.4), ink)
	on.draw_rect(Rect2(2.2, 7.6, 8.6, 3.8), ink)
	on.draw_rect(Rect2(13.2, 7.6, 8.6, 3.8), ink)
	for side: float in [-1.0, 1.0]:
		on.draw_arc(Vector2(12.0 + side * 3.6, 4.4), 2.5, 0.0, TAU, 20, ink, 1.8, true)
