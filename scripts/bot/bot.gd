class_name Bot
extends Fighter
## The opponent. It plays by the same rules as you: it moves with the same keys,
## only knows what it can see and hear, notices things a moment late, and its aim
## wanders like a hand on a mouse.

## Degrees to either side of where it looks.
const VIEW := 60.0
const HEARING := 26.0
## It looks again this often.
const LOOK_TIME := 0.08
## It goes on looking for you this long.
const MEMORY := 5.0
## The aim is this many times worse at first sight, and settles after about this
## many seconds.
const STARTLED := 2.2
const SETTLING := 0.6
## How fast the aim closes in, per second.
const AIM_PULL := 13.0
const SHAKE_RATE := 1.1

## Metres it walks at most to get to a better place during a fight.
const SIDESTEP := 9
const IDEAS := 7
const LOW_HEALTH := 0.35
## It takes a detour of up to this many metres for a health pack that gives back
## all of its health.
const PACK_DETOUR := 60.0
const PACK_WAIT := 2.0

var paths: ArenaPaths
var skill: BotSkill

var _pilot: Pilot
var _enemy: Fighter
var _now := 0.0

## What it saw but has not noticed yet.
var _sightings: Array[Dictionary] = []
var _in_view := false
var _look_left := 0.0
var _sees := false
var _seen_for := 0.0
var _unseen_for := INF
## Where it thinks you are, and how you were moving.
var _known := Vector3.ZERO
var _known_velocity := Vector3.ZERO
var _known_flying := false

var _noise := FastNoiseLite.new()
var _firing := false
var _burst_left := 0.0
var _swap_left := 0.0
## How much it likes each gun right now, so it does not always take the same.
var _moods: Array[float] = []

var _plan_left := 0.0
var _hop_left := 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.0
	super()
	_pilot = Pilot.new(get_world_3d().direct_space_state, paths)
	_pilot.may_hop = skill.hops
	spawned.connect(_on_spawned)
	was_hit.connect(_on_was_hit)


func _decide(delta: float) -> void:
	_now += delta
	_find_enemy()
	_look_out(delta)
	_go(delta)
	_aim(delta)
	_shoot(delta)


# --- Seeing and hearing ---------------------------------------------------


func _find_enemy() -> void:
	if is_instance_valid(_enemy):
		return
	for fighter: Fighter in get_tree().get_nodes_in_group(GROUP):
		if fighter != self:
			_enemy = fighter
			_enemy.fired.connect(func(_gun: Gun) -> void: _hear(HEARING * 2.0))
			_enemy.happened.connect(func(_event: PlayerMover.Event, _amount: float) -> void: _hear(HEARING))


func _look_out(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_TIME
		_in_view = _can_see_enemy()
	if _in_view and is_instance_valid(_enemy):
		_sightings.append({
			at = _enemy.position, velocity = _enemy.state.velocity,
			flying = not _enemy.state.on_ground(), time = _now,
		})

	_sees = false
	while _sightings and _sightings[0].time <= _now - skill.reaction:
		var seen: Dictionary = _sightings.pop_front()
		_sees = true
		_known = seen.at
		_known_velocity = seen.velocity
		_known_flying = seen.flying
	if _sees:
		_seen_for += delta
		_unseen_for = 0.0
	else:
		_seen_for = maxf(_seen_for - delta, 0.0)
		_unseen_for += delta


func _can_see_enemy() -> bool:
	if not is_instance_valid(_enemy) or _enemy.down:
		return false
	var way := _enemy.middle() - eyes()
	if _look_direction().angle_to(way) > deg_to_rad(VIEW) and way.length() > 3.0:
		return false
	return Trace.is_clear(self, eyes(), _enemy.eyes()) or Trace.is_clear(self, eyes(), _enemy.middle())


## A noise only gives a rough idea of where somebody is.
func _hear(range_of_sound: float) -> void:
	if _sees or down or _enemy.position.distance_to(position) > range_of_sound:
		return
	_known = _enemy.position + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
	_known_velocity = Vector3.ZERO
	_unseen_for = minf(_unseen_for, 1.0)


# --- Moving ---------------------------------------------------------------


func _go(delta: float) -> void:
	_plan_left -= delta
	if _plan_left <= 0.0 or _pilot.has_arrived() or _pilot.is_stuck():
		_make_plan()
	_command.move = Vector2.ZERO
	_command.jump = false
	_command.jump_pressed = false
	_pilot.follow(state, _command, delta)

	_hop_left -= delta
	if _sees and _hop_left <= 0.0 and state.on_ground():
		_hop_left = randf_range(0.5, 1.5) / maxf(skill.jumpy, 0.01)
		_command.jump_pressed = true


func _make_plan() -> void:
	var here := paths.nearest(position)
	var pack := _pack_worth_a_detour(here)
	if pack:
		_plan_left = 2.0
		_pilot.go_to(position, paths.nearest(pack.global_position))
	elif _unseen_for < 1.5:
		_plan_left = randf_range(0.6, 1.4) * skill.restless
		_pilot.go_to(position, _best_place(here))
	elif _unseen_for < MEMORY and _known.distance_to(position) > 3.0:
		_plan_left = 1.5
		_pilot.go_to(position, paths.nearest(_known))
	else:
		_plan_left = 8.0
		_pilot.go_to(position, randi_range(0, paths.spots.size() - 1))


## The more it is hurt, the further it goes. While it sees you it only goes when it
## has to.
func _pack_worth_a_detour(here: int) -> HealthPack:
	var best: HealthPack = null
	var best_worth := 0.0
	for pack: HealthPack in get_tree().get_nodes_in_group(HealthPack.GROUP):
		var gain := pack.gain_for(self) / rules.health
		if not pack.visible or gain <= 0.0 or (_sees and health > rules.health * 0.6):
			continue
		var far := paths.length(here, paths.nearest(pack.global_position))
		var early := pack.wait_left - far / tuning.run_speed
		if early > (PACK_WAIT if skill.keeps_time else -pack.wait_left - 0.01) and pack.wait_left > 0.0:
			continue
		var worth := gain * PACK_DETOUR - far
		if worth > best_worth:
			best_worth = worth
			best = pack
	return best


## Looks at a few places nearby: is there a line of fire, is it the right distance
## for the gun, is it high up? Once badly hurt it would rather hide.
func _best_place(here: int) -> int:
	var hides := health < rules.health * LOW_HEALTH or not skill.shoots
	var ideal := (gun().best_from + gun().best_to) * 0.5
	var best := here
	var best_score := -INF
	for i in IDEAS:
		var spot := paths.wander(here, randi_range(3, SIDESTEP))
		var at := paths.spots[spot]
		var open := Trace.is_clear(self, at + Vector3.UP * EYES, _known + Vector3.UP * EYES)
		var score := randf_range(0.0, 1.0)
		score += (-1.5 if hides else 1.5) if open else 0.0
		score -= absf(at.distance_to(_known) - ideal) / 10.0
		score += clampf((at.y - _known.y) * 0.15, -0.6, 0.6)
		if score > best_score:
			best_score = score
			best = spot
	return best


# --- Aiming and shooting --------------------------------------------------


func _aim(delta: float) -> void:
	var goal := position + _command.wish() * 6.0 + Vector3.UP * EYES
	if _unseen_for < 1.2 and skill.shoots:
		goal = _aim_point()
	elif _unseen_for < MEMORY and _known.distance_to(position) < 14.0:
		goal = _known + Vector3.UP
	var way := goal - eyes()
	if way.length() < 0.1:
		return
	way = way.normalized()

	var wander := deg_to_rad(skill.shake) * lerpf(STARTLED, 1.0, minf(_seen_for / SETTLING, 1.0)) * 1.6
	var wanted := Vector2(
			atan2(-way.x, -way.z) + _noise.get_noise_2d(_now * SHAKE_RATE, 0.0) * wander,
			asin(clampf(way.y, -1.0, 1.0)) + _noise.get_noise_2d(_now * SHAKE_RATE, 90.0) * wander * 0.6)
	var most := deg_to_rad(skill.turning) * delta
	var pull := 1.0 - exp(-AIM_PULL * delta)
	yaw = wrapf(yaw + clampf(angle_difference(yaw, wanted.x) * pull, -most, most), -PI, PI)
	pitch = clampf(pitch + clampf((wanted.y - pitch) * pull, -most, most), -1.5, 1.5)
	_trigger.aim = _look_direction()


## Where you will be by the time a shot arrives, as far as it can tell.
func _aim_point() -> Vector3:
	var launcher := gun() as Launcher
	var flight := 0.0
	if launcher:
		flight = eyes().distance_to(_known) / launcher.flight_speed * skill.foresight
	var ahead := minf(skill.reaction + flight, 1.2)
	var at := _known + _known_velocity * ahead
	if _known_flying:
		at.y -= 0.5 * tuning.gravity * ahead * ahead
	at.y = maxf(at.y, _floor_below(_known))
	if launcher == null or launcher.blast_radius < 2.0 or _known_flying:
		return at + Vector3.UP * 1.05
	# Blasts work best at the feet. Whatever drops has to be thrown higher.
	var rise := 0.5 * launcher.drop * flight * flight - eyes().distance_to(at) * tan(deg_to_rad(launcher.lift))
	return at + Vector3.UP * (0.15 + maxf(rise, 0.0))


func _floor_below(at: Vector3) -> float:
	var found := Trace.line(self, at + Vector3.UP * 0.5, at + Vector3.DOWN * 12.0, _enemy)
	return found.point.y if found.normal != Vector3.ZERO else at.y - 12.0


func _shoot(delta: float) -> void:
	_trigger.choose = -1
	_trigger.fire = false
	_swap_left -= delta
	_burst_left -= delta
	if _burst_left <= 0.0:
		_firing = not _firing
		_burst_left = (skill.burst if _firing else skill.rest) * randf_range(0.6, 1.4)
	if not skill.shoots or _unseen_for > 1.5:
		return

	if _swap_left <= 0.0 or guns.loaded[guns.current] == 0:
		_swap_left = randf_range(0.8, 1.8)
		_trigger.choose = _best_gun()
	if not _firing:
		return
	var goal := _aim_point()
	var distance := eyes().distance_to(goal)
	var off := _look_direction().angle_to(goal - eyes()) * distance
	# Something that can fire on and on does not have to be right on target.
	var slack := skill.slack * (2.5 if gun().fire_rate > 5.0 else 1.0)
	_trigger.fire = off < slack and (_sees or gun() is GrenadeLauncher)


func _best_gun() -> int:
	if _moods.is_empty() or randf() < 0.3:
		_moods.assign(arsenal.map(func(_gun: Gun) -> float: return randf_range(0.0, 0.7)))
	var distance := eyes().distance_to(_known)
	var best := guns.current
	var best_score := -INF
	for i in arsenal.size():
		var each := arsenal[i]
		var outside := maxf(maxf(each.best_from - distance, distance - each.best_to), 0.0)
		var score := _moods[i] - outside / 6.0
		if guns.loaded[i] < maxi(each.shots / 5, 1):
			score -= 3.0
		if each is GrenadeLauncher:
			score += -1.0 if _sees else 1.0
		if score > best_score:
			best_score = score
			best = i
	return best


func _look_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)


# --- Events ---------------------------------------------------------------


func _on_spawned() -> void:
	_sightings.clear()
	_in_view = false
	_sees = false
	_seen_for = 0.0
	_unseen_for = INF
	_pilot.stop()
	_plan_left = 0.0


## Being shot tells it where to look.
func _on_was_hit(hit: Hit) -> void:
	if hit.shooter != self and not _sees:
		_known = hit.shooter.position
		_known_velocity = Vector3.ZERO
		_unseen_for = minf(_unseen_for, 0.5)
