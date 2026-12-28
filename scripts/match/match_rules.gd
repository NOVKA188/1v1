class_name MatchRules
extends Resource
## What a match is played by.

const HELP := {
	mode = "Three guns, one gun and two abilities, a bat and a dash against one rocket that gets faster with every hit, three guns and a card each time you die, only bats and a single life each round, or all of you together against what lives below",
	map = "The Octagon is the smallest. Temple Town and Coaster Park have room for five. Launch Site is made for dodgeball and Sky Pillar for sumo",
	opponent = "A dummy stands still, a target runs away. The others shoot back. In the descent, this is how dangerous the monsters are",
	opponents = "How many you fight. Friends take the place of the computer",
	kills_to_win = "Then the next match starts",
	health = "Health everybody starts with",
	health_packs = "White crosses that heal you. Their ring shows when they are back",
	respawn_after = "You wait this long until you are back, or until you press {jump}. In dodgeball it is never more than 3 s, and in sumo all of you are back for the next round",
	self_damage = "How much your own blasts hurt you, compared to others",
	slide_free_after = "While you slide, shots use up nothing. It starts this long after the slide began",
	reveal_after = "Make no sound for this long and they see you through walls. 0 turns it off",
}

## What everybody takes along: guns, a gun and abilities, a bat and a dash against the rocket,
## guns and whatever cards they pick, only a bat against each other, or guns against what lives
## on the floors below. Settings hold these numbers, so a new one goes to the end.
enum Mode { GUNS, ABILITIES, DODGEBALL, CARDS, SUMO, DESCENT }
enum Map { FIGURE_EIGHT, PLAYGROUND, OCTAGON, TEMPLE_TOWN, YIN_YANG, COASTER_PARK, LAUNCH_SITE, SKY_PILLAR }
## In the order of the menu. Settings and replays hold these numbers, so they never change,
## and a new one gets the next that is free.
enum Opponent { NONE = 0, DUMMY = 6, TARGET = 1, EASY = 2, MEDIUM = 3, HARD = 4, EXTRA_HARD = 5 }

## In dodgeball nobody has anything to do until everybody is back. It is still long enough to
## see how they got you.
const LONGEST_BREAK := 3.0
## In sumo everybody comes back this many seconds after a round is over.
const BETWEEN_ROUNDS := 3.0
## To read three cards takes this many seconds more.
const TO_READ := 2.0

## Everybody can choose these in the menu. The rest is up to the admin.
const FOR_EVERYBODY := ["mode", "map", "opponent", "opponents", "kills_to_win"]

@export_group("Match")
@export var mode := Mode.GUNS
@export var map := Map.FIGURE_EIGHT
@export var opponent := Opponent.EASY
@export_range(1, 4, 1) var opponents := 1
@export_range(1, 50, 1) var kills_to_win := 10
@export_range(25.0, 400.0, 25.0) var health := 100.0
@export var health_packs := true
@export_range(1.5, 15.0, 0.5, "suffix:s") var respawn_after := 5.0
@export_range(0.0, 100.0, 5.0, "suffix:%") var self_damage := 25.0
@export_range(0.0, 3.0, 0.01, "suffix:s") var slide_free_after := 0.05
@export_range(0.0, 60.0, 1.0, "suffix:s") var reveal_after := 10.0


## Seconds until you are back after somebody got you.
func time_out() -> float:
	if has_rounds():
		return BETWEEN_ROUNDS
	if mode == Mode.DODGEBALL:
		return minf(respawn_after, LONGEST_BREAK)
	return respawn_after + (TO_READ if has_cards() else 0.0)


## Whoever dies may pick a card.
func has_cards() -> bool:
	return mode == Mode.CARDS


## Whoever dies stays out until only one of them is left, who gets the point.
func has_rounds() -> bool:
	return mode == Mode.SUMO


## Everybody is on the same side, against the computer.
func is_together() -> bool:
	return mode == Mode.DESCENT


## Whether an option changes anything in this mode. Below there is no map to choose and nobody
## to fight, and a run ends by itself.
func matters(option: StringName) -> bool:
	return not (is_together() and option in [&"map", &"opponents", &"kills_to_win"])


## Whether this value of an option is one to choose from in this mode. A choice that is not
## counts as the first one that is.
func offers(option: StringName, value: int) -> bool:
	return not (is_together() and option == &"opponent" and value in [Opponent.NONE, Opponent.DUMMY, Opponent.TARGET])


## Nobody has anything else to take along.
func has_only_bats() -> bool:
	return mode in [Mode.DODGEBALL, Mode.SUMO]
