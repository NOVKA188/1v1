extends CanvasLayer
## Pauses the game. Holds the settings, the keys, and a slider for every number in
## MoveTuning so movement can be adjusted while playing.

const KEYS_HINT := "Click a key, then press the new one. Esc cancels, Backspace clears it."

## Hidden while the menu is open.
@export var hud: CanvasLayer

## The movement values a reset just threw away, so it can be taken back.
var _before_reset := {}

@onready var _pages: TabContainer = %Pages
@onready var _copy: Button = %Copy
@onready var _reset: Button = %Reset


func _ready() -> void:
	_add_pages(Settings.options, GameOptions.HELP)
	_add_pages(Settings.keys, KeyBinds.HELP)
	_add_pages(Settings.tuning, MoveTuning.HELP)
	_add_keys_hint()
	%Resume.pressed.connect(_set_open.bind(false))
	%Quit.pressed.connect(get_tree().quit)
	_copy.pressed.connect(_copy_movement)
	_reset.pressed.connect(_reset_movement)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	_set_open(false)


## Runs ahead of the buttons, so Tab closes the menu instead of moving focus.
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
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		%Resume.grab_focus()
	else:
		Settings.save()


## One page per export group.
func _add_pages(target: Resource, help: Dictionary) -> void:
	var page: VBoxContainer = null
	for property in Settings.exported(target):
		if page == null or page.name != property.group:
			page = VBoxContainer.new()
			page.name = property.group
			page.add_theme_constant_override("separation", 9)
			_pages.add_child(page)
		page.add_child(OptionRow.new(target, property, help.get(property.name, "")))


func _add_keys_hint() -> void:
	var hint := Label.new()
	hint.text = KEYS_HINT
	hint.theme_type_variation = &"Dim"
	var page := _pages.get_node("Keys")
	page.add_child(hint)
	page.move_child(hint, 0)


func _copy_movement() -> void:
	var lines := ["My 1v1 movement values:"]
	var values := Settings.changes(Settings.tuning)
	for property: String in values:
		var before: Variant = Settings.default_of(Settings.tuning, property)
		lines.append("%s = %s (was %s)" % [property, values[property], before])
	DisplayServer.clipboard_set("\n".join(lines))

	# Keep the width, or the reset button would slide under the mouse.
	_copy.custom_minimum_size.x = _copy.size.x
	_copy.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	_copy.text = "Copy my movement values"


func _reset_movement() -> void:
	if _before_reset:
		Settings.change_all(Settings.tuning, _before_reset)
	else:
		_before_reset = Settings.changes(Settings.tuning)
		Settings.reset(Settings.tuning)


func _on_settings_changed() -> void:
	var untouched := Settings.changes(Settings.tuning).is_empty()
	if not untouched:
		_before_reset = {}
	_copy.disabled = untouched
	_reset.disabled = untouched and _before_reset.is_empty()
	_reset.text = "Undo reset" if _before_reset else "Reset movement"
