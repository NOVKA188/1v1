class_name ShotApartBody
extends DeadBody
## Every bullet that hit knocks one part off, and the last one breaks the rest in two. That
## drops where it stood.

const PARTS := [
	[&"UpperArmR", &"ForearmR"], [&"ThighL", &"ShinL"], [&"UpperArmL", &"ForearmL"], [&"ThighR", &"ShinR"],
	[&"Head"], [&"Shoulders"],
]
const PAUSE := 0.035
const SPEED := 9.0
## The rest tips over backwards, this fast in radians per second.
const TIPS := 1.5


func _fall() -> void:
	_flash(Effects.blow, middle, 0.4)
	var parts := PARTS.duplicate()
	if hit.is_special:
		parts.push_front(parts.pop_at(parts.find([&"Head"])))
	var bullets := _bullets()
	var stand := _stand()
	for i in bullets:
		_after(PAUSE * i, _knock.bind(parts[i]))
	_after(PAUSE * (bullets + 1), func() -> void: _tip(_go_limp(stand), _over(aim) * TIPS, middle))


## Each of them pushed once, and all of them the same way.
func _bullets() -> int:
	var push: float = hit.gun.push
	var count := hit.push.length() / push if push else float(hit.shooter.guns.burst)
	return clampi(roundi(count), 1, PARTS.size())


func _knock(titles: Array) -> void:
	var piece := _knock_off(titles)
	var out := piece.global_position - middle
	piece.fly(velocity * 0.6 + aim * SPEED + out * 5.0 + Vector3.UP * randf_range(1.0, 4.0), any_way() * 16.0)
	Effects.sparks(self, piece.global_position, aim, hit.gun.color, 9, 15.0, 30.0, 0.3)
	if not is_own:
		Effects.ball(self, piece.global_position, hit.gun.color, 0.1, 0.32, 0.8, 0.12)
