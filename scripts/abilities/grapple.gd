class_name Grapple
extends Ability
## A line to a wall or a roof far away, which pulls you there for as long as you hold the key.
## Let go in the middle of it, and you fly on.

## With nothing right under the crosshair, whatever is so many degrees beside it will do.
const BESIDE: Array[float] = [0.0, 1.5, 3.0]
const AROUND := 8

@export_range(5.0, 80.0, 1.0, "suffix:m") var reach := 30.0
@export_range(5.0, 50.0, 1.0, "suffix:m/s") var speed := 24.0
@export_range(10.0, 300.0, 5.0, "suffix:m/s²") var pull := 90.0
@export_range(0.5, 5.0, 0.1, "suffix:s") var seconds := 2.0


func _init() -> void:
	title = "Grapple"
	role = "Pulls you to any wall or roof while you hold the key"
	color = Color("ffb35c")
	sound = preload("res://audio/grapple.wav")
	end_sound = preload("res://audio/grapple_off.wav")
	rush = 5.0
	moves_you = true
	cooldown = 7.0


func help() -> Dictionary:
	return super().merged({
		reach = "How far away you can hook on",
		speed = "How fast it gets you at most. Whoever is faster already stays that fast",
		pull = "How quickly it gets you up to that speed",
		seconds = "It holds you for this long at most",
	})


func facts() -> String:
	return "Reaches %d m, pulls with up to %d m/s" % [reach, speed]


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_line(Vector2(3.0, 21.0), Vector2(14.0, 10.0), ink, 2.0, true)
	on.draw_arc(Vector2(16.0, 8.0), 5.2, -PI * 0.95, PI * 0.45, 20, ink, 2.4, true)
	on.draw_line(Vector2(17.7, 13.0), Vector2(13.4, 14.4), ink, 2.4, true)
	on.draw_line(Vector2(10.8, 7.2), Vector2(9.4, 11.5), ink, 2.4, true)


func aim(who: Fighter, way: Vector3) -> AbilityUse:
	var eyes := who.eyes()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	for degrees in BESIDE:
		for i in AROUND if degrees > 0.0 else 1:
			var beside := way.rotated(side, deg_to_rad(degrees)).rotated(way, TAU * i / AROUND)
			var found := Trace.line(who, eyes, eyes + beside * reach, who, 0.0, false)
			if found.block:
				return AbilityUse.new(eyes, found.point)
	return AbilityUse.new(eyes, eyes + way * reach, false)


func start(who: Fighter, use: AbilityUse) -> void:
	if who.decides_hits():
		who.hook_on(use.to, speed, pull, seconds)
	else:
		# Their figure reaches for it.
		who.state.hook = use.to


func lasts() -> float:
	return seconds


func show(who: Fighter, use: AbilityUse) -> Node:
	var line := GrappleLine.new(who, use, color)
	who.get_parent().add_child(line)
	return line


func go_on(who: Fighter, use: AbilityUse, _move: MoveCommand, _trigger: GunCommand, _delta: float) -> bool:
	return use.is_held and who.state.mode == MoveState.Mode.HOOK


func stop(who: Fighter, _use: AbilityUse) -> void:
	if who.decides_hits():
		who.unhook()
