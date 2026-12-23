@tool
extends Node3D
## One player's side. The arena uses this scene twice, the second time turned
## half a circle, so both sides are always equal.

@export var team_color := Color("e8604c"):
	set(value):
		team_color = value
		_paint()


func _ready() -> void:
	_paint()


func _paint() -> void:
	for child in get_children():
		if child is ArenaBlock:
			child.team_color = team_color
