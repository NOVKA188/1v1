class_name DodgeRocket
extends Projectile
## The one rocket of a dodgeball match. It goes after a single fighter, passes through
## everybody else, and one hit is enough. It bounces off walls and finds its way around them,
## and only the bat of whoever it is after gets rid of it: then it goes after somebody else,
## and is faster than before.
##
## However fast it flies, it turns in a circle of the same size. So the same aim always takes
## it the same way, around the same pillar, only sooner.

## Somebody has batted it, and it is after somebody else.
signal sent_on

const LOOK := preload("res://scenes/guns/dodge_rocket.tscn")
const ROAR := preload("res://audio/dodge_loop.wav")
## How loud it is, and how much higher it sounds at first and at its fastest.
const LOUD := -11.0
const PITCH := Vector2(0.8, 2.0)
## It is as thick as that on each side, in metres.
const THICK := 0.2

## In m/s, before anybody has hit it. A new one rises for so many seconds until it is that
## fast. So you see it come, and whom it is after.
const FIRST_SPEED := 18.0
const RISES_FOR := 1.2
## The circle it turns in right after a hit, and the smallest one, in metres. It gets there
## in so many seconds. Otherwise somebody could stay inside that circle for ever.
const CIRCLE := 7.0
const SMALLEST_CIRCLE := 1.5
const SHRINKS_FOR := 5.0
## Nor can anybody run away for ever: that many seconds after the last hit it begins to get
## faster by itself, by so many m/s in every second.
const PATIENCE := 3.0
const IMPATIENCE := 5.0
## Or hide for ever: once it has not seen them for that many seconds, no wall stops it.
const LOST := 4.0

## Everybody can feel it when it is hit, because it hangs at the bat for that many seconds.
## It hangs there longer if it would get to somebody sooner than this, counted from the hit:
## at first, and when it is as fast as it can get.
const HANGS := 0.07
const WARNING := Vector2(0.5, 0.26)

## Where it cannot see them, it looks for a way this often. The best one is through a place
## that many metres above them, and otherwise it goes where somebody would walk, this high.
const SEARCH := 0.1
const ABOVE: Array[float] = [3.0, 6.0, 10.0]
const WALKING := 1.2
## Somebody who thinks ahead of it does so in steps like these, and this far, in seconds.
const THINK := 1.0 / 60.0
const THINK_AHEAD := 1.2


## All it takes to show it somewhere else: where it was at one moment, how fast, who hit it
## last, and whom it is after. Nobody if it is over.
class Course:
	var by: Fighter
	var after: Fighter
	var at := Vector3.ZERO
	var velocity := Vector3.ZERO
	## Seconds since it left the bat. Below zero it still hangs there, or is a new one that rises.
	var age := 0.0


## Whoever it is after. Their game decides whether it gets them.
var target: Fighter:
	set(who):
		target = who
		if is_instance_valid(who):
			_color.set_shader_parameter(&"color", who.color())
## How to get around in this arena, if anybody knows.
var paths: ArenaPaths
var has_struck := false

## It has got to somebody whose game has to say first what becomes of it.
var _waits := false
var _color: ShaderMaterial
var _roar := AudioStreamPlayer3D.new()
var _detour := Vector3.ZERO
var _search_left := 0.0
## Seconds since it last saw them.
var _blind_for := 0.0


func _init(launcher: Launcher, first: Course) -> void:
	super(launcher, first.by, first.velocity)
	_color = _look.get_node("Nose").material_override.duplicate()
	for part: MeshInstance3D in _look.find_children("*", "MeshInstance3D"):
		if part.material_override == _look.get_node("Nose").material_override:
			part.material_override = _color
	_roar.stream = ROAR
	_roar.volume_db = LOUD
	_roar.max_db = LOUD
	_roar.unit_size = 7.0
	_roar.autoplay = true
	add_child(_roar)
	target = first.after
	_age = first.age


func _model() -> PackedScene:
	return LOOK


func _physics_process(delta: float) -> void:
	_go_on(delta)
	_roar.pitch_scale = lerpf(PITCH.x, PITCH.y, how_fast())
	if _age < 0.0 or not is_instance_valid(target):
		return
	_join_left -= delta
	_draw()
	if _leaves_line:
		_leave_line()


func can_be_batted_by(who: Fighter) -> bool:
	return who == target and not has_struck and _age >= (JUST_LEFT if shooter == who else 0.0)


func least_speed() -> float:
	return FIRST_SPEED


## From 0 for a new one to 1 for the fastest that there can be.
func how_fast() -> float:
	return clampf(inverse_lerp(FIRST_SPEED, BaseballBat.FASTEST, velocity.length()), 0.0, 1.0)


## There is no other, and somebody who came later does not know its number.
func is_from(who: Fighter, _which: int) -> bool:
	return shooter == who


## It finds its way from anywhere, so it can stay where the bat has met it.
func start_from(_who: Fighter) -> Vector3:
	return global_position


## Off to whoever is closest to where it was sent.
func turn(by: Fighter, new_number: int, at: Vector3, new_velocity: Vector3) -> void:
	super(by, new_number, at, new_velocity)
	_waits = false
	target = _next_after(by, new_velocity)
	_age = -_hangs()
	sent_on.emit()


## It goes on without them, and nobody else is to thank for what it does.
func lose_shooter() -> void:
	shooter = target


## Its place on the way that everybody sees, which is a little beside its own at first.
func seen_at() -> Vector3:
	return _look.global_position


func course() -> Course:
	var now := Course.new()
	now.after = target if is_instance_valid(target) else null
	now.by = shooter if is_instance_valid(shooter) else now.after
	now.at = global_position
	now.velocity = velocity
	now.age = _age
	return now


## Goes on from there, where it was so many seconds ago. Nobody sees it jump.
func follow(now: Course, late := 0.0) -> void:
	var was_seen_at := seen_at()
	shooter = now.by
	target = now.after
	velocity = now.velocity
	global_position = now.at
	is_turned = now.by != now.after
	_age = now.age
	_waits = false
	look_around()
	var tick := 1.0 / Engine.physics_ticks_per_second
	for i in roundi(late / tick):
		_go_on(tick)
	_put(global_position, was_seen_at)


## Looks for a way from exactly where it is now. Whoever tells others about it does so at the
## same moment as they do. Otherwise it would take another way around a corner there.
func look_around() -> void:
	_search_left = 0.0


## It is over, whether it got somebody or not.
func burn_out() -> void:
	_burst(global_position)


## Seconds until it comes this close to the eyes of whoever it is after, if they move on like
## this and there is no wall. As long as that takes too long, it is INF.
func comes_within(metres: float, moving: Vector3) -> float:
	var at := global_position
	var way := velocity.normalized()
	var step := velocity.length() * THINK
	var hangs := maxf(-_age, 0.0)
	for i in roundi(THINK_AHEAD / THINK):
		var time := hangs + i * THINK
		if at.distance_to(target.eyes() + moving * time) < metres:
			return time
		way = _bent(way, at.direction_to(target.middle() + moving * time), step / _circle_at(_age + time))
		at += way * step
	return INF


## Alone in an arena, you play against yourself.
func _next_after(by: Fighter, way: Vector3) -> Fighter:
	var others := Nearby.all(Fighter.GROUP, by).filter(func(who: Fighter) -> bool: return who != by)
	if others.is_empty():
		return by
	var best: Fighter = null
	var least := INF
	for who: Fighter in others:
		var off := way.angle_to(who.middle() - by.eyes())
		if not who.down and off < least:
			least = off
			best = who
	return best


## Seconds until it leaves the bat.
func _hangs() -> float:
	if target == null:
		return 0.0
	var warning := lerpf(WARNING.x, WARNING.y, how_fast())
	return maxf(HANGS, warning - global_position.distance_to(target.middle()) / velocity.length())


# --- On its way -----------------------------------------------------------


func _go_on(delta: float) -> void:
	_age += delta
	if _age < 0.0 and not is_turned:
		global_position += velocity * (1.0 + _age / RISES_FOR) ** 2 * delta
	if _age < 0.0 or has_struck or _waits or not is_instance_valid(target):
		return
	var speed := velocity.length()
	if _age > PATIENCE:
		speed = maxf(minf(speed + IMPATIENCE * delta, BaseballBat.FASTEST), speed)
	velocity = _turned_to(_heading(delta), speed * delta) * speed
	var found := Trace.at_one(target, global_position, global_position + velocity * delta, THICK, _blind_for > LOST)
	global_position = found.point + found.normal * OFF_WALL
	if found.target:
		_waits = not target.decides_hits()
		if not _waits:
			_strike()
	elif found.normal != Vector3.ZERO:
		velocity = velocity.bounce(found.normal)
		Effects.sound(self, global_position, BOUNCING, -8.0)


## Which way it goes on after that many metres, if it wants to get there.
func _turned_to(there: Vector3, metres: float) -> Vector3:
	var circle := _circle_at(_age) if _blind_for == 0.0 else SMALLEST_CIRCLE
	return _bent(velocity.normalized(), global_position.direction_to(there), metres / circle)


func _circle_at(age: float) -> float:
	return lerpf(CIRCLE, SMALLEST_CIRCLE, clampf(age / SHRINKS_FOR, 0.0, 1.0))


## One way turned towards another one by that angle at most.
func _bent(way: Vector3, wanted: Vector3, most: float) -> Vector3:
	if way.angle_to(wanted) <= most:
		return wanted
	var axis := way.cross(wanted)
	if axis.length() < 0.001:
		axis = Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT
	return way.rotated(axis.normalized(), most)


func _heading(delta: float) -> Vector3:
	var there := target.middle()
	if Trace.is_clear(self, global_position, there):
		_blind_for = 0.0
		_search_left = 0.0
		return there
	_blind_for += delta
	if _blind_for > LOST:
		return there
	_search_left -= delta
	if _search_left <= 0.0:
		_search_left = SEARCH
		_detour = _way_around(there)
	return _detour


## Over whatever is in the way, or the way somebody would walk, as far as it can see that.
## Without either it waits above them.
func _way_around(there: Vector3) -> Vector3:
	for height in ABOVE:
		var over := there + Vector3.UP * height
		if Trace.is_clear(self, global_position, over) and Trace.is_clear(self, over, there):
			return over
	var way := paths.find(paths.nearest(global_position), paths.nearest(target.position)) if paths else PackedInt64Array()
	for i in range(way.size() - 1, -1, -1):
		var spot := paths.spots[way[i]] + Vector3.UP * WALKING
		if Trace.is_clear(self, global_position, spot):
			return spot
	var high := there + Vector3.UP * ABOVE[-1]
	return high if Trace.is_clear(self, global_position, high) else global_position + Vector3.UP


func _strike() -> void:
	has_struck = true
	var hit := Hit.new()
	hit.amount = Blade.DEADLY
	hit.shooter = shooter
	hit.gun = gun
	hit.is_special = is_turned
	hit.push = velocity.normalized() * gun.blast_push
	hit.from = global_position
	target.take(hit)
