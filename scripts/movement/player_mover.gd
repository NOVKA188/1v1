class_name PlayerMover
extends RefCounted
## Moves one player by one tick: step(state, command, dt).
##
## The result depends only on those three, the tuning and the level geometry,
## never on the scene tree or the clock. Tests can therefore run it at full
## speed, and an online version can replay past ticks with it.

## Something worth a sound. The amount is a speed in m/s: the speed
## gained, or for LAND the impact, for BUMP the speed lost, for LATCH and WALL_RUN
## the speed carried in, for JUMP_PAD the upward and for DIVE the downward speed, for GATE
## the speed kept and for LAUNCH all of it. What a dash itself adds for a moment never
## counts. For RAIL it is the speed they came with.
signal happened(event: Event, amount: float)

enum Event {
	JUMP, HOP, SLIDE_JUMP, EDGE, PERFECT_EDGE, LAND, BUMP, SLIDE, LATCH, WALL_RUN, KICK,
	JUMP_PAD, SPEED_TILE, DASH, DIVE, GATE, LAUNCH, BLINK, RAIL,
}

const PAD_EVENTS := [Event.JUMP_PAD, Event.SPEED_TILE, Event.LAUNCH]

const RADIUS := 0.4
const STAND_HEIGHT := 1.8
const LOW_HEIGHT := 1.0
const CHEST_HEIGHT := 1.1

const WORLD_LAYER := 1
const BOUNDS_LAYER := 4
const PAD_LAYER := 8

## Slopes up to about 45 degrees can be stood on.
const WALKABLE := 0.7
## Surfaces within about 20 degrees of vertical can be grabbed and kicked.
const WALL_TILT := 0.35
## Anything tilted more than about 8 degrees counts as a slope for slides.
const SLOPED := 0.99
const MAX_BUMPS := 5

const STEP_HEIGHT := 0.45
## In the air, a ledge you miss by less than this still catches you.
const LIP_HEIGHT := 0.5
const STEP_REACH := 0.06
## How far down the ground may fall away before you leave it.
const SNAP := 0.35
## Going up faster than this at the top of a ramp throws you into the air.
const LAUNCH_RUNNING := 5.0
const LAUNCH_SLIDING := 2.0

const STOP_SPEED := 3.0
## How much the pace of somebody changes in a second once they hold something else.
const PACE_CHANGE := 0.6
const STRAFE_ACCEL := 80.0
## Turning with W held is easier, and gives this share of the speed.
const FORWARD_SHARE := 0.6
## A jump this soon after a landing is a hop.
const HOP_GRACE := 0.15
const SLIDE_STOP := 4.5
const MAX_FALL := 40.0
## Losing this much speed at once means you ran into something.
const BUMP := 3.0

## On a wall, a dash needs at least this share of its way free.
const DASH_LEAST_FREE := 0.2
## A way that rises no more than this for each metre is still one along the floor.
const UPWARD := 0.05
## Grabbing a wall and starting to run on one take at least this much stamina.
const LEAST_GRIP := 0.1

const WALL_RAYS := 16
const WALL_COYOTE := 0.1
const LATCH_CLEARANCE := 0.4
const LATCH_LOCK := 0.15
const SLIP_SPEED := 4.0
const SLIP_ACCEL := 10.0
## Speed held for the next kick fades at this rate, in m/s per second.
const CARRY_LOSS := 20.0
## A kick on the way up adds this much to it, and never takes you beyond the most.
const KICK_LIFT := 2.0
const KICK_MAX_RISE := 12.0
const KICK_MIN_OUT := 0.35
const CLIMB_OUT := 2.5

const WALL_RUN_MIN := 4.0
const WALL_RUN_ACCEL := 30.0
const WALL_RUN_GRIP := 40.0
## A wall run starts out climbing at this speed and is sinking after this time.
const WALL_RUN_CLIMB := 1.5
const WALL_RUN_SINK := 2.0
const WALL_RUN_ARC := 1.6

## A pad also catches you while your feet are this far above it.
const PAD_CATCH := 0.5

## The line of a grapple lifts you off the floor at this speed.
const HOOK_LIFT := 3.0
## Share of your weight that is left while it pulls you.
const HOOK_WEIGHT := 0.35
## Without a key it goes straight to its end. Whatever leads aside fades at this rate.
const HOOK_GUIDE := 4.0
## This close to its end you are there. If that is on a wall, you go on up it, this fast at
## most.
const HOOK_REACHED := 1.7
const HOOK_CLIMB := 9.5
## Whoever holds on to a wall no further below its top than this wants to get onto it. The
## line pulls their feet over the edge, this high above it.
const HOOK_LEDGE := 1.6
const HOOK_OVER := 0.4
## They get there in front of the wall by that much, and have to come this close. Then they
## go on over the edge this fast at least, and up no faster than this.
const HOOK_BEFORE := 0.35
const HOOK_THERE := 0.6
const HOOK_ONTO := 5.0
## Something may be in the way of the line for this long, up to so far from its end.
const HOOK_CUT := 0.25
const HOOK_CLEAR := 0.4

## A rail catches feet this close to it, to the side, below it and above it. They get onto
## the middle of it this fast.
const RAIL_CATCH := 0.8
const RAIL_ABOVE := 0.9
const RAIL_BELOW := 0.35
const RAIL_SNAP := 7.0
## Coming from the side, or with less speed than this, they go where they look.
const RAIL_CROSSING := 0.25
const RAIL_LEAST := 1.0
## It pulls them up to its speed this hard. Whatever is more than that fades at this rate.
const RAIL_PULL := 40.0
const RAIL_DRAG := 1.0
## Keys pressed against the ride slow it down and turn it around.
const RAIL_BRAKE := 50.0
## Share of gravity that counts uphill and downhill.
const RAIL_WEIGHT := 0.5
## Jumping off with a key to the side takes them this fast to that side.
const RAIL_ASIDE := 6.0
const RAIL_LOCK := 0.35

## A shove upwards faster than this lifts you off the floor. One this hard in any
## direction tears you off a wall.
const LIFTING_SHOVE := 2.0
const TEARING_SHOVE := 4.0
## A blast ends a dash. Your own guns kick less hard than this.
const STOPPING_SHOVE := 8.0

## A jump ahead goes there in pieces of at most this many metres.
const BLINK_PIECE := 0.5
## Whoever fits somewhere has at least this much room above the floor, in metres.
const SPARE := 0.02

## Slower than this there is no meaningful edge timing.
const EDGE_MIN_SPEED := 4.0
const EDGE_WORST := 0.35

var tuning: MoveTuning
## The pad that was used last, and the gate they went into last.
var last_pad: ArenaPad
var last_gate: ArenaGate

var _space: PhysicsDirectSpaceState3D
var _stand_probe: RID
var _low_probe: RID
var _shapes: Array[RID] = []
var _cast_params := PhysicsTestMotionParameters3D.new()
var _hit := PhysicsTestMotionResult3D.new()
var _ray_params := PhysicsRayQueryParameters3D.new()
## As far as a wall can be grabbed, all around the chest.
var _reach := SphereShape3D.new()
var _reach_params := PhysicsShapeQueryParameters3D.new()
var _room_params := PhysicsShapeQueryParameters3D.new()
var _gates: Array[ArenaGate]
var _rails: Array[ArenaRail]


func _init(space: RID, move_tuning: MoveTuning) -> void:
	tuning = move_tuning
	_gates = ArenaGate.in_space(space)
	_rails = ArenaRail.in_space(space)
	_space = PhysicsServer3D.space_get_direct_state(space)
	_stand_probe = _make_probe(space, STAND_HEIGHT)
	_low_probe = _make_probe(space, LOW_HEIGHT)
	_cast_params.max_collisions = 4
	_reach_params.shape = _reach
	_reach_params.collision_mask = WORLD_LAYER
	_room_params.collision_mask = WORLD_LAYER | BOUNDS_LAYER


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for rid: RID in [_stand_probe, _low_probe] + _shapes:
			PhysicsServer3D.free_rid(rid)


func step(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if cmd.is_carried:
		return
	_tick_timers(s, cmd, dt)
	_try_dash(s, dt)
	_try_dive(s, cmd, dt)
	var before := s.position
	if s.dash_left > 0.0:
		_dash(s, cmd, dt)
	else:
		_change_mode(s, cmd, dt)
		_move_on(s, cmd, dt)
	_pass_gate(s, before)
	_touch_pad(s, cmd)
	s.diving = s.diving and s.mode == MoveState.Mode.AIR and s.velocity.y < 0.0
	_update_hull(s, cmd)


func _change_mode(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	match s.mode:
		MoveState.Mode.GROUND, MoveState.Mode.SLIDE:
			_update_slide(s, cmd)
			_try_jump(s, cmd)
		MoveState.Mode.AIR:
			_feel_for_wall(s, dt)
			if not _try_late_jump(s, cmd) and not _try_kick(s, cmd) and not _try_rail(s, cmd):
				_try_latch(s, cmd)
				_try_wall_run(s, cmd)
		MoveState.Mode.LATCH:
			if not _try_kick(s, cmd) and (not cmd.latch or s.jump_buffer > 0.0):
				_let_go(s)
		MoveState.Mode.WALL_RUN:
			s.wall_time = 0.0
			if not _try_kick(s, cmd):
				_try_latch(s, cmd)
				if s.mode == MoveState.Mode.WALL_RUN and (cmd.slide or not _pushes_along(s, cmd)):
					_let_go(s)
		MoveState.Mode.HOOK:
			_feel_for_wall(s, dt)
			if not _try_kick(s, cmd):
				_try_latch(s, cmd)
		MoveState.Mode.RAIL:
			_try_leave_rail(s, cmd)


func _move_on(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	match s.mode:
		MoveState.Mode.GROUND:
			_run(s, cmd, dt)
		MoveState.Mode.SLIDE:
			_slide(s, cmd, dt)
		MoveState.Mode.AIR:
			_fly(s, cmd, dt)
		MoveState.Mode.LATCH:
			_hang(s, dt)
		MoveState.Mode.WALL_RUN:
			_run_along_wall(s, dt)
		MoveState.Mode.HOOK:
			_swing(s, cmd, dt)
		MoveState.Mode.RAIL:
			_ride(s, cmd, dt)


## Puts a player down somewhere, at rest.
func place(s: MoveState, position: Vector3) -> void:
	var fresh := MoveState.new()
	fresh.position = position
	_refresh_air_moves(fresh)
	s.become(fresh)


## Puts a player somewhere else in the middle of a move, turned to the left by that much, in
## radians. They keep the speed they have, but where there is no room to stand, they crouch.
func put_at(s: MoveState, position: Vector3, turn := 0.0) -> void:
	s.position = position
	s.low = s.low or _cast(position, Vector3.UP * (STAND_HEIGHT - LOW_HEIGHT), true)
	s.velocity = s.velocity.rotated(Vector3.UP, turn)
	s.dash_way = s.dash_way.rotated(Vector3.UP, turn)
	s.turned = wrapf(s.turned + turn, -PI, PI)
	_leave_place(s)


## Whether nothing is in the way of somebody there who crouches.
func has_room_at(position: Vector3) -> bool:
	_room_params.shape_rid = _shapes[1]
	_room_params.transform.origin = position + Vector3.UP * (LOW_HEIGHT * 0.5 + SPARE)
	return _space.intersect_shape(_room_params, 1).is_empty()


## Pushes a player from outside, as a blast does.
func shove(s: MoveState, push: Vector3) -> void:
	if push.length() > STOPPING_SHOVE:
		_end_dash(s)
	s.velocity += push
	if s.on_ground():
		if push.y > LIFTING_SHOVE:
			_go_airborne(s)
		else:
			s.velocity = s.velocity.slide(s.ground_normal)
	elif s.mode != MoveState.Mode.AIR and push.length() > TEARING_SHOVE:
		_let_go(s)


## Takes a player that far ahead at once, or as far as there is room. They stay as high as
## they are and go on that way with the speed they had, but no longer down.
func blink(s: MoveState, way: Vector3, distance: float) -> void:
	_end_dash(s)
	s.diving = false
	var speed := maxf(s.flat_speed(), tuning.run_speed * s.pace)
	var rise := 0.0 if s.on_ground() else maxf(s.velocity.y, 0.0)
	var gates := s.gates
	if s.on_wall() and way.dot(s.wall_normal) < 0.0:
		way = way.slide(s.wall_normal).normalized()
	if not s.on_ground():
		_go_airborne(s)
	s.velocity = _bend(way, s.ground_normal) * speed
	var gone := 0.0
	var pieces := ceili(distance / BLINK_PIECE)
	for i in pieces:
		var before := s.position
		_move(s, distance / pieces / speed)
		if s.on_ground():
			_follow_ground(s)
		gone += before.distance_to(s.position)
		_pass_gate(s, before)
	if s.mode == MoveState.Mode.AIR:
		s.velocity.y = rise
	_leave_place(s)
	if (s.gates - gates) % 2 == 0:
		# After a gate on the way, others could not tell any more that this was a jump.
		s.gates += 1
	happened.emit(Event.BLINK, gone)


func _tick_timers(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if cmd.jump_pressed:
		s.jump_buffer = maxf(tuning.jump_buffer, dt)
	elif s.dash_left <= 0.0:
		# A jump pressed during a dash waits for the end of it.
		s.jump_buffer = maxf(s.jump_buffer - dt, 0.0)
	if cmd.dash_pressed:
		s.dash_buffer = maxf(tuning.jump_buffer, dt)
		s.dash_way = cmd.dash_way()
	else:
		s.dash_buffer = maxf(s.dash_buffer - dt, 0.0)
	s.haste = cmd.haste
	s.pace = move_toward(s.pace, s.haste * (tuning.blade_speed if cmd.light else 1.0), PACE_CHANGE * dt)
	s.coyote = maxf(s.coyote - dt, 0.0)
	s.slide_cooldown = maxf(s.slide_cooldown - dt, 0.0)
	s.slide_time = s.slide_time + dt if s.mode == MoveState.Mode.SLIDE else 0.0
	s.latch_lock = maxf(s.latch_lock - dt, 0.0)
	s.rail_lock = maxf(s.rail_lock - dt, 0.0)
	s.glide = maxf(s.glide - dt, 0.0)
	s.air_time += dt
	s.land_time += dt
	s.wall_time += dt
	if s.dash_left <= 0.0 and not s.on_wall():
		s.stamina = minf(s.stamina + dt / tuning.stamina_refill, 1.0)

	if not cmd.slide:
		s.slide_armed = false
	elif cmd.slide_pressed or not s.on_ground():
		s.slide_armed = true


# --- Ground ---------------------------------------------------------------


func _run(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	var top := (tuning.crouch_speed if s.low else tuning.run_speed) * s.pace
	var wish := cmd.wish()
	var speed := s.velocity.length()

	if speed > 0.0:
		var drop: float
		if speed > top and not s.low and wish.dot(s.velocity) > 0.0:
			# Extra speed from tricks fades instead of being cut off.
			drop = 0.0 if s.glide > 0.0 else (speed - top) * tuning.overspeed_friction * dt
		else:
			drop = maxf(speed, STOP_SPEED) * tuning.ground_friction * dt
		s.velocity *= maxf(speed - drop, 0.0) / speed

	if wish != Vector3.ZERO:
		var dir := wish.slide(s.ground_normal).normalized()
		var target := top * wish.length()
		var missing := target - s.velocity.dot(dir)
		if missing > 0.0:
			var most := maxf(s.velocity.length(), target)
			s.velocity += dir * minf(missing, tuning.ground_accel * target * dt)
			# Running never adds speed beyond this, not even by rubbing along walls.
			s.velocity = s.velocity.limit_length(most)

	_move(s, dt)
	_follow_ground(s)


func _update_slide(s: MoveState, cmd: MoveCommand) -> void:
	var speed := s.velocity.length()
	var sloped := s.ground_normal.y < SLOPED

	if s.mode == MoveState.Mode.SLIDE:
		if not cmd.slide or (speed < SLIDE_STOP and not sloped):
			s.mode = MoveState.Mode.GROUND
		return

	if not s.slide_armed or (speed < tuning.slide_min_speed and not sloped):
		return
	s.mode = MoveState.Mode.SLIDE
	s.low = true
	s.slide_armed = false

	var gained := 0.0
	if speed >= tuning.slide_min_speed:
		if s.slide_cooldown <= 0.0:
			gained += tuning.slide_boost * tuning.slide_headroom(speed, s.pace, s.haste)
			s.slide_cooldown = tuning.slide_cooldown
		if s.land_time < 0.1:
			# Only what is left over a plain jump's landing counts as a hard fall.
			var fall := maxf(s.land_impact - tuning.jump_speed(), 0.0)
			gained += tuning.drop_slide * fall * tuning.headroom(speed, s.haste)
			s.land_impact = 0.0
	if speed > 0.0:
		s.velocity *= (speed + gained) / speed
	happened.emit(Event.SLIDE, gained)


func _slide(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	# On a slope gravity alone sets the pace. Friction is for flat ground.
	var friction := tuning.slide_friction * s.velocity.length() / tuning.run_speed
	if s.glide > 0.0:
		friction = 0.0
	if s.ground_normal.y < SLOPED:
		var share := tuning.slope_drag if s.velocity.y > 0.0 else tuning.slope_pull
		s.velocity += Vector3.DOWN.slide(s.ground_normal) * tuning.gravity * share * dt
		friction = 0.0

	var speed := s.velocity.length()
	var wish := cmd.wish().slide(s.ground_normal)
	if speed > 0.0:
		if wish.dot(s.velocity) < -0.5 * speed * wish.length():
			friction += tuning.slide_friction * 3.0
		elif wish.length() > 0.1:
			s.velocity = _turn(s.velocity, wish, s.ground_normal, tuning.slide_steer * dt)
		s.velocity *= maxf(speed - friction * dt, 0.0) / speed

	_move(s, dt)
	_follow_ground(s)


## Keeps a grounded player on the floor as it bends, or lets go at a drop.
func _follow_ground(s: MoveState) -> void:
	if _cast(s.position, Vector3.DOWN * SNAP, s.low):
		var travel := _hit.get_travel()
		var normal := _face_normal(0)
		if normal.y >= WALKABLE:
			var launch := LAUNCH_SLIDING if s.mode == MoveState.Mode.SLIDE else LAUNCH_RUNNING
			if s.velocity.y <= launch or s.velocity.dot(normal) < 0.5:
				s.position += travel
				s.ground_normal = normal
				s.velocity = _bend(s.velocity, normal)
				return

	s.coyote = tuning.coyote_time
	s.left_sliding = s.mode == MoveState.Mode.SLIDE
	s.left_ledge = _ray(s.position, Vector3.DOWN * tuning.edge_min_drop).is_empty()
	_go_airborne(s)


func _go_airborne(s: MoveState) -> void:
	if s.mode == MoveState.Mode.RAIL:
		s.rail_lock = RAIL_LOCK
	s.mode = MoveState.Mode.AIR
	s.thrown_with = Vector2.ZERO
	s.air_time = 0.0
	s.ground_normal = Vector3.UP


func _land(s: MoveState, normal: Vector3, impact: float) -> void:
	s.mode = MoveState.Mode.GROUND
	s.ground_normal = normal
	s.coyote = 0.0
	s.wall_time = 1.0
	s.land_time = 0.0
	s.land_impact = impact
	_refresh_air_moves(s)
	happened.emit(Event.LAND, impact)


func _refresh_air_moves(s: MoveState) -> void:
	s.kicks_left = tuning.wall_kicks
	s.dashes_left = tuning.air_dashes
	s.run_wall = Plane()


func _update_hull(s: MoveState, cmd: MoveCommand) -> void:
	if s.mode == MoveState.Mode.SLIDE or (s.mode == MoveState.Mode.GROUND and cmd.slide):
		s.low = true
	elif s.low and not _cast(s.position, Vector3.UP * (STAND_HEIGHT - LOW_HEIGHT), true):
		s.low = false


# --- Jumping --------------------------------------------------------------


func _try_jump(s: MoveState, cmd: MoveCommand) -> void:
	var timed := s.jump_buffer > 0.0
	if timed or (tuning.hold_to_hop and cmd.jump):
		var edge := _ledge_timing(s) if timed else 0.0
		_jump(s, cmd, edge, s.mode == MoveState.Mode.SLIDE)


## A jump pressed just after walking off something.
func _try_late_jump(s: MoveState, cmd: MoveCommand) -> bool:
	if s.coyote <= 0.0 or s.jump_buffer <= 0.0:
		return false
	var edge := _ledge_timing(s)
	if s.left_ledge:
		edge = maxf(edge, _edge_quality(tuning.coyote_time - s.coyote))
	_jump(s, cmd, edge, s.left_sliding)
	return true


func _jump(s: MoveState, cmd: MoveCommand, edge: float, sliding: bool) -> void:
	var dir := _flat(s.velocity).normalized()
	if dir == Vector3.ZERO:
		dir = cmd.wish().normalized()

	var event := Event.JUMP
	var gain := 0.0
	if sliding:
		event = Event.SLIDE_JUMP
		gain = tuning.slide_jump_boost * tuning.slide_headroom(s.flat_speed(), s.pace, s.haste)
	elif s.land_time < HOP_GRACE:
		event = Event.HOP
		gain = _hop_gain(s, cmd, dir)
	s.velocity += dir * gain
	var edge_gain := 0.0
	if edge > 0.0 and s.flat_speed() >= EDGE_MIN_SPEED:
		edge_gain = tuning.edge_boost * edge * tuning.headroom(s.flat_speed(), s.haste)
		s.velocity += dir * edge_gain

	s.velocity.y = tuning.jump_speed() + maxf(s.velocity.y, 0.0) * tuning.ramp_jump
	s.jump_buffer = 0.0
	s.coyote = 0.0
	_go_airborne(s)
	happened.emit(event, gain)
	if edge_gain > 0.0:
		_report_edge(edge, edge_gain)


## Hopping speeds you up while you push the way you move. Short hops count for
## less, so bumping along under a ceiling is no faster.
func _hop_gain(s: MoveState, cmd: MoveCommand, dir: Vector3) -> float:
	if cmd.move == Vector2.ZERO or cmd.wish().dot(dir) < -0.5:
		return 0.0
	var full_hop := 2.0 * tuning.jump_speed() / tuning.gravity
	return tuning.hop_boost * tuning.hop_headroom(s.flat_speed(), s.pace, s.haste) * minf(s.air_time / full_hop, 1.0)


# --- Air ------------------------------------------------------------------


func _fly(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	_steer_in_air(s, cmd, dt)
	# Half the gravity before moving and half after keeps jumps the same height
	# at any tick rate.
	s.velocity.y = maxf(s.velocity.y - tuning.gravity * dt * 0.5, -MAX_FALL)
	_move(s, dt)
	if s.mode == MoveState.Mode.AIR:
		s.velocity.y = maxf(s.velocity.y - tuning.gravity * dt * 0.5, -MAX_FALL)


func _steer_in_air(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if cmd.move != s.thrown_with:
		s.thrown_with = Vector2.ZERO
	if cmd.move == s.thrown_with:
		return
	var wish := cmd.wish()
	var dir := wish.normalized()
	var flat := _flat(s.velocity)
	var before := flat.length()
	var along := flat.dot(dir)
	var run := tuning.run_speed * s.pace
	var fast := before > run * 0.5

	if fast and absf(cmd.move.y) < 0.1:
		# Quake-style strafing. Only the speed along the key you hold is limited,
		# so holding A or D while turning the mouse the same way adds speed.
		var limit := tuning.strafe_gain * tuning.headroom(before, s.haste)
		if along < limit:
			flat += dir * minf(limit - along, STRAFE_ACCEL * dt)
			if along > -0.95 * before:
				# Turning the wrong way only steers. It never costs speed.
				flat = flat.normalized() * maxf(flat.length(), before)
	else:
		var missing := run * wish.length() - along
		if missing > 0.0:
			var accel := tuning.air_accel * (1.0 if along >= 0.0 else 2.0)
			flat += dir * minf(missing, accel * run * dt)
		if cmd.move.y > 0.0:
			flat = _turn(flat, dir, Vector3.UP, tuning.air_steer * dt)
		# Pushing keys brings you up to running speed. Only turning takes you past it.
		var top := maxf(before, run)
		if fast and cmd.move.y > 0.0 and along > 0.0:
			var turned := _flat(s.velocity).angle_to(flat)
			var gain := FORWARD_SHARE * tuning.strafe_gain * tuning.headroom(before, s.haste) * turned
			flat += flat.normalized() * gain
			top += gain
		flat = flat.limit_length(top)

	s.velocity.x = flat.x
	s.velocity.z = flat.z


# --- Dash -----------------------------------------------------------------


## A burst to where the keys pointed when it was asked for, no matter where you look. In
## the air it keeps its height.
func _try_dash(s: MoveState, dt: float) -> void:
	if s.dash_buffer <= 0.0 or s.dash_left > 0.0 or s.stamina < tuning.dash_cost:
		return
	if not s.on_ground() and s.dashes_left <= 0:
		return

	var way := s.dash_way
	if s.on_ground():
		way = _bend(way, s.ground_normal)
	else:
		if s.on_wall() and way.dot(s.wall_normal) < 0.0:
			# Along the wall. Straight into it there is no way to go.
			way = way.slide(s.wall_normal)
			if way.length() < DASH_LEAST_FREE:
				return
			way = way.normalized()
		s.latch_lock = LATCH_LOCK
		s.dashes_left -= 1
		_go_airborne(s)
	s.stamina -= tuning.dash_cost
	_burst(s, way, _dash_speed(dt), _dash_ticks(dt), dt)


## A dash to wherever they look, that far in so many seconds. Only a way up takes them off the
## floor. It uses up nothing, because whatever they do it with has to rest.
func surge(s: MoveState, way: Vector3, metres: float, seconds: float, dt: float) -> void:
	_end_dash(s)
	if s.on_wall() and way.dot(s.wall_normal) < 0.0:
		way = way.slide(s.wall_normal).normalized()
	if s.on_ground() and way.dot(s.ground_normal) < UPWARD:
		way = _bend(way, s.ground_normal)
	else:
		s.latch_lock = LATCH_LOCK
		_go_airborne(s)
	var ticks := _ticks_in(seconds, dt)
	_burst(s, way, metres / (ticks * dt), ticks, dt)
	if s.mode == MoveState.Mode.AIR and way.y > 0.0:
		# After that nobody rises any faster than with a jump.
		s.dash_after = minf(s.dash_after, tuning.jump_speed() / s.velocity.y)


## Off they go, for that many ticks. The speed that they had, or at least that of a run, turns
## with them, and a bit more of it is there to stay.
func _burst(s: MoveState, way: Vector3, speed: float, ticks: int, dt: float) -> void:
	var before := maxf(s.flat_speed(), tuning.run_speed * s.pace)
	var gained := tuning.dash_boost * tuning.headroom(before, s.haste)
	speed = maxf(speed, before + gained)
	s.velocity = way * speed
	s.dash_after = (before + gained) / speed
	s.dash_left = (ticks - 0.5) * dt
	s.dash_buffer = 0.0
	s.diving = false
	happened.emit(Event.DASH, gained)


## A burst straight down. You keep your speed over the ground, and go on falling fast
## until you land. Only a wall you grab on purpose, a dash or a pad stops it.
func _try_dive(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if not cmd.dive_pressed or s.diving or s.on_ground() or s.stamina < tuning.dash_cost:
		return
	_end_dash(s)
	if s.mode != MoveState.Mode.AIR:
		_go_airborne(s)
	s.latch_lock = LATCH_LOCK
	s.coyote = 0.0
	s.velocity.y = minf(s.velocity.y, -tuning.dive_speed)
	s.diving = true
	s.dash_after = 1.0
	s.dash_left = (_dash_ticks(dt) - 0.5) * dt
	s.stamina -= tuning.dash_cost
	happened.emit(Event.DIVE, tuning.dive_speed)


## Whole ones, so that a dash goes just as far at any tick rate.
func _ticks_in(seconds: float, dt: float) -> int:
	return maxi(roundi(seconds / dt), 1)


func _dash_ticks(dt: float) -> int:
	return _ticks_in(tuning.dash_time, dt)


func _dash_speed(dt: float) -> float:
	return tuning.dash_length / (_dash_ticks(dt) * dt)


## Straight on, without gravity or steering. Only a wall you grab stops it, and the
## ground if it goes down.
func _dash(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	if s.mode == MoveState.Mode.AIR:
		_feel_for_wall(s, dt)
		_try_latch(s, cmd)
		if s.mode == MoveState.Mode.LATCH:
			_hang(s, dt)
			return

	if s.diving:
		_move(s, dt, Vector3.DOWN * maxf(_dash_speed(dt) + s.velocity.y, 0.0))
		if s.on_ground():
			_end_dash(s)
			return
	else:
		_move(s, dt)
		if s.on_ground():
			_follow_ground(s)
	s.dash_left -= dt
	if s.dash_left <= 0.0:
		s.dash_left = dt
		_end_dash(s)


## Takes back the speed that was only for the dash.
func _end_dash(s: MoveState) -> void:
	if s.dash_left > 0.0:
		s.velocity *= s.dash_after
		s.dash_left = 0.0


func _tire(s: MoveState, share: float) -> void:
	s.stamina = maxf(s.stamina - share, 0.0)


# --- Walls ----------------------------------------------------------------


## Notes any wall within reach, and the speed a kick off it could still use.
func _feel_for_wall(s: MoveState, dt: float) -> void:
	var normal := _nearest_wall(s.position)
	if normal == Vector3.ZERO:
		if s.wall_time > WALL_COYOTE:
			s.carried_speed = 0.0
		return
	s.wall_normal = normal
	s.wall_time = 0.0
	s.carried_speed = maxf(s.lasting(s.flat_speed()), s.carried_speed - CARRY_LOSS * dt)


func _nearest_wall(feet: Vector3) -> Vector3:
	var chest := feet + Vector3.UP * CHEST_HEIGHT
	var reach := RADIUS + tuning.wall_reach
	if not _is_near_something(chest, reach):
		return Vector3.ZERO
	var best := Vector3.ZERO
	for i in WALL_RAYS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WALL_RAYS)
		var found := _ray(chest, dir * reach, WORLD_LAYER)
		if not found.is_empty() and absf(found.normal.y) < WALL_TILT:
			reach = chest.distance_to(found.position)
			best = found.normal
	return _flat(best).normalized()


## Mostly there is nothing, and this finds out much sooner than all those rays.
func _is_near_something(chest: Vector3, reach: float) -> bool:
	if _reach.radius != reach:
		_reach.radius = reach
	_reach_params.transform.origin = chest
	return not _space.intersect_shape(_reach_params, 1).is_empty()


func _try_latch(s: MoveState, cmd: MoveCommand) -> void:
	if not cmd.latch or s.stamina < LEAST_GRIP or s.latch_lock > 0.0 or s.wall_time > 0.0:
		return
	if s.velocity.dot(s.wall_normal) > 1.0:
		return
	if _cast(s.position, Vector3.DOWN * LATCH_CLEARANCE, s.low):
		return
	_end_dash(s)
	s.mode = MoveState.Mode.LATCH
	s.latch_time = 0.0
	s.velocity = s.velocity.slide(s.wall_normal)
	happened.emit(Event.LATCH, s.carried_speed)


## Holding on: skid to a stop, hang, then slip once you are out of stamina.
func _hang(s: MoveState, dt: float) -> void:
	s.latch_time += dt
	_tire(s, dt / maxf(tuning.latch_time, dt))
	s.wall_time = 0.0
	if s.latch_time > tuning.latch_memory:
		s.carried_speed = maxf(s.carried_speed - CARRY_LOSS * dt, 0.0)

	if s.stamina > 0.0:
		# Momentum still carries you up the wall a little way.
		var grip := tuning.latch_grip * (0.5 if s.velocity.y > 0.0 else 1.0)
		s.velocity = s.velocity.move_toward(Vector3.ZERO, grip * dt)
	else:
		s.velocity = s.velocity.move_toward(Vector3.DOWN * SLIP_SPEED, SLIP_ACCEL * dt)

	_move(s, dt)
	if s.mode != MoveState.Mode.LATCH:
		return
	if _nearest_wall(s.position) == Vector3.ZERO:
		_let_go(s)
	elif _cast(s.position, -s.wall_normal * (tuning.wall_reach + 0.05), s.low):
		s.position += _hit.get_travel()


## Starts when you steer into a wall while flying along it, so hopping beside
## one is left alone.
func _try_wall_run(s: MoveState, cmd: MoveCommand) -> void:
	if s.mode != MoveState.Mode.AIR or s.wall_time > 0.0 or s.latch_lock > 0.0 or cmd.slide:
		return
	if s.stamina < LEAST_GRIP or tuning.wall_run_time <= 0.0 or s.diving:
		return
	var along := _flat(s.velocity).slide(s.wall_normal)
	if along.length() < WALL_RUN_MIN or s.velocity.dot(s.wall_normal) > 1.0:
		return
	if cmd.wish().dot(s.wall_normal) > -0.1 or not _pushes_along(s, cmd):
		return
	if not _can_run_on(s, along.normalized()) or _cast(s.position, Vector3.DOWN * LATCH_CLEARANCE, s.low):
		return

	var wall := Plane(s.wall_normal, s.position)
	if s.run_wall.normal.dot(wall.normal) < 0.9 or absf(s.run_wall.d - wall.d) > 0.6:
		s.run_wall = wall
		s.run_time = 0.0
	s.mode = MoveState.Mode.WALL_RUN
	s.velocity = along + Vector3.UP * s.velocity.y
	happened.emit(Event.WALL_RUN, s.carried_speed)


func _run_along_wall(s: MoveState, dt: float) -> void:
	s.run_time += dt
	_tire(s, dt / maxf(tuning.wall_run_time, dt))
	var climb := lerpf(WALL_RUN_CLIMB, -WALL_RUN_SINK, minf(s.run_time / WALL_RUN_ARC, 1.0))
	var pull := tuning.gravity if s.velocity.y > climb else WALL_RUN_GRIP

	s.carried_speed = maxf(s.carried_speed, tuning.wall_run_speed)
	var dir := _flat(s.velocity).slide(s.wall_normal).normalized()
	s.velocity = dir * move_toward(s.flat_speed(), s.carried_speed, WALL_RUN_ACCEL * dt)\
			+ Vector3.UP * move_toward(s.velocity.y, climb, pull * dt)

	_move(s, dt)
	if s.mode != MoveState.Mode.WALL_RUN:
		return
	var normal := _nearest_wall(s.position)
	if normal.dot(s.wall_normal) < 0.5 or s.flat_speed() < WALL_RUN_MIN:
		_go_airborne(s)
		return
	s.wall_normal = normal
	if s.stamina <= 0.0:
		_let_go(s)
	elif _cast(s.position, -normal * (tuning.wall_reach + 0.05), s.low):
		s.position += _hit.get_travel()


## Pushing the way the run goes, and not away from the wall.
func _pushes_along(s: MoveState, cmd: MoveCommand) -> bool:
	var dir := _flat(s.velocity).slide(s.wall_normal).normalized()
	return cmd.wish().dot(dir) > 0.25 and cmd.wish().dot(s.wall_normal) < 0.8


## A wall worth running on is flat, goes on ahead of you and is about your height.
func _can_run_on(s: MoveState, dir: Vector3) -> bool:
	var into := -s.wall_normal * (RADIUS + tuning.wall_reach + 0.1)
	for height: float in [0.3, 1.5]:
		var found := _ray(s.position + Vector3.UP * height + dir * 0.7, into, WORLD_LAYER)
		if found.is_empty() or found.normal.dot(s.wall_normal) < 0.95:
			return false
	return true


func _let_go(s: MoveState) -> void:
	s.latch_lock = LATCH_LOCK
	s.jump_buffer = 0.0
	_go_airborne(s)


func _try_kick(s: MoveState, cmd: MoveCommand) -> bool:
	if s.jump_buffer <= 0.0 or s.kicks_left <= 0 or s.wall_time > WALL_COYOTE:
		return false
	if s.mode == MoveState.Mode.AIR and _about_to_land(s):
		return false

	var normal := s.wall_normal
	var look := cmd.look()
	var ahead := cmd.kick_way()

	var speed := maxf(s.carried_speed, tuning.kick_speed)
	speed += tuning.kick_boost * tuning.headroom(speed, s.haste)
	var edge := _corner_timing(s)
	var edge_gain := tuning.edge_boost * edge * tuning.headroom(speed, s.haste)
	speed += edge_gain

	# Leave the way you want to go, but always at least a little away from the wall.
	# At a corner there is no wall left to push off, so keep going forward.
	var least_out := lerpf(KICK_MIN_OUT, 0.05, edge)
	var dir := ahead
	if ahead.dot(normal) < least_out:
		var along := ahead.slide(normal)
		if along.length() > 0.05:
			dir = along.normalized() * sqrt(1.0 - least_out * least_out) + normal * least_out
		else:
			dir = normal

	# Looking up turns some of that into height. Looking down takes nothing away.
	var up := maxf(look.y, 0.0)
	var kick := dir * speed * sqrt(1.0 - up * up)
	kick.y = tuning.kick_up + up * speed * 0.6

	# Straight into the wall, climb it instead of flying off backwards.
	var climbing := smoothstep(0.7, 0.95, -ahead.dot(normal))
	kick = kick.lerp(normal * CLIMB_OUT + Vector3.UP * tuning.climb_kick, climbing)
	kick.y = minf(maxf(kick.y, s.velocity.y + KICK_LIFT), maxf(KICK_MAX_RISE, s.velocity.y))
	s.velocity = kick

	s.kicks_left -= 1
	s.latch_lock = LATCH_LOCK
	s.jump_buffer = 0.0
	s.coyote = 0.0
	s.wall_time = 1.0
	s.carried_speed = 0.0
	_go_airborne(s)
	happened.emit(Event.KICK, s.flat_speed())
	if edge_gain > 0.0 and climbing < 0.5:
		_report_edge(edge, edge_gain)
	return true


## Close enough to the floor that a jump press should wait for the landing.
func _about_to_land(s: MoveState) -> bool:
	if s.velocity.y >= 0.0:
		return false
	return (_cast(s.position, Vector3.DOWN * -s.velocity.y * s.jump_buffer, s.low)
			and _face_normal(0).y >= WALKABLE)


# --- Grapple --------------------------------------------------------------


## Hangs a player on a line that pulls them to that point: that fast at most, that hard,
## and for so many seconds at most.
func hook_on(s: MoveState, at: Vector3, speed: float, pull: float, seconds: float) -> void:
	_end_dash(s)
	if s.on_ground():
		s.velocity.y = maxf(s.velocity.y, HOOK_LIFT)
	_go_airborne(s)
	s.mode = MoveState.Mode.HOOK
	s.latch_lock = LATCH_LOCK
	s.coyote = 0.0
	s.diving = false
	s.hook = at
	s.hook_over = Vector3.ZERO
	_look_for_edge(s)
	s.hook_speed = speed
	s.hook_pull = pull
	s.hook_left = seconds
	s.hook_blocked = 0.0


## If the line holds on to a wall right below its top and somebody fits up there, it takes
## them over the edge.
func _look_for_edge(s: MoveState) -> void:
	var way := (s.hook - _chest(s)).normalized()
	var wall := _ray(s.hook - way * HOOK_CLEAR, way * HOOK_CLEAR * 2.0, WORLD_LAYER)
	if wall.is_empty() or absf(wall.normal.y) > WALL_TILT:
		return
	var over := -_flat(wall.normal).normalized()
	var top := _ray(s.hook + over * RADIUS + Vector3.UP * HOOK_LEDGE, Vector3.DOWN * HOOK_LEDGE, WORLD_LAYER)
	if top.is_empty() or top.normal.y < WALKABLE or not has_room_at(top.position):
		return
	s.hook_over = over
	s.hook -= over * (RADIUS + HOOK_BEFORE)
	s.hook.y = top.position.y + HOOK_OVER + CHEST_HEIGHT


## They fly on with the speed they have.
func unhook(s: MoveState) -> void:
	if s.mode == MoveState.Mode.HOOK:
		_go_airborne(s)


## Pulled along by the line. The keys steer as in the air, which takes you around corners.
func _swing(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	var before := s.velocity.length()
	_steer_in_air(s, cmd, dt)
	var way := (s.hook - _chest(s)).normalized()
	var along := s.velocity.dot(way)
	var aside := s.velocity - way * along
	if cmd.move == Vector2.ZERO:
		aside *= exp(-HOOK_GUIDE * dt)
	s.velocity = aside + way * maxf(along, minf(along + s.hook_pull * dt, s.hook_speed))
	s.velocity.y -= tuning.gravity * HOOK_WEIGHT * dt
	# Whoever comes in faster stays that fast, but the line makes nobody faster than it is.
	s.velocity = s.velocity.limit_length(maxf(before, s.hook_speed))
	_move(s, dt)

	var left := s.hook - _chest(s)
	var is_free := _ray(_chest(s), left.normalized() * maxf(left.length() - HOOK_CLEAR, 0.0), WORLD_LAYER).is_empty()
	s.hook_blocked = 0.0 if is_free else s.hook_blocked + dt
	s.hook_left -= dt
	if _is_at_hook(s, left):
		_climb_on(s, left)
	elif s.hook_left <= 0.0 or s.hook_blocked > HOOK_CUT:
		_go_airborne(s)


## At the end of the line, or flying past it.
func _is_at_hook(s: MoveState, left: Vector3) -> bool:
	if left.length() > HOOK_REACHED:
		return false
	return s.hook_over == Vector3.ZERO or left.length() < HOOK_THERE or s.velocity.dot(left) < 0.0


## The line throws them over an edge. Without one, the speed into the wall takes them up, so
## they do not just run into it.
func _climb_on(s: MoveState, left: Vector3) -> void:
	_go_airborne(s)
	if s.hook_over != Vector3.ZERO:
		s.velocity += s.hook_over * maxf(HOOK_ONTO - s.velocity.dot(s.hook_over), 0.0)
		s.velocity.y = minf(s.velocity.y, HOOK_ONTO)
		return
	var wall := _ray(_chest(s), left.normalized() * (left.length() + HOOK_CLEAR), WORLD_LAYER)
	if wall.is_empty() or absf(wall.normal.y) > WALL_TILT:
		return
	var into := -s.velocity.dot(wall.normal)
	if into > 0.0:
		s.velocity += wall.normal * into
		s.velocity.y = maxf(s.velocity.y, minf(into, HOOK_CLIMB))


# --- Rails ----------------------------------------------------------------


## Whoever comes close enough to a rail through the air rides it, unless they hold the key to
## slide.
func _try_rail(s: MoveState, cmd: MoveCommand) -> bool:
	if s.rail_lock > 0.0 or cmd.slide or s.dash_left > 0.0:
		return false
	for i in _rails.size():
		var at := caught_at(_rails[i], s.position)
		if at < INF:
			_get_onto_rail(s, cmd, i, at, s.position - _rails[i].place(at))
			return true
	return false


## How many metres along a rail it catches somebody who has their feet there. INF if they are
## too far away.
static func caught_at(rail: ArenaRail, feet: Vector3) -> float:
	if not rail.may_catch(feet, RAIL_ABOVE):
		return INF
	var at := rail.nearest(feet)
	var off := feet - rail.place(at)
	if off.y < -RAIL_ABOVE or off.y > RAIL_BELOW or _flat(off).length() > RAIL_CATCH:
		return INF
	return at


## Where somebody on a rail is after that many seconds, or where it ends before that.
func ridden(s: MoveState, seconds: float) -> Vector3:
	var rail := _rails[s.rail]
	return rail.place(s.rail_at + s.velocity.dot(rail.way(s.rail_at)) * seconds)


## They keep the speed they have over the ground, whatever angle they come from.
func _get_onto_rail(s: MoveState, cmd: MoveCommand, number: int, at: float, off: Vector3) -> void:
	var way := _rails[number].way(at)
	var speed := maxf(s.flat_speed(), RAIL_LEAST)
	var heading := s.velocity.dot(way)
	if absf(heading) < speed * RAIL_CROSSING:
		heading = cmd.look().dot(way)
	_refresh_air_moves(s)
	s.mode = MoveState.Mode.RAIL
	s.rail = number
	s.rail_at = at
	s.rail_off = off
	s.velocity = way * (speed if heading >= 0.0 else -speed)
	s.thrown_with = cmd.move
	s.coyote = 0.0
	s.diving = false
	s.wall_time = 1.0
	s.carried_speed = 0.0
	happened.emit(Event.RAIL, speed)


## Jumping off keeps the speed, and a key takes them to that side. Timed right at the end of
## the rail it works like the edge of a ledge. The key to slide just lets them fall.
func _try_leave_rail(s: MoveState, cmd: MoveCommand) -> void:
	if cmd.slide_pressed:
		_go_airborne(s)
	elif s.jump_buffer > 0.0:
		var way := _flat(s.velocity).normalized()
		_jump(s, cmd, _edge_quality(_seconds_to_end(s)), false)
		s.velocity += cmd.wish().slide(way) * RAIL_ASIDE


func _seconds_to_end(s: MoveState) -> float:
	var rail := _rails[s.rail]
	var speed := s.velocity.dot(rail.way(s.rail_at))
	if rail.is_loop or absf(speed) < 1.0:
		return INF
	return (rail.length - s.rail_at if speed > 0.0 else s.rail_at) / absf(speed)


func _ride(s: MoveState, cmd: MoveCommand, dt: float) -> void:
	var rail := _rails[s.rail]
	var way := rail.way(s.rail_at)
	var speed := _speed_on_rail(s, cmd, way, dt)
	var next := s.rail_at + speed * dt
	s.rail_off = s.rail_off.move_toward(Vector3.ZERO, RAIL_SNAP * dt)
	var to := rail.place(next) + s.rail_off
	s.velocity = rail.way(next) * speed
	if rail.has_end_before(next):
		s.coyote = tuning.coyote_time
		s.left_sliding = false
		s.left_ledge = true
		_go_airborne(s)
		_move(s, dt)
	elif _cast(s.position, to - s.position, s.low):
		# Something stands on the rail.
		_go_airborne(s)
		_move(s, dt)
	else:
		s.position = to
		s.rail_at = rail.along(next)


## Along the rail, so it is negative on the way back.
func _speed_on_rail(s: MoveState, cmd: MoveCommand, way: Vector3, dt: float) -> float:
	var speed := s.velocity.dot(way)
	var heading := -1.0 if speed < 0.0 else 1.0
	if cmd.move != s.thrown_with:
		s.thrown_with = Vector2.ZERO
	var pushed := cmd.wish().dot(_flat(way).normalized()) * heading
	if pushed > 0.5:
		# From now on they can look around with that key held.
		s.thrown_with = cmd.move
	elif pushed < -0.5 and cmd.move != s.thrown_with:
		return speed - heading * RAIL_BRAKE * dt

	var fastest := maxf(absf(speed), tuning.soft_cap * s.haste)
	speed = clampf(speed - tuning.gravity * RAIL_WEIGHT * way.y * dt, -fastest, fastest)
	var pull := RAIL_PULL if absf(speed) < tuning.rail_speed or speed * heading < 0.0 else RAIL_DRAG
	return move_toward(speed, tuning.rail_speed * heading, pull * dt)


func _chest(s: MoveState) -> Vector3:
	return s.position + Vector3.UP * (CHEST_HEIGHT if not s.low else LOW_HEIGHT * 0.5)


# --- Gates ----------------------------------------------------------------


## Whoever goes through a gate goes on from its partner, turned the way that one is. The
## keys they hold mean the same as before if they turn their look by as much.
func _pass_gate(s: MoveState, before: Vector3) -> void:
	for gate in _gates:
		if not gate.is_crossed(before, s.position):
			continue
		var turn := gate.way_through().basis
		s.position = gate.far_side(s.position)
		s.velocity = turn * s.velocity
		s.dash_way = turn * s.dash_way
		s.ground_normal = turn * s.ground_normal
		_leave_place(s)
		s.turned = wrapf(s.turned + turn.get_euler().y, -PI, PI)
		last_gate = gate
		happened.emit(Event.GATE, s.lasting(s.flat_speed()))
		return


## They are somewhere else all at once, and whatever wall or line there was is far away.
func _leave_place(s: MoveState) -> void:
	if s.on_wall() or s.mode in [MoveState.Mode.HOOK, MoveState.Mode.RAIL]:
		_go_airborne(s)
	s.wall_time = 1.0
	s.carried_speed = 0.0
	s.run_wall = Plane()
	s.gates += 1


## Where somebody really is after a way that goes straight on, with any gate on it.
func beyond_gates(from: Vector3, to: Vector3) -> Vector3:
	for gate in _gates:
		if gate.is_crossed(from, to):
			return gate.far_side(to)
	return to


# --- Pads -----------------------------------------------------------------


## A pad works once each time you come onto it.
func _touch_pad(s: MoveState, cmd: MoveCommand) -> void:
	var found := _ray(s.position + Vector3.UP * 0.2, Vector3.DOWN * (0.2 + PAD_CATCH), PAD_LAYER)
	if found.is_empty():
		s.on_pad = false
	elif not s.on_pad and not s.on_wall():
		last_pad = found.collider
		_end_dash(s)
		match last_pad.kind:
			ArenaPad.Kind.JUMP:
				_throw_up(s, found.position.y)
			ArenaPad.Kind.SPEED:
				_speed_up(s, cmd)
			ArenaPad.Kind.LAUNCH:
				_launch(s, cmd)


func _throw_up(s: MoveState, pad_height: float) -> void:
	s.on_pad = true
	# The top of the flight is the same wherever you were caught.
	var rise := pad_height + tuning.pad_height - s.position.y
	s.velocity.y = maxf(s.velocity.y, tuning.speed_to_reach(rise))
	_take_off(s)
	happened.emit(Event.JUMP_PAD, s.velocity.y)


## Off to where the pad points, whichever way and however fast they came. The keys that took
## them onto it would only brake the flight.
func _launch(s: MoveState, cmd: MoveCommand) -> void:
	s.on_pad = true
	var time := last_pad.flight
	s.velocity = (last_pad.landing() - s.position) / time + Vector3.UP * tuning.gravity * time * 0.5
	_take_off(s)
	s.thrown_with = cmd.move
	happened.emit(Event.LAUNCH, s.velocity.length())


func _take_off(s: MoveState) -> void:
	s.jump_buffer = 0.0
	s.coyote = 0.0
	_refresh_air_moves(s)
	_go_airborne(s)


func _speed_up(s: MoveState, cmd: MoveCommand) -> void:
	var dir := _flat(s.velocity)
	if dir.length() < 0.5:
		dir = cmd.wish()
	if dir == Vector3.ZERO:
		return # It waits until you move.
	s.on_pad = true
	s.glide = tuning.tile_glide
	var gained := tuning.tile_boost * tuning.headroom(s.flat_speed(), s.haste)
	s.velocity += dir.slide(s.ground_normal).normalized() * gained
	happened.emit(Event.SPEED_TILE, gained)


# --- Edge timing ----------------------------------------------------------


## 1 for a perfectly timed edge, less further away, 0 outside the window.
func _edge_quality(seconds_off: float) -> float:
	if seconds_off > tuning.edge_window:
		return 0.0
	var span := maxf(tuning.edge_window - tuning.edge_perfect, 0.0001)
	var error := clampf((seconds_off - tuning.edge_perfect) / span, 0.0, 1.0)
	return lerpf(1.0, EDGE_WORST, error)


func _report_edge(quality: float, gained: float) -> void:
	happened.emit(Event.PERFECT_EDGE if quality >= 1.0 else Event.EDGE, gained)


## How well a jump right now is timed to the lip of a ledge ahead.
func _ledge_timing(s: MoveState) -> float:
	var speed := s.flat_speed()
	if speed < EDGE_MIN_SPEED:
		return 0.0
	var dir := _flat(s.velocity).normalized()
	# Feet leave the ledge once the whole body has passed the lip.
	var farthest := speed * tuning.edge_window - RADIUS

	# Walk a probe along the floor, starting under the trailing edge of the body.
	var at := -RADIUS
	var height := s.position.y
	while at < farthest:
		var next := minf(at + 0.1, farthest)
		var from := Vector3(s.position.x, height + 0.5, s.position.z)
		if at > 0.0 and not _ray(from + dir * at, dir * (next - at)).is_empty():
			return 0.0
		var below := _ray(from + dir * next, Vector3.DOWN * (0.5 + tuning.edge_min_drop))
		if below.is_empty():
			var lip := (at + next) * 0.5
			return _edge_quality(maxf(lip + RADIUS, 0.0) / speed)
		height = below.position.y
		at = next
	return 0.0


## How well a kick right now is timed to the vertical end of the wall.
func _corner_timing(s: MoveState) -> float:
	var speed := s.flat_speed()
	if speed < EDGE_MIN_SPEED:
		return 0.0
	var dir := _flat(s.velocity).slide(s.wall_normal).normalized()
	var chest := s.position + Vector3.UP * CHEST_HEIGHT
	var into := -s.wall_normal * (RADIUS + tuning.wall_reach + 0.2)
	var window := speed * tuning.edge_window

	# Look for the spot where the wall stops, from just behind to just ahead.
	var at := -window
	var on_wall := not _ray(chest + dir * at, into, WORLD_LAYER).is_empty()
	while at < window:
		var next := minf(at + 0.1, window)
		var still := not _ray(chest + dir * next, into, WORLD_LAYER).is_empty()
		if on_wall and not still:
			var corner := (at + next) * 0.5
			if corner > 0.0 and not _ray(chest, dir * (corner + RADIUS), WORLD_LAYER).is_empty():
				return 0.0
			return _edge_quality(absf(corner) / speed)
		on_wall = still
		at = next
	return 0.0


# --- Collision ------------------------------------------------------------


## Moves by velocity, sliding along whatever is in the way, and lands if it
## comes down on something walkable.
##
## The burst only takes you further. It is over at the end of the tick and does not make
## a landing any harder.
func _move(s: MoveState, dt: float, burst := Vector3.ZERO) -> void:
	var grounded := s.on_ground()
	var wanted := s.velocity
	var motion := (wanted + burst) * dt
	var planes: Array[Vector3] = []
	var floor_normal := Vector3.ZERO
	var impact := 0.0

	for bump in MAX_BUMPS:
		if motion.length_squared() < 1e-9:
			break
		var blocked := _cast(s.position, motion, s.low)
		s.position += _hit.get_travel()
		if not blocked:
			break
		motion = _hit.get_remainder()

		var walls: Array[Vector3] = []
		var floors: Array[Vector3] = []
		for i in _hit.get_collision_count():
			var normal := _hit.get_collision_normal(i)
			if motion.dot(normal) >= 0.0:
				continue
			if normal.y >= WALKABLE:
				floors.append(_face_normal(i))
			elif grounded and _flat(normal).length() > 0.1:
				walls.append(_flat(normal).normalized())
			else:
				walls.append(normal)

		if not walls.is_empty():
			var top := _step_over(s, motion, STEP_HEIGHT if grounded else LIP_HEIGHT)
			if top != Vector3.ZERO:
				# Still rising: carry on over the top instead of landing on it.
				if not grounded and wanted.y <= 1.0:
					floor_normal = top
					planes.append(top)
				break
			planes.append_array(walls)

		for normal in floors:
			if grounded:
				# The floor bends up into a ramp: follow it without losing speed.
				wanted = _bend(wanted, normal)
				motion = _bend(motion, normal)
			else:
				floor_normal = normal
				impact = maxf(impact, -s.velocity.dot(normal))
				planes.append(normal)
		motion = _clip(motion, planes)

	if not planes.is_empty():
		s.velocity = _clip(wanted, planes)
		if s.velocity.dot(wanted) <= 0.0:
			s.velocity = Vector3.ZERO
		var lost := s.lasting(_flat(wanted).length() - s.flat_speed())
		if lost > BUMP:
			happened.emit(Event.BUMP, lost)
	else:
		s.velocity = wanted

	# A line that pulls them also pulls them over the floor.
	if floor_normal != Vector3.ZERO and s.mode != MoveState.Mode.HOOK:
		_land(s, floor_normal, s.lasting(impact))


## Lifts the player over a low obstacle. Returns the normal of the surface they
## now stand on, or zero if there was nothing to step onto.
func _step_over(s: MoveState, motion: Vector3, height: float) -> Vector3:
	var flat := _flat(motion)
	if flat.length_squared() < 1e-10:
		return Vector3.ZERO
	var reach := flat.normalized() * maxf(flat.length(), STEP_REACH)

	_cast(s.position, Vector3.UP * height, s.low)
	var lift := _hit.get_travel()
	_cast(s.position + lift, reach, s.low)
	var across := _hit.get_travel()
	if _flat(across).length() < reach.length() * 0.5:
		return Vector3.ZERO
	if not _cast(s.position + lift + across, Vector3.DOWN * (lift.y + 0.02), s.low):
		return Vector3.ZERO
	var settled := s.position + lift + across + _hit.get_travel()
	var normal := _face_normal(0)
	if normal.y < WALKABLE or settled.y < s.position.y + 0.002:
		return Vector3.ZERO
	s.position = settled
	return normal


## Sweeps the player's hull. The result is left in _hit.
func _cast(from: Vector3, motion: Vector3, low: bool) -> bool:
	_cast_params.from = Transform3D(Basis.IDENTITY, from)
	_cast_params.motion = motion
	var probe := _low_probe if low else _stand_probe
	return PhysicsServer3D.body_test_motion(probe, _cast_params, _hit)


func _ray(from: Vector3, motion: Vector3, mask := WORLD_LAYER | BOUNDS_LAYER) -> Dictionary:
	_ray_params.from = from
	_ray_params.to = from + motion
	_ray_params.collision_mask = mask
	return _space.intersect_ray(_ray_params)


## Normal of the surface that was hit. Where the rim of the hull rests on an
## edge the physics engine reports a slanted normal, so ask the face itself.
func _face_normal(index: int) -> Vector3:
	var normal := _hit.get_collision_normal(index)
	if normal.y < 0.1 or normal.y > 0.999:
		return normal
	var point := _hit.get_collision_point(index)
	var inward := -_flat(normal).normalized() * 0.04
	var face := _ray(point + inward + Vector3.UP * 0.1, Vector3.DOWN * 0.3)
	if not face.is_empty() and face.normal.y > normal.y:
		return face.normal
	return normal


func _make_probe(space: RID, height: float) -> RID:
	# A cylinder rather than a capsule: its flat bottom gives ledges a crisp lip.
	var shape := PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(shape, {"radius": RADIUS, "height": height})
	_shapes.append(shape)
	var probe := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(probe, PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_add_shape(
			probe, shape, Transform3D(Basis.IDENTITY, Vector3.UP * height * 0.5))
	PhysicsServer3D.body_set_collision_layer(probe, 0)
	PhysicsServer3D.body_set_collision_mask(probe, WORLD_LAYER | BOUNDS_LAYER)
	PhysicsServer3D.body_set_space(probe, space)
	return probe


# --- Vector helpers -------------------------------------------------------


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Turns v onto a surface, keeping its full length.
static func _bend(v: Vector3, normal: Vector3) -> Vector3:
	return v.slide(normal).normalized() * v.length()


## Rotates v around axis towards target by at most max_degrees.
static func _turn(v: Vector3, target: Vector3, axis: Vector3, max_degrees: float) -> Vector3:
	if v.length_squared() < 0.01 or target.length_squared() < 0.0001:
		return v
	var limit := deg_to_rad(max_degrees)
	return v.rotated(axis, clampf(v.signed_angle_to(target, axis), -limit, limit))


## Removes the parts of v that point into any of the planes.
static func _clip(v: Vector3, planes: Array[Vector3]) -> Vector3:
	if _clears(v, planes):
		return v
	for plane in planes:
		var clipped := v.slide(plane)
		if _clears(clipped, planes):
			return clipped
	# Wedged between two planes: the only way left is along their crease.
	for i in planes.size():
		for j in i:
			var crease := planes[i].cross(planes[j])
			if crease.length_squared() > 0.0001:
				var along := v.project(crease)
				if _clears(along, planes):
					return along
	return Vector3.ZERO


static func _clears(v: Vector3, planes: Array[Vector3]) -> bool:
	for plane in planes:
		if v.dot(plane) < -0.0001:
			return false
	return true
