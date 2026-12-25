class_name Cloak
extends Ability
## Makes you almost invisible for a while, or until you attack or use your other ability.

@export_range(0.5, 20.0, 0.5, "suffix:s") var seconds := 4.0
@export_range(0.0, 30.0, 0.5, "suffix:m") var near := 6.0


func _init() -> void:
	title = "Cloak"
	role = "Makes you almost invisible until you attack"
	color = Color("9fb4d8")
	sound = preload("res://audio/cloak.wav")
	end_sound = preload("res://audio/cloak_off.wav")
	volume_db = -12.0
	hides = true
	cooldown = 12.0


func help() -> Dictionary:
	return super().merged({
		seconds = "How long you are hidden, unless you attack before",
		near = "From closer than this, they see more of you",
	})


func facts() -> String:
	return "%s s, or until you fire, strike or use your other ability" % Words.number(seconds)


func _draw(on: CanvasItem, ink: Color) -> void:
	var lid := PackedVector2Array()
	for i in 21:
		var x := -1.0 + i * 0.1
		lid.append(Vector2(12.0 + x * 10.0, 12.0 - (1.0 - x * x) * 6.6))
	on.draw_polyline(lid, ink, 2.2, true)
	var lower := PackedVector2Array()
	for point in lid:
		lower.append(Vector2(point.x, 24.0 - point.y))
	on.draw_polyline(lower, ink, 2.2, true)
	on.draw_circle(Vector2(12.0, 12.0), 3.2, ink, true, -1.0, true)
	on.draw_line(Vector2(4.0, 21.0), Vector2(20.0, 3.0), ink, 2.6, true)


func start(who: Fighter, _use: AbilityUse) -> void:
	notes_of(who).count = who.uses.count
	Effects.ring(who, who.middle(), Vector3.UP, color, 1.1, 0.3)


func lasts() -> float:
	return seconds


func show(who: Fighter, _use: AbilityUse) -> Node:
	var look := CloakLook.new(who, near)
	who.get_parent().add_child(look)
	return look


func go_on(who: Fighter, _use: AbilityUse, _move: MoveCommand, trigger: GunCommand, _delta: float) -> bool:
	var attacks := trigger.fire or who.guns.charged > 0 or (trigger.second and who.gun() is Blade)
	return not attacks and who.uses.count == notes_of(who).count


func stop(who: Fighter, _use: AbilityUse) -> void:
	# At once, because whatever is left of the dead is not made of glass.
	who.show_as_clear_as(1.0)
	if not who.down:
		Effects.ring(who, who.middle(), Vector3.UP, color, 0.9, 0.25)
