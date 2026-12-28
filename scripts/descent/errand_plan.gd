class_name ErrandPlan
extends RefCounted
## What there is to do on a floor below before the elevator has power again: fuses that somebody
## has to find and bring, generators that somebody has to start, and breakers that only hold if all
## of them are thrown shortly after one another. Last of all comes the main switch, where the way
## out begins. It is worked out from the plan of the floor and a few numbers, so it is the same in
## every game.

## A new one goes to the end, because the order of the floors is made from these numbers.
enum Kind { FUSE, GENERATOR, BREAKER, SWITCH }

## How many things there are to do on each floor before the main switch.
const COUNTS: Array[int] = [3, 4, 5, 6, 7]
## With so many people there is one more.
const ONE_MORE := 3
## Nothing is less deep than this share of the deepest room, or this many rooms.
const DEEP := 0.45
const LEAST_DEPTH := 3
## It is in one of these that are furthest from everything else, as a share, so nobody can tell
## where to look.
const PICKS := 0.25
## A generator, seen from the wall behind it: how wide it is, how high and how deep.
const GENERATOR := Vector3(2.0, 1.2, 1.0)
## The main switch is a box in the middle of its room, just as wide, high and deep as this.
const SWITCH := Vector3(1.2, 1.1, 0.8)
## Whoever starts or throws something stands this far in front of the wall, or of the middle of that
## box.
const STANDS := {Kind.GENERATOR: 2.4, Kind.BREAKER: 1.5, Kind.SWITCH: 1.4}
## The free ground there, in whole metres: along the wall and away from it.
const FREE := {Kind.GENERATOR: Vector2i(4, 4), Kind.BREAKER: Vector2i(3, 3)}


## One thing to do, and where it is.
class Job:
	var kind := Kind.FUSE
	var room: RoomPlan
	## A fuse lies there, and the main switch stands there. Everything else has the wall right behind
	## that place.
	var at := Vector3.ZERO
	## Away from the wall into the room, from the main switch to the way out, or zero for a fuse.
	var into := Vector3.ZERO

	## Where somebody stands who does it.
	func stand() -> Vector3:
		return at + into * STANDS.get(kind, 0.0)


var jobs: Array[Job] = []

var _plan: FloorPlan
var _chance: RandomNumberGenerator


static func of(plan: FloorPlan, seed_number: int, chance: RandomNumberGenerator) -> ErrandPlan:
	var errand := ErrandPlan.new()
	errand._plan = plan
	errand._chance = chance
	if not plan.is_bottom():
		var kinds := _kinds_for(seed_number, plan.number)
		for i in COUNTS[plan.number - 1] + plan.people / ONE_MORE:
			errand._add(kinds[i % kinds.size()])
		errand._add_switch()
		errand._share_out_lamps()
	return errand


## The one with a cable that is the fewest doors away from the elevator, or null if there are only
## fuses.
func nearest() -> Job:
	var nearest_job: Job = null
	for job in jobs:
		if job.kind not in [Kind.FUSE, Kind.SWITCH] and (nearest_job == null or job.room.depth < nearest_job.room.depth):
			nearest_job = job
	return nearest_job


## Null at the bottom, where nobody needs one.
func main_switch() -> Job:
	return jobs.back() if jobs else null


func count_of(kind: Kind) -> int:
	return jobs.filter(func(job: Job) -> bool: return job.kind == kind).size()


## Each of the first floors brings a new one along with the one from the floor before, in another
## order in each run, but nobody has to hurry on the very first. Further down there are all of them.
static func _kinds_for(seed_number: int, number: int) -> Array[Kind]:
	var chance := RandomNumberGenerator.new()
	chance.seed = hash([seed_number, "kinds"])
	var order: Array[Kind] = [Kind.FUSE, Kind.GENERATOR]
	if chance.randf() < 0.5:
		order.reverse()
	order.insert(1 + chance.randi() % 2, Kind.BREAKER)
	if number > order.size():
		return order
	var kinds: Array[Kind] = [order[number - 1]]
	if number > 1:
		kinds.append(order[number - 2])
	return kinds


# --- Where it is ----------------------------------------------------------


## Far away if there is space, else closer to the elevator. And a fuse needs no wall at all.
func _add(kind: Kind) -> void:
	var deepest: int = _plan.rooms.back().depth
	for depth: int in [maxi(roundi(deepest * DEEP), LEAST_DEPTH), LEAST_DEPTH - 1]:
		for room in _rooms_by_worth(depth):
			var job := _fit(kind, room)
			if job:
				jobs.append(job)
				return
	if kind != Kind.FUSE:
		_add(Kind.FUSE)


## The best ones come first: those that are far from the elevator and from everything else that is
## there to do.
func _rooms_by_worth(depth: int) -> Array[RoomPlan]:
	var free := _plan.rooms_from(depth).filter(func(room: RoomPlan) -> bool:
		return jobs.all(func(job: Job) -> bool: return job.room != room))
	free.sort_custom(func(a: RoomPlan, b: RoomPlan) -> bool: return _away(a) > _away(b))
	var picks := ceili(free.size() * PICKS)
	for i in picks:
		var other := _chance.randi_range(i, picks - 1)
		var room: RoomPlan = free[i]
		free[i] = free[other]
		free[other] = room
	return free


func _away(room: RoomPlan) -> float:
	var least := room.middle.length()
	for job in jobs:
		least = minf(least, room.middle.distance_to(job.room.middle))
	return least


## Null if there is no space for it.
func _fit(kind: Kind, room: RoomPlan) -> Job:
	var job := Job.new()
	job.kind = kind
	job.room = room
	if kind == Kind.FUSE:
		job.at = _plan.hidden_place(room)
		return job
	var first := _chance.randi()
	var along := range(-5, 6)
	for i in 4 * along.size():
		var spot := (first + i * 7) % (4 * along.size())
		if _fits_at(job, spot % 4, along[spot / 4]):
			return job
	return null


## Whether it can stand at that wall of its room, so far along it.
func _fits_at(job: Job, side: int, along: int) -> bool:
	var out := RoomPlan.way(side)
	var aside := Vector3(absf(out.z), 0.0, absf(out.x))
	if job.room.doors.get(side, Vector2.ZERO).y > RoomPlan.DOOR:
		return false
	# Two metres wide, it stands between two whole ones.
	var middle := along + (0.5 if job.kind == Kind.GENERATOR else 0.0)
	var free: Vector2i = FREE[job.kind]
	for deep in free.y:
		for beside in free.x:
			var there := out * (6.0 - deep) + aside * (middle + beside - (free.x - 1) * 0.5)
			if not _plan.is_ground(FloorPlan.cell_at(job.room.middle + there)):
				return false
	job.at = job.room.middle + out * RoomPlan.INSIDE * 0.5 + aside * middle
	job.into = -out
	return _plan.height_of(FloorPlan.cell_at(job.at + out * 0.6)) == FloorPlan.WALL\
			and not job.room.is_wall_taken(RoomPlan.facing(job.at, job.into), free.x)\
			and (job.kind != Kind.GENERATOR or _put_down(job, GENERATOR, GENERATOR.z * 0.5))


func _add_switch() -> void:
	var job := Job.new()
	job.kind = Kind.SWITCH
	job.room = _plan.room_of_switch()
	job.at = job.room.middle
	job.into = RoomPlan.way(_plan.escape.exit_of(job.room))
	_put_down(job, SWITCH, 0.0)
	jobs.append(job)


## Something solid of that size, whose middle is so far away from its place. Nobody may be shut in or
## out by it.
func _put_down(job: Job, size: Vector3, away: float) -> bool:
	var aside := job.into.cross(Vector3.UP).abs()
	var turned := aside * size.x + job.into.abs() * size.z + Vector3.UP * size.y
	return _plan.put_in(job.room, RoomPiece.new(job.at + job.into * away, turned, _plan.theme.things[1]))


# --- What it brings back --------------------------------------------------


## The lamps of each room hang on whatever is the fewest doors away. Those of a few rooms work
## anyway.
func _share_out_lamps() -> void:
	var open: Array[RoomPlan] = []
	for i in jobs.size():
		jobs[i].room.part = i
		open.append(jobs[i].room)
	var reached := open.duplicate()
	while open:
		var room: RoomPlan = open.pop_front()
		for side: int in room.doors:
			var next := _plan.neighbour(room, side)
			if next and next not in reached:
				next.part = room.part
				reached.append(next)
				open.append(next)
	for room in _plan.rooms:
		if room == _plan.entry() or room.has_own_power:
			room.part = RoomPlan.ALONE
