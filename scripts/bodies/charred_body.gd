class_name CharredBody
extends DeadBody
## Blown to black, smoking pieces.

const SPEED := Vector2(6.0, 12.0)
const PIECES := [
	[&"Head"], [&"Trunk"], [&"Shoulders"], [&"UpperArmL", &"ForearmL"], [&"UpperArmR", &"ForearmR"],
	[&"ThighL"], [&"ThighR"], [&"ShinL"], [&"ShinR"],
]


func _fall() -> void:
	_tell(&"soot", 0.62)
	var cooling := _in_time()
	cooling.tween_method(func(embers: float) -> void: _tell(&"embers", embers), 1.0, 0.15, 1.6)
	for titles: Array in PIECES:
		var piece := _gather(titles)
		var out := (piece.global_position - hit.from).normalized()
		piece.linear_velocity = velocity * 0.6 + out * randf_range(SPEED.x, SPEED.y) + any_way() * 2.0 + Vector3.UP * randf_range(2.0, 6.0)
		piece.angular_velocity = any_way() * 16.0
