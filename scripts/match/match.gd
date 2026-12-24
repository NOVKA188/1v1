class_name Match
extends Node3D
## One match, by the rules set in the menu: puts the arena, you and the opponent in
## place and keeps the score.

## The score changed, or what it is about.
signal scored
signal ended(you_won: bool)

const ARENA := "res://scenes/arena/arena"
const BOT := preload("res://scenes/bot.tscn")
## Seconds between the last kill and the next match.
const LAST_LOOK := 4.0

var your_kills := 0
var their_kills := 0
var opponent: Bot
var arena: Node3D

## Counts down to the next match once this one is over.
var _restart_left := 0.0
var _opponent_kind := MatchRules.Opponent.NONE

@onready var _player: Player = $Player


## Runs before the player gets ready, who needs an arena to stand in.
func _enter_tree() -> void:
	arena = load(ARENA + ".tscn").instantiate()
	add_child(arena)
	move_child(arena, 0)
	$Player.spawn = arena.get_node("SpawnA")


func _ready() -> void:
	_player.died.connect(_on_died.bind(_player))
	Settings.changed.connect(_on_settings_changed)
	_bring_opponent()
	scored.emit()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("respawn"):
		restart()
	elif _restart_left > 0.0:
		_restart_left -= delta
		if _restart_left <= 0.0:
			restart()


## Both back to their start, with a clean score.
func restart() -> void:
	_restart_left = 0.0
	your_kills = 0
	their_kills = 0
	_player.appear_at(_player.spawn)
	if opponent:
		opponent.appear_at(opponent.spawn)
	scored.emit()


func is_over() -> bool:
	return _restart_left > 0.0


func _bring_opponent() -> void:
	_opponent_kind = Settings.rules.opponent
	if opponent:
		opponent.free()
		opponent = null
	if _opponent_kind == MatchRules.Opponent.NONE:
		return
	opponent = BOT.instantiate()
	opponent.tuning = Settings.tuning
	opponent.rules = Settings.rules
	opponent.arsenal = Settings.guns
	opponent.skill = BotSkill.of(_opponent_kind)
	opponent.paths = load(ARENA + "_paths.res")
	opponent.paths.prepare()
	opponent.spawn = arena.get_node("SpawnB")
	add_child(opponent)
	opponent.died.connect(_on_died.bind(opponent))


func _on_settings_changed() -> void:
	if Settings.rules.opponent != _opponent_kind:
		_bring_opponent()
		restart()
	scored.emit()


## Blowing yourself up counts for the other side too.
func _on_died(_hit: Hit, who: Fighter) -> void:
	if opponent == null or is_over():
		return
	if who == _player:
		their_kills += 1
	else:
		your_kills += 1
	scored.emit()
	if maxi(your_kills, their_kills) >= Settings.rules.kills_to_win:
		_restart_left = LAST_LOOK
		who.stay_down(LAST_LOOK + 1.0)
		ended.emit(who != _player)
