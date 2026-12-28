class_name Dressing
extends RefCounted
## What tells that somebody was on a floor below before you: words on the walls, stains and
## scratches, and what is left of them. And statues made of stone, which look just like those
## that are not.
##
## Nobody runs into any of it, except for the statues.

enum Pose { STATUE, SITS, LIES, LOOMS }

## Statues made of stone on each floor, at most so many in one room, and how far they are from each
## other and from what there is to do, in metres.
const STATUES: Array[int] = [0, 5, 4, 4, 6]
const IN_A_ROOM := 3
const APART := 2.5
const STONE := Vector3(0.7, 1.8, 0.7)
## Seven people went down to look for those who had not come home. So many of them did not get any
## further on each floor, and next to each there is always a box. The seventh still walks around.
const LOST: Array[int] = [1, 1, 1, 1, 2]
const NEAR := 3

## What stands on a wall of the first room of each floor. All of it is true.
const WARNINGS: Array[String] = ["THEY ARE\nASLEEP", "ONE OF\nTHEM MOVES", "IT THROWS\nITS HEAD", "LET IT HIT\nTHE WALL", "IT IS\nBELOW US"]
## They have met the Stalker, too. One of these for each floor on which it is.
const HINTS: Array[String] = ["DO NOT\nSTARE", "IT HATES\nTHE LIGHT", "LOOK\nBEHIND YOU", "DO NOT\nSTARE"]
## What each of those wrote who stayed behind.
const LAST_WORDS: Array[Array] = [
	["WE WERE\nSEVEN"], ["FIVE OF US\nGO ON"], ["FOUR OF US\nGO ON"], ["THREE OF US\nGO ON"], ["ONE OF US\nSTILL WALKS", "WE WOKE IT"],
]
## What stood there long before that, and so many of these on each floor. All of it is about the same,
## but nobody ever says what that is.
const STORIES: Array[Array] = [
	["NOBODY\nWENT HOME", "IT BEGAN\nBELOW US", "THE SAME\nDREAM AGAIN", "DO YOU\nHEAR IT TOO", "IT TALKS IF\nYOU SLEEP"],
	["THE CRATES\nCOME BACK\nEMPTY", "IT WANTS\nMORE", "NOW IT\nWANTS US", "IT LIKES\nTHEM ALIVE", "WHO SIGNED\nFOR THIS"],
	["THEY LEFT\nTHEIR SHOES", "NOBODY\nCAME BACK", "THEY SANG\nALL NIGHT", "THE WATER\nKNOWS US", "I DID NOT\nWASH"],
	["KEEP IT\nWARM", "THESE ARE\nNOT PIPES", "WE ARE\nINSIDE IT", "EACH LIGHT\nWAKES IT", "IT TURNS\nIN ITS SLEEP"],
	["IT DREAMS\nUS", "IT HAS\nNO END", "THEY CALLED\nIT HEARD", "IT IS NOT\nBELOW US", "IT KNOWS\nYOUR NAME"],
]
const TOLD := 3
## Once nobody has looked for a while, somebody else has written there. What stands in the first room
## tells how to stay alive, so it stays until somebody has done something on that floor.
const LATER := {
	"THEY ARE\nASLEEP": "IT HEARD\nYOU", "ONE OF\nTHEM MOVES": "LEAVE IT\nDARK", "IT THROWS\nITS HEAD": "STOP",
	"LET IT HIT\nTHE WALL": "PLEASE\nSTOP", "IT IS\nBELOW US": "THANK\nYOU",
	"DO NOT\nSTARE": "LOOK\nAT IT", "IT HATES\nTHE LIGHT": "IT SEES\nYOU", "LOOK\nBEHIND YOU": "TOO LATE",
	"WE WERE\nSEVEN": "WE ARE\n%s", "FIVE OF US\nGO ON": "COME\nWITH US", "FOUR OF US\nGO ON": "STAY\nWITH US",
	"THREE OF US\nGO ON": "IT IS\nWARM HERE", "ONE OF US\nSTILL WALKS": "IT IS\nBEHIND YOU", "WE WOKE IT": "YOU DID",
	"NOBODY\nWENT HOME": "YOU ARE\nHOME", "IT BEGAN\nBELOW US": "COME\nDOWN", "THE SAME\nDREAM AGAIN": "YOU ARE\nASLEEP",
	"DO YOU\nHEAR IT TOO": "YOU HEAR\nIT TOO", "IT TALKS IF\nYOU SLEEP": "IT TALKS\nTO YOU",
	"THE CRATES\nCOME BACK\nEMPTY": "YOU WILL\nNOT COME\nBACK", "IT WANTS\nMORE": "MORE", "NOW IT\nWANTS US": "IT WANTS\nYOU",
	"IT LIKES\nTHEM ALIVE": "IT LIKES\nYOU", "WHO SIGNED\nFOR THIS": "YOU\nSIGNED",
	"THEY LEFT\nTHEIR SHOES": "LEAVE\nYOUR SHOES", "NOBODY\nCAME BACK": "YOU CAME\nBACK", "THEY SANG\nALL NIGHT": "SING",
	"THE WATER\nKNOWS US": "IT KNOWS\nYOU", "I DID NOT\nWASH": "WASH",
	"KEEP IT\nWARM": "IT IS\nWARM", "THESE ARE\nNOT PIPES": "THEY\nMOVE", "WE ARE\nINSIDE IT": "YOU ARE\nIN IT",
	"EACH LIGHT\nWAKES IT": "ONE MORE\nLIGHT", "IT TURNS\nIN ITS SLEEP": "IT DOES\nNOT SLEEP",
	"IT DREAMS\nUS": "IT DREAMS\nYOU", "IT HAS\nNO END": "NO END", "THEY CALLED\nIT HEARD": "IT CALLS\nYOU",
	"IT IS NOT\nBELOW US": "LOOK\nUP", "IT KNOWS\nYOUR NAME": "IT SAYS\nYOUR NAME",
}
## So many are down there together with all of you, by how many you are.
const NOW_WE_ARE: Array[String] = ["EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE"]
## How high the letters are, in metres, where the lowest row stands, and how thick the lines are.
const LETTERS := 0.34
const WORDS_AT := 1.35
const THICK := 0.05
## Chance for each line that the paint has run down from it, and how far at most.
const RUNS := 0.16
const RUNS_DOWN := 0.55

const PAINT := Color("7d2a20")
const STAIN := Color("32110e")
## Chances for these in each room.
const STAINS := 0.35
const DRAGGED := 0.6
const SCRATCHES := 0.3
const DAYS := 0.12
const RUBBLE := 0.4
## Chance for a lamp that hangs from a cable, and how many burst on each floor.
const SWINGS := 0.34
const BURSTS: Array[int] = [1, 1, 2, 2, 3]


## Somebody who will never move again.
class Figure:
	var pose := Pose.STATUE
	var at := Vector3.ZERO
	var yaw := 0.0
	var variant := 0


class Word:
	var text := ""
	## What it says once nobody has looked for a while.
	var later := ""
	## Where it is on the wall: the middle of its lowest row.
	var place := Transform3D.IDENTITY
	var strokes: Array[Sheet] = []

	func write(is_later: bool, chance: RandomNumberGenerator) -> void:
		strokes.clear()
		for line in Scrawl.lines_of(later if is_later else text, LETTERS, chance):
			strokes.append(Sheet.strip(place, line.from, line.to, THICK, PAINT))
			if chance.randf() < RUNS:
				var low := line.from if line.from.y < line.to.y else line.to
				strokes.append(Sheet.strip(place, low, low - Vector2(0.0, chance.randf_range(0.08, RUNS_DOWN)), THICK * 0.35, PAINT))


var figures: Array[Figure] = []
var words: Array[Word] = []

var _plan: FloorPlan
var _chance: RandomNumberGenerator


func _init(plan: FloorPlan, chance: RandomNumberGenerator) -> void:
	_plan = plan
	_chance = chance


## They are solid, so they have to be there before anything else gets its place.
func add_statues() -> void:
	var left: int = 0 if _plan.is_bottom() else STATUES[_plan.number - 1]
	var open := _plan.rooms_from(3)
	while left > 0 and open:
		var room: RoomPlan = open.pop_at(_chance.randi() % open.size())
		for i in mini(_chance.randi_range(1, IN_A_ROOM), left):
			left -= 1 if _put_statue(room) else 0


func has_statue(room: RoomPlan) -> bool:
	return figures.any(func(one: Figure) -> bool: return one.pose == Pose.STATUE and _plan.room_at(one.at) == room)


func add_those_who_were_here() -> void:
	_warn(WARNINGS[_plan.number - 1])
	if _plan.number >= Director.FOLLOWS_FROM:
		_warn(HINTS[_plan.number - Director.FOLLOWS_FROM])
	for i in LOST[_plan.number - 1]:
		_lose_somebody(LAST_WORDS[_plan.number - 1][i])
	_tell(STORIES[_plan.number - 1].duplicate())


## Some lamps swing, and some burst. Those are the ones that shine from the beginning if there are
## any. Whatever somebody does still brings back a light that stays.
func change_lamps() -> void:
	var could_burst: Array[RoomPlan] = []
	for room in _plan.rooms:
		if room.lamp == RoomPlan.Lamp.NONE or room == _plan.entry():
			continue
		if room.lamp == RoomPlan.Lamp.STEADY and _chance.randf() < SWINGS:
			room.lamp = RoomPlan.Lamp.SWINGS
		could_burst.insert(0 if room.has_own_power else could_burst.size(), room)
	var left: int = BURSTS[_plan.number - 1]
	for room in could_burst:
		if left > 0 and (room.part == RoomPlan.ALONE or _count_lamps(room.part) > 1):
			room.lamp = RoomPlan.Lamp.BURSTS
			left -= 1


## Those of that part which stay.
func _count_lamps(part: int) -> int:
	return _plan.rooms.filter(func(room: RoomPlan) -> bool:
		return room.part == part and room.lamp not in [RoomPlan.Lamp.NONE, RoomPlan.Lamp.BURSTS]).size()


# --- Statues, and those who were here -------------------------------------


func _add_figure(pose: Pose, at: Vector3, yaw: float) -> void:
	var one := Figure.new()
	one.pose = pose
	one.at = at
	one.yaw = yaw
	one.variant = _chance.randi() % 4
	figures.append(one)
	_plan.room_at(at).restless.append(at)


func _put_statue(room: RoomPlan) -> bool:
	for attempt in 24:
		var at := _plan.somewhere_in(room, _chance)
		if not _plan.is_open(at) or room.is_in_a_lane(at) or _is_close_to_something(at):
			continue
		if _plan.put_in(room, RoomPiece.new(at, STONE, Color.BLACK).as_core()):
			_add_figure(Pose.STATUE, at, _chance.randf() * TAU)
			return true
	return false


func _is_close_to_something(at: Vector3) -> bool:
	return _is_close_to_figure(at, APART) or _plan.errand.jobs.any(func(job: ErrandPlan.Job) -> bool:
		return minf(job.at.distance_to(at), job.stand().distance_to(at)) < APART)


func _is_close_to_figure(at: Vector3, metres: float) -> bool:
	return figures.any(func(one: Figure) -> bool: return one.at.distance_to(at) < metres)


## Next to a box on the ground, with their back to a wall and something written above them. If none of
## them is at such a wall, they lie on their face.
func _lose_somebody(said: String) -> void:
	var boxes := _plan.supplies.filter(func(spot: FloorPlan.Spot) -> bool:
		return absf(spot.at.y) < 0.1 and not _is_close_to_figure(spot.at, NEAR * 2.0))
	if boxes.is_empty():
		return
	var at := Vector3.ZERO
	var seats: Array[Transform3D] = []
	while boxes and seats.is_empty():
		at = boxes.pop_at(_chance.randi() % boxes.size()).at
		seats = _walls_near(at, Scrawl.width_of(said, LETTERS))
	if seats:
		var into := seats[0].basis.z
		_add_figure(Pose.SITS, seats[0].origin + into * 0.24, atan2(-into.x, -into.z))
		_write(said, seats[0])
	else:
		_add_figure(Pose.LIES, at + Vector3.RIGHT.rotated(Vector3.UP, _chance.randf() * TAU) * 0.8, _chance.randf() * TAU)
	_spill(_plan.room_at(at), figures[-1].at)


# --- What they have written -----------------------------------------------


## Opposite of the elevator if there is space, or else on one of the other walls.
func _warn(text: String) -> void:
	var wide := Scrawl.width_of(text, LETTERS)
	for side: int in [0, 0, 0, 0, 1, 3, 1, 3, 1, 3]:
		var place := _plan.entry().at_wall(side, _chance)
		if _is_free(place, wide):
			_write(text, place)
			return


## Anywhere further in, on walls that nobody has written on yet.
func _tell(texts: Array) -> void:
	for i in TOLD:
		var text: String = texts.pop_at(_chance.randi() % texts.size())
		for attempt in 12:
			var walls := _some_wall(_plan.rooms[_chance.randi_range(1, _plan.rooms.size() - 1)], Scrawl.width_of(text, LETTERS))
			if walls:
				_write(text, walls[0])
				break


func _write(text: String, place: Transform3D) -> void:
	var word := Word.new()
	word.text = text
	word.later = LATER[text]
	if "%s" in word.later:
		word.later %= NOW_WE_ARE[clampi(_plan.people, 1, NOW_WE_ARE.size()) - 1]
	word.place = place.translated_local(Vector3.UP * WORDS_AT)
	word.write(false, _chance)
	words.append(word)
	var room := _plan.room_at(place * Vector3.BACK)
	room.words.append(word)
	room.restless.append(word.place.origin)


# --- Walls ----------------------------------------------------------------


## Bare walls, the closest ones first.
func _walls_near(at: Vector3, wide: float) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	for far in range(1, NEAR + 1):
		for side in 4:
			var out := RoomPlan.way(side)
			for beside: int in [1, -1, 2, -2]:
				var place := RoomPlan.facing(at + out * (far - 0.5) + Vector3(out.z, 0.0, out.x) * beside, -out)
				if _is_free(place, wide):
					found.append(place)
	return found


## One in that room, or none at all.
func _some_wall(room: RoomPlan, wide: float) -> Array[Transform3D]:
	for attempt in 14:
		var place := room.at_wall(_chance.randi() % 4, _chance)
		if _is_free(place, wide):
			return [place]
	return []


## Nothing is in front of it or on it.
func _is_free(place: Transform3D, wide: float) -> bool:
	return _plan.has_bare_wall(place, wide) and not _plan.room_at(place * Vector3.BACK).is_wall_taken(place, wide)\
			and _plan.errand.jobs.all(func(job: ErrandPlan.Job) -> bool: return job.at.distance_to(place.origin) > wide * 0.5 + 1.2)\
			and not has_words_near(place, wide)


## Whether somebody has written something so close that nothing else has space there.
func has_words_near(place: Transform3D, wide: float) -> bool:
	return words.any(func(word: Word) -> bool:
		return Vector2(word.place.origin.x, word.place.origin.z).distance_to(Vector2(place.origin.x, place.origin.z)) < wide * 0.5 + 2.0)


# --- Traces ---------------------------------------------------------------


func leave_traces(room: RoomPlan) -> void:
	if _chance.randf() < STAINS:
		var at := _plan.somewhere_in(room, _chance)
		if _plan.is_open(at):
			_spill(room, at)
	for trace: Array in [[SCRATCHES, 1.0, _scratch], [DAYS, 1.8, _count_days], [RUBBLE, 2.0, _crumble]]:
		if _chance.randf() < trace[0]:
			for place in _some_wall(room, trace[1]):
				trace[2].call(room, place)


## A puddle that has dried up, drops around it, and perhaps something was dragged away from there.
func _spill(room: RoomPlan, at: Vector3) -> void:
	var ground := Sheet.on_ground(at)
	for i in _chance.randi_range(2, 4):
		var aside := Vector2.from_angle(_chance.randf() * TAU) * 0.5 * minf(i, 1.0)
		room.sheets.append(Sheet.blob(ground, aside, _chance.randf_range(0.25, 0.6) / (1.0 + i * 0.4), STAIN, _chance))
	for i in _chance.randi_range(3, 7):
		var aside := Vector2.from_angle(_chance.randf() * TAU) * _chance.randf_range(0.6, 1.4)
		room.sheets.append(Sheet.blob(ground, aside, _chance.randf_range(0.02, 0.07), STAIN, _chance))
	if _chance.randf() < DRAGGED:
		var side: int = room.doors.keys()[_chance.randi() % room.doors.size()]
		_drag(room, at, room.through(side, at, room.middle) - RoomPlan.way(side) * 1.2)


## Two heels leave two lines, up to whatever is in the way.
func _drag(room: RoomPlan, from: Vector3, to: Vector3) -> void:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var out := way.normalized()
	var length := 0.0
	while length < way.length() and _plan.is_ground(FloorPlan.cell_at(from + out * (length + 0.5))):
		length += 0.4
	if length < 1.6:
		return
	var ground := Sheet.on_ground(from, atan2(-out.x, -out.z))
	for beside: float in [-0.14, 0.14]:
		var before := Vector2(beside, 0.0)
		while before.y < length:
			var next := Vector2(beside + _chance.randf_range(-0.05, 0.05), before.y + _chance.randf_range(0.5, 1.1))
			room.sheets.append(Sheet.strip(ground, before, next, _chance.randf_range(0.05, 0.11), STAIN))
			before = next


## Four of them side by side, by something with a big hand.
func _scratch(room: RoomPlan, place: Transform3D) -> void:
	var slant := _chance.randf_range(0.25, 0.7) * (1.0 if _chance.randf() < 0.5 else -1.0)
	var high := _chance.randf_range(1.2, 2.2)
	for i in 4:
		var top := Vector2(i * 0.13 - 0.2, high + _chance.randf_range(-0.1, 0.1))
		room.sheets.append(Sheet.strip(place, top, top + Vector2(slant, -_chance.randf_range(0.7, 1.1)), 0.03, _plan.theme.wall.darkened(0.75)))


## Somebody has waited here for a long time. Every fifth line goes across the four before it.
func _count_days(room: RoomPlan, place: Transform3D) -> void:
	for day in _chance.randi_range(7, 28):
		var first := Vector2(-0.8 + (day / 5 % 3) * 0.6, 1.5 - (day / 15) * 0.4)
		var line := first + Vector2(day % 5 * 0.1 + _chance.randf_range(-0.015, 0.015), 0.0)
		var is_across := day % 5 == 4
		room.sheets.append(Sheet.strip(place, first + Vector2(-0.07, 0.04) if is_across else line,
				first + Vector2(0.39, 0.2) if is_across else line + Vector2(0.0, 0.24), 0.022, _plan.theme.wall.lightened(0.35)))


## What has come down from the ceiling lies along the walls.
func _crumble(room: RoomPlan, place: Transform3D) -> void:
	for i in _chance.randi_range(4, 8):
		var size := _chance.randf_range(0.07, 0.26)
		var piece := RoomPiece.new(place * Vector3(_chance.randf_range(-1.0, 1.0), 0.0, _chance.randf_range(0.15, 0.75)),
				Vector3(size, size * 0.6, size * _chance.randf_range(0.6, 1.0)), _plan.theme.wall.darkened(_chance.randf_range(0.2, 0.5)))
		room.looks.append(piece.as_look(0.0, _chance.randf() * TAU))
