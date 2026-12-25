class_name Snapshot
extends RefCounted
## What a fighter looks like at one moment, small enough to send many times a
## second.

const SIZE := 48
const TICKS := 120.0
## As long as nobody knows better, somebody goes on the way they went for this long.
const GUESS := 0.1

enum { LOW = 8, DOWN = 16, AWAY = 32, REVEALED = 64, BEYOND = 128 }
## The gun in hand and the bullets that are ready to go share a byte. These bits are for
## the gun.
const GUN_BITS := 5

## Seconds on the clock of whoever sent it.
var time := 0.0
## Goes up each time they appear somewhere new. Counts up to 255 and starts over.
var life := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var mode := MoveState.Mode.AIR
var low := false
## Points out of the ground, or out of the wall while they are on one. In the air
## there may be nothing to point out of.
var normal := Vector3.UP
var yaw := 0.0
var pitch := 0.0
var steps := 0.0
var health := 0.0
var gun := 0
## How many bullets of their revolver are ready to go.
var charged := 0
## How far they have zoomed in, from 0 to 1.
var zoomed := 0.0
var down := false
## They have the menu open.
var away := false
## They made no sound for too long.
var revealed := false
## Changes each time they go through a gate. Nobody was anywhere between the two places.
var is_beyond := false


static func of(fighter: Fighter, now: float) -> Snapshot:
	var s := fighter.state
	var made := Snapshot.new()
	made.time = now
	made.life = fighter.life
	made.position = s.position
	made.velocity = s.velocity
	made.mode = s.mode
	made.low = s.low
	made.normal = s.ground_normal if s.on_ground() else s.wall_normal
	made.yaw = fighter.yaw
	made.pitch = fighter.pitch
	made.steps = fighter.steps
	made.health = fighter.health
	made.gun = fighter.guns.current
	made.charged = fighter.guns.charged
	made.zoomed = fighter.zoomed
	made.down = fighter.down
	made.revealed = fighter.is_revealed
	made.is_beyond = s.gates % 2 == 1
	return made


func to_bytes() -> PackedByteArray:
	var data := StreamPeerBuffer.new()
	data.put_u32(roundi(time * TICKS))
	data.put_u8(life)
	for value: float in [position.x, position.y, position.z, yaw, pitch, steps, health]:
		data.put_float(value)
	for value: float in [velocity.x, velocity.y, velocity.z, normal.x, normal.y, normal.z]:
		data.put_half(value)
	data.put_u8(mode | (LOW if low else 0) | (DOWN if down else 0) | (AWAY if away else 0)
			| (REVEALED if revealed else 0) | (BEYOND if is_beyond else 0))
	data.put_u8(gun | charged << GUN_BITS)
	data.put_u8(roundi(clampf(zoomed, 0.0, 1.0) * 255.0))
	return data.data_array


## Returns null if this is not one.
static func from_bytes(bytes: PackedByteArray) -> Snapshot:
	if bytes.size() != SIZE:
		return null
	var data := StreamPeerBuffer.new()
	data.data_array = bytes
	var made := Snapshot.new()
	made.time = data.get_u32() / TICKS
	made.life = data.get_u8()
	made.position = Vector3(data.get_float(), data.get_float(), data.get_float())
	made.yaw = data.get_float()
	made.pitch = data.get_float()
	made.steps = data.get_float()
	made.health = data.get_float()
	made.velocity = Vector3(data.get_half(), data.get_half(), data.get_half())
	made.normal = Vector3(data.get_half(), data.get_half(), data.get_half())
	var flags := data.get_u8()
	made.mode = (flags & 7) as MoveState.Mode
	made.low = flags & LOW
	made.down = flags & DOWN
	made.away = flags & AWAY
	made.revealed = flags & REVEALED
	made.is_beyond = flags & BEYOND
	var hands := data.get_u8()
	made.gun = hands & ((1 << GUN_BITS) - 1)
	made.charged = mini(hands >> GUN_BITS, Revolver.CHAMBERS)
	made.zoomed = data.get_u8() / 255.0
	return made if made._makes_sense() else null


## How they looked in between, from this one at 0 to the next one at 1.
func towards(next: Snapshot, share: float) -> Snapshot:
	var made := Snapshot.new()
	made.time = lerpf(time, next.time, share)
	made.life = life
	made.position = position.lerp(next.position, share)
	made.velocity = velocity.lerp(next.velocity, share)
	made.normal = normal
	made.yaw = lerp_angle(yaw, next.yaw, share)
	made.pitch = lerpf(pitch, next.pitch, share)
	made.steps = lerpf(steps, next.steps, share)
	made.mode = mode
	made.low = low
	made.health = health
	made.gun = gun
	made.charged = charged
	made.zoomed = lerpf(zoomed, next.zoomed, share)
	made.down = down
	made.away = away
	made.revealed = revealed
	made.is_beyond = is_beyond
	return made


## The same, but the next one comes that many seconds later, and may be somewhere else.
func on_the_way_to(next: Snapshot, share: float, seconds: float) -> Snapshot:
	# Nobody runs from one life to the next.
	if next.life != life:
		return self
	if next.is_beyond == is_beyond:
		return towards(next, share)
	# Up to the gate they went into. The next place is behind the other one.
	return later(share * seconds)


## A moment later, for all that is known.
func later(seconds: float) -> Snapshot:
	var made := towards(self, 0.0)
	made.time += seconds
	made.position += velocity * minf(seconds, GUESS)
	return made


func _makes_sense() -> bool:
	return is_finite(time + yaw + pitch + steps + health) and position.is_finite() and velocity.is_finite()\
			and normal.is_finite()\
			and (normal.length() > 0.5 or mode in [MoveState.Mode.AIR, MoveState.Mode.HOOK, MoveState.Mode.RAIL])\
			and mode in MoveState.Mode.values()
