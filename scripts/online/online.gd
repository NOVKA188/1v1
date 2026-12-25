extends Node
## Keeps this game in touch with those of your friends. The menu starts and ends it, and
## the match does the rest once somebody is there.
##
## Up to four guests play with one host. Each of them only talks to the host's game.

## Something the menu shows is different now.
signal changed
## Whoever has this seat is there, and gone again. For a guest, that is the host.
signal joined(seat: int)
signal left(seat: int)

enum Stage { ALONE, HOSTING, CALLING, PLAYING }
enum News { NONE, NO_NETWORK, NOT_A_CODE, OTHER_GAME, OTHER_VERSION, BUSY, THEY_LEFT, LOST }

const GONE_QUIET := 2.0
## Numbers that a game can call itself by.
const CALLERS := 1 << (32 - Meeting.CALL_BITS)

## Tests put a pretend network here.
var servers := AddressFinder.SERVERS
var make_wire := func() -> Wire: return Wire.new()
var make_router_port := func() -> RouterPort: return RouterPort.new()

var stage := Stage.ALONE
var is_host := false
## The last thing that went wrong, and their version if that was the reason.
var news := News.NONE
var their_version := ""
## The ways to the other games, by the seat of whoever plays there. A guest only has one,
## to the host.
var links: Dictionary[int, Link] = {}

var _wire: Wire
var _meeting: Meeting
## Nobody else has the same one, so a host knows who comes back. The numbers of the guests
## are in here by their seats.
var _own_number := randi() % CALLERS
var _callers: Dictionary[int, int] = {}
## The code this game used last, for calling again.
var _last_code: JoinCode
var _lookout: Lookout
var _lookout_wire: Wire
var _routers: Array[RouterPort] = []


## Friends also call while the menu has stopped the game.
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


## Runs before everything that moves, so what arrived counts in the same tick.
func _physics_process(delta: float) -> void:
	_let_routers_finish()
	for link: Link in links.values():
		link.step(delta)
	if _lookout:
		_lookout.step(delta)
		_listen(_lookout_wire, _lookout.hear)
	if _meeting:
		_meeting.busy = not has_room()
		_meeting.step(delta)
		_listen(_wire, _hear)


## The friends should know, but here is nobody left to tell.
func _exit_tree() -> void:
	for link: Link in links.values():
		link.leave()
	_hang_up()
	looks_around(false)
	for router in _routers:
		router.finish()


func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


func is_playing() -> bool:
	return stage == Stage.PLAYING


## The values that count are the host's.
func is_guest() -> bool:
	return is_playing() and not is_host


## Whether another friend could join.
func has_room() -> bool:
	return _free_seat() >= 0 if is_host else links.is_empty()


# --- What the menu can do -------------------------------------------------


func host() -> void:
	stop()
	if _start(true):
		is_host = true
		_meeting.host()
		_set_stage(Stage.HOSTING)


## Takes a code, or an address on the same network.
func join_by(text: String) -> void:
	var code := JoinCode.from_text(text)
	if code:
		join(code)
	else:
		_tell(News.NOT_A_CODE)


func join(code: JoinCode) -> void:
	stop()
	if _start(false):
		is_host = false
		_last_code = code
		_meeting.join(code, _own_number)
		_set_stage(Stage.CALLING)


func join_again() -> void:
	join(_last_code)


func can_join_again() -> bool:
	return _last_code != null


## For a friend who was not let in and sent back a code.
func call_back(text: String) -> void:
	var code := JoinCode.from_text(text)
	if code == null:
		_tell(News.NOT_A_CODE)
	elif not _meeting.call_back(code):
		_tell(News.OTHER_GAME)
	else:
		_tell(News.NONE)


func stop() -> void:
	var seats := links.keys()
	for link: Link in links.values():
		link.leave()
	links.clear()
	_hang_up()
	news = News.NONE
	_set_stage(Stage.ALONE)
	for seat: int in seats:
		left.emit(seat)


## What to send to the friend. Empty until it is known.
func code_text() -> String:
	return _meeting.code.text() if _meeting and _meeting.code else ""


## Nobody outside this network can call the addresses in it.
func is_code_only_for_here() -> bool:
	return _meeting != null and _meeting.finder.addresses().is_empty()


## Seconds since this game started to call the other one. 0 while it only waits.
func calling_for() -> float:
	return _meeting.calling_for if _meeting else 0.0


func looks_around(on: bool) -> void:
	if on and _lookout == null:
		_lookout_wire = make_wire.call()
		if _lookout_wire.open(false):
			_lookout = Lookout.new(_lookout_wire)
	elif not on and _lookout:
		_lookout_wire.close()
		_lookout = null


func games_nearby() -> Array[JoinCode]:
	var none: Array[JoinCode] = []
	return _lookout.games() if _lookout else none


# --- Getting together and apart -------------------------------------------


func _start(as_host: bool) -> bool:
	_wire = make_wire.call()
	if not _wire.open(as_host):
		_wire = null
		_tell(News.NO_NETWORK)
		return false
	_routers.append(make_router_port.call())
	_meeting = Meeting.new(_wire, version(), _routers[-1], servers)
	_meeting.met.connect(_on_met)
	_meeting.refused.connect(_on_refused)
	return true


func _listen(wire: Wire, hear: Callable) -> void:
	while wire:
		var packet := wire.receive()
		if packet == null:
			return
		hear.call(packet)


func _hear(packet: Wire.Packet) -> void:
	for link: Link in links.values():
		link.hear(packet)
	if _meeting:
		_meeting.hear(packet)


func _on_met(address: String, session: int, caller: int) -> void:
	var seat := _seat_for(caller)
	news = News.NONE
	if links.has(seat):
		_drop(seat)
	var link := Link.new(_wire, address, session)
	link.closed.connect(_on_closed.bind(seat))
	links[seat] = link
	_callers[seat] = caller
	_meeting.busy = not has_room()
	_set_stage(Stage.PLAYING)
	joined.emit(seat)


## Somebody whose game broke off may be back before this side has noticed. They get their
## old seat.
func _seat_for(caller: int) -> int:
	if not is_host:
		return Seat.FIRST
	for seat in links:
		if _callers[seat] == caller:
			return seat
	return _free_seat()


## The first one that nobody has, or else that of whoever has gone quiet. Below 0 if there
## is none.
func _free_seat() -> int:
	for seat in range(Seat.FIRST + 1, Seat.MOST):
		if not links.has(seat):
			return seat
	var quietest: int = links.keys().reduce(func(a: int, b: int) -> int:
		return a if links[a].silence > links[b].silence else b)
	return quietest if links[quietest].silence > GONE_QUIET else -1


func _on_refused(why: Meeting.Refusal, version_there: String) -> void:
	their_version = version_there
	if not is_host:
		_hang_up()
		_set_stage(Stage.ALONE)
	_tell(News.BUSY if why == Meeting.Refusal.BUSY else News.OTHER_VERSION)


func _on_closed(they_left: bool, seat: int) -> void:
	news = News.THEY_LEFT if they_left else News.LOST
	_drop(seat)
	changed.emit()


## A host keeps the game open, so a friend can come back with the same code.
func _drop(seat: int) -> void:
	links.erase(seat)
	if not is_host:
		_hang_up()
	if links.is_empty():
		_set_stage(Stage.HOSTING if is_host else Stage.ALONE)
	left.emit(seat)


func _hang_up() -> void:
	if _meeting:
		_meeting.close()
		_meeting = null
	if _wire:
		_wire.close()
		_wire = null


func _let_routers_finish() -> void:
	for router: RouterPort in _routers.duplicate():
		if router.is_finished():
			router.finish()
			_routers.erase(router)


func _set_stage(now: Stage) -> void:
	stage = now
	changed.emit()


func _tell(what: News) -> void:
	news = what
	changed.emit()
