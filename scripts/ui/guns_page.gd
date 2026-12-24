extends ScrollContainer
## The page of the menu where you choose the three guns you carry.

const COLUMNS := 3
const GAP := 10

var _hint := Label.new()


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	add_child(list)
	_hint.theme_type_variation = &"Dim"
	list.add_child(_hint)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	list.add_child(grid)
	for gun in Settings.guns:
		if gun is Karambit:
			list.add_child(GunCard.new(gun, false))
		else:
			grid.add_child(GunCard.new(gun))
	Online.changed.connect(_show_hint)
	_show_hint()


func _show_hint() -> void:
	_hint.text = "You carry three guns at a time. The buttons put a gun on that key."
	if Online.is_playing():
		_hint.text += " In this match, they come with your next life."
