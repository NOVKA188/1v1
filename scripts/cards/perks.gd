class_name Perks
extends RefCounted
## What all the cards that somebody holds add up to. Without any, nothing is different.

## How many times as much health they start a life with.
var health := 1.0
## How many times as fast their feet are, and their hands.
var haste := 1.0
var hands := 1.0
## So many more dashes in the air and kicks off walls before they have to land.
var dashes := 0
var kicks := 0
## Every dash takes this many times as much of their stamina.
var effort := 1.0
## Their stamina comes back this many times as fast, and walls hold them that many times as long.
var rest := 1.0
var grip := 1.0
## How many walls a shot of theirs comes off.
var bounces := 0
## The share of what they take from others that they get themselves.
var thirst := 0.0
## Without a hit for so many seconds, that share of their health comes back in every one.
var heals_after := INF
var healing := 0.0
## The grenades that they leave behind when they die.
var gifts := 0
## The guns that they have put away load themselves.
var has_spare_hands := false
## A dive that ends on the floor throws everybody around them.
var stomps := false
## The abilities that they can use, by their numbers.
var abilities: Array[int] = []


## Numbers that mean nothing do nothing.
static func of(deck: Array[Card], cards: PackedInt32Array) -> Perks:
	var perks := Perks.new()
	for number in cards:
		if number in range(deck.size()):
			deck[number].add_to(perks)
	return perks


## The numbers that their feet go by. Those of everybody else stay as they are.
func tuned(plain: MoveTuning) -> MoveTuning:
	if dashes == 0 and kicks == 0 and effort == 1.0 and rest == 1.0 and grip == 1.0:
		return plain
	var own: MoveTuning = plain.duplicate()
	own.air_dashes += dashes
	own.wall_kicks += kicks
	own.dash_cost *= effort
	own.stamina_refill /= rest
	own.latch_time *= grip
	own.wall_run_time *= grip
	return own
