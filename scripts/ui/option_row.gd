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
var _undo := undo_button()


func _init(target: Resource, property: Dictionary, help: String) -> void:
	_target = target
	_name = property.name
	_property = property
	_help = help
	add_theme_constant_override("separation", int(GAP))

	# A long one takes two lines. Otherwise it would make the whole page wider.
	_explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_explanation.add_theme_constant_override("line_spacing", -2)
	add_child(words(KeyBinds.capitalised(String(_name).replace("_", " ")), _explanation))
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

	_undo.pressed.connect(func() -> void: _change(Settings.default_of(_target, _name)))
	add_child(_undo)


func _ready() -> void:
	Settings.changed.connect(_show_value)
	_show_value()


## The left side of a row: a name, and below it what there is to say.
static func words(title: String, explanation: Label) -> VBoxContainer:
	var both := VBoxContainer.new()
	both.size_flags_horizontal = SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", -2)
	var heading := Label.new()
	heading.text = title
	both.add_child(heading)
	explanation.theme_type_variation = &"Dim"
	both.add_child(explanation)
	return both


## Buttons in a row, one for each of the names.
static func choice_buttons(names: PackedStringArray) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 4)
	for title in names:
		var button := Button.new()
		button.theme_type_variation = &"Choice"
		button.text = title
		button.toggle_mode = true
		row.add_child(button)
	return row


## Nobody sees it while it is disabled, but it keeps its place.
static func undo_button() -> Button:
	var button := Button.new()
	button.theme_type_variation = &"TextButton"
	button.text = "Undo"
	return button


## A value the way people write it.
static func written(property: Dictionary, value: Variant) -> String:
	if property.type == TYPE_BOOL:
		return "On" if value else "Off"
	if property.hint == PROPERTY_HINT_ENUM:
		return choices(property)[Settings.choice_numbers(property).find(value)]
	if property.name == "frame_limit" and value <= GameOptions.AS_SCREEN:
		return "Your screen"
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
	var row := choice_buttons(choices(_property))
	for button: Button in row.get_children():
		button.button_group = group
		button.pressed.connect(_change.bind(Settings.choice_numbers(_property)[_choices.size()]))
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
	visible = not _target is MatchRules or _target.matters(_name)
	var value: Variant = _target.get(_name)
	if _keys:
		for place in _keys.size():
			_keys[place].show_key(value[place] if place < value.size() else "")
	elif _choices:
		_show_choices(value)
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


## Only those that there are in this mode.
func _show_choices(value: int) -> void:
	var numbers := Settings.choice_numbers(_property)
	for place in _choices.size():
		_choices[place].visible = not _target is MatchRules or _target.offers(_name, numbers[place])
	var chosen := numbers.find(value)
	if not _choices[chosen].visible:
		chosen = _choices.find_custom(func(button: Button) -> bool: return button.visible)
	# Without its signal, a button does not switch the others of its group off.
	for place in _choices.size():
		_choices[place].set_pressed_no_signal(place == chosen)


## A friend's values are only there to look at.
func _lock(is_locked: bool) -> void:
	for control: Control in [_slider, _switch] + _choices:
		if control:
			control.mouse_filter = MOUSE_FILTER_IGNORE if is_locked else MOUSE_FILTER_STOP
			control.focus_mode = FOCUS_NONE if is_locked else FOCUS_ALL
	modulate.a = 0.6 if is_locked else 1.0
