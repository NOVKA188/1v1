extends "res://tests/lair_case.gd"
## Who decides when it gets worse on the dark floors, and when it lets go for a while.

const Mood := Director.Mood

var _director: Director


## An empty hall on that floor. The director only looks at it when a test says so.
func _begin(which := 3) -> void:
	await _hall(Vector3(0.0, 0.0, -12.0), which)
	_lair.set_physics_process(false)
	_director = _lair.director


## So many seconds go by, and nothing happens in them.
func _pass(seconds: float) -> void:
	for i in int(seconds * 10.0):
		_director.think(0.1)


# --- How bad it is --------------------------------------------------------


func test_wounds_and_company_make_it_worse() -> void:
	await _begin()
	_pass(1.0)
	_check(_director.strain == 0.0, "nothing is wrong yet")
	_awake(MonsterKind.CRAWLER, _target.position + Vector3(3.0, 0.0, 0.0))
	_pass(0.1)
	_near(_director.strain, Director.EACH, 0.001, "with one of them around")
	_awake(MonsterKind.CRAWLER, _target.position + Vector3(0.0, 0.0, -20.0))
	_lair.bring(8, MonsterKind.CRAWLER, _target.position + Vector3(-3.0, 0.0, 0.0))
	_pass(0.1)
	_near(_director.strain, Director.EACH, 0.001, "whoever sleeps or is far away does not matter")
	_target.health -= 30.0
	_pass(0.1)
	_near(_director.strain, Director.EACH + 0.5, 0.02, "that hurt")


func test_the_worst_is_forgotten_after_a_while() -> void:
	await _begin()
	_pass(0.1)
	_target.health -= 60.0
	_pass(0.1)
	_near(_director.strain, 1.0, 0.01, "at first it is as bad as it gets")
	_pass(Director.FORGETS * 0.5)
	_near(_director.strain, 0.5, 0.05, "then only half as bad")
	_pass(Director.FORGETS)
	_check(_director.strain == 0.0, "and then it is over")


func test_nobody_forgets_a_friend_who_is_down() -> void:
	await _begin()
	var friend := _friend(Vector3(2.0, 0.0, -12.0))
	friend.down = true
	_lair.living.erase(friend)
	_pass(40.0)
	_check(_director.strain >= Director.SOMEBODY_DOWN, "there is no rest until they are back on their feet")


# --- When it lets go ------------------------------------------------------


func test_after_the_worst_there_is_a_rest_before_it_begins_again() -> void:
	await _begin()
	_pass(0.1)
	_check(_director.mood == Mood.BUILDS, "it begins right away")
	_target.health -= 55.0
	_pass(0.1)
	_check(_director.mood == Mood.FADES, "that is enough")
	_pass(Director.FORGETS)
	_check(_director.mood == Mood.RESTS, "now everybody can catch their breath")
	_pass(Director.REST.x - 5.0)
	_check(_director.mood == Mood.RESTS, "for a while")
	_pass(Director.REST.y)
	_check(_director.mood == Mood.BUILDS, "but not for ever")


func test_nobody_new_comes_during_a_rest() -> void:
	await _begin(1)
	_director.mood = Mood.RESTS
	_director._rests_for = 5.0
	_director.dawdled = Director.DAWDLED
	_pass(4.0)
	_check(_lair.monsters.is_empty(), "they wait")
	_pass(2.0)
	_check(_lair.monsters.size() == Lair.STRAGGLERS, "and then they come, %d of them" % _lair.monsters.size())


func test_the_stalker_goes_if_there_is_enough_going_on() -> void:
	await _begin()
	_director.comes_in = 0.0
	_pass(0.1)
	_check(_lair.stalker() != null, "it is there")
	_target.health -= 55.0
	_pass(0.1)
	_check(_lair.stalker() == null, "but not while something else is after you")


func test_it_stays_if_it_is_what_makes_it_bad() -> void:
	await _begin()
	_director.comes_in = 0.0
	_pass(0.1)
	var one := _lair.stalker()
	one.prey = _target
	one.is_here = true
	one.turn_to(State.HUNT)
	_pass(0.1)
	_check(_director.strain == 1.0 and _director.mood == Mood.FADES, "nothing is worse")
	_check(_lair.stalker() == one, "and nobody calls it back")


# --- When the Stalker comes -----------------------------------------------


func test_it_is_not_on_the_first_floor_nor_at_the_bottom() -> void:
	for which: int in [1, FloorPlan.FLOORS + 1]:
		await _begin(which)
		_pass(200.0)
		_check(_lair.stalker() == null, "nobody follows you on floor %d" % which)


func test_the_first_time_of_all_it_only_shows_itself() -> void:
	await _begin(2)
	_pass(Director.FIRST.x - 1.0)
	_check(_lair.stalker() == null, "it takes its time")
	_pass(Director.FIRST.y)
	_check(_lair.stalker() != null and _lair.stalker().only_shows, "it wants to be seen")
	_lair.stalker().leave_them_alone()
	_pass(Director.AGAIN.x - 1.0)
	_check(_lair.stalker() == null, "then you are alone for a while")
	_pass(Director.AGAIN.y)
	_check(_lair.stalker() != null and not _lair.stalker().only_shows, "the second time it means it")
	await _begin(3)
	_pass(Director.FIRST.y + 1.0)
	_check(not _lair.stalker().only_shows, "and further down it always does")


func test_each_thing_done_brings_it_sooner() -> void:
	await _begin()
	var before := _director.comes_in
	_lair.send(1)
	_near(_director.comes_in, before - Director.SOONER, 0.01, "seconds until it comes")


func test_whoever_hurts_it_is_rid_of_it_for_longer() -> void:
	await _begin()
	_director.comes_in = 0.0
	_pass(0.1)
	_lair.stalker().left.emit(false)
	_between(_director.comes_in, Director.AGAIN.x, Director.AGAIN.y, "seconds")
	_lair.stalker().left.emit(true)
	_between(_director.comes_in, Director.HURT.x, Director.HURT.y, "seconds after it was hurt")


func test_in_the_alarm_it_does_not_hide() -> void:
	await _begin(3)
	_lair.rouse()
	_check(_lair.stalker() == null, "there is a moment to begin to run")
	_director.mood = Mood.RESTS
	_director._rests_for = 100.0
	_pass(Director.CHASES.y + 0.2)
	_check(_lair.stalker() != null and _lair.stalker().comes_at_once, "and then it comes, whether you need a rest or not")


func test_whoever_stands_there_already_runs_as_soon_as_the_alarm_wants_it() -> void:
	await _begin(4)
	_director.comes_in = 0.0
	_pass(0.1)
	var one := _lair.stalker()
	one.prey = _target
	one._stand(Vector3(0.0, 0.0, -4.0))
	_lair.rouse()
	_pass(Director.CHASES.y + 0.2)
	_check(_lair.stalker() == one and one.state == State.SCREAM, "it has waited for this")


func test_on_the_second_floor_nobody_chases_you_in_the_alarm() -> void:
	await _begin(2)
	_lair.rouse()
	_pass(60.0)
	_check(_lair.stalker() == null, "one thing after the other")
