extends ScrollContainer
## The page of the menu where you choose the three guns and the blade you carry.

## All of them fit onto one screen this way.
const COLUMNS := 6
const GAP := 10

var _about := Label.new()


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	add_child(list)
	_about.theme_type_variation = &"Dim"
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD
	list.add_child(_about)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	list.add_child(grid)
	for gun in Settings.guns_then_blades:
		grid.add_child(GunCard.new(gun))
	Settings.changed.connect(_show_hint)
	Online.changed.connect(_show_hint)
	_show_hint()


func _show_hint() -> void:
	_about.text = "You carry three guns and one melee weapon. The buttons put a gun on that key."
	if Settings.rules.has_only_bats():
		_about.text += " In a match of %s, everybody only has a bat." % MatchRules.Mode.find_key(Settings.rules.mode).to_lower()
	elif Online.is_playing():
		_about.text += " In this match, they come with your next life."
	if Settings.rules.mode == MatchRules.Mode.ABILITIES:
		_about.text += Settings.keys.fill_in(" In a match with abilities you only have the gun on {gun_1} and your melee weapon. The weaker guns hit harder there.")
