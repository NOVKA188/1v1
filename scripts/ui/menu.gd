extends CanvasLayer
## Pauses the game, unless you play against a friend. Holds the settings, the rules,
## the way to a friend and the keys, and a slider for every number behind the
## movement and the guns, so all of it can be adjusted while playing.

const ONLINE_PAGE := preload("res://scenes/ui/online_page.tscn")
const GunsPage := preload("res://scripts/ui/guns_page.gd")
const HowToPlay := preload("res://scripts/ui/how_to_play.gd")
const KEYS_HINT := "Click a key, then press the new one. Esc cancels, Backspace clears it."
const SPACE := 9

## Hidden while the menu is open.
@export var hud: CanvasLayer
@export var player: Player

## The values that each page changes.
var _targets := {}
## The changes a reset just threw away, so it can be taken back.
var _before_reset := {}

@onready var _pages: TabContainer = %Pages
@onready var _copy: Button = %Copy
@onready var _reset: Button = %Reset


func _ready() -> void:
	_add_tab("Settings", Settings.options, GameOptions.HELP)
	_add_tab("Match", Settings.rules, MatchRules.HELP)
	var choice := GunsPage.new()
	choice.name = "Guns"
	_pages.add_child(choice)
	_targets[choice] = Settings.loadout
	_pages.add_child(ONLINE_PAGE.instantiate())
	_add_tab("Keys", Settings.keys, KeyBinds.HELP, KEYS_HINT)
	_pages.add_child(HowToPlay.new())
	_add_tab("Movement", Settings.tuning, MoveTuning.HELP)
	var guns := _add_sub_tabs("Gun values")
	for gun in Settings.guns:
		_fill(_add_page(guns, gun.title, gun, gun.role), Settings.exported(gun), Gun.HELP)

	%Version.text = "Version %s" % Online.version()
	_pages.tab_changed.connect(func(_tab: int) -> void: _show_buttons())
	%Resume.pressed.connect(_set_open.bind(false))
	%Quit.pressed.connect(get_tree().quit)
	_copy.pressed.connect(_copy_values)
	_reset.pressed.connect(_reset_values)
	Settings.changed.connect(_show_buttons)
	Online.changed.connect(_pause_or_not)
	Online.joined.connect(_on_joined)
	_show_buttons()
	_set_open(false)


## Runs ahead of the buttons, so Esc closes the menu whatever has the focus.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		_set_open(not visible)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_set_open(true)


func _set_open(open: bool) -> void:
	visible = open
	hud.visible = not open
	player.hands_off = open
	_pause_or_not()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		%Resume.grab_focus()
	else:
		Settings.save()


## A friend cannot wait while you read.
func _pause_or_not() -> void:
	get_tree().paused = visible and not Online.is_playing()


## If you are in another window right now, the match waits until you are back.
func _on_joined() -> void:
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
		groups.get_or_add(property.group, []).append(property)
	if groups.size() == 1:
		_fill(_add_page(_pages, title, target, hint), groups.values()[0], help)
		return
	var tabs := _add_sub_tabs(title)
	for group: String in groups:
		_fill(_add_page(tabs, group, target, hint), groups[group], help)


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


## Movement and guns can be copied as text, to send to somebody.
func _copyable() -> Array[Resource]:
	match _tab().name:
		&"Movement":
			return [Settings.tuning]
		&"Gun values":
			var guns: Array[Resource] = []
			guns.assign(Settings.guns)
			return guns
	return []


func _copy_values() -> void:
	var lines := ["My 1v1 %s:" % _what()]
	for target in _copyable():
		var values := Settings.changes(target)
		for property: String in values:
			var title := "%s %s" % [target.title, property] if target is Gun else property
			lines.append("%s = %s (was %s)" % [title, values[property], Settings.default_of(target, property)])
	DisplayServer.clipboard_set("\n".join(lines))
	_copy.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	_show_buttons()


func _reset_values() -> void:
	var target := _target()
	if _before_reset.has(target):
		var before: Dictionary = _before_reset[target]
		_before_reset.erase(target)
		Settings.change_all(target, before)
	else:
		_before_reset[target] = Settings.changes(target)
		Settings.reset(target)


func _show_buttons() -> void:
	var target := _target()
	var is_borrowed := target != null and Settings.is_borrowed(target)
	%Subtitle.text = "Your friend's values. Yours come back when you leave." if is_borrowed\
			else "Everything you change here works right away."
	_reset.visible = target != null
	_copy.visible = false
	if target == null:
		return

	var untouched := Settings.changes(target).is_empty()
	if not untouched:
		_before_reset.erase(target)
	_reset.disabled = is_borrowed or (untouched and not _before_reset.has(target))
	_reset.text = "Undo reset" if _before_reset.has(target) else "Reset %s" % (
			target.title if target is Gun else String(_tab().name)).to_lower()

	var copyable := _copyable()
	_copy.visible = not copyable.is_empty()
	_copy.disabled = copyable.all(func(each: Resource) -> bool: return Settings.changes(each).is_empty())
	_copy.text = "Copy my %s" % _what()


func _what() -> String:
	return "gun values" if _tab().name == &"Gun values" else "movement values"
