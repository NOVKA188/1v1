class_name DescentPost
extends Node
## What the games of an online match tell each other about the floors below. The host says which
## floor it is, how far you are with what there is to do, which monsters are gone, when the lights
## go out, which heads fly and which rooms fall. Every game says what its own fighters do to
## monsters and to those heads, when they put down what they carry, and where they lie. Where the
## monsters are goes along with the pictures of the fighters.

## The host has something to tell about this floor, or somebody whom this game decides about has
## done something there. What comes in the rest stands below.
signal said(floor_number: int, what: Tell, rest: Array)
signal done(who: Fighter, floor_number: int, what: Tell, rest: Array)

## Games send each other these numbers, so a new one goes to the end.
enum Tell { WORD, SO_FAR, SLAIN, DARK, HEAD, WOUND, BURST, TURN, ERRAND, LET_GO, LIES, RIFT, BENEATH }

const FROM_THE_HOST := {
	# What all floors are made from, for how many people, how much help they get, what the host is
	# up to (see Descent.Phase), whether you have won, seconds since the first gate opened, and how
	# many rooms of the way out are gone.
	Tell.WORD: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_FLOAT, TYPE_INT],
	# Monsters that are gone, boxes that are empty, and rooms whose lamps are broken.
	Tell.SO_FAR: [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY],
	# Which monster, the seat of whoever did it or -1, with what (see Hit.cause), push, from where,
	# and whether it was a special hit.
	Tell.SLAIN: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL],
	Tell.DARK: [],
	# Number of the head, from where, and how fast.
	Tell.HEAD: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	# Of each thing that there is to do: what it is up to (see Chore.State), the seat of whoever
	# carries it or -1, where it is, and how much of it is done. Then seconds until the breakers fall
	# back.
	Tell.ERRAND: [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_FLOAT32_ARRAY,
			TYPE_FLOAT],
	# So many rooms of the way out crack or are gone, and so many are gone.
	Tell.RIFT: [TYPE_INT, TYPE_INT],
	# The seat of whoever something comes for below the floor, and from where.
	Tell.BENEATH: [TYPE_INT, TYPE_VECTOR3],
}
const ABOUT_A_FIGHTER := {
	# Which monster they hit, with what, damage, whether it was a special hit, push, from where.
	Tell.WOUND: [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3],
	# Number of the head, and where it burst.
	Tell.BURST: [TYPE_INT, TYPE_VECTOR3],
	# Number of the head, from where, and which way they sent it.
	Tell.TURN: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	# They would rather have a gun in their hands than what they carry.
	Tell.LET_GO: [],
	# Where they went down.
	Tell.LIES: [TYPE_VECTOR3],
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
	descent.rescue.went_down.connect(func(who: Fighter) -> void:
		if who.decides_hits():
			done.emit.callv([who] + where_it_is(who)))
	if is_host:
		descent.turned.connect(_on_turned)
		descent.slain.connect(_on_slain)


func watch(who: Fighter) -> void:
	who.head_turned.connect(func(head: ThrownHead, from: Vector3, way: Vector3) -> void:
		done.emit(who, _descent.number, Tell.TURN, [head.number, from, way]))


## For somebody who comes in the middle of a run: the floor, what to say, and the rest of it.
func how_far() -> Array[Array]:
	var news: Array[Array] = [[_descent.number, Tell.WORD, _word()]]
	if _descent.phase in [Descent.Phase.HUNT, Descent.Phase.CLEAR]:
		news.append([_descent.number, Tell.SO_FAR, Array(_descent.what_is_gone())])
		news.append([_descent.number, Tell.ERRAND, _errand()])
	return news


## The same about somebody who is down: the place where a friend can help them up.
func where_it_is(who: Fighter) -> Array:
	return [_descent.number, Tell.LIES, [_descent.rescue.place_of(who)]]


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
	return [word.seed_number, word.people, word.help, word.phase, word.is_won, word.time, word.fallen]


func _errand() -> Array:
	var news := _descent.errand.how_it_is()
	var seats := news.holders.map(func(who: Fighter) -> int: return who.seat if who else -1)
	return [news.states, PackedInt32Array(seats), news.places, news.progress, news.time_left]


func _on_turned(to: Descent.Phase) -> void:
	if _descent.number > 0 and to != Descent.Phase.HUNT:
		said.emit(_descent.number, Tell.WORD, _word())


## A floor goes on for a moment while the elevator already leaves it, and most of its monsters fall
## with it right then. So the others hear on which floor it was, or they would miss the ones with the
## same numbers on the next one.
func _on_dug(lair: Lair) -> void:
	var here := lair.plan.number
	lair.burst.connect(func(number: int, by: Fighter, at: Vector3) -> void: done.emit(by, here, Tell.BURST, [number, at]))
	if _is_host:
		_descent.errand.changed.connect(func() -> void: said.emit(here, Tell.ERRAND, _errand()))
		_descent.collapse.went_on.connect(func(cracked: int, fallen: int) -> void: said.emit(here, Tell.RIFT, [cracked, fallen]))
		lair.stirred.connect(func(who: Fighter, from: Vector3) -> void: said.emit(here, Tell.BENEATH, [who.seat, from]))
		lair.ambushed.connect(func() -> void: said.emit(here, Tell.DARK, []))
		lair.threw.connect(func(number: int, from: Vector3, velocity: Vector3) -> void:
			said.emit(here, Tell.HEAD, [number, from, velocity]))
	else:
		_descent.errand.asked.connect(func(who: Fighter) -> void: done.emit(who, here, Tell.LET_GO, []))
		lair.wounded.connect(func(who: Monster, hit: Hit) -> void:
			done.emit(hit.shooter, here, Tell.WOUND,
					[who.number, _cause(hit), hit.amount, hit.is_special, hit.push, hit.from]))


func _on_slain(who: Monster, hit: Hit) -> void:
	var by := hit.shooter if hit and is_instance_valid(hit.shooter) else null
	said.emit(who.lair.plan.number, Tell.SLAIN, [who.number, by.seat if by else -1, _cause(hit) if by else Hit.NOTHING,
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
		word.fallen = maxi(rest[6], 0)
		_descent.hear(word)
	if what == Tell.SLAIN:
		var by: Fighter = _fighter_at.call(rest[1])
		_descent.hear_of_end(floor_number, rest[0], _hit(by, rest[2], rest[3], rest[4], rest[5]) if by else null)
	if floor_number != _descent.number:
		return
	match what:
		Tell.SO_FAR:
			_descent.hear_what_is_gone(rest[0], rest[1], rest[2])
		Tell.DARK:
			_descent.go_dark()
		Tell.HEAD when _descent.lair:
			_descent.lair.fly_head(rest[0], rest[1], rest[2])
		Tell.ERRAND when _is_errand(rest):
			_descent.hear_errand(_news(rest))
		Tell.RIFT:
			_descent.hear_of_rift(rest[0], rest[1])
		Tell.BENEATH when _descent.phase == Descent.Phase.HUNT:
			var target: Fighter = _fighter_at.call(rest[0])
			if target:
				_descent.lair.go_by_below(target, rest[1])


## One number of each kind for everything that there is to do.
func _is_errand(rest: Array) -> bool:
	return rest.slice(1, 4).all(func(list: Variant) -> bool: return list.size() == rest[0].size())\
			and Array(rest[0]).all(func(state: int) -> bool: return state in Chore.State.values())


func _news(rest: Array) -> Errand.News:
	var news := Errand.News.new()
	news.states = rest[0]
	news.holders.assign(Array(rest[1]).map(func(seat: int) -> Fighter: return _fighter_at.call(seat)))
	news.places = rest[2]
	news.progress = rest[3]
	news.time_left = rest[4]
	return news


## Returns whether everybody else has to hear of it, too.
func hear_about(who: Fighter, floor_number: int, what: int, rest: Array) -> bool:
	if floor_number != _descent.number or not _has_form(what, rest, ABOUT_A_FIGHTER):
		return false
	if what == Tell.LIES:
		_descent.rescue.hear_place(who, rest[0])
		return true
	if _descent.lair == null:
		return false
	if what == Tell.LET_GO:
		if _is_host:
			_descent.errand.let_go(who)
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
