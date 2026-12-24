extends VBoxContainer
## The page of the menu where you meet a friend. What it shows follows from how far
## the two games are.

## Two games that can reach each other have found each other long before that.
const HOPELESS_AFTER := 12.0

var _shown_games := PackedStringArray()


func _ready() -> void:
	%Host.pressed.connect(Online.host)
	%Join.pressed.connect(func() -> void: Online.join_by(DisplayServer.clipboard_get()))
	%Again.pressed.connect(Online.join_again)
	%Reply.pressed.connect(func() -> void: Online.call_back(DisplayServer.clipboard_get()))
	%Stop.pressed.connect(Online.stop)
	%CopyCode.pressed.connect(_copy_code)


func _process(_delta: float) -> void:
	var is_shown := is_visible_in_tree()
	Online.looks_around(is_shown and Online.stage == Online.Stage.ALONE)
	if is_shown:
		_show()


func _show() -> void:
	var stage := Online.stage
	var is_alone := stage == Online.Stage.ALONE
	%News.text = _news()
	%News.visible = %News.text != ""
	%Title.text = _title()
	%Note.text = _note()
	%Code.text = Online.code_text()
	%CodeRow.visible = %Code.text != "" and stage != Online.Stage.PLAYING
	%HostRow.visible = is_alone
	%JoinRow.visible = is_alone
	%AgainRow.visible = is_alone and Online.can_join_again()
	%Nearby.visible = is_alone
	%ReplyRow.visible = stage == Online.Stage.HOSTING and Online.code_text() != ""
	%Stop.visible = not is_alone
	%Stop.text = "Leave" if stage == Online.Stage.PLAYING else "Stop"
	_show_games()


func _title() -> String:
	match Online.stage:
		Online.Stage.HOSTING when Online.code_text() == "":
			return "Getting your code"
		Online.Stage.HOSTING when Online.calling_for() > HOPELESS_AFTER:
			return "Still no contact"
		Online.Stage.HOSTING when Online.calling_for() > 0.0:
			return "Calling your friend back"
		Online.Stage.HOSTING:
			return "Send this code to your friend"
		Online.Stage.CALLING when Online.code_text() == "":
			return "Calling your friend"
		Online.Stage.CALLING:
			return "Send this code back to your friend"
		Online.Stage.PLAYING:
			return "You are playing against a friend"
	return "Play against a friend"


func _note() -> String:
	match Online.stage:
		Online.Stage.HOSTING when Online.code_text() == "":
			return "It takes a few seconds to find out how the internet can reach you."
		Online.Stage.HOSTING when Online.calling_for() > HOPELESS_AFTER:
			return "Some routers do not allow a direct connection. A VPN like Tailscale or ZeroTier on both PCs gets around that."
		Online.Stage.HOSTING when Online.calling_for() > 0.0:
			return "This takes a few seconds."
		Online.Stage.HOSTING when Online.is_code_only_for_here():
			return "It only works on your own network or VPN, because no server could tell your internet address."
		Online.Stage.HOSTING:
			return "You can play on until they are here."
		Online.Stage.CALLING when Online.code_text() == "":
			return "This takes a few seconds."
		Online.Stage.CALLING:
			return "Their router does not let you in yet. Once they paste this code on their Online page, you both call each other."
		Online.Stage.PLAYING:
			return "Ping %d ms. %s rules, movement and guns count until you leave." % [
					roundi(Online.link.ping * 1000.0), "Your" if Online.is_host else "Your friend's"]
	return "Over the internet or on the same network. You both need the same version of the game."


func _news() -> String:
	match Online.news:
		Online.News.NO_NETWORK:
			return "Your PC did not let the game use the network."
		Online.News.NOT_A_CODE:
			return "That is not a whole code. Copy it again and try once more."
		Online.News.OTHER_GAME:
			return "That code belongs to another game. Your friend has to join with the code below first."
		Online.News.OTHER_VERSION:
			return ("You have version %s and your friend has %s. You both need the same one. "
					+ "Double-click Update in the game's folder to get the newest.") % [
					Online.version(), Online.their_version]
		Online.News.BUSY:
			return "Your friend is already playing with somebody."
		Online.News.THEY_LEFT:
			return "Your friend left."
		Online.News.LOST:
			return "Lost the connection to your friend."
	return ""


func _show_games() -> void:
	var games := Online.games_nearby()
	var names := PackedStringArray()
	for code in games:
		names.append(code.addresses[0].get_slice(":", 0))
	%NoGames.visible = games.is_empty()
	if names == _shown_games:
		return
	_shown_games = names
	for old in %Games.get_children():
		old.queue_free()
	for i in games.size():
		var button := Button.new()
		button.text = "Join the game at %s" % names[i]
		button.size_flags_horizontal = SIZE_SHRINK_BEGIN
		button.pressed.connect(Online.join.bind(games[i]))
		%Games.add_child(button)


func _copy_code() -> void:
	DisplayServer.clipboard_set(%Code.text)
	%CopyCode.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	%CopyCode.text = "Copy"
