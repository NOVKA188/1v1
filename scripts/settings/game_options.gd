class_name GameOptions
extends Resource
## Settings that are a matter of taste or hardware. None of them change how
## movement works. The menu lists them the same way as MoveTuning.

const HELP := {
	mouse_sensitivity = "Same scale as Counter-Strike 2, so you can copy your value",
	zoom_sensitivity = "While you zoom in. At 1 the picture moves as fast as without a zoom",
	field_of_view = "Side to side, on a 16:9 screen",
	third_person = "See your player from behind. {switch_view} also switches this",
	killcam = "See how they got you, through their eyes, while you wait to be back",
	paint_of_others = "See what the others have painted on themselves and their weapons",
	camera_motion = "Zoom, leaning, dips, shakes and wind lines. 0 keeps the view steady",
	volume = "All sounds",
}

## These have a page of their own. Everything that costs the graphics card a lot is there.
const GRAPHICS_HELP := {
	render_size = "Fewer pixels for the arena, blown up to your screen. Text and crosshair stay sharp",
	shadows = "Simple ones are rougher and end sooner",
	smooth_edges = "Against jagged edges. Full looks best, and costs the most of all",
	soft_shade = "Darker corners, where things meet",
	dark_floors = "How bright it is in Descent. Every screen shows the dark a little differently",
	frame_limit = "Above what your screen shows, it only costs power, but the mouse feels a little quicker",
	vsync = "Stops the picture from tearing, but the mouse feels slower",
	fullscreen = "F11 and Alt+Enter also switch this",
}

## This one stands on the page with the keys.
const KEYS_HELP := {
	wall_jump = "Where it takes you: where you look, or where the keys you run with point",
}

enum WallJump { LOOK, KEYS }
enum Quality { LOW, MEDIUM, HIGH }
enum Shadows { OFF, SIMPLE, FULL }
enum Smoothing { OFF, SIMPLE, FULL }

## What one click on the page sets. Low is for a PC without a real graphics card.
const QUALITIES := {
	Quality.LOW: {render_size = 65.0, shadows = Shadows.OFF, smooth_edges = Smoothing.OFF, soft_shade = false},
	Quality.MEDIUM: {render_size = 100.0, shadows = Shadows.SIMPLE, smooth_edges = Smoothing.SIMPLE, soft_shade = false},
	Quality.HIGH: {render_size = 100.0, shadows = Shadows.FULL, smooth_edges = Smoothing.FULL, soft_shade = true},
}
## The lowest frame limit stands for whatever the screen can show.
const AS_SCREEN := 20.0
## For a screen that does not tell.
const USUAL_SCREEN := 120.0

@export_group("Settings")
@export_range(0.05, 8.0, 0.05) var mouse_sensitivity := 1.5
@export_range(0.1, 3.0, 0.05) var zoom_sensitivity := 1.0
@export_range(70.0, 120.0, 1.0, "suffix:°") var field_of_view := 103.0
@export var third_person := false
@export var killcam := true
@export var paint_of_others := true
@export_range(0.0, 200.0, 5.0, "suffix:%") var camera_motion := 100.0
@export_range(0.0, 100.0, 5.0, "suffix:%") var volume := 60.0
@export_range(40.0, 100.0, 5.0, "suffix:%") var render_size := 100.0
@export var shadows := Shadows.FULL
@export var smooth_edges := Smoothing.FULL
@export var soft_shade := true
@export_range(50.0, 200.0, 5.0, "suffix:%") var dark_floors := 100.0
@export_range(20.0, 500.0, 10.0, "suffix:fps") var frame_limit := AS_SCREEN
@export var vsync := false
@export var fullscreen := true
@export var wall_jump := WallJump.LOOK


## The most frames per second on a screen that shows that many.
func most_frames(screen_rate: float) -> int:
	if frame_limit > AS_SCREEN:
		return int(frame_limit)
	return ceili(screen_rate if screen_rate > 0.0 else USUAL_SCREEN)


func use(wanted: Quality) -> void:
	for property: String in QUALITIES[wanted]:
		set(property, QUALITIES[wanted][property])


## Which of the qualities that is, or -1 for a mix of your own.
func quality() -> int:
	for one: Quality in QUALITIES:
		var values: Dictionary = QUALITIES[one]
		if values.keys().all(func(property: String) -> bool: return get(property) == values[property]):
			return one
	return -1
