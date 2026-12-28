class_name GunState
extends RefCounted
## Everything a fighter's guns remember from one tick to the next. The lists hold
## one number for each gun.

## Nobody counts the shots that are not in the gun.
const ENDLESS := -1

var current := 0
## The gun before this one, for swapping back.
var last := 1
## Time until the gun in hand is up and can fire.
var raise_left := 0.0
var loaded: Array[int] = []
## Shots that they carry for each gun besides those that are in it, or ENDLESS.
var spare: Array[int] = []
## Time until each gun can fire again.
var fire_wait: Array[float] = []
## Time until somebody with spare hands has loaded each gun that they put away, or one more
## of its shots.
var spare_wait: Array[float] = []
## Shots fired so far.
var fired := 0
## The gun in hand is being loaded, and the time that takes yet: for all of its shots,
## or for the next one if they go in one by one.
var is_loading := false
var load_left := 0.0
## Asked for while the gun was busy. It loads, or fires, as soon as it can.
var wants_load := false
var wants_fire := false
## The trigger was already down in the last tick.
var was_pulled := false
## It was pulled while nothing was in a gun that takes its shots one by one. Until it is let
## go, that fires nothing.
var is_in_vain := false
## How many bullets of a revolver are ready to go, and the time until there is one more.
var charged := 0
var charge_left := 0.0
## How many bullets the last shot let go at once.
var burst := 1
## Whether the last strike with a blade was a heavy one, and the time until it lands.
var is_heavy := false
var strike_wait := 0.0
## Time left in which a bat still meets shots that come by.
var swing_left := 0.0
## Time left on showing off what is in hand, and whether that was asked for while it was busy.
var twirl_left := 0.0
var wants_twirl := false


## Whether there is room for more shots, and any to put in.
func can_load(which: int, gun: Gun) -> bool:
	return loaded[which] < gun.shots and spare[which] != 0


## Puts so many more shots in, or as many as there are left.
func fill(which: int, shots: int) -> void:
	if spare[which] != ENDLESS:
		shots = mini(shots, spare[which])
		spare[which] -= shots
	loaded[which] += shots


## The magazine goes out. What was left in it is gone, unless somebody has to save shots.
func empty(which: int) -> void:
	if spare[which] != ENDLESS:
		spare[which] += loaded[which]
	loaded[which] = 0


## From 1 right after a shot down to 0 once the gun in hand can fire again.
func cooldown(gun: Gun) -> float:
	return clampf(fire_wait[current] * gun.fire_rate, 0.0, 1.0)


## From 0 to 1 while the gun in hand is being loaded: all of it, or the next shot if they
## go in one by one. -1 while nobody loads it.
func loading(gun: Gun) -> float:
	return clampf(1.0 - load_left / gun.reload_time, 0.0, 1.0) if is_loading else -1.0


## Like that, but with the shots that are already in it.
func filled(gun: Gun) -> float:
	if not is_loading:
		return float(loaded[current]) / gun.shots
	return (loaded[current] + loading(gun)) / gun.shots if gun.loads_singly else loading(gun)


## For how many seconds the gun in hand has been shown off. -1 while nobody does.
func showing(gun: Gun) -> float:
	return gun.trick_time - twirl_left if twirl_left > 0.0 else -1.0


## Leaves the gun in hand as it is.
func stop_loading() -> void:
	is_loading = false
	load_left = 0.0
	wants_load = false
	wants_fire = false
	charged = 0


## An attack or another gun comes first.
func stop_showing_off() -> void:
	twirl_left = 0.0
	wants_twirl = false


## Whatever the gun in hand was doing is over, because both hands are needed for something else.
func drop_everything() -> void:
	strike_wait = 0.0
	swing_left = 0.0
	stop_loading()
	stop_showing_off()
