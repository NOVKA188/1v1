class_name Recording
extends RefCounted
## What happened in a match: where everybody was at every moment, and what they did.
##
## All times are physics ticks since it began. In an online match the others are shown a
## moment late, and so they are in here: it is the match as this PC showed it.

## What can happen. After the time and one of these comes who did it.
enum What {
	# Kind of move, and its strength.
	MOVE,
	# Gun, number of the shot, from where, which way, whether it is a heavy strike, how
	# far they have zoomed in, and how many bullets it was.
	SHOT,
	# Gun, the shots that are in it, and whether more are going in.
	LOAD,
	# Number of the shot that went off, and where.
	BURST,
	# Which blade, and whether they wind up for a heavy strike or only spin it for show.
	GESTURE,
	# Who did it, with what (see Hit.cause), damage, whether it was a special hit, and from
	# where. The first one is who was hit.
	WOUND,
	# Who did it, with what, push, from where, whether it was a special hit and one without
	# the scope, the place that killed them, and by how many ticks the shooter saw them late.
	DEATH,
	# Which health pack is gone. Nobody knows who took it.
	PACK,
	# What each seat has by now. Nobody did this.
	SCORE,
	# Whether there are health packs from now on. Nobody did this either.
	PACKS,
	# Ability, from where, and where to.
	ABILITY,
	# Ability, where it ended, and whether it did what it is for.
	ABILITY_OVER,
	# Whose shot they turned around, its old and its new number, from where and how fast it
	# goes on.
	TURN,
	# The rocket of a dodgeball match, which they have hit last: whom it is after or -1 if it is
	# over, where it is, how fast, seconds since it left the bat, whether anybody has hit it at
	# all, whether it has pointed at them since, and how much of its speed a curve has left it.
	CHASE,
	# All the cards that they have from now on.
	CARDS,
	# A round of a sumo match: -1 if it begins, or the ticks that it took if it is over. Nobody
	# did this.
	ROUND,
}

## What each of them is made of, after who did it. Nothing else gets in from a file.
const FORMS := {
	What.MOVE: [TYPE_INT, TYPE_FLOAT],
	What.SHOT: [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_FLOAT, TYPE_INT],
	What.LOAD: [TYPE_INT, TYPE_INT, TYPE_BOOL],
	What.BURST: [TYPE_INT, TYPE_VECTOR3],
	What.GESTURE: [TYPE_INT, TYPE_BOOL],
	What.WOUND: [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_VECTOR3],
	What.DEATH: [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL, TYPE_INT, TYPE_INT],
	What.PACK: [TYPE_INT],
	What.SCORE: [TYPE_PACKED_INT32_ARRAY],
	What.PACKS: [TYPE_BOOL],
	What.ABILITY: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	What.ABILITY_OVER: [TYPE_INT, TYPE_VECTOR3, TYPE_BOOL],
	What.TURN: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	What.CHASE: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT],
	What.CARDS: [TYPE_PACKED_INT32_ARRAY],
	What.ROUND: [TYPE_INT],
}
## A role in a file. From version 0.12.0 on, there is also what they have painted.
const ROLE_FORM := [TYPE_INT, TYPE_STRING, TYPE_BOOL, TYPE_INT, TYPE_PACKED_BYTE_ARRAY]
## What stays like that until the next one of its kind.
const LASTING: Array[What] = [What.SCORE, What.PACKS]
## Ticks from one picture to the next.
const EVERY := 2
const SECOND := 120.0
## How long after the last picture of somebody they can still be seen.
const LINGER := 30.0


## Somebody who took part, from when they came until they left.
class Role:
	var seat := 0
	var title := ""
	var is_person := true
	## When the first picture was taken.
	var start := 0
	var pictures := PackedByteArray()
	## What they had painted in the end.
	var paintwork := Paintwork.new()

	## The last two that somebody looked at, by their place.
	var _seen := {}

	func count() -> int:
		return pictures.size() / Snapshot.SIZE

	func end() -> int:
		return start + maxi(count() - 1, 0) * EVERY

	## Null if a file is broken there.
	func picture(place: int) -> Snapshot:
		if not _seen.has(place):
			if _seen.size() > 1:
				_seen.clear()
			var from := place * Snapshot.SIZE
			_seen[place] = Snapshot.from_bytes(pictures.slice(from, from + Snapshot.SIZE))
		return _seen[place]


var map := MatchRules.Map.FIGURE_EIGHT
## The values everybody played by, as far as they differ from the defaults.
var values := {}
## When what is left of it begins.
var start := 0
## In the order in which they came.
var roles: Array[Role] = []
## Each is [when, what, who, ...] and they are in order.
var events: Array[Array] = []
## How long it is by now.
var length := 0
## Which of the roles was played on this PC.
var own := 0
## Seconds since 1970, for the list of all replays.
var began := 0


## Returns the number of the new role.
func cast(seat: int, title: String, is_person: bool) -> int:
	var role := Role.new()
	role.seat = seat
	role.title = title
	role.is_person = is_person
	role.start = length
	roles.append(role)
	return roles.size() - 1


## One more picture of somebody, the way they are right now.
func add_picture(who: int, picture: Snapshot) -> void:
	var role := roles[who]
	if role.count() == 0:
		role.start = length
	role.pictures.append_array(picture.to_bytes())


## Events may come in late, or a little early.
func note(event: Array) -> void:
	events.insert(_first_after(event[0]), event)


## How somebody looked at that time, or null if they were not there.
func look(who: int, at: float) -> Snapshot:
	var role := roles[who]
	var place := (at - role.start) / EVERY
	if role.count() == 0 or place < 0.0 or at > role.end() + LINGER:
		return null
	var last := role.picture(mini(int(place), role.count() - 1))
	if int(place) + 1 >= role.count():
		return last
	var next := role.picture(int(place) + 1)
	if last == null or next == null:
		return last
	return last.on_the_way_to(next, place - int(place), EVERY / SECOND)


## Everything that happened after the first of these times, up to the second one.
func between(after: float, up_to: float) -> Array[Array]:
	return events.slice(_first_after(after), _first_after(up_to))


## The last thing of a kind that happened up to a time, or an empty list. The test gets
## one and says whether it is what you look for.
func last_before(at: float, fits: Callable) -> Array:
	for i in range(_first_after(at) - 1, -1, -1):
		if fits.call(events[i]):
			return events[i]
	return []


func last_of(kind: What, at: float) -> Array:
	return last_before(at, func(event: Array) -> bool: return event[1] == kind)


func last_cards(who: int, at: float) -> Array:
	return last_before(at, func(event: Array) -> bool: return event[1] == What.CARDS and event[2] == who)


func deaths() -> Array[Array]:
	return events.filter(func(event: Array) -> bool: return event[1] == What.DEATH)


## What everybody had at that time, seat by seat. Tally knows how to read it.
func score(at: float) -> PackedInt32Array:
	var last := last_of(What.SCORE, at)
	if last:
		return last[3]
	var nothing := PackedInt32Array()
	nothing.resize(Seat.MOST * Tally.COUNTED)
	return nothing


## The values come out of a file, where anything can be.
func is_dodgeball() -> bool:
	var rules: Variant = values.get("match")
	return rules is Dictionary and rules.get("mode") == MatchRules.Mode.DODGEBALL


## Somebody else did it.
static func is_kill(death: Array) -> bool:
	return death[3] >= 0 and death[3] != death[2]


## Who got whom with what, in words. It knows guns and abilities by their numbers.
func tell(death: Array, guns: Array[Gun], abilities: Array[Ability]) -> String:
	var victim := "you" if death[2] == own else roles[death[2]].title
	if not is_kill(death):
		return "%s died without help" % ("You" if death[2] == own else victim)
	var hit := Hit.new()
	hit.set_cause(death[4], guns, abilities)
	var means := " with the %s" % hit.gun.title if hit.gun else " with a %s" % hit.ability.title.to_lower() if hit.ability else ""
	if hit.gun is RocketLauncher and is_dodgeball():
		means = " with the rocket"
	return "%s got %s%s" % ["You" if death[3] == own else roles[death[3]].title, victim, means]


## Drops everything before that time, so that an endless match does not fill the memory.
func forget_before(at: int) -> void:
	start = at
	for role in roles:
		var old := clampi((at - role.start) / EVERY, 0, role.count())
		role.pictures = role.pictures.slice(old * Snapshot.SIZE)
		role.start += old * EVERY
		role._seen.clear()
	var still: Array[Array] = []
	for kind in LASTING:
		still.append(last_of(kind, at - 1))
	for who in roles.size():
		still.append(last_cards(who, at - 1))
	var turn := last_of(What.ROUND, at - 1)
	events = events.slice(_first_after(at - 1))
	for last in still:
		if last:
			events.push_front([at] + last.slice(1))
	# How much of the ring is left depends on when that was.
	if turn:
		events.push_front(turn)


# --- Files ----------------------------------------------------------------


## Everything in plain values.
func to_data() -> Dictionary:
	var cast_list := roles.map(func(role: Role) -> Array:
		return [role.seat, role.title, role.is_person, role.start, role.pictures, role.paintwork.to_values()])
	return {map = map, values = values, roles = cast_list, events = events, start = start, length = length, own = own,
			began = began}


## Returns null if it is not one, or not a whole one.
static func from_data(data: Variant) -> Recording:
	if not data is Dictionary or not Form.fits(
			[data.get("map"), data.get("values"), data.get("roles"), data.get("events"), data.get("start"),
				data.get("length"), data.get("own"), data.get("began")],
			[TYPE_INT, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_ARRAY, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT]):
		return null
	var made := Recording.new()
	made.map = data.map
	made.values = data.values
	made.start = data.start
	made.length = data.length
	made.own = data.own
	made.began = data.began
	for one: Variant in data.roles:
		var paint: Variant = one.pop_back() if one is Array and one.size() > ROLE_FORM.size() else {}
		var paintwork := Paintwork.from_values(paint) if paint is Dictionary else null
		if not one is Array or not Form.fits(one, ROLE_FORM) or paintwork == null\
				or one[0] not in range(Seat.MOST) or one[4].size() % Snapshot.SIZE:
			return null
		var role := Role.new()
		role.paintwork = paintwork
		role.seat = one[0]
		role.title = Seat.clean_name(one[1])
		role.is_person = one[2]
		role.start = one[3]
		role.pictures = one[4]
		made.roles.append(role)
	var before := -INF
	for event: Variant in data.events:
		_complete(event)
		if not _is_event(event, made.roles.size()) or event[0] < before:
			return null
		before = event[0]
		made.events.append(event)
	return made if made.map in MatchRules.Map.values() and made.own in range(made.roles.size()) else null


## Before version 0.13.0, a shot did not say how many bullets it was. Before 0.26.0, the rocket of
## a dodgeball match did not say whether anybody had hit it. It turned to them at once, and no
## curve made it slower.
static func _complete(event: Variant) -> void:
	if not event is Array or event.size() < 4 or not event[1] is int:
		return
	if event[1] == What.SHOT and event.size() == 2 + FORMS[What.SHOT].size():
		event.append(1)
	elif event[1] == What.CHASE and event.size() == FORMS[What.CHASE].size():
		event.append_array([not is_same(event[2], event[3]), true, 1.0])


static func _is_event(event: Variant, cast_size: int) -> bool:
	if not event is Array or event.size() < 3 or not Form.fits(event.slice(0, 3), [TYPE_INT, TYPE_INT, TYPE_INT])\
			or not FORMS.has(event[1]) or not Form.fits(event.slice(3), FORMS[event[1]]):
		return false
	match event[1]:
		What.WOUND, What.DEATH, What.TURN, What.CHASE when event[3] >= cast_size:
			return false
		What.PACK, What.PACKS, What.ROUND:
			return true
		What.SCORE:
			return event[3].size() == Seat.MOST * Tally.COUNTED
	return event[2] in range(cast_size)


## The place of the first event later than that.
func _first_after(at: float) -> int:
	var low := 0
	var high := events.size()
	while low < high:
		var middle := (low + high) / 2
		if events[middle][0] > at:
			high = middle
		else:
			low = middle + 1
	return low
