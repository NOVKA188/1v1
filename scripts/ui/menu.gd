extends CanvasLayer
## Pauses the game. Holds the settings, and a slider for every number in
## MoveTuning so movement can be adjusted while playing.

## Hidden while the menu is open.
@export var hud: CanvasLayer

@onready var _pages: TabContainer = %Pages
@onready var _copy: Button = %Copy


func _ready() -> void:
	_add_pages(Settings.options, GameOptions.HELP)
	_add_pages(Settings.tuning, MoveTuning.HELP)
	%Resume.pressed.connect(_set_open.bind(false))
	%Quit.pressed.connect(get_tree().quit)
	%Reset.pressed.connect(Settings.reset.bind(Settings.tuning))
	_copy.pressed.connect(_copy_changes)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	_set_open(false)


## Runs ahead of the buttons, so Tab closes the menu instead of moving focus.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_menu"):
		_set_open(not visible)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_set_open(true)


func _set_open(open: bool) -> void:
	visible = open
	hud.visible = not open
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		%Resume.grab_focus()
	else:
		Settings.save()


## One page per export group. Values outside any group are plain settings.
func _add_pages(target: Resource, help: Dictionary) -> void:
	var page: VBoxContainer = null
	for property in Settings.exported(target):
		var title: String = property.group if property.group else "Settings"
		if page == null or page.name != title:
			page = VBoxContainer.new()
			page.name = title
			page.add_theme_constant_override("separation", 9)
			_pages.add_child(page)
		page.add_child(OptionRow.new(target, property, help.get(property.name, "")))


func _changed_movement() -> Array[String]:
	var lines: Array[String] = []
	for property in Settings.exported(Settings.tuning):
		if not Settings.is_default(Settings.tuning, property.name):
			lines.append("%s = %s (was %s)" % [
				property.name, Settings.tuning.get(property.name),
				Settings.default_of(Settings.tuning, property.name),
			])
	return lines


func _copy_changes() -> void:
	DisplayServer.clipboard_set("My 1v1 movement values:\n" + "\n".join(_changed_movement()))
	_copy.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	_copy.text = "Copy my movement values"


func _on_settings_changed() -> void:
	var untouched := _changed_movement().is_empty()
	_copy.disabled = untouched
	%Reset.disabled = untouched
