extends Control
## The score at the top of the screen with how well both of you aim, and in the middle
## what just happened to you.

## The middle of the screen shows what you wait for, not what happened.
var _is_waiting := false

@onready var _game: Match = owner.game
@onready var _player: Player = owner.player


func _ready() -> void:
	_game.scored.connect(_show_score)
	_game.ended.connect(_on_ended)
	_player.died.connect(_on_died)
	_player.spawned.connect(func() -> void: %Banner.visible = false)
	%Banner.visible = false


func _process(_delta: float) -> void:
	%YourAim.text = _aim_of(_game.yours)
	%TheirAim.text = _aim_of(_game.theirs)
	var was_waiting := _is_waiting
	_is_waiting = _player.held_left > 0.0 or _game.waits_for_friend()
	if _player.held_left > 0.0:
		_announce(str(ceili(_player.held_left)), "Get ready")
	elif _is_waiting:
		_announce("Waiting for your friend", "They have the menu open")
	elif was_waiting:
		%Banner.visible = false
	elif _player.down and not _game.is_over():
		%BannerNote.text = "Back in %.1f" % maxf(_player.down_left, 0.0)


func _show_score() -> void:
	var opponent := _game.opponent
	%Score.visible = opponent != null
	if opponent:
		%Yours.text = str(_game.your_kills)
		%Theirs.text = str(_game.their_kills)
		%TheirName.text = _game.their_name()
		%Goal.text = "First to %d" % Settings.rules.kills_to_win


func _aim_of(tally: Tally) -> String:
	return "%s hit" % tally.accuracy() if tally.shots > 0 else ""


func _on_died(hit: Hit) -> void:
	if hit.shooter == _player:
		_announce("You blew yourself up", "")
	else:
		_announce("%s got you" % _game.their_name(), "")


func _on_ended(you_won: bool) -> void:
	_announce("You win" if you_won else "%s wins" % _game.their_name(),
			"%d to %d. Next match in a moment" % [_game.your_kills, _game.their_kills])


func _announce(title: String, note: String) -> void:
	%BannerTitle.text = title
	%BannerNote.text = note
	%Banner.visible = true
