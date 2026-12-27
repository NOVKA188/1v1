extends "res://tests/test_case.gd"
## What tests with several fighters share.

const Dummy := preload("res://tests/dummy.gd")
const FIGHTER := preload("res://scenes/fighter.tscn")
const BOT := preload("res://scenes/bot.tscn")
const TICK := 1.0 / 120.0

enum { RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, KARAMBIT, KATANA, BUTTERFLY, REVOLVER, BAT }
const BLADES: Array[int] = [KARAMBIT, KATANA, BUTTERFLY, BAT]
const SHOOTERS: Array[int] = [RIFLE, SHOTGUN, ROCKETS, RAIL, GRENADES, PLASMA, EAGLE, REVOLVER]
enum { GRAPPLE, SHOCKWAVE, BLINK, REWIND, BARRIER, SWAP, CLOAK, OVERDRIVE, SLIPSTREAM }
## After the last one come those that give you an ability, in the order of the abilities that
## you can choose.
enum { DOUBLE_DASH, LONG_BREATH, FEATHERWEIGHT, THICK_SKIN, QUICK_HANDS, SPARE_HANDS, BOUNCING_SHOTS,
	VAMPIRE, QUICK_HEALER, PARTING_GIFT, STICKY_FEET, STOMP, LEARNED }

var _guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
	DesertEagle.new(), Karambit.new(), Katana.new(), ButterflyKnife.new(),
	Revolver.new(), BaseballBat.new(),
]
var _abilities: Array[Ability] = [
	Grapple.new(), Shockwave.new(), Blink.new(), Rewind.new(),
	Barrier.new(), Swap.new(), Cloak.new(), Overdrive.new(),
	Slipstream.new(),
]
var _cards: Array[Card] = _all_cards()
var _shooter: Dummy
var _target: Dummy
## Every hit the target took, and every hit on the shooter.
var _hits: Array[Hit] = []
var _own_hits: Array[Hit] = []


## A new patch of floor, with nobody left on the others.
func _empty_floor() -> void:
	for group: StringName in [Fighter.GROUP, HealthPack.GROUP]:
		for thing in tree.get_nodes_in_group(group):
			thing.free()
	_next_plot += 1
	_block(Vector3(0, -1, 0), Vector3(200, 1, 60))
	await _settle()


func _fighter(at: Vector3) -> Dummy:
	var fighter: Node3D = FIGHTER.instantiate()
	fighter.set_script(Dummy)
	_enter(fighter, at)
	return fighter


func _enter(fighter: Fighter, at: Vector3) -> void:
	fighter.tuning = MoveTuning.new()
	fighter.rules = MatchRules.new()
	fighter.arsenal = _guns
	fighter.abilities = _abilities
	fighter.deck = _cards
	fighter.spawn = _spawn(at)
	fighter.spawn.remove_from_group(Fighter.SPAWNS)
	stage.add_child(fighter)


func _all_cards() -> Array[Card]:
	var all: Array[Card] = [
		DoubleDash.new(), LongBreath.new(), Featherweight.new(), ThickSkin.new(), QuickHands.new(), SpareHands.new(),
		BouncingShots.new(), Vampire.new(), QuickHealer.new(), PartingGift.new(), StickyFeet.new(), Stomp.new(),
	]
	for i in SLIPSTREAM:
		all.append(LearnedAbility.new(i, _abilities[i], "Another ability"))
	return all


func _spawn(at: Vector3) -> Marker3D:
	var spot := Marker3D.new()
	spot.position = _origin() + at
	spot.add_to_group(Fighter.SPAWNS)
	stage.add_child(spot)
	return spot


## Two fighters on an open floor, the second one that many metres along +x.
func _face_off(distance: float) -> void:
	await _empty_floor()
	_shooter = _fighter(Vector3.ZERO)
	_target = _fighter(Vector3(distance, 0, 0))
	_hits.clear()
	_own_hits.clear()
	_target.was_hit.connect(_hits.append)
	_shooter.was_hit.connect(_own_hits.append)
	await _wait(0.1)


## Every metre of the floor, with a way to each neighbour. There may be a hole in it.
func _open_floor(length := 41, width := 21, height := 0.0, hole := Rect2()) -> ArenaPaths:
	var paths := ArenaPaths.new()
	for x in length:
		for z in width:
			paths.spots.append(_origin() + Vector3(x - length / 2, height, z - width / 2))
	for x in length:
		for z in width:
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var to := Vector2i(x, z) + step
				var is_free := not hole.has_point(Vector2(x - length / 2, z - width / 2))\
						and not hole.has_point(Vector2(to.x - length / 2, to.y - width / 2))
				if to.x < length and to.y >= 0 and to.y < width and is_free:
					paths.links.append_array([x * width + z, to.x * width + to.y, ArenaPaths.Way.WALK])
	paths.prepare()
	return paths


## One shot at a point. Returns the hit if it landed at once.
func _shoot(which: int, at: Vector3) -> Hit:
	var before := _hits.size()
	_guns[which].shoot(_shooter, _shooter.eyes(), (at - _shooter.eyes()).normalized(), 0)
	return _hits[-1] if _hits.size() > before else null


## A rocket of a dodgeball match that somebody has just hit. It flies from their eyes at
## whoever it is after.
func _dodge_rocket(from: Fighter, after: Fighter, speed: float) -> DodgeRocket:
	var first := DodgeRocket.Course.new()
	first.by = from
	first.after = after
	first.at = from.eyes()
	first.velocity = from.eyes().direction_to(after.eyes()) * speed
	first.is_turned = true
	var rocket := DodgeRocket.new(_guns[ROCKETS], first)
	stage.add_child(rocket)
	rocket.place(first.at, first.at)
	rocket._has_left = true
	rocket._age = -maxf(DodgeRocket.HANGS, rocket._warning())
	return rocket


## How often a gun fires while the button is held.
func _fire_for(gun: Gun, seconds: float) -> int:
	var handler := GunHandler.new([gun] as Array[Gun])
	var state := GunState.new()
	var trigger := GunCommand.new()
	handler.refill(state)
	trigger.fire = true
	_run(handler, state, trigger, seconds)
	return state.fired


func _run(handler: GunHandler, state: GunState, trigger: GunCommand, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		handler.step(state, trigger, TICK)


func _showings() -> Array[Showing]:
	var showings: Array[Showing] = []
	for gun in _guns:
		if not gun is Blade:
			showings.append(Showing.new(gun, stage))
	return showings


## Hands that hold a few guns, without anybody around them.
class Hands:
	var state := GunState.new()
	var trigger := GunCommand.new()
	var clicks := 0
	var tricks := 0
	var _handler: GunHandler

	func _init(guns: Array) -> void:
		_handler = GunHandler.new(Array(guns, TYPE_OBJECT, &"Resource", Gun))
		_handler.clicked.connect(func() -> void: clicks += 1)
		_handler.twirled.connect(func() -> void: tricks += 1)
		_handler.refill(state)

	func wait(seconds: float) -> void:
		for i in maxi(roundi(seconds * 120.0), 1):
			_handler.step(state, trigger, 1.0 / 120.0)

	func pull(seconds: float) -> void:
		trigger.fire = true
		wait(seconds)
		trigger.fire = false

	func press_reload() -> void:
		trigger.reload = true
		wait(0.0)
		trigger.reload = false

	func show_off() -> void:
		trigger.show_off = true
		wait(0.0)
		trigger.show_off = false

	func take_out(which: int) -> void:
		trigger.choose = which
		wait(0.0)
		trigger.choose = -1


## A gun's model together with the hands that work the gun.
class Showing:
	var gun: Gun
	var model: GunModel
	var hands: Hands
	var _rest := {}

	func _init(which: Gun, stage: Node) -> void:
		gun = which
		hands = Hands.new([which])
		model = which.model.instantiate()
		stage.add_child(model)
		for part: Node3D in model.find_children("*", "Node3D"):
			_rest[part] = [part.transform, part.is_visible_in_tree()]

	func fire() -> void:
		hands.pull(0.0)

	func empty() -> void:
		hands.state.loaded[0] = 0 if not gun.loads_singly else gun.shots - 1
		hands.state.fire_wait[0] = 0.0

	func look() -> void:
		model.step(TICK)
		model.work(hands.state, gun)

	func settle() -> void:
		for i in 240:
			look()

	func tipped() -> float:
		return model.get_node("Held").basis.get_rotation_quaternion().get_angle()

	## Parts that you see somewhere else than the scene has them.
	func moved() -> PackedStringArray:
		var names := PackedStringArray()
		for part: Node3D in _rest:
			# What turns from chamber to chamber looks the same after every one of them.
			var now := part.transform
			var chambers: int = {"Drum": 4, "Cylinder": Revolver.CHAMBERS}.get(String(part.name), 0)
			if chambers:
				var turn := TAU / chambers
				now.basis = Basis(Vector3.BACK, roundf(now.basis.get_euler().z / turn) * -turn) * now.basis
			var rest: Transform3D = _rest[part][0]
			var away := now.origin.distance_to(rest.origin) \
					+ now.basis.x.distance_to(rest.basis.x) + now.basis.z.distance_to(rest.basis.z)
			var is_seen := part.is_visible_in_tree()
			if is_seen != _rest[part][1] or is_seen and away > 0.002:
				names.append(part.name)
		return names
