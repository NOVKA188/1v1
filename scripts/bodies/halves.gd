class_name Halves
extends CutBody
## One cut, and two halves that slide apart.

const THROUGH := preload("res://audio/katana_through.wav")
## The cut never gets closer to the ends of the trunk than this share of it, or one of the
## halves would not be much.
const MARGIN := 0.25
## How fast they fly, in m/s: away from the sword, from the other half and along the cut.
## And how fast they fall over, in radians per second.
const PUSHED := 2.6
const APART := 2.0
const ALONG := 1.6
const FALLS := 3.2
## Arms and legs that were cut off spin on their own.
const LIMB := 2
const SPINS := 8.0


func _come_apart() -> void:
	var ends := _ends(looks[&"Trunk"])
	var eye := hit.shooter.eyes()
	# It goes through the trunk where they aimed, or as close to that as it can.
	_aim_at(Geometry3D.get_closest_points_between_segments(ends[0].lerp(ends[1], MARGIN),
			ends[1].lerp(ends[0], MARGIN), eye, eye + hit.shooter.look() * eye.distance_to(ends[0]))[0])
	for way: float in [1.0, -1.0]:
		for piece in _slice(0.0, FAR) if way > 0.0 else _slice(-FAR, 0.0):
			var off := (across * APART + along * ALONG) * way
			var spin := Vector3.UP.cross(off).normalized() * FALLS\
					+ any_way() * (SPINS if piece.looks.get_child_count() <= LIMB else 1.0)
			piece.fly_off(velocity * 0.6 + hit.push + aim * PUSHED + off + Vector3.UP * randf_range(1.5, 2.5), spin, BEAT)
	for look: MeshInstance3D in looks.values():
		look.free()
	_cool_down()
	if not is_own:
		_after(BEAT, func() -> void:
			Effects.slice(self, middle + through, along, color, hit.gun.color)
			Effects.sound(self, middle + through, THROUGH, -8.0))
