class_name Blink
extends Ability
## A jump ahead at once, where your keys point. Your speed goes on that way.

const THICK := 0.09
const SECONDS := 0.3
## Metres that the way can be longer than planned, over steps. If it is more, there was a
## gate on it, and nobody was anywhere between the two ends.
const DETOUR := 2.0

@export_range(2.0, 30.0, 0.5, "suffix:m") var distance := 9.0


func _init() -> void:
	title = "Blink"
	role = "Takes you ahead at once, where your keys point"
	color = Color("b9a4ff")
	sound = preload("res://audio/blink.wav")
	rush = 8.0
	moves_you = true
	cooldown = 6.0


func help() -> Dictionary:
	return super().merged({distance = "How far it takes you, unless a wall is in the way"})


func facts() -> String:
	return "%s m ahead, also over gaps" % String.num(distance, 1)


func _draw(on: CanvasItem, ink: Color) -> void:
	for i in 3:
		var x := 4.0 + i * 6.0
		var line := PackedVector2Array([Vector2(x, 5.0), Vector2(x + 6.0, 12.0), Vector2(x, 19.0)])
		on.draw_polyline(line, Color(ink, ink.a * (0.35 + i * 0.325)), 2.6, true)


func aim(who: Fighter, way: Vector3) -> AbilityUse:
	var ahead := who.wish()
	if ahead == Vector3.ZERO:
		ahead = way * Vector3(1.0, 0.0, 1.0)
	return AbilityUse.new(who.position, who.position + ahead.normalized() * distance)


func start(who: Fighter, use: AbilityUse) -> void:
	if who.decides_hits():
		who.blink((use.to - use.from).normalized(), distance)
		use.to = who.position
	var is_straight := use.from.distance_to(use.to) < distance + DETOUR
	for height: float in [0.35, 0.95, 1.5]:
		var up := Vector3.UP * height
		if is_straight:
			Effects.streak(who, use.from + up, use.to + up, color, THICK, SECONDS)
	for place: Vector3 in [use.from, use.to]:
		Effects.ring(who, place + Vector3.UP, Vector3.UP, color.lerp(Color.WHITE, 0.4), 1.1, SECONDS)
