class_name KeyButton
extends Button
## A place for one key. Click it, then press the key or mouse button to put there.
## Esc leaves it as it was and Backspace clears it.

## Empty when the place was cleared.
signal chosen(key: String)

const ASKING := "Press a key"
const EMPTY := "–"
const TEXT_COLORS := [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]

var _key := ""


func _init() -> void:
	clip_text = true
	pressed.connect(_ask)
	focus_exited.connect(_stop)
	set_process_input(false)


func show_key(key: String) -> void:
	_key = key
	_stop()


func paint(color: Color) -> void:
	for part: StringName in TEXT_COLORS:
		add_theme_color_override(part, color)


## Runs ahead of the menu, so any key can be chosen, even the one that closes it.
func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key := KeyBinds.name_of(event)
	if key.is_empty():
		return
	get_viewport().set_input_as_handled()
	_stop()
	if key == "Backspace":
		chosen.emit("")
	elif key != "Escape":
		chosen.emit(key)


func _ask() -> void:
	text = ASKING
	set_process_input(true)


func _stop() -> void:
	set_process_input(false)
	text = KeyBinds.capitalised(KeyBinds.label_of(_key)) if _key else EMPTY
