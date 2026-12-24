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
	# Gun, number of the shot, from where, which way, whether it is a heavy strike, and
	# how far they have zoomed in.
	SHOT,
	# Gun, the shots that are in it, and whether more are going in.
	LOAD,
	# Number of the shot that went off, and where.
	BURST,
	# Whether they wind up for a heavy strike, or only spin it for show.
	KNIFE,
	# Who did it, gun, damage, whether it was a special hit, and from where. The first
	# one is who was hit.
	WOUND,
	# Who did it, gun, push, from where, whether it was a special hit and one without the
	# scope, the place that killed them, and how many ticks earlier the shooter saw them.
	DEATH,
	# Which health pack is gone. Nobody knows who took it.
	PACK,
	# What each seat has by now. Nobody did this.
	SCORE,
}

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

	## The last two that somebody looked at, by their place.
	var _seen := {}

	func count() -> int:
		return pictures.size() / Snapshot.SIZE

	func end() -> int:
		return start + maxi(count() - 1, 0) * EVERY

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
## In the order in which they came.
var roles: Array[Role] = []
## Each is [when, what, who, ...] and they are in order.
var events: Array[Array] = []
## How long it is by now.
var length := 0
## Which of the roles was played on this PC.
var own := 0


## Returns the number of the new role.
func cast(seat: int, title: String, is_person: bool) -> int:
	var role := Role.new()
	role.seat = seat
	role.title = title
	role.is_person = is_person
	role.start = length
	roles.append(role)
	return roles.size() - 1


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
	# Nobody runs from one life to the next.
	return last.towards(next, place - int(place)) if next.life == last.life else last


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


func deaths() -> Array[Array]:
	return events.filter(func(event: Array) -> bool: return event[1] == What.DEATH)


## Drops everything before that time, so that an endless match does not fill the memory.
func forget_before(at: int) -> void:
	for role in roles:
		var old := clampi((at - role.start) / EVERY, 0, role.count())
		role.pictures = role.pictures.slice(old * Snapshot.SIZE)
		role.start += old * EVERY
		role._seen.clear()
	events = events.slice(_first_after(at - 1))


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
