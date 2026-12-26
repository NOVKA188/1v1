extends WorldEnvironment
## Background, sunlight and shading. The costly parts follow what you chose on the page
## Graphics.

const Shadows := GameOptions.Shadows
const Smoothing := GameOptions.Smoothing

## Simple shadows end this much sooner, and are drawn into a smaller picture, and only once
## instead of four times for different distances.
const SIMPLE_REACH := 0.6
const SHADOW_PIXELS := {Shadows.SIMPLE: 2048, Shadows.FULL: 4096}
const EDGES := {
	Smoothing.OFF: Viewport.SCREEN_SPACE_AA_DISABLED,
	Smoothing.SIMPLE: Viewport.SCREEN_SPACE_AA_SMAA,
	Smoothing.FULL: Viewport.SCREEN_SPACE_AA_DISABLED,
}

@onready var _sun: DirectionalLight3D = $"../Sun"
@onready var _shadow_reach := _sun.directional_shadow_max_distance


func _ready() -> void:
	Settings.changed.connect(_update)
	_update()


func _update() -> void:
	# The arena of a replay hears of changes until the end of the picture in which it goes.
	if not is_inside_tree():
		return
	var options := Settings.options
	environment.ssao_enabled = options.soft_shade
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_4X if options.smooth_edges == Smoothing.FULL else Viewport.MSAA_DISABLED
	view.screen_space_aa = EDGES[options.smooth_edges]
	view.scaling_3d_scale = options.render_size / 100.0
	# The better way to blow up a small picture also makes the steps in jagged edges sharper.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if options.render_size < 100.0 and options.smooth_edges != Smoothing.OFF\
			else Viewport.SCALING_3D_MODE_BILINEAR
	_cast_shadows(options.shadows)


func _cast_shadows(how: Shadows) -> void:
	_sun.shadow_enabled = how != Shadows.OFF
	if how == Shadows.OFF:
		return
	var is_simple := how == Shadows.SIMPLE
	_sun.directional_shadow_max_distance = _shadow_reach * (SIMPLE_REACH if is_simple else 1.0)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_simple\
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_PIXELS[how], true)
