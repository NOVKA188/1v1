class_name MatchRules
extends Resource
## What a match is played by.

const HELP := {
	mode = "Three guns and a melee weapon, or one gun, a melee weapon and two abilities, for the computer too. You choose yours on their own pages",
	map = "The Octagon is the smallest. Temple Town and Coaster Park have room for five",
	opponent = "A dummy stands still, a target runs away. The others shoot back",
	opponents = "How many you fight. Friends take the place of the computer",
	kills_to_win = "Then the next match starts",
	health = "Health everybody starts with",
	health_packs = "White crosses that heal you. Their ring shows when they are back",
	respawn_after = "You wait this long until you are back, or until you press {jump}",
	self_damage = "How much your own blasts hurt you, compared to others",
	slide_free_after = "While you slide, shots use up nothing. It starts this long after the slide began",
	reveal_after = "Make no sound for this long and they see you through walls. 0 turns it off",
}

## What everybody takes along: guns, or a gun and abilities.
enum Mode { GUNS, ABILITIES }
enum Map { FIGURE_EIGHT, PLAYGROUND, OCTAGON, TEMPLE_TOWN, YIN_YANG, COASTER_PARK }
## In the order of the menu. Settings and replays hold these numbers, so they never change,
## and a new one gets the next that is free.
enum Opponent { NONE = 0, DUMMY = 6, TARGET = 1, EASY = 2, MEDIUM = 3, HARD = 4, EXTRA_HARD = 5 }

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
