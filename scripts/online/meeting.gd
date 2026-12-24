class_name Meeting
extends RefCounted
## Gets two games in touch without a server in between. A host can meet one friend after
## the other, also while they are playing.
##
## A home router keeps strangers out, but lets answers in. So the friend calls every
## address in the host's code. If the host's router does not let them in, the friend
## sends back a code of their own, and the host calls too: calling somebody opens
## your own router for them.

## Both can hear each other. From here on, a Link takes over. Somebody who comes back is
## the same caller as before.
signal met(address: String, session: int, caller: int)
signal refused(why: Refusal, their_version: String)

enum Refusal { OTHER_VERSION, BUSY }

const CALL_EVERY := 0.2
## A PC can get another address, but asking Windows for them takes a moment.
const LOOK_AGAIN := 5.0
## Only then does a friend need their router's help, too.
const HOPE := 3.0
## A router has this long to answer. After that, the code goes without it, and gets
## another address if the router still agrees.
const PATIENCE := 3.0
## A call is a number of 32 bits. The first ones say who calls, and these which of their
## calls it is.
const CALL_BITS := 12

## What to send to the other side. Null until it is known.
var code: JoinCode
## A friend plays with the host already, or the host has no room for another one.
var busy := false
## For how long this side has been calling the other. 0 while it only waits.
var calling_for := 0.0
var finder: AddressFinder

var _wire: Wire
var _version := ""
var _secret := 0
var _is_host := false
var _router: RouterPort
## Whom to call.
var _addresses := PackedStringArray()
var _time := 0.0
var _call_wait := 0.0
var _code_wait := 0.0
## A friend picks a number, so the host can tell a new call from an old one.
var _call_id := 0
## What the host tells each of these calls to use from then on. Once they do, the two have
## met and it is not in here any more.
var _sessions := {}


func _init(wire: Wire, version: String, router: RouterPort = null, servers := AddressFinder.SERVERS) -> void:
	_wire = wire
	_version = version
	_router = router
	finder = AddressFinder.new(wire, servers)


func host() -> void:
	_is_host = true
	_secret = _number()
	if _router:
		_router.open(_wire.port())


## The caller is a number that nobody else has, always the same for this game.
func join(theirs: JoinCode, caller: int) -> void:
	_secret = theirs.secret
	_call_id = caller << CALL_BITS | (_number() & ((1 << CALL_BITS) - 1))
	_addresses = theirs.addresses.duplicate()


## Calls a friend whose own calls did not come through. Returns false if their code
## belongs to another game.
func call_back(theirs: JoinCode) -> bool:
	if theirs.secret != _secret:
		return false
	_addresses = theirs.addresses.duplicate()
	calling_for = 0.0
	return true


func step(delta: float) -> void:
	if busy and not _is_host:
		return
	_time += delta
	finder.step(delta)
	if _router and _time > HOPE:
		_router.open(_wire.port())
	_code_wait -= delta
	if _code_wait <= 0.0 and not busy:
		_find_code()
		_code_wait = LOOK_AGAIN if code and _has_router_answered() else CALL_EVERY

	if _addresses:
		calling_for += delta
	_call_wait -= delta
	if _call_wait <= 0.0 and not busy:
		_call_wait = CALL_EVERY
		for address in _addresses:
			_call(address)


func hear(packet: Wire.Packet) -> void:
	if finder.hear(packet):
		return
	var data := Packets.content(packet.data) if packet.data.size() >= 4 else null
	match Packets.kind_of(packet.data):
		Packets.Kind.HELLO when _is_host and data.get_available_bytes() >= 8:
			_answer(packet.from, data.get_u32(), data.get_u32(), Packets.rest_as_text(data))
		Packets.Kind.PLAY when _is_host and data.get_available_bytes() >= 4:
			var session := data.get_u32()
			var call_id: Variant = _sessions.find_key(session)
			if call_id != null and not busy:
				_sessions.erase(call_id)
				_stop_calling(packet.from)
				met.emit(packet.from, session, call_id >> CALL_BITS)
		Packets.Kind.SEEK when _is_host and not busy and _is_near(packet.from):
			var here := Packets.begin(Packets.Kind.HERE)
			here.put_u32(_secret)
			_wire.send(packet.from, here.data_array)
		Packets.Kind.WELCOME when _is_calling() and data.get_available_bytes() >= 8:
			if data.get_u32() == _call_id:
				busy = true
				met.emit(packet.from, data.get_u32(), 0)
		Packets.Kind.REFUSE when _is_calling() and data.get_available_bytes() >= 5:
			if data.get_u32() == _call_id:
				refused.emit(data.get_u8(), Packets.rest_as_text(data))
		Packets.Kind.KNOCK when _is_calling() and data.get_available_bytes() >= 4:
			# Their router may use another port for us than the one in their code.
			if data.get_u32() == _secret and packet.from not in _addresses and _addresses.size() < 20:
				_addresses.append(packet.from)


func close() -> void:
	if _router:
		_router.close()


func _is_calling() -> bool:
	return not _is_host and not busy


## The one the host was calling back is there. If it is somebody else, it calls on.
func _stop_calling(met_at: String) -> void:
	var ip := _ip(met_at)
	if Array(_addresses).any(func(address: String) -> bool: return _ip(address) == ip):
		_addresses.clear()
		calling_for = 0.0


func _call(address: String) -> void:
	var packet := Packets.begin(Packets.Kind.KNOCK if _is_host else Packets.Kind.HELLO)
	packet.put_u32(_secret)
	if not _is_host:
		packet.put_u32(_call_id)
		packet.put_data(_version.to_utf8_buffer())
	_wire.send(address, packet.data_array)


func _answer(from: String, secret: int, call_id: int, version: String) -> void:
	if secret != _secret and not (secret == 0 and _is_near(from)):
		return
	if version == _version and not busy:
		var welcome := Packets.begin(Packets.Kind.WELCOME)
		welcome.put_u32(call_id)
		welcome.put_u32(_sessions.get_or_add(call_id, _number()))
		_wire.send(from, welcome.data_array)
		return
	var why := Refusal.BUSY if busy else Refusal.OTHER_VERSION
	var no := Packets.begin(Packets.Kind.REFUSE)
	no.put_u32(call_id)
	no.put_u8(why)
	no.put_data(_version.to_utf8_buffer())
	_wire.send(from, no.data_array)
	if why == Refusal.OTHER_VERSION:
		refused.emit(why, version)


func _has_router_answered() -> bool:
	return _router == null or _router.has_answer()


## Once the servers and the router have answered, or took too long.
func _find_code() -> void:
	var late := PATIENCE if _is_host else HOPE + PATIENCE
	if not finder.is_done() or not (_has_router_answered() or _time > late):
		return
	var outside := finder.addresses()
	var at := PackedStringArray()
	for ip in _wire.own_addresses():
		at.append("%s:%d" % [ip, _wire.port()])
	for address in outside:
		if address not in at:
			at.append(address)
	if _is_host:
		# Somebody may have opened this port in the router by hand.
		for address in outside:
			var by_hand := "%s:%d" % [_ip(address), _wire.port()]
			if by_hand not in at:
				at.append(by_hand)
	# A router behind another router only opens the inner door.
	if _router and _router.address and _router.address not in at:
		var ip := _router.address.get_slice(":", 0)
		if outside.is_empty() or Array(outside).any(func(each: String) -> bool: return each.begins_with(ip + ":")):
			at.append(_router.address)
	if code == null or code.addresses != at:
		code = JoinCode.new(_secret, at)


static func _ip(address: String) -> String:
	return address.rsplit(":", true, 1)[0]


## On the same network, or on one that a VPN makes look like it.
static func _is_near(address: String) -> bool:
	if address.begins_with("127.") or address.begins_with("10.") or address.begins_with("192.168."):
		return true
	var second := address.get_slice(".", 1).to_int()
	return (address.begins_with("172.") and second in range(16, 32))\
			or (address.begins_with("100.") and second in range(64, 128))


## Any number but 0.
static func _number() -> int:
	return randi() | 1
