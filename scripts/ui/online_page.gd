extends ScrollContainer
## The page of the menu where you meet your friends. What it shows follows from how far
## the games are, and who is there.

## Two games that can reach each other have found each other long before that.
const HOPELESS_AFTER := 12.0
const NAMES_WIDE := 170.0


## Somebody who plays with you.
class Row extends HBoxContainer:
	var color := ColorRect.new()
	var title := Label.new()
	var note := Label.new()

	func _init() -> void:
		add_theme_constant_override("separation", 12)
		color.custom_minimum_size = Vector2(16.0, 16.0)
		color.size_flags_vertical = SIZE_SHRINK_CENTER
		title.custom_minimum_size.x = NAMES_WIDE
		note.theme_type_variation = &"Dim"
		for part: Control in [color, title, note]:
			add_child(part)


var game: Match

var _rows: Array[Row] = []
var _shown_games := PackedStringArray()


func _ready() -> void:
	for seat in Seat.MOST:
		_rows.append(Row.new())
		%Players.add_child(_rows[seat])
	%YourName.text = Settings.profile.your_name
	%YourName.text_changed.connect(_on_name_typed)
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
	var is_open := Online.is_host and not is_alone and Online.has_room() and Online.code_text() != ""
	%News.text = _news()
	%News.visible = %News.text != ""
	%Title.text = _title()
	%Note.text = _note()
	%Code.text = Online.code_text()
	%CodeRow.visible = is_open or (stage == Online.Stage.CALLING and %Code.text != "")
	%HostRow.visible = is_alone
	%JoinRow.visible = is_alone
	%AgainRow.visible = is_alone and Online.can_join_again()
	%Nearby.visible = is_alone
	%ReplyRow.visible = is_open
	%Stop.visible = not is_alone
	%Stop.text = "Leave" if stage == Online.Stage.PLAYING else "Stop"
	_show_players()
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
			return "Send this code to your friends"
		Online.Stage.CALLING when Online.code_text() == "":
			return "Calling your friend"
		Online.Stage.CALLING:
			return "Send this code back to your friend"
		Online.Stage.PLAYING:
			var friends := game.others().filter(func(who: Fighter) -> bool: return not _is_computer(who)).size()
			return "You are playing with %s" % ("a friend" if friends < 2 else "%d friends" % friends)
	return "Play with friends"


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
			return "All of them can use the same one. You can play on until they are here."
		Online.Stage.CALLING when Online.code_text() == "":
			return "This takes a few seconds."
		Online.Stage.CALLING:
			return "Their router does not let you in yet. Once they paste this code on their Online page, you both call each other."
		Online.Stage.PLAYING when not Online.is_host:
			return "Your friend's rules, movement and guns count until you leave."
		Online.Stage.PLAYING when not Online.has_room():
			return "Your rules, movement and guns count until you leave. There is no room for anybody else."
		Online.Stage.PLAYING:
			return "Your rules, movement and guns count until you leave. More friends can join with the same code."
	return "Up to five of you, over the internet or on the same network. You all need the same version of the game."


func _news() -> String:
	# A host can still have others.
	var one := "One of your friends" if Online.is_playing() else "Your friend"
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
			return "There is no room left in that game."
		Online.News.THEY_LEFT:
			return "%s left." % one
		Online.News.LOST:
			return "Lost the connection to %s." % one.to_lower()
	return ""


# --- Who is there ---------------------------------------------------------


func _show_players() -> void:
	%Players.visible = Online.is_playing()
	for seat in Seat.MOST:
		var who := game.fighters[seat]
		var row := _rows[seat]
		row.visible = who != null
		if who:
			row.color.color = who.color()
			row.title.text = game.name_of(who)
			row.note.text = _about(who)


func _about(who: Fighter) -> String:
	var words := PackedStringArray()
	if who.seat == Seat.FIRST:
		words.append("Host")
	if _is_computer(who):
		words.append("Computer")
	var ping := game.online.ping_of(who) if game.online else -1
	if ping >= 0:
		words.append("%d ms" % ping)
	return ", ".join(words)


func _is_computer(who: Fighter) -> bool:
	var friend := who as Friend
	return who is Bot or (friend != null and not friend.is_person)


## Takes only what everybody can read.
func _on_name_typed(text: String) -> void:
	var plain := Seat.clean_name(text)
	if plain != text.strip_edges():
		var caret: int = %YourName.caret_column
		%YourName.text = plain
		%YourName.caret_column = caret - 1
	Settings.change(Settings.profile, &"your_name", plain)


# --- Codes and games nearby -----------------------------------------------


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
