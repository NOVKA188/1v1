class_name Lookout
extends RefCounted
## Finds games on the same network, so nobody there needs a code.

const ASK_EVERY := 1.0
const FORGET_AFTER := 3.5

var _wire: Wire
var _wait := 0.0
## What each host answered and how long ago, by their secret. A host may answer from
## several addresses. The first one is as good as any.
var _found := {}


func _init(wire: Wire) -> void:
	_wire = wire


func step(delta: float) -> void:
	for secret: int in _found.keys():
		_found[secret].age += delta
		if _found[secret].age > FORGET_AFTER:
			_found.erase(secret)
	_wait -= delta
	if _wait <= 0.0:
		_wait = ASK_EVERY
		_ask()


func hear(packet: Wire.Packet) -> void:
	if Packets.kind_of(packet.data) == Packets.Kind.HERE and packet.data.size() >= 8:
		var secret := packet.data.decode_u32(4)
		_found.get_or_add(secret, {code = JoinCode.new(secret, [packet.from])}).age = 0.0


func games() -> Array[JoinCode]:
	var codes: Array[JoinCode] = []
	for game: Dictionary in _found.values():
		codes.append(game.code)
	return codes


## Everybody on the network, and this PC itself.
func _ask() -> void:
	var question := Packets.begin(Packets.Kind.SEEK).data_array
	var places := PackedStringArray(["127.0.0.1", "255.255.255.255"])
	for ip in _wire.own_addresses():
		places.append(ip.rsplit(".", true, 1)[0] + ".255")
	for place in places:
		for i in Wire.PORTS:
			_wire.send("%s:%d" % [place, Wire.PORT + i], question)
