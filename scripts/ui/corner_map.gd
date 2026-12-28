class_name CornerMap
extends FloorMap
## The same map, only small, in a corner of the screen for as long as somebody can walk around on a
## floor. It fills in with each room that any of you finds, and is too faint to take your eyes off
## the dark. Below it is the name of the room that you are in, for whoever wants to tell a friend.

const FAINT := 0.75
const SHADOW := Color(0.0, 0.0, 0.0, 0.3)
const AROUND := 8.0
const LETTERS := 16
const NAME := Color("aab2c2")

@onready var _game: Match = owner.game


func _init() -> void:
	_scale = 2.1
	modulate.a = FAINT


func _process(delta: float) -> void:
	visible = _is_needed()
	if visible:
		show_floor(_game.descent, owner.player)
	super(delta)


## Not while the big one is there, either.
func _is_needed() -> bool:
	var descent := _game.descent
	return descent.is_on() and descent.phase in [Descent.Phase.HUNT, Descent.Phase.CLEAR] and not descent.plan.is_bottom()\
			and not owner.gives_way and not %Board.visible


## What stands on the plates above its doors. Nothing in a hallway, or where nobody has put up any.
func room_name() -> String:
	var plan := _descent.plan
	var purpose := plan.room_near(_you.position).purpose
	return purpose.title if purpose and plan.theme.plate.a > 0.0 else ""


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size).grow(AROUND), SHADOW)
	super()
	draw_set_transform(Vector2.ZERO)
	var line := Vector2(0.0, custom_minimum_size.y + AROUND + LETTERS)
	draw_string(get_theme_default_font(), line, room_name(), HORIZONTAL_ALIGNMENT_CENTER, custom_minimum_size.x, LETTERS, NAME)
