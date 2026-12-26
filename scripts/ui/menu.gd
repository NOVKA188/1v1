extends CanvasLayer
## Pauses the game, unless you play with friends. Holds the settings, the rules that
## everybody can choose, your guns, the way to your friends, the keys and how to play.

const ONLINE_PAGE := preload("res://scenes/ui/online_page.tscn")
const AbilitiesPage := preload("res://scripts/ui/abilities_page.gd")
const GunsPage := preload("res://scripts/ui/guns_page.gd")
const HowToPlay := preload("res://scripts/ui/how_to_play.gd")
const NewsPage := preload("res://scripts/ui/news_page.gd")
const PaintPage := preload("res://scripts/ui/paint_page.gd")
const ReplaysPage := preload("res://scripts/ui/replays_page.gd")
const VIEWER := preload("res://scenes/ui/viewer.tscn")
const KEYS_HINT := "Click a key, then press the new one. Esc cancels, Backspace clears it."
const SPACE := 9

@export var game: Match
## Hidden while the menu is open.
@export var hud: CanvasLayer
@export var player: Player

## The values that each page changes.
var _targets := {}
## Their names, for a page that only has some of them.
var _names := {}
## The changes a reset just threw away, by the tab it was on, so it can be taken back.
var _before_reset := {}
## While you watch a replay, this menu waits behind it.
var _viewer: Viewer

@onready var _pages: TabContainer = %Pages
@onready var _reset: Button = %Reset


func _ready() -> void:
	_add_options("Settings", GameOptions.HELP)
	var graphics := _add_options("Graphics", GameOptions.GRAPHICS_HELP)
	var quality := QualityRow.new()
	graphics.add_child(quality)
	graphics.move_child(quality, 0)
	_add_tab("Match", Settings.rules, MatchRules.HELP)
	var choice := GunsPage.new()
	choice.name = "Guns"
	_pages.add_child(choice)
	var powers := AbilitiesPage.new()
	powers.name = "Abilities"
	_pages.add_child(powers)
	for page: Control in [choice, powers]:
		_targets[page] = Settings.loadout
	_names[choice] = [&"guns", &"blade"]
	_names[powers] = [&"abilities"]
	var paint := PaintPage.new()
	paint.player = player
	_pages.add_child(paint)
	var meeting := ONLINE_PAGE.instantiate()
	meeting.game = game
	_pages.add_child(meeting)
	var replays := ReplaysPage.new()
	replays.name = "Replays"
	replays.game = game
	replays.picked.connect(_watch)
	_pages.add_child(replays)
	_add_tab("Keys", Settings.keys, KeyBinds.HELP, KEYS_HINT)
	_add_choice_above_keys()
	_pages.add_child(HowToPlay.new())
	var news := NewsPage.new()
	_pages.add_child(news)

	%Version.text = "Version %s" % Online.version()
	visibility_changed.connect(func() -> void: Settings.is_menu_open = visible)
	_pages.tab_changed.connect(func(_tab: int) -> void: _show_buttons())
	%Resume.pressed.connect(_set_open.bind(false))
	%Quit.pressed.connect(get_tree().quit)
	_reset.pressed.connect(_reset_values)
	Settings.changed.connect(_show_buttons)
	Online.changed.connect(_on_online_changed)
	Online.joined.connect(_on_joined)
	_show_buttons()
	_set_open(false)
	if news.missed:
		_pages.current_tab = news.get_index()
		Settings.news_read = Online.version()
		# The match has to be ready before it can stop.
		_set_open.call_deferred(true)


## Runs ahead of the buttons, so Esc closes the menu whatever has the focus.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and not _is_console_open():
		_set_open(not visible)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _is_console_open():
		_set_open(true)


func close() -> void:
	_set_open(false)


func is_watching() -> bool:
	return _viewer != null


## Then your hands are off the keys, but not because of this menu.
func _is_console_open() -> bool:
	return player.hands_off and not visible


func _set_open(open: bool) -> void:
	_stop_watching()
	visible = open
	hud.visible = not open
	player.hands_off = open
	_pause_or_not()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		%Resume.grab_focus()
	else:
		Settings.save()


## Friends cannot wait while you read.
func _pause_or_not() -> void:
	get_tree().paused = (visible or is_watching()) and not Online.is_playing()


## A replay runs in another way while there is a match with friends.
func _on_online_changed() -> void:
	Settings.is_with_friends = Online.is_playing()
	if is_watching() and _viewer.is_match_on != Online.is_playing():
		_set_open(true)
	_pause_or_not()


func _watch(recording: Recording) -> void:
	_viewer = VIEWER.instantiate()
	_viewer.recording = recording
	_viewer.is_match_on = Online.is_playing()
	_viewer.closed.connect(_set_open.bind(true))
	visible = false
	add_child(_viewer)


func _stop_watching() -> void:
	if _viewer:
		remove_child(_viewer)
		_viewer.queue_free()
		_viewer = null


## If you are in another window right now, the match waits until you are back. Whoever
## comes later does not disturb you.
func _on_joined(_seat: int) -> void:
	if Online.links.size() > 1:
		return
	if get_window().has_focus():
		_set_open(false)
	else:
		_set_open(true)
		get_window().request_attention()


# --- Pages ----------------------------------------------------------------


## One page, or one for each export group if there are more.
func _add_tab(title: String, target: Resource, help: Dictionary, hint := "") -> void:
	var groups := {}
	for property in Settings.exported(target):
		if Settings.is_for_everybody(property):
			groups.get_or_add(property.group, []).append(property)
	if groups.size() == 1:
		_fill(_add_page(_pages, title, target, hint), groups.values()[0], help)
		return
	var tabs := _add_sub_tabs(title)
	for group: String in groups:
		_fill(_add_page(tabs, group, target, hint), groups[group], help)


## A page with some of the options. Returns the list with the rows.
func _add_options(title: String, help: Dictionary) -> VBoxContainer:
	var list := _add_page(_pages, title, Settings.options, "")
	_names[list.get_parent()] = help.keys().map(func(option: String) -> StringName: return option)
	_fill(list, Settings.exported(Settings.options), help)
	return list


## How a wall jump works is up to your fingers too.
func _add_choice_above_keys() -> void:
	var list := _pages.get_node("Keys/Moving").get_child(0)
	_fill(list, Settings.exported(Settings.options), GameOptions.KEYS_HELP)
	list.move_child(list.get_child(-1), 0)


func _add_sub_tabs(title: String) -> TabContainer:
	var tabs := TabContainer.new()
	tabs.name = title
	tabs.theme_type_variation = &"SubTabs"
	tabs.tab_changed.connect(func(_tab: int) -> void: _show_buttons())
	_pages.add_child(tabs)
	return tabs


## Returns the list to put the rows in.
func _add_page(tabs: TabContainer, title: String, target: Resource, hint: String) -> VBoxContainer:
	var page := ScrollContainer.new()
	page.name = title
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", SPACE)
	if hint:
		var line := Label.new()
		line.text = hint
		line.theme_type_variation = &"Dim"
		list.add_child(line)
	page.add_child(list)
	tabs.add_child(page)
	_targets[page] = target
	return list


## The rows come in the order of the explanations.
func _fill(list: VBoxContainer, properties: Array, help: Dictionary) -> void:
	for title: String in help:
		for property: Dictionary in properties:
			if property.name == title:
				list.add_child(OptionRow.new(property.target, property, help[title]))


# --- Buttons for the page you see -----------------------------------------


func _tab() -> Control:
	return _pages.get_current_tab_control()


## Null on a page without values.
func _target() -> Resource:
	var page := _tab()
	return _targets.get(page.get_current_tab_control() if page is TabContainer else page)


## What you changed on this page. The admin may have changed more in the console.
func _changes(target: Resource) -> Dictionary:
	var found := Settings.changes(target)
	var names: Array = _names.get(_tab(), found.keys())
	for property in Settings.exported(target):
		if not Settings.is_for_everybody(property) or StringName(property.name) not in names:
			found.erase(property.name)
	return found


func _reset_values() -> void:
	var target := _target()
	var tab := _tab()
	if _before_reset.has(tab):
		var before: Dictionary = _before_reset[tab]
		_before_reset.erase(tab)
		Settings.change_all(target, before)
	else:
		_before_reset[tab] = _changes(target)
		Settings.reset(target, _before_reset[tab].keys())


func _show_buttons() -> void:
	var target := _target()
	var is_borrowed := target != null and Settings.is_borrowed(target)
	%Subtitle.text = "Your friend's values. Yours come back when you leave." if is_borrowed\
			else "Everything you change here works right away."
	_reset.visible = target != null
	if target == null:
		return

	var untouched := _changes(target).is_empty()
	if not untouched:
		_before_reset.erase(_tab())
	_reset.disabled = is_borrowed or (untouched and not _before_reset.has(_tab()))
	_reset.text = "Undo reset" if _before_reset.has(_tab()) else "Reset %s" % _tab().name.to_lower()
