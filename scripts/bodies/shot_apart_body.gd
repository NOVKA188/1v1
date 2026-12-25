class_name ShotApartBody
extends DeadBody
## Each bullet knocks one part off. The rest drops where it stood.

const PARTS := [
	[&"UpperArmR", &"ForearmR"], [&"ThighL", &"ShinL"], [&"UpperArmL", &"ForearmL"], [&"ThighR", &"ShinR"], [&"Head"],
]
const PAUSE := 0.035
const SPEED := 9.0


func _fall() -> void:
	var bullets := maxi(roundi(hit.push.length() / hit.gun.push), 1)
	var stand := _stand()
	for i in mini(bullets, PARTS.size()):
		_after(PAUSE * i + 0.02, func() -> void:
			var piece := _knock_off(PARTS[i])
			piece.fly(velocity * 0.6 + aim * SPEED + (piece.global_position - middle) * 5.0 + Vector3.UP * randf_range(1.0, 4.0), any_way() * 16.0))
	_after(PAUSE * bullets + 0.1, func() -> void: _go_limp(stand))
