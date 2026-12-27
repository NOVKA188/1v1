extends "res://tests/fight_case.gd"
## What each card does, and who may get which. How cards are dealt in a match and shown is
## tested there.

const PLENTY := 200


func _at(x: float, y := 0.0, z := 0.0) -> Vector3:
	return _origin() + Vector3(x, y, z)


func _perks(numbers: Array) -> Perks:
	return Perks.of(_cards, PackedInt32Array(numbers))


func _hit(amount: float, by: Fighter) -> Hit:
	var hit := Hit.new()
	hit.shooter = by
	hit.gun = _guns[RIFLE]
	hit.amount = amount
	hit.from = by.eyes()
	return hit


## Both of them play with cards.
func _card_duel(distance: float) -> void:
	await _face_off(distance)
	for who: Dummy in [_shooter, _target]:
		who.rules.mode = MatchRules.Mode.CARDS


# --- All of them ----------------------------------------------------------


func test_each_has_a_help_text_for_every_number_and_starts_on_a_step() -> void:
	for card in _cards:
		var help := card.help()
		var known := 0
		for property in card.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_EDITOR:
				known += 1
				_check(help.has(property.name), "%s: %s has a text" % [card.title, property.name])
				var limits: PackedStringArray = property.hint_string.split(",")
				var steps: float = (card.get(property.name) - limits[0].to_float()) / limits[2].to_float()
				_near(steps, roundf(steps), 0.001, "steps up to %s of %s" % [property.name, card.title])
		_check(known == help.size(), "%s: %d values, %d texts" % [card.title, known, help.size()])


func test_you_can_read_each_at_a_glance() -> void:
	var titles := {}
	for card in _cards:
		titles[card.title] = true
		_between(card.title.length(), 4, 15, "letters in the name of %s" % card.title)
		_between(card.line().length(), 10, 52, "letters: %s" % card.line())
		_check(card.most >= 1, "%s: somebody can have it" % card.title)
	_check(titles.size() == _cards.size(), "each has a name of its own")


func test_the_settings_know_the_same_ones_in_the_same_order() -> void:
	var settings: Variant = tree.root.get_node("Settings")
	_check(settings.cards.size() == _cards.size(), "%d cards" % settings.cards.size())
	for i in _cards.size():
		_check(settings.cards[i].title == _cards[i].title, "%d is %s" % [i, settings.cards[i].title])
		_between(settings.cards[i].line().length(), 10, 52, "letters: %s" % settings.cards[i].line())


func test_without_any_nothing_is_different() -> void:
	await _face_off(10.0)
	var plain := MoveTuning.new()
	_check(_perks([]).tuned(plain) == plain, "the same numbers")
	_check(_shooter.most_health() == _shooter.rules.health and _shooter.pace() == 1.0, "as much health, and as fast hands")
	_check(_perks([-1, PLENTY]).tuned(plain) == plain, "cards that do not exist do nothing")


func test_a_card_counts_from_the_next_life_on() -> void:
	await _card_duel(10.0)
	_shooter.die(_hit(200.0, _target))
	var got: Array[int] = []
	_shooter.picked.connect(got.append)
	_shooter.offer = PackedInt32Array([VAMPIRE, THICK_SKIN, STOMP])
	_shooter.pick(THICK_SKIN)
	_check(got == [THICK_SKIN] and _shooter.offer.is_empty(), "one of them, and the others are gone")
	_check(_shooter.cards == PackedInt32Array([THICK_SKIN]) and _shooter.down, "it does not bring them back")
	await _wait(Fighter.RESPAWN_TIME + 0.1)
	_check(not _shooter.down, "back again")
	_near(_shooter.health, 100.0 + _cards[THICK_SKIN].more_health, 0.001, "health")
	_check(_target.cards.is_empty() and _target.health == 100.0, "nobody else has it")


func test_whoever_cannot_decide_gets_any_of_them() -> void:
	await _card_duel(10.0)
	var seen := {}
	for i in 40:
		_shooter.cards = PackedInt32Array()
		_shooter.offer = PackedInt32Array([VAMPIRE, THICK_SKIN, STOMP])
		_shooter.appear_at(_shooter.spawn)
		_check(_shooter.cards.size() == 1 and _shooter.offer.is_empty(), "one card")
		seen[_shooter.cards[0]] = true
	var kinds := seen.keys()
	kinds.sort()
	_check(kinds == [VAMPIRE, THICK_SKIN, STOMP] or kinds.size() == 3, "each of them now and then: %s" % [kinds])


# --- The deck -------------------------------------------------------------


func test_you_choose_between_three_different_ones() -> void:
	var seen := {}
	for i in 200:
		var offer := Deck.deal(_cards, PackedInt32Array())
		_check(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "%s" % [offer])
		for number in offer:
			seen[number] = true
	_check(seen.size() == _cards.size(), "%d kinds came up" % seen.size())


func test_nobody_gets_a_card_more_often_than_it_helps() -> void:
	for number in _cards.size():
		var held := PackedInt32Array()
		while Deck.may_have(_cards, held, number):
			held.append(number)
		_check(held.size() == _cards[number].most, "%s: %d times" % [_cards[number].title, held.size()])
		for i in 30:
			_check(number not in Deck.deal(_cards, held), "%s does not come again" % _cards[number].title)


func test_there_are_only_keys_for_two_abilities() -> void:
	var held := PackedInt32Array([LEARNED + GRAPPLE, LEARNED + CLOAK])
	for i in 50:
		for number in Deck.deal(_cards, held):
			_check(number < LEARNED, "no third ability")
	_check(not Deck.is_fair(_cards, held + PackedInt32Array([LEARNED + BLINK])), "nor in what others say")


func test_a_match_without_an_end_runs_out_of_cards_and_not_into_a_mistake() -> void:
	var held := PackedInt32Array()
	for i in PLENTY:
		var offer := Deck.deal(_cards, held)
		if offer.is_empty():
			break
		held.append(offer[0])
	var most := Loadout.ABILITIES
	for number in LEARNED:
		most += _cards[number].most
	_check(held.size() == most and Deck.deal(_cards, held).is_empty(), "%d cards, then no more" % held.size())
	_check(Deck.is_fair(_cards, held), "and all of that is fair")
	var perks := Perks.of(_cards, held)
	_check(perks.health > 0.5 and perks.haste < 1.4 and perks.hands < 1.5, "nobody gets out of hand")


func test_what_nobody_can_have_is_not_fair() -> void:
	_check(Deck.is_fair(_cards, PackedInt32Array()), "none")
	_check(Deck.is_fair(_cards, PackedInt32Array([VAMPIRE, STOMP, VAMPIRE])), "a few")
	for held: Array in [[STOMP, STOMP], [-1], [_cards.size()], [VAMPIRE, VAMPIRE, VAMPIRE]]:
		_check(not Deck.is_fair(_cards, PackedInt32Array(held)), "%s" % [held])


# --- Feet -----------------------------------------------------------------


func test_with_a_second_dash_you_dash_twice_in_the_air() -> void:
	for cards: Array in [[], [DOUBLE_DASH]]:
		var sim := await _high_up()
		sim.mover.tuning = _perks(cards).tuned(sim.mover.tuning)
		sim.at(_origin() + Vector3.UP * 60.0)
		for i in 3:
			sim.press_dash()
			sim.run(0.4)
		_check(sim.count(PlayerMover.Event.DASH) == 1 + cards.size(), "%d dashes" % sim.count(PlayerMover.Event.DASH))
		if cards:
			_check(sim.s.stamina > MoveTuning.new().dash_cost * 0.8, "and there is something left for a wall")


func test_with_a_long_breath_stamina_is_back_in_half_the_time() -> void:
	var sim := await _on_floor()
	sim.mover.tuning = _perks([LONG_BREATH]).tuned(sim.mover.tuning)
	sim.s.stamina = 0.0
	sim.run(MoveTuning.new().stamina_refill * 0.5 - 0.1)
	_between(sim.s.stamina, 0.9, 0.999, "of the bar just before")
	sim.run(0.15)
	_near(sim.s.stamina, 1.0, 0.0001, "of the bar")


func test_sticky_feet_kick_off_more_walls_and_hold_you_longer() -> void:
	var plain := MoveTuning.new()
	var own := _perks([STICKY_FEET]).tuned(plain)
	_check(own.wall_kicks == plain.wall_kicks * 2, "%d kicks" % own.wall_kicks)
	_check(own.latch_time == plain.latch_time * 2.0 and own.wall_run_time == plain.wall_run_time * 2.0, "twice as long")
	_check(plain.wall_kicks == MoveTuning.new().wall_kicks, "the numbers of everybody else stay as they are")


func test_a_featherweight_is_faster_and_has_less_health() -> void:
	await _card_duel(10.0)
	var light: Featherweight = _cards[FEATHERWEIGHT]
	var thick: ThickSkin = _cards[THICK_SKIN]
	var ways: Array[float] = []
	for cards: Array in [[], [FEATHERWEIGHT], [THICK_SKIN]]:
		_shooter.cards = PackedInt32Array(cards)
		_shooter.appear_at(_shooter.spawn)
		_shooter.look_at_point(_at(-50, 1.6))
		_shooter.walk(Vector2(0, 1))
		await _wait(1.0)
		var from := _shooter.position
		await _wait(1.0)
		ways.append(from.distance_to(_shooter.position))
		_shooter.walk(Vector2.ZERO)
		var more: float = {FEATHERWEIGHT: -light.less_health, THICK_SKIN: thick.more_health}.get(cards[0] if cards else -1, 0.0)
		_near(_shooter.health, 100.0 + more, 0.001, "health")
	_near(ways[1] / ways[0], 1.0 + light.faster / 100.0, 0.01, "times as far")
	_near(ways[2] / ways[0], 1.0 - thick.slower / 100.0, 0.01, "times as far with a thick skin")


func test_your_own_feet_and_those_of_an_overdrive_add_up() -> void:
	await _card_duel(10.0)
	_shooter.cards = PackedInt32Array([FEATHERWEIGHT, LEARNED + OVERDRIVE])
	_shooter.appear_at(_shooter.spawn)
	_shooter.hold_ability(0)
	await _physics_ticks(3)
	var overdrive: Overdrive = _abilities[OVERDRIVE]
	var light: Featherweight = _cards[FEATHERWEIGHT]
	_near(_shooter._command.haste, (1.0 + light.faster / 100.0) * overdrive.faster, 0.001, "times as fast")
	_near(_shooter._trigger.haste, overdrive.hands, 0.001, "times as fast hands")


func test_a_stomp_throws_everybody_near_you() -> void:
	for has_it: bool in [false, true]:
		await _card_duel(4.0)
		_shooter.cards = PackedInt32Array([STOMP] if has_it else [])
		var used: Array[AbilityUse] = []
		_shooter.used.connect(used.append)
		for i in 2:
			_shooter.jump()
			await _wait(0.2)
			_shooter._command.dive_pressed = i == 1
			await _physics_ticks(1)
			_shooter._command.dive_pressed = false
			await _wait(1.0)
			_check(used.size() == (1 if has_it and i == 1 else 0), "%d waves, only after a dive" % used.size())
		_check(_hits.size() == (1 if has_it else 0), "%d hits" % _hits.size())
		if has_it:
			_check(_hits[0].ability == _abilities[SHOCKWAVE] and _target.position.x > _at(5.0).x, "thrown away")
			_check(_shooter.uses.wait[SHOCKWAVE] == 0.0, "nothing has to rest")
			_near(_shooter.position.y, _origin().y, 0.05, "it does not lift them")


# --- Hands ----------------------------------------------------------------


func test_quick_hands_shoot_and_load_faster() -> void:
	await _card_duel(20.0)
	_shooter.cards = PackedInt32Array([QUICK_HANDS])
	_near(_shooter.pace(), 1.15, 0.001, "times as fast")
	_shooter.take_out(RIFLE)
	await _wait(1.0)
	_shooter.hold_fire()
	await _physics_ticks(2)
	_near(_shooter._trigger.haste, 1.15, 0.001, "times as fast at the trigger")
	_shooter.cards = PackedInt32Array([QUICK_HANDS, QUICK_HANDS])
	_near(_shooter.pace(), 1.3, 0.001, "times as fast with two of them")


func test_spare_hands_load_what_you_put_away() -> void:
	for has_them: bool in [false, true]:
		var hands := Hands.new([_guns[RIFLE], _guns[SHOTGUN], _guns[KARAMBIT]])
		hands.trigger.has_spare_hands = has_them
		hands.state.loaded = [3, 1, _guns[KARAMBIT].shots] as Array[int]
		hands.take_out(2)
		hands.wait(_guns[RIFLE].reload_time - 0.1)
		_check(hands.state.loaded[0] == 3, "not a moment too soon")
		hands.wait(0.15)
		_check(hands.state.loaded[0] == (_guns[RIFLE].shots if has_them else 3), "%d in the rifle" % hands.state.loaded[0])
		var shotgun := _guns[SHOTGUN]
		hands.wait(shotgun.reload_time * (shotgun.shots if shotgun.loads_singly else 1))
		_check(hands.state.loaded[1] == (shotgun.shots if has_them else 1), "%d in the shotgun" % hands.state.loaded[1])


func test_spare_hands_leave_the_gun_you_hold_alone() -> void:
	var hands := Hands.new([_guns[RIFLE], _guns[SHOTGUN]])
	hands.trigger.has_spare_hands = true
	hands.state.loaded = [3, _guns[SHOTGUN].shots] as Array[int]
	hands.wait(_guns[RIFLE].reload_time * 2.0)
	_check(hands.state.loaded[0] == 3, "%d in the gun in hand" % hands.state.loaded[0])
	# It starts anew each time you put it away.
	for i in 3:
		hands.take_out(1)
		hands.wait(_guns[RIFLE].reload_time * 0.6)
		hands.take_out(0)
	_check(hands.state.loaded[0] == 3, "never away for long enough")


# --- Shots ----------------------------------------------------------------


## Somebody stands behind a wall, and another wall beside both of them is where a shot has to
## come off to get there.
func _around_a_corner() -> void:
	await _card_duel(16.0)
	_block(Vector3(8, 0, 0), Vector3(1, 6, 8))
	_block(Vector3(8, 0, -13), Vector3(40, 6, 2))
	await _settle()


## Half way along that wall, as high as the middle of whoever stands there.
func _mirror() -> Vector3:
	return Vector3(_at(8).x, (_shooter.eyes().y + _target.middle().y) * 0.5, _at(0, 0, -12).z)


func test_bullets_come_off_a_wall_once() -> void:
	await _around_a_corner()
	_check(_shoot(RAIL, _mirror()) == null, "without the card nobody is hit")
	_shooter.cards = PackedInt32Array([BOUNCING_SHOTS])
	var met: Array[Trace] = []
	_shooter.shot_landed.connect(func(_gun: Gun, where: Trace) -> void: met.append(where))
	var hit := _shoot(RAIL, _mirror())
	_check(hit != null and hit.gun == _guns[RAIL], "around the corner")
	_check(met.size() == 2 and met[0].from == Vector3.INF and met[1].from == met[0].point, "it is seen both ways")
	_near(met[1].distance, met[0].distance + met[1].from.distance_to(met[1].point), 0.05, "metres in all")
	_check(met[1].target == _target and _own_hits.is_empty(), "never whoever fired it")
	met.clear()
	_shoot(RAIL, _at(2, 0, -2))
	_check(met.size() == 2 and met[1].normal == Vector3.ZERO, "off the floor it goes into the sky")


func test_bullets_do_not_go_on_behind_whoever_they_hit() -> void:
	await _card_duel(10.0)
	_shooter.cards = PackedInt32Array([BOUNCING_SHOTS, BOUNCING_SHOTS])
	var met: Array[Trace] = []
	_shooter.shot_landed.connect(func(_gun: Gun, where: Trace) -> void: met.append(where))
	_check(_shoot(RAIL, _target.middle()) != null and met.size() == 1, "%d ways" % met.size())


func test_a_shot_that_comes_back_never_hits_you() -> void:
	await _card_duel(30.0)
	_block(Vector3(6, 0, 0), Vector3(1, 6, 8))
	await _settle()
	_shooter.cards = PackedInt32Array([BOUNCING_SHOTS])
	_shoot(RAIL, _shooter.eyes() + Vector3.RIGHT * 5.0)
	_check(_own_hits.is_empty() and _hits.is_empty(), "nobody is hit")


func test_rockets_come_off_a_wall_and_still_go_off_on_the_floor() -> void:
	await _around_a_corner()
	var bursts: Array[Vector3] = []
	_shooter.shot_burst.connect(func(_number: int, at: Vector3) -> void: bursts.append(at))
	_shoot(ROCKETS, _mirror())
	await _wait(1.5)
	_check(bursts.size() == 1 and bursts[0].z < _at(0, 0, -11).z and _hits.is_empty(), "without the card it goes off at the wall")
	_shooter.cards = PackedInt32Array([BOUNCING_SHOTS])
	_shoot(ROCKETS, _mirror())
	await _wait(2.0)
	_check(bursts.size() == 2 and _hits.size() == 1, "with it, it gets them (%d bursts, %d hits)" % [bursts.size(), _hits.size()])
	_shoot(ROCKETS, _at(3, 0, 3))
	await _wait(0.5)
	_check(bursts.size() == 3 and bursts[2].y < _origin().y + 0.5, "on the floor it goes off")


# --- Health ---------------------------------------------------------------


func test_a_vampire_gets_a_share_of_what_they_take() -> void:
	await _card_duel(10.0)
	_shooter.cards = PackedInt32Array([VAMPIRE])
	_shooter.health = 40.0
	_target.take(_hit(40.0, _shooter))
	_near(_shooter.health, 50.0, 0.001, "health after a hit for 40")
	var healed: Array[float] = []
	_shooter.healed.connect(healed.append)
	_target.take(_hit(Blade.DEADLY, _shooter))
	_near(_shooter.health, 75.0, 0.001, "health after a stab in the back")
	_check(healed.is_empty(), "without a sound")
	_shooter.take(_hit(40.0, _shooter))
	_near(_shooter.health, 75.0 - 0.4 * _shooter.rules.self_damage, 0.001, "nothing for what they do to themselves")


func test_a_vampire_never_gets_more_than_they_start_with() -> void:
	await _card_duel(10.0)
	_shooter.cards = PackedInt32Array([VAMPIRE, VAMPIRE])
	_shooter.health = 95.0
	_target.take(_hit(50.0, _shooter))
	_near(_shooter.health, 100.0, 0.001, "health")
	_target.appear_at(_target.spawn)
	await _physics_ticks(1)
	_shooter.health = 130.0
	_target.take(_hit(50.0, _shooter))
	_near(_shooter.health, 130.0, 0.001, "what a health pack gave them stays")


func test_wounds_close_after_a_while_without_a_hit() -> void:
	await _card_duel(10.0)
	_shooter.cards = PackedInt32Array([QUICK_HEALER])
	var healer: QuickHealer = _cards[QUICK_HEALER]
	_shooter.take(_hit(60.0, _target))
	await _wait(healer.after - 0.1)
	_near(_shooter.health, 40.0, 0.001, "health before that")
	await _wait(1.1)
	_near(_shooter.health, 50.0, 0.3, "health a second later")
	_shooter.take(_hit(5.0, _target))
	await _wait(1.0)
	_near(_shooter.health, 45.0, 0.3, "a hit starts it anew")
	await _wait(healer.after + 6.0)
	_near(_shooter.health, 100.0, 0.001, "never more than all of it")
	_check(_target.health == 100.0, "nobody else")


func test_a_parting_gift_goes_off_where_you_died() -> void:
	for gifts: int in [0, 1, 3]:
		await _card_duel(3.0)
		var cards := PackedInt32Array()
		cards.resize(gifts)
		cards.fill(PARTING_GIFT)
		_target.cards = cards
		var bursts: Array[int] = []
		_target.shot_burst.connect(func(number: int, _at_place: Vector3) -> void: bursts.append(number))
		_target.take(_hit(200.0, _shooter))
		_check(Nearby.all(Projectile.GROUP, _shooter).size() == gifts, "%d grenades" % gifts)
		await _wait(1.2)
		_check(bursts.size() == gifts and _own_hits.is_empty() == (gifts == 0), "%d bursts, %d hits" % [bursts.size(), _own_hits.size()])
		for number in bursts:
			_check(number >= PartingGift.FIRST and bursts.count(number) == 1, "a number of its own")
		if gifts:
			_check(_own_hits[0].shooter == _target and _own_hits[0].gun == _guns[GRENADES], "from whoever died")


func test_nothing_is_left_behind_in_the_lava() -> void:
	await _card_duel(3.0)
	_target.cards = PackedInt32Array([PARTING_GIFT])
	var hit := _hit(200.0, _target)
	hit.place = DeadlyPlace.Kind.LAVA
	_target.die(hit)
	_check(Nearby.all(Projectile.GROUP, _shooter).is_empty(), "no grenade")


# --- Abilities ------------------------------------------------------------


func test_an_ability_from_a_card_works_with_the_same_keys() -> void:
	await _card_duel(20.0)
	var used: Array[AbilityUse] = []
	_shooter.used.connect(used.append)
	_shooter.hold_ability(0)
	await _physics_ticks(2)
	_check(used.is_empty(), "without a card there is none")
	_shooter.hold_ability(0, false)
	_shooter.cards = PackedInt32Array([LEARNED + OVERDRIVE, VAMPIRE, LEARNED + CLOAK])
	_check(_shooter.equipped == [OVERDRIVE, CLOAK], "in the order in which they came: %s" % [_shooter.equipped])
	_shooter.hold_ability(1)
	await _physics_ticks(2)
	_check(used.size() == 1 and used[0].number == CLOAK, "the second key")
	_check(_shooter.carried.size() > 2 and not _shooter.has_one_gun(), "and all the guns stay")
	_shooter.cards = PackedInt32Array()
	_check(_shooter.equipped.is_empty() and _shooter.uses.running.is_empty(), "gone with the cards")
