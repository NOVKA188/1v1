class_name Friend
extends Fighter
## Somebody who plays on another PC. The game over there moves them, decides what
## their shots hit and knows their health. This one shows what it hears of that.

## A shot from here hit them. Their game has to take it from their health.
signal struck(hit: Hit)

var playback := Playback.new()
## They are not ready to play, or not here yet.
var is_away := true

var _is_beyond := false


func _ready() -> void:
	super()
	# So that whatever they say first counts as new.
	life = -1


func _physics_process(delta: float) -> void:
	var now := playback.step(delta)
	if now == null:
		return
	is_away = now.away
	guns.fire_wait[guns.current] = maxf(guns.fire_wait[guns.current] - delta, 0.0)
	guns.load_left = maxf(guns.load_left - delta, 0.0)
	if now.life != life:
		life = now.life
		_handler.refill(guns)
		down = false
		_follow(now)
		reset_physics_interpolation()
		spawned.emit()
	elif not down:
		var looked := yaw
		var was_beyond := _is_beyond
		_follow(now)
		if _is_beyond != was_beyond:
			reset_physics_interpolation()
			passed_gate.emit(angle_difference(looked, yaw))


func _decide(_delta: float) -> void:
	pass


func decides_hits() -> bool:
	return false


func start_over(_held := 0.0) -> void:
	pass


func heal(_amount: float) -> bool:
	return false


func take(hit: Hit) -> void:
	if down or hit.shooter == self:
		return
	struck.emit(hit)
	was_hit.emit(hit)
	hit.shooter.landed_hit.emit(self, hit)


func show_shot(which: int, number: int, from: Vector3, way: Vector3, is_heavy: bool, how_close: float) -> void:
	_hold(which)
	guns.stop_loading()
	guns.fire_wait[which] = 1.0 / arsenal[which].fire_rate
	guns.is_heavy = is_heavy
	zoomed = how_close
	arsenal[which].shoot(self, from, way, number)
	fired.emit(arsenal[which])


func show_loading(which: int, loaded: int, goes_on: bool) -> void:
	_hold(which)
	guns.loaded[which] = loaded
	guns.is_loading = goes_on
	guns.load_left = arsenal[which].reload_time


func show_burst(number: int, at: Vector3) -> void:
	for shot: Projectile in get_tree().get_nodes_in_group(Projectile.GROUP):
		if shot.shooter == self and shot.number == number and not shot.is_queued_for_deletion():
			shot.go_off(at)


func show_knife(is_wind_up: bool) -> void:
	_hold(arsenal.find_custom(func(each: Gun) -> bool: return each is Karambit))
	if is_wind_up:
		wound_up.emit()
	else:
		twirled.emit()


func show_move(event: PlayerMover.Event, amount: float) -> void:
	if event in PlayerMover.PAD_EVENTS:
		var pads := get_tree().get_nodes_in_group(ArenaPad.GROUP)
		pads.sort_custom(func(a: ArenaPad, b: ArenaPad) -> bool:
			return a.global_position.distance_to(position) < b.global_position.distance_to(position))
		if pads:
			pads[0].react()
	elif event == PlayerMover.Event.GATE:
		var gate := _nearest_gate()
		if gate:
			gate.react()
	happened.emit(event, amount)


func _nearest_gate() -> ArenaGate:
	var nearest: ArenaGate = null
	for gate in ArenaGate.in_space(get_world_3d().space):
		if nearest == null or (gate.global_position.distance_to(position)
				< nearest.global_position.distance_to(position)):
			nearest = gate
	return nearest


func _follow(now: Snapshot) -> void:
	state.position = now.position
	state.velocity = now.velocity
	state.mode = now.mode
	state.low = now.low
	state.ground_normal = now.normal if state.on_ground() else Vector3.UP
	state.wall_normal = now.normal
	yaw = now.yaw
	pitch = now.pitch
	steps = now.steps
	health = now.health
	is_revealed = now.revealed
	position = state.position
	_is_beyond = now.is_beyond
	_hold(now.gun)


func _hold(which: int) -> void:
	if which != guns.current and which < arsenal.size():
		guns.last = guns.current
		guns.current = which
		guns.stop_loading()
		swapped.emit(gun())
