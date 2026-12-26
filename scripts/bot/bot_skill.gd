class_name BotSkill
extends RefCounted
## How well an opponent plays. A better one sees sooner and aims steadier, but none
## of them can do anything that you cannot.

## Nobody notices anything any sooner than this, so no opponent may either, in seconds.
const QUICKEST := 0.1

## Seconds between something happening and the opponent noticing. That goes for all that it
## sees, hears and feels.
var reaction := QUICKEST:
	set(value):
		reaction = maxf(value, QUICKEST)
## Degrees its aim wanders off, and how fast it can turn.
var shake := 0.0
var turning := 0.0
## How far it thinks ahead for shots that take time to arrive. 1 is right on.
var foresight := 0.0
## It fires while its aim is off by less than this many metres.
var slack := 1.0
## Seconds it keeps firing, and rests in between.
var burst := 0.0
var rest := 0.0
## Seconds until it goes somewhere else during a fight.
var restless := 0.0
## Tricks it thinks of before each move. With only one, it runs from spot to spot.
var ideas := 1
## While its gun is not ready it looks where it runs, and not at you.
var looks_away := false
## How many of its chances to dash it takes, from 0 to 1.
var dashes := 0.0
## How many of its chances to use an ability it takes, from 0 to 1.
var abilities := 0.0
## How often it goes for its blade once it stands next to you. A good one also
## comes from behind, and strikes hard when you will not get away in time.
var knifes := 0.0
var strikes_hard := false
## How many shots it bats back out of those that leave it the time for that, from 0 to 1.
var bats_back := 0.0
## How fast the rocket of a dodgeball match is, in m/s, when it misses every second time. At 0
## it never swings at it.
var keeps_up := 0.0
## Counts the seconds until a health pack is back, to be there on time.
var keeps_time := false
## Loads its guns whenever nobody is around, hides while it does, and comes for you while
## you do.
var fills_up := false
## Has its blade in hand while nobody is around, because that is faster.
var runs_light := false
## Aims at the head with a gun that needs only one hit there.
var aims_high := false
var shoots := true
## A dummy does not. It does nothing at all.
var moves := true


static func of(level: MatchRules.Opponent) -> BotSkill:
	match level:
		MatchRules.Opponent.DUMMY:
			return _make({shoots = false, moves = false})
		MatchRules.Opponent.TARGET:
			return _make({
				reaction = 0.4, shake = 4.0, turning = 300.0, restless = 1.6, ideas = 5, dashes = 0.25,
				abilities = 0.5, shoots = false})
		MatchRules.Opponent.EASY:
			return _make({
				reaction = 0.45, shake = 5.0, turning = 260.0, foresight = 0.5, slack = 1.0,
				burst = 0.7, rest = 0.9, restless = 2.2, dashes = 0.05, abilities = 0.25, knifes = 0.2,
				keeps_up = 34.0})
		MatchRules.Opponent.MEDIUM:
			return _make({
				reaction = 0.36, shake = 3.6, turning = 330.0, foresight = 0.65, slack = 0.85,
				burst = 1.0, rest = 0.65, restless = 1.8, ideas = 2, dashes = 0.18,
				abilities = 0.45, knifes = 0.35, keeps_up = 46.0, fills_up = true})
		MatchRules.Opponent.HARD:
			return _make({
				reaction = 0.28, shake = 2.4, turning = 420.0, foresight = 0.8, slack = 0.7,
				burst = 1.4, rest = 0.4, restless = 1.4, ideas = 5, dashes = 0.35,
				abilities = 0.7, knifes = 0.5, strikes_hard = true, bats_back = 0.4, keeps_up = 62.0,
				fills_up = true})
	return _make({
		reaction = 0.17, shake = 1.1, turning = 720.0, foresight = 1.0, slack = 0.45,
		burst = 3.0, rest = 0.1, restless = 0.9, ideas = 12, looks_away = true, dashes = 0.9,
		abilities = 0.95, knifes = 0.8, strikes_hard = true, bats_back = 0.75, keeps_up = 85.0,
		keeps_time = true, fills_up = true, runs_light = true, aims_high = true})


static func _make(values: Dictionary) -> BotSkill:
	var skill := BotSkill.new()
	for value: String in values:
		skill.set(value, values[value])
	return skill
