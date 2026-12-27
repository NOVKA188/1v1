class_name Bot
extends Fighter
## The opponent. It plays by the same rules as you: it moves with the same keys,
## only knows what it can see and hear, and its aim wanders like a hand on a mouse.
##
## Whatever happens, it notices a moment late, and how late is its skill. So nothing here may
## look at somebody else, at a shot or at its own health right now, except to tell itself
## later.
##
## It fights one of the others at a time. With more than one of them around it thinks
## about whom every now and then.

## Degrees to either side of where it looks.
const VIEW := 60.0
const HEARING := 26.0
## A blade makes less noise than feet do, and guns make more.
const BLADE_HEARING := 10.0
const GUN_HEARING := 52.0
## It looks again this often.
const LOOK_TIME := 0.08
## It goes on looking for you this long.
const MEMORY := 5.0
## How often it thinks about whom to fight. It takes whoever is closest, but this many
## metres count for somebody it can see right now, who hurt it a moment ago, or whom it
## fights already. And they count against every second since it noticed them.
const CHOOSE_TIME := 0.2
const IN_SIGHT := 30.0
const ANGRY := 15.0
const ANGRY_FOR := 3.0
const STICKING := 10.0
const FORGETTING := 6.0
## The aim is this many times worse at first sight, and settles after about this
## many seconds.
const STARTLED := 2.2
const SETTLING := 0.6
## How fast the aim closes in, per second.
const AIM_PULL := 13.0
const SHAKE_RATE := 1.1

## Metres it walks at most to get to a better place during a fight.
const SIDESTEP := 9
const IDEAS := 7
## Spots on the way to a place that counts as somewhere else.
const FAR_AWAY := 8
const LOW_HEALTH := 0.35
## It takes a detour of up to this many metres for a health pack that gives back
## all of its health.
const PACK_DETOUR := 60.0
const PACK_WAIT := 2.0

## Among the three guns it takes along, one has to be good at each of these distances.
const DISTANCES: Array[float] = [5.0, 12.0, 24.0]
## It creeps up on somebody's back from this far beyond the reach of its blade, if they
## have not turned around for this many seconds. It goes at whoever faces it from this far
## beyond once its guns are empty. Next to you is within reach, and a bit closer still.
const CREEP := 2.6
const NOT_TURNING := 0.1
const LAST_RESORT := 2.1
const NEXT_TO_YOU := -0.2
## The blade stays out for this many seconds, and until you are this much further away, so
## that it is not out for nothing.
const COMMITTED := 0.7
const STAY_OUT := 1.5
## It goes past you, to a place this far behind your back.
const PAST_YOU := 1.2
## Slower than this, you will still be there when a heavy strike lands.
const SLOW := 4.0
## A swing of a bat throws you at least this far.
const BATTED := 7.0
## In a dodgeball match it likes to be this far away from you, to see the rocket coming.
const COURT := 14.0
## So many metres off the right distance are as bad for a place as anything else can be.
const FAR_OFF := 10.0
const FAR_OFF_COURT := 4.0

## While its gun is not ready, a good one looks where it runs. This many seconds before
## the next shot it looks back at you.
const LOOK_BACK := 0.5
## It aims at where you were for this long after it lost you.
const AIMS_ON := 1.2
## Somebody who shoots at it is late by about this many seconds, and misses if they are
## off by this much.
const YOUR_REACTION := 0.2
const NEAR_MISS := 0.5
## With you in view for this many seconds and no shot, it runs too fast for its own hand. Then
## it goes easy for a while.
const TOO_LONG := 2.0
const GOES_EASY := 1.5

## Seconds before a chance to dash comes up again that it did not take. The same goes for
## its abilities.
const MISSED := 1.5
## Somebody cloaked could be anywhere, unless they are as close as this.
const CLOAKED := 5.0
## Cloaked, it goes for the back of anybody who is closer than this and looks away.
const SNEAKING := 14.0
## Whoever fell for a swap only finds out so many seconds later where they are now.
const CONFUSED := 0.3
## Falling faster than this with no floor below, it is lost unless an ability helps.
const LOST := 5.0

## With nobody around for this many seconds, a good one fills up every gun that has less
## than this share of its shots left.
const QUIET := 0.7
const ENOUGH := 0.7
## In a fight it takes out another gun, unless this one is ready in so many seconds.
const NEARLY_LOADED := 0.5
## Its bat stays in its hands for this many seconds more after a shot, for the next one or
## for the same one again.
const RALLY := 0.8
## Loading makes a noise that carries this far. A good one then comes this close.
const LOADING_HEARD := 14.0
const PUNISHING := 4.0
## It runs with its blade in hand once it has not seen you for this many seconds.
const ALONE := 2.5
const FLAT := Vector3(1.0, 0.0, 1.0)

## From here on it zooms in, which takes so long.
const ZOOMING_IN := 12.0
const ZOOM_TIME := 0.15

## The bullets of a revolver may stray this many metres where you are. It never gets more
## of them ready than kill you, and one to spare.
const AROUND_YOU := 0.55

## Where it aims at a body, standing and sliding.
const CHEST := 1.05
const LOW_CHEST := 0.6


## Where somebody was at one moment, and what they did.
class Sighting:
	var at := Vector3.ZERO
	var velocity := Vector3.ZERO
	var is_flying := false
	var is_low := false
	var yaw := 0.0
	var gun: Gun
	## Through walls, because they were given away. That only shows where they are.
	var is_told := false


## One of the others, and what it noticed of them last.
class Rival:
	var who: Fighter
	var is_in_view := false
	## What there is to see of them, or null, and whether they are down.
	var sight := Late.new(null)
	var down := Late.new(false)
	## All that it knows about them.
	var seen: Sighting
	var is_down := false
	var at := Vector3.ZERO
	var noticed := -INF
	var hurt_me := -INF


var paths: ArenaPaths
var skill: BotSkill
## How it likes to move while it goes somewhere, and while somebody is around.
var running := Runner.running()
var fighting := Runner.fighting()

var _runner: Runner
var _pilot: Pilot
var _rivals: Array[Rival] = []
var _enemy: Fighter
var _choose_left := 0.0
var _now := 0.0

var _look_left := 0.0
var _sees := false
## Whoever makes no sound for too long is shown to everybody, also through walls.
var _is_told := false
var _seen_for := 0.0
var _unseen_for := INF
## Where it thinks you are, and how you were moving.
var _known := Vector3.ZERO
var _known_velocity := Vector3.ZERO
var _known_flying := false
var _known_low := false
var _known_down := false
var _known_yaw := 0.0
var _known_gun: Gun
## Whether you load, how healthy it is itself, and whether it falls with no floor below.
var _loading := Late.new(false)
var _healthy := Late.new(0.0)
var _falling := Late.new(false)
## What has happened that it has yet to notice: when it will have, and what it makes of it.
var _unnoticed: Array[Array] = []
## When each shot came into its view, and the one that it is afraid of.
var _shots_seen: Dictionary[Projectile, float] = {}
var _feared: Projectile
## When something has thrown it off its way. And when it still knew where it was, where its
## eyes were then, and how it was moving.
var _thrown_off := -INF
var _knew := 0.0
var _eyes_then := Vector3.ZERO
var _moving_then := Vector3.ZERO
var _flying_then := false
## Somebody has traded places with it, and until then it does not know what to make of a noise.
var _confused_until := -INF

var _noise := FastNoiseLite.new()
var _firing := false
var _fired_at := -INF
var _burst_left := 0.0
var _swap_left := 0.0
## How much it likes each gun right now, so it does not always take the same.
var _moods: Array[float] = []
## The one blade it has with it, by its number in the arsenal. Empty if there is none.
var _blade: Array[int] = []
var _likes_blade := false
var _blade_left := 0.0
var _behind_for := 0.0
## The shot that it thought of batting back last, and whether it will.
var _ball: Projectile
var _bats_ball := false
var _rally_left := 0.0

var _dash_wait := 0.0
var _batter: Batter
var _wrestler: Wrestler
## Its legs are on their way back to the ring.
var _climbs_back := false
var _wits: Wits
var _gloater: Gloater
var _idea_wait := 0.0
## Seconds until it looks for a chance to use each of its abilities again.
var _missed_left: Array[float] = [0.0, 0.0]
## When their rail gun can fire again.
var _rail_ready := INF

var _plan_left := 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.0
	_pick_blade()
	super()
	_healthy.start_over(health)
	_pilot = Pilot.new(get_world_3d().space, paths)
	_runner = Runner.new(get_world_3d().space, tuning, paths)
	_runner.ideas = skill.ideas
	_runner.mouse = skill.turning
	_batter = Batter.new(self, skill, _pilot)
	_wrestler = Wrestler.new(self, skill)
	_wits = Wits.new(self, paths, _pilot, _runner)
	_gloater = Gloater.new(self, paths, _pilot, _runner)
	spawned.connect(_on_spawned)
	was_hit.connect(_on_was_hit)
	landed_hit.connect(_on_landed_hit)
	killed.connect(func(who: Fighter, _hit: Hit) -> void: _gloater.has_killed(who))
	died.connect(func(_hit: Hit) -> void: _gloater.stop())
	fired.connect(func(_which: Gun) -> void: _fired_at = _now)


## With another blade and another temper in every match, perhaps.
func start_over(held := 0.0) -> void:
	_pick_blade()
	_gloater.start_over()
	super(held)


## With other guns and abilities each time.
func appear_at(spot: Node3D) -> void:
	carry(Loadout.only_a_bat(arsenal) if rules.has_only_bats() else _pick_guns() + _blade)
	equip(_pick_abilities())
	super(spot)


## On a dummy you try out what you have, so it stays as it is. The same goes for a target.
func plays_cards() -> bool:
	return skill.shoots


func _use_cards() -> void:
	super()
	if _runner:
		_runner.learn(tuning)


func _plays_dodgeball() -> bool:
	return rules.mode == MatchRules.Mode.DODGEBALL


## A dummy comes back where it stood, so that you can go on trying things out on it.
func best_spawn() -> Marker3D:
	return spawn if spawn and not skill.moves else super()


func _decide(delta: float) -> void:
	if not skill.moves:
		_do_nothing()
		return
	_now += delta
	_remember_where_it_is()
	_choose_left -= delta
	if _choose_left <= 0.0 or not is_instance_valid(_enemy):
		_choose_left = CHOOSE_TIME
		_find_enemy()
	_look_out(delta)
	_look_out_for_shots()
	if _plays_dodgeball():
		_batter.look_out(delta)
	_gloater.look_out(_known_down, _has_time_for_fun())
	_go(delta)
	_aim(delta)
	_dash(delta)
	_shoot(delta)
	_use_abilities(delta)


# --- Whom to fight --------------------------------------------------------


## Some may have come or gone. Nobody has to fear those that only run away, unless there
## is nobody else.
func _meet_the_others() -> void:
	_rivals = _rivals.filter(func(rival: Rival) -> bool: return is_instance_valid(rival.who))
	var others := Nearby.all(GROUP, self).filter(func(who: Fighter) -> bool: return who != self)
	var shooting := others.filter(func(who: Fighter) -> bool: return not who is Bot or who.skill.shoots)
	for who: Fighter in shooting if shooting else others:
		if _rival(who) == null:
			_rivals.append(_get_to_know(who))
	_runner.in_portions = _rivals.size() > 1


func _get_to_know(who: Fighter) -> Rival:
	var rival := Rival.new()
	rival.who = who
	who.fired.connect(_on_shot_heard.bind(rival))
	who.wound_up.connect(_on_wound_up.bind(rival))
	who.happened.connect(func(_event: PlayerMover.Event, _amount: float) -> void: _hear(rival, HEARING))
	who.used.connect(func(_use: AbilityUse) -> void: _hear(rival, HEARING))
	return rival


## Null for somebody it does not fight.
func _rival(who: Fighter) -> Rival:
	for rival in _rivals:
		if rival.who == who:
			return rival
	return null


func _find_enemy() -> void:
	_meet_the_others()
	var best := _rivals[0] if _rivals else Rival.new()
	if _rivals.size() > 1:
		var most := -INF
		for rival in _rivals:
			var worth := _worth(rival)
			if worth > most:
				most = worth
				best = rival
	if best.who != _enemy:
		_turn_to(best)


## In metres. Somebody it knows nothing about is worth less than anybody else.
func _worth(rival: Rival) -> float:
	if rival.is_down or _now - rival.noticed > MEMORY:
		return -INF
	var worth := -rival.at.distance_to(position) - (_now - rival.noticed) * FORGETTING
	if rival.seen and not rival.seen.is_told:
		worth += IN_SIGHT
	if _now - rival.hurt_me < ANGRY_FOR:
		worth += ANGRY
	if rival.who == _enemy:
		worth += STICKING
	return worth


## With all that it knows about them already.
func _turn_to(rival: Rival) -> void:
	_enemy = rival.who
	_sees = false
	_is_told = false
	_seen_for = 0.0
	_unseen_for = _now - rival.noticed
	_known = rival.at
	_known_velocity = Vector3.ZERO
	_known_flying = false
	_known_low = false
	_known_down = rival.is_down
	_known_gun = null
	_loading.start_over(false)
	_behind_for = 0.0
	_rail_ready = INF


# --- Seeing and hearing ---------------------------------------------------


## What happened until then is what it knows.
func _noticed_until() -> float:
	return _now - skill.reaction


## So much later than now, it knows what to make of something.
func _let_it_sink_in(what_then: Callable, later := 0.0) -> void:
	_unnoticed.append([_now + skill.reaction + later, what_then])


func _look_out(delta: float) -> void:
	_look_left -= delta
	var looks := _look_left <= 0.0
	if looks:
		_look_left = LOOK_TIME
	for rival in _rivals:
		if is_instance_valid(rival.who):
			if looks:
				rival.is_in_view = _can_see(rival.who)
			_notice(rival)
	_look_at_enemy(delta)
	if looks and _are_they_loading_now() and skill.fills_up:
		_hear(_rival(_enemy), LOADING_HEARD)
	_healthy.tell(health, _now)
	for each: Array in _unnoticed.filter(func(each: Array) -> bool: return each[0] <= _now):
		_unnoticed.erase(each)
		each[1].call()


func _notice(rival: Rival) -> void:
	rival.sight.tell(_sight_of(rival), _now)
	rival.down.tell(rival.who.down, _now)
	rival.seen = rival.sight.at(_noticed_until())
	rival.is_down = rival.down.at(_noticed_until())
	if rival.seen:
		rival.at = rival.seen.at
		rival.noticed = _now


## What there is to see of them right now, or null.
func _sight_of(rival: Rival) -> Sighting:
	var who := rival.who
	if not rival.is_in_view and (who.down or not who.is_revealed):
		return null
	var sight := Sighting.new()
	sight.at = who.position
	sight.yaw = who.yaw
	sight.is_told = not rival.is_in_view
	if rival.is_in_view:
		sight.velocity = who.state.velocity
		sight.is_flying = not who.state.on_ground()
		sight.is_low = who.state.low
		sight.gun = who.gun()
	return sight


func _look_at_enemy(delta: float) -> void:
	var them := _rival(_enemy)
	var seen: Sighting = them.seen if them else null
	_sees = seen != null and not seen.is_told
	_is_told = seen != null and seen.is_told
	_known_down = them != null and them.is_down
	_loading.tell(_are_they_loading_now(), _now)
	if seen:
		_known = seen.at
		_known_velocity = seen.velocity
		_known_flying = seen.is_flying
		_known_low = seen.is_low
		_known_yaw = seen.yaw
	if _sees:
		_known_gun = seen.gun
		_seen_for += delta
		_unseen_for = 0.0
	else:
		_seen_for = maxf(_seen_for - delta, 0.0)
		_unseen_for += delta
	_behind_for = _behind_for + delta if _sees and _is_behind_them() else 0.0


func _can_see(who: Fighter) -> bool:
	if not is_instance_valid(who) or who.down:
		return false
	var way := who.middle() - eyes()
	if look().angle_to(way) > deg_to_rad(VIEW) and way.length() > 3.0:
		return false
	if who.is_hidden() and way.length() > CLOAKED:
		return false
	return Trace.is_clear(self, eyes(), who.eyes()) or Trace.is_clear(self, eyes(), who.middle())


func _on_shot_heard(which: Gun, rival: Rival) -> void:
	_hear(rival, BLADE_HEARING if which is Blade else GUN_HEARING)
	if which is RailGun and rival.who == _enemy:
		_rail_ready = _now + 1.0 / (which.fire_rate * rival.who.pace())
	if which is BaseballBat and rival.who == _enemy and rival.is_in_view:
		_let_it_sink_in(_wrestler.saw_a_swing.bind(which, rival.who.guns.is_heavy, skill.reaction))


func _on_wound_up(rival: Rival) -> void:
	if rival.who.gun() is BaseballBat and rival.who == _enemy and rival.is_in_view:
		_let_it_sink_in(_wrestler.saw_them_wind_up.bind(rival.who.gun(), skill.reaction))


func _are_they_loading_now() -> bool:
	return is_instance_valid(_enemy) and not _enemy.down and _enemy.guns.is_loading


## Anybody can see and hear that. Only a good one makes use of it.
func _are_they_loading() -> bool:
	return skill.fills_up and _loading.at(_noticed_until())


## A noise only gives a rough idea of where somebody is.
func _hear(rival: Rival, range_of_sound: float) -> void:
	if down or _now < _confused_until or rival.who.position.distance_to(position) > range_of_sound:
		return
	var about := rival.who.position + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
	_let_it_sink_in(_get_an_idea.bind(rival, about, 1.0))


## They have to be about there. That is worth as much as having seen them so many seconds ago.
func _get_an_idea(rival: Rival, about: Vector3, old: float) -> void:
	if rival.seen:
		return
	rival.at = about
	rival.noticed = maxf(rival.noticed, _now - old)
	if is_same(rival, _rival(_enemy)):
		_known = about
		_known_velocity = Vector3.ZERO
		_unseen_for = minf(_unseen_for, old)


# --- Moving ---------------------------------------------------------------


func _go(delta: float) -> void:
	_runner.look = yaw
	_runner.aims_in = _aims_in()
	_runner.is_off_balance = _is_off_balance()
	if _gloater.is_busy():
		_gloater.go(state, _command, delta)
		return
	if _wrestler.is_on():
		_wrestle(delta)
		return
	if _goes_for_them():
		return
	_plan_left -= delta
	if _plan_left <= 0.0 or _runner.has_arrived(state):
		_make_plan()
	_tell_runner()
	if _is_too_fast_to_aim():
		_runner.go_easy(GOES_EASY)
	_runner.follow(state, _command, delta)


## On the ring of a sumo match. While it does not know yet that somebody has hit it, it goes on
## as it was.
func _wrestle(delta: float) -> void:
	_wrestler.them = _where_they_are()
	_wrestler.their_velocity = _known_velocity
	_wrestler.their_look = _their_look()
	_wrestler.are_they_flying = _known_flying
	_wrestler.is_anybody_there = _unseen_for < MEMORY and not _known_down
	if _is_off_balance():
		return
	var climbed := _climbs_back
	_climbs_back = _wrestler.is_falling(climbed)
	if not _climbs_back:
		var way := _wrestler.way_to_go(delta)
		_pilot.steer(state, _command, position + way, ArenaPaths.Way.WALK)
		_command.move = Runner.keys_for(way, yaw)
		return
	if not climbed:
		_runner.start_over(yaw)
		_runner.forgets_dashes = _wrestler.forgets_to_dash()
		_runner.taste = running
		_runner.go_to(paths.nearest(_wrestler.middle()))
	_runner.follow(state, _command, delta)


## In a circle around you its aim always stays the same bit behind, however long it runs.
func _is_too_fast_to_aim() -> bool:
	return (skill.shoots and _sees and _seen_for > TOO_LONG and _now - _fired_at > TOO_LONG
			and not guns.is_loading and not is_hidden() and not gun() is Blade)


## What the legs have to know about the fight.
func _tell_runner() -> void:
	var fights := _unseen_for < AIMS_ON
	_runner.taste = fighting if fights else running
	_runner.them = _where_they_are()
	_runner.their_velocity = _known_velocity * FLAT if fights else Vector3.ZERO
	_runner.hides = _would_rather_hide()
	var theirs := _known_gun as Launcher
	if theirs:
		var flight := minf(_known.distance_to(position) / theirs.flight_speed, 0.8)
		_runner.late = [YOUR_REACTION + flight]
		_runner.miss = [maxf(theirs.blast_radius * 0.5, NEAR_MISS)]
	else:
		_runner.late = [YOUR_REACTION]
		_runner.miss = [NEAR_MISS]


## Seconds until it has to look at them, or INF while it can look where it goes.
func _aims_in() -> float:
	if _batter.is_busy():
		return 0.0
	if _wrestler.is_on():
		return INF if _climbs_back else 0.0
	if _gloater.is_busy():
		return _gloater.aims_in()
	if not skill.shoots or (_unseen_for > AIMS_ON and not (_is_told and gun() is GrenadeLauncher)):
		return INF
	if not skill.looks_away or gun() is Blade:
		return 0.0
	return maxf(_ready_in() - LOOK_BACK, 0.0)


## Seconds until the next shot can leave the gun in hand.
func _ready_in() -> float:
	var left := maxf(guns.fire_wait[guns.current], _loading_left())
	var revolver := gun() as Revolver
	if revolver:
		left += maxi(_bullets_for(_known.distance_to(position)) - maxi(guns.charged, 1), 0) * revolver.charge_time
	return left


func _would_rather_hide() -> bool:
	return _feels() < most_health() * LOW_HEALTH or not skill.shoots or (skill.fills_up and guns.is_loading)


## As healthy as this, for all it knows.
func _feels() -> float:
	return _healthy.at(_noticed_until())


## Nobody sees it coming.
func _is_sneaking() -> bool:
	return is_hidden() and not _would_rather_hide()


## With its blade out or unseen. In a dodgeball match everybody has nothing else, so there it
## is no reason to come close.
func _rushes() -> bool:
	return (gun() is Blade or _is_sneaking()) and _unseen_for < 0.6 and not _plays_dodgeball()


## Straight at them. A good one goes past them, to be behind them when it strikes. Returns
## false if something is in the way.
func _goes_for_them() -> bool:
	if not _rushes():
		return false
	var goal := _where_they_are()
	if skill.strikes_hard and _pilot.is_open(position, goal - _their_look() * PAST_YOU):
		goal -= _their_look() * PAST_YOU
	elif not _pilot.is_open(position, goal):
		return false
	_pilot.steer(state, _command, goal, ArenaPaths.Way.WALK)
	_command.move = Runner.keys_for(_command.wish(), yaw)
	return true


func _make_plan() -> void:
	var here := paths.nearest(position)
	var pack := _pack_worth_a_detour(here)
	if pack:
		_plan_left = 2.0
		_runner.go_to(paths.nearest(pack.global_position))
	elif _rushes():
		_plan_left = 0.3
		_runner.go_to(paths.nearest(_known))
	elif _is_told and not _sees:
		_plan_left = 4.0
		_runner.go_to(_way_to_get_at(_known, here))
	elif _unseen_for < 1.5:
		_plan_left = randf_range(0.6, 1.4) * skill.restless
		_runner.go_to(_best_place(here))
	elif _unseen_for < MEMORY and _known.distance_to(position) > 3.0:
		_plan_left = 1.5
		_runner.go_to(paths.nearest(_known))
	else:
		_plan_left = 8.0
		_runner.go_to(_somewhere_else(here))


func _somewhere_else(here: int) -> int:
	for i in IDEAS:
		var spot := randi_range(0, paths.spots.size() - 1)
		if paths.find(here, spot).size() > FAR_AWAY:
			return spot
	return here


## The more it is hurt, the further it goes. While it sees you it only goes when it
## has to.
func _pack_worth_a_detour(here: int) -> HealthPack:
	var best: HealthPack = null
	var best_worth := 0.0
	for pack: HealthPack in Nearby.all(HealthPack.GROUP, self):
		var gain := pack.gain_for(self) / most_health()
		if not pack.visible or gain <= 0.0 or (_sees and _feels() > most_health() * 0.6):
			continue
		var far := paths.length(here, paths.nearest(pack.global_position))
		var early := pack.wait_left - far / tuning.run_speed
		if early > (PACK_WAIT if skill.keeps_time else -pack.wait_left - 0.01) and pack.wait_left > 0.0:
			continue
		var worth := gain * PACK_DETOUR - far
		if worth > best_worth:
			best_worth = worth
			best = pack
	return best


## Looks at a few places nearby: is there a line of fire, is it the right distance
## for the gun, is it high up? Once badly hurt it would rather hide.
func _best_place(here: int) -> int:
	var hides := _would_rather_hide()
	var ideal := COURT if _plays_dodgeball() else (gun().best_from + gun().best_to) * 0.5
	var far_off := FAR_OFF_COURT if _plays_dodgeball() else FAR_OFF
	if _are_they_loading() and not hides:
		ideal = minf(ideal, PUNISHING)
	var best := here
	var best_score := -INF
	for i in IDEAS:
		var spot := paths.wander(here, randi_range(3, SIDESTEP))
		var at := paths.spots[spot]
		var open := Trace.is_clear(self, at + Vector3.UP * EYES, _known + Vector3.UP * EYES)
		var score := randf_range(0.0, 1.0)
		score += (-1.5 if hides else 1.5) if open else 0.0
		score -= absf(at.distance_to(_known) - ideal) / far_off
		score += clampf((at.y - _known.y) * 0.15, -0.6, 0.6)
		if score > best_score:
			best_score = score
			best = spot
	return best


## Somewhere with a clear shot at that place, best of all from behind them, from
## above, and not too far to go.
func _way_to_get_at(at: Vector3, here: int) -> int:
	var there := paths.nearest(at)
	var best := there
	var best_score := -INF
	for i in IDEAS * 2:
		var spot := paths.wander(there, randi_range(4, SIDESTEP + 3))
		var out := paths.spots[spot] - at
		if out.length() < 3.0 or not Trace.is_clear(self, paths.spots[spot] + Vector3.UP * EYES, at + Vector3.UP * EYES):
			continue
		var score := randf_range(0.0, 0.5) - 1.5 * _their_look().dot((out * FLAT).normalized())
		score += clampf(out.y * 0.15, -0.6, 0.6)
		score -= paths.spots[spot].distance_to(paths.spots[here]) / 20.0
		if score > best_score:
			best_score = score
			best = spot
	return best


# --- Dashing --------------------------------------------------------------


## It goes where the keys point, so it can keep looking at you.
func _dash(delta: float) -> void:
	_dash_wait -= delta
	if _dash_wait > 0.0 or not _can_dash() or _is_off_balance():
		return
	var way := _best_dash()
	if way == Vector3.ZERO:
		_dash_wait = LOOK_TIME * 0.5
	elif randf() < skill.dashes:
		_command.move = Runner.keys_for(way, yaw)
		_command.dash_pressed = true
		_command.dive_pressed = false
		_dash_wait = randf_range(0.4, 1.0)
	else:
		_dash_wait = MISSED


func _can_dash() -> bool:
	return (state.stamina >= tuning.dash_cost and state.dash_left <= 0.0
			and (state.on_ground() or state.dashes_left > 0))


## The best use for a dash right now, or zero.
func _best_dash() -> Vector3:
	if _wrestler.is_on():
		return Vector3.ZERO if _climbs_back else _wrestler.way_to_dash()
	for way: Vector3 in [_runner.way_to_save(state), _way_out_of_a_blast(), _way_out_of_a_line(), _way_closer()]:
		if way != Vector3.ZERO:
			return way
	return Vector3.ZERO


## Somebody has just hit it so hard that it is somewhere else than it thinks.
func _is_off_balance() -> bool:
	return _thrown_off > _noticed_until()


func _remember_where_it_is() -> void:
	if _is_off_balance():
		return
	_knew = _now
	_eyes_then = eyes()
	_moving_then = state.velocity
	_flying_then = not state.on_ground()


## Where its eyes would be if nobody had done that. So for a moment it aims past everybody.
func _eyes_in_mind() -> Vector3:
	if not _is_off_balance():
		return eyes()
	var since := _now - _knew
	var fallen := 0.5 * tuning.gravity * since * since if _flying_then else 0.0
	return _eyes_then + _moving_then * since + Vector3.DOWN * fallen


## Away from one of their shots, if there is still time.
func _way_out_of_a_blast() -> Vector3:
	return _way_from(_feared) if _feared and not _will_bat(_feared) else Vector3.ZERO


## It is afraid of one of theirs that it has noticed, and that will go off next to it. The
## rocket of a dodgeball match never does that.
func _look_out_for_shots() -> void:
	var seen: Dictionary[Projectile, float] = {}
	_feared = null
	for shot: Projectile in Nearby.all(Projectile.GROUP, self):
		if shot is DodgeRocket or shot.shooter == self or shot.gun.blast_radius < 2.0:
			continue
		seen[shot] = _saw_first(shot)
		if (_feared == null and seen[shot] <= _noticed_until() and _is_in_view(shot)
				and _gap_to(shot, state.velocity * FLAT) < shot.gun.blast_radius * 0.8):
			_feared = shot
	_shots_seen = seen


## When it did, or INF. Somebody may have sent it another way since then.
func _saw_first(shot: Projectile) -> float:
	var before: float = _shots_seen.get(shot, INF)
	if before < INF and before >= _now - shot.on_its_way_for():
		return before
	return _now if _is_in_view(shot) else INF


func _is_in_view(shot: Projectile) -> bool:
	var at := shot.global_position
	return look().angle_to(at - eyes()) <= deg_to_rad(VIEW) and Trace.is_clear(self, eyes(), at)


## Of eight ways the one that gets it furthest away, and further than it gets by walking.
func _way_from(shot: Projectile) -> Vector3:
	var best := Vector3.ZERO
	var best_gap := _gap_to(shot, state.velocity * FLAT) + 1.0
	for i in range(-3, 5):
		var way := Vector3.FORWARD.rotated(Vector3.UP, yaw + i * PI * 0.25)
		var gap := minf(_gap_to(shot, way * tuning.dash_length / tuning.dash_time), shot.gun.blast_radius + 1.0)
		if gap > best_gap and _pilot.has_room(state, way, tuning.dash_length):
			best_gap = gap
			best = way
	return best


## How close a shot gets until it goes off, if it moves on like this.
func _gap_to(shot: Projectile, moving: Vector3) -> float:
	return shot.gap_to(middle(), moving, shot.time_to(middle(), state.velocity))


## Their rail gun can fire again right now.
func _is_in_line() -> bool:
	return (_sees and _known_gun is RailGun and absf(_now - _rail_ready) < 0.35
			and _known.distance_to(position) > 10.0)


## Aside, just in time.
func _way_out_of_a_line() -> Vector3:
	if not _is_in_line():
		return Vector3.ZERO
	var side := (_known - position).cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
	for way: Vector3 in [side, -side]:
		if _pilot.has_room(state, way, tuning.dash_length):
			return way
	return Vector3.ZERO


## Straight at them, if what it holds only works from closer.
func _way_closer() -> Vector3:
	if _plays_dodgeball():
		return Vector3.ZERO
	var way := (_where_they_are() - position) * FLAT
	var far := way.length()
	var blade := gun() as Blade
	var is_worth_it := far > blade.reach + 1.1 if blade else (gun().best_to < 8.0 and _is_loaded(guns.current)
			and far > gun().best_to + 1.0 and far < gun().best_to + tuning.dash_length)
	if not _sees or not is_worth_it or not _pilot.has_room(state, way / far, minf(far, tuning.dash_length)):
		return Vector3.ZERO
	return way / far


# --- Abilities ------------------------------------------------------------


## It holds on to what goes on, and looks for a chance to use the rest.
func _use_abilities(delta: float) -> void:
	_idea_wait -= delta
	var is_time := _idea_wait <= 0.0
	if is_time and equipped:
		_idea_wait = LOOK_TIME * 0.5
		_tell_wits()
	for place in equipped.size():
		var number := equipped[place]
		_missed_left[place] -= delta
		_keys.pressed[place] = false
		_keys.held[place] = uses.use_of(number) != null
		if abilities[number] is Slipstream and _batter.dashes():
			_press(place, look())
		elif is_time and uses.wait[number] <= 0.0 and _missed_left[place] <= 0.0:
			_try_ability(place, abilities[number])


## What its wits have to know about the fight.
func _tell_wits() -> void:
	_wits.sees = _sees and not _known_down
	_wits.unseen_for = _unseen_for
	_wits.their_gun = _known_gun
	_wits.them = _where_they_are()
	_wits.their_velocity = _known_velocity
	_wits.their_look = _their_look()
	_wits.goal = _runner.goal
	_wits.hides = _would_rather_hide()
	_wits.health = _feels()
	_wits.danger = _feared if not _will_bat(_feared) else null
	_wits.is_in_line = _is_in_line()
	_wits.is_lost = _is_lost()
	_wits.wants_to_be_seen = _gloater.wants_to_be_seen()


## It falls, no floor will catch it, and that is not news to it.
func _is_lost() -> bool:
	var falls := not state.on_ground() and state.velocity.y < 0.0
	_falling.tell(falls and _runner.floor_under(position) == Vector3.INF, _now)
	return falls and state.velocity.y < -LOST and _falling.at(_noticed_until())


func _try_ability(place: int, ability: Ability) -> void:
	var way := _wits.idea_for(ability)
	# A blink goes where the keys point. For the rest it has to look there.
	var sees_it := ability is Blink or _wits.is_lost or look().angle_to(way) < deg_to_rad(VIEW)
	if way == Vector3.ZERO or not sees_it:
		return
	if randf() > skill.abilities:
		_missed_left[place] = MISSED
		return
	# As steady as it aims its gun.
	_press(place, way.rotated(Vector3.UP, randfn(0.0, deg_to_rad(skill.shake) * 0.5)))
	if ability is Blink:
		_command.move = Runner.keys_for(way, yaw)
	elif ability.hides:
		_trigger.fire = false
		_trigger.second = false


func _press(place: int, aim: Vector3) -> void:
	_keys.pressed[place] = true
	_keys.held[place] = true
	_keys.aim = aim
	# Everything is different from now on.
	_plan_left = 0.0


# --- Aiming ---------------------------------------------------------------


func _aim(delta: float) -> void:
	_command.yaw = yaw
	_zoom(delta)
	if _runner.aims_in > 0.0:
		yaw = wrapf(_runner.look, -PI, PI)
		pitch = move_toward(pitch, 0.0, deg_to_rad(skill.turning) * delta * 0.3)
		_command.yaw = yaw
		_trigger.aim = look()
		return
	var way := _aim_point() - _eyes_in_mind()
	if _batter.is_busy():
		way = _batter.way(_where_they_are() + Vector3.UP * CHEST)
	elif _gloater.is_busy():
		way = _gloater.way()
	elif _wrestler.is_on():
		way = _wrestler.aim(way)
	if way.length() < 0.1:
		return
	way = way.normalized()

	var wander := deg_to_rad(skill.shake) * lerpf(STARTLED, 1.0, minf(_seen_for / SETTLING, 1.0)) * 1.6
	var wanted := Vector2(
			atan2(-way.x, -way.z) + _noise.get_noise_2d(_now * SHAKE_RATE, 0.0) * wander,
			asin(clampf(way.y, -1.0, 1.0)) + _noise.get_noise_2d(_now * SHAKE_RATE, 90.0) * wander * 0.6)
	# What its own shot does to its aim, it also notices a moment late.
	if _now - _fired_at < skill.reaction:
		wanted += _thrown
	var most := deg_to_rad(skill.turning) * delta
	var pull := 1.0 - exp(-AIM_PULL * delta)
	yaw = wrapf(yaw + clampf(angle_difference(yaw, wanted.x) * pull, -most, most), -PI, PI)
	pitch = clampf(pitch + clampf((wanted.y - pitch) * pull, -most, most), -1.5, 1.5)
	_command.yaw = yaw
	_trigger.aim = look()


## It looks closer at somebody further away, as you would.
func _zoom(delta: float) -> void:
	var closer := (_sees and _runner.aims_in <= 0.0 and (gun().spread > 0.0 or gun().has_scope)
			and _known.distance_to(position) > ZOOMING_IN)
	zoomed = move_toward(zoomed, float(closer), delta / ZOOM_TIME)


func _where_they_are() -> Vector3:
	return _known + _known_velocity * skill.reaction


func _their_look() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _known_yaw)


## Where you will be by the time a shot arrives, as far as it can tell.
func _aim_point() -> Vector3:
	var launcher := gun() as Launcher
	var flight := 0.0
	if launcher:
		flight = eyes().distance_to(_known) / launcher.flight_speed * skill.foresight
	var ahead := minf(skill.reaction + flight, 1.2)
	var at := _known + _known_velocity * ahead
	if _known_flying:
		at.y -= 0.5 * tuning.gravity * ahead * ahead
	at.y = maxf(at.y, _floor_below(_known))
	if launcher == null or launcher.blast_radius < 2.0 or _known_flying:
		return at + Vector3.UP * _aim_height()
	# Blasts work best at the feet. Whatever drops has to be thrown higher.
	var rise := 0.5 * launcher.drop * flight * flight - eyes().distance_to(at) * tan(deg_to_rad(launcher.lift))
	return at + Vector3.UP * (0.15 + maxf(rise, 0.0))


## At the middle of the body, or at the head if one hit there is enough.
func _aim_height() -> float:
	var ray := gun() as RayGun
	if skill.aims_high and ray and ray.damage * ray.might(self) * ray.head_bonus >= _their_health():
		return EYES_LOW if _known_low else EYES
	return LOW_CHEST if _known_low else CHEST


## What they start with. Everybody can see their cards.
func _their_health() -> float:
	return _enemy.most_health() if is_instance_valid(_enemy) else rules.health


func _floor_below(at: Vector3) -> float:
	var found := Trace.line(self, at + Vector3.UP * 0.5, at + Vector3.DOWN * 12.0, _enemy)
	return found.point.y if found.normal != Vector3.ZERO else at.y - 12.0


# --- Shooting -------------------------------------------------------------


func _shoot(delta: float) -> void:
	_trigger.choose = -1
	# Letting go of it would fire a revolver.
	_trigger.fire = guns.charged > 0
	_trigger.second = false
	_trigger.reload = false
	_trigger.show_off = false
	_swap_left -= delta
	_burst_left -= delta
	if _burst_left <= 0.0:
		_firing = not _firing
		_burst_left = (skill.burst if _firing else skill.rest) * randf_range(0.6, 1.4)
	_blade_left -= delta
	_rally_left -= delta
	if _batter.is_busy():
		_batter.swing(_trigger)
		return
	if _will_bat(_feared):
		_bat_back(_feared)
		return
	if _gloater.needs_hands():
		_gloater.show(_trigger)
		return
	if _blade_pays_off():
		if _wrestler.is_on():
			if _firing:
				_wrestler.swing(_trigger)
		elif gun() is Blade:
			_swing()
		else:
			_blade_left = COMMITTED
			_trigger.choose = carried[-1]
		return
	if _fills_up():
		return
	if gun() is Blade:
		if _rally_left <= 0.0:
			_put_blade_away()
		return
	if _runs_light():
		_trigger.choose = carried[-1]
	if not skill.shoots or _gloater.is_busy() or (_unseen_for > 1.5 and not _is_told):
		return

	if guns.loaded[guns.current] == 0 and not _has_another():
		# With its hands still, the gun is loaded by itself.
		return
	if _swap_left <= 0.0 or guns.loaded[guns.current] == 0:
		_swap_left = randf_range(0.8, 1.8)
		_trigger.choose = _best_gun()
	var way := _aim_point() - _eyes_in_mind()
	var distance := way.length()
	# A shot from too far away would only give it away.
	if not _firing or (is_hidden() and distance > gun().best_to):
		return
	var off := look().angle_to(way) * distance
	# Something that can fire on and on does not have to be right on target.
	var slack := skill.slack * (2.5 if gun().fire_rate > 5.0 else 1.0)
	var is_right := off < slack and (_sees or (gun() is GrenadeLauncher and distance < gun().best_to * 1.5))
	_trigger.fire = not is_right or guns.charged < _bullets_for(distance) if gun() is Revolver else is_right


## How many bullets of its revolver are worth waiting for at that distance.
func _bullets_for(distance: float) -> int:
	var revolver: Revolver = gun()
	var most := mini(guns.loaded[guns.current], Revolver.CHAMBERS)
	var enough := mini(ceili(_their_health() / (revolver.damage_at(distance) * revolver.might(self))) + 1, most)
	while enough > 1 and tan(deg_to_rad(revolver.spread_at(zoomed, enough))) * distance > AROUND_YOU:
		enough -= 1
	return enough


func _best_gun() -> int:
	if _moods.is_empty() or randf() < 0.3:
		_moods.assign(arsenal.map(func(_gun: Gun) -> float: return randf_range(0.0, 0.7)))
		_likes_blade = randf() < skill.knifes
	var distance := eyes().distance_to(_known)
	var best := guns.current
	var best_score := -INF
	for i in _carried_guns():
		var each := arsenal[i]
		var outside := maxf(maxf(each.best_from - distance, distance - each.best_to), 0.0)
		var score := _moods[i] - outside / 6.0
		if not _is_loaded(i):
			score -= 3.0
		if each is GrenadeLauncher:
			score += -1.0 if _sees else 1.0
		if score > best_score:
			best_score = score
			best = i
	return best


# --- Loading --------------------------------------------------------------


## Keeps loading as long as that is wiser than taking out another gun. With nobody around,
## a good one fills up one gun after the other.
func _fills_up() -> bool:
	if guns.is_loading:
		if _unseen_for > AIMS_ON:
			return true
		if gun().loads_singly and _is_loaded(guns.current):
			return false
		return _loading_left() < NEARLY_LOADED or not _has_another()
	if not skill.fills_up or _unseen_for < QUIET or _is_told:
		return false
	var emptiest := -1
	for i in _carried_guns():
		if _left_in(i) < ENOUGH and (emptiest < 0 or _left_in(i) < _left_in(emptiest)):
			emptiest = i
	if emptiest < 0:
		return false
	if guns.current == emptiest:
		_trigger.reload = true
	else:
		_trigger.choose = emptiest
	return true


## Another gun that is loaded.
func _has_another() -> bool:
	return _carried_guns().any(func(i: int) -> bool: return i != guns.current and _is_loaded(i))


## As a share of what it holds.
func _left_in(i: int) -> float:
	return float(guns.loaded[i]) / arsenal[i].shots


## Seconds until the gun in hand is loaded, or its next shot is in.
func _loading_left() -> float:
	return guns.load_left if guns.is_loading else 0.0


## A blade makes it faster, and there is nobody to shoot at anyway.
func _runs_light() -> bool:
	return skill.runs_light and _unseen_for > ALONE and not _is_told


# --- Three guns and a blade -----------------------------------------------


## Any three, as long as they have something for every distance. With abilities there is
## only one.
func _pick_guns() -> Array[int]:
	var all := _all_guns()
	if rules.mode == MatchRules.Mode.ABILITIES:
		return [all.pick_random()]
	var three := all
	for attempt in 30:
		all.shuffle()
		three = all.slice(0, Loadout.SIZE)
		if DISTANCES.all(func(distance: float) -> bool: return _has_one_for(three, distance)):
			break
	return three


## One that takes it somewhere, and one that does something else, if there is a choice.
func _pick_abilities() -> Array[int]:
	var all := Loadout.made_for(rules.mode, abilities)
	if rules.mode != MatchRules.Mode.ABILITIES:
		return all
	var two: Array[int] = []
	if skill.moves:
		for moves: bool in [true, false]:
			two.append(all.filter(func(i: int) -> bool: return abilities[i].moves_you == moves).pick_random())
	return two


## Any of them, whether it goes well with the guns or not.
func _pick_blade() -> void:
	_blade.assign(range(arsenal.size()).filter(func(i: int) -> bool: return arsenal[i] is Blade))
	_blade.shuffle()
	_blade.resize(mini(_blade.size(), 1))


func _has_one_for(some: Array[int], distance: float) -> bool:
	return some.any(func(i: int) -> bool:
		return arsenal[i].best_from <= distance and distance <= arsenal[i].best_to)


func _carried_guns() -> Array[int]:
	return carried.filter(func(i: int) -> bool: return not arsenal[i] is Blade)


## Enough for more than a shot or two.
func _is_loaded(i: int) -> bool:
	return guns.loaded[i] >= maxi(arsenal[i].shots / 5, 1)


## At their back, with nothing left to shoot, or right next to them.
func _blade_pays_off() -> bool:
	var blade := arsenal[carried[-1]] as Blade
	if not skill.shoots or _unseen_for > 0.6 or _known_down or blade == null:
		return false
	var far := _known.distance_to(position)
	if gun() is Blade:
		far -= STAY_OUT
	if _is_sneaking() and skill.strikes_hard and far < SNEAKING and _their_look().dot(_known - position) > 0.0:
		return true
	var beyond := far - blade.reach
	if beyond < CREEP and (_blade_left > 0.0 or (skill.strikes_hard and (_behind_for > NOT_TURNING or _bats_you_off(blade)))):
		return true
	var loaded := _carried_guns().filter(_is_loaded)
	if loaded.is_empty():
		return beyond < LAST_RESORT
	return _likes_blade and beyond < NEXT_TO_YOU and not _has_one_for(loaded, far)


## Over an edge behind you, a bat is worth more than any shot.
func _bats_you_off(blade: Blade) -> bool:
	return blade is BaseballBat and _sees and _runner.falls_off(_known, position, BATTED)


## It makes up its mind once about every shot, as soon as it notices it.
func _will_bat(shot: Projectile) -> bool:
	if shot == null:
		return false
	if not is_same(shot, _ball):
		_ball = shot
		_bats_ball = (arsenal[carried[-1]] is BaseballBat and randf() < skill.bats_back
				and (gun() is BaseballBat or _until_in_reach(shot) > GunHandler.SWAP_TIME))
	return _bats_ball


## Its swing meets whatever comes for a moment, so it begins a little early.
func _bat_back(shot: Projectile) -> void:
	var bat := gun() as BaseballBat
	_rally_left = RALLY
	if bat:
		_trigger.fire = _until_in_reach(shot) < bat.swing_time * 0.5
	else:
		_trigger.choose = carried[-1]


## Seconds until its bat can meet that shot.
func _until_in_reach(shot: Projectile) -> float:
	var bat: BaseballBat = arsenal[carried[-1]]
	var closing := (shot.velocity - state.velocity).length()
	return (eyes().distance_to(shot.global_position) - bat.reach) / maxf(closing, 0.01)


func _is_behind_them() -> bool:
	return _their_look().angle_to((_known - position) * FLAT) < deg_to_rad(Blade.BEHIND)


## The heavy strike takes a moment to land, so they have to be there until then.
func _swing() -> void:
	var blade: Blade = gun()
	var way := _where_they_are() - position
	if not _firing or absf(way.y) > PlayerMover.STAND_HEIGHT:
		return
	var from_behind := _is_behind_them()
	var then := way + _known_velocity * blade.heavy_delay - _way_within(blade.heavy_delay)
	if skill.strikes_hard and (from_behind or _known_velocity.length() < SLOW):
		_trigger.second = _reaches(blade, then) and then.dot(way) > 0.0
	if not _trigger.second and not (skill.strikes_hard and from_behind):
		_trigger.fire = _reaches(blade, way)


func _reaches(blade: Blade, way: Vector3) -> bool:
	return (way * FLAT).length() < blade.reach + PlayerMover.RADIUS * 0.5


## How far it gets in that time. The speed of a dash does not last.
func _way_within(seconds: float) -> Vector3:
	var dashing := minf(state.dash_left, seconds)
	var after := state.dash_after if dashing > 0.0 else 1.0
	return state.velocity * (dashing + (seconds - dashing) * after)


func _put_blade_away() -> void:
	if not _runs_light():
		_trigger.choose = _best_gun()


# --- Events ---------------------------------------------------------------


func _on_spawned() -> void:
	for rival in _rivals:
		rival.is_in_view = false
		rival.sight.start_over(null)
		rival.seen = null
		rival.noticed = -INF
		rival.hurt_me = -INF
	_unnoticed.clear()
	_shots_seen.clear()
	_healthy.start_over(health)
	_falling.start_over(false)
	_thrown_off = -INF
	_confused_until = -INF
	_sees = false
	_seen_for = 0.0
	_unseen_for = INF
	_runner.start_over(yaw)
	_wrestler.start_over()
	_climbs_back = false
	_plan_left = 0.0
	_gloater.stop()
	_missed_left.fill(0.0)


## It knows that they are where it was itself, if they have traded places.
func _on_landed_hit(target: Fighter, hit: Hit) -> void:
	if hit.ability is Swap and target == _enemy:
		_lose_sight_of_them(hit.from)


## They are somewhere else from one moment to the next, and it believes that they are there.
func _lose_sight_of_them(there: Vector3) -> void:
	var them := _rival(_enemy)
	them.is_in_view = false
	them.sight.start_over(null)
	them.seen = null
	_sees = false
	_look_left = 0.0
	# What it is about to notice comes from where they were before.
	_unnoticed.clear()
	_get_an_idea(them, there, 0.0)


## Being shot tells it where to look. If it was somebody else, it thinks about that as
## soon as it has noticed.
func _on_was_hit(hit: Hit) -> void:
	if hit.shooter == self:
		return
	if hit.push.length() > PlayerMover.TEARING_SHOVE:
		_thrown_off = _now
	if _rival(hit.shooter) == null:
		_meet_the_others()
	var rival := _rival(hit.shooter)
	if rival == null:
		return
	if hit.ability is Swap and hit.shooter == _enemy:
		# At first it looks on for them, as if only everything around it had changed.
		_lose_sight_of_them(position + _known - hit.shooter.position)
		_confused_until = _now + CONFUSED
		_let_it_sink_in(_get_an_idea.bind(rival, hit.shooter.position, 0.0), CONFUSED)
	else:
		_let_it_sink_in(_get_angry.bind(rival, hit.shooter.position))


func is_gloating() -> bool:
	return _gloater.is_busy()


## Nobody else is around, and you would see it.
func _has_time_for_fun() -> bool:
	return _rivals.size() == 1 and not is_hidden()


func _get_angry(rival: Rival, about: Vector3) -> void:
	rival.hurt_me = _now
	_get_an_idea(rival, about, 0.5)
	if not is_same(rival, _rival(_enemy)):
		_choose_left = 0.0
