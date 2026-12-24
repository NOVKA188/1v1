class_name Packets
## How every packet between two games begins. Whatever else arrives is ignored.

enum Kind {
	## A friend calls a host.
	HELLO,
	WELCOME,
	REFUSE,
	## A host calls a friend, to open their own router for them.
	KNOCK,
	## Is there a game on this network, and the answer.
	SEEK,
	HERE,
	## Everything during a match, and the end of it.
	PLAY,
	BYE,
}

## "1v1" in bytes. The kind takes the fourth.
const MARK := 0x317631


static func begin(kind: Kind) -> StreamPeerBuffer:
	var packet := StreamPeerBuffer.new()
	packet.put_u32(MARK | kind << 24)
	return packet


## Returns -1 if this is not from a game like this one.
static func kind_of(data: PackedByteArray) -> int:
	if data.size() < 4 or data.decode_u32(0) & 0xFFFFFF != MARK:
		return -1
	return data.decode_u32(0) >> 24


## What comes after the beginning.
static func content(data: PackedByteArray) -> StreamPeerBuffer:
	var packet := StreamPeerBuffer.new()
	packet.data_array = data
	packet.seek(4)
	return packet


## Only plain letters, digits and signs.
static func rest_as_text(packet: StreamPeerBuffer) -> String:
	var bytes: PackedByteArray = packet.get_data(mini(packet.get_available_bytes(), 40))[1]
	var is_plain := Array(bytes).all(func(byte: int) -> bool: return byte > 31 and byte < 127)
	return bytes.get_string_from_ascii() if is_plain else "?"
