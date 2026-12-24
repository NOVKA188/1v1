class_name Reveals
extends Node
## Gives away whoever stays in one spot for too long: the other side sees them through
## walls until they move on. The rules say how long that is and how wide such a spot.
##
## It only watches who this game moves. A friend's game does the same for them, and
## tells in its snapshots.

const COLOR := Color("ffd23f")
## Seconds a mark takes to show, and to fade once they move on.
const SHOWS := 0.12
const FADES := 1.0

## Seconds until the other side sees you, or INF if that cannot happen now.
var left := INF
## How clearly you see where the other one is, from 0 to 1.
var clearness := 0.0

var _yours := CampWatch.new()
var _theirs := CampWatch.new()
## Whose mark it is, and in which of their lives.
var _who := 0
var _life := 0

@onready var _match: Match = get_parent()
@onready var _player: Player = $"../Player"


func _physics_process(delta: float) -> void:
	var other := _match.opponent
	_watch(_player, _yours, delta)
	if other and not other is Friend:
		_watch(other, _theirs, delta)
	left = Settings.rules.reveal_after - _yours.stayed if _counts(_player) else INF


func _process(delta: float) -> void:
	var other := _match.opponent
	var who := other.get_instance_id() if other else 0
	var life := other.life if other else 0
	if other == null or other.down or who != _who or life != _life:
		clearness = 0.0
	elif other.is_revealed:
		clearness = move_toward(clearness, 1.0, delta / SHOWS)
	else:
		clearness = move_toward(clearness, 0.0, delta / FADES)
	_who = who
	_life = life
	if other:
		other.show_through_walls(Color(COLOR, clearness))


func _watch(fighter: Fighter, watch: CampWatch, delta: float) -> void:
	if _counts(fighter):
		watch.follow(fighter, delta)
		fighter.is_revealed = watch.stayed >= fighter.rules.reveal_after
	else:
		watch.start_over()
		fighter.is_revealed = false


## Only in a fight, and only if they could move.
func _counts(fighter: Fighter) -> bool:
	return fighter.rules.reveal_after > 0.0 and _match.opponent != null and not _match.is_over()\
			and not fighter.down and fighter.held_left <= 0.0
