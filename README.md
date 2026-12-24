# 1v1

A fast 1v1 first-person shooter, made with Godot 4.8. This first version is the
movement and an arena to try it in. There are no weapons and no opponent yet.

## Play

Run `1v1.exe` on 64-bit Windows, or open this folder in Godot 4.8 and press F5.

If the picture looks wrong or the game does not start, open a terminal in its
folder and run it with Vulkan instead of Direct3D 12:

```
.\1v1.exe --rendering-driver vulkan
```

## Controls

| Key | Action |
| --- | --- |
| W A S D | Run |
| Space | Jump. Hold it to keep hopping |
| Ctrl or C | Slide |
| Shift or right mouse | Hold to grab a wall |
| R | Start again |
| V | First or third person |
| Esc or Tab | Settings, keys and movement sliders |
| H | Show or hide the list of keys |
| F11 or Alt+Enter | Fullscreen on or off |

You can change every key except Esc, F11 and Alt+Enter: open the menu and go to
the Keys page. Mouse buttons and the wheel work too. Each action can have two keys,
and a key you give to one action is taken from any other.

If Windows asks about Sticky Keys when you use Shift, turn that shortcut off in
the Windows keyboard settings, or grab walls with the right mouse button.

## Moves

- **Bunny hop:** hold jump to keep hopping. While you push the way you go, every
  hop adds speed, up to 14 m/s.
- **Turn in the air:** turning while you hop goes faster still. Hold W, W with A
  or D, or only A or D, and turn the mouse the same way.
- **Slide:** press slide while running for a push. Slopes speed you up.
- **Slide jump:** jump during a slide to keep the speed and add a little more.
- **Wall latch:** hold grab next to a wall to hang on it, for 1.2 seconds in all
  before you have to land again.
- **Wall kick:** jump off a wall in the direction you look. Look at the wall to
  climb it. You get three kicks before you have to land again.
- **Wall run:** jump at a flat wall at a slant and keep holding W. You run along
  it for up to 1.6 seconds. Jump to kick off the way you look. The same wall
  gives no fresh run until you land or run on another wall.
- **Edge boost:** jump right as you leave a ledge, or kick off a wall right at its
  corner. White trim marks the edges where this works. The closer to the edge,
  the bigger the push.
- **Jump pad:** the green discs throw you 6 m up. You keep your speed, and your
  wall kicks and wall runs are fresh again.
- **Speed tile:** the pink tiles push you the way you are going, and for a second
  the ground does not slow you down.

Every boost gets weaker the faster you already are, so tricks add up without
running away.

## Change how it feels

Press Esc. The numbers that shape the movement have sliders, and changes work at
once. "Copy my movement values" copies the ones you changed. To make them the new
defaults, put them into `scripts/movement/move_tuning.gd`.

## How the code is laid out

| Folder | What is in it |
| --- | --- |
| `scripts/movement` | The rules of movement. `PlayerMover.step()` moves a player by one tick. The result depends only on their state, their keys, the movement values and the arena, so an online version can run the same step on a server and replay it. |
| `scripts/arena`, `scenes/arena` | The arena. `arena_half.tscn` is used twice, the second time turned around, so both sides are always equal. |
| `scripts/player` | Reads the keys, moves the camera, poses the figure you see in third person, plays sounds. |
| `scripts/settings`, `scripts/ui` | The saved settings, the speed display and the menu. |
| `tests` | Automatic tests. |
| `tools` | Makes the sounds and the licence file. |

## Test and build

`godot` stands for the Godot 4.8 program. Building needs its export templates.

```
godot --headless -s tests/run_tests.gd
godot --headless --export-release Windows build/1v1.exe
godot --headless -s tools/write_licenses.gd -- build/Licenses.txt
```

Add `-- slide` to the first line to run only the tests with "slide" in their name.

## Licences

The font is Barlow, under the SIL Open Font License (`fonts/OFL.txt`). The sounds
are made by `tools/make_sounds.py`. Godot is under the MIT licence.
