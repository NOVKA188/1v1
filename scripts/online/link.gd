class_name Link
extends RefCounted
## The connection to one other game. Packets can get lost, or come late or twice.
## So everything that has to arrive goes along in every packet until the other side
## has it. What is soon outdated anyway is sent once.

## Something that had to arrive did, in the order it was sent.
signal heard(message: Array)
## The latest look at what is going on over there.
signal seen(picture: PackedByteArray)
## They left, or nothing has come from over there for too long.
signal closed(they_left: bool)

const LOST_AFTER := 8.0
## Bytes of messages in one packet. Together with a picture it must not get much larger
## than 1200, or it might be split up on the way.
const PORTION := 800
const LONGEST := 1 << 16

var address: String
var session: int
## Seconds a packet takes there and back.
var ping := 0.0
## Seconds since the last packet from over there.
var silence := 0.0
var is_open := true
## A real clock, in seconds. On a slow PC many ticks happen at once, and with their
## time the ping could even be negative. Tests put a pretend one here.
var clock := func() -> float: return Time.get_ticks_usec() / 1000000.0

var _wire: Wire
var _their_time := 0
var _got_their_time_at := 0.0

## Messages as one long row of bytes: what they do not have yet, and how much they
## already had before that.
var _out := PackedByteArray()
var _out_before := 0
var _in := PackedByteArray()
var _in_total := 0


func _init(wire: Wire, to: String, shared_session: int) -> void:
	_wire = wire
	address = to
	session = shared_session


func step(delta: float) -> void:
	silence += delta
	if silence > LOST_AFTER:
		_end(false)


## Makes sure they get this.
func tell(message: Array) -> void:
	var bytes := var_to_bytes(message)
	var length := PackedByteArray([0, 0, 0, 0])
	length.encode_u32(0, bytes.size())
	_out.append_array(length + bytes)


## Bytes of messages that they may not have yet.
func waiting() -> int:
	return _out.size()


## Sends one packet with the messages still on their way and this picture.
func send(picture := PackedByteArray()) -> void:
	if not is_open:
		return
	var packet := Packets.begin(Packets.Kind.PLAY)
	packet.put_u32(session)
	var now: float = clock.call()
	packet.put_u32(_milliseconds(now))
	# Their own time, had they sent it just now.
	packet.put_u32(_their_time + _milliseconds(now - _got_their_time_at) if _their_time else 0)
	packet.put_u32(_in_total)
	packet.put_u32(_out_before)
	var portion := _out.slice(0, PORTION)
	packet.put_u16(portion.size())
	packet.put_data(portion)
	packet.put_data(picture)
	_wire.send(address, packet.data_array)


func hear(packet: Wire.Packet) -> void:
	if not is_open or packet.data.size() < 8 or packet.data.decode_u32(4) != session:
		return
	match Packets.kind_of(packet.data):
		Packets.Kind.BYE:
			_end(true)
		Packets.Kind.PLAY:
			_read(packet)


## Tells them that you leave, and hears nothing more from them.
func leave() -> void:
	var packet := Packets.begin(Packets.Kind.BYE)
	packet.put_u32(session)
	for i in 5:
		_wire.send(address, packet.data_array)
	is_open = false


func _read(packet: Wire.Packet) -> void:
	var data := Packets.content(packet.data)
	if data.get_available_bytes() < 22:
		return
	# Routers sometimes change the address in the middle of a match.
	address = packet.from
	silence = 0.0
	data.get_u32()
	_their_time = data.get_u32()
	_got_their_time_at = clock.call()
	var echo := data.get_u32()
	if echo:
		var took := maxi(_milliseconds(_got_their_time_at) - echo, 0) / 1000.0
		ping = lerpf(ping, took, 0.1) if ping else took

	var they_have := data.get_u32() - _out_before
	if they_have > 0 and they_have <= _out.size():
		_out = _out.slice(they_have)
		_out_before += they_have

	var starts := data.get_u32()
	var length := data.get_u16()
	if length > data.get_available_bytes():
		return
	var portion: PackedByteArray = data.get_data(length)[1]
	var known := _in_total - starts
	if known >= 0 and known < length:
		_in.append_array(portion.slice(known))
		_in_total += length - known
	var picture: PackedByteArray = data.get_data(data.get_available_bytes())[1]

	_read_messages()
	if is_open and picture:
		seen.emit(picture)


func _read_messages() -> void:
	while is_open and _in.size() >= 4:
		var length := _in.decode_u32(0)
		if length > LONGEST:
			_end(false)
		elif _in.size() < 4 + length:
			return
		else:
			var message: Variant = bytes_to_var(_in.slice(4, 4 + length))
			_in = _in.slice(4 + length)
			if message is Array and message and message[0] is int:
				heard.emit(message)


func _end(they_left: bool) -> void:
	if is_open:
		is_open = false
		closed.emit(they_left)


## At least 1, as 0 stands for not known yet.
static func _milliseconds(seconds: float) -> int:
	return maxi(roundi(seconds * 1000.0), 1)
