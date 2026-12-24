class_name Match
extends Node3D
## One match, by the rules set in the menu: puts the arena, you and the opponent in
## place and keeps the score.

## The score changed, or what it is about.
signal scored
signal ended(you_won: bool)
## Whether it counts or not.
signal somebody_died(who: Fighter, hit: Hit)

const MAPS := {
	MatchRules.Map.FIGURE_EIGHT: "res://scenes/arena/figure_eight",
	MatchRules.Map.PLAYGROUND: "res://scenes/arena/playground",
	MatchRules.Map.OCTAGON: "res://scenes/arena/octagon",
}
const BOT := preload("res://scenes/bot.tscn")
const FRIEND := preload("res://scenes/friend.tscn")
## Seconds between the last kill and the next match.
const LAST_LOOK := 4.0
## Seconds both of you stand still at the start of an online match.
const GET_READY := 3.0

var yours := Tally.new()
var theirs := Tally.new()
## The score. Blowing yourself up counts for the other side too.
var your_kills: int:
	get:
		return theirs.deaths
var their_kills: int:
	get:
		return yours.deaths
## The computer's fighter, a friend, or nobody.
var opponent: Fighter
var arena: Node3D
## Only while you play against a friend.
var online: OnlineMatch

## Kills do not count until the next match starts.
var _is_over := false
## The life in which each of them was last hurt by the other.
var _hurt_in := {}
var _start_wait := 0.0
## What is in place right now. The menu may already say something else.
var _map := MatchRules.Map.FIGURE_EIGHT
var _opponent_kind := MatchRules.Opponent.NONE

@onready var _player: Player = $Player


## Runs before the player gets ready, who needs an arena to stand in.
func _enter_tree() -> void:
	_bring_arena()


func _ready() -> void:
	_player.died.connect(_on_died.bind(_player))
	_player.fired.connect(_on_fired.bind(_player))
	_player.landed_hit.connect(_on_landed_hit)
	Settings.changed.connect(_on_settings_changed)
	Online.joined.connect(_on_joined)
	Online.left.connect(_on_left)
	_bring_opponent()
	_use_health_packs()
	Effects.warm_up(_player)
	scored.emit()


func _physics_process(delta: float) -> void:
	_start_wait = maxf(_start_wait - delta, 0.0)
	if Online.is_guest():
		return
	var wants_to := Input.is_action_just_pressed("respawn") or (_is_over and _start_wait == 0.0)
	if wants_to and (online == null or online.both_are_here()):
		restart()


func restart() -> void:
	if online:
		online.tell_start()
	start(GET_READY if online else 0.0)


## Both back to their start, with a clean score. Nobody moves for that long.
func start(held := 0.0) -> void:
	_is_over = false
	yours = Tally.new()
	theirs = Tally.new()
	_hurt_in.clear()
	for fighter: Fighter in [_player, opponent]:
		if fighter:
			fighter.start_over(held)
	for pack: HealthPack in get_tree().get_nodes_in_group(HealthPack.GROUP):
		pack.renew()
	scored.emit()


func is_over() -> bool:
	return _is_over


## What to call whoever you play against.
func their_name() -> String:
	return "Friend" if online else String(MatchRules.Opponent.find_key(_opponent_kind)).capitalize()


## The next match could start if your friend closed the menu.
func waits_for_friend() -> bool:
	return online != null and _is_over and _start_wait == 0.0 and not online.both_are_here()


func _bring_arena() -> void:
	_map = Settings.rules.map
	if arena:
		arena.free()
	arena = load(MAPS[_map] + ".tscn").instantiate()
	add_child(arena)
	move_child(arena, 0)
	_give_sides()
	if online:
		online.watch_packs()


## In a friend's game, you have the other side.
func _give_sides() -> void:
	var sides := [arena.get_node("SpawnA"), arena.get_node("SpawnB")]
	$Player.spawn = sides[1 if Online.is_guest() else 0]
	if opponent:
		opponent.spawn = sides[0 if Online.is_guest() else 1]


func _bring_opponent() -> void:
	_opponent_kind = Settings.rules.opponent
	if opponent:
		opponent.free()
	opponent = FRIEND.instantiate() if online else _new_bot()
	if opponent == null:
		return
	opponent.tuning = Settings.tuning
	opponent.rules = Settings.rules
	opponent.arsenal = Settings.guns
	_give_sides()
	add_child(opponent)
	opponent.died.connect(_on_died.bind(opponent))
	opponent.fired.connect(_on_fired.bind(opponent))
	opponent.landed_hit.connect(_on_landed_hit)
	if online:
		online.follow(opponent)


func _new_bot() -> Bot:
	if _opponent_kind == MatchRules.Opponent.NONE:
		return null
	var bot: Bot = BOT.instantiate()
	bot.skill = BotSkill.of(_opponent_kind)
	bot.paths = load(MAPS[_map] + "_paths.res")
	bot.paths.prepare()
	return bot


func _use_health_packs() -> void:
	for pack: HealthPack in get_tree().get_nodes_in_group(HealthPack.GROUP):
		pack.visible = Settings.rules.health_packs


func _on_settings_changed() -> void:
	var new_map := Settings.rules.map != _map
	if new_map:
		get_tree().call_group(Projectile.GROUP, &"free")
		_bring_arena()
	if online == null and (new_map or Settings.rules.opponent != _opponent_kind):
		_bring_opponent()
		restart()
	elif new_map and not Online.is_guest():
		restart()
	_use_health_packs()
	scored.emit()


func _on_landed_hit(target: Fighter, hit: Hit) -> void:
	if hit.amount <= 0.0:
		return
	_hurt_in[target] = target.life
	if _counts_for_accuracy(hit.shooter, hit.gun):
		_tally_of(hit.shooter).hits += 1


func _on_fired(which: Gun, who: Fighter) -> void:
	if _counts_for_accuracy(who, which):
		_tally_of(who).shots += 1


## How well a friend aims, their own game knows best.
func _counts_for_accuracy(who: Fighter, which: Gun) -> bool:
	return opponent != null and not _is_over and not which is Karambit and (online == null or who == _player)


func _tally_of(who: Fighter) -> Tally:
	return yours if who == _player else theirs


func _on_died(hit: Hit, who: Fighter) -> void:
	somebody_died.emit(who, hit)
	if opponent == null or _is_over or Online.is_guest():
		return
	var own := _tally_of(who)
	var others := theirs if who == _player else yours
	own.deaths += 1
	if hit.shooter != who:
		others.kills += 1
	elif _hurt_in.get(who) == who.life:
		others.assists += 1
	if maxi(your_kills, their_kills) >= Settings.rules.kills_to_win:
		_end()
	scored.emit()
	if online:
		online.tell_score()


## The last one to die stays down, and everybody has a moment to look at it.
func _end() -> void:
	_is_over = true
	_start_wait = LAST_LOOK
	for fighter: Fighter in [_player, opponent]:
		if fighter.down:
			fighter.stay_down(INF)
	ended.emit(your_kills > their_kills)


# --- Against a friend -----------------------------------------------------


## A guest has to know the host's rules first.
func _on_joined() -> void:
	online = OnlineMatch.new(Online.link, _player)
	add_child(online)
	if Online.is_host:
		play_online()


## Nothing counts until both have closed the menu.
func play_online() -> void:
	_bring_opponent()
	start()
	_is_over = true
	_start_wait = 0.0
	scored.emit()


## The host's game keeps the score.
func show_score(your_counts: Array, their_counts: Array, is_the_end: bool) -> void:
	yours.take_counts(your_counts)
	theirs.take_counts(their_counts)
	if is_the_end:
		_end()
	scored.emit()


func _on_left() -> void:
	online.free()
	online = null
	Settings.give_back()
	_bring_opponent()
	restart()
