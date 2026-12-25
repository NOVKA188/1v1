extends WorldEnvironment
## Background and shading. The costly parts follow the quality setting.


func _ready() -> void:
	Settings.changed.connect(_update)
	_update()


func _update() -> void:
	# The arena of a replay hears of changes until the end of the picture in which it goes.
	if not is_inside_tree():
		return
	var high := Settings.options.high_quality
	environment.ssao_enabled = high
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if high else Viewport.SCREEN_SPACE_AA_SMAA
