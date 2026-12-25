extends ScrollContainer
## The page of the menu where you choose the three guns and the blade you carry.

const COLUMNS := 4
const GAP := 10

var _about_guns := Label.new()
var _about_blades := Label.new()


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	add_child(list)
	var is_gun := func(gun: Gun) -> bool: return not gun is Blade
	_add_part(list, _about_guns, Settings.guns.filter(is_gun), COLUMNS)
	var blades := Settings.guns.filter(func(gun: Gun) -> bool: return gun is Blade)
	_add_part(list, _about_blades, blades, blades.size())
	Settings.changed.connect(_show_hints)
	Online.changed.connect(_show_hints)
	_show_hints()


func _add_part(list: Control, about: Label, guns: Array, columns: int) -> void:
	about.theme_type_variation = &"Dim"
	about.autowrap_mode = TextServer.AUTOWRAP_WORD
	list.add_child(about)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	list.add_child(grid)
	for gun: Gun in guns:
		grid.add_child(GunCard.new(gun))


func _show_hints() -> void:
	_about_guns.text = "You carry three guns at a time. The buttons put a gun on that key."
	if Online.is_playing():
		_about_guns.text += " In this match, they come with your next life."
	var faster := roundi((Settings.tuning.blade_speed - 1.0) * 100.0)
	_about_blades.text = "And one blade. %sA heavy strike with it in the back kills anybody." % [
			"With it in hand you are %d %% faster on your feet. " % faster if faster > 0 else ""]
