# 1v1

A fast first-person shooter for two to five players, for Windows, made with Godot 4.8.
The [README](README.md) tells how it plays, how the code is laid out, and how to test,
build and change it. Read "How the code is laid out" and "Test and build" before the first
change. Here is only what it does not say.

## Set up

```
tools/set_up.sh          # Godot, the export templates and what draws without a graphics card
tools/test.sh            # all tests, about 2 minutes on 4 cores
tools/test.sh gun_tests  # one file
```

## Publish

- Players load the game from the **default branch**, `claude/hopeful-bohr-omj205`:
  `Update.bat` takes `raw/HEAD/release/1v1-update.zip`. A version on any other branch
  reaches nobody.
- Each version needs a higher `config/version` in `project.godot` and its own entry on top
  of `NEWS` in `scripts/ui/news_page.gd`. The game shows it once after the update. Without
  one, most tests fail. The owner wants all news about the descent hidden, so nothing in there
  tells about it. A version that changes nothing else gets an empty list, and then the page
  neither shows it nor opens by itself.
- First commit the sources. Then run `release/build.sh`, try the game, and commit
  `release/1v1-update.zip` and `release/Version.txt` as "Publish version X".
  `1v1-windows.zip` only changes along with Godot.
- The push starts the workflow "New version". It tries the game on a real Windows for 6 to
  10 minutes. Look at how it ends, because nothing else here runs on Windows with
  Direct3D 12.

## What holds for everything new

- Movement comes first. Plain jumps and gravity are as they should be.
- Plain colours, no textures. The figure is as plain as the one on a restroom door.
- The screen stays calm: no names of moves, thin little circles, and explanations only
  behind a "More" button.
- Everybody carries a melee weapon and three guns, or one gun and two abilities. In dodgeball
  it is only a bat and a dash, and in sumo only a bat. With cards it is three guns and one card
  more after each death. That dash is an ability whose `mode` is dodgeball: everybody has it
  there without choosing it, and the Abilities page does not show it. In the descent it is three
  guns whose shots run out.
  Each new weapon needs a trick of its own (`inspect`, Y), a dead body of its own
  (`scripts/bodies`), a picture in the kill feed, and motions that show whether it is loading
  or only getting ready again. The computer has to know how to use it, and the README, "How to
  play" and the news have to tell about it.
- These stay in every mode: the Desert Eagle takes 55 health with a shot to the body, and
  one to the head has enough for three people. A hard strike in the back always kills, only
  the Giant just loses a lot from it, and the Stalker runs off. Shots while sliding use up
  nothing. Every gun strays less when zoomed in.
- A card never changes what a shot takes, plain jumps or gravity, so skill still wins. A new
  one needs a picture, one short line that fits into its box, and a row in the README. The
  computer has to know what it does to it.
- The descent is about suspense, not about killing: nobody has to die for the elevator to go on.
  Whatever there is to do there sends you somewhere, keeps you there or makes you hurry, and
  brings some light and more monsters along. A new thing to do (`chore.gd`) needs a place in
  `ErrandPlan`, a line for the top of the screen and one for the arrival (`Errand`), a light that
  tells from far away whether it is done, a sound, a row in the README, and a turn in
  `tests/first_times.gd`.
- Each floor ends with a run and not with a fight. `EscapePlan` is a long way back from the main
  switch, `Collapse` lets everything fall right behind the last of you, and nobody waits at the
  elevator. So whatever is built there has to hang on one room (`BuiltFloor.cut_loose`) and stay out
  of the doors. What is below is never explained.
- Every room down there was for something, and whoever comes in has to see at a glance what it was. A
  new kind is one function in the file of its floor in `scripts/descent/rooms` and one line in its
  `purposes()`. Whatever somebody can run into keeps to whole metres, and at least 2 m stay free
  around it. Its name has to fit on a plate. Whatever fits within 3.5 m of the middle always has
  space. The fifth floor has no plates, and the deeper it is, the less sense a room makes.
- Rooms down there change once somebody has turned their back on them (`Behind`), each game for its
  own player. So the function of a room may ask whether that has happened (`has_changed`), but then
  only its looks may differ: the same things in the same order, the same solids, and no other luck
  than `wild`, or two games build two different rooms. Whatever can change tells where
  (`that_changes`), and a new room needs something that does.
- What has happened there is only told by what lies around and by a few words on the walls (`STORIES`
  and `LAST_WORDS` in `dressing.gd`), a bit clearer on each floor, and by one room on each floor
  (`that_tells`). All of it is about the same: something old sleeps far below, those who worked there
  dreamt of it, fed it, prayed to it, and wanted to wake it. Seven went down after them. Each lamp
  and each main switch wakes it a bit more, so it is you who does it. The game never says so, and
  neither does the README or anything on the screen.
- Whatever only frightens you there (`dressing.gd`, `unseen.gd`, the rides in `elevator.gd`) never
  hurts anybody, and what sounds far away is always where the closest monster is. It is in the one
  shape of its room or can only be heard, so it costs next to nothing. The README does not say what
  exactly happens, so nobody knows it before.
- What sleeps below is only ever seen in parts, and it is always the same: an eye with three slits,
  far too big, that shines in the one colour of `GreatEye` and makes everything else go dark and
  silent. It never does anything but look. `Beneath` goes by under a floor, `Beyond` is outside of
  the elevator, `Awakening` is the end after the Giant, and in a few rooms a `Watcher` looks at
  whoever comes in, as long as nobody hunts them. The ground of every arena can show it
  (`arena_painter.gdshader`, the global numbers `beneath` and `beneath_eye`), which costs nothing
  while it is not there. Even the monsters fear it (`Monster.State.COWER`).
- Whoever comes out of the dark there without anybody having done something asks the `Director`
  first. It adds up how bad it is for whoever has it worst, and nobody gets a fright without
  a rest before it. The Stalker cannot be killed and has to stay that way: light, looking away,
  enough shots or a strike in its back only get rid of it for a while.
- A new monster needs a shape and motions that tell what it is about to do (`scripts/descent`),
  sounds that end when it does (`say`), a picture in the kill feed, a row in the README, and a
  turn in `tests/first_times.gd`.
  Whatever it does leaves time to get out of the way. The floors are dark and full of fog, but
  whoever has a flashlight can see everything close by, and what comes for you has eyes that
  shine through the fog.
- Maps are built the way people build them for one against one: ways in circles, no dead
  ends, both sides equal. Those for a free for all have a theme and something to ride,
  fall into or go through.
- It has to run on a weak graphics card, so effects stay cheap. What Low, Medium and High
  mean is in `scripts/settings/game_options.gd`.
- Whatever is drawn in a way of its own (a shader, a transparent shape, another kind of
  drawing on the screen) has to be shown before the fight, in `Effects.warm_up` or
  `FirstLook`. Otherwise the picture stops for a moment the first time.
  `tests/first_times.gd` lets everything happen once. Add what is new there, too.
- `admin.key` opens the console on the owner's PC. It never goes into the repository, a
  log or a test. Only its public half is in `scripts/settings/admin.gd`.

## Code

- Tests first, with names that are sentences. A new file goes into `SUITES` in
  `tests/run_tests.gd`.
- Typed GDScript, tabs, small functions, no dead code. Comments (`##`) say why, in plain
  words. "Cannot infer the type" is an error, so write the type.
- `.uid` and `.import` files belong into git. After adding a class, a shader or a sound, run
  `godot --headless --import` twice. The second time it must not find anything wrong.
- Guns, maps, modes, opponents, abilities, cards and monsters are saved and sent as numbers. Add
  new ones at the end and never change the order. The same goes for `Say` in `online_match.gd`,
  `Tell` in `descent_post.gd`, `Kind` in `errand_plan.gd` and `State` in `chore.gd`.
- Tests and other scripts started with `-s` are compiled before the autoloads `Settings` and
  `Online` exist. So whatever they name as a type must not use those: movement, fighters,
  guns, abilities, cards, bodies, effects, the computer and the descent are handed their numbers
  instead, and `settings.gd` itself must not name `Online`. For the rest there is `load()` and `Variant`,
  after `await process_frame`.
- Online, the game of whoever fired decides what a shot hits, and the game of whoever is hit
  takes the health. After changing what they tell each other, let real games play
  (`tests/real_games.gd`).

## See it

There are pictures without a graphics card, too. Godot takes seconds for each one, so look
at a few, small ones:

```
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan \
	--audio-driver Dummy --resolution 1280x720 -s tests/dead_pictures.gd -- dead.jpg
```

`tests/map_pictures.gd` and `tests/ability_pictures.gd` show how to open a map and place
the camera.
