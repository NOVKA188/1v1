class_name MatchRules
extends Resource
## What a match is played by.

const HELP := {
	health = "Health you both start with",
	self_damage = "How much your own blasts hurt you, compared to others",
}

@export_group("Match")
@export_range(25.0, 400.0, 25.0) var health := 100.0
@export_range(0.0, 100.0, 5.0, "suffix:%") var self_damage := 25.0
