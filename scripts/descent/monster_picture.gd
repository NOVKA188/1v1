class_name MonsterPicture
extends RefCounted
## Where a monster is at one moment and what it is up to, small enough to send dozens of them many
## times a second.

const SIZE := 14
## It stands before a bundle of them, where the pictures of fighters have a seat. After it come
## the floor, how many there are, and the time.
const MARK := 255
const HEADER := 7
const TICKS := Snapshot.TICKS
const CENTIMETRES := 100.0
## Steps in a whole turn, or in half of one either way.
const STEPS := 65536
const HALF_STEPS := 32767.0

## Seconds on the clock of the game that decides.
var time := 0.0
var number := 0
var kind := 0
var state := Monster.State.HUNT
var position := Vector3.ZERO
var yaw := 0.0
## Only the Giant has these: how far its light points up, and what it is doing.
var tilt := 0.0
var act := 0
## What is left of its health, as a share.
var health := 1.0


static func bundle(floor_number: int, now: float, pictures: Array[MonsterPicture]) -> PackedByteArray:
	var data := StreamPeerBuffer.new()
	data.put_u8(MARK)
	data.put_u8(floor_number)
	data.put_u8(pictures.size())
	data.put_u32(roundi(now * TICKS))
	for picture in pictures:
		picture._write(data)
	return data.data_array


## Which floor a bundle is about, or 0 if it is none.
static func floor_of(bytes: PackedByteArray) -> int:
	return bytes[1] if bytes.size() >= HEADER and bytes[0] == MARK and bytes.size() == HEADER + bytes[2] * SIZE else 0


static func unpack(bytes: PackedByteArray) -> Array[MonsterPicture]:
	var data := StreamPeerBuffer.new()
	data.data_array = bytes
	data.seek(3)
	var now := data.get_u32() / TICKS
	var pictures: Array[MonsterPicture] = []
	for i in bytes[2]:
		var picture := MonsterPicture.new()
		picture.time = now
		if picture._read(data):
			pictures.append(picture)
	return pictures


func _write(data: StreamPeerBuffer) -> void:
	data.put_u8(number)
	data.put_u8(kind << 4 | state)
	for axis in 3:
		data.put_16(clampi(roundi(position[axis] * CENTIMETRES), -32767, 32767))
	data.put_u16(roundi(fposmod(yaw, TAU) / TAU * STEPS) % STEPS)
	data.put_16(roundi(clampf(tilt / PI, -1.0, 1.0) * HALF_STEPS))
	data.put_u8(act)
	data.put_u8(ceili(clampf(health, 0.0, 1.0) * 255.0))


## Returns false if there is no such monster.
func _read(data: StreamPeerBuffer) -> bool:
	number = data.get_u8()
	var what := data.get_u8()
	kind = what >> 4
	state = (what & 15) as Monster.State
	for axis in 3:
		position[axis] = data.get_16() / CENTIMETRES
	yaw = data.get_u16() * TAU / STEPS
	tilt = data.get_16() / HALF_STEPS * PI
	act = data.get_u8()
	health = data.get_u8() / 255.0
	return kind < MonsterKind.NAMES.size() and state in Monster.State.values() and act in Giant.Act.values()
