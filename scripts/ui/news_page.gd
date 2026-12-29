extends ChapterPage
## The page of the menu that tells what each version has brought. The menu opens it by
## itself when you play a new one for the first time.

## The latest version comes first. A test makes sure that none goes out without its news.
const NEWS := {
	"0.36.0": [
		["Was that chair here before?", "Rooms in the descent do not always stay as you left them. Turn around now and then"],
		["Ask your friends", "They may not see what you see"],
		["If you dare", "Some holes down there are not as empty as they look. Step closer and see for yourself"],
		["Listen", "On each floor there is one room that you hear before you find it"],
		["None of it hurts you", "That does not make it better"],
		["With friends", "After the run to the elevator, a friend could no longer see a few monsters on the next floor. Now everybody sees all of them"],
	],
	"0.35.0": [
		["You are very small", "Something in the descent is far bigger than the Giant. Nobody has ever seen all of it"],
		["When the lamps fail", "Now and then everything down there falls silent, and even the monsters do not dare to move. Better do not shoot then"],
		["One ride takes longer", "Once in each run. Look outside"],
		["After the Giant", "It is not over yet when it falls"],
		["Nobody gets hurt by it", "You are far too small for that"],
	],
	"0.34.0": [
		["Every room was something once", "You no longer walk through empty rooms in the descent, but through offices and kitchens, past containers and shelves, and through showers, furnaces and worse"],
		["Plates above the doors", "They tell what is behind a door. The room that you are in stands below the small map, so you can tell a friend where you are"],
		["Watch your step", "Some rooms have deep water, melted iron or nothing at all where there should be ground. Whoever falls in is down"],
		["Somebody was here before you", "They have written on more walls now, and some rooms show what they were up to. Nobody tells you more than that"],
		["The deeper you get", "The less it looks like a place that anybody has built"],
	],
	"0.33.0": [
		["The main switch", "The last thing to do on each floor of the descent is now far from the elevator. A sign shows where, and together you are faster"],
		["Then run", "The floor falls away behind you, one room after the other. It is 13 rooms to the elevator on the first floor, and up to 26 on the fifth"],
		["Green arrows", "They show the way on the ground, and so does a line on the map"],
		["Nobody waits at the elevator", "Whatever wakes up comes after you instead. The elevator leaves as soon as everybody who can stand is on board"],
		["If you fall", "You lie in the next room that is still there. Alone, you get up by yourself once on each floor"],
		["Do not look down", "Just run"],
	],
	"0.32.1": [
		["Quiet doors", "Doors in the descent no longer rattle and ring. You hear a soft scrape in your own room and the next one, and nothing when you only brush past"],
		["Calm fuses", "A fuse hums softly instead of beeping, less often, and only until you see it"],
		["Silent moves", "Down there, jumps, slides and dashes make no sound any more, and neither does a kill. You hear your steps, and whatever else is there"],
		["Darker", "All floors are darker now, the first three most of all. Brighter or darker still: Dark floors on the page Graphics"],
		["A map in the corner", "It is always there and fills in as you explore. Light rooms have power, a bright end is a door that nobody has gone through yet, and {scores} still shows the big one"],
	],
	"0.32.0": [
		["You are being followed", "From the second floor of the descent on, somebody tall stands in the dark and watches whoever is most alone. When your light flickers, it is close"],
		["Do not stare", "Look away again, and it is gone for a while. Stare at it or shoot at it, and it comes for you"],
		["It hates the light", "Nothing kills it. But it never goes where a lamp works, and enough shots or a hard strike in its back drive it off"],
		["The siren", "From the third floor on, no lamp helps you any more once everything is done. Run"],
		["Time to breathe", "When it gets really bad, nobody else comes by themselves until you have calmed down. Then it begins again"],
	],
	"0.31.0": [
		["Darker", "Away from the lamps of the descent, your flashlight is all you have. Even your gun gets as dark as the room, and each shot lights it up for a moment"],
		["Somebody was here before you", "They left words on the walls, and some of them are still there. Have a look at what lies next to them"],
		["Stone or not", "More statues stand around now. Many are only made of stone, but nobody can tell by looking"],
		["Listen", "The floors echo, each in its own way, and your heart tells you how bad it is. Not everything that you hear is there"],
		["Lamps", "Some swing, some buzz, and some do not last"],
		["The way down", "Only the first ride is always calm. But nobody gets hurt before the gate opens"],
	],
	"0.30.0": [
		["Bring the power back", "The descent is no longer about killing everybody. The elevator is dead when you get there. Carry fuses to it, start generators, or throw all breakers in one go"],
		["Something is coming", "Each thing that is done lights some rooms again. But first all lamps go out, and somebody else is on their way to you"],
		["Run", "Once everything is done, the siren goes off, all light turns red, and all of them wake up. The elevator needs 20 seconds to start"],
		["Both hands", "Whoever carries a fuse has no gun. A click puts it down"],
		["Heavy doors", "Without power you have to lift them, and you never know what is behind one. Whatever is after you has to lift them, too"],
		["You have to find it", "One cable shows the way to the closest thing. For the rest, listen and look around. {scores} shows what you have found"],
		["Do not wait", "If nothing gets done for 80 seconds, a few of them find you"],
	],
	"0.29.2": [
		["No more waiting for the next shell", "Click while you load the shotgun or a launcher, and what is already in it goes off at once"],
		["No shots you did not want", "A click while nothing is in it yet is forgotten, so it no longer fires later by itself"],
	],
	"0.29.1": [
		["Quiet once they are dead", "A monster in the descent makes no sound any more from the moment it dies. And once a floor is clear, nothing groans far away"],
		["No more hitches", "With Low or Medium on the page Graphics, the picture no longer stops for a moment when something down there comes into view for the first time"],
		["In a corner", "If you die in a corner, your view no longer ends up right inside what is left of you"],
	],
	"0.29.0": [
		["Much bigger floors", "A floor of the descent now has three times as many rooms, with hallways in between, and the way winds around"],
		["Fog", "You no longer see from one end to the other. First there are only eyes, or a head that shines. Once nobody is left, the fog lifts, so you find the way back"],
		["Not all of them at once", "Noise only gets through doors now, so a shot wakes those close by and nobody else. They go to where it came from and have a look"],
		["They can lose you", "Get out of sight, and they search the last place where they saw you. From floor 2 on, some never sleep and walk around"],
		["A map", "Hold {scores} to see the rooms that any of you have been in, and what still lies there"],
		["Listen", "What groans far away is where the closest of them is"],
		["More to find", "There are more boxes on each floor, and a hit takes a little less from you"],
	],
	"0.28.1": [
		["The elevator", "In a descent it no longer waits for ever for somebody who is away. With half of you on board it leaves after 30 seconds, and nobody stays behind"],
		["The Giant", "The picture no longer stops for a moment when it stomps for the first time"],
	],
	"0.28.0": [
		["Descent", "A new mode on the page Match, alone or with up to four friends, all on the same side. An elevator takes you down into the dark. Clear five floors, which are different in every run, and get past the Giant at the bottom"],
		["Shots run out", "You only have what you carry. Golden bullets and white crosses lie in the rooms, and each of them is there only once"],
		["Help each other up", "Whoever has no health left is down, but not lost. Stand in their ring for 3 seconds. Alone, you get up by yourself once on each floor"],
		["Four of them live there", "The Crawler screeches before it leaps. The Statue only moves while nobody looks at it. The Thrower throws its own shining head, and a bat sends it back. The Brute runs straight ahead until a wall stops it"],
		["The Giant", "Jump over its wave, hide behind a post from its light, and hit it in the back"],
		["How hard it is", "Opponent on the page Match says how many there are and how much they hurt"],
		["Accuracy", "A blast that hurts several at once now counts as one shot that hit, in every mode"],
	],
	"0.27.0": [
		["A dash that sends it back", "In dodgeball {ability_1} is a dash of its own now: 12 m to where you look, also up or across the pit. If the rocket touches you on the way, it flies off where you face"],
		["Your trail does that, too", "It stays behind you for a quarter of a second. So dash past the rocket or away from it, and it flies into your trail"],
		["Ready again after 8 seconds", "The sign at the bottom of the screen shows it. Until then you have your bat"],
		["The computer", "It dashes as well, the faster the rocket is for it, the more often. And whoever falls into the pit may now get out of it again"],
	],
	"0.26.0": [
		["It flies where you face", "In dodgeball the rocket now goes straight on for 8 m where you look, and only then turns to them. Send it to the side, over a roof or behind you, and you see it go there"],
		["Hit first, then look", "For a tenth of a second it hangs at your bat and turns along with you, until it leaves"],
		["Calmer corners", "The rocket no longer whips around a corner at full speed. In a tight curve it slows down for a moment, and only a hit makes it faster for good"],
	],
	"0.25.0": [
		["Sumo", "A new mode on the page Match: everybody only has a bat, and you stand on a pillar above the clouds. Push the others off. The last one standing gets the point, and a moment later the next round begins"],
		["The weaker, the further", "The less health somebody has left, the further a hit throws them, in the end twice as far. A swing with {fire} is quick, and a hard one with {zoom} throws three times as far, but takes a moment longer"],
		["Not lost yet", "Over the edge, turn around and dash back, or kick off the pillar. The two red posts beside it hold you for a moment, too"],
		["It gets narrow", "After 15 seconds the rim begins to break off, one ring after the other. What shakes goes next, and only the middle always stays"],
		["Sky Pillar", "The mode brings a map of its own: a sumo ring at dawn, high above the clouds, below a roof that hangs from a huge red gate"],
		["The computer", "It plays sumo, too. The harder it is, the sooner it gets away from your swing, and the more often a dash saves it"],
	],
	"0.24.0": [
		["A new Swap", "It no longer throws a ball. Press the key, and you trade places at once with whoever is closest to your crosshair, up to 30 m away"],
		["Behind their back", "They are still in front of you, but whoever looked at you looks the other way now. You keep your speed, and they lose theirs"],
		["Take that", "What was about to hit you hits them, even their own rocket"],
		["The computer", "It uses the new Swap once you look at it. If you trade places with it, it needs a moment to find you"],
	],
	"0.23.1": [
		["Featherweight", "The name of this card was cut off while you could pick it"],
	],
	"0.23.0": [
		["Cards", "A new mode on the page Match. You have your three guns as usual, but each time you die, you pick one of three cards. It is yours until the match ends, so whoever is behind gets stronger"],
		["How to pick", "Press {gun_1}, {gun_2} or {gun_3} while you wait to be back. As soon as you have one, {jump} brings you back early"],
		["20 cards", "One more dash in the air, shots that bounce, health for every hit, a grenade that stays behind when you die, and all eight abilities. They add up, and some of them cost you something"],
		["Who has what", "Your cards are next to your health. Hold {scores} to see those of everybody"],
		["The computer", "It picks cards, too, whenever you get it"],
	],
	"0.22.2": [
		["Smooth from the start", "The first hit of a match, the first strike with a blade and the red edge around the screen could stop the picture for a moment, most of all on a slower PC. Now all of that is ready before the fight begins"],
		["After a change, too", "The same goes for another quality on the page Graphics, in the middle of a match"],
	],
	"0.22.1": [
		["No more circles", "A medium opponent could run around you for half a minute without a single shot, too fast for its own aim. Now it slows down until it hits"],
		["What goes up", "Whatever a rocket or a grenade throws high up comes back down as fast as everything else. It used to sink, as if in water"],
	],
	"0.22.0": [
		["No manners", "Some opponents make fun of you once they have got you in a duel. They run over to your body and crouch up and down on you. A few show off their weapon instead"],
		["Each is different", "Every match brings another one: some never do it, some now and then, and some after about half of their kills"],
		["Get them for it", "You watch that instead of the killcam. {jump} brings you back early, and then you know where they are"],
		["Where you fall", "Your body stays there until you are back, and your view goes along with it"],
		["Knows its way", "Easy and medium opponents used to hesitate in front of a jump over lava or the void, and to run back and forth at the gates of Temple Town. Now they just go. And nobody flies off an edge after a blink any more"],
		["Fixed", "The game could crash when somebody left a dodgeball match right after a hard swing. Replays and your friends now see more exactly how the rocket gets around a corner"],
	],
	"0.21.1": [
		["The computer needs a moment", "Drop in right in front of an opponent, and it no longer pulls its knife at once. Whatever it sees, hears or feels, it notices a moment later: never sooner than 0.1 seconds, and the easy one takes 0.45"],
		["Surprises pay off", "That goes for a hit in the back, a noise behind a wall and a rocket from around a corner, too. If a blast throws an opponent, it aims past you for a moment"],
		["Dodgeball", "The sign that shows where the rocket comes from is three times as big, and the ring around the rocket is nearly twice as big"],
	],
	"0.21.0": [
		["Dodgeball", "A new mode on the page Match: everybody only has a bat, and there is a single rocket. It kills whoever it is after, unless they bat it away. Each swing makes it faster"],
		["When to swing", "While it is after you, there is a thin ring around it. A second one closes in, and when the two meet, press {fire}. A hard swing with {zoom} makes the rocket much faster, but takes a moment longer"],
		["Where it goes", "It flies off where you look, and then turns to whoever is closest to there. Send it around a corner, and they see it late"],
		["Launch Site", "The mode brings a map of its own. Every rocket rises out of the silo in the middle, and nobody survives a fall into it"],
		["The computer", "It plays dodgeball, too. The harder it is, the faster the rocket has to be before it misses. With nobody to fight, it always comes back to you, so you can practise"],
	],
	"0.20.0": [
		["Bat rockets back", "Swing your baseball bat just before a rocket, a grenade or a bolt of plasma gets to you. It flies where you look, and now it is yours"],
		["Two swings", "{fire} is quick and safe. A hard one with {zoom} takes a moment longer, but makes the shot 1.5 times as fast and as strong. A rocket then kills whoever it meets"],
		["Back and forth", "Whoever fired it can bat it back at you, faster every time. The good computers do that too, if they carry a bat"],
		["Your own ones", "Throw a grenade ahead of you, run after it and bat it on"],
		["Kill feed", "A bent golden arrow means that a shot was sent back. The Shockwave gets one, too"],
	],
	"0.19.0": [
		["Baseball bat", "A new melee weapon on the page Guns. It hardly hurts, but whoever it hits flies away"],
		["Two swings", "{fire} throws them about 8 m, and {zoom} winds up and throws them about 24 m. Come running, and they fly even further"],
		["Edges", "Bat somebody into the void, into the lava or to the sharks, and the kill is yours. A good computer does the same to you"],
		["Home run", "Whoever it kills flies out of the arena, and all that is left is a star in the sky. A hard strike in the back always kills, as with every melee weapon"],
	],
	"0.18.1": [
		["Even guns for abilities", "There you have a single gun, and some of them nearly always lost. Now the rifle, the plasma gun and both launchers fire faster and hit harder there, and the revolver is a little slower"],
		["Three guns", "In a match without abilities, all guns are as they were. The cards on the page Guns show the numbers for the mode you play"],
		["The computer", "It uses abilities too. Choose Abilities under Mode on the page Match, and it picks two for every life. The harder it is, the more often it uses them"],
		["Fixed", "The page Match could light up two modes or two maps at once"],
	],
	"0.18.0": [
		["Show off your gun", "Press {inspect}, and what you hold does a trick. Every gun has its own, and others see and hear it"],
		["Rail gun", "It turns all the way around, by 360 degrees. You can do that right after a shot, while its light comes back"],
		["All the others", "The revolver twirls around your finger, the Desert Eagle flips through the air, and a rocket jumps out and falls back in. Try the rest"],
		["Blades", "They are shown off with {inspect} too, or with {all knife} once more, as before"],
		["Nothing to lose", "A shot, a reload or aiming ends a trick at once"],
	],
	"0.17.0": [
		["Graphics", "A new page with three qualities. Low is made for a weak PC: no shadows, no smooth edges and fewer pixels. Medium stays sharp and leaves out what costs the most"],
		["One by one", "Render size, shadows, smooth edges and soft shade can also be set by themselves"],
		["Less work", "The game now draws as many pictures as your screen can show, not 240 a second on every PC. Behind the menu or another window it draws even fewer"],
		["If you want more", "Pull up Frame limit on the same page. The mouse then feels a little quicker"],
		["Your old choice", "Whoever had High quality off now has Medium"],
	],
	"0.16.0": [
		["Coaster Park", "A new big map for up to five of you: an amusement park at dusk, with a pirate ship, a haunted house, a circus and more. Choose it on the page Match"],
		["Ride the rails", "Jump onto a rail of the roller coaster, and it carries you through the whole park, faster than you can run. Shoot wherever you like on the way. The computer rides, too"],
		["On and off", "{jump} takes you off with all your speed, to the side your keys point to. {slide} lets you drop, and a key against the ride turns you around"],
		["Sharks", "The pool around the ship is full of them. Throw somebody in, and the kill is yours"],
		["The best health", "It lies on the blue rail, right above the sharks. Ride past to get it"],
		["Fixed", "On slow computers, the game no longer stops for a moment when somebody dies for the first time"],
	],
	"0.15.0": [
		["Ability duel", "A new mode on the page Match: everybody has one gun, a blade and two of eight abilities. It brings a map of its own, Yin Yang"],
		["Choose two", "The page Abilities has all eight. {ability_1} uses the first one, {ability_2} the second"],
		["What they do", "None of them kills by itself. They get you to a better place or the others to a worse one, and your aim does the rest. The computer uses them, too"],
		["Yin Yang", "Two halves lie around each other, with a deep drop between them. The best health waits on the island in the middle. Throw somebody down, and the kill is yours"],
		["Fewer words", "Guns and abilities only show their picture and their name now. Press More to read about one"],
		["Dead bodies", "The rail gun no longer leaves scraps, nobody stays on their feet after the revolver, and the killcam shows what is left of you for longer"],
	],
	"0.14.0": [
		["Dead bodies", "Every weapon now leaves one of its own kind. Your friends see it, too, and so do the killcam and your replays"],
		["Bullets", "The rifle leaves a limp body full of holes. The Desert Eagle throws them back in one piece. Each bullet of the revolver knocks one part off, and the rail gun burns them to ash from where it hit"],
		["Blasts", "After the shotgun, only two legs stand there for a moment. A rocket leaves black, smoking pieces, a grenade throws them high up until they come apart, and the plasma gun melts them to a puddle"],
		["Blades", "The karambit cuts them into four slices, the katana still into two halves. After the butterfly knife they drop to their knees and tip over"],
		["Shots to the head", "With every gun, the head flies off"],
	],
	"0.13.0": [
		["Revolver", "A new gun. Click for one exact bullet, or hold {fire} until up to six are ready. Let go, and all of them leave at once"],
		["How many", "The small ring around the dot has a piece for each bullet. Those that are ready light up. The more there are, the further they spread, and the harder they throw you back"],
		["What others notice", "Each bullet that gets ready lights up a chamber and clicks a little higher than the one before. Whoever is near you sees and hears how many are coming"],
		["The computer", "It uses the revolver, too, and gets more bullets ready the closer you are"],
		["Your first gun", "A match now begins with the gun of key {gun_1} in hand"],
	],
	"0.12.1": [
		["Hiding", "Whoever makes no sound for more than 10 seconds is now shown through walls, wherever they are. Steps, jumps, shots and loading make one, but standing and sneaking do not"],
		["Paint: fixed", "Undo after filling the katana no longer turns it black, and what you paint on it shows on the page. If one painting cannot be read, you keep the others"],
		["Paint: filling", "The colour is there as soon as you click, not a moment later"],
		["Paint: blades", "Both sides now paints the other flat of a blade, not another place on it. And the sheath of the katana can be painted, too"],
	],
	"0.12.0": [
		["Painting", "Draw on your figure and your weapons, on the new page Paint. Everybody you play with sees it, and your replays keep it"],
		["Tools", "A brush of any size, filling, an eraser, any colour you like, and a switch that paints both sides at once. Ctrl+Z takes the last stroke back"],
		["Paint of others", "The page Settings has a switch for it, if you do not want to see what they have drawn"],
	],
	"0.11.2": [
		["Butterfly knife", "It looks and moves like a real one now: a longer blade, shorter handles, two cuts and a stab, and new ways to flip it. It attacks 3 times a second instead of 5.5, and each hit takes 25 health instead of 20"],
		["Showing off", "With your blade in hand, press {all knife} again. {reload} no longer does it"],
		["Dummy", "A new opponent on the page Match. It stands still and never shoots, and comes back where it stood"],
		["Health packs", "The admin can switch them off under Match in the console. Then they are gone on every map, also for friends and in replays"],
	],
	"0.11.1": [
		["Console", "For the admin, also when you play alone. F1 now finds the key by itself: next to the game, in your downloads or on your desktop. If there is none, it says so"],
	],
	"0.11.0": [
		["Katana", "It hits harder and reaches further than the karambit, but swings slower. Whoever it kills falls apart in two halves"],
		["Butterfly knife", "It stabs faster than anything else, but only right in front of you, and each stab hurts less"],
		["Your blade", "Choose one of the three on the page Guns. With it in hand, {all knife} shows it off. The computer brings any of them, too"],
		["Red screen", "With less than 20 health left, the screen turns red. The middle stays clear, so that you can still aim"],
	],
	"0.10.0": [
		["Killcam", "You now wait 5 seconds until you are back, and see through their eyes how they got you. {jump} brings you back early, and the page Settings has a switch for it"],
		["Final kill", "Everybody sees the last kill of a match"],
		["Replays", "That page keeps your last matches. Watch them through anybody's eyes or from behind, slow them down, jump from kill to kill, or fly around"],
		["Temple Town", "It runs faster, because its sky is no longer worked out again for every picture"],
		["News", "After an update, this page opens once and tells you what is new"],
	],
	"0.9.0": [
		["Free for all", "Up to five of you in one match: friends online, the computer, or both. Choose how many you fight on the page Match"],
		["Temple Town", "A big map with a pagoda, gates that lead to each other, drums that throw you across the town, molten metal and a cliff"],
		["Plasma gun", "It hits harder, because it lost too many fights"],
		["Fixed", "The game starts on the map you chose last time. And it no longer crashes when the sound cannot keep up"],
	],
}

## The versions you have not read about yet.
var missed: Array = []


func _init() -> void:
	super()
	name = "News"
	var versions := NEWS.keys()
	missed = versions.slice(0, versions.find(Settings.news_read)) if Settings.news_read in versions else versions
	for version: String in versions:
		var top := _add_chapter("Version %s" % version, NEWS[version])
		if version in missed:
			var mark := _label("New")
			mark.theme_type_variation = &"Key"
			top.add_child(mark)
