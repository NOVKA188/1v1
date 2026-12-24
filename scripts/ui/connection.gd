extends Label
## One line below the score about the way to your friends.

const WORRY_AFTER := 1.0
const NEWS_SECONDS := 6.0

var _news := ""
var _news_left := 0.0

@onready var _game: Match = owner.game


func _ready() -> void:
	_game.friend_left.connect(_on_friend_left)


func _process(delta: float) -> void:
	_news_left -= delta
	text = _news if _news_left > 0.0 else _how_it_is()


func _how_it_is() -> String:
	match Online.stage:
		Online.Stage.PLAYING:
			return _way_to_them()
		Online.Stage.HOSTING:
			return "Your game is open for friends"
		Online.Stage.CALLING:
			return "Calling your friend"
	return ""


func _way_to_them() -> String:
	var ping := 0.0
	for seat: int in Online.links:
		var link: Link = Online.links[seat]
		if link.silence > WORRY_AFTER:
			return "No word from %s for %d s" % [_name_at(seat), link.silence]
		ping = maxf(ping, link.ping)
	return "%s %d ms" % ["Ping" if Online.links.size() == 1 else "Highest ping", roundi(ping * 1000.0)]


func _on_friend_left(title: String, is_lost: bool) -> void:
	var who := _spoken(title)
	_news = "Lost the connection to %s" % who if is_lost else "%s left" % KeyBinds.capitalised(who)
	_news_left = NEWS_SECONDS


## Nobody sits there before the host has said where you sit.
func _name_at(seat: int) -> String:
	var who := _game.fighters[seat]
	return _spoken(_game.name_of(who) if who is Friend else Match.NAMELESS)


func _spoken(title: String) -> String:
	return "your friend" if title == Match.NAMELESS else title
