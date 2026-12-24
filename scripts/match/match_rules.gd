class_name MatchRules
extends Resource
## What a match is played by.

const HELP := {
	opponent = "A target only runs away. The others shoot back",
	kills_to_win = "Then the next match starts",
	health = "Health you both start with",
	self_damage = "How much your own blasts hurt you, compared to others",
}

enum Opponent { NONE, TARGET, EASY, MEDIUM, HARD }

@export_group("Match")
@export var opponent := Opponent.EASY
@export_range(1, 50, 1) var kills_to_win := 10
@export_range(25.0, 400.0, 25.0) var health := 100.0
@export_range(0.0, 100.0, 5.0, "suffix:%") var self_damage := 25.0
