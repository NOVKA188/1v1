extends "res://tests/test_case.gd"
## Two games find each other on a pretend internet and keep in touch, however bad
## the connection is.

const PretendNet := preload("res://tests/pretend_net.gd")
const Door := PretendNet.Door
const TICK := 1.0 / 120.0

var _net: PretendNet


## One game at one end of the line. It only has room for one friend.
class End:
	var wire: Wire
	var meeting: Meeting
	var link: Link
	var heard: Array[Array] = []
	var pictures: Array[PackedByteArray] = []
	var refusals: Array = []
	var ending := ""
	## The number of whoever called.
	var caller := 0

	func _init(on: Wire, version := "1", router: RouterPort = null) -> void:
		wire = on
		meeting = Meeting.new(wire, version, router, [PretendNet.SERVER, PretendNet.SERVER_TWO])
		meeting.met.connect(func(address: String, session: int, who_calls: int) -> void:
			caller = who_calls
			meeting.busy = true
			link = Link.new(wire, address, session)
			link.clock = wire.net.now
			link.heard.connect(func(message: Array) -> void: heard.append(message))
			link.seen.connect(func(picture: PackedByteArray) -> void: pictures.append(picture))
			link.closed.connect(func(they_left: bool) -> void: ending = "left" if they_left else "lost"))
		meeting.refused.connect(func(why: Meeting.Refusal, version_there: String) -> void:
			refusals.append([why, version_there]))

	func step(send_now: bool) -> void:
		if link:
			link.step(TICK)
		meeting.step(TICK)
		while true:
			var packet := wire.receive()
			if packet == null:
				break
			if link:
				link.hear(packet)
			meeting.hear(packet)
		if link and send_now:
			link.send(PackedByteArray([1]))


# --- Codes ----------------------------------------------------------------


func test_a_code_survives_any_chat() -> void:
	var code := JoinCode.new(0xDEADBEEF, ["192.168.0.12:12662", "203.0.113.9:50123", "2001:db8:0:0:1:0:0:a5:12662"])
	var text := code.text()
	for written: String in [text, text.to_lower(), "  %s\n" % text, text.insert(5, "-").insert(12, " "),
			text.replace("0", "O").replace("1", "l")]:
		var read := JoinCode.from_text(written)
		_check(read != null and read.secret == code.secret and read.addresses == code.addresses, "read '%s'" % written)
	_check(JoinCode.new(1, ["192.168.0.12:12662", "203.0.113.9:50123"]).text().length() < 32, "the usual one is short")


func test_a_mistyped_code_is_noticed() -> void:
	var text := JoinCode.new(123456, ["192.168.0.12:12662", "203.0.113.9:50123"]).text()
	var missed := 0
	for i in text.length():
		for letter in JoinCode.LETTERS:
			if letter != text[i] and JoinCode.from_text(text.left(i) + letter + text.substr(i + 1)) != null:
				missed += 1
	_check(missed < text.length() * 31 / 100, "%d of %d single mistakes got through" % [missed, text.length() * 31])
	for wrong: String in [text.left(-1), text + "A", "", "hello", "1", "https://example.com/x", "....", "300.1.1.1", "1.2.3.4:99999", "ÄÖÜ"]:
		_check(JoinCode.from_text(wrong) == null, "'%s' is no code" % wrong)


func test_a_plain_address_works_too() -> void:
	_check(JoinCode.from_text(" 192.168.0.5 ").addresses == PackedStringArray(["192.168.0.5:12662"]), "without a port")
	_check(JoinCode.from_text("100.64.3.2:5000").addresses == PackedStringArray(["100.64.3.2:5000"]), "with one")


# --- Finding each other ---------------------------------------------------


func test_a_server_tells_the_address() -> void:
	_net = PretendNet.new()
	var wire := _net.pc("203.0.113.5")
	wire.open(true)
	var finder := AddressFinder.new(wire, [PretendNet.SERVER])
	# An answer as printed in RFC 5769, with a name in front of the address.
	finder._id = PackedByteArray([0xb7, 0xe7, 0xa7, 0x01, 0xbc, 0x34, 0xd6, 0x86, 0xfa, 0x87, 0xdf, 0xae])
	var answer := "0101001c2112a442b7e7a701bc34d686fa87dfae8022000b7465737420766563746f7220002000080001a147e112a643".hex_decode()
	_check(finder.hear(Wire.Packet.new(PretendNet.SERVER, answer)), "that is an answer")
	_check(finder.addresses() == PackedStringArray(["192.0.2.1:32853"]), "with the address %s" % finder.addresses())
	var newer := "010100282112a442b7e7a701bc34d686fa87dfae8022000b7465737420766563746f7220002000140002a1470113a9faa5d3f179bc25f4b5bed2b9d9".hex_decode()
	_check(finder.hear(Wire.Packet.new("b", newer)), "so is one with a new address")
	_check("2001:db8:1234:5678:11:2233:4455:6677:32853" in finder.addresses(), "which is %s" % finder.addresses())
	for length in answer.size():
		finder.hear(Wire.Packet.new("c", answer.slice(0, length)))
	_check(not finder.hear(Wire.Packet.new("d", "hello".to_utf8_buffer())), "anything else is not")


func test_friends_meet_through_all_kinds_of_routers() -> void:
	for host_door: Door in Door.values():
		for guest_door: Door in Door.values():
			for with_reply: bool in [false, true]:
				_net = PretendNet.new()
				_net.random.seed = 5
				_net.delay = 0.02
				var host := _host(_net.pc_behind(_net.router("203.0.113.1", host_door), "192.168.0.2"))
				var guest := _guest(_net.pc_behind(_net.router("203.0.113.2", guest_door), "192.168.0.2"), host)
				_run([host, guest], 1.0)
				if with_reply and guest.link == null:
					_check(host.meeting.call_back(JoinCode.from_text(guest.meeting.code.text())), "the code fits")
					_run([host, guest], 1.0)
				# Somebody has to be reachable where the servers saw them.
				var works := host_door == Door.OPEN or (with_reply and host_door == Door.SHUT and guest_door != Door.CONFUSING)\
						or (with_reply and guest_door == Door.OPEN)
				_check((host.link != null) == works and (guest.link != null) == works, "%s calls %s, %s: should work %s" % [
						Door.find_key(guest_door), Door.find_key(host_door), "both call" if with_reply else "one calls", works])


func test_a_router_that_agrees_lets_everybody_in() -> void:
	for guest_door: Door in Door.values():
		_net = PretendNet.new()
		var router := _net.router("203.0.113.1", Door.CONFUSING)
		var port := PretendNet.PretendPort.new()
		port.router = router
		port.pc = "192.168.0.2"
		var host := _host(_net.pc_behind(router, "192.168.0.2"), port)
		var guest := _guest(_net.pc_behind(_net.router("203.0.113.2", guest_door), "192.168.0.2"), host)
		_run([host, guest], 0.5)
		_check(host.link != null and guest.link != null, "a guest with door %s got in" % Door.find_key(guest_door))


## The one who calls asks their own router only when nothing else has worked.
func test_a_port_opened_by_hand_works_too() -> void:
	_net = PretendNet.new()
	var router := _net.router("203.0.113.1", Door.CONFUSING)
	router.inside[Wire.PORT] = "192.168.0.2:%d" % Wire.PORT
	router.called[Wire.PORT] = ["*"]
	var host := _host(_net.pc_behind(router, "192.168.0.2"))
	var guest := _guest(_net.pc_behind(_net.router("203.0.113.2", Door.CONFUSING), "192.168.0.2"), host)
	_run([host, guest], 0.5)
	_check(host.link != null and guest.link != null, "the friend got in there")


func test_a_friend_with_a_better_router_helps() -> void:
	_net = PretendNet.new()
	var host := _host(_net.pc_behind(_net.router("203.0.113.1", Door.CONFUSING), "192.168.0.2"))
	var router := _net.router("203.0.113.2", Door.SHUT)
	var port := PretendNet.PretendPort.new()
	port.router = router
	port.pc = "192.168.0.9"
	var guest := _guest(_net.pc_behind(router, "192.168.0.9"), host, port)
	_run([host, guest], 1.0)
	_check(guest.link == null and not port.was_asked, "it calls first")
	_run([host, guest], 3.0)
	_check(port.was_asked, "then it asks its router")
	host.meeting.call_back(JoinCode.from_text(guest.meeting.code.text()))
	_run([host, guest], 1.0)
	_check(guest.link != null and host.link != null, "and the host can call back")


func test_friends_on_the_same_network_need_no_internet() -> void:
	_net = PretendNet.new()
	_net.is_cut = true
	var router := _net.router("203.0.113.1", Door.SHUT)
	var host := _host(_net.pc_behind(router, "192.168.0.2"), null, 3.5)
	var searching := _net.pc_behind(router, "192.168.0.3")
	searching.open(false)
	var lookout := Lookout.new(searching)
	for i in 120:
		lookout.step(TICK)
		_run([host], TICK)
		var packet := searching.receive()
		if packet:
			lookout.hear(packet)
	_check(lookout.games().size() == 1, "%d games found" % lookout.games().size())
	var guest := End.new(searching)
	guest.meeting.join(lookout.games()[0], 1)
	_run([host, guest], 0.5)
	_check(host.link != null and guest.link != null, "and joined")
	for i in 500:
		lookout.step(TICK)
	_check(lookout.games().is_empty(), "a game that is gone disappears")


func test_only_the_right_friend_gets_in() -> void:
	_net = PretendNet.new()
	var host := _host(_net.pc("203.0.113.1"))
	var stranger := End.new(_opened(_net.pc("203.0.113.66")))
	stranger.meeting.join(JoinCode.new(12345, host.meeting.code.addresses), 1)
	var older := End.new(_opened(_net.pc("203.0.113.2")), "0.9")
	older.meeting.join(host.meeting.code, 2)
	_run([host, stranger, older], 0.5)
	_check(host.link == null and stranger.link == null, "not without the secret")
	_check(stranger.refusals.is_empty(), "and nobody tells them why")
	_check(older.refusals[0] == [Meeting.Refusal.OTHER_VERSION, "1"], "an older game hears which one it needs")
	_check(host.refusals[0] == [Meeting.Refusal.OTHER_VERSION, "0.9"], "and the host hears of it")

	var guest := _guest(_net.pc("203.0.113.3"), host)
	_run([host, guest], 0.5)
	_check(host.link != null, "the right one gets in")
	var late := _guest(_net.pc("203.0.113.4"), host)
	_run([host, guest, late], 0.5)
	_check(late.link == null and late.refusals[0][0] == Meeting.Refusal.BUSY, "and a third hears that it is taken")
	_check(not host.meeting.call_back(JoinCode.new(99, [])), "a code of another game is noticed")


# --- Keeping in touch -----------------------------------------------------


func test_messages_all_arrive_once_and_in_order() -> void:
	for bad: float in [0.0, 0.2, 0.5]:
		var sides := _connect(0.04, 0.05, bad)
		var sent: Array[Array] = [[], []]
		for i in 200:
			for side in 2:
				var message := [i, Vector3(i, side, 0.1), "text %d" % i]
				if i % 50 == 0:
					message.append(PackedByteArray(range(256)).duplicate() + PackedByteArray(range(200)))
				sides[side].link.tell(message)
				sent[side].append(message)
			_run(sides, TICK * 4)
		_run(sides, 6.0)
		_check(sides[1].heard == sent[0] and sides[0].heard == sent[1],
				"with %d %% lost, %d and %d of 200 arrived" % [bad * 100, sides[1].heard.size(), sides[0].heard.size()])
		_check(sides[0].link.is_open and sides[1].link.is_open, "and the connection holds")


func test_a_long_message_fits_through() -> void:
	var sides := _connect(0.02, 0.0, 0.1)
	var long := []
	for i in 2000:
		long.append(i)
	sides[0].link.tell([1, long])
	_run(sides, 4.0)
	_check(sides[1].heard.size() == 1 and sides[1].heard[0] == [1, long], "it arrived whole")


func test_the_ping_is_the_way_there_and_back() -> void:
	for delay: float in [0.0, 0.03, 0.15]:
		var sides := _connect(delay, 0.0, 0.0)
		_run(sides, 3.0)
		# On top of the way itself, packets wait for the next tick to be read.
		for side in sides:
			_between(side.link.ping, delay * 2.0 - 0.001, delay * 2.0 + 0.03, "ping")


## A slow PC draws a picture and then catches up with many ticks at once. The other
## one does the same half a picture later.
func test_the_ping_is_right_on_a_slow_pc_too() -> void:
	for delay: float in [0.0, 0.03, 0.15]:
		var sides := _connect(delay, 0.0, 0.0)
		for i in 480:
			_net.step(TICK)
			if i % 4 == 0:
				for tick in 8:
					sides[i / 4 % 2].step(tick % 2 == 0)
		for side in sides:
			_between(side.link.ping, delay * 2.0 - 0.001, delay * 2.0 + 0.15, "ping")


func test_leaving_and_losing_touch_are_told_apart() -> void:
	var sides := _connect(0.03, 0.0, 0.2)
	sides[1].link.leave()
	_run(sides, 0.5)
	_check(sides[0].ending == "left", "the other side hears that you left")

	sides = _connect(0.03, 0.0, 0.0)
	_net.is_cut = true
	_run(sides, Link.LOST_AFTER - 1.0)
	_check(sides[0].ending == "" and sides[0].link.silence > 5.0, "a break is no end")
	_net.is_cut = false
	_run(sides, 1.0)
	_check(sides[0].link.is_open and sides[0].link.silence < 0.1, "it goes on afterwards")
	_net.is_cut = true
	_run(sides, Link.LOST_AFTER + 0.5)
	_check(sides[0].ending == "lost" and sides[1].ending == "lost", "unless it takes too long")


func test_garbage_does_no_harm() -> void:
	var sides := _connect(0.0, 0.0, 0.0)
	sides[0].link.tell([7])
	_run(sides, 0.1)
	var good: PackedByteArray = sides[1].wire.net._flying[0].data if sides[1].wire.net._flying else PackedByteArray()
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 3000:
		var data := good.duplicate() if i % 2 else PackedByteArray()
		if i % 2 == 0:
			for j in random.randi_range(0, 60):
				data.append(random.randi() & 255)
			if i % 4 == 0 and data.size() >= 4:
				data.encode_u32(0, Packets.MARK | random.randi_range(0, 9) << 24)
			if i % 8 == 0 and data.size() >= 8:
				data.encode_u32(4, sides[0].link.session)
		elif data:
			data[random.randi_range(8, data.size() - 1)] = random.randi() & 255
		for side in sides:
			side.wire.inbox.append(Wire.Packet.new("198.51.100.99:1", data))
	_run(sides, 0.2)
	_check(true, "both are still running")


# --- Helpers --------------------------------------------------------------


func _opened(wire: Wire, as_host := false) -> Wire:
	wire.open(as_host)
	return wire


## A host whose code is known.
func _host(wire: Wire, port: RouterPort = null, wait := 0.3) -> End:
	var side := End.new(_opened(wire, true), "1", port)
	side.meeting.host()
	_run([side], wait)
	return side


func _guest(wire: Wire, host: End, port: RouterPort = null) -> End:
	var side := End.new(_opened(wire), "1", port)
	side.meeting.join(JoinCode.from_text(host.meeting.code.text()), 3)
	return side


## Two PCs that are already in touch, over a line this slow, uneven and bad.
func _connect(delay: float, jitter: float, loss: float) -> Array[End]:
	_net = PretendNet.new()
	_net.random.seed = 11
	var host := _host(_net.pc("203.0.113.1"))
	var guest := _guest(_net.pc("203.0.113.2"), host)
	_run([host, guest], 0.3)
	_net.delay = delay
	_net.jitter = jitter
	_net.loss = loss
	_net.doubles = loss * 0.5
	return [host, guest]


func _run(sides: Array, seconds: float) -> void:
	for i in maxi(roundi(seconds / TICK), 1):
		_net.step(TICK)
		for side: End in sides:
			side.step(i % 2 == 0 or seconds < TICK * 3)
