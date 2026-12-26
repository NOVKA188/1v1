class_name MoveTuning
extends Resource
## Every number that shapes how movement feels, in metres and seconds.
##
## The admin's console builds its sliders from this file: add an exported
## value here plus a line in HELP, and it shows up as a slider.

const HELP := {
	run_speed = "Top speed on foot, with no tricks",
	blade_speed = "With a melee weapon in hand you run this many times as fast. Hops and slides add speed up to a higher limit, too",
	ground_accel = "How quickly you reach top speed",
	ground_friction = "How quickly you stop when you let go",
	overspeed_friction = "How fast extra speed bleeds off while running",
	crouch_speed = "Speed while crouched",
	gravity = "How hard you are pulled down",
	jump_height = "Height of a plain jump",
	coyote_time = "You can still jump this long after leaving a ledge",
	jump_buffer = "A jump pressed this early still counts on landing",
	ramp_jump = "How much a ramp's upward speed adds to a jump",
	hold_to_hop = "Holding jump keeps you hopping. Edge boosts still need a timed press",
	air_accel = "How hard W, S and diagonals push in the air",
	air_steer = "How fast holding W turns you toward where you look",
	hop_boost = "Speed gained by each hop straight after a landing",
	hop_cap = "Hopping straight adds no speed beyond this. Turning still does",
	strafe_gain = "Speed gained by turning in the air. A or D alone gives more than W",
	soft_cap = "Boosts fade out as you get near this speed",
	slide_min_speed = "You need this much speed to start a slide",
	slide_boost = "Push at the start of a slide",
	slide_cooldown = "Wait before the next slide push",
	slide_cap = "Slides add no speed beyond this. Edges, kicks and strafing still do",
	slide_friction = "How fast a slide slows down on flat ground",
	slide_steer = "How fast you can turn while sliding",
	slope_pull = "How strongly a slope speeds up a slide going down",
	slope_drag = "How strongly a slope slows down a slide going up",
	drop_slide = "Share of a hard fall turned into slide speed",
	slide_jump_boost = "Push from jumping out of a slide",
	stamina_refill = "Time an empty stamina bar takes to fill up again. It waits while you are on a wall",
	dash_cost = "How much of the stamina bar a dash takes",
	dash_length = "How far a dash takes you, where your keys point or straight down",
	dash_time = "How long a dash lasts",
	dash_boost = "Speed a dash adds for good",
	dive_speed = "How fast you go on falling after a dash down. A slide turns part of it into speed",
	air_dashes = "Dashes before you must land again. The one down does not count",
	wall_reach = "How close a wall must be to grab or kick it",
	latch_time = "How long you can hang on walls with a full stamina bar",
	latch_grip = "How hard you brake when you grab a wall",
	latch_memory = "How long a latch keeps the speed you arrived with",
	kick_speed = "Slowest speed you leave a wall with",
	kick_boost = "Extra speed from a wall kick",
	kick_up = "Upward push of a wall kick. Looking up adds to it",
	climb_kick = "Upward push when you kick while facing the wall",
	wall_kicks = "Wall kicks before you must land again",
	wall_run_time = "How long you can run along walls with a full stamina bar. 0 turns it off",
	wall_run_speed = "Slowest speed of a wall run. If you arrive faster, you stay faster",
	edge_boost = "Push from leaving a ledge or wall corner right at its edge",
	edge_window = "How far from the edge, in time, still counts",
	edge_perfect = "This close to the edge gives the full push",
	edge_min_drop = "A ledge must be at least this high to count",
	pad_height = "How high a green jump pad throws you",
	tile_boost = "Speed gained on a pink speed tile",
	tile_glide = "After a speed tile, the ground does not slow you down for this long",
	rail_speed = "Slowest speed on a rail. If you arrive faster, you stay faster",
}

@export_group("Run")
@export_range(4.0, 16.0, 0.1, "suffix:m/s") var run_speed := 9.0
@export_range(1.0, 2.0, 0.05, "suffix:×") var blade_speed := 1.15
@export_range(4.0, 30.0, 0.5) var ground_accel := 12.0
@export_range(1.0, 20.0, 0.5) var ground_friction := 9.0
@export_range(0.0, 10.0, 0.1) var overspeed_friction := 2.5
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var crouch_speed := 4.0

@export_group("Jump")
@export_range(10.0, 45.0, 0.5, "suffix:m/s²") var gravity := 25.0
@export_range(0.5, 4.0, 0.05, "suffix:m") var jump_height := 1.4
@export_range(0.0, 0.3, 0.01, "suffix:s") var coyote_time := 0.1
@export_range(0.0, 0.3, 0.01, "suffix:s") var jump_buffer := 0.1
@export_range(0.0, 1.0, 0.05) var ramp_jump := 0.5
@export var hold_to_hop := true

@export_group("Air")
@export_range(0.0, 8.0, 0.1) var air_accel := 2.5
@export_range(0.0, 360.0, 5.0, "suffix:°/s") var air_steer := 120.0
@export_range(0.0, 4.0, 0.05, "suffix:m/s") var hop_boost := 1.2
@export_range(9.0, 40.0, 0.5, "suffix:m/s") var hop_cap := 14.0
@export_range(0.0, 4.0, 0.05, "suffix:m/s") var strafe_gain := 1.5
@export_range(12.0, 40.0, 0.5, "suffix:m/s") var soft_cap := 22.0

@export_group("Slide")
@export_range(1.0, 12.0, 0.1, "suffix:m/s") var slide_min_speed := 5.0
@export_range(0.0, 12.0, 0.1, "suffix:m/s") var slide_boost := 4.5
@export_range(0.0, 4.0, 0.05, "suffix:s") var slide_cooldown := 1.0
@export_range(9.0, 40.0, 0.5, "suffix:m/s") var slide_cap := 17.0
@export_range(0.0, 15.0, 0.1, "suffix:m/s²") var slide_friction := 5.0
@export_range(0.0, 270.0, 5.0, "suffix:°/s") var slide_steer := 80.0
@export_range(0.0, 3.0, 0.05) var slope_pull := 0.7
@export_range(0.0, 3.0, 0.05) var slope_drag := 0.5
@export_range(0.0, 1.0, 0.05) var drop_slide := 0.3
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var slide_jump_boost := 2.0

@export_group("Dash")
@export_range(0.5, 30.0, 0.5, "suffix:s") var stamina_refill := 6.0
@export_range(0.0, 1.0, 0.05) var dash_cost := 0.5
@export_range(1.0, 15.0, 0.1, "suffix:m") var dash_length := 5.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var dash_time := 0.16
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var dash_boost := 2.0
@export_range(5.0, 40.0, 1.0, "suffix:m/s") var dive_speed := 20.0
@export_range(0, 5, 1) var air_dashes := 1

@export_group("Wall")
@export_range(0.05, 1.0, 0.05, "suffix:m") var wall_reach := 0.35
@export_range(0.0, 5.0, 0.05, "suffix:s") var latch_time := 1.6
@export_range(10.0, 200.0, 5.0, "suffix:m/s²") var latch_grip := 70.0
@export_range(0.0, 2.0, 0.05, "suffix:s") var latch_memory := 0.4
@export_range(4.0, 20.0, 0.5, "suffix:m/s") var kick_speed := 11.0
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var kick_boost := 2.0
@export_range(0.0, 15.0, 0.5, "suffix:m/s") var kick_up := 8.0
@export_range(0.0, 15.0, 0.5, "suffix:m/s") var climb_kick := 9.0
@export_range(0, 10, 1) var wall_kicks := 3
@export_range(0.0, 10.0, 0.1, "suffix:s") var wall_run_time := 3.2
@export_range(4.0, 20.0, 0.5, "suffix:m/s") var wall_run_speed := 11.0

@export_group("Edge")
@export_range(0.0, 12.0, 0.1, "suffix:m/s") var edge_boost := 5.0
@export_range(0.0, 0.3, 0.01, "suffix:s") var edge_window := 0.12
@export_range(0.0, 0.2, 0.005, "suffix:s") var edge_perfect := 0.05
@export_range(0.3, 3.0, 0.1, "suffix:m") var edge_min_drop := 0.9

@export_group("Pads")
@export_range(1.0, 12.0, 0.1, "suffix:m") var pad_height := 6.0
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var tile_boost := 8.0
@export_range(0.0, 4.0, 0.1, "suffix:s") var tile_glide := 1.0
@export_range(4.0, 40.0, 0.5, "suffix:m/s") var rail_speed := 17.0


## Upward speed of a plain jump.
func jump_speed() -> float:
	return speed_to_reach(jump_height)


## Upward speed that carries you up exactly this far.
func speed_to_reach(height: float) -> float:
	return sqrt(2.0 * gravity * maxf(height, 0.0))


## How much of a boost still counts: all of it at running speed, fading to none
## at the soft cap. Tricks always help, but never add up without limit.
func headroom(speed: float, haste := 1.0) -> float:
	return _room_below(soft_cap * haste, speed, run_speed * haste)


## Slides and hops have a limit of their own. It is higher for somebody who runs faster.
func slide_headroom(speed: float, pace := 1.0, haste := 1.0) -> float:
	return _room_below(minf(slide_cap * pace, soft_cap * haste), speed, run_speed * pace)


func hop_headroom(speed: float, pace := 1.0, haste := 1.0) -> float:
	return _room_below(minf(hop_cap * pace, soft_cap * haste), speed, run_speed * pace)


func _room_below(cap: float, speed: float, start: float) -> float:
	return clampf((cap - speed) / maxf(cap - start, 0.01), 0.0, 1.0)
