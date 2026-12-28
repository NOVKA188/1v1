class_name Friend
extends Fighter
## Somebody whose game is another one: a friend, or a fighter that the computer moves on
## a friend's PC. The game over there moves them, decides what their shots hit and knows
## their health. This one shows what it hears of that.

## A shot from here hit them. Their game has to take it from their health.
signal struck(hit: Hit)

## Word from them can be this much later than the ping says, because it waits for the next
## tick here and there. And nobody waits longer than that for it. Both in seconds.
const LATE := 0.05
const PATIENCE := 0.3

## The name they chose. It can be empty.
var title := ""
## Otherwise it is one of the computer's.
var is_person := true
var playback := Playback.new()
## Seconds to their game and back.
var ping := 0.0
## They are not ready to play, or not here yet.
var is_away := true

var _is_beyond := false
## They were put there, but the pictures from their game do not show that yet. Until then
## they are seen standing there, for so many seconds at most. INF if the pictures are right.
var _put_there := Vector3.INF
var _put_left := 0.0


func _ready() -> void:
	super()
	# So that whatever they say first counts as new.
	life = -1


func _physics_process(delta: float) -> void:
	var now := playback.step(delta)
	if now == null:
		return
	is_away = now.away
	_wait_on(delta)
	if _is_new(now.life):
		_follow(now)
		_begin(now.life)
	elif not down:
		_go_on(now)


## Their game knows better, but until the next news this is how it goes on.
func _wait_on(delta: float) -> void:
	var sooner := delta * pace()
	for use in uses.running:
		use.seconds += delta
		if use.ability is Overdrive:
			sooner *= use.ability.hands
	guns.fire_wait[guns.current] = maxf(guns.fire_wait[guns.current] - sooner, 0.0)
	guns.load_left = maxf(guns.load_left - sooner, 0.0)
	guns.twirl_left = maxf(guns.twirl_left - delta, 0.0)
	guns.swing_left = maxf(guns.swing_left - delta, 0.0)
	_put_left -= delta


func _decide(_delta: float) -> void:
	pass


func decides_hits() -> bool:
	return false


## Without a bat, there is nothing to wait for.
func takes_to_answer() -> float:
	return minf(ping + LATE, PATIENCE) if gun() is BaseballBat else 0.0


func start_over(_held := 0.0) -> void:
	pass


## They died in that life of theirs. They are shown a moment late, so it may be one that
## nobody here has seen yet. After a break in the connection, it may be long over.
func die_in(which: int, hit: Hit) -> void:
	if _is_new(which):
		_begin(which)
	if which == life:
		die(hit)
	else:
		died.emit(hit)


func heal(_amount: float) -> bool:
	return false


func restock(_most: int) -> bool:
	return false


func take(hit: Hit) -> void:
	if down or is_safe() or hit.shooter == self:
		return
	struck.emit(hit)
	if hit.ability:
		hit.ability.touch(self, hit)
	was_hit.emit(hit)
	hit.shooter.landed_hit.emit(self, hit)


## Their game puts them there, too, but it takes a moment until that can be seen here.
func put_at(place: Vector3, _turn := 0.0, _lift := 0.0) -> void:
	_put_there = place
	_put_left = ping + PATIENCE
	state.position = place
	position = place
	reset_physics_interpolation()
	passed_gate.emit(0.0)


func show_shot(which: int, number: int, from: Vector3, way: Vector3, is_heavy: bool, how_close: float,
		bullets: int) -> void:
	_hold(which)
	guns.stop_loading()
	guns.stop_showing_off()
	guns.fire_wait[which] = 1.0 / arsenal[which].fire_rate
	guns.is_heavy = is_heavy
	guns.swing_left = arsenal[which].swing_time + LATE if arsenal[which] is BaseballBat else 0.0
	guns.burst = clampi(bullets, 1, Revolver.CHAMBERS)
	zoomed = how_close
	shot_left.emit(number, from, way)
	arsenal[which].shoot(self, from, way, number)
	fired.emit(arsenal[which])


func show_loading(which: int, loaded: int, goes_on: bool) -> void:
	_hold(which)
	guns.loaded[which] = loaded
	guns.is_loading = goes_on
	guns.stop_showing_off()
	guns.load_left = arsenal[which].reload_time
	load_changed.emit()


func show_burst(number: int, at: Vector3) -> void:
	var shot := _shot_of(self, number)
	if shot:
		# Somebody may have turned it around here, but in their game it went off before that.
		shot.shooter = self
		shot.number = number
		shot.go_off(at)


## They turned that shot around, unless it has gone off here already.
func show_turn(from: Fighter, number: int, new_number: int, at: Vector3, velocity: Vector3) -> void:
	var shot := _shot_of(from, number)
	if shot:
		_turn(shot, new_number, at, velocity)


func _shot_of(who: Fighter, number: int) -> Projectile:
	for shot: Projectile in Nearby.all(Projectile.GROUP, self):
		if shot.is_from(who, number) and not shot.is_queued_for_deletion():
			return shot
	return null


## All that they have picked by now. Unless this comes late, or once more, the last one is new.
func show_cards(numbers: PackedInt32Array) -> void:
	var is_next := numbers.size() == cards.size() + 1
	cards = numbers
	if is_next:
		picked.emit(numbers[-1])


func show_ability(number: int, from: Vector3, to: Vector3) -> void:
	show_end_of_ability(number, from, false)
	var use := AbilityUse.new(from, to)
	use.number = number
	_powers.begin(use)


func show_end_of_ability(number: int, at: Vector3, landed: bool) -> void:
	var use := uses.use_of(number)
	if use:
		stop_using(use, at, landed)


## They wind up with a blade, or show off whatever they hold.
func show_gesture(is_wind_up: bool, which := guns.current) -> void:
	_hold(which)
	if not is_wind_up:
		guns.twirl_left = gun().trick_time
		twirled.emit()
	elif gun() is Blade:
		wound_up.emit()


func show_move(event: PlayerMover.Event, amount: float) -> void:
	if event in PlayerMover.PAD_EVENTS:
		var pads := Nearby.all(ArenaPad.GROUP, self)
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


## Whether that life comes after the one that is shown. They count up to 255 and then
## start over.
func _is_new(which: int) -> bool:
	return life < 0 or ((which - life) & 255) in range(1, 128)


func _begin(which: int) -> void:
	life = which
	# Somebody may have changed what cards do.
	_use_cards()
	_powers.stop_all()
	uses.reset(abilities.size())
	_handler.refill(guns)
	down = false
	reset_physics_interpolation()
	spawned.emit()


## In the same life, but maybe behind another gate.
func _go_on(now: Snapshot) -> void:
	var looked := yaw
	var was_beyond := _is_beyond
	var was_put := _put_there != Vector3.INF
	_follow(now)
	if _is_beyond != was_beyond or (was_put and _put_there == Vector3.INF):
		reset_physics_interpolation()
		passed_gate.emit(angle_difference(looked, yaw))


func _follow(now: Snapshot) -> void:
	if now.is_beyond != _is_beyond or _put_left <= 0.0 or _is_new(now.life):
		_put_there = Vector3.INF
	var is_put := _put_there != Vector3.INF
	state.position = _put_there if is_put else now.position
	state.velocity = Vector3.ZERO if is_put else now.velocity
	state.mode = now.mode
	state.low = now.low
	state.ground_normal = now.normal if state.on_ground() else Vector3.UP
	state.wall_normal = now.normal
	yaw = now.yaw
	pitch = now.pitch
	steps = now.steps
	health = now.health
	is_revealed = now.revealed
	zoomed = now.zoomed
	position = state.position
	_is_beyond = now.is_beyond
	_hold(now.gun)
	# Their shot is heard of before the last pictures of it getting ready.
	guns.charged = now.charged if gun() is Revolver and guns.fire_wait[guns.current] <= 0.0 else 0
	if guns.charged > 0 or (zoomed > 0.0 and not gun() is Blade):
		guns.stop_showing_off()


func _hold(which: int) -> void:
	if which != guns.current and which < arsenal.size():
		guns.last = guns.current
		guns.current = which
		guns.stop_loading()
		guns.stop_showing_off()
		guns.swing_left = 0.0
		swapped.emit(gun())
