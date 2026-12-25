class_name CharredBody
extends DeadBody
## Blown to black, smoking pieces.

const SPEED := Vector2(6.0, 12.0)
const PIECES := [
	[&"Head"], [&"Trunk"], [&"Shoulders"], [&"UpperArmL", &"ForearmL"], [&"UpperArmR", &"ForearmR"],
	[&"ThighL"], [&"ThighR"], [&"ShinL"], [&"ShinR"],
]
## Only so many of them smoke, for so many seconds.
const SMOKE := 5
const SMOKES := 1.3
## How much of them is black, and how long that still glows.
const SOOT := 0.62
const COOLS := 1.6


func _fall() -> void:
	Effects.leftovers(self, middle, aim, color, 1.0)
	_tell(&"soot", SOOT)
	_in_time().tween_method(func(embers: float) -> void: _tell(&"embers", embers), 1.0, 0.15, COOLS)
	for titles: Array in PIECES:
		var piece := _gather(titles)
		var out := (piece.global_position - hit.from).normalized()
		piece.fly(velocity * 0.6 + out * randf_range(SPEED.x, SPEED.y) + any_way() * 2.0 + Vector3.UP * randf_range(2.0, 6.0),
				any_way() * 16.0)
	for i in SMOKE:
		Effects.smoke(pieces[i], SMOKES)
