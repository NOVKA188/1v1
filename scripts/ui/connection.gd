extends Label
## One line below the score about the way to your friend.

const WORRY_AFTER := 1.0
const NEWS_SECONDS := 6.0

var _news_left := 0.0


func _ready() -> void:
	Online.left.connect(func() -> void: _news_left = NEWS_SECONDS)


func _process(delta: float) -> void:
	_news_left -= delta
	match Online.stage:
		Online.Stage.PLAYING when Online.link.silence > WORRY_AFTER:
			text = "No word from your friend for %d s" % Online.link.silence
		Online.Stage.PLAYING:
			text = "Ping %d ms" % roundi(Online.link.ping * 1000.0)
		_ when _news_left > 0.0 and Online.news == Online.News.THEY_LEFT:
			text = "Your friend left"
		_ when _news_left > 0.0 and Online.news == Online.News.LOST:
			text = "Lost the connection to your friend"
		Online.Stage.HOSTING:
			text = "Your game is open for a friend"
		Online.Stage.CALLING:
			text = "Calling your friend"
		_:
			text = ""
