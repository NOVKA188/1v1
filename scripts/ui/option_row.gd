class_name OptionRow
extends HBoxContainer
## One line of the menu: a value's name and explanation, something to change it
## with (a slider, a switch, a few choices or two keys), and a button to undo that.

const ACCENT := Color("f0b445")
const SLIDER_WIDTH := 210.0
const VALUE_WIDTH := 92.0
const GAP := 12.0

var _target: Resource
var _name: StringName
var _property: Dictionary
var _help := ""

var _slider: HSlider
var _switch: CheckButton
var _choices: Array[Button] = []
var _keys: Array[KeyButton] = []
var _value: Label
var _explanation := Label.new()
var _undo := Button.new()


func _init(target: Resource, property: Dictionary, help: String) -> void:
	_target = target
	_name = property.name
	_property = property
	_help = help
	add_theme_constant_override("separation", int(GAP))

	var title := Label.new()
	title.text = KeyBinds.capitalised(String(_name).replace("_", " "))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -2)
	words.add_child(title)
	_explanation.theme_type_variation = &"Dim"
	words.add_child(_explanation)
	add_child(words)

	if property.type == TYPE_BOOL:
		_add_switch()
		_add_value()
	elif property.type == TYPE_PACKED_STRING_ARRAY:
		_add_keys()
	elif property.hint == PROPERTY_HINT_ENUM:
		_add_choices()
	else:
		_add_slider()
		_add_value()

	_undo.theme_type_variation = &"TextButton"
	_undo.text = "Undo"
	_undo.pressed.connect(func() -> void: _change(Settings.default_of(_target, _name)))
	add_child(_undo)


func _ready() -> void:
	Settings.changed.connect(_show_value)
	_show_value()


## Lets a long explanation take two lines. Otherwise it makes the whole page wider.
func wrap() -> void:
	_explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_explanation.add_theme_constant_override("line_spacing", -2)


## A value the way people write it.
static func written(property: Dictionary, value: Variant) -> String:
	if property.type == TYPE_BOOL:
		return "On" if value else "Off"
	if property.hint == PROPERTY_HINT_ENUM:
		return choices(property)[Settings.choice_numbers(property).find(value)]
	var unit := ""
	for part: String in property.hint_string.split(","):
		if part.begins_with("suffix:"):
			unit = part.trim_prefix("suffix:")
	var gap := "" if unit in ["", "%", "°"] else " "
	return "%.*f%s%s" % [step_decimals(limits_of(property)[2]), value, gap, unit]


## What a choice is written as: "First:0,Second:1".
static func choices(property: Dictionary) -> PackedStringArray:
	return PackedStringArray(Array(property.hint_string.split(",")).map(
			func(text: String) -> String: return text.get_slice(":", 0)))


## The lowest value, the highest and the step between two. A range is written as
## "lowest,highest,step,suffix:unit".
static func limits_of(property: Dictionary) -> Array:
	return Array(property.hint_string.split(",").slice(0, 3)).map(
			func(text: String) -> float: return text.to_float())


func _add_switch() -> void:
	_switch = CheckButton.new()
	_switch.size_flags_vertical = SIZE_SHRINK_CENTER
	_switch.toggled.connect(_change)
	add_child(_switch)


func _add_choices() -> void:
	var group := ButtonGroup.new()
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 4)
	var names := choices(_property)
	for i in names.size():
		var button := Button.new()
		button.theme_type_variation = &"Choice"
		button.text = names[i]
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_change.bind(Settings.choice_numbers(_property)[i]))
		row.add_child(button)
		_choices.append(button)
	add_child(row)


func _add_slider() -> void:
	var limits := limits_of(_property)
	_slider = HSlider.new()
	# Or scrolling down the page would turn every slider on the way.
	_slider.scrollable = false
	_slider.min_value = limits[0]
	_slider.max_value = limits[1]
	_slider.step = limits[2]
	_slider.custom_minimum_size.x = SLIDER_WIDTH
	_slider.size_flags_vertical = SIZE_SHRINK_CENTER
	_slider.value_changed.connect(_change)
	add_child(_slider)


func _add_value() -> void:
	_value = Label.new()
	_value.custom_minimum_size.x = VALUE_WIDTH
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_value)


func _add_keys() -> void:
	for place in 2:
		var button := KeyButton.new()
		button.custom_minimum_size.x = (SLIDER_WIDTH + VALUE_WIDTH) / 2.0
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.chosen.connect(_put_key.bind(place))
		add_child(button)
		_keys.append(button)


func _put_key(key: String, place: int) -> void:
	var names := Array(_target.get(_name))
	names.erase(key)
	if place < names.size():
		names.remove_at(place)
	if key:
		names.insert(mini(place, names.size()), key)
	_change(PackedStringArray(names))


func _change(value: Variant) -> void:
	Settings.change(_target, _name, value)


func _show_value() -> void:
	var value: Variant = _target.get(_name)
	if _keys:
		for place in _keys.size():
			_keys[place].show_key(value[place] if place < value.size() else "")
	elif _choices:
		_choices[Settings.choice_numbers(_property).find(value)].set_pressed_no_signal(true)
	elif _switch:
		_switch.set_pressed_no_signal(value)
		_value.text = written(_property, value)
	else:
		_slider.set_value_no_signal(value)
		_value.text = written(_property, value)

	_explanation.text = Settings.keys.fill_in(_help) if "{" in _help else _help
	var untouched := Settings.is_default(_target, _name)
	var color := Color.WHITE if untouched else ACCENT
	if _value:
		_value.modulate = color
	for button in _keys:
		button.paint(color)
	var is_borrowed := Settings.is_borrowed(_target)
	_undo.disabled = untouched or is_borrowed
	_lock(is_borrowed)


## A friend's values are only there to look at.
func _lock(is_locked: bool) -> void:
	for control: Control in [_slider, _switch] + _choices:
		if control:
			control.mouse_filter = MOUSE_FILTER_IGNORE if is_locked else MOUSE_FILTER_STOP
			control.focus_mode = FOCUS_NONE if is_locked else FOCUS_ALL
	modulate.a = 0.6 if is_locked else 1.0
