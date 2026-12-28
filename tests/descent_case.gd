extends "res://tests/fight_case.gd"
## What the tests of the floors below share: a game that is in that mode, and ways to get right to
## a floor.

const Phase := Descent.Phase
const Supply := FloorPlan.Supply

var _game: Variant
var _player: Variant
var _settings: Variant
var _descent: Descent


func prepare() -> void:
	await super()
	_settings = tree.root.get_node("Settings")
	_settings.rules.mode = MatchRules.Mode.DESCENT
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_descent = _game.descent
	await _wait(0.1)


func _arrive() -> void:
	while _descent.phase == Phase.RIDE:
		await _physics_ticks(1)
	await _physics_ticks(2)


## The next run, and right to that floor. Without a seed it is another one each time.
func _start_floor(number: int, seed_number := 0) -> void:
	_game.restart()
	if seed_number:
		_descent.seed_number = seed_number
	if number > 1 or seed_number:
		_descent.go_down_to(number, 1)
	_descent.elevator.ride(0.05)
	await _arrive()
	# Nobody who lives there gets in the way.
	_descent.lair._is_open = false


func _with_a_friend() -> Fighter:
	var friend := _join()
	await _start_floor(1)
	return friend


## Somebody who only stands where a test puts them.
func _join(seat := 1) -> Fighter:
	var friend: Node3D = preload("res://scenes/bot.tscn").instantiate()
	friend.set_script(Dummy)
	_game._add(friend, seat)
	return friend


func _box(kind: Supply) -> SupplyBox:
	return _descent.built.supplies.filter(func(box: SupplyBox) -> bool: return box.kind == kind)[0]


func _kill(who: Fighter) -> void:
	who.take(_bite(who, 1000.0))


func _bite(who: Fighter, amount: float) -> Hit:
	var hit := Hit.new()
	hit.shooter = who
	hit.amount = amount
	hit.from = who.position + Vector3.FORWARD
	hit.monster = MonsterKind.CRAWLER
	return hit


## All that there is to do on this floor is done at once.
func _finish_errand() -> void:
	for chore in _descent.errand.chores:
		if not chore.is_done():
			_descent.errand.turn(chore, Chore.State.DONE, null, chore.position)


## The main switch is all that is left to do.
func _leave_only_the_switch() -> MainSwitch:
	for chore in _descent.errand.chores:
		if not chore is MainSwitch and not chore.is_done():
			_descent.errand.turn(chore, Chore.State.DONE, null, chore.position)
	return _descent.errand.main_switch()


## Everything is done, and the floor begins to fall away.
func _begin_run() -> void:
	_finish_errand()
	await _physics_ticks(2)
