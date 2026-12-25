@abstract
class_name ChoiceCard
extends PanelContainer
## One thing on a page of the menu where you choose what to take along: a picture of it, its
## name, and a button for each key you can put it on. What it is good for and its numbers
## only come in place of the picture when you ask for more.

const UNUSED := 0.62
## Of the picture, and of the words that take its place.
const HEIGHT := 146.0

var places: Array[Button] = []
var more := Button.new()

var _picture_of_it: Control
var _words := VBoxContainer.new()
var _numbers := Label.new()


## The keys are names in braces.
func _init(title: String, color: Color, role: String, picture: Control, keys: Array[String]) -> void:
	theme_type_variation = &"Box"
	size_flags_horizontal = SIZE_EXPAND_FILL
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	add_child(lines)

	var window := MarginContainer.new()
	window.custom_minimum_size.y = HEIGHT
	window.size_flags_vertical = SIZE_EXPAND_FILL
	lines.add_child(window)
	_picture_of_it = picture
	window.add_child(picture)
	_words.hide()
	window.add_child(_words)
	var good_for := Label.new()
	good_for.text = role
	good_for.size_flags_vertical = SIZE_EXPAND_FILL
	for label: Label in [good_for, _numbers]:
		label.theme_type_variation = &"Dim"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		_words.add_child(label)

	var heading := Label.new()
	heading.text = title
	heading.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.25))
	lines.add_child(heading)
	var row := _buttons(keys)
	lines.add_child(row)
	more.theme_type_variation = &"TextButton"
	more.text = "More"
	more.toggle_mode = true
	more.toggled.connect(_tell_more)
	row.add_child(more)


func _ready() -> void:
	Settings.changed.connect(_show)
	_show()


## Its numbers in a few words.
@abstract func _sum_up() -> String


## Whether you have put it on that key.
@abstract func _is_at(place: int) -> bool


@abstract func _put_at(place: int) -> void


func _buttons(keys: Array[String]) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for place in keys.size():
		var button := Button.new()
		button.theme_type_variation = &"Choice"
		button.toggle_mode = true
		button.clip_text = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.set_meta(&"key", keys[place])
		button.pressed.connect(_on_pressed.bind(place))
		row.add_child(button)
		places.append(button)
	return row


func _tell_more(is_open: bool) -> void:
	more.text = "Less" if is_open else "More"
	_words.visible = is_open
	_picture_of_it.visible = not is_open


func _on_pressed(place: int) -> void:
	_put_at(place)
	_show()


func _show() -> void:
	_numbers.text = _sum_up()
	var used := false
	for place in places.size():
		var is_here := _is_at(place)
		places[place].set_pressed_no_signal(is_here)
		places[place].text = Settings.keys.fill_in(places[place].get_meta(&"key"))
		used = used or is_here
	self_modulate.a = 1.0 if used else UNUSED
