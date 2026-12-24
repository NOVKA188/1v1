extends Control
## The score at the top of the screen, and in the middle what just happened to you.

const NAMES := {
	MatchRules.Opponent.TARGET: "Target",
	MatchRules.Opponent.EASY: "Easy",
	MatchRules.Opponent.MEDIUM: "Medium",
	MatchRules.Opponent.HARD: "Hard",
}

@onready var _game: Match = owner.game
@onready var _player: Player = owner.player


func _ready() -> void:
	_game.scored.connect(_show_score)
	_game.ended.connect(_on_ended)
	_player.died.connect(_on_died)
	_player.spawned.connect(func() -> void: %Banner.visible = false)
	%Banner.visible = false


func _process(_delta: float) -> void:
	if _player.down and not _game.is_over():
		%BannerNote.text = "Back in %.1f" % maxf(_player.down_left, 0.0)


func _show_score() -> void:
	var opponent := _game.opponent
	%Score.visible = opponent != null
	if opponent:
		%Yours.text = str(_game.your_kills)
		%Theirs.text = str(_game.their_kills)
		%TheirName.text = NAMES[Settings.rules.opponent]
		%Goal.text = "First to %d" % Settings.rules.kills_to_win


func _on_died(hit: Hit) -> void:
	if hit.shooter == _player:
		_announce("You blew yourself up", "")
	else:
		_announce("%s got you" % NAMES[Settings.rules.opponent], "")


func _on_ended(you_won: bool) -> void:
	_announce("You win" if you_won else "%s wins" % NAMES[Settings.rules.opponent],
			"%d to %d. Next match in a moment" % [_game.your_kills, _game.their_kills])


func _announce(title: String, note: String) -> void:
	%BannerTitle.text = title
	%BannerNote.text = note
	%Banner.visible = true
