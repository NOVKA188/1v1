class_name Wire
extends RefCounted
## Sends packets to other PCs and receives them. Addresses are written "ip:port".

## Where a host listens, or on one of the next few if this is taken.
const PORT := 12662
const PORTS := 4


class Packet:
	var from := ""
	var data := PackedByteArray()

	func _init(sender: String, content: PackedByteArray) -> void:
		from = sender
		data = content


## One for old addresses (IPv4) and, if this PC has any, one for new ones (IPv6).
var _old: PacketPeerUDP
var _new: PacketPeerUDP


## Hosts listen where others look for them. Everybody else takes any free port.
func open(as_host: bool) -> bool:
	close()
	_old = _listen("0.0.0.0", as_host)
	if _old == null:
		return false
	_old.set_broadcast_enabled(true)
	if own_addresses(true):
		_new = _listen("::", as_host)
	return true


func close() -> void:
	for socket: PacketPeerUDP in [_old, _new]:
		if socket:
			socket.close()
	_old = null
	_new = null


func send(to: String, data: PackedByteArray) -> void:
	var parts := to.rsplit(":", true, 1)
	var socket := _new if ":" in parts[0] else _old
	if socket and parts[0].is_valid_ip_address():
		socket.set_dest_address(parts[0], parts[1].to_int())
		socket.put_packet(data)


## Returns null once there is nothing more.
func receive() -> Packet:
	for socket: PacketPeerUDP in [_old, _new]:
		while socket and socket.get_available_packet_count() > 0:
			var data := socket.get_packet()
			if socket.get_packet_error() == OK:
				return Packet.new("%s:%d" % [socket.get_packet_ip(), socket.get_packet_port()], data)
	return null


func port() -> int:
	return _old.get_local_port()


func has_new_addresses() -> bool:
	return _new != null


## The addresses this PC has itself, without a port. Mostly they only work on the
## same network.
func own_addresses(new_style := false) -> PackedStringArray:
	var found := PackedStringArray()
	for ip in IP.get_local_addresses():
		if new_style:
			# Only these can be reached from outside.
			if ":" in ip and ip[0] in ["2", "3"]:
				found.append(ip)
		elif "." in ip and not (ip.begins_with("127.") or ip.begins_with("169.254.")):
			found.append(ip)
	return found


func _listen(on: String, as_host: bool) -> PacketPeerUDP:
	var socket := PacketPeerUDP.new()
	for i in PORTS if as_host else 0:
		if socket.bind(PORT + i, on) == OK:
			return socket
	return socket if socket.bind(0, on) == OK else null
