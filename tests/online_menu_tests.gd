extends "res://tests/test_case.gd"
## Meets a friend by the Online page of the real menu, on a pretend internet.

const PretendNet := preload("res://tests/pretend_net.gd")
const End := preload("res://tests/online_tests.gd").End
const Door := PretendNet.Door
const TICK := 1.0 / 120.0

var _online: Variant
var _settings: Variant
var _game: Variant
var _menu: Variant
var _page: Control

var _net: PretendNet
var _friend: End
var _ticks := 0


func prepare() -> void:
	_online = tree.root.get_node("Online")
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = MatchRules.Opponent.TARGET
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_menu = _game.get_node("Menu")
	var pages: TabContainer = _menu.get_node("%Pages")
	_page = pages.get_node("Online")
	pages.current_tab = pages.get_tab_idx_from_control(_page)
	tree.physics_frame.connect(_tick)
	await _wait(0.1)


func _tick() -> void:
	if _net:
		_net.step(TICK)
	_ticks += 1
	if _friend:
		_friend.step(_ticks % 2 == 0)


## Two homes, each with a router.
func _two_homes(yours: Door, theirs: Door) -> PretendNet.PretendWire:
	_friend = null
	_net = PretendNet.new()
	_net.random.seed = 2
	_net.delay = 0.02
	var router := _net.router("203.0.113.1", yours)
	_online.servers = PackedStringArray([PretendNet.SERVER, PretendNet.SERVER_TWO])
	_online.make_wire = func() -> Wire: return _net.pc_behind(router, "192.168.0.2")
	_online.make_router_port = func() -> RouterPort:
		var port := PretendNet.PretendPort.new()
		port.router = router
		port.agrees = false
		return port
	_menu._set_open(true)
	return _net.pc_behind(_net.router("203.0.113.2", theirs), "192.168.0.2")


func _click(button: String) -> void:
	_page.get_node("%" + button).pressed.emit()


func _shows(node: String, words := "") -> bool:
	var found: Control = _page.get_node("%" + node)
	return found.is_visible_in_tree() and (words == "" or words in found.text)


func _friend_hosts(wire: PretendNet.PretendWire, version: String = _online.version()) -> void:
	wire.open(true)
	_friend = End.new(wire, version)
	_friend.meeting.host()


func _friend_joins(wire: PretendNet.PretendWire, code: String, version: String = _online.version()) -> void:
	wire.open(false)
	_friend = End.new(wire, version)
	_friend.meeting.join(JoinCode.from_text(code), 5)


func test_you_host_and_a_friend_joins() -> void:
	var wire := _two_homes(Door.OPEN, Door.SHUT)
	await _wait(0.1)
	_check(_shows("HostRow") and _shows("JoinRow") and not _shows("CodeRow") and not _shows("Stop"), "you can host or join")
	_click("Host")
	await _wait(0.5)
	_check(_shows("Title", "Send this code") and _shows("Code") and not _shows("HostRow"), "then you get a code")
	_check(tree.paused, "the game waits while the menu is open")
	_friend_joins(wire, _page.get_node("%Code").text)
	await _wait(0.5)
	_check(_online.is_playing() and _friend.link != null, "which lets the friend in")
	_settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(Engine.max_fps > 30, "they hear from you as often while you are in another window")
	_settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not tree.paused and _game.rival() is Friend, "and the game goes on, against them")

	_menu._set_open(true)
	await _wait(0.1)
	_check(not tree.paused and _game.get_node("Player").hands_off, "now it does not wait for you")
	_check(_shows("Title", "You are playing") and _shows("Note", "Your rules") and _shows("Stop", "Leave"), "the page says so")
	_click("Stop")
	await _wait(0.2)
	_check(_friend.ending == "left" and _shows("HostRow"), "until you leave")
	_check(tree.paused and _game.rival() is Bot, "and the computer is back")
	_menu._set_open(false)


func test_you_join_and_the_friend_has_to_call_back() -> void:
	var wire := _two_homes(Door.SHUT, Door.SHUT)
	_friend_hosts(wire)
	await _wait(0.3)
	_online.join_by("something else")
	await _wait(0.1)
	_check(_shows("News", "not a whole code"), "a wrong code is noticed")
	_online.join_by(_friend.meeting.code.text())
	await _wait(0.3)
	_check(_shows("Title", "Calling") and not _shows("CodeRow"), "you call")
	await _wait(Meeting.HOPE)
	_check(_shows("Title", "back to your friend") and _shows("CodeRow"), "then you get a code to send back")
	_check(_friend.meeting.call_back(JoinCode.from_text(_page.get_node("%Code").text)), "which they can use")
	await _wait(0.5)
	_check(_online.is_guest() and _friend.link != null, "and you are in")
	_menu._set_open(true)
	await _wait(0.1)
	_check(_shows("Note", "Your friend's rules"), "with their rules")
	_friend.link.leave()
	await _wait(0.2)
	_check(_shows("News", "Your friend left") and _shows("AgainRow"), "when they leave, you can come back")
	_menu._set_open(false)


func test_a_friend_who_cannot_get_in_is_called_back() -> void:
	var wire := _two_homes(Door.SHUT, Door.SHUT)
	_click("Host")
	await _wait(0.5)
	_friend_joins(wire, _page.get_node("%Code").text)
	await _wait(0.5)
	_check(not _online.is_playing() and _shows("ReplyRow"), "they cannot get in")
	_online.call_back("192.168.0.4")
	await _wait(0.1)
	_check(_shows("News", "another game"), "not every code will do")
	_online.call_back(_friend.meeting.code.text())
	await _wait(0.5)
	_check(_online.is_playing(), "but theirs does")
	_online.stop()

	wire = _two_homes(Door.CONFUSING, Door.CONFUSING)
	_click("Host")
	await _wait(0.5)
	_friend_joins(wire, _page.get_node("%Code").text)
	await _wait(0.5)
	_online.call_back(_friend.meeting.code.text())
	await _wait(1.0)
	_check(_shows("Title", "Calling your friend back"), "some routers never let anybody in")
	await _wait(12.0)
	_check(_shows("Title", "Still no contact") and _shows("Note", "VPN"), "then the page knows a way around")
	_online.stop()
	_menu._set_open(false)


func test_games_on_the_same_network_show_up() -> void:
	_two_homes(Door.SHUT, Door.SHUT)
	var beside := _net.pc_behind(_net._routers[0], "192.168.0.3")
	_friend_hosts(beside)
	await _wait(1.5)
	var games := _page.get_node("%Games").get_children()
	_check(games.size() == 1 and "192.168.0.3" in games[0].text and not _shows("NoGames"), "their game is listed")
	games[0].pressed.emit()
	await _wait(0.5)
	_check(_online.is_guest(), "one click and you are in")
	_online.stop()
	_friend = null
	_menu._set_open(true)
	await _wait(5.0)
	_check(_page.get_node("%Games").get_child_count() == 0 and _shows("NoGames"), "it goes away when they are gone")
	_menu._set_open(false)


func test_another_version_is_explained() -> void:
	var wire := _two_homes(Door.OPEN, Door.OPEN)
	_friend_hosts(wire, "0.1")
	await _wait(0.3)
	_online.join_by(_friend.meeting.code.text())
	await _wait(0.3)
	_check(_shows("News", "0.1") and _shows("News", _online.version()), "both versions are named")
	_check(_shows("News", "Update"), "and what to do about it")
	_check(_shows("HostRow"), "and you are back at the start")
	_menu._set_open(false)


func test_a_guest_cannot_change_the_rules() -> void:
	var wire := _two_homes(Door.OPEN, Door.OPEN)
	_friend_hosts(wire)
	await _wait(0.3)
	_online.join_by(_friend.meeting.code.text())
	await _wait(0.3)
	_friend.link.tell([0, {}])
	await _wait(0.3)
	_check(_settings.is_borrowed(_settings.rules), "the friend's rules are here")
	var pages: TabContainer = _menu.get_node("%Pages")
	_menu._set_open(true)
	for title: String in ["Settings", "Match", "Keys"]:
		var page: Control = pages.get_node(title)
		pages.current_tab = pages.get_tab_idx_from_control(page)
		var is_open: bool = title in ["Settings", "Keys"]
		for control: Control in page.find_children("*", "HSlider", true, false) + page.find_children("*", "CheckButton", true, false):
			_check((control.mouse_filter == Control.MOUSE_FILTER_STOP) == is_open, "%s can be changed: %s" % [title, is_open])
		_check(("friend" in _menu.get_node("%Subtitle").text) != is_open, "the menu says why")
	_online.stop()
	await _wait(0.1)
	var slider: Control = pages.get_node("Match").find_children("*", "HSlider", true, false)[0]
	_check(slider.mouse_filter == Control.MOUSE_FILTER_STOP, "afterwards everything is yours again")
	pages.current_tab = pages.get_tab_idx_from_control(_page)
	_menu._set_open(false)
