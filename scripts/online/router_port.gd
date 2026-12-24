class_name RouterPort
extends RefCounted
## Asks the router to let a friend's packets through to this PC, and takes that back
## at the end. Many home routers do this for games (UPnP). They take their time, so
## a thread waits for them.

## In case the game never gets to take it back.
const LASTS := 4 * 60 * 60
const SEARCH_TIME := 1500

## Where friends can call from now on, as "ip:port". Empty if the router said no.
var address := ""

var _port := 0
var _thread := Thread.new()
var _over := Semaphore.new()
var _has_answer := false
var _is_closed := false


## Asking again changes nothing.
func open(port: int) -> void:
	if not _thread.is_started():
		_port = port
		_thread.start(_work)


## Whether it is known if the router agrees.
func has_answer() -> bool:
	return _has_answer


## The thread goes on for a moment. Keep this object until is_finished().
func close() -> void:
	_is_closed = true
	_over.post()


func is_finished() -> bool:
	return _is_closed and not _thread.is_alive()


## Waits for the thread, if there is one.
func finish() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()


func _work() -> void:
	var routers := UPNP.new()
	var opened := false
	if routers.discover(SEARCH_TIME) == UPNP.UPNP_RESULT_SUCCESS and routers.get_gateway()\
			and routers.get_gateway().is_valid_gateway():
		# Some routers only know "until I say so", which is 0.
		for seconds: int in [LASTS, 0]:
			opened = opened or routers.add_port_mapping(_port, _port, "1v1", "UDP", seconds) == UPNP.UPNP_RESULT_SUCCESS
		if opened:
			var ip := routers.query_external_address()
			address = "%s:%d" % [ip, _port] if ip.is_valid_ip_address() else ""
	_has_answer = true
	_over.wait()
	if opened:
		routers.delete_port_mapping(_port, "UDP")
