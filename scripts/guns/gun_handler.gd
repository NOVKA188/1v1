class_name GunHandler
extends RefCounted
## Works a fighter's guns for one tick: step(state, command, dt).
##
## Only the gun in hand can be loaded, and it cannot fire meanwhile. Most guns get a new
## magazine: whatever was left in the old one is gone, and whoever puts the gun away
## too early comes back to an empty one. Others take their shots one by one, and a click
## breaks that off and fires at once. If nothing is in them yet, it is forgotten. So it pays
## off to swap guns, and to load while nobody is around.
##
## A revolver only fires once the trigger is let go. Until then, more and more of its
## bullets get ready, and all of them leave at once.
##
## Where shots are scarce, nothing is gone: what was left in a magazine is put away for later.
## But once a gun has none left at all, there is nothing to load it with.

signal fired(gun: Gun, number: int)
signal swapped(gun: Gun)
## The trigger was pulled, but the gun is being loaded, or there is nothing left for it.
signal clicked
## Loading began or ended, or one more shot is in.
signal load_changed
## A heavy strike has begun and lands in a moment.
signal wound_up
## A gun or a blade is shown off.
signal twirled

const SWAP_TIME := 0.22

var guns: Array[Gun]


func _init(all_guns: Array[Gun]) -> void:
	guns = all_guns


## Fills every gun, and there is no end to the shots for it. The one in hand stays.
func refill(s: GunState) -> void:
	s.loaded.clear()
	s.spare.clear()
	s.fire_wait.clear()
	s.spare_wait.clear()
	s.raise_left = 0.0
	s.strike_wait = 0.0
	s.swing_left = 0.0
	s.stop_showing_off()
	s.stop_loading()
	for gun in guns:
		s.loaded.append(gun.shots)
		s.spare.append(GunState.ENDLESS)
		s.fire_wait.append(0.0)
		s.spare_wait.append(gun.reload_time)


## From now on shots are scarce: there are only so many boxes more for each gun.
func ration(s: GunState, boxes: int) -> void:
	for i in guns.size():
		s.spare[i] = guns[i].in_a_box * boxes


## One more box for each of these guns, but nobody can carry more than that many. Returns
## whether that was of any use.
func restock(s: GunState, which: Array[int], most: int) -> bool:
	var was_useful := false
	for i in which:
		var room := guns[i].in_a_box * most - s.spare[i]
		if not guns[i] is Blade and s.spare[i] != GunState.ENDLESS and room > 0:
			s.spare[i] += mini(guns[i].in_a_box, room)
			was_useful = true
	return was_useful


## They have both hands full, so nothing happens but that time passes. Returns whether they want a
## gun instead: its key takes that one, and a click the last one.
func rest(s: GunState, cmd: GunCommand, dt: float) -> bool:
	_let_time_pass(s, dt)
	var wants_gun := cmd.fire and not s.was_pulled
	s.was_pulled = cmd.fire
	if cmd.choose >= 0 and cmd.choose < guns.size():
		wants_gun = true
		if cmd.choose != s.current:
			s.last = s.current
			s.current = cmd.choose
	return wants_gun


func _let_time_pass(s: GunState, dt: float) -> void:
	for i in guns.size():
		s.fire_wait[i] = maxf(s.fire_wait[i] - dt, 0.0)
		s.loaded[i] = mini(s.loaded[i], guns[i].shots)
	s.raise_left = maxf(s.raise_left - dt, 0.0)


func step(s: GunState, cmd: GunCommand, dt: float) -> void:
	s.twirl_left = maxf(s.twirl_left - dt, 0.0)
	s.swing_left = maxf(s.swing_left - dt, 0.0)
	dt *= cmd.haste
	_let_time_pass(s, dt)
	if cmd.has_spare_hands:
		_load_the_others(s, dt)

	if cmd.choose >= 0 and cmd.choose < guns.size() and cmd.choose != s.current:
		s.last = s.current
		s.current = cmd.choose
		s.raise_left = SWAP_TIME
		s.drop_everything()
		swapped.emit(guns[s.current])

	# Half a tick early is closer to the right moment than half a tick late.
	var is_ready := s.raise_left <= 0.0 and s.fire_wait[s.current] <= dt * 0.5
	var blade := guns[s.current] as Blade
	if blade:
		_handle_blade(s, blade, cmd, is_ready, dt)
	else:
		_handle_gun(s, guns[s.current], cmd, is_ready, dt)
	s.was_pulled = cmd.fire


## Each of them takes as long as it would in their hands.
func _load_the_others(s: GunState, dt: float) -> void:
	for i in guns.size():
		if i == s.current or not s.can_load(i, guns[i]):
			s.spare_wait[i] = guns[i].reload_time
			continue
		s.spare_wait[i] -= dt
		if s.spare_wait[i] <= dt * 0.5:
			s.spare_wait[i] += guns[i].reload_time
			_put_in(s, i)


## One shot, or all that are missing.
func _put_in(s: GunState, which: int) -> void:
	var gun := guns[which]
	s.fill(which, 1 if gun.loads_singly else gun.shots - s.loaded[which])


func _show_off(s: GunState) -> void:
	s.wants_twirl = false
	s.twirl_left = guns[s.current].trick_time
	twirled.emit()


# --- Guns -----------------------------------------------------------------


func _handle_gun(s: GunState, gun: Gun, cmd: GunCommand, is_ready: bool, dt: float) -> void:
	var is_click := cmd.fire and not s.was_pulled
	if is_click or not cmd.fire:
		s.is_in_vain = is_click and gun.loads_singly and s.loaded[s.current] == 0
	if s.is_loading and is_click and gun.loads_singly and not s.is_in_vain:
		s.stop_loading()
		load_changed.emit()
	if s.is_loading:
		if is_click:
			clicked.emit()
		_load(s, gun, dt)
		return
	if cmd.second:
		s.stop_showing_off()
	elif cmd.show_off and s.twirl_left == 0.0:
		s.wants_twirl = true
	if cmd.reload and s.can_load(s.current, gun):
		s.wants_load = true
	var revolver := gun as Revolver
	if revolver and cmd.fire and not s.was_pulled:
		# A click between two shots is over before the gun is ready.
		s.wants_fire = true
	if is_ready:
		if s.can_load(s.current, gun) and (s.wants_load or s.loaded[s.current] == 0):
			_start_loading(s, gun)
		elif s.loaded[s.current] == 0:
			_pull_in_vain(s, cmd)
		elif revolver:
			_charge(s, revolver, cmd, dt)
		elif cmd.fire and not s.is_in_vain:
			_pull_trigger(s, gun, cmd.is_free)
	if s.wants_twirl and s.raise_left <= 0.0 and (is_ready or not gun.trick_waits):
		_show_off(s)


## There is nothing left to load it with.
func _pull_in_vain(s: GunState, cmd: GunCommand) -> void:
	s.wants_fire = false
	s.charged = 0
	if cmd.fire and not s.was_pulled:
		clicked.emit()


## The first bullet is ready as soon as the trigger is pulled.
func _charge(s: GunState, revolver: Revolver, cmd: GunCommand, dt: float) -> void:
	var most := mini(s.loaded[s.current], Revolver.CHAMBERS)
	if s.charged == 0 and (cmd.fire or s.wants_fire):
		s.charged = 1
		s.charge_left = revolver.charge_time
	elif cmd.fire and s.charged < most:
		s.charge_left -= dt
		if s.charge_left <= dt * 0.5:
			s.charged += 1
			s.charge_left += revolver.charge_time
	s.wants_fire = false
	if s.charged > 0:
		s.stop_showing_off()
	if s.charged > 0 and not cmd.fire:
		_pull_trigger(s, revolver, cmd.is_free, mini(s.charged, most))


func _pull_trigger(s: GunState, gun: Gun, is_free: bool, bullets := 1) -> void:
	if not is_free:
		s.loaded[s.current] -= bullets
	s.wants_fire = false
	s.is_heavy = false
	s.charged = 0
	s.burst = bullets
	s.fire_wait[s.current] = 1.0 / gun.fire_rate
	_fire(s)


func _start_loading(s: GunState, gun: Gun) -> void:
	s.stop_loading()
	s.stop_showing_off()
	s.is_loading = true
	s.load_left = gun.reload_time
	if not gun.loads_singly:
		s.empty(s.current)
	load_changed.emit()


func _load(s: GunState, gun: Gun, dt: float) -> void:
	s.load_left -= dt
	if s.load_left > dt * 0.5:
		return
	_put_in(s, s.current)
	if not s.can_load(s.current, gun):
		s.is_loading = false
		s.load_left = 0.0
	else:
		s.load_left += gun.reload_time
	load_changed.emit()


func _fire(s: GunState) -> void:
	var bat := guns[s.current] as BaseballBat
	s.fired += 1
	s.swing_left = bat.swing_time if bat else 0.0
	s.stop_showing_off()
	fired.emit(guns[s.current], s.fired)


# --- Blades ---------------------------------------------------------------


func _handle_blade(s: GunState, blade: Blade, cmd: GunCommand, is_ready: bool, dt: float) -> void:
	if cmd.show_off and s.twirl_left == 0.0:
		s.wants_twirl = true
	if s.strike_wait > 0.0:
		s.strike_wait -= dt
		if s.strike_wait <= dt * 0.5:
			s.strike_wait = 0.0
			_fire(s)
	elif is_ready and cmd.fire:
		_pull_trigger(s, blade, true)
	elif is_ready and cmd.second:
		_wind_up(s, blade)
	elif is_ready and s.wants_twirl:
		_show_off(s)


## A heavy strike lands after a moment.
func _wind_up(s: GunState, blade: Blade) -> void:
	s.is_heavy = true
	s.burst = 1
	s.fire_wait[s.current] = maxf(blade.heavy_pause, blade.heavy_delay)
	s.strike_wait = blade.heavy_delay
	s.stop_showing_off()
	wound_up.emit()
	if s.strike_wait == 0.0:
		_fire(s)
