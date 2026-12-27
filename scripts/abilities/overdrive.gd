class_name Overdrive
extends Ability
## Makes your feet and your hands faster for a while, and you never get tired.

## Seconds in which an empty bar of stamina is full again.
const RESTED_IN := 0.8

@export_range(0.5, 20.0, 0.5, "suffix:s") var seconds := 4.0
@export_range(1.0, 2.0, 0.05, "suffix:×") var faster := 1.25
@export_range(1.0, 3.0, 0.05, "suffix:×") var hands := 1.3


func _init() -> void:
	title = "Overdrive"
	role = "Makes your feet and your hands faster, and you do not get tired"
	color = Color("ff6b3d")
	sound = preload("res://audio/overdrive.wav")
	end_sound = preload("res://audio/overdrive_off.wav")
	rush = 8.0
	cooldown = 14.0


func help() -> Dictionary:
	return super().merged({
		seconds = "How long it lasts",
		faster = "You run, hop and slide this many times as fast",
		hands = "You fire, load and swap this many times as fast",
	})


func facts() -> String:
	return "%s s, %d %% faster on foot, %d %% with your hands" % [Words.number(seconds),
			roundi((faster - 1.0) * 100.0), roundi((hands - 1.0) * 100.0)]


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_colored_polygon([Vector2(14.6, 1.0), Vector2(4.6, 13.6), Vector2(11.0, 13.6), Vector2(9.2, 23.0),
			Vector2(19.6, 9.8), Vector2(12.9, 9.8)], ink)


func start(who: Fighter, _use: AbilityUse) -> void:
	if who.decides_hits():
		who.state.stamina = 1.0
	Effects.ring(who, who.middle(), Vector3.UP, color.lerp(Color.WHITE, 0.3), 1.6, 0.3)
	Effects.glow(who, who.middle(), color, 2.5, 6.0, 0.35)


func lasts() -> float:
	return seconds


func show(who: Fighter, _use: AbilityUse) -> Node:
	return AbilityTrail.follow(who, color)


func go_on(who: Fighter, _use: AbilityUse, move: MoveCommand, trigger: GunCommand, delta: float) -> bool:
	move.haste *= faster
	trigger.haste *= hands
	who.state.stamina = minf(who.state.stamina + delta / RESTED_IN, 1.0)
	return true
