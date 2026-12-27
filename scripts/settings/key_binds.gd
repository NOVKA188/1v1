class_name KeyBinds
extends Resource
## Which keys and mouse buttons do what. Every value is named after the input
## action it sets and holds up to two names, as in "Space" or "right mouse".
##
## A key's name stands for its place on a US keyboard, so the defaults sit in the
## same spot on every layout. label_of() gives what is printed on it instead.

const HELP := {
	move_forward = "Run where you look",
	move_back = "Run backwards",
	move_left = "Run to the left",
	move_right = "Run to the right",
	jump = "Hold it to keep hopping. At a wall it kicks off",
	slide = "Hold it to slide. When you are slow, you crouch. Twice in the air dashes straight down",
	latch = "Hold it to grab a wall",
	dash = "Dash where your keys for running point. In the air it works once until you land",
	respawn = "Back to the start, for a new match",
	fire = "Hold it to keep firing. The revolver fires when you let go",
	zoom = "Hold it to look closer. With a melee weapon it is a heavy strike",
	reload = "Load the gun in your hand. An empty gun loads by itself",
	gun_1 = "Take out your first gun",
	gun_2 = "Take out your second gun",
	gun_3 = "Take out your third gun",
	knife = "Take out your melee weapon. With it in hand, show it off",
	next_gun = "Take out the next gun",
	previous_gun = "Take out the one before",
	last_gun = "Back to the gun you had out last",
	inspect = "Show off what you have in your hand. Every gun has a trick of its own",
	ability_1 = "Use your first ability. In dodgeball it is a dash that sends the rocket back",
	ability_2 = "Use your second ability",
	scores = "Hold it to see the kills, deaths, assists and accuracy of everybody",
	switch_view = "Switch between first and third person",
}

const MOUSE_BUTTONS := {
	"left mouse": MOUSE_BUTTON_LEFT,
	"right mouse": MOUSE_BUTTON_RIGHT,
	"middle mouse": MOUSE_BUTTON_MIDDLE,
	"wheel up": MOUSE_BUTTON_WHEEL_UP,
	"wheel down": MOUSE_BUTTON_WHEEL_DOWN,
	"mouse 4": MOUSE_BUTTON_XBUTTON1,
	"mouse 5": MOUSE_BUTTON_XBUTTON2,
}

@export_group("Moving")
@export var move_forward: PackedStringArray = ["W"]
@export var move_back: PackedStringArray = ["S"]
@export var move_left: PackedStringArray = ["A"]
@export var move_right: PackedStringArray = ["D"]
@export var jump: PackedStringArray = ["Space"]
@export var slide: PackedStringArray = ["Ctrl", "C"]
@export var latch: PackedStringArray = ["E", "mouse 5"]
@export var dash: PackedStringArray = ["Shift", "mouse 4"]
@export var respawn: PackedStringArray = ["T"]

@export_group("Guns")
@export var fire: PackedStringArray = ["left mouse"]
@export var zoom: PackedStringArray = ["right mouse"]
@export var reload: PackedStringArray = ["R"]
@export var gun_1: PackedStringArray = ["1"]
@export var gun_2: PackedStringArray = ["2"]
@export var gun_3: PackedStringArray = ["3"]
@export var knife: PackedStringArray = ["4", "F"]
@export var next_gun: PackedStringArray = ["wheel down"]
@export var previous_gun: PackedStringArray = ["wheel up"]
@export var last_gun: PackedStringArray = ["Q"]
@export var inspect: PackedStringArray = ["Y"]

@export_group("Other")
@export var ability_1: PackedStringArray = ["X", "middle mouse"]
@export var ability_2: PackedStringArray = ["G"]
@export var scores: PackedStringArray = ["Tab"]
@export var switch_view: PackedStringArray = ["V"]


## Puts key names into a text. {jump} becomes the first key for jumping, and
## {all jump} becomes every key for it.
func fill_in(text: String) -> String:
	var names := {}
	for action: String in HELP:
		var labels := Array(get(action)).map(label_of)
		if labels.is_empty():
			labels.append("(no key)")
		names[action] = labels[0]
		names["all " + action] = " or ".join(labels)
	return capitalised(text.format(names))


static func capitalised(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## The name of the key or button in an event, or "" if there is none to use.
static func name_of(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		var button: Variant = MOUSE_BUTTONS.find_key(event.button_index)
		return button if button else ""
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		return OS.get_keycode_string(code) if code else ""
	return ""


## The other way around. Gives null for a name that means nothing.
static func event_for(key: String) -> InputEvent:
	if key in MOUSE_BUTTONS:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTONS[key]
		return click
	var code := OS.find_keycode_from_string(key)
	if code == KEY_NONE:
		return null
	var press := InputEventKey.new()
	press.physical_keycode = code
	return press


## What is printed on that key on the player's own keyboard.
static func label_of(key: String) -> String:
	# Without a screen, as in the tests, there is no keyboard to ask.
	if key in MOUSE_BUTTONS or DisplayServer.get_name() == "headless":
		return key
	var printed := DisplayServer.keyboard_get_label_from_physical(OS.find_keycode_from_string(key))
	return OS.get_keycode_string(printed) if printed else key
