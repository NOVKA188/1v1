class_name AddressFinder
extends RefCounted
## Finds out how the internet sees this PC. A router swaps its own address in on the
## way, so only somebody outside can tell. Public STUN servers do nothing else.

const SERVERS: PackedStringArray = ["stun.l.google.com:19302", "stun.cloudflare.com:3478"]
const ASK_EVERY := 0.4
const GIVE_UP := 3.0
## Routers forget an address nobody uses, so it asks again now and then.
const REFRESH := 15.0

const COOKIE := 0x2112A442
const REQUEST := 0x0001
const ANSWER := 0x0101
const ADDRESS := 0x0020

## The address each server saw.
var seen := {}

var _wire: Wire
var _servers: PackedStringArray
## Server names that are being looked up.
var _lookups := {}
var _id := PackedByteArray()
var _time := 0.0
var _wait := 0.0


func _init(wire: Wire, servers := SERVERS) -> void:
	_wire = wire
	for i in 12:
		_id.append(randi() & 255)
	for server in servers:
		var host := server.get_slice(":", 0)
		if host.is_valid_ip_address():
			_servers.append(server)
			continue
		for kind: IP.Type in [IP.TYPE_IPV4, IP.TYPE_IPV6] if wire.has_new_addresses() else [IP.TYPE_IPV4]:
			_lookups[IP.resolve_hostname_queue_item(host, kind)] = server.get_slice(":", 1)


func step(delta: float) -> void:
	_time += delta
	_wait -= delta
	for lookup: int in _lookups.keys():
		var status := IP.get_resolve_item_status(lookup)
		if status == IP.RESOLVER_STATUS_WAITING:
			continue
		if status == IP.RESOLVER_STATUS_DONE:
			_servers.append("%s:%s" % [IP.get_resolve_item_address(lookup), _lookups[lookup]])
			_wait = 0.0
		IP.erase_resolve_item(lookup)
		_lookups.erase(lookup)
	if _wait <= 0.0:
		_wait = REFRESH if is_done() else ASK_EVERY
		for server in _servers:
			if is_done() or not seen.has(server):
				_ask(server)


func is_done() -> bool:
	return _time > GIVE_UP or (_lookups.is_empty() and seen.size() == _servers.size())


## Every different address it was seen under.
func addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address: String in seen.values():
		if address not in found:
			found.append(address)
	return found


## Some routers use another port for everybody you talk to. Then the one the servers
## saw is no use to anybody else.
func is_different_for_everybody() -> bool:
	var ports := {}
	for address in addresses():
		if not ports.get_or_add(address.rsplit(":", true, 1)[0], address) == address:
			return true
	return false


## Returns whether this was an answer from one of the servers.
func hear(packet: Wire.Packet) -> bool:
	var data := StreamPeerBuffer.new()
	data.big_endian = true
	data.data_array = packet.data
	if packet.data.size() < 20 or data.get_u16() != ANSWER:
		return false
	data.get_u16()
	if data.get_u32() != COOKIE or data.get_data(12)[1] != _id:
		return false
	while data.get_available_bytes() >= 4:
		var kind := data.get_u16()
		var length := data.get_u16()
		if length > data.get_available_bytes():
			break
		var value: PackedByteArray = data.get_data(length)[1]
		# Whatever comes next starts at a multiple of four.
		data.seek(mini(ceili(data.get_position() / 4.0) * 4, data.get_size()))
		if kind == ADDRESS and length in [8, 20]:
			seen[packet.from] = _read_address(value)
	return true


func _ask(server: String) -> void:
	var data := StreamPeerBuffer.new()
	data.big_endian = true
	data.put_u16(REQUEST)
	data.put_u16(0)
	data.put_u32(COOKIE)
	data.put_data(_id)
	_wire.send(server, data.data_array)


## One byte of nothing, one for the kind of address, two for the port, then the
## address. All of it is scrambled, because some routers change every address they
## recognise in a packet.
func _read_address(value: PackedByteArray) -> String:
	var mask := StreamPeerBuffer.new()
	mask.big_endian = true
	mask.put_u32(COOKIE)
	mask.put_data(_id)
	var port := (value[2] ^ mask.data_array[0]) << 8 | (value[3] ^ mask.data_array[1])
	var bytes := PackedByteArray()
	for i in value.size() - 4:
		bytes.append(value[4 + i] ^ mask.data_array[i])
	bytes.append(port >> 8)
	bytes.append(port & 255)
	return JoinCode.to_address(bytes)
