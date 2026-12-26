class_name HandPose
extends RefCounted
## Where a hand is at one moment of a move and how it is turned, away from where it holds a
## gun at rest, and how far the thing in it has moved on its own.

## Seconds since the move began.
var time := 0.0
var place := Vector3.ZERO
var turn := Quaternion.IDENTITY
## How often each part that turns on its own has gone around by then.
var spins: PackedFloat64Array = []
## How far the thing has slipped out of the fist for that, from 0 to 1.
var slip := 0.0


## A row of a blade's move: the time, the place, where the blade points, the side its tip
## bends to, the spins and the slip.
static func with_blade(row: Array) -> HandPose:
	var down := -(row[2] as Vector3).normalized()
	var side := -(row[3] as Vector3).slide(down).normalized()
	return _of(row, Basis(side, down, side.cross(down)), row.slice(4, -1))


## A row of a gun's move: the time, the place, the turn in degrees, the spins and the slip.
static func with_gun(row: Array) -> HandPose:
	return _of(row, Basis.from_euler(row[2] * (PI / 180.0)), row.slice(3, -1))


## The pose at that moment of a move, which is a list of poses in the order of their times.
static func during(move: Array[HandPose], now: float) -> HandPose:
	var next := 1
	while next < move.size() and move[next].time <= now:
		next += 1
	if next == move.size():
		return move[-1]
	var a := move[next - 1]
	var b := move[next]
	var before := move[maxi(next - 2, 0)]
	var after := move[mini(next + 1, move.size() - 1)]
	var share := (now - a.time) / (b.time - a.time)
	var times := [b.time - a.time, before.time - a.time, after.time - a.time]
	var pose := HandPose.new()
	pose.time = now
	pose.place = a.place.cubic_interpolate_in_time(b.place, before.place, after.place, share, times[0], times[1], times[2])
	pose.turn = a.turn.spherical_cubic_interpolate_in_time(b.turn, before.turn, after.turn, share, times[0], times[1], times[2])
	for i in a.spins.size():
		pose.spins.append(cubic_interpolate_in_time(a.spins[i], b.spins[i], before.spins[i], after.spins[i],
				share, times[0], times[1], times[2]))
	pose.slip = lerpf(a.slip, b.slip, smoothstep(0.0, 1.0, share))
	return pose


static func _of(row: Array, turned: Basis, all_spins: Array) -> HandPose:
	var pose := HandPose.new()
	pose.time = row[0]
	pose.place = row[1]
	pose.turn = turned.get_rotation_quaternion()
	pose.spins = all_spins
	pose.slip = row[-1]
	return pose
