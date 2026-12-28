extends Control
## Your points at the top of the screen next to those of the best other one, and how well
## both of you aim. On the floors below it only says how far down you are and what is left to do.
## In the middle stands what just happened to you.

## Where somebody fell or was pushed to.
const PLACES := {
	DeadlyPlace.Kind.VOID: "into the void", DeadlyPlace.Kind.LAVA: "into the lava", DeadlyPlace.Kind.SHARKS: "in with the sharks",
}

## How long the name of a floor stays there.
const FLOOR_SECONDS := 3.0

## The middle of the screen shows what you wait for, not what happened.
var _is_waiting := false
var _floor_left := 0.0

@onready var _game: Match = owner.game
@onready var _player: Player = owner.player


func _ready() -> void:
	_game.scored.connect(_show_score)
	_game.ended.connect(_on_ended)
	_game.descent.turned.connect(_on_run_turned)
	_player.died.connect(_on_died)
	_player.spawned.connect(func() -> void: %Banner.visible = false)
	%Banner.visible = false


func _process(delta: float) -> void:
	%Banner.modulate.a = 0.0 if owner.gives_way else 1.0
	%YourAim.text = _aim_of(_player)
	%TheirAim.text = _aim_of(_game.rival())
	_show_goal()
	var missing := _game.missing()
	var was_waiting := _is_waiting
	_is_waiting = _player.held_left > 0.0 or not missing.is_empty()
	if _player.held_left > 0.0:
		_announce(str(ceili(_player.held_left)), "Get ready")
	elif _is_waiting and _game.is_duel():
		_announce("Waiting for your friend", "They have the menu open")
	elif _is_waiting:
		_announce("Waiting for %s" % " and ".join(missing.map(_game.name_of)),
				"The match starts without them in %d" % ceili(_game.patience_left()))
	elif was_waiting:
		%Banner.visible = false
	elif _game.sumo.is_break() and not %Banner.visible:
		_announce("", _game.sumo.what_comes())
	elif _game.is_descent():
		_show_run(delta)
	elif _game.sumo.is_break() or (_player.down and not _player.may_be_back()):
		%BannerNote.text = _game.sumo.what_comes()
	elif _player.down and not _game.is_over():
		%BannerNote.text = "Back in %.1f" % maxf(_player.down_left, 0.0)


## What stands there about a floor goes away again. Whoever is down sees what they wait for.
func _show_run(delta: float) -> void:
	if _player.down and not _game.is_over():
		%BannerNote.text = _game.descent.what_comes(_player)
	elif _floor_left > 0.0:
		_floor_left -= delta
		%Banner.visible = _floor_left > 0.0


func _on_run_turned(to: Descent.Phase) -> void:
	if _floor_left > 0.0:
		_floor_left = 0.0
		%Banner.visible = false
	var descent := _game.descent
	if to == Descent.Phase.HUNT:
		_announce("Floor %d" % descent.number, "%s\n%s" % [descent.plan.theme.title, descent.orders()])
		_floor_left = FLOOR_SECONDS
	elif descent.is_run():
		_announce("Run", "Follow the green arrows")
		_floor_left = FLOOR_SECONDS


func _show_score() -> void:
	var rival := _game.rival()
	%Score.visible = rival != null or _game.is_descent()
	%Yours.get_parent().visible = not _game.is_descent()
	%Theirs.get_parent().visible = not _game.is_descent()
	if rival:
		_show_points(_player, %Yours)
		_show_points(rival, %Theirs)
		%TheirName.text = _game.name_of(rival)


## Below it stands how fast the rocket of a dodgeball match is by now.
func _show_goal() -> void:
	_show_giant()
	if _game.is_descent():
		%Goal.text = "Floor %d\n%s" % [_game.descent.number, _what_to_do()]
		return
	%Goal.text = "First to %d" % Settings.rules.kills_to_win
	var rocket := _game.dodgeball.rocket
	if is_instance_valid(rocket):
		%Goal.text += "\n%d m/s" % roundi(rocket.velocity.length())


## A friend who is down comes first.
func _what_to_do() -> String:
	for who in _game.others():
		if who.down and not (_player.down or _game.is_over()):
			return "Help %s up" % _game.name_of(who)
	return _game.descent.what_to_do()


func _show_giant() -> void:
	var giant := _game.descent.giant()
	%GiantHealth.visible = giant != null and giant.is_awake()
	if giant:
		%GiantHealth.value = giant.health / giant.most_health()


func _show_points(who: Fighter, label: Label) -> void:
	label.text = str(_game.tally_of(who).points)
	label.modulate = Seat.text_color(who.color())


func _aim_of(who: Fighter) -> String:
	var tally := _game.tally_of(who) if who else Tally.new()
	return "%s hit" % tally.accuracy() if tally.shots > 0 else ""


func _on_died(hit: Hit) -> void:
	var where: String = PLACES.get(hit.place, "")
	var is_own := hit.shooter == _player
	var killer := "" if is_own else _game.name_of(hit.shooter)
	if hit.monster != Hit.NOTHING:
		_announce("A %s got you" % MonsterKind.NAMES[hit.monster].to_lower(), "")
	elif where:
		_announce("You fell %s" % where if is_own else "%s pushed you %s" % [killer, where], "")
	else:
		var fault := "The rocket got you" if _game.is_dodgeball() else "You blew yourself up"
		_announce(fault if is_own else "%s got you" % killer, "")


func _on_ended(winner: Fighter) -> void:
	if _game.is_descent():
		_announce("The Giant is dead" if _game.descent.is_won else "You got to floor %d" % _game.descent.number, _story_of_run())
		return
	_announce("You win" if winner == _player else "%s wins" % _game.name_of(winner),
			"%d to %d. Next match in a moment" % [_game.tally_of(_player).points, _game.tally_of(_game.rival()).points])


func _story_of_run() -> String:
	var kills := 0
	for who in _game.everybody():
		kills += _game.tally_of(who).kills
	var seconds := roundi(_game.descent.time)
	return "%d monsters in %d:%02d. The next run starts in a moment" % [kills, seconds / 60, seconds % 60]


func _announce(title: String, note: String) -> void:
	%BannerTitle.text = title
	%BannerNote.text = note
	%Banner.visible = true
