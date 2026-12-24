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

const SWAP_TIME := 0.22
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
	for gun in guns:
		s.loaded.append(gun.shots)
		s.fire_wait.append(0.0)
		s.load_wait.append(0.0)


func step(s: GunState, cmd: GunCommand, dt: float) -> void:
	for i in guns.size():
		s.fire_wait[i] = maxf(s.fire_wait[i] - dt, 0.0)
		_load(s, i, dt)
	s.raise_left = maxf(s.raise_left - dt, 0.0)

	if cmd.choose >= 0 and cmd.choose < guns.size() and cmd.choose != s.current:
		s.last = s.current
		s.current = cmd.choose
		s.raise_left = SWAP_TIME
		swapped.emit(guns[s.current])

	if cmd.reload:
		s.load_wait[s.current] = minf(s.load_wait[s.current], guns[s.current].reload_time)

	# Half a tick early is closer to the right moment than half a tick late.
	if cmd.fire and s.raise_left <= 0.0 and s.fire_wait[s.current] <= dt * 0.5:
		_pull_trigger(s)


func _pull_trigger(s: GunState) -> void:
	var gun := guns[s.current]
	if s.loaded[s.current] <= 0:
		s.fire_wait[s.current] = CLICK_TIME
		clicked.emit()
		return
	s.loaded[s.current] -= 1
	s.fire_wait[s.current] = 1.0 / gun.fire_rate
	s.load_wait[s.current] = gun.reload_pause + gun.reload_time
	s.fired += 1
	fired.emit(gun, s.fired)


func _load(s: GunState, i: int, dt: float) -> void:
	var gun := guns[i]
	if s.loaded[i] >= gun.shots:
		s.loaded[i] = gun.shots
		return
	s.load_wait[i] -= dt
	while s.load_wait[i] <= 0.0 and s.loaded[i] < gun.shots:
		s.loaded[i] += 1
		s.load_wait[i] += gun.reload_time
