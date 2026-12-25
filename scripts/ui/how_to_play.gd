extends ScrollContainer
## The page of the menu that explains what you can do, and with which keys.

## What to press or to look for, and what it does. Names in braces become your keys.
const CHAPTERS := {
	"Moving": [
		["{move_forward} {move_left} {move_back} {move_right}", "Run"],
		["{all jump}", "Jump. Hold it to keep hopping, every hop makes you faster"],
		["{move_forward}, {move_left} or {move_right} + mouse", "Turn while you hop to gain even more speed"],
		["{all slide}", "Slide. Jump out of it to keep the speed"],
		["{all dash}", "Dash where {move_forward} {move_left} {move_back} {move_right} point, for half of your stamina. In the air once until you land"],
		["{slide} twice in the air", "Dash straight down, for half of your stamina too. Keep holding it to slide off faster"],
		["{all latch}", "Hold it to hang on a wall, as long as your stamina lasts"],
		["{move_forward} along a wall", "Jump at it at a slant, and you run on it"],
		["{jump} at a wall", "Kick off {wall_jump}, and gain some height. The page Keys has a choice for it"],
		["{jump} at a white edge", "Edge boost. Jump at the last moment for the biggest push"],
		["{all knife}", "With the karambit in hand you run faster, and hops and slides take you to a higher speed"],
		["Ring around the dot", "Your stamina. It fills up again while you are not on a wall"],
		["Green pad", "Throws you up"],
		["Pink tile", "Speeds you up the way you go"],
		["Big green drum", "Throws you across the town. Its arrows show where to"],
		["Shining gate", "Takes you to the other one of its colour, as fast as you went in"],
	],
	"Fighting": [
		["{all fire}", "Fire. While you slide, shots use up nothing"],
		["{all reload}", "Load the gun in your hand. It cannot fire meanwhile, and what was left in the magazine is gone"],
		["{all zoom}", "Zoom in, and shots stray less. The rail gun has a 4× scope, and no crosshair without it"],
		["{gun_1}, {gun_2}, {gun_3}", "Take out one of your three guns. You choose them on the page Guns"],
		["{next_gun} or {previous_gun}", "Go through what you carry. {last_gun} takes out what you had before"],
		["{all knife}", "Karambit: {fire} slashes, {zoom} strikes hard, {reload} spins it. A hard strike in the back always kills"],
		["Empty gun", "It loads by itself, but only in your hand. Taking out another one is quicker"],
		["Desert Eagle", "One shot to the head has enough for three of them, and two to the body kill. It only shoots straight while you zoom in, and throws your aim up, so wait for it or pull it back down"],
		["Rocket launcher", "Fire at your feet and jump: the blast throws you up"],
		["White cross", "Heals you. Its ring fills up until it is back"],
	],
	"The match": [
		["First to {goal}", "One point for every kill. With only two of you, also when they blow themselves up"],
		["{all scores}", "Hold it to see the kills, deaths, assists and accuracy of everybody"],
		["When they get you", "After a moment you see through their eyes how they did it. {jump} brings you back early"],
		["Top right", "Who killed whom, and with what. A gold head, a blade in the back or a crossed out scope tells how"],
		["Standing around", "{camping}"],
		["Void and lava", "Nobody survives them. Whoever hit you in the {push} seconds before gets the kill"],
		["{all respawn}", "Start again, with a new match. With friends, only the host can"],
		["{all switch_view}", "First or third person"],
		["Replays", "That page keeps your last matches. Watch them again through anybody's eyes, slowly, or while you fly around"],
		["Esc", "This menu. With friends, the match goes on while it is open"],
	],
}
const KEY_WIDTH := 190.0
const GAP := 10

## The texts as written above, by the label that shows each of them.
var _texts := {}


func _init() -> void:
	name = "How to play"
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	add_child(list)
	for chapter: String in CHAPTERS:
		list.add_child(_chapter(chapter, CHAPTERS[chapter]))


func _ready() -> void:
	Settings.changed.connect(_fill_in)
	_fill_in()


func _chapter(title: String, lines: Array) -> Control:
	var box := PanelContainer.new()
	box.theme_type_variation = &"Box"
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	box.add_child(words)
	var heading := _label(title)
	heading.theme_type_variation = &"Heading"
	words.add_child(heading)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	words.add_child(grid)
	for line: Array in lines:
		var key := _label(line[0])
		key.theme_type_variation = &"Key"
		key.custom_minimum_size.x = KEY_WIDTH
		key.size_flags_vertical = SIZE_SHRINK_BEGIN
		grid.add_child(key)
		var what := _label(line[1])
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		grid.add_child(what)
	return box


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	_texts[label] = text
	return label


func _fill_in() -> void:
	var rules := Settings.rules
	var camping := "Is fine in this match"
	if rules.reveal_after > 0.0:
		camping = "Stay in one spot for %d seconds, and they see you through walls" % rules.reveal_after
	var by_keys := Settings.options.wall_jump == GameOptions.WallJump.KEYS
	var kicking := "where your keys for running point" if by_keys else "where you look"
	for label: Label in _texts:
		var text: String = _texts[label].replace("{goal}", str(rules.kills_to_win))\
				.replace("{camping}", camping).replace("{wall_jump}", kicking)\
				.replace("{push}", str(roundi(Fighter.PUSHED_IN)))
		label.text = Settings.keys.fill_in(text)
