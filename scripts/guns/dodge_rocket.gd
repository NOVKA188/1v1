class_name DodgeRocket
extends Projectile
## The one rocket of a dodgeball match. It goes after a single fighter, passes through
## everybody else, and one hit is enough. It bounces off walls and finds its way around them,
## and only whoever it is after can get rid of it: then it flies off where they look, turns
## to somebody else, and is faster than before.
##
## However fast it flies, it turns in circles of the same size. So the same aim always takes
## it the same way, around the same pillar, only sooner.

## Somebody has sent it back, and it is after somebody else.
signal sent_on
## It has left their hands, so its way is settled. Only the game of whoever sent it back
## knows that.
signal left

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
## Whoever sends it back sees it fly where they look: straight on for that many metres. Then it
## turns to somebody else, for the first time as tightly as it has to, but never in a smaller
## circle than this, in metres. It only begins sooner if it would fly past them, and a little
## before the last moment for that.
const STRAIGHT := 8.0
const FIRST_CIRCLE := 2.5
const EARLY := 1.1
## Once it has pointed at them, within so many degrees, it only turns in circles like this one,
## so they can get out of its way. But over so many metres these shrink to the smallest one, or
## somebody could stay inside of them for ever.
const ON_TO_THEM := 10.0
const CIRCLE := 5.5
const SMALLEST_CIRCLE := 0.4
const SHRINKS_OVER := 40.0
## Where it does not see them, it has to get around corners.
const AROUND_CORNERS := 1.5
## The tighter a curve is, the slower it flies through it, or nobody could see it coming from
## around a corner. That is how hard a curve throws it aside at most, in m/s². But it never
## loses more than this share of its speed, and gets it back in so many seconds.
const GRIP := 384.0
const LOSES := 0.5
const RECOVERS_IN := 0.5
## Nor can anybody run away for ever. This is faster than they can run, in m/s. No curve makes
## it slower than that, and so many seconds after a hit it begins to get that fast by itself, by
## so many m/s in every second. The next hit does not count that.
const OUTRUNS := 24.0
const PATIENCE := 3.0
const IMPATIENCE := 5.0
## Or hide for ever: once it has not seen them for that many seconds, no wall stops it.
const LOST := 4.0

## Everybody can feel it when it is hit, because it hangs at the bat for that many seconds, and
## it turns along with whoever hit it. It hangs there longer if it would get to somebody sooner
## than this, counted from the hit: at first, and when it is as fast as it can get.
const HANGS := 0.1
const WARNING := Vector2(0.5, 0.26)
## It hangs a little beside their crosshair, and its way meets that where a wall is, but no
## closer and no further than this, in metres.
const CROSSING := Vector2(5.0, 16.0)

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
	## Somebody has sent it back, so it is no new one. Alone, they are who it is after, too.
	var is_turned := false
	## It has pointed at whoever it is after since then.
	var is_on_to_them := false
	## How much of its speed a curve has left it.
	var pace := 1.0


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
## Its way is settled, because it has left whoever sent it back.
var _has_left := false
## It has pointed at whoever it is after since then. A new one is after them from the start.
var _is_on_to_them := false
## How much of its speed a curve has left it right now.
var _pace := 1.0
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
	is_turned = first.is_turned
	_is_on_to_them = first.is_on_to_them
	_age = first.age
	_pace = first.pace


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


## Whoever has sent it back can still turn it, because it has not left them yet.
func is_in_their_hands() -> bool:
	return is_turned and _age < 0.0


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
	_has_left = false
	_is_on_to_them = false
	_pace = 1.0
	target = _next_after(by, new_velocity)
	_age = -maxf(HANGS, _warning())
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
	now.is_turned = is_turned
	now.is_on_to_them = _is_on_to_them
	now.pace = _pace
	return now


## Goes on from there, where it was so many seconds ago. Nobody sees it jump.
func follow(now: Course, late := 0.0) -> void:
	var was_seen_at := seen_at()
	shooter = now.by
	target = now.after
	velocity = now.velocity
	global_position = now.at
	is_turned = now.is_turned
	_is_on_to_them = now.is_on_to_them
	_age = now.age
	_pace = clampf(now.pace, 1.0 - LOSES, 1.0)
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
	var pace := _pace
	var is_on_to_them := _is_on_to_them
	var hangs := maxf(-_age, 0.0)
	for i in roundi(THINK_AHEAD / THINK):
		var time := hangs + i * THINK
		if at.distance_to(target.eyes() + moving * time) < metres:
			return time
		var there := target.middle() + moving * time - at
		var off := way.angle_to(there)
		is_on_to_them = is_on_to_them or _points_at_them(off)
		var bend := _bend_at(_age + time, off, there.length(), is_on_to_them)
		var speed := _speed_at(_age + time)
		pace = _pace_after(pace, off, bend, speed, THINK)
		way = _bent(way, there.normalized(), bend * speed * pace * THINK)
		at += way * speed * pace * THINK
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


## How many seconds later it has to leave, so that whoever it is after can see it coming.
func _warning() -> float:
	if target == null:
		return 0.0
	var warning := lerpf(WARNING.x, WARNING.y, how_fast())
	return maxf(warning - global_position.distance_to(target.middle()) / velocity.length(), 0.0)


# --- On its way -----------------------------------------------------------


func _go_on(delta: float) -> void:
	_age += delta
	if _age < 0.0 and is_turned:
		_turn_along()
	elif _age < 0.0:
		global_position += velocity * (1.0 + _age / RISES_FOR) ** 2 * delta
	elif is_turned and not _has_left:
		_leave()
	if _age < 0.0 or has_struck or _waits or not is_instance_valid(target):
		return
	var there := _heading(delta) - global_position
	var way := velocity.normalized()
	var off := way.angle_to(there)
	var sees_them := _blind_for == 0.0
	_is_on_to_them = _is_on_to_them or (sees_them and _points_at_them(off))
	var bend := _bend_at(_age, off, there.length(), _is_on_to_them, sees_them)
	var speed := _speed_at(_age)
	_pace = _pace_after(_pace, off, bend, speed, delta)
	var metres := speed * _pace * delta
	way = _bent(way, there.normalized(), bend * metres)
	velocity = way * velocity.length()
	var found := Trace.at_one(target, global_position, global_position + way * metres, THICK, _blind_for > LOST)
	global_position = found.point + found.normal * OFF_WALL
	if found.target:
		_waits = not target.decides_hits()
		if not _waits:
			_strike()
	elif found.normal != Vector3.ZERO:
		velocity = velocity.bounce(found.normal)
		Effects.sound(self, global_position, BOUNCING, -8.0)


## As long as it is in their hands, it points at whatever is under their crosshair.
func _turn_along() -> void:
	if _has_left or not _is_sent_from_here() or shooter.down:
		return
	var eyes := shooter.eyes()
	var way := shooter.aim()
	var far := Trace.line(shooter, eyes, eyes + way * CROSSING.y, null, 0.0, false).distance
	velocity = global_position.direction_to(eyes + way * maxf(far, CROSSING.x)) * velocity.length()


## If they look at somebody else by now, it is after those instead. They have to see it coming,
## too, so it may hang there a little longer. But that cannot happen twice.
func _leave() -> void:
	_has_left = true
	if not _is_sent_from_here():
		return
	var next := _next_after(shooter, shooter.aim()) if shooter != target else target
	if next and next != target:
		target = next
		_age = -_warning()
	left.emit()


func _is_sent_from_here() -> bool:
	return is_instance_valid(shooter) and shooter.decides_hits()


## Whether they are only so many radians off its way. A new one is after them in any case.
func _points_at_them(off: float) -> bool:
	return not is_turned or off < deg_to_rad(ON_TO_THEM)


## How far it turns on each metre at most, in radians. What it wants to get to is that far off
## its way, also in radians, and so many metres away.
func _bend_at(age: float, off: float, far: float, is_on_to_them: bool, sees_them := true) -> float:
	var flown := velocity.length() * age - STRAIGHT
	# The circle that would take it there from here.
	var needed := far / maxf(2.0 * sin(minf(off, PI * 0.5)), 0.01)
	var passes_them := sees_them and off < PI * 0.5 and needed < FIRST_CIRCLE * EARLY
	if not is_on_to_them and flown < 0.0 and not passes_them:
		return 0.0
	if not sees_them:
		return 1.0 / AROUND_CORNERS
	var circle := lerpf(CIRCLE, SMALLEST_CIRCLE, clampf(flown / SHRINKS_OVER, 0.0, 1.0))
	return 1.0 / (circle if is_on_to_them else minf(circle, maxf(needed, FIRST_CIRCLE)))


## In m/s, without a curve.
func _speed_at(age: float) -> float:
	var speed := velocity.length()
	return maxf(speed, minf(speed + IMPATIENCE * maxf(age - PATIENCE, 0.0), OUTRUNS))


## How much of that speed it has a moment later, if it still has to turn by so much.
func _pace_after(pace: float, off: float, bend: float, speed: float, delta: float) -> float:
	var curve := minf(off / (speed * pace * delta), bend)
	var most := maxf(sqrt(GRIP / maxf(curve, 0.001)), OUTRUNS) / speed
	return minf(pace + LOSES / RECOVERS_IN * delta, clampf(most, 1.0 - LOSES, 1.0))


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
