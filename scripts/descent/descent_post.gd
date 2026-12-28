class_name DescentPost
extends Node
## What the games of an online match tell each other about the floors below. The host says which
## floor it is, which monsters are gone, when the lights go out and which heads fly. Every game
## says what its own fighters do to monsters and to those heads. Where the monsters are goes
## along with the pictures of the fighters.

## The host has something to tell about this floor, or somebody whom this game decides about has
## done something there. What comes in the rest stands below.
signal said(floor_number: int, what: Tell, rest: Array)
signal done(who: Fighter, floor_number: int, what: Tell, rest: Array)

## Games send each other these numbers, so a new one goes to the end.
enum Tell { WORD, SO_FAR, SLAIN, DARK, HEAD, WOUND, BURST, TURN }

const FROM_THE_HOST := {
	# What all floors are made from, for how many people, how much help they get, what the host is
	# up to (see Descent.Phase), whether you have won, and seconds since the first gate opened.
	Tell.WORD: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_FLOAT],
	# Monsters that are gone and boxes that are empty.
	Tell.SO_FAR: [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY],
	# Which monster, the seat of whoever did it or -1, with what (see Hit.cause), push, from where,
	# and whether it was a special hit.
	Tell.SLAIN: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL],
	Tell.DARK: [],
	# Number of the head, from where, and how fast.
	Tell.HEAD: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
}
const ABOUT_A_FIGHTER := {
	# Which monster they hit, with what, damage, whether it was a special hit, push, from where.
	Tell.WOUND: [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3],
	# Number of the head, and where it burst.
	Tell.BURST: [TYPE_INT, TYPE_VECTOR3],
	# Number of the head, from where, and which way they sent it.
	Tell.TURN: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
}

var _descent: Descent
## Tells who has a seat, or null.
var _fighter_at: Callable
var _is_host := false


func _init(descent: Descent, fighter_at: Callable, is_host: bool) -> void:
	_descent = descent
	_fighter_at = fighter_at
	_is_host = is_host
	descent.dug.connect(_on_dug)
	if descent.lair:
		_on_dug(descent.lair)
	if is_host:
		descent.turned.connect(_on_turned)
		descent.slain.connect(_on_slain)


func watch(who: Fighter) -> void:
	who.head_turned.connect(func(head: ThrownHead, from: Vector3, way: Vector3) -> void:
		done.emit(who, _descent.number, Tell.TURN, [head.number, from, way]))


## For somebody who comes in the middle of a run: the floor, what to say, and the rest of it.
func how_far() -> Array[Array]:
	return [[_descent.number, Tell.WORD, _word()], [_descent.number, Tell.SO_FAR, Array(_descent.what_is_gone())]]


## All monsters that are awake, for the end of a bundle. Empty if there are none.
func pictures(now: float) -> PackedByteArray:
	if _descent.lair == null or _descent.phase not in [Descent.Phase.HUNT, Descent.Phase.CLEAR]:
		return PackedByteArray()
	var awake := _descent.lair.pictures(now)
	return MonsterPicture.bundle(_descent.number, now, awake) if awake else PackedByteArray()


func show_pictures(bytes: PackedByteArray) -> void:
	if _descent.lair and MonsterPicture.floor_of(bytes) == _descent.number:
		_descent.lair.show_pictures(MonsterPicture.unpack(bytes))


# --- What there is to tell ------------------------------------------------


func _word() -> Array:
	var word := _descent.word()
	return [word.seed_number, word.people, word.help, word.phase, word.is_won, word.time]


func _on_turned(to: Descent.Phase) -> void:
	if _descent.number > 0 and to != Descent.Phase.HUNT:
		said.emit(_descent.number, Tell.WORD, _word())


func _on_dug(lair: Lair) -> void:
	lair.burst.connect(func(number: int, by: Fighter, at: Vector3) -> void:
		done.emit(by, _descent.number, Tell.BURST, [number, at]))
	if _is_host:
		lair.ambushed.connect(func() -> void: said.emit(_descent.number, Tell.DARK, []))
		lair.threw.connect(func(number: int, from: Vector3, velocity: Vector3) -> void:
			said.emit(_descent.number, Tell.HEAD, [number, from, velocity]))
	else:
		lair.wounded.connect(func(who: Monster, hit: Hit) -> void:
			done.emit(hit.shooter, _descent.number, Tell.WOUND,
					[who.number, _cause(hit), hit.amount, hit.is_special, hit.push, hit.from]))


func _on_slain(who: Monster, hit: Hit) -> void:
	var by := hit.shooter if hit and is_instance_valid(hit.shooter) else null
	said.emit(_descent.number, Tell.SLAIN, [who.number, by.seat if by else -1, _cause(hit) if by else Hit.NOTHING,
			hit.push if by else Vector3.ZERO, hit.from if by else Vector3.ZERO, by != null and hit.is_special])


func _cause(hit: Hit) -> int:
	return hit.cause(hit.shooter.arsenal, hit.shooter.abilities)


# --- What the others say --------------------------------------------------


func hear_host(floor_number: int, what: int, rest: Array) -> void:
	if not _has_form(what, rest, FROM_THE_HOST):
		return
	if what == Tell.WORD and floor_number in range(1, FloorPlan.FLOORS + 2) and rest[3] in Descent.Phase.values():
		var word := Descent.Word.new()
		word.number = floor_number
		word.seed_number = rest[0]
		word.people = clampi(rest[1], 1, Seat.MOST)
		word.help = clampi(rest[2], 0, 2)
		word.phase = rest[3]
		word.is_won = rest[4]
		word.time = rest[5]
		_descent.hear(word)
	if floor_number != _descent.number:
		return
	match what:
		Tell.SO_FAR:
			_descent.hear_what_is_gone(rest[0], rest[1])
		Tell.SLAIN:
			var by: Fighter = _fighter_at.call(rest[1])
			_descent.hear_of_end(rest[0], _hit(by, rest[2], rest[3], rest[4], rest[5]) if by else null)
		Tell.DARK:
			_descent.go_dark()
		Tell.HEAD when _descent.lair:
			_descent.lair.fly_head(rest[0], rest[1], rest[2])


## Returns whether everybody else has to hear of it, too.
func hear_about(who: Fighter, floor_number: int, what: int, rest: Array) -> bool:
	if floor_number != _descent.number or _descent.lair == null or not _has_form(what, rest, ABOUT_A_FIGHTER):
		return false
	if what == Tell.WOUND:
		var hit := _hit(who, rest[1], rest[4], rest[5], rest[3])
		hit.amount = maxf(rest[2], 0.0)
		_descent.hear_of_wound(rest[0], hit)
		return false
	var head := _descent.lair.head_by_number(rest[0])
	if head and what == Tell.BURST:
		head.burst(rest[1])
	elif head:
		head.turn(who, rest[1], rest[2])
	return true


func _hit(by: Fighter, cause: int, push: Vector3, from: Vector3, is_special: bool) -> Hit:
	var hit := Hit.new()
	hit.shooter = by
	hit.set_cause(cause, by.arsenal, by.abilities)
	hit.push = push
	hit.from = from
	hit.is_special = is_special
	return hit


func _has_form(what: int, rest: Array, forms: Dictionary) -> bool:
	return forms.has(what) and Form.fits(rest, forms[what])
