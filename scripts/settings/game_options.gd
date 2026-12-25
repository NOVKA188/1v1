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
	fullscreen = "F11 and Alt+Enter also switch this",
	vsync = "Stops the picture from tearing, but the mouse feels slower",
	frame_limit = "Most frames per second to draw",
	high_quality = "Smoother edges and soft shade. Turn it off if the game runs slowly",
}

## This one stands on the page with the keys.
const KEYS_HELP := {
	wall_jump = "Where it takes you: where you look, or where the keys you run with point",
}

enum WallJump { LOOK, KEYS }

@export_group("Settings")
@export_range(0.05, 8.0, 0.05) var mouse_sensitivity := 1.5
@export_range(0.1, 3.0, 0.05) var zoom_sensitivity := 1.0
@export_range(70.0, 120.0, 1.0, "suffix:°") var field_of_view := 103.0
@export var third_person := false
@export var killcam := true
@export var paint_of_others := true
@export_range(0.0, 200.0, 5.0, "suffix:%") var camera_motion := 100.0
@export_range(0.0, 100.0, 5.0, "suffix:%") var volume := 60.0
@export var fullscreen := true
@export var vsync := false
@export_range(30.0, 500.0, 10.0, "suffix:fps") var frame_limit := 240.0
@export var high_quality := true
@export var wall_jump := WallJump.LOOK
