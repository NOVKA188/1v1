class_name Reveals
extends Node
## Gives away whoever makes no sound for too long: everybody else sees them through walls
## until they can be heard again. The rules say how long that is.
##
## It only watches who this game moves. A friend's game does the same for them, and
## tells in its snapshots.

const COLOR := Color("ffd23f")
## Seconds a mark takes to show, and to fade once they are heard.
const SHOWS := 0.12
const FADES := 1.0


## What it knows about whoever has a seat.
class Mark:
	## How clearly you see where they are, from 0 to 1.
	var clearness := 0.0
	## Whose mark it is, and in which of their lives.
	var who := 0
	var life := 0


## Seconds until the others see you, or INF if that cannot happen now.
var left := INF

## By their seats.
var _marks: Array[Mark] = []

@onready var _match: Match = get_parent()
@onready var _player: Player = $"../Player"


func _init() -> void:
	for seat in Seat.MOST:
		_marks.append(Mark.new())


func _physics_process(delta: float) -> void:
	for who in _match.everybody():
		if not who is Friend:
			_watch(who, delta)
	left = Settings.rules.reveal_after - _player.quiet_for if _counts(_player) else INF


func _process(delta: float) -> void:
	for who in _match.others():
		var mark := _marks[who.seat]
		if who.down or who.get_instance_id() != mark.who or who.life != mark.life:
			mark.clearness = 0.0
		elif who.is_revealed:
			mark.clearness = move_toward(mark.clearness, 1.0, delta / SHOWS)
		else:
			mark.clearness = move_toward(mark.clearness, 0.0, delta / FADES)
		mark.who = who.get_instance_id()
		mark.life = who.life
		who.show_through_walls(Color(COLOR, mark.clearness))


## How clearly you see where one of the others is, from 0 to 1.
func clearness_of(who: Fighter) -> float:
	return _marks[who.seat].clearness


func _watch(who: Fighter, delta: float) -> void:
	var counts := _counts(who)
	who.quiet_for = who.quiet_for + delta if counts else 0.0
	who.is_revealed = counts and who.quiet_for >= who.rules.reveal_after


## Only in a fight against each other, and only if they could move. With nothing but dummies
## around it is none.
func _counts(who: Fighter) -> bool:
	return who.rules.reveal_after > 0.0 and not (_match.is_over() or _match.is_descent())\
			and not _match.others().all(_is_dummy)\
			and not who.down and who.held_left <= 0.0 and not _is_dummy(who)


func _is_dummy(who: Fighter) -> bool:
	return who is Bot and not who.skill.moves
