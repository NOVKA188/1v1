class_name AbilityHandler
extends RefCounted
## Works the two abilities of a fighter. In the game that moves them this goes tick by
## tick, with the keys: step(...). All others only hear of each use, and of its end.

signal used(use: AbilityUse)
signal stopped(use: AbilityUse)
signal ready_again(number: int)

## There was nothing to use it on, so it is ready again after this many seconds.
const MISSED := 1.0
## A press this many seconds too early still counts.
const EARLY := 0.15

var _who: Fighter


func _init(who: Fighter) -> void:
	_who = who


func step(keys: AbilityCommand, move: MoveCommand, trigger: GunCommand, delta: float) -> void:
	var s := _who.uses
	move.haste = _who.perks.haste
	trigger.haste = _who.pace()
	move.is_carried = false
	for i in s.wait.size():
		if s.wait[i] > 0.0:
			s.wait[i] = maxf(s.wait[i] - delta, 0.0)
			if s.wait[i] == 0.0 and i in _who.equipped:
				ready_again.emit(i)
	for place in _who.equipped.size():
		var number := _who.equipped[place]
		_who.abilities[number].watch(_who, s.notes[number], delta)
		s.wanted[place] = EARLY if keys.pressed[place] else maxf(s.wanted[place] - delta, 0.0)
		if s.wanted[place] > 0.0 and s.wait[number] <= 0.0:
			s.wanted[place] = 0.0
			_use(number, keys.aim)
	for use: AbilityUse in s.running.duplicate():
		use.seconds += delta
		var place := _who.equipped.find(use.number)
		use.is_held = place >= 0 and keys.held[place]
		if use in s.running and (use.seconds > use.ability.lasts()
				or not use.ability.go_on(_who, use, move, trigger, delta)):
			stop(use)


func _use(number: int, way: Vector3) -> void:
	var ability := _who.abilities[number]
	var use := ability.aim(_who, way)
	use.number = number
	# Nobody can use it a second time while it still goes on.
	var wait := maxf(ability.cooldown, ability.lasts()) if use.found else MISSED
	_who.uses.wait[number] = wait
	_who.uses.whole_wait[number] = wait
	begin(use)


## The start of it, in every game.
func begin(use: AbilityUse) -> void:
	use.ability = _who.abilities[use.number]
	_who.uses.count += 1
	if use.found:
		use.ability.start(_who, use)
	used.emit(use)
	if use.found and use.ability.lasts() > 0.0:
		take_up(use)


## It has been going on for a while, or begins now.
func take_up(use: AbilityUse) -> void:
	use.ability = _who.abilities[use.number]
	_who.uses.running.append(use)
	use.sight = use.ability.show(_who, use)


## The end of it, in every game.
func stop(use: AbilityUse) -> void:
	_who.uses.running.erase(use)
	use.ability.stop(_who, use)
	_clear(use)
	stopped.emit(use)


func stop_all() -> void:
	for use: AbilityUse in _who.uses.running.duplicate():
		stop(use)


## It is over without anybody noticing. Null does no harm.
func forget(use: AbilityUse) -> void:
	if use:
		_who.uses.running.erase(use)
		_clear(use)


## A replay goes on from somewhere else, where none of this is true.
func forget_all() -> void:
	for use: AbilityUse in _who.uses.running.duplicate():
		forget(use)


func _clear(use: AbilityUse) -> void:
	if is_instance_valid(use.sight):
		use.sight.queue_free()
