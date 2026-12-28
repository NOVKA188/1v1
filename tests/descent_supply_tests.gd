extends "res://tests/fight_case.gd"
## Scarce shots, boxes with more of them, and getting up again on the floors below.


func _hands_with(gun: Gun, boxes: int) -> Hands:
	var hands := Hands.new([gun])
	hands._handler.ration(hands.state, boxes)
	return hands


func test_loading_takes_from_what_is_left() -> void:
	var rifle := Rifle.new()
	var g := _hands_with(rifle, 2)
	_check(g.state.loaded[0] == 30 and g.state.spare[0] == 60, "a full gun and two more magazines")
	g.state.loaded[0] = 10
	g.press_reload()
	_check(g.state.loaded[0] == 0 and g.state.spare[0] == 70, "what was in the old one is not lost")
	g.wait(rifle.reload_time)
	_check(g.state.loaded[0] == 30 and g.state.spare[0] == 40, "and the new one is full")


func test_the_last_magazine_may_not_be_full() -> void:
	var g := _hands_with(Rifle.new(), 0)
	g.state.spare[0] = 7
	g.state.loaded[0] = 0
	g.wait(3.0)
	_check(g.state.loaded[0] == 7 and g.state.spare[0] == 0 and not g.state.is_loading, "seven are better than none")


func test_an_empty_gun_only_clicks() -> void:
	for gun: Gun in [Rifle.new(), Shotgun.new(), Revolver.new()]:
		var g := _hands_with(gun, 0)
		g.state.loaded[0] = 0
		g.wait(0.5)
		g.pull(0.5)
		g.wait(0.5)
		_check(g.state.fired == 0 and not g.state.is_loading, "the %s has nothing left" % gun.title)
		_check(g.clicks == 1, "and tells you once for each time you try")


func test_shots_that_go_in_one_by_one_stop_with_the_last() -> void:
	var g := _hands_with(Shotgun.new(), 0)
	g.state.loaded[0] = 1
	g.state.spare[0] = 2
	g.press_reload()
	g.wait(4.0)
	_check(g.state.loaded[0] == 3 and g.state.spare[0] == 0 and not g.state.is_loading, "both are in")


func test_nobody_counts_shots_anywhere_else() -> void:
	var g := Hands.new([Rifle.new()])
	g.state.loaded[0] = 0
	g.wait(3.0)
	_check(g.state.loaded[0] == 30 and g.state.spare[0] == GunState.ENDLESS, "there is no end to them")


func test_a_box_fills_up_to_what_somebody_can_carry() -> void:
	var g := Hands.new([Rifle.new(), RailGun.new(), Karambit.new()])
	var all: Array[int] = [0, 1, 2]
	_check(not g._handler.restock(g.state, all, 3), "nobody needs one if there is no end to the shots")
	g._handler.ration(g.state, 2)
	_check(g._handler.restock(g.state, all, 3), "one more magazine for each")
	_check(g.state.spare[0] == 90 and g.state.spare[1] == RailGun.new().in_a_box * 3, "for all guns at once")
	_check(not g._handler.restock(g.state, all, 3), "and then it is enough")
