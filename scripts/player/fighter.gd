@abstract
class_name Fighter
extends Target
## Somebody in the arena: moves, carries guns and can be hurt.
##
## What they do is up to the scripts built on this one. Player reads the keys and
## Bot makes up its own mind, but both play by exactly the same rules.

signal happened(event: PlayerMover.Event, amount: float)
signal spawned
## They are at another gate than the one they went into, turned to the left by this many
## radians.
signal passed_gate(turn: float)
signal fired(gun: Gun)
## The same, but a moment before, and with what it takes to show that shot somewhere else.
signal shot_left(number: int, from: Vector3, way: Vector3)
signal swapped(gun: Gun)
signal clicked
## Loading the gun in hand began or ended, or one more shot is in.
signal load_changed
## A heavy strike with the blade has begun, or it is shown off.
signal wound_up
signal twirled
## Your own sword slid back into its sheath, which only you see and hear.
signal sheathed
## A shot that arrives at once met something, or nothing.
signal shot_landed(gun: Gun, where: Trace)
## A shot that takes its time went off here.
signal shot_burst(number: int, at: Vector3)
signal was_hit(hit: Hit)
## The ground below them gives a jolt, from 0 to 1.
signal shaken(strength: float)
## Somebody else took a hit from this fighter, and died of it.
signal landed_hit(target: Target, hit: Hit)
signal killed(target: Target, hit: Hit)
signal died(hit: Hit)
signal healed(amount: float)
## They use an ability, which may go on for a while, until it is over or cut short.
signal used(use: AbilityUse)
signal stopped_using(use: AbilityUse)
## One of their abilities can be used again.
signal ready_again(number: int)
## They turn a shot around, which is theirs from now on: its new number, where it starts
## again and how fast. Right now it is still where it was, and has its old number.
signal shot_turned(shot: Projectile, new_number: int, at: Vector3, velocity: Vector3)
## The same with a head that a monster has thrown, which flies there from where they are.
signal head_turned(head: ThrownHead, from: Vector3, way: Vector3)
## They have one more card, which counts from now on.
signal picked(card: int)
## They would rather have a gun in their hands than what they carry.
signal let_go
## Their figure or their weapons have other colours now.
signal repainted

const GROUP := &"fighters"
const SPAWNS := &"spawns"

const EYES := 1.62
const EYES_LOW := 0.82
## A bit more than what you see, so close calls count.
const HEAD_RADIUS := 0.2
const STEP_LENGTH := 2.4
const FELL_OUT := -10.0
## Whoever hit somebody that many seconds before a deadly place got them has pushed them in.
const PUSHED_IN := 5.0
## Landings at this speed, in m/s, raise dust and boom. Harder than the hardest does no more.
const HEAVY_LANDING := 18.0
const HARDEST_LANDING := 32.0
## Nobody is back sooner than this.
const RESPAWN_TIME := 1.6
## Nobody looks faster than this in m/s, even if they are somewhere else in the next moment.
const FASTEST_RIDE := 150.0
## You cannot look further up or down than this.
const MAX_PITCH := deg_to_rad(89.0)

## A shot throws the aim up in an instant, and then it sinks back, at these rates per
## second. At the highest, this share of the throw is there at the same time.
const THROW_UP := 45.0
const SINK_BACK := 6.0
const THROW_PEAK := 0.733
## Sideways it goes at most this far, compared to up.
const THROW_ASIDE := 0.25
## Whatever cards somebody picks, this share of the usual health is left to them.
const LEAST_HEALTH := 0.2

## Where this fighter starts a match. Without one, any spawn will do.
@export var spawn: Marker3D

## Their place in the match, which gives them their colour.
var seat := Seat.FIRST:
	set(value):
		seat = value
		if is_node_ready():
			_paint()

var paintwork := Paintwork.new():
	set(value):
		if paintwork.changed.is_connected(_on_repainted):
			paintwork.changed.disconnect(_on_repainted)
		paintwork = value
		paintwork.changed.connect(_on_repainted)
		repainted.emit()

var tuning: MoveTuning
var rules: MatchRules
## Every gun there is.
var arsenal: Array[Gun] = []
## The ones this fighter has with them, by their numbers in the arsenal and in the
## order of their keys. The blade comes last.
var carried: Array[int] = []
## Every ability there is, and the two this fighter has with them. Most matches go without.
var abilities: Array[Ability] = []
var equipped: Array[int] = []
## Every card there is, and those that this fighter has picked in this match, by their
## numbers. Most matches go without.
var deck: Array[Card] = []
var cards := PackedInt32Array():
	set(numbers):
		cards = numbers
		_use_cards()
## What they add up to.
var perks := Perks.new()
## One of these can be theirs, while they are down.
var offer := PackedInt32Array()

var state := MoveState.new()
var guns := GunState.new()
var uses := AbilityState.new()
var pitch := 0.0
## How far they have zoomed in, from 0 to 1. Shots stray less then.
var zoomed := 0.0
## What they carry in both hands, or null. Until it is gone, their guns have to wait.
var burden: Burden:
	set(what):
		if what != burden:
			burden = what
			guns.drop_everything()
			guns.raise_left = GunHandler.SWAP_TIME if decides_hits() else 0.0
			swapped.emit(gun())
## Goes up each time they appear somewhere new.
var life := 0
## Seconds since they last made a sound that others can hear.
var quiet_for := 0.0
## The other side sees where they are, even through walls.
var is_revealed := false
## Seconds they still have to stand still, before a match starts.
var held_left := 0.0
## Seconds until the next spawn, and since the end of the last life.
var down_left := 0.0
var down_time := 0.0
## What is left of them then.
var dead_body: DeadBody
## How far the feet have run, counted in steps.
var steps := 0.0

## The last hit by somebody else, and how long it still counts as a push.
var _last_hit: Hit
var _push_left := 0.0
## Seconds since the last hit by anybody.
var _unhurt_for := 0.0
## The numbers that everybody moves by who has no cards.
var _plain_tuning: MoveTuning

var _mover: PlayerMover
var _handler: GunHandler
var _powers: AbilityHandler
var _command := MoveCommand.new()
var _trigger := GunCommand.new()
var _keys := AbilityCommand.new()
## To the left and up, in radians: what shots will still throw the aim off, how far it is
## off because of them, and where it was a tick ago.
var _throw := Vector2.ZERO
var _thrown := Vector2.ZERO
var _looked := Vector2.ZERO

@onready var _body: PlayerBody = $Body


## Fills in the commands for this tick.
@abstract func _decide(delta: float) -> void


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(TARGETS)
	_plain_tuning = tuning
	_mover = PlayerMover.new(get_world_3d().space, tuning)
	_mover.happened.connect(_on_happened)
	_handler = GunHandler.new(arsenal)
	_handler.fired.connect(_on_fired)
	_handler.swapped.connect(swapped.emit)
	_handler.clicked.connect(clicked.emit)
	_handler.load_changed.connect(load_changed.emit)
	_handler.wound_up.connect(wound_up.emit)
	_handler.twirled.connect(twirled.emit)
	_powers = AbilityHandler.new(self)
	_powers.used.connect(used.emit)
	_powers.stopped.connect(stopped_using.emit)
	_powers.ready_again.connect(ready_again.emit)
	# Nothing of theirs stays behind when they leave the match.
	tree_exiting.connect(_powers.forget_all)
	tree_exiting.connect(_take_shots_along)
	landed_hit.connect(_drink)
	if carried.is_empty():
		carry(_all_guns())
	_paint()
	appear_at(spawn if spawn else best_spawn())


func _physics_process(delta: float) -> void:
	if down:
		down_left -= delta
		down_time += delta
		if offer:
			_look_at_offer()
		if may_be_back() and (down_left <= 0.0 or (_wants_back() and down_time >= RESPAWN_TIME)):
			appear_at(best_spawn())
		return
	if state.position.y < FELL_OUT:
		appear_at(best_spawn())
		return

	_steady_aim(delta)
	_decide(delta)
	if held_left > 0.0:
		held_left -= delta
		_do_nothing()
	_powers.step(_keys, _command, _trigger, delta)
	_command.light = gun() is Blade and guns.raise_left <= 0.0
	var gates := state.gates
	var turned := state.turned
	_mover.step(state, _command, delta)
	position = state.position
	if state.gates != gates:
		_turn_with_gate(angle_difference(turned, state.turned))
	if state.mode in [MoveState.Mode.GROUND, MoveState.Mode.WALL_RUN] and state.dash_left <= 0.0:
		steps += state.flat_speed() * delta / STEP_LENGTH
	_push_left -= delta
	_unhurt_for += delta
	if _unhurt_for > perks.heals_after:
		_mend(most_health() * perks.healing * delta)
	var place := DeadlyPlace.kind_at(position, self)
	if place != DeadlyPlace.Kind.NONE:
		_perish(place)
		return
	_use_hands(delta)


func _use_hands(delta: float) -> void:
	if burden:
		if _handler.rest(guns, _trigger, delta):
			let_go.emit()
		return
	_trigger.is_free = fires_for_free()
	_trigger.has_spare_hands = perks.has_spare_hands
	_handler.step(guns, _trigger, delta)
	if guns.swing_left > 0.0:
		(gun() as BaseballBat).send_back(self, _trigger.aim)


func appear_at(spot: Node3D) -> void:
	if offer:
		# Whoever cannot decide gets any of them.
		pick(offer[randi() % offer.size()])
	_powers.stop_all()
	# Somebody may have changed what they do.
	_use_cards()
	uses.reset(abilities.size())
	_handler.refill(guns)
	yaw = spot.global_rotation.y
	pitch = 0.0
	_stand_up(spot.global_position, most_health())


## They get up again where somebody helps them, with this share of their health and whatever
## they had with them.
func get_up(at: Vector3, share: float) -> void:
	_powers.stop_all()
	guns.stop_loading()
	guns.stop_showing_off()
	_stand_up(at, most_health() * share)


func _stand_up(at: Vector3, with_health: float) -> void:
	# A little above the floor, so the first tick can find it.
	_mover.place(state, at + Vector3.UP * 0.05)
	position = state.position
	_throw = Vector2.ZERO
	_thrown = Vector2.ZERO
	_looked = Vector2(yaw, pitch)
	health = with_health
	down = false
	life += 1
	quiet_for = 0.0
	_push_left = 0.0
	_unhurt_for = 0.0
	reset_physics_interpolation()
	spawned.emit()


## From now on shots are scarce: they have only so many boxes more for each of their guns.
func ration(boxes: int) -> void:
	_handler.ration(guns, boxes)


## A box with shots for all that they carry. Returns false if they cannot take any of it.
func restock(most: int) -> bool:
	return not down and _handler.restock(guns, carried, most)


## Looks out of the other gate the way they looked into the first one.
func _turn_with_gate(turn: float) -> void:
	yaw = wrapf(yaw + turn, -PI, PI)
	_looked.x = wrapf(_looked.x + turn, -PI, PI)
	_trigger.aim = _trigger.aim.rotated(Vector3.UP, turn)
	reset_physics_interpolation()
	passed_gate.emit(turn)


## Back to the start for a new match, in which nobody moves for the first moment.
func start_over(held := 0.0) -> void:
	appear_at(spawn)
	held_left = held


## Whatever is in their hands.
func gun() -> Gun:
	return burden if burden else arsenal[guns.current]


## A match with abilities leaves everybody a single gun. The weaker ones are faster and
## hit harder there, to make up for the others that are missing.
func has_one_gun() -> bool:
	return rules.mode == MatchRules.Mode.ABILITIES


## How many times as fast as usual they work the weapon in hand.
func pace() -> float:
	return (gun().pace_alone if has_one_gun() else 1.0) * perks.hands


func most_health() -> float:
	return rules.health * maxf(perks.health, LEAST_HEALTH)


## Takes these along. Nobody goes without a blade, so the first there is comes on top if
## there is none among them. Whatever takes the place of the gun in hand is in hand then.
func carry(which: Array[int]) -> void:
	var place := maxi(carried.find(guns.current), 0)
	var before := guns.current
	carried = which.duplicate()
	var blade := arsenal.find_custom(func(each: Gun) -> bool: return each is Blade)
	if blade >= 0 and not carried.any(func(i: int) -> bool: return arsenal[i] is Blade):
		carried.append(blade)
	if guns.current not in carried:
		guns.current = carried[mini(place, carried.size() - 1)]
	if guns.last not in carried or guns.last == guns.current:
		guns.last = carried[0 if carried[0] != guns.current else mini(1, carried.size() - 1)]
	if guns.current != before and is_node_ready():
		swapped.emit(gun())


## Takes these abilities along. Whatever goes on of the others is over.
func equip(which: Array[int]) -> void:
	equipped = which.duplicate()
	for use: AbilityUse in uses.running.duplicate():
		if use.number not in equipped:
			_powers.stop(use)


## Takes one of the cards on offer. It counts from the next life on.
func pick(card: int) -> void:
	offer = PackedInt32Array()
	cards = cards + PackedInt32Array([card])
	picked.emit(card)


func _use_cards() -> void:
	if not is_node_ready():
		return
	perks = Perks.of(deck, cards)
	tuning = perks.tuned(_plain_tuning)
	_mover.tuning = tuning
	if rules.has_cards():
		equip(perks.abilities)


## Whether cards are of any use to them.
func plays_cards() -> bool:
	return true


## They are down and may take one of the cards on offer.
func _look_at_offer() -> void:
	pass


func _all_guns() -> Array[int]:
	var all: Array[int] = []
	for i in arsenal.size():
		if not arsenal[i] is Blade:
			all.append(i)
	return all


## Whether this game decides what their shots hit. For a friend on another PC, the
## game over there does.
func decides_hits() -> bool:
	return true


## Seconds until this game hears of it if they sent a shot back. Only somebody on another PC
## has to be waited for.
func takes_to_answer() -> float:
	return 0.0


func take(hit: Hit) -> void:
	if down or is_safe():
		return
	if hit.shooter == self and hit.monster == Hit.NOTHING:
		hit.amount *= rules.self_damage / 100.0
	if hit.ability:
		# Those only help. It takes a gun, a blade or a deadly place to kill somebody.
		hit.amount = minf(hit.amount, maxf(health - 1.0, 0.0))
		hit.ability.touch(self, hit)
	health -= hit.amount
	_unhurt_for = 0.0
	_mover.shove(state, hit.push)
	was_hit.emit(hit)
	if hit.shooter != self:
		hit.shooter.landed_hit.emit(self, hit)
		_last_hit = hit
		_push_left = PUSHED_IN
	if health <= 0.0:
		die(hit)
		_mover.place(state, state.position)


## Some places kill whoever gets into them, no matter how healthy they are.
func _perish(place: DeadlyPlace.Kind) -> void:
	var hit := Hit.new()
	hit.place = place
	hit.from = position + Vector3.DOWN
	hit.shooter = self
	if _push_left > 0.0 and is_instance_valid(_last_hit.shooter):
		hit.shooter = _last_hit.shooter
		hit.gun = _last_hit.gun
		hit.ability = _last_hit.ability
	health = 0.0
	die(hit)
	_mover.place(state, state.position)


## Returns false if it would not help.
func heal(amount: float) -> bool:
	if down or amount <= 0.0:
		return false
	health += amount
	healed.emit(amount)
	return true


## Their health comes back without anybody noticing, but not beyond what they start with.
func _mend(amount: float) -> void:
	health = maxf(minf(health + amount, most_health()), health)


## Some of what they take from others is theirs.
func _drink(_target: Target, hit: Hit) -> void:
	if perks.thirst > 0.0 and decides_hits() and not down:
		_mend(minf(hit.amount, rules.health) * perks.thirst)


func stay_down(seconds: float) -> void:
	down_left = seconds


func die(hit: Hit) -> void:
	down = true
	_powers.stop_all()
	down_left = _wait_after(hit)
	down_time = 0.0
	died.emit(hit)
	if hit.shooter != self:
		hit.shooter.killed.emit(self, hit)
	if hit.place == DeadlyPlace.Kind.NONE:
		PartingGift.drop(self)


## Seconds they are down after a hit like that.
func _wait_after(_hit: Hit) -> float:
	return RESPAWN_TIME


## They do not want to wait any longer.
func _wants_back() -> bool:
	return false


## In sumo all of them are back at once, for the next round. Only alone there is none. On the
## floors below somebody has to help them up.
func may_be_back() -> bool:
	if rules.is_together():
		return false
	return not rules.has_rounds() or Nearby.all(GROUP, self).size() < 2


## Takes everything out of the commands but where they look.
func _do_nothing() -> void:
	_command = MoveCommand.new()
	_command.yaw = yaw
	_command.pitch = pitch
	_trigger = GunCommand.new()
	_keys = AbilityCommand.new()


# --- What abilities do with them ------------------------------------------


## Ends one that goes on, because of something that happened there. Tells whether it did
## what it is for.
func stop_using(use: AbilityUse, at := Vector3.ZERO, landed := false) -> void:
	if use in uses.running:
		use.at = at
		use.landed = landed
		_powers.stop(use)


func stop_using_all() -> void:
	_powers.stop_all()


## They use an ability without a key for it, and it does not have to rest because of that.
func begin_use(use: AbilityUse) -> void:
	_powers.begin(use)


## The one that goes on with this ability, or null. True in every game.
func use_of(ability: Ability) -> AbilityUse:
	return uses.use_of(abilities.find(ability))


## In a match that all of them play together, nobody hurts anybody else.
func is_friend_of(other: Target) -> bool:
	return rules.is_together() and other is Fighter and other != self


func is_safe() -> bool:
	return uses.running.any(func(use: AbilityUse) -> bool: return use.ability.protects)


## Shots that meet them right now fly back.
func sends_back() -> bool:
	return guns.swing_left > 0.0 or uses.running.any(func(use: AbilityUse) -> bool: return use.ability.sends_back)


## Hardly anybody can see them right now.
func is_hidden() -> bool:
	return uses.running.any(func(use: AbilityUse) -> bool: return use.ability.hides)


## Where their keys point, on the flat. Zero without any.
func wish() -> Vector3:
	return _command.wish()


## They make fun of whoever they have killed, who should not miss that.
func is_gloating() -> bool:
	return false


## Something throws them, as a blast does.
func shove(push: Vector3) -> void:
	_mover.shove(state, push)


## A jump ahead at once, that far or as far as there is room.
func blink(way: Vector3, distance: float) -> void:
	var turned := state.turned
	_mover.blink(state, way, distance)
	position = state.position
	_turn_with_gate(angle_difference(turned, state.turned))
	_command.yaw = yaw


## A dash to where they look, that far in so many seconds.
func surge(way: Vector3, metres: float, seconds: float) -> void:
	_mover.surge(state, way, metres, seconds, get_physics_process_delta_time())


## A line to that point pulls them there: that fast at most, that hard and for so many
## seconds. Without one, they fly on.
func hook_on(at: Vector3, speed: float, pull: float, seconds: float) -> void:
	_mover.hook_on(state, at, speed, pull, seconds)


func unhook() -> void:
	_mover.unhook(state)


## They are somewhere else from one moment to the next. Nobody sees them on the way. There
## they look that much further to the left and up, in radians, and their speed turns with them.
func put_at(place: Vector3, turn := 0.0, lift := 0.0) -> void:
	_mover.put_at(state, place, turn)
	position = state.position
	_turn_with_gate(turn)
	var before := pitch
	pitch = clampf(pitch + lift, -MAX_PITCH, MAX_PITCH)
	_looked.y += pitch - before
	_trigger.aim = _trigger.aim.rotated(Vector3.RIGHT.rotated(Vector3.UP, yaw), pitch - before)
	_command.yaw = yaw
	_command.pitch = pitch


## Whether there is room for them at that place, at least if they crouch.
func fits_at(place: Vector3) -> bool:
	return _mover.has_room_at(place)


## Something moves them there on its own way, and their keys do not count meanwhile.
func carry_to(place: Vector3, delta: float) -> void:
	state.velocity = ((place - state.position) / delta).limit_length(FASTEST_RIDE)
	state.mode = MoveState.Mode.AIR
	state.position = place


## They are the way they were at another time, but not more tired.
func go_back_to(then: MoveState) -> void:
	var stamina := maxf(state.stamina, then.stamina)
	var gates := state.gates
	var turned := state.turned
	state.become(then)
	state.stamina = stamina
	state.gates = gates
	state.turned = turned
	position = state.position


## Sends a shot another way from there on, and makes it hit so many times as hard. From now
## on it is theirs.
func turn_shot(shot: Projectile, at: Vector3, velocity: Vector3, force := 1.0) -> void:
	uses.turned += 1
	# Their own shots count up from 1.
	_turn(shot, -uses.turned, at, velocity)
	shot.force = force


func _take_shots_along() -> void:
	for shot: Projectile in Nearby.all(Projectile.GROUP, self):
		if shot.shooter == self:
			shot.lose_shooter()


func _turn(shot: Projectile, new_number: int, at: Vector3, velocity: Vector3) -> void:
	shot_turned.emit(shot, new_number, at, velocity)
	shot.turn(self, new_number, at, velocity)


# --- Where the body is ----------------------------------------------------


func eyes() -> Vector3:
	return state.position + Vector3.UP * (EYES_LOW if state.low else EYES)


func head() -> Vector3:
	return _body.head()


func color() -> Color:
	return Seat.COLORS[seat]


func moving() -> Vector3:
	return state.velocity


func _paint() -> void:
	_body.paint(color())


func _on_repainted() -> void:
	repainted.emit()


## Draws their shape in front of every wall, as clearly as the colour is solid.
func show_through_walls(shape: Color) -> void:
	_body.show_through_walls(shape)


func middle() -> Vector3:
	return state.position + Vector3.UP * _height() * 0.5


## Where to find them while they are down. A body often flies on for a while.
func lies_at() -> Vector3:
	return dead_body.place() if is_instance_valid(dead_body) else middle()


## Where their eyes are while they are down, or INF if they stay with what is left of them.
func looks_on_from() -> Vector3:
	return Vector3.INF


func spine() -> Array[Vector3]:
	return [
		state.position + Vector3.UP * PlayerMover.RADIUS,
		state.position + Vector3.UP * (_height() - PlayerMover.RADIUS),
	]


## Whether a shot uses up nothing right now, because they slide.
func fires_for_free() -> bool:
	return state.mode == MoveState.Mode.SLIDE and state.slide_time >= rules.slide_free_after


## The way the last shot went.
func aim() -> Vector3:
	return _trigger.aim


## The way they look, wherever their game is.
func look() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)


## How many times closer they want to see things right now.
func wanted_zoom() -> float:
	return lerpf(1.0, gun().zoom, zoomed)


## Whether they look through a scope, which covers the rest of the picture.
func is_scoped() -> bool:
	return gun().has_scope and zoomed >= Gun.SCOPED


## Degrees from top to bottom of what you see if you look out of their eyes.
func field_of_view() -> float:
	return get_viewport().get_camera_3d().fov


## Whoever looks through their eyes then sees them from behind instead.
func is_seen_from_behind() -> bool:
	return false


## The one that shows what they see, but only if they are you.
func own_camera() -> Camera3D:
	return null


## You look out of their eyes right now, and their figure is out of sight.
func is_own_view() -> bool:
	return _body.shadow_only


## How much of their figure can be seen, from 0 to 1.
func show_as_clear_as(clear: float) -> void:
	_body.clearness = clear


## Where shots seem to come from. They really leave from the eyes.
func muzzle() -> Vector3:
	return _body.muzzle()


## The hand that holds no gun.
func free_hand() -> Vector3:
	return _body.free_hand()


## See GunModel.
func side_of_cut() -> Vector3:
	return _body.side_of_cut()


func _height() -> float:
	return PlayerMover.LOW_HEIGHT if state.low else PlayerMover.STAND_HEIGHT


# --- Events ---------------------------------------------------------------


func _on_happened(event: PlayerMover.Event, amount: float) -> void:
	if event in PlayerMover.PAD_EVENTS:
		_mover.last_pad.react()
	elif event == PlayerMover.Event.GATE:
		_mover.last_gate.react()
	happened.emit(event, amount)
	if event == PlayerMover.Event.LAND and state.diving and perks.stomps:
		Stomp.land(self)


func _on_fired(which: Gun, number: int) -> void:
	shot_left.emit(number, eyes(), _trigger.aim)
	which.shoot(self, eyes(), _trigger.aim, number)
	if state.mode == MoveState.Mode.AIR:
		_mover.shove(state, -_trigger.aim * which.kickback * guns.burst)
	# To one side and the other, but always in the same order.
	var up := deg_to_rad(which.recoil * guns.burst) / THROW_PEAK
	_throw += Vector2(sin(number * Gun.GOLDEN_TURN) * THROW_ASIDE, 1.0) * up
	fired.emit(which)


## Moves the aim by what shots did to it, and back again. Whatever they have pulled back
## themselves does not come back a second time.
func _steady_aim(delta: float) -> void:
	var pulled := Vector2(angle_difference(_looked.x, yaw), pitch - _looked.y)
	for axis in 2:
		if pulled[axis] * _thrown[axis] < 0.0:
			_thrown[axis] = move_toward(_thrown[axis], 0.0, absf(pulled[axis]))
	var up := _throw * (1.0 - exp(-THROW_UP * delta))
	var back := _thrown * (1.0 - exp(-SINK_BACK * delta))
	_throw -= up
	var before := pitch
	yaw = wrapf(yaw + up.x - back.x, -PI, PI)
	pitch = clampf(pitch + up.y - back.y, -MAX_PITCH, MAX_PITCH)
	_thrown += Vector2(up.x - back.x, pitch - before)
	_looked = Vector2(yaw, pitch)


## The spawn furthest from everybody else, best of all out of their sight.
func best_spawn() -> Marker3D:
	var best := spawn
	var best_score := -INF
	for spot: Marker3D in Nearby.all(SPAWNS, self):
		var score := randf_range(0.0, 8.0)
		var room := 40.0
		for other: Fighter in Nearby.all(GROUP, self):
			if other == self or other.down:
				continue
			room = minf(room, spot.global_position.distance_to(other.position))
			if Trace.is_clear(self, other.eyes(), spot.global_position + Vector3.UP * EYES):
				score -= 25.0
		if score + room > best_score:
			best_score = score + room
			best = spot
	return best
