extends ScrollContainer
## The page of the menu where you choose the two abilities you take into a match with them.

const COLUMNS := 4
const GAP := 10

var _about := Label.new()


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", GAP)
	add_child(list)
	# The same choice as on the page Match. Without it, the ones below do nothing.
	for property in Settings.exported(Settings.rules):
		if property.name == "mode":
			list.add_child(OptionRow.new(Settings.rules, property, MatchRules.HELP.mode))
	_about.theme_type_variation = &"Dim"
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD
	list.add_child(_about)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	list.add_child(grid)
	for i in Loadout.made_for(MatchRules.Mode.ABILITIES, Settings.abilities):
		grid.add_child(AbilityCard.new(Settings.abilities[i]))
	Settings.changed.connect(_show_hint)
	Online.changed.connect(_show_hint)
	_show_hint()


func _show_hint() -> void:
	var loadout := Settings.loadout
	_about.text = "The buttons put an ability on that key. With them you take the %s, which is your first gun, and the %s." % [
			loadout.guns[0], loadout.blade]
	if Online.is_playing():
		_about.text += " In this match, they come with your next life."
