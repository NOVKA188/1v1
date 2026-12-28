@abstract
class_name Monster
extends Target
## One of those who live on the floors below.
##
## There is no physics body in it. It goes over the heights of the floor plan, so that even a few
## dozen of them cost little. The game that decides lets it think and move, and tells the others
## where it is and what it is up to. But whether it got somebody, their own game decides: each
## one looks after its own fighters, so nobody is hurt by anything that they could not see. In the
## same way the game of whoever shoots decides what they hit, and tells the one that decides.

## What it is up to. Games send each other these numbers.
enum State { ASLEEP, HUNT, WARN, ATTACK, REST }

const GRAVITY := 25.0
## It gets up walls this fast, in m/s.
const CLIMBS := 6.0
## Whoever is this far down in a hole is gone.
const GONE := -3.0
## How quickly its feet change its speed, in m/s², and how fast it turns, in radians per second.
const GRIP := 55.0
const TURNS := 9.0
## Seconds after a push in which it does not look where it steps.
const TUMBLES := 0.7
## It falls off everything that is higher than this.
const EDGE := 0.35
## Seconds until it looks for a new way, and how close it has to get to a corner of it.
const NEW_WAY := 0.5
const CORNER := 0.45
## Whoever is this close and in sight wakes it, in metres. Whoever crouches can get closer.
const WAKES_AT := 9.0
const WAKES_LOW := 4.0
## Between two pictures nothing goes further than this, or it was put there.
const JUMP := 3.0

var kind := MonsterKind.CRAWLER
## By this all games know it.
var number := 0
var lair: Lair
var state := State.ASLEEP
## Seconds since that began.
var clock := 0.0
var velocity := Vector3.ZERO
var on_ground := true
## Whoever it is after, whether it sees them, and how far away they are.
var prey: Fighter
var sees_prey := false
var gap := INF
## Metres that it has gone, for its steps.
var gait := 0.0
## Counts up each time a statue stands still again.
var variant := 0
var body: MonsterBody

## Where it wants to go, in m/s, and how the others keep it away from them.
var _wish := Vector3.ZERO
var _aside := Vector3.ZERO
var _way := PackedVector2Array()
var _corner := 0
var _way_age := INF
var _is_straight := false
var _climbs := false
## It ran into a wall in this step.
var _met_wall := false
var _tumbles := 0.0
var _wakes_in := INF
## Those that this attack has got already.
var _got: Array[Fighter] = []
var _last_push: Hit
## What the game that decides has said about it, if this is another one.
var _pictures: Array[MonsterPicture] = []


func _init(which: int, id: int, home: Lair) -> void:
	kind = which
	number = id
	lair = home
	variant = id
	health = most_health()
	yaw = fposmod(id * 2.4, TAU)


func _ready() -> void:
	add_to_group(TARGETS)
	body = MonsterBody.new(self)
	add_child(body)
	rotation.y = yaw


# --- What it does, in the game that decides -------------------------------


## Looks for somebody and for a way to them. That does not have to happen in every tick.
func think() -> void:
	if state == State.ASLEEP:
		_listen()
		return
	prey = _choose_prey()
	sees_prey = prey != null and lair.can_see(self, prey)
	_aside = lair.keeps_apart(self)
	if prey:
		_is_straight = lair.ways.is_open(position, prey.position, climbs())
		if not _is_straight and _way_age > NEW_WAY:
			_way = lair.ways.between(position, prey.position, climbs())
			_way_age = 0.0
			_corner = 1


func step(delta: float) -> void:
	clock += delta
	_way_age += delta
	_tumbles -= delta
	_wish = Vector3.ZERO
	gap = position.distance_to(prey.position) if prey else INF
	match state:
		State.ASLEEP:
			_wakes_in -= delta
			if _wakes_in <= 0.0:
				turn_to(State.HUNT)
		State.HUNT:
			if prey:
				_hunt(delta)
		State.WARN:
			_warn(delta)
		State.ATTACK:
			_attack(delta)
		State.REST:
			_rest(delta)
	_move(delta)


@abstract func _hunt(delta: float) -> void


@abstract func _warn(delta: float) -> void


@abstract func _attack(delta: float) -> void


func _rest(_delta: float) -> void:
	pass


## In every game: whether it gets one of those whom this game decides about.
func harm() -> void:
	pass


## What it looks like right now, for all other games.
func picture(now: float) -> MonsterPicture:
	var made := MonsterPicture.new()
	made.time = now
	made.number = number
	made.kind = kind
	made.state = state
	made.position = position
	made.yaw = yaw
	made.health = health / most_health()
	return made


func hear(news: MonsterPicture) -> void:
	if _pictures.is_empty() or news.time > _pictures[-1].time:
		_pictures.append(news)


## In all games that do not decide: it goes where it was at that time in the one that does.
func follow(now: float, delta: float) -> void:
	clock += delta
	while _pictures.size() > 1 and _pictures[1].time <= now:
		_pictures.pop_front()
	if _pictures.is_empty():
		return
	var last := _pictures[0]
	var next: MonsterPicture = _pictures[1] if _pictures.size() > 1 else last
	var share := clampf(inverse_lerp(last.time, next.time, now), 0.0, 1.0) if next != last else 0.0
	var way := last.position.lerp(next.position, share) - position
	velocity = way / delta if way.length() < JUMP else Vector3.ZERO
	gait += _flat(way).length()
	position += way
	yaw = lerp_angle(last.yaw, next.yaw, share)
	rotation.y = yaw
	health = last.health * most_health()
	_copy(last, next, share)
	if last.state != state:
		turn_to(last.state)


## Whatever else there is to see of it in the pictures.
func _copy(_last: MonsterPicture, _next: MonsterPicture, _share: float) -> void:
	pass


func turn_to(next: State) -> void:
	state = next
	clock = 0.0
	_got.clear()
	_show_change()


## In every game: what there is to hear when it begins something else.
func _show_change() -> void:
	pass


func climbs() -> bool:
	return kind in MonsterKind.CLIMBERS


func is_awake() -> bool:
	return state != State.ASLEEP and not down


## Those who sleep next to it soon follow.
func wake(after := 0.0) -> void:
	if state == State.ASLEEP:
		_wakes_in = minf(_wakes_in, after)


## Somebody who comes close and could be seen wakes it.
func _listen() -> void:
	for who in lair.living:
		var close := WAKES_LOW if who.state.low else WAKES_AT
		if position.distance_to(who.position) < close and lair.can_see(self, who):
			lair.wake_pack(self)
			return


## The closest one, but it does not change its mind for a few metres.
func _choose_prey() -> Fighter:
	var best: Fighter = null
	var least := INF
	for who in lair.living:
		var away := position.distance_to(who.position) - (3.0 if who == prey else 0.0)
		if away < least:
			least = away
			best = who
	return best


# --- Moving ---------------------------------------------------------------


## The way to go right now, on the flat.
func _heading() -> Vector3:
	if _is_straight:
		return _flat(prey.position - position).normalized()
	while _corner < _way.size() - 1 and Vector2(position.x, position.z).distance_to(_way[_corner]) < CORNER:
		_corner += 1
	if _corner >= _way.size():
		return Vector3.ZERO
	return _flat(Vector3(_way[_corner].x, 0.0, _way[_corner].y) - position).normalized()


func _go(way: Vector3, speed: float) -> void:
	_wish = way * speed + _aside


func _face(way: Vector3, delta: float, pace := TURNS) -> void:
	if absf(way.x) + absf(way.z) > 0.01:
		yaw = rotate_toward(yaw, atan2(-way.x, -way.z), pace * delta)
		rotation.y = yaw


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


func ahead() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


func _move(delta: float) -> void:
	if on_ground:
		velocity = _flat(velocity).move_toward(_wish, GRIP * delta)
	elif not _climbs:
		velocity.y -= GRAVITY * delta
	if on_ground and velocity == Vector3.ZERO:
		return
	_met_wall = false
	_climbs = false
	var at := position
	var room := minf(thickness(), 0.45)
	for axis: int in [0, 2]:
		var far := velocity[axis] * delta
		var probe := at
		probe[axis] += far + signf(far) * room
		var high := lair.plan.height_of(FloorPlan.cell_at(probe))
		if high < GONE and on_ground and _tumbles <= 0.0:
			velocity[axis] = 0.0
		elif high <= at.y + Ways.STEP:
			at[axis] += far
		elif climbs() and high < 50.0 and high - lair.plan.ground_at(at) <= Ways.CLIMB:
			_climbs = true
		else:
			velocity[axis] = 0.0
			_met_wall = true
	at.y += CLIMBS * delta if _climbs else velocity.y * delta
	var ground := lair.plan.ground_at(at)
	if _climbs:
		on_ground = false
		velocity.y = 0.0
	elif at.y <= ground or (on_ground and at.y - ground < EDGE):
		at.y = ground
		velocity.y = 0.0
		on_ground = true
	else:
		on_ground = false
	gait += _flat(at - position).length()
	position = at
	if at.y < GONE:
		_fall_in()


## Whoever pushed it in here gets it.
func _fall_in() -> void:
	health = 0.0
	die(_last_push)


# --- Hurting and being hurt -----------------------------------------------


## Each attack gets somebody only once.
func _hurt(who: Fighter, push: Vector3, share := 1.0) -> void:
	_got.append(who)
	var hit := Hit.new()
	hit.monster = kind
	hit.shooter = who
	hit.from = middle()
	hit.push = push
	hit.amount = MonsterKind.DAMAGE[kind] * lair.harm * share
	who.take(hit)


## In a game that does not decide, whoever shot sees at once that they hit it, but the rest is
## for the other one to say.
func take(hit: Hit) -> void:
	if down:
		return
	if not lair.decides:
		lair.wounded.emit(self, hit)
	hit.amount = _softened(hit)
	body.flash()
	if lair.decides:
		shove(hit.push)
		health -= hit.amount
		_last_push = hit
		_on_hurt(hit)
	hit.shooter.landed_hit.emit(self, hit)
	if lair.decides and health <= 0.0:
		die(hit)


## What gets through to it.
func _softened(hit: Hit) -> float:
	return hit.amount


func _on_hurt(_hit: Hit) -> void:
	lair.wake_pack(self)


func shove(push: Vector3) -> void:
	velocity += push / MonsterKind.WEIGHT[kind]
	if push != Vector3.ZERO:
		_tumbles = TUMBLES
	if velocity.y > 2.0:
		on_ground = false


## The hit is null if nobody did it.
func die(hit: Hit) -> void:
	down = true
	body.fall_apart(hit)
	Effects.sound(self, middle(), preload("res://audio/monster_dies.wav"), -3.0, pitch())
	lair.lose(self, hit)
	if hit and is_instance_valid(hit.shooter):
		hit.shooter.killed.emit(self, hit)


## The bigger it is, the lower it sounds.
func pitch() -> float:
	return randf_range(0.92, 1.08) / sqrt(MonsterKind.HEIGHT[kind] / MonsterKind.HEIGHT[MonsterKind.CRAWLER])


# --- Where the body is ----------------------------------------------------


func most_health() -> float:
	return MonsterKind.HEALTH[kind]


func moving() -> Vector3:
	return velocity


func color() -> Color:
	return MonsterKind.LIGHTS[kind]


func thickness() -> float:
	return MonsterKind.THICKNESS[kind]


func head_size() -> float:
	return MonsterKind.HEAD[kind]


func reach() -> float:
	return height() * 0.5 + 0.9


func height() -> float:
	return MonsterKind.HEIGHT[kind]


func spine() -> Array[Vector3]:
	var girth := thickness()
	return [position + Vector3.UP * girth, position + Vector3.UP * (height() - girth)]


func head() -> Vector3:
	return position + Vector3.UP * (height() - head_size())


func eyes() -> Vector3:
	return head()


func middle() -> Vector3:
	return position + Vector3.UP * height() * 0.5
