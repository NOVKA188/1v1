extends ChapterPage
## The page of the menu that explains what you can do, and with which keys.

## Only the admin gets to see this one.
const FOR_THE_ADMIN := [
	["F1 or the key left of 1", "The console. It changes every value of the game, alone and with friends. It only opens on this PC, because the key is here"],
]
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
		["{all knife}", "With your blade in hand you run faster, and hops and slides take you to a higher speed"],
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
		["{gun_1}, {gun_2}, {gun_3}", "Take out one of your three guns. You choose them on the page Guns, and your blade too"],
		["{next_gun} or {previous_gun}", "Go through what you carry. {last_gun} takes out what you had before"],
		["{all knife}", "Your blade: {fire} slashes or stabs, {zoom} strikes hard. The same key again shows it off. A hard strike in the back always kills"],
		["Empty gun", "It loads by itself, but only in your hand. Taking out another one is quicker"],
		["Desert Eagle", "One shot to the head has enough for three of them, and two to the body kill. It only shoots straight while you zoom in, and throws your aim up, so wait for it or pull it back down"],
		["Revolver", "Hold {fire}, and one bullet after the other gets ready. Let go, and all of them leave at once. The more there are, the further they spread and the harder they throw you back"],
		["Rocket launcher", "Fire at your feet and jump: the blast throws you up"],
		["White cross", "Heals you. Its ring fills up until it is back"],
		["Red screen", "You have less than 20 health left. The redder it is, the closer you are to death"],
	],
	"The match": [
		["First to {goal}", "One point for every kill. With only two of you, also when they blow themselves up"],
		["{all scores}", "Hold it to see the kills, deaths, assists and accuracy of everybody"],
		["When they get you", "After a moment you see through their eyes how they did it. {jump} brings you back early"],
		["Top right", "Who killed whom, and with what. A gold head, a blade in the back or a crossed out scope tells how"],
		["Keeping quiet", "{hiding}"],
		["Void and lava", "Nobody survives them. Whoever hit you in the {push} seconds before gets the kill"],
		["{all respawn}", "Start again, with a new match. With friends, only the host can"],
		["{all switch_view}", "First or third person"],
		["Paint", "On that page you draw on your figure and your weapons. Everybody you play with sees it"],
		["Replays", "That page keeps your last matches. Watch them again through anybody's eyes, slowly, or while you fly around"],
		["Esc", "This menu. With friends, the match goes on while it is open"],
	],
}


func _init() -> void:
	super()
	name = "How to play"
	for chapter: String in CHAPTERS:
		_add_chapter(chapter, CHAPTERS[chapter])
	if Settings.admin.is_here():
		_add_chapter("Admin", FOR_THE_ADMIN)


func _meanings() -> Dictionary:
	var rules := Settings.rules
	var hiding := "Is fine in this match"
	if rules.reveal_after > 0.0:
		hiding = "Make no sound for %d seconds, and they see you through walls. Standing and sneaking make none" % rules.reveal_after
	var by_keys := Settings.options.wall_jump == GameOptions.WallJump.KEYS
	return {
		goal = str(rules.kills_to_win),
		hiding = hiding,
		wall_jump = "where your keys for running point" if by_keys else "where you look",
		push = str(roundi(Fighter.PUSHED_IN)),
	}
