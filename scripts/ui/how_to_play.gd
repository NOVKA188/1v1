extends ChapterPage
## The page of the menu that explains what you can do, and with which keys.

## The chapter that also tells about each card there is, with the numbers it has right now.
const ABOUT_CARDS := "Cards"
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
		["{all knife}", "With your melee weapon in hand you run faster, and hops and slides take you to a higher speed"],
		["Ring around the dot", "Your stamina. It fills up again while you are not on a wall"],
		["Green pad", "Throws you up"],
		["Pink tile", "Speeds you up the way you go"],
		["Big green drum", "Throws you across the map. Its arrows show where to"],
		["Shining gate or mirror", "Takes you to the other one of its colour, as fast as you went in"],
		["Roller coaster", "Jump onto its rail, and you ride along, faster than you run. Look and shoot wherever you like. {jump} takes you off with all your speed, {slide} lets you drop"],
		["{move_back} on a rail", "Turns you around, like every key that points against your ride"],
	],
	"Fighting": [
		["{all fire}", "Fire. While you slide, shots use up nothing"],
		["{all reload}", "Load the gun in your hand. It cannot fire meanwhile, and what was left in the magazine is gone. Only the shotgun and the launchers take one shot after the other, and a click fires what is in them at once"],
		["{all zoom}", "Zoom in, and shots stray less. The rail gun has a 4× scope, and no crosshair without it"],
		["{gun_1}, {gun_2}, {gun_3}", "Take out one of your three guns. You choose them on the page Guns, and your melee weapon too"],
		["{next_gun} or {previous_gun}", "Go through what you carry. {last_gun} takes out what you had before"],
		["{all knife}", "Your melee weapon: {fire} strikes, {zoom} strikes hard. The same key again shows it off. A hard strike in the back always kills"],
		["Baseball bat", "Swing just before a rocket, a grenade or a bolt of plasma gets to you, and it flies where you look and is yours. After a hard swing it is much faster and stronger. They can bat it back, too"],
		["{all inspect}", "Show off what you have in your hand. Every gun has a trick of its own. A shot or anything else you do ends it at once"],
		["Empty gun", "It loads by itself, but only in your hand. Taking out another one is quicker"],
		["Desert Eagle", "One shot to the head has enough for three of them, and two to the body kill. It only shoots straight while you zoom in, and throws your aim up, so wait for it or pull it back down"],
		["Revolver", "Hold {fire}, and one bullet after the other gets ready. Let go, and all of them leave at once. The more there are, the further they spread and the harder they throw you back"],
		["Rocket launcher", "Fire at your feet and jump: the blast throws you up"],
		["White cross", "Heals you. Its ring fills up until it is back"],
		["Red screen", "You have less than 20 health left. The redder it is, the closer you are to death"],
	],
	"Abilities": [
		["Match, Mode", "With abilities you have one gun, your melee weapon and two abilities. You choose those on the page Abilities, and none of them kills anybody by itself"],
		["One gun", "The weaker ones are faster and hit harder there. Their numbers are on the page Guns, behind More"],
		["{all ability_1}, {all ability_2}", "Use the first one, use the second one. The signs next to your shots show when they are ready again"],
		["Grapple", "Hold the key, and a line pulls you where you look. Let go to fly on. Near the top of a wall it throws you over the edge"],
		["Shockwave", "Throws everybody near you away and sends their shots back where you look. Aim at the floor to throw yourself up"],
		["Blink", "A jump ahead in no time, where your keys for running point, or else where you look"],
		["Rewind", "Takes you back to where you were three seconds ago, with some of the health you had. Nothing hits you on the way"],
		["Barrier", "Raises a wall where you look. It stops shots until it breaks, and you can run and hang on it"],
		["Swap", "You trade places with whoever is closest to your crosshair. You come out behind them, and they lose their speed"],
		["Cloak", "Hardly anybody sees you, as long as you are slow and far away. A shot or another ability gives you away"],
		["Overdrive", "For a few seconds you run, shoot and load faster, and are not tired"],
	],
	"Cards": [
		["Match, Mode", "With cards you have your three guns as usual, but each time you die, you pick one of three cards. It is yours until the match ends, so whoever is behind gets stronger"],
		["{gun_1}, {gun_2}, {gun_3}", "Take the first, the second or the third one, while you wait to be back. {jump} brings you back early, but only once you have one. If you cannot decide, you get any of them"],
		["Next to your health", "The cards you have. With {all scores} you see those of everybody"],
		["An ability", "The eight from above are cards, too. The first one you get is on {ability_1} and the second one on {ability_2}. Nobody has more than two"],
		["Free for all", "There you get none for blowing yourself up or falling somewhere. In a duel you do, because the other one gets the point"],
	],
	"Dodgeball": [
		["Match, Mode", "With dodgeball everybody only has a bat and a dash, and there is a single rocket. It passes through everybody else and kills whoever it is after"],
		["Ring around the rocket", "It is after you. A second ring closes in, and when the two meet it is time to swing. Out of view, a bigger ring is at the edge of the screen, with an arrow that points to where it comes from"],
		["{all fire}", "Bat it away. It flies where you face, straight on for a bit, and then turns to whoever is closest to there. Each swing makes it faster"],
		["{all zoom}", "Bat it away hard. Then it is 1.5 times as fast, but you have to begin earlier"],
		["{all ability_1}", "Dash to where you look, also up. If the rocket touches you on the way, or your trail a moment later, it flies off where you face. Then the dash needs 8 seconds"],
		["Looking aside", "Sends it off to the side or up, and from there it turns to them. So it comes around a corner or from behind"],
		["Running away", "Only gives you time. It finds its way around walls, though tight corners slow it down, and after 3 seconds without a hit it is faster than you"],
		["Nobody to fight", "Then it comes back to you every time, which is good practice"],
	],
	"Sumo": [
		["Match, Mode", "With sumo everybody only has a bat, and you stand on a pillar above the clouds. Push the others off. The last one standing gets the point, and a moment later the next round begins"],
		["{all fire}", "Push them. It throws them about 8 m, but only 2 if they run against it right away"],
		["{all zoom}", "Push them hard, three times as far. It takes a moment longer, and if you miss, they have time to hit you"],
		["Hurt", "The less health somebody has left, the further they fly, in the end twice as far. With none left they are out, too"],
		["Over the edge", "You are not lost yet. Turn around and dash back, or kick off the pillar. The two posts of the gate hold you for a moment, too"],
		["The rim", "It breaks off, one ring after the other, so nobody can keep away for ever. What shakes goes next, and only the middle always stays"],
	],
	"Descent": [
		["Match, Mode", "With descent all of you are on the same side, or you go alone. An elevator takes you down into the dark. On each of five floors you bring its power back, and then you run. At the bottom waits the Giant"],
		["Top of the screen", "What there is to do on this floor. Nobody has to die for it. Each thing that is done brings some light back, and somebody else who is after you"],
		["Fuses", "They hum softly until you see them. Walk over one, and you carry it in both hands. It belongs into the box next to the elevator. A click puts it down, so you have your gun again"],
		["Generators", "Stay next to one for 8 seconds until it runs. Together you are faster, but everybody around hears it"],
		["Breakers", "Walk up to one to throw it. All of them have to be thrown before the clock stops ticking, or they fall back"],
		["Cables", "One leads from the elevator to the closest thing to do. All others only begin a few rooms before it"],
		["The main switch", "Always the last thing to do, and far from the elevator. A sign shows where. The more of you stand next to it, the faster its lever goes over"],
		["Run", "Then the floor falls away behind you, one room after the other. Follow the green arrows. The elevator leaves as soon as everybody who can stand is on board. Whoever falls lies in the next room"],
		["Doors", "Without power you have to lift them, and together you are faster. Whatever is after you has to do it, too. With power they open by themselves. While you run, those with a red light jam"],
		["Shots", "They run out. The small number is what you carry besides the magazine. Golden bullets are one more box for each of your guns, a white cross heals you, and each of them is there only once"],
		["Somebody is down", "Stand in their ring for 3 seconds, and they get up with half of their health. If nobody is left on two feet, the run is over. Alone, you get up by yourself once on each floor"],
		["Keeping quiet", "They sleep until somebody comes close. Hold {slide} to crouch, and you get closer. A shot wakes whoever hears it through the doors, and they come and have a look. A melee weapon makes no noise"],
		["The fog", "You only see what is close, but the eyes of whoever comes for you shine through it. Get out of sight for a few seconds, and they lose you"],
		["The map", "It shows the rooms that any of you have been in, with what lies there and what there is to do. Light rooms have power. Below it stands the name of the room that you are in. {scores} shows a bigger one"],
		["Groans far away", "They come from where the closest one is. What you hear close by may not be there at all"],
		["Lights out", "Something is done, and somebody else is on their way. If nothing gets done for 80 seconds, a few of them find you, too"],
		["Everything is silent", "Then even the monsters do not dare to move for a while. A shot is not a good idea"],
		["Crawler", "Small, quick and never alone. It screeches before it leaps, so step aside or hit it then"],
		["Statue", "It only moves while nobody looks at it, and shots in its front do little. One of you keeps an eye on it while the other gets behind it. Many are only made of stone"],
		["Thrower", "Throws its own shining head, which bursts. A baseball bat sends it back"],
		["Brute", "Roars and runs straight ahead. Get out of its way, and if it hits a wall, it is dizzy for a moment"],
		["Stalker", "It follows whoever is most alone, and light flickers around it. Look at it and away again, and it is gone for a while. Stare at it or shoot at it, and it comes. It never goes where a lamp works. Nothing kills it, but enough shots drive it off"],
		["The Giant", "Jump over the wave when it stomps, and hide behind a post from its light. Its back is soft, but after a hard strike there it spins around"],
		["Match, Opponent", "How many there are, and how much they hurt"],
	],
	"The match": [
		["First to {goal}", "One point for every kill. With only two of you, also when they blow themselves up"],
		["{all scores}", "Hold it to see the kills, deaths, assists and accuracy of everybody"],
		["When they get you", "After a moment you see through their eyes how they did it, unless they come over to make fun of you. {jump} brings you back early"],
		["Top right", "Who killed whom, and with what. A gold head, a blade in the back or a crossed out scope tells how"],
		["Keeping quiet", "{hiding}"],
		["Void, lava and sharks", "Nobody survives them. Whoever hit you in the {push} seconds before gets the kill"],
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
		_add_chapter(chapter, CHAPTERS[chapter] + (_each_card() if chapter == ABOUT_CARDS else []))
	if Settings.admin.is_here():
		_add_chapter("Admin", FOR_THE_ADMIN)


## The abilities have a chapter of their own.
func _each_card() -> Array:
	return Settings.cards.filter(func(card: Card) -> bool: return not card is LearnedAbility)\
			.map(func(card: Card) -> Array: return [card.title, "{%s}" % card.title])


func _meanings() -> Dictionary:
	var rules := Settings.rules
	var hiding := "Is fine in this match"
	if rules.reveal_after > 0.0:
		hiding = "Make no sound for %d seconds, and they see you through walls. Standing and sneaking make none" % rules.reveal_after
	var by_keys := Settings.options.wall_jump == GameOptions.WallJump.KEYS
	var meanings := {
		goal = str(rules.kills_to_win),
		hiding = hiding,
		wall_jump = "where your keys for running point" if by_keys else "where you look",
		push = str(roundi(Fighter.PUSHED_IN)),
	}
	for card in Settings.cards:
		meanings[card.title] = card.line()
	return meanings
