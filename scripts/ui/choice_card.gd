@abstract
class_name ChoiceCard
extends PanelContainer
## One thing on a page of the menu where you choose what to take along: a picture of it,
## what it is good for, its numbers, and a button for each key you can put it on.

const UNUSED := 0.62

var places: Array[Button] = []

var _numbers := Label.new()


## The keys are names in braces.
func _init(title: String, color: Color, role: String, picture: Control, keys: Array[String]) -> void:
	theme_type_variation = &"Box"
	size_flags_horizontal = SIZE_EXPAND_FILL
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	add_child(lines)
	lines.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	lines.add_child(words)

	var heading := Label.new()
	heading.text = title
	heading.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.25))
	words.add_child(heading)
	var good_for := Label.new()
	good_for.text = role
	good_for.size_flags_vertical = SIZE_EXPAND_FILL
	for label: Label in [good_for, _numbers]:
		label.theme_type_variation = &"Dim"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		words.add_child(label)
	lines.add_child(_buttons(keys))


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
