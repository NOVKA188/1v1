class_name Errand
extends Node3D
## Everything that there is to do on one floor below before the elevator has power again. Each
## thing that is done brings the lamps of some rooms back, and more of those who live here.
##
## The game that decides works out what happens from where everybody is, and tells the others.

## So many things are done now, and never before were there that many at once.
signal stepped(how_many: int)
## The other games have to hear how things are.
signal changed
## A noise that gets that far through the doors, in metres.
signal heard(at: Vector3, how_far: float)
## Somebody wants to put down what they carry, but another game decides about it.
signal asked(who: Fighter)

## How all of it is, for the other games.
class News:
	## Of each chore: what it is up to, whoever carries it or null, where it is, and how much of it
	## is done, from 0 to 1.
	var states := PackedInt32Array()
	var holders: Array[Fighter] = []
	var places := PackedVector3Array()
	var progress := PackedFloat32Array()
	var time_left := 0.0


const Kind := ErrandPlan.Kind
const NAMES := {Kind.FUSE: "Fuses", Kind.GENERATOR: "Generators", Kind.BREAKER: "Breakers"}
const LAST_ORDER := "Throw the main switch"
const AND_THEN := "Then throw the main switch and run"
const ORDERS := {
	Kind.FUSE: "Find %d fuses and bring them here", Kind.GENERATOR: "Find and start %d generators",
	Kind.BREAKER: "Throw %d breakers in one go",
}
## Nobody picks anything up in the middle of a fight, so many seconds after a shot or a strike.
const CALM := 1.0
## There is time for all breakers if somebody goes from one to the next this fast, in m/s, with so
## much to spare: as a share and in seconds. Two or more people can share the way.
const PACE := 7.5
const MARGIN := 1.3
const EXTRA := 4.0
const SHARED: Array[float] = [1.0, 1.35, 1.6]
## After they have fallen back, nobody can move them for so many seconds. That is heard this far.
const RESTS := 1.5
const FALL_NOISE := 20.0
## They tick once a second, and faster when there are only so many seconds left.
const HURRY := 6.0
const CABLE := 0.1
const CABLE_HIGH := 0.025
## One cable comes all the way from the elevator, so everybody knows where to begin. All others come
## out of the ground this many metres before the thing that they lead to, and have to be found.
const CABLE_SHOWS := 24.0
const SOCKET := Vector3(0.5, 0.09, 0.5)
const DEAD_CABLE := Color("5f4416")
const LIVE_CABLE := Color("38a862")

var plan: FloorPlan
var decides := true
## In the order of the plan, so every game means the same one.
var chores: Array[Chore] = []
var board: Switchboard
## Seconds until the breakers that somebody has thrown fall back, or 0 if they do not.
var time_left := 0.0
var most_done := 0

var _ways: Ways
var _next := 0
## Null for a fuse and for the main switch, which need none.
var _cables: Array[MeshInstance3D] = []
## Metres from one breaker to another, by their places in the list.
var _gaps: Dictionary[Vector2i, float] = {}
var _clock := 0.0
## When somebody has last fired or struck, by their ids.
var _fired_at: Dictionary[int, float] = {}
var _breakers_rest := 0.0
var _tick_wait := 0.0


func _init(of_plan: FloorPlan, its_ways: Ways, is_ours: bool) -> void:
	plan = of_plan
	_ways = its_ways
	decides = is_ours


# --- Building it ----------------------------------------------------------


func is_finished() -> bool:
	return _next >= plan.errand.jobs.size()


## One after the other, once the ways are there.
func build_next() -> void:
	if is_finished():
		return
	if board == null:
		board = Switchboard.new(plan.errand.jobs)
		add_child(board)
	var job := plan.errand.jobs[_next]
	var chore := _make(job)
	chores.append(chore)
	add_child(chore)
	_cables.append(null if job.kind in [Kind.FUSE, Kind.SWITCH] else _lay_cable(job))
	if chore is Breaker:
		_measure(_next)
	_next += 1
	board.show_progress(chores)


static func _make(job: ErrandPlan.Job) -> Chore:
	match job.kind:
		Kind.GENERATOR:
			return Generator.new(job)
		Kind.BREAKER:
			return Breaker.new(job)
		Kind.SWITCH:
			return MainSwitch.new(job)
	return Fuse.new(job)


## A line on the ground that leads to it. Whoever comes across one does not have to look everywhere.
func _lay_cable(job: ErrandPlan.Job) -> MeshInstance3D:
	var way := _ways.between(Switchboard.STANDS, job.stand(), false)
	way.append(Vector2(job.at.x, job.at.z))
	var is_whole := job == plan.errand.nearest()
	if is_whole:
		way.insert(0, Vector2(Switchboard.AT.x, Switchboard.AT.z))
	else:
		way = _end_of(way, CABLE_SHOWS)
	var corners := PackedVector3Array()
	for at in way:
		var place := Vector3(at.x, 0.0, at.y)
		corners.append(place + Vector3.UP * (maxf(plan.ground_at(place), 0.0) + CABLE_HIGH))
	# The first and the last one are right at a wall, where there is no ground to ask for.
	corners[0].y = CABLE_HIGH
	corners[-1].y = CABLE_HIGH
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _ribbon(corners)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var cable := PlainShapes.shape(self, mesh, Vector3.ZERO, PlainShapes.shining(DEAD_CABLE))
	if not is_whole:
		PlainShapes.box(cable, SOCKET, Vector3(way[0].x, SOCKET.y * 0.5, way[0].y), PlainShapes.painted(Chore.DARK))
	return cable


## Only so many metres of it are left, up to where it leads.
static func _end_of(way: PackedVector2Array, metres: float) -> PackedVector2Array:
	var kept := PackedVector2Array([way[-1]])
	for i in range(way.size() - 2, -1, -1):
		var gap := kept[0].distance_to(way[i])
		kept.insert(0, way[i] if gap < metres else kept[0].move_toward(way[i], metres))
		metres -= gap
		if metres <= 0.0:
			break
	return kept


## Flat on the ground from corner to corner. Each piece is a little longer than it has to be, so
## there are no gaps at the corners.
static func _ribbon(corners: PackedVector3Array) -> PackedVector3Array:
	var made := PackedVector3Array()
	for i in corners.size() - 1:
		var way := (corners[i + 1] - corners[i]).normalized()
		var aside := way.cross(Vector3.UP).normalized() * CABLE * 0.5
		var from := corners[i] - way * CABLE * 0.5
		var to := corners[i + 1] + way * CABLE * 0.5
		made.append_array([from - aside, to - aside, to + aside, from - aside, to + aside, from + aside])
	return made


## Nobody needs them any more.
func hide_cables() -> void:
	for cable in _cables:
		if cable:
			cable.hide()


func _measure(which: int) -> void:
	for other in which:
		if chores[other] is Breaker:
			var way := _ways.between(chores[other].job.stand(), chores[which].job.stand(), false)
			var metres := 0.0
			for i in way.size() - 1:
				metres += way[i].distance_to(way[i + 1])
			_gaps[Vector2i(other, which)] = metres


# --- How far it is --------------------------------------------------------


func is_done() -> bool:
	return chores.all(func(chore: Chore) -> bool: return chore.is_done())


## Everything else is done, and it waits.
func is_down_to_switch() -> bool:
	return chores.all(func(chore: Chore) -> bool: return chore.is_done() != chore is MainSwitch)


func main_switch() -> MainSwitch:
	return chores.back()


func count_done() -> int:
	return chores.filter(func(chore: Chore) -> bool: return chore.is_done()).size()


## Whether the lamps of that part of the floor have power.
func is_lit(part: int) -> bool:
	return part == RoomPlan.ALONE or part < chores.size() and chores[part].is_done()


## What there is to do, for the top of the screen.
func what_to_do() -> String:
	if is_down_to_switch():
		return LAST_ORDER
	var lines := PackedStringArray()
	for kind: Kind in NAMES:
		var all := chores.filter(func(chore: Chore) -> bool: return chore.job.kind == kind)
		if all:
			var done := all.filter(func(chore: Chore) -> bool: return chore.is_done()).size()
			lines.append("%s %d / %d" % [NAMES[kind], done, all.size()])
			if kind == Kind.BREAKER and time_left > 0.0:
				lines[-1] += ", %d s" % ceili(time_left)
	return "\n".join(lines)


## The same in words, for whoever has just come here.
func orders() -> String:
	var lines := PackedStringArray()
	for kind: Kind in ORDERS:
		var count := plan.errand.count_of(kind)
		if count:
			lines.append(ORDERS[kind] % count)
	lines.append(AND_THEN)
	return "\n".join(lines)


# --- Every tick -----------------------------------------------------------


func step(living: Array[Fighter], delta: float) -> void:
	_clock += delta
	_breakers_rest -= delta
	for who in living:
		_listen_to(who)
	for chore in chores:
		chore.step(self, living, delta)
	if time_left > 0.0:
		time_left = maxf(time_left - delta, 0.0)
		_tick(delta)
		if time_left == 0.0 and decides:
			_fall_back()


func _listen_to(who: Fighter) -> void:
	var id := who.get_instance_id()
	if not _fired_at.has(id):
		_fired_at[id] = -INF
		who.fired.connect(func(_gun: Gun) -> void: _fired_at[id] = _clock)
		who.let_go.connect(_on_let_go.bind(who))


## Whether they could take something in both hands now.
func is_free(who: Fighter) -> bool:
	return who.burden == null and _clock - _fired_at.get(who.get_instance_id(), -INF) > CALM


func _on_let_go(who: Fighter) -> void:
	if decides:
		let_go(who)
	else:
		asked.emit(who)


## They put down what they carry, because they need their hands for something else.
func let_go(who: Fighter) -> void:
	_fired_at[who.get_instance_id()] = _clock
	for chore in chores:
		if chore is Fuse and chore.state == Chore.State.HELD and chore.holder == who:
			chore.put_down(self)


## Something has become of one of them, in the game that decides.
func turn(chore: Chore, next: Chore.State, who: Fighter, at: Vector3) -> void:
	chore.turn_to(next, who, at)
	if chore is Breaker:
		_start_clock(chore)
	_show()
	changed.emit()
	var done := count_done()
	if done > most_done:
		most_done = done
		stepped.emit(done)


func _show() -> void:
	board.show_progress(chores)
	for i in chores.size():
		if _cables[i]:
			_cables[i].material_override = PlainShapes.shining(LIVE_CABLE if chores[i].is_done() else DEAD_CABLE)


# --- Breakers -------------------------------------------------------------


func breakers_move() -> bool:
	return _breakers_rest <= 0.0


## Those that somebody still has to throw.
func _open_breakers() -> Array[int]:
	var open: Array[int] = []
	open.assign(range(chores.size()).filter(func(i: int) -> bool: return chores[i] is Breaker and not chores[i].is_done()))
	return open


## The first one starts it, and once all of them are thrown they hold for good.
func _start_clock(first: Breaker) -> void:
	var open := _open_breakers()
	if open.is_empty():
		time_left = 0.0
	elif time_left == 0.0:
		var people := Nearby.all(Fighter.GROUP, self).filter(func(who: Fighter) -> bool: return not who.down).size()
		time_left = time_for(chores.find(first), open, people)
		_tick_wait = 0.0


## Seconds to get from one breaker to all of these.
func time_for(first: int, others: Array[int], people: int) -> float:
	return EXTRA + _tour(first, others) / PACE * MARGIN / SHARED[clampi(people, 1, SHARED.size()) - 1]


## The shortest way from there through all of these, in metres.
func _tour(from: int, others: Array[int]) -> float:
	var best := INF
	for next in others:
		var gap := _gaps[Vector2i(mini(from, next), maxi(from, next))]
		best = minf(best, gap + _tour(next, others.filter(func(one: int) -> bool: return one != next)))
	return best if others else 0.0


## Whoever listens hears where the others are.
func _tick(delta: float) -> void:
	_tick_wait -= delta
	if _tick_wait > 0.0:
		return
	_tick_wait = 1.0 if time_left > HURRY else 0.5 if time_left > HURRY * 0.4 else 0.25
	for i in _open_breakers():
		var sound := Effects.sound(self, chores[i].position + Vector3.UP * Breaker.HIGH, preload("res://audio/breaker_tick.wav"), -8.0)
		sound.unit_size = 22.0


func _fall_back() -> void:
	_breakers_rest = RESTS
	for chore in chores:
		if chore is Breaker and chore.is_done():
			chore.turn_to(Chore.State.WAITS, null, chore.position)
			heard.emit(chore.position, FALL_NOISE)
	_show()
	changed.emit()


# --- Between games --------------------------------------------------------


func how_it_is() -> News:
	var news := News.new()
	for chore in chores:
		news.states.append(chore.state)
		news.holders.append(chore.holder)
		news.places.append(chore.position)
		news.progress.append(chore.progress)
	news.time_left = time_left
	return news


## The game that decides has said how all of it is. Whoever comes later must not hear all that has
## happened before.
func hear(news: News, quietly := false) -> void:
	for i in mini(chores.size(), news.states.size()):
		var chore := chores[i]
		if chore.state != news.states[i] or chore.holder != news.holders[i]:
			chore.turn_to(news.states[i], news.holders[i], news.places[i], quietly)
		chore.progress = news.progress[i]
	time_left = news.time_left
	_tick_wait = 0.0
	_show()
