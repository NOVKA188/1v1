# 1v1

A fast 1v1 first-person shooter, made with Godot 4.8. It has quick movement, eight
guns, four melee weapons, eight abilities and eight maps. Play a duel with guns, with
abilities or with cards that make whoever dies a bit stronger, dodgeball with bats and a
single rocket, sumo on a pillar above the clouds, or a free for all, with up to four others:
friends online, the computer, or both. Or take an elevator down into the dark together, and
bring its power back on one floor after the other. Draw on your figure and your weapons for them
to see, and watch your matches again afterwards.

## Play

1. Download [1v1-windows.zip](https://github.com/NOVKA188/1v1/raw/HEAD/release/1v1-windows.zip).
   You need 64-bit Windows 10 or 11.
2. Right-click it and choose **Extract All**.
3. Double-click `Update` in the new folder.

`Update` gets the newest version if you do not have it yet, and then starts the game.
So start it that way every time, and you are always up to date. Your settings stay, and
the menu shows which version you have. Without internet, `1v1.exe` starts the game, too.
After an update, the game first tells you what is new, apart from the descent. The News
page keeps that.

You can also open this whole project in Godot 4.8 and press F5.

If the picture looks wrong or the game does not start, open a terminal in its
folder and run it with Vulkan instead of Direct3D 12:

```
.\1v1.exe --rendering-driver vulkan
```

If the game runs slowly, or your graphics card gets loud, press Esc and open the page
**Graphics**. **Low** is made for a weak PC: no shadows, no smooth edges, and only two
thirds of the pixels each way. **Medium** keeps the picture sharp and leaves out what
costs the most. You can also set each part by itself.

The game draws as many pictures as your screen can show, and fewer behind the menu or
another window. **Frame limit** on the same page changes that.

## Controls

| Key | Action |
| --- | --- |
| W A S D | Run |
| Space | Jump. Hold it to keep hopping |
| Ctrl or C | Slide. Twice in the air: dash straight down |
| Shift or mouse 4 | Dash where your keys for running point |
| E or mouse 5 | Hold to grab a wall |
| Left mouse | Fire, or strike with your melee weapon. Hold it to go on |
| Right mouse | Hold to zoom in. With a melee weapon: a heavy strike |
| 1 to 3, mouse wheel | Take out one of your three guns. While you are down, 1 to 3 pick a [card](#cards) |
| 4 or F | Take out your melee weapon. The same key again shows it off |
| Y | Show off what you have in your hand. Every gun has a trick of its own |
| Q | Back to what you had out last |
| R | Reload the gun in your hand |
| X or middle mouse, G | Use your first or your second [ability](#abilities). In [dodgeball](#dodgeball), X is a dash that sends the rocket back |
| T | Back to the start, for a new match. Online, only the host can do this |
| V | First or third person |
| Tab | Hold it to see the kills, deaths, assists, accuracy and cards of everybody |
| Esc | The menu: settings, match, guns, painting, online play, replays, keys and how to play |
| F11 or Alt+Enter | Fullscreen on or off |
| F1 or the key left of 1 | The console, only [for the admin](#change-how-it-feels) |

You can change every key except the last three in this table: open the menu and go to
the Keys page. Mouse buttons and the wheel work too: mouse 4 and mouse 5 are the two on
the side. Each action can have two keys, and a key you give to one action is taken from
any other.

On top of the same page you choose where a wall jump takes you: where you look, or where
the keys you run with point.

If Windows asks about Sticky Keys when you use Shift, turn that shortcut off in
the Windows keyboard settings, or dash with mouse 4.

## Guns

You carry three of these at a time. Press Esc and open the Guns page to choose them.
With friends, new guns come with your next life.

Press R to load the gun in your hand. It takes two to three seconds in which it cannot
fire, and whatever was left in the old magazine is gone. The shotgun and both launchers
take one shot after the other instead, and as soon as one is in, a click fires it at
once. An empty gun loads by itself, but none of them loads on your back, and one you put
away too early is still empty when you come back. So take out another one, or slide:
**while you slide, shots use up nothing**.

Shots stray less while you zoom in, most of all those of the shotgun. A small ring around
the dot fills up while you reload, and a white one runs out until a slow gun can fire
again. With the revolver, it has a piece for each bullet, and those that are ready light
up.

| Gun | Good at |
| --- | --- |
| Rifle | Steady damage at any range. Headshots count half more |
| Shotgun | Up close, where one full blast kills. From the hip it spreads wide, so zoom in when they are further away. Throws them back, and you too while you are in the air |
| Rocket launcher | The ground at their feet, and rocket jumps |
| Rail gun | Far away, with a 4x scope. Two hits kill, but it takes its time in between. There is no crosshair unless you look through the scope |
| Grenade launcher | Around corners. Bounces, then goes off |
| Plasma gun | Fills the air with bolts that are hard to run through |
| Desert Eagle | One shot to the head has enough for three of them, and two to the body kill. Zoom in for that, because from the hip it strays. Each shot throws your aim far up |
| Revolver | Your choice. A click is one exact bullet. Hold the button, and up to six get ready, one after the other. Let go, and all of them leave at once |

You always have a **melee weapon** with you as well, and it never runs out. Choose yours on
the same page:

| Melee weapon | Good at |
| --- | --- |
| Karambit | A bit of everything. A slash takes 30 health. It reaches 2.4 m, and slashes 2.5 times a second |
| Katana | Keeping them at a distance. A cut takes 45 health and reaches 2.9 m, but there are only 1.3 of them in a second. Whoever it kills falls apart in two halves |
| Butterfly knife | Right in their face. A hit only takes 25 health and reaches 2 m, but there are 3 of them in a second: two cuts and a stab |
| Baseball bat | Getting rid of them. A swing only takes 10 health, but throws them about 8 m away. A heavy strike takes 20 and throws them about 24 m, over everything that is low. The faster you come, the further they fly. Next to lava or the void, that is all it takes. Whoever it kills ends as a star in the sky. It also bats shots back |

From behind, each takes twice as much. A heavy strike with the right mouse button takes
65, 90, 50 or 20 health, but needs a moment to land, the longest one with the bat. In the
back it always kills, however much health they have. With a melee weapon in hand you are
15 % faster on your feet, and hops and slides take you to a higher speed.

**Batting shots back:** swing the baseball bat just before a rocket, a grenade or a bolt
of plasma gets to you. It flies where you look, as if you had fired it yourself. A swing
catches everything that comes within 2.7 m in front of you in the next 0.2 s. A light one
sends a shot back a little faster than it came. A heavy one makes it 1.5 times as fast and
as strong, which is enough for a rocket to kill whoever it meets, but you have to begin
0.4 s earlier. Whoever has a bat too can send it back to you, and each time it gets
faster, up to 100 m/s. It works with your own grenades as well. In the kill feed, a bent
golden arrow stands for a shot that was sent back.

Press Y to **show off** whatever you hold. Every gun and every melee weapon has a trick of
its own: the rail gun turns all the way around, the revolver twirls around your finger, and
the Desert Eagle flips through the air. Others see and hear it. A shot, a reload or
aiming ends it at once.

What is left of somebody shows what killed them. After a shotgun, only two legs still stand
there, a plasma gun melts them to a puddle, and each bullet of a revolver knocks one part off.

You have 100 health and get it back when you respawn, or from the white crosses on
every map. With less than 20 left, the edges of the screen turn red. Your own blasts
only do a quarter of the damage to you, but throw you just as far.

## Abilities

Set **Mode** on the Match page to **Abilities** for another kind of match. Everybody then
has one gun, the first one they chose, their melee weapon, and two of these eight abilities. Press
Esc and open the Abilities page to choose yours. With friends, new ones come with your next
life. The computer plays along: it picks two abilities for every life, and the harder it is,
the more often it uses them.

With three guns, each is there for something else. With a single one, some would nearly always
lose. So in this mode alone, those fire and load faster and take more health from others, and
the revolver is a little slower. The rest is as always.

| Gun | Fires and loads | Hits |
| --- | --- | --- |
| Rifle | 1.3 times as fast | 1.2 times as hard |
| Rocket launcher | 1.5 times as fast | 1.5 times as hard |
| Grenade launcher | 1.6 times as fast | 1.7 times as hard |
| Plasma gun | 1.4 times as fast | 1.4 times as hard |
| Revolver | 0.85 times as fast | as always |

| Ability | What it does | Ready again after |
| --- | --- | --- |
| Grapple | Pulls you to any wall or roof within 30 m while you hold the key, for 2 seconds at most. Let go on the way, and you fly on | 7 s |
| Shockwave | Throws everybody within 7 m away from you and takes 10 health. Shots that fly there turn around and go where you look. Aim it at a floor or a wall right in front of you, and it throws you off it | 8 s |
| Blink | Takes you 9 m ahead at once, where your keys for running point, also over gaps | 6 s |
| Rewind | Takes you back along your own way to where you were 3 seconds ago, with up to 40 of the health you have lost since then. Nothing hits you on the way | 13 s |
| Barrier | Raises a wall up to 12 m away, 5 m wide and 3 m high. It stands for 6 seconds unless 150 damage break it, and you can run, hang and jump on it | 11 s |
| Swap | You trade places with whoever is closest to your crosshair, up to 30 m away, and still have them in front of you. You keep your speed and they lose theirs. Whoever looked at you has you behind them now, and what was about to hit you hits them, even their own rocket | 12 s |
| Cloak | Leaves hardly anything of you to see for 4 seconds, or until you fire, strike or use your other ability. The faster and the closer you are, the more they see | 12 s |
| Overdrive | For 4 seconds, you move a quarter faster, fire, load and change guns almost a third faster, and never get tired | 14 s |

None of them kills anybody by itself. They get you to a better place or the others to a
worse one, and your aim does the rest. Two signs next to your shots show when they are
ready again.

Abilities bring a [map](#maps) of their own, Yin Yang, but you can play them on any other.
The game remembers for each mode where you played it last.

## Cards

Set **Mode** on the Match page to **Cards**. Everybody has three guns and a melee weapon as
usual, but each time you die, you pick one of three cards. It is yours until the match ends.
So whoever is behind gets stronger, and a match is not over before the last kill.

- Press 1, 2 or 3 while you wait to be back. That takes seven seconds here, which is enough
  to read them. As soon as you have picked one, jump brings you back early. If you cannot
  decide, you get any of the three.
- Your cards are next to your health, and Tab shows those of everybody. What the others pick
  also stands at the top right.
- In a duel you get one for every death, because the other one gets the point. In a free for
  all there is none if it was your own fault. Alone, you can try all of them out that way.
- The computer picks cards, too. Only a dummy and a target stay as they are.

| Card | What it does | In a match |
| --- | --- | --- |
| Double dash | One more dash in the air before you have to land, and each takes 30 % less of your stamina | once |
| Long breath | Stamina comes back twice as fast | once |
| Featherweight | You are 15 % faster, but start each life with 20 % less health | twice |
| Thick skin | You start each life with 30 % more health, but are 5 % slower | twice |
| Quick hands | You fire, load, strike and change guns 15 % faster | twice |
| Spare hands | The guns that you have put away load themselves, as fast as you would | once |
| Bouncing shots | Your shots come off walls once, instead of ending there. Rockets and bolts of plasma still go off on the floor, and grenades bounce as always | twice |
| Vampire | You get a quarter of the health that you take from others, up to what you started with | twice |
| Quick healer | After 3 seconds without a hit, a tenth of your health comes back every second | once |
| Parting gift | A grenade stays behind where you die, and goes off a moment later | three times |
| Sticky feet | Three more wall kicks before you have to land, and walls hold you twice as long | once |
| Stomp | When you land from a dash down, you throw everybody near you away, like a [shockwave](#abilities) | once |
| One of the [abilities](#abilities) | Works as it does in a match with those. The first one is on X and the second one on G | two |

No card changes how much a shot takes, how high you jump or how fast you fall. What you hit
is still up to you.

Cards have no map of their own, because they are fun on every one.

## Dodgeball

Set **Mode** on the Match page to **Dodgeball**, and all the guns are gone. Everybody has a
baseball bat and a dash, and there is a single rocket. It passes through everybody else, finds
its way around walls, and kills whoever it is after. Only they can send it back, and then it
goes after somebody else.

- It starts at 18 m/s, and each swing makes it faster: a light one by a tenth, and a heavy one
  by half, but you have to begin that one 0.4 seconds earlier. It can get as fast as 100 m/s.
  The number at the top of the screen tells how fast it is.
- It flies where you face. For a tenth of a second it hangs at your bat and turns along with
  you, so you can hit it first and then look where you want it. Then it goes straight on for
  8 m before it turns to whoever is closest to there. Aim past them, and it comes around a
  corner, over a roof, or from behind. Only if it would pass right by them, it turns sooner.
- X is a dash that only this mode has. It takes you 12 m to where you look, also up or through
  the air, and only a wall stops it. A rocket that is after you and touches you on the way
  flies off to where you face, as after a light swing. So does one that touches your trail, up
  to a quarter of a second after the dash. You can dash again after 8 seconds.
- While it is after you, there is a ring around it, and two short notes tell you when it has
  turned to you. If you cannot see it, there is a bigger ring at the edge of the screen, with
  an arrow that points to where it comes from. A second ring closes in, and when the two meet
  it is time to swing.
- In a tight curve it slows down, at most to half of its speed, so you can see it come around a
  corner. Half a second later it is as fast as before. Only a hit makes it faster for good.
- Nobody can run away or hide for ever. After three seconds without a hit, a slow one speeds
  up to 24 m/s, which nobody can run for long, and once it has lost sight of you for four, no
  wall stops it any more.
- When it has got somebody, the next one comes a second after at least two of you are there
  again. It goes after whoever made the last point. Nobody has to wait longer than three
  seconds to be back.

The computer plays along: the harder it is, the faster the rockets that it still meets, and
the more often it dashes past one that is too fast for its bat. With nobody to fight, the
rocket comes back to you every time, which is good practice.

Dodgeball brings a [map](#maps) of its own, too, Launch Site.

## Sumo

Set **Mode** on the Match page to **Sumo**. Everybody has a baseball bat and nothing else, and
you stand on a pillar high above the clouds. Push the others off. The last one standing gets
the point, no matter how many of you there are, and three seconds later the next round begins.

- A light swing throws somebody about 8 m, but only 2 if they run against it right away. A
  heavy one throws them 24 or 5, but it comes 0.4 seconds after you press, and it takes 1.3
  until you can strike again.
- Every swing also hurts, and the less health somebody has left, the further they fly: in the
  end twice as far. With none left they are out, too. A heavy one in the back always kills.
- A run-up adds less than with the bat in other modes, and a dash into them adds nothing. So it
  is about where you stand and when you swing, and not about who comes faster.
- Over the edge you are not lost yet. A dash takes you back, and so does a kick off the pillar
  if you turn around right away. The two posts of the gate hold you for a moment, too.
- The rim breaks off, one ring after the other, after 15, 25 and 35 seconds. Before that it
  shakes and turns red for 2.5 seconds. Only the middle, 7 m across, always stays. In the next
  round all of it is back.
- When you are out, you see how they did it, and then you look on from beside the ring.

The computer tries to stand between you and the middle. The harder it is, the sooner it gets
away from your swing, and the more often a dash saves it. With nobody to fight, nothing breaks
off, and you are back as usual.

Sumo brings a [map](#maps) of its own, too, Sky Pillar. You can play it on every other one as
well. There nothing breaks off.

## Descent

Set **Mode** on the Match page to **Descent**. Here all of you are on the same side, up to five,
and you can also go alone. An elevator takes you down into the dark, floor by floor, and at the
bottom waits the Giant. Everybody carries three guns, a melee weapon and a flashlight. The
floors are different in each run, and the map you chose does not matter. The first has 20 rooms
and hallways, the fifth 42, and nowhere is a dead end.

| Floor | What it was | What some of its rooms were for |
| --- | --- | --- |
| 1 | Offices | Meetings, the archive, the servers, the kitchen, the director |
| 2 | Storage | Containers, the loading dock, a cold room, sorting, a workshop, a second level with more shelves |
| 3 | Baths | A pool, showers, lockers, the laundry, a sauna |
| 4 | Boiler house | Furnaces, tanks, coal, pumps, a smelter |
| 5 | Nobody knows | See for yourself |

A plate above each door tells what is behind it, and the name of the room that you are in stands
below the small map, so you can tell a friend where you are. Nobody has put up any plates on the
fifth floor.

- Down there the elevator has no power, and almost no lamp works. Bring the power back, and
  nobody has to die for that. The first floor has three things to do and the fifth seven, and one
  more if there are three or more of you. The top of the screen tells how far you are.
- Each thing that is done brings the lamps of some rooms back. But for a moment all of them go
  out, and somebody else is on their way to you.
- The last thing to do is always the main switch, as far from the elevator as it gets. A sign shows
  where it is as soon as everything else is done.
- Then a siren goes off, all light turns red, and you have to run. The floor falls into the deep,
  one room after the other, right behind the last of you. It is 13 rooms back to the elevator on the
  first floor, and up to 26 on the fifth. Green arrows on the ground show the way, and so does a line
  on the map.
- Whoever falls with a room is down, and lies in the next one that is still there. Whatever sleeps
  along the way wakes up as you run past and comes after you, so do not stay to fight. If you are far
  ahead, the floor falls faster.
- The elevator leaves as soon as everybody who can stand is on board, or once nothing is left of the
  floor. On the way down you get back to half of your health.
- Doors are heavy. Without power, somebody has to stand in front of one and lift it, which takes a
  bit more than a second, and it falls shut again behind you. More people are faster. Whatever is
  after you has to do the same, except for a Brute that runs. With power a door opens by itself
  before you get there. While you run, all of them are open, but those that would make the way
  shorter jam, and a red light is on them.
- Fog hides whatever is more than about 16 metres away. What shines gets through it first: their
  eyes, and the head of a Thrower. The fog takes on the light of the lamp in the room that you
  are in.
- Away from the lamps your flashlight is all you have, and even your gun gets as dark as the room.
  Each shot lights it up for a moment, a heavy gun more than a light one. Some lamps swing, some
  flicker and buzz, and a few burst as soon as somebody is below them.
- Somebody has been there before you. They left warnings on the walls, and some of them are still
  there, each with a box beside them. Whoever wants to know what they were looking for has to look
  around, because nobody down there tells you.
- Some rooms have deep water, melted iron or nothing at all where there should be ground. Whoever
  falls in is down, and lies where they last stood. Monsters keep away from there.
- The statues of the second floor and below are often only made of stone. Those never move, but
  nobody can tell by looking.
- A small map in the corner shows all rooms that any of you have been in, with what lies there and
  what there is to do. Light rooms have power. A bright end is a door that nobody has gone through
  yet. Hold Tab for a bigger one.
- If the floors are too dark or too bright on your screen, change **Dark floors** on the page
  Graphics.
- Shots run out, except while you slide. You begin with two more boxes for each gun, and can
  carry three. Golden bullets are one more box for each of your guns, and a white cross is 50
  health. They lie in the rooms, and each is there only once. After a floor on which somebody
  went down, there is a bit more of both.
- Whoever is down is not lost. Stand in their ring for three seconds, and they get up with half
  of their health. If nobody is left on two feet, the run is over. Alone, you get up by yourself
  once on each floor.
- They sleep until somebody comes closer than nine metres, or four if you crouch. From the second
  floor on, one or two groups never sleep and go from room to room.
- A shot wakes whoever hears it within 13 metres, and noise only gets through doors, not through
  walls. They go to where it came from and have a look. A melee weapon makes no noise.
- Whoever has not seen you for three and a half seconds has lost you. They search the place where
  they last saw you, and then the rooms around it. Only the last few of a floor always know where
  you are, so you do not have to look for them.
- Jumps, slides, dashes and kills make no sound down there, so you hear your steps and whatever else
  is around.
- What groans, bangs or rings far away is where the closest one is. Whoever is dead makes no sound
  any more. What you hear close by may not be there at all, and your friends have not heard it.
- The floors echo, each in its own way. Your heart beats louder the worse it gets: while something
  is after you, or when you are hurt, alone or in the dark.
- The first ride is always calm. On the others something may happen, but nobody gets hurt on the
  way.
- Now and then all lamps fail, everything falls silent, and even the monsters do not dare to move.
  Nobody gets hurt by that either, but it is not a good moment for a shot.
- Rooms do not always stay as you left them, and your friends may not see what you see. On each floor
  there is one room that you hear before you find it. And if you want to know how deep a hole is, look
  into it. None of that hurts you.
- The run is not over yet when the Giant falls.
- From the second floor on, you are being followed. When it is close, all light around you flickers,
  and somebody whispers. The warnings on the walls tell you what to do about it, and so does the
  last row below.
- If nothing gets done for 80 seconds, a few of them find you. But when it gets really bad for one of
  you, nobody else comes by themselves until it is over, and for about half a minute after that.

| What to do | How |
| --- | --- |
| Fuses | They lie somewhere and hum softly until you see them. Walk over one, and you carry it in both hands, without a gun. Take it to the box next to the elevator, and a sign shows the way. A click puts it down. |
| Generators | Stay next to one for 8 seconds until it runs. Every friend who helps adds half of that pace. Everybody within 20 metres hears it. |
| Breakers | Walk up to one to throw it. Then a clock ticks, and all of them have to be thrown before it is over, or they fall back. It is enough for one person who knows the way, so find them first or share them out. |
| The main switch | It only moves once everything else is done. Stand next to it until its lever is over. That takes 4 seconds with everybody there who can stand, and longer with fewer of you. |

The first floor brings fuses or generators, and each of the next two one more kind. A cable on
the ground leads from the elevator to the closest generator or breaker. All the others have to be
found, but over the last 24 metres a cable leads to each of them, too.

| Who | First on floor | What it does |
| --- | --- | --- |
| Crawler | 1 | Small, quick and never alone. It gets up walls, and screeches before it leaps. |
| Statue | 2 | Only moves while nobody looks at it, and then it is fast. Shots in its front do a quarter. So one of you keeps an eye on it while the other gets behind it. |
| Thrower | 3 | Keeps its distance and throws its own shining head, which bursts. A baseball bat sends it back. |
| Brute | 4 | Roars and runs straight ahead. If it hits a wall, it is dizzy for two seconds. |
| Stalker | 2 | Follows whoever is most alone, and stands in the dark where nobody looks, each time a bit closer. Look at it and away again, and it is gone for a while. Stare at it for almost two seconds, shoot at it, or do nothing about it for 45 seconds, and it screams and comes. It never goes into a room whose lamp works, and it is gone once you have to run. Nothing kills it, but enough shots drive it off, and so does a hard strike in its back. Whoever it hits has no light for a moment. |
| Giant | The bottom | Stomps, and you jump over the wave. Turns its light on you, and only the posts of the hall stop it. Hits with its arm whoever stands at its feet. Its back is soft. Three times it calls for crawlers, and the lights go out. |

**Opponent** on the same page says how many there are and how much they hurt. For each friend
who comes along there are half as many more, and more to find as well. The screen shows no
speed there, unlike everywhere else, and the Replays page does not keep these matches.

## Painting

Press Esc and open the Paint page. Choose yourself or a weapon on the left, and draw on it
with the left mouse button. The right one turns it, the wheel brings you closer, and the
middle one moves it.

| Tool | What it does |
| --- | --- |
| Brush | Draws, as wide as **Size of the brush** says |
| Fill | Colours everything around there that has the same colour, as far as that part goes |
| Eraser | Brings the plain colour back |
| Pick a colour | Takes one from what you have painted |
| Both sides | Paints the other side in the same way |

Ctrl+Z takes back the last thing you did, and Ctrl+Y does it again. Everything is saved at
once. Everybody you play with sees it, even while you are still drawing in the middle of a
match, and replays keep it. If you do not want to see what the others have painted, switch
off **Paint of others** on the Settings page.

## The match

The first to ten kills wins, and then the next match starts. Press Esc and open the
Match page to choose the opponent: nobody, a dummy that stands still, a target that
only runs away, or an easy, medium, hard or extra hard one. Each of the last four beats
the one before it about two times out of three. All of them play by your rules. They move
with the same moves and only know what they can see or hear. Whatever happens, they need a
moment to notice it: the easy one 0.45 seconds and the extra hard one 0.17, and none of them
ever less than 0.1. So if you drop in right in front of one, the first move is yours. They
have trained to stay fast without going straight on for long, so lead your shots and watch
for the next turn. The easy one takes it slower. They take three other guns in each life.
The better ones dash out of the way of your rockets and come from behind with their melee
weapon. With a baseball bat they send your rockets back if they see them coming early
enough, and throw you off if there is an edge behind you. They load their guns while
nobody is around, and come for you while you do. With abilities they take two others in
each life, too, and the better ones see more chances to use them. With cards they take any of
their three.

**Opponents** on the same page is how many you fight, from one to four. With more than
one it is a free for all: everybody against everybody, each in a colour of their own.

Hold Tab for the board. **K** counts the times your hit killed somebody, **D** how often
you died, and **A** the times something else killed somebody you had hurt in that life.
**Accuracy** is how many of your shots hit, which also stands under the score: a shotgun's
pellets are one shot. Melee weapons and shots that you sent back do not count.
The score at the top counts your kills. In a duel, blowing yourself up gives the other
one the point as well, and in a free for all nobody gets one for it. After the last
kill, the board stays until the next match starts.

When somebody gets you, you are out for five seconds, or for as long as **Respawn after**
in the [console](#change-how-it-feels) says. With cards it is two seconds more. The first
one shows what is left of you. Then comes the killcam: their last seconds before it, through
their eyes. Jump brings you back early, but not before 1.6 seconds are over, or before you
have picked a card. Without cards, that is all you wait if it was your own fault. After the
last kill of a match, everybody sees that one. The Settings page can turn the killcam off.

Your body stays where it falls until you are back, and your view goes along with it.

Some opponents have no manners. When they have got you in a duel, they may run over to your
body and crouch up and down on you. One in five shows off its weapon instead. You see that
from there, and no killcam. Every match brings another one: some never do it, some now and
then, and some after about half of their kills. They leave it if they could not be there in
time. So hurry back, because now you know where they are.

Every death also shows at the top right for five seconds: who did it, a picture of the
gun, and who died. A gold head means a hit on the head, a blade in the back a stab from
behind, and a crossed out scope a shot of the rail gun without looking through it. Your
own kills have a frame.

Do not hide: whoever makes no sound for 10 seconds is given away. Everybody else sees them
through walls, with an arrow and the distance, until they can be heard again. Steps, jumps,
dashes, shots, loading and changing guns all count. Standing still makes no sound, and
neither does sneaking around while you hold slide. A countdown warns you 3 seconds before.

## Play with friends

Press Esc and open the Online page. You all need the same version of the game, so
double-click `Update` if yours are different.

1. One of you clicks **Host**, then **Copy**, and sends the code to the others in any
   chat.
2. The others copy the code and click **Paste code and join**.

Up to four can join with the same code, also in the middle of a match. Two of you fight
a duel, and more a free for all. If the host sets **Opponents** on the Match page to
more than there are friends, the computer plays the rest. You can type in a name for
yourself on the Online page.

Often that is all. Some home routers keep a friend out. Then their game shows a
code, too, after a few seconds. They send it back, the host copies it and clicks
**Paste their code**, and the two games find each other.

On the same network you need no code: the host's game shows up on the Online page.

A match starts once everybody has closed the menu, and with more than two of you after
10 seconds at the latest. If you start the game twice on one PC to try it alone, the two
connect, but the match keeps waiting: only one window can be in front, and the other one
opens its menu.

The host's map and rules count for all of you. Yours come back when you leave. While
the host waits, they can go on playing against the computer.

### If you cannot connect

- Windows may ask whether 1v1 may use the network. Allow it. After a no it does not
  ask again: open Windows Security, go to Firewall & network protection, then to
  "Allow an app through firewall", click "Change settings" and tick 1v1.
- Some routers and many mobile networks change your address for everybody you talk
  to, so nobody can call you. It is enough if one of you has a router that opens a
  port: turn on UPnP in it, or forward UDP port 12662 to the host's PC.
- Or use a VPN that puts both PCs into one network, such as Tailscale or ZeroTier.
  Start it before you click Host, and the code works there as well.

### What the game sends

There is no server for the game. Each friend's PC talks to the host's directly, over UDP
port 12662 or one of the next three. A duel needs less than 0.1 Mbit/s each way. With
five players, the host's PC sends about 0.6 Mbit/s, and still less than 0.1 comes from
each friend. In the descent, the monsters add up to 0.1 for each friend. What you have painted
goes along in small pieces that leave room for the shots, so it can take some seconds until
everybody sees it.

The code contains the internet address of whoever made it, so only give it to people
you trust. To learn that address, the game asks a server of Google and one of
Cloudflare (STUN) when you host or join. They see your address, like every website
you open. It also asks your router to open the port, and to close it again later.

Each game decides itself what its shots hit, and nothing checks for cheats.

## Replays

The game keeps your last 20 matches, unless nobody got killed in them. Press Esc and open
the Replays page to watch one, or the match you are in right now.

| Key | What it does |
| --- | --- |
| Space | Stop, and go on |
| Left and Right | 5 seconds back or on |
| Up and Down | To the next kill, or to the one before |
| 1 to 5 | Look through the eyes of that player |
| V | See that player from behind |
| F | Fly around on your own. Hold the right mouse button to look around, move with the keys you run with, and turn the mouse wheel to fly faster |
| H | Hide everything but the picture |
| Esc | Back to the menu |

The marks on the line at the bottom are the kills, each in the colour of whoever made it.
Click anywhere on that line to go there. Next to the buttons below it you choose the
speed, from a quarter to four times as fast. Only while you play with friends it always
runs at normal speed, because their match goes on.

**Show the files** opens the folder with your replays. You can send one of the files to a
friend with the same version of the game, who puts it into that folder on their own PC.

## Maps

You can change the map on the Match page.

**Figure Eight** is made for duels. Red and teal mark the two halves, which are the
same map turned around, so nobody has the better side.

- Two yards meet in a small, contested middle. The way around both makes an eight,
  and every place has at least two ways in and out.
- There are three levels: the floor, the balconies with the bridge between them, and
  the roofs. Every route leads past the middle or above it.
- The big white cross under the bridge gives 50 health, up to 150, and is back after
  30 seconds. You can also drop onto it through the hole in the bridge. The small
  crosses in the corners give 25, up to 100, and are back after 15.
- Fast ways for good movers: slide under the low red or teal gate from the alley into
  the middle, or take the pink tile on the balcony into a wall run past the screen.

**Octagon** is the smallest one, for quick duels. A tower stands in the middle, and
whoever is on its roof sees the most.

- The big white cross lies at the bottom of the tower, in a tunnel. So the best place to
  look from is not the best place to heal.
- Many ways lead up: the ramps that wind around the tower, two jump pads, and wall kicks
  up the shaft inside. A dash straight down from the roof through that shaft is the
  quickest way to the cross.
- Two bridges lead over to galleries along the walls. Their long slides take you back
  down, and a pink tile with a kicker behind it throws you up onto the next one.

**Yin Yang** is round and made for duels. Red and teal lie around each other like the two
halves of the sign, and a deep drop winds through between them. Each side has a hill with
a tower on it, and a tail that climbs along the outer wall to the hill of the other side.

- Nobody survives the drop. Whoever hit you in the five seconds before gets the kill, but
  a dash can still take you back over the edge. Along the tail a low wall keeps you safe.
- The big white cross lies on the island in the middle, below everything else. Two
  ramps lead down to it through the gates in the violet walls, or you leap from a hill.
- From hill to hill it is 13 metres. A jump with a dash falls short, so jump off the very
  edge and dash, or take a wall run along a violet wall.
- The roofs of the violet walls are a way, too: from the bridge over the tower to the
  other hill, in full view of everybody.

**Launch Site** is where rockets start, and made for [dodgeball](#dodgeball). Each one rises
out of the silo in the middle, so everybody sees it come. Red and teal mark the two halves,
which are the same map turned around.

- Nobody survives a fall into the silo. It is 9 metres wide, too far for a plain jump, so
  dash on the way or jump off the very rim. The dash on X takes you right across, and also
  out again if you look up.
- The pit around it lies lower than the yards. A slide down one of the two yellow lanes
  carries you right over the silo and up onto the deck on the other side.
- The tanks, the truck and the container give you a moment to think, and the rocket a corner
  to come around. But every place has at least two ways out, and none of them hides you for
  long.
- The ways above are the quickest: a catwalk leads from each deck to the top of a gantry,
  whose arm reaches out over the pit. The big white cross at its end gives 50 health, up to
  150. The small ones lie in the tunnels below the decks.

**Sky Pillar** is a [sumo](#sumo) ring at dawn: a round pillar, 16 m across, that comes out of a
sea of clouds. Bales of straw mark its edge, and a roof like the one over a real ring hangs
above it, from a huge red gate.

- Nobody survives the fall into the clouds. Whoever hit you in the five seconds before gets
  the kill.
- It is the same from all sides, with nothing to hide behind. There is no health, either.
- Only the posts of the gate can hold somebody out there, 7 m away from the edge.

**Temple Town** is by far the biggest one, about 90 m across, for up to five of you. A
pagoda stands in the middle of it, with a shrine on a hill in the north, the canal in the
west, the market in the south, and a garden, a court and a bell foundry in the east.

- Walk into a gate that shines, and you come out of the other one of its colour, as fast
  as you went in. The blue ones lead from the shrine to the market, and the violet ones
  from the canal to the court.
- The big drum on the island in the foundry throws you across the town, onto the first
  floor of the pagoda. The small ones are jump pads.
- Nobody survives the molten metal around that island, or the clouds in the south-west,
  where the town wall is missing. Whoever hit you in the five seconds before gets the
  kill. A white line marks the edge, and a dash can still take you back.
- The big white cross lies on the top floor of the pagoda and gives 100 health, up to
  200. It is back after 45 seconds. One with 75 waits on a rock over the clouds, a leap
  away from the red bridge.
- The roofs are a way of their own. Drums and crates lead up to them, and most are close
  enough to jump from one to the next.

**Coaster Park** is an amusement park at dusk, 84 m across, also for up to five of you.
Around the carousel in the middle lie the station, a helter-skelter, a pirate ship, a
haunted house, a circus tent, bumper cars, a hall of mirrors and a swing ride.

- You can ride on every [rail](#moves). The yellow roller coaster goes all the way around
  the park and through most of its attractions, 250 m in less than 15 seconds. The pink
  rail winds around the tower, the green one runs past the hall of mirrors, and the blue
  one leads out over the water.
- Nobody survives the pool around the ship, because it is full of sharks. Whoever hit you
  in the five seconds before gets the kill.
- The big white cross lies on the blue rail, right above the sharks. It gives 100 health,
  up to 200, and is back after 45 seconds. Ride past, and it is yours.
- The cannon in the west shoots you over the carousel onto the deck of the ship. The
  shining mirror in the hall of mirrors leads into the haunted house, and back.

**Playground** has long ramps, a canyon and towers for trying out every move. The big
white cross stands on the crate in the middle, in everybody's sight. The small ones wait
on the lower round stone beside the deck, one leap away from it, and behind the canyon,
where a flight over the kicker at the end of the slide lane comes down.

## Moves

- **Bunny hop:** hold jump to keep hopping. While you push the way you go, every
  hop adds speed, up to 14 m/s.
- **Turn in the air:** turning while you hop goes faster still. Hold W, W with A
  or D, or only A or D, and turn the mouse the same way.
- **Slide:** press slide while running for a push. Slopes speed you up.
- **Slide jump:** jump during a slide to keep the speed and add a little more.
- **Dash:** goes 5 m where your keys for running point, or straight ahead if you hold
  none, and leaves you a little faster. It takes half of your stamina, and in the air it
  works once until you land. Follow it up with a jump, a slide or a wall, or save a jump
  that is too short with it.
- **Dash down:** press slide twice in the air, or on a wall, and you shoot straight down
  and fall on fast until you land. It takes half of your stamina too, but not your dash.
  Keep holding slide, and the hard landing turns into speed.
- **Wall latch:** hold grab next to a wall to hang on it, for up to 1.6 seconds.
- **Wall kick:** jump off a wall in the direction you look, or where your keys point if you
  chose that on the Keys page. It always carries you up a bit. Go straight at the wall to
  climb it. You get three kicks before you have to land again.
- **Wall run:** jump at a flat wall at a slant and keep holding W. You run along
  it for up to 3.2 seconds. Jump to kick off. The same wall
  gives no fresh run until you land or run on another wall.
- **Stamina:** dashes, wall latches and wall runs share one bar, the ring around the
  crosshair. An empty one takes 6 seconds to fill up, and it waits while you are on a
  wall.
- **Edge boost:** jump right as you leave a ledge, or kick off a wall right at its
  corner. White trim marks the edges where this works. The closer to the edge,
  the bigger the push.
- **Jump pad:** the green discs throw you 6 m up. You keep your speed, and your
  wall kicks and wall runs are fresh again.
- **Speed tile:** the pink tiles push you the way you are going, and for a second
  the ground does not slow you down.
- **Rail:** jump onto a rail of the Coaster Park and you ride along it at 17 m/s, and
  faster downhill. Look and shoot wherever you like. Your dash and your wall kicks are
  fresh again. Jump to leave it with all your speed, to the side your keys point to, or
  press slide to drop. A key against the ride turns you around.

Every boost gets weaker the faster you already are, so tricks add up without
running away.

## Change how it feels

The numbers behind the movement, the guns and the rules can be changed while playing,
but only on the admin's PC. That is the one with the file `admin.key`. Download it or put
it next to `1v1.exe`, then press F1 in the game. The key is then kept in the folder with
your settings. One next to the game is moved there, so you can pass the game's folder on.
Never give the key itself to anybody.

Press F1, or the key left of 1, for the console. It works the same whether you play alone
or online. Every value has a slider, a switch or a few choices there, and the line on top
is the quick way:

| Type | What it does |
| --- | --- |
| `rail damage` | Finds values. Every word makes the list shorter |
| `rail damage 80`, then Enter | Changes one |
| `health packs off`, then Enter | Switches something off, here the white crosses on every map |
| `reset rail damage`, `reset rail` or `reset`, then Enter | Puts one value, a whole gun or everything back |
| `changed` | Shows what you have changed |

Online, this works whoever hosts, and counts for everybody at once. What you change
in a friend's match ends with it. Their game only takes it because it is signed with
your key. But somebody who changes the program itself can still cheat, because each
game decides about its own player.

**Copy changes** copies what you changed. To make it the default for everybody, put it
into `scripts/movement/move_tuning.gd`, `scripts/match/match_rules.gd` or the gun's own
file in `scripts/guns`.

If you lose the key, make a new pair, put the public half into
`scripts/settings/admin.gd` and publish a new version:

```
openssl genrsa -out admin.key 3072
openssl rsa -in admin.key -pubout
```

## How the code is laid out

| Folder | What is in it |
| --- | --- |
| `scripts/movement` | The rules of movement. `PlayerMover.step()` moves a player by one tick. The result depends only on their state, their keys, the movement values and the arena, so tests can repeat it exactly. |
| `scripts/arena`, `scenes/arena` | The maps and what they are built from. Each has a `_half.tscn` that is used twice, the second time turned around, so both sides are always equal. |
| `scripts/guns`, `scenes/guns` | One file for each gun with its numbers, what shots do on their way, how the guns look, and what the hands do with them. |
| `scripts/abilities` | One file for each ability with its numbers and its picture, who uses which right now (`AbilityHandler`), and what of it stays in the arena for a while. |
| `scripts/cards` | One file for each card with its numbers, who may get which (`Deck`), and what all the cards of a fighter add up to (`Perks`). |
| `scripts/player` | What both fighters share, and what is only for you: the keys, the camera and the gun in your hands. |
| `scripts/bot` | The opponent: what it notices, how it aims and how it gets around. What it knows about the others is always a moment old (`Late`). `Runner` thinks of a few tricks five times a second, plays them through in its head with the real rules of movement, and does the best one. `Wrestler` is for the ring of a sumo match, and `Gloater` makes fun of you once you are down. |
| `scripts/paint` | What you draw: how the surface of a model lies on a flat sheet, the brush and the filling, and how all of it becomes a file. |
| `scripts/match` | The rules, the score, who gets the next rocket in dodgeball, when a round of sumo is over, and what two games tell each other during a match. |
| `scripts/descent` | The floors below. `Descent` runs the match, `FloorPlan` makes a floor out of nothing but a number, so all games have the same one, `BuiltFloor` builds it, and `Murk` is the fog on it. `ErrandPlan` says what there is to do there and `Errand` how far it is, and each kind of `Chore` has a file of its own. `EscapePlan` is the way back to the elevator in the end, `WayOut` shows it, and `Collapse` lets the floor fall behind you. `Doorman` looks after the doors. `Lair` looks after the monsters and says who hears what, and each kind of them has a file of its own, too. `Director` decides when somebody new comes and when you get a rest. Each floor has a file in `scripts/descent/rooms` with everything that its rooms were for (`Purpose`), and one function for each that puts there what belongs into it (`Furnisher`, `Thing`). `DepthTheme` says what else a floor looks like, and `Lining` what is on its walls. `Dressing` puts there who was there before you and what they have written with `Scrawl`, and `Fittings` what hangs from the ceiling and stands along the hallways. What you hear is up to `Hush`, with `Echo`, `Unseen` for what is not there, `Murmur` for the room that you hear from afar and `Dread` for how bad it is. `Behind` lets rooms change behind your back. `Elevator` knows what can happen on the way down, and its `Shaft` is what goes by outside. Of what is far bigger than all of it, only the part is there that somebody can see just then: `GreatEye`, `Beneath`, `Beyond`, `Awakening` and, in a few rooms, a `Watcher`. |
| `scripts/replay` | Writes down what happens in a match, keeps it in a file, and plays it again in an arena of its own, for the killcam and the Replays page. |
| `scripts/effects` | What flashes and sparks, and the marks shots leave on walls. |
| `scripts/bodies` | What each weapon leaves of whoever it kills. |
| `scripts/online` | Finds a friend's game and keeps in touch with it, and plays back the friend's moves smoothly. |
| `scripts/settings`, `scripts/ui` | The saved settings, the speed display, the menu and the admin's console. |
| `tests` | Automatic tests. |
| `release` | What players load: the whole game, the small part that changes with each version, and the update file that gets it. |
| `tools` | Sets up a new PC, runs all tests at once, makes the sounds, the shapes of the melee weapons and the licence file, compares the guns, trains the opponent, and finds its ways through a map. |

## Test and build

`godot` stands for the Godot 4.8 program. Building needs its export templates.
`tools/set_up.sh` gets both onto a Linux PC that has neither.

```
godot --headless --fixed-fps 120 -s tests/run_tests.gd
release/build.sh
```

Add `-- slide` to the first line to run only the tests with "slide" in their name.
`tools/test.sh` runs all of them at once, one file on each core, which is quicker.

The second line builds the game into `build` and packs what players load into `release`.
To publish a new version, raise `config/version` in `project.godot` first and write its
news into `scripts/ui/news_page.gd`, apart from what is new in the descent. Then run it, try
the game, commit and push. From then on `Update` finds it. Only the same versions can play
each other online.

The tests only use a pretend network. After changing how games talk to each other, let
two real ones, or up to five, fight on this PC for a minute and compare what they saw.
They can also use abilities, pick cards, play dodgeball or sumo, or go down together:

```
godot --headless -s tests/real_games.gd
godot --headless -s tests/real_games.gd -- 5
godot --headless -s tests/real_games.gd -- 2 abilities
godot --headless -s tests/real_games.gd -- 2 cards
godot --headless -s tests/real_games.gd -- 2 dodgeball
godot --headless -s tests/real_games.gd -- 2 sumo
godot --headless -s tests/real_games.gd -- 2 descent
```

The tests have no pictures either. After changing how paint is drawn, compare real ones:

```
godot -s tests/painted_pictures.gd
```

The same for the dead bodies, the abilities, the maps and the floors of the descent. These also
save what they saw:

```
godot -s tests/dead_pictures.gd -- dead.jpg
godot -s tests/ability_pictures.gd -- abilities.jpg
godot -s tests/map_pictures.gd -- maps.jpg
godot -s tests/below_pictures.gd -- below.jpg
```

The picture stops for a moment whenever the graphics card has to draw something for the first
time. So each match shows it everything before the fight, in a small picture that nobody sees:
`Effects.warm_up` what stands in the world, and `FirstLook` what is on the screen. On the way
down, `Effects.look_over` does the same with all of the next floor. This lets everything happen
once in real matches, and tells what was still new to the card:

```
godot --fixed-fps 20 -s tests/first_times.gd -- first.jpg
```

With `above` behind it only the matches against each other take their turn, and with `below`
only the floors of the descent. Those are drawn in low quality, because Godot prepares new
shapes by itself, but only for smooth edges.

`tests/update_tests.py` tests the update file. GitHub runs it on a real Windows whenever
that file changes. It also tries each new version there: it gets it the way a player
does, starts it, runs all tests, compares painted pictures, looks at the dead bodies, the
abilities, the maps, the floors of the descent and everything that happens for the first time,
and lets real games play each other: two in every mode, and five in a free for all.

After changing a gun or a card, let the computer fight itself to see how strong it is now, a
gun also as somebody's only one in a match with abilities:

```
godot --headless --fixed-fps 120 -s tools/balance.gd -- extra_hard 10
godot --headless --fixed-fps 120 -s tools/balance.gd -- extra_hard 10 abilities
godot --headless --fixed-fps 120 -s tools/balance.gd -- extra_hard 10 cards
```

Every gun meets every other one for 10 minutes, with nothing else to use. Then both
sides carry three guns and a melee weapon, and the last column shows how much a gun helps
whoever has it against somebody who does not. All maps get the same share of that. The lines
below the table tell what a melee weapon is worth, and how the four do against each other. With
abilities, there is only the first part, and `pace_alone` and `might_alone` of a gun are
there to even it out. With cards, both have three guns and three cards, others in every life,
and the table shows how much a card helps whoever has it against somebody who does not. Each
takes more than an hour. Computers aim and move in other ways than people, so take it as a
hint.

After changing how players move, let the opponent train again:

```
godot --headless --fixed-fps 120 -s tools/train_bot.gd -- running 30
godot --headless --fixed-fps 120 -s tools/train_bot.gd -- fighting 30
```

The numbers in `scripts/bot/runner.gd` say what it likes: speed, room ahead, being hard
to hit and so on. The training tries out other numbers and keeps what the best ones have
in common. What counts is how long it stays above a certain speed, how often shots at
where it seems to be going would miss, and how soon it gets to where it wants to be. The
second line trains it while somebody shoots at it. There the damage counts instead of
the way. The bar for the speed goes up as soon as it can hold it. In the end the tool
prints the numbers to put into that file.

After changing a map, let the opponent find its ways through it again:

```
godot --headless -s tools/write_paths.gd
```

## Licences

The font is Barlow, under the SIL Open Font License (`fonts/OFL.txt`). The sounds
are made by `tools/make_sounds.py`. Godot is under the MIT licence.
