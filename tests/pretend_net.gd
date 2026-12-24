extends RefCounted
## A pretend internet for tests. Packets take their time, get lost or arrive twice,
## and the routers in front of the PCs behave like real ones.

enum Door {
	## Whoever knows the way gets in.
	OPEN,
	## Only somebody who was called gets in.
	SHUT,
	## The same, and the way in is another one for everybody who was called.
	CONFUSING,
}

const SERVER := "198.51.100.7:3478"
const SERVER_TWO := "198.51.100.8:3478"


## A PC's way into this network.
class PretendWire extends Wire:
	var net: RefCounted
	var ip := ""
	var router: Router
	var inbox: Array[Packet] = []
	var sent := 0
	var _port := 0

	func open(as_host: bool) -> bool:
		_port = PORT if as_host else 40000 + net.random.randi_range(0, 999)
		return true

	func close() -> void:
		_port = 0

	func send(to: String, data: PackedByteArray) -> void:
		sent += 1
		if _port:
			net.post(self, to, data.duplicate())

	func receive() -> Packet:
		return inbox.pop_front()

	func port() -> int:
		return _port

	func has_new_addresses() -> bool:
		return false

	func own_addresses(_new_style := false) -> PackedStringArray:
		return [ip]


class Router:
	var ip := ""
	var door := Door.SHUT
	## Which port outside belongs to whom inside, and whom they called through it.
	var inside := {}
	var called := {}
	## Which port somebody came in by. Answers leave the same way.
	var _came_by := {}
	var _next := 50000

	func way_out(from: String, to: String) -> String:
		if _came_by.has(from + ">" + to):
			return "%s:%d" % [ip, _came_by[from + ">" + to]]
		var key := from + ">" + to if door == Door.CONFUSING else from
		for port: int in inside:
			if inside[port] == key:
				called[port].append(to)
				return "%s:%d" % [ip, port]
		_next += 7
		inside[_next] = key
		called[_next] = [to]
		return "%s:%d" % [ip, _next]

	## Empty if nobody gets in here.
	func way_in(port: int, from: String) -> String:
		if not inside.has(port) or (door != Door.OPEN and from not in called[port] and "*" not in called[port]):
			return ""
		var to: String = inside[port].get_slice(">", 0)
		_came_by.get_or_add(to + ">" + from, port)
		return to


## Does what a router does when a game asks it to let friends in.
class PretendPort extends RouterPort:
	var router: Router
	var pc := ""
	var agrees := true
	var was_asked := false

	func open(port: int) -> void:
		if was_asked:
			return
		was_asked = true
		_has_answer = true
		if agrees:
			router.inside[port] = "%s:%d" % [pc, port]
			router.called[port] = ["*"]
			address = "%s:%d" % [router.ip, port]

	func close() -> void:
		_is_closed = true
		if agrees:
			router.inside.erase(_port)


var random := RandomNumberGenerator.new()
var delay := 0.0
var jitter := 0.0
var loss := 0.0
var doubles := 0.0
## Nothing gets through at all.
var is_cut := false

var _time := 0.0
var _wires: Array[PretendWire] = []
var _routers: Array[Router] = []
var _flying: Array[Dictionary] = []


## A PC straight on the internet, without a router.
func pc(ip: String) -> PretendWire:
	return _add(ip, null)


func pc_behind(router: Router, ip: String) -> PretendWire:
	return _add(ip, router)


func router(ip: String, door: Door) -> Router:
	var new := Router.new()
	new.ip = ip
	new.door = door
	_routers.append(new)
	return new


func now() -> float:
	return _time


func step(delta: float) -> void:
	_time += delta
	var due := _flying.filter(func(each: Dictionary) -> bool: return each.at <= _time)
	_flying = _flying.filter(func(each: Dictionary) -> bool: return each.at > _time)
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	for packet: Dictionary in due:
		_arrive(packet.to, packet.from, packet.data)


func post(wire: PretendWire, to: String, data: PackedByteArray) -> void:
	var from := "%s:%d" % [wire.ip, wire.port()]
	var ip := to.rsplit(":", true, 1)[0]
	for other in _wires:
		# The same network, or this very PC.
		if other.router == wire.router and wire.router and (ip in [other.ip, "255.255.255.255"] or ip == "127.0.0.1" and other.ip == wire.ip):
			if other.port() == to.rsplit(":", true, 1)[1].to_int():
				other.inbox.append(Wire.Packet.new(from, data))
	if ip.begins_with("192.168.") or ip.begins_with("255.") or ip.begins_with("127."):
		return
	if wire.router:
		from = wire.router.way_out(from, to)
	for i in 2 if random.randf() < doubles else 1:
		if not is_cut and random.randf() >= loss:
			_flying.append({at = _time + delay + random.randf() * jitter, to = to, from = from, data = data})


func _arrive(to: String, from: String, data: PackedByteArray) -> void:
	if to in [SERVER, SERVER_TWO]:
		_flying.append({at = _time + delay, to = from, from = to, data = stun_answer(data.slice(8, 20), from)})
		return
	var ip := to.rsplit(":", true, 1)[0]
	var port := to.rsplit(":", true, 1)[1].to_int()
	var behind: Router = null
	for each in _routers:
		if each.ip == ip:
			var inner := each.way_in(port, from)
			if inner == "":
				return
			behind = each
			ip = inner.rsplit(":", true, 1)[0]
			port = inner.rsplit(":", true, 1)[1].to_int()
	for wire in _wires:
		if wire.ip == ip and wire.router == behind and wire.port() == port:
			wire.inbox.append(Wire.Packet.new(from, data))


## What a STUN server says to somebody it sees at this address.
static func stun_answer(id: PackedByteArray, address: String) -> PackedByteArray:
	var answer := StreamPeerBuffer.new()
	answer.big_endian = true
	answer.put_u16(0x0101)
	answer.put_u16(12)
	answer.put_u32(0x2112A442)
	answer.put_data(id)
	answer.put_u16(0x0020)
	answer.put_u16(8)
	answer.put_u16(1)
	answer.put_u16(address.get_slice(":", 1).to_int() ^ 0x2112)
	var ip := 0
	for number in address.get_slice(":", 0).split("."):
		ip = ip << 8 | number.to_int()
	answer.put_u32(ip ^ 0x2112A442)
	return answer.data_array


func _add(ip: String, router: Router) -> PretendWire:
	var wire := PretendWire.new()
	wire.net = self
	wire.ip = ip
	wire.router = router
	_wires.append(wire)
	return wire
