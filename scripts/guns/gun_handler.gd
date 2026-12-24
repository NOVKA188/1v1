class_name GunHandler
extends RefCounted
## Works a fighter's guns for one tick: step(state, command, dt).
##
## All guns reload by themselves while you do not fire them, also the ones you
## are not holding, so swapping guns pays off.

signal fired(gun: Gun, number: int)
signal swapped(gun: Gun)
## The trigger was pulled, but nothing is loaded.
signal clicked
## A heavy strike has begun and lands in a moment.
signal wound_up
## The karambit spins around the finger, just for show.
signal twirled

const SWAP_TIME := 0.22
const TWIRL_TIME := 1.6
## Time between clicks of an empty gun.
const CLICK_TIME := 0.3

var guns: Array[Gun]


func _init(all_guns: Array[Gun]) -> void:
	guns = all_guns


## Fills every gun. The one in hand stays.
func refill(s: GunState) -> void:
	s.loaded.clear()
	s.fire_wait.clear()
	s.load_wait.clear()
	s.raise_left = 0.0
	s.strike_wait = 0.0
	s.twirl_left = 0.0
	for gun in guns:
		s.loaded.append(gun.shots)
		s.fire_wait.append(0.0)
		s.load_wait.append(0.0)


func step(s: GunState, cmd: GunCommand, dt: float) -> void:
	for i in guns.size():
		s.fire_wait[i] = maxf(s.fire_wait[i] - dt, 0.0)
		_load(s, i, dt)
	s.raise_left = maxf(s.raise_left - dt, 0.0)
	s.twirl_left = maxf(s.twirl_left - dt, 0.0)

	if cmd.choose >= 0 and cmd.choose < guns.size() and cmd.choose != s.current:
		s.last = s.current
		s.current = cmd.choose
		s.raise_left = SWAP_TIME
		s.strike_wait = 0.0
		s.twirl_left = 0.0
		swapped.emit(guns[s.current])

	var knife := guns[s.current] as Karambit
	if cmd.reload and knife == null and not cmd.fire:
		s.load_wait[s.current] = minf(s.load_wait[s.current], guns[s.current].reload_time)

	# Half a tick early is closer to the right moment than half a tick late.
	var is_ready := s.raise_left <= 0.0 and s.fire_wait[s.current] <= dt * 0.5
	if s.strike_wait > 0.0:
		s.strike_wait -= dt
		if s.strike_wait <= dt * 0.5:
			s.strike_wait = 0.0
			_fire(s)
	elif is_ready and cmd.fire:
		_pull_trigger(s)
	elif is_ready and cmd.second and knife:
		_wind_up(s, knife)
	elif is_ready and cmd.reload and knife and s.twirl_left == 0.0:
		s.twirl_left = TWIRL_TIME
		twirled.emit()


func _pull_trigger(s: GunState) -> void:
	var gun := guns[s.current]
	if s.loaded[s.current] <= 0:
		s.fire_wait[s.current] = CLICK_TIME
		clicked.emit()
		return
	if not gun is Karambit:
		s.loaded[s.current] -= 1
		s.load_wait[s.current] = gun.reload_pause + gun.reload_time
	s.is_heavy = false
	s.fire_wait[s.current] = 1.0 / gun.fire_rate
	_fire(s)


## A heavy strike lands after a moment.
func _wind_up(s: GunState, knife: Karambit) -> void:
	s.is_heavy = true
	s.fire_wait[s.current] = maxf(knife.heavy_pause, knife.heavy_delay)
	s.strike_wait = knife.heavy_delay
	s.twirl_left = 0.0
	wound_up.emit()
	if s.strike_wait == 0.0:
		_fire(s)


func _fire(s: GunState) -> void:
	s.fired += 1
	s.twirl_left = 0.0
	fired.emit(guns[s.current], s.fired)


func _load(s: GunState, i: int, dt: float) -> void:
	var gun := guns[i]
	if s.loaded[i] >= gun.shots:
		s.loaded[i] = gun.shots
		return
	s.load_wait[i] -= dt
	while s.load_wait[i] <= 0.0 and s.loaded[i] < gun.shots:
		s.loaded[i] += 1
		s.load_wait[i] += gun.reload_time
