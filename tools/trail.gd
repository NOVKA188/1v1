extends RefCounted
## Where somebody has been, and how often shots would have missed them there. Whoever
## shoots is late by a moment and aims at where they seemed to be going, straight on or
## in a curve, whichever is better.

const TICK := 1.0 / 120.0
## Ticks somebody is late with a bullet and with a rocket, and metres that are a miss.
const LATE: Array[int] = [24, 72]
const MISS: Array[float] = [0.4, 1.5]
const TURN_TICKS := 6

var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _shots := 0
var _missed := 0.0


func start_over() -> void:
	_at.clear()
	_speed.clear()


func add(s: MoveState, is_shot_at := true) -> void:
	_at.append(s.position)
	_speed.append(s.velocity)
	# Looking every fourth tick is enough.
	var newest := _at.size() - 1
	if not is_shot_at or newest < LATE[-1] + TURN_TICKS or newest % 4 > 0:
		return
	for kind in LATE.size():
		var then := newest - LATE[kind]
		var time := LATE[kind] * TICK
		var speed := _speed[then]
		var before := _speed[then - TURN_TICKS]
		var turning := Vector2(speed.x, speed.z).angle_to(Vector2(before.x, before.z)) / (TURN_TICKS * TICK)
		var way := _at[newest] - _at[then]
		var straight := way - speed * time
		var curved := way - speed.rotated(Vector3.UP, turning * time * 0.5) * time
		# From four sides.
		for side in 4:
			var across := Vector3.RIGHT.rotated(Vector3.UP, side * PI / 4.0)
			var off := minf(absf(straight.dot(across)), absf(curved.dot(across)))
			_missed += float(off > MISS[kind])
			_shots += 1


## From 0 to 1.
func missed() -> float:
	return _missed / maxi(_shots, 1)
