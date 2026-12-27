extends CanvasLayer
## The admin's console: every value that all players of a match share. It only opens on the
## PC with the key, see Admin. On any other one, F1 looks for the key once more and then
## tells what is missing.
##
## The line on top finds values and changes them, see ConsoleLine. When a friend
## hosts, OnlineMatch passes on what changes here.

const KEYS := [KEY_F1, KEY_QUOTELEFT]
const ACCENT := Color("f0b445")
const WRONG := Color("ff8c78")
const DIM := Color("98a2b6")

## Hidden while the console is open.
@export var hud: CanvasLayer
@export var menu: CanvasLayer
@export var player: Player

var _values: Array[ConsoleLine.Entry] = []
var _rows: Dictionary[ConsoleLine.Entry, OptionRow] = {}
## Buttons that type the words written on them.
var _shortcuts: Dictionary[String, Button] = {}
## By the name of the group: its heading, and the button that resets it.
var _headings: Dictionary[String, Control] = {}
var _resets: Dictionary[String, Button] = {}
var _read: ConsoleLine
## What was changed in a group before its last reset, so it can be taken back. The empty
## name stands for all groups together.
var _before_reset: Dictionary[String, Dictionary] = {}
## The orders so far, and which one the arrow keys have brought back.
var _said := PackedStringArray()
var _said_place := 0

@onready var _line: LineEdit = %Line
@onready var _answer: Label = %Answer


func _ready() -> void:
	%NoteTime.timeout.connect(%Note.hide)
	if Settings.admin.is_here():
		_set_up()


func _set_up() -> void:
	_line.text_changed.connect(func(_text: String) -> void: _find())
	_line.text_submitted.connect(func(_text: String) -> void: _obey())
	_line.gui_input.connect(_on_line_input)
	%Close.pressed.connect(_set_open.bind(false))
	%Reset.pressed.connect(_reset.bind(""))
	%Copy.pressed.connect(_copy)
	%UseMine.pressed.connect(Settings.use_own)
	_fill()
	Settings.changed.connect(_show)
	Online.changed.connect(_pause_or_not)
	Online.joined.connect(_on_joined)


## Runs ahead of the menu, which would open with Esc.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.is_pressed() or menu.is_watching():
		return
	if not Settings.admin.is_here():
		# Whoever uses F1 for something else does not want to hear about it.
		if event.physical_keycode == KEY_F1 and not event.is_echo() and Settings.is_free("F1"):
			_look_for_key()
	elif event.physical_keycode in KEYS or (visible and event.physical_keycode == KEY_ESCAPE):
		if not event.is_echo():
			_set_open(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.unicode > KEY_SPACE and not _line.has_focus():
		# Whatever you clicked on last, you can always just type.
		_line.grab_focus()
		_line.select_all()


func _look_for_key() -> void:
	var is_there := Settings.find_admin()
	%Note.visible = not is_there
	if is_there:
		if _values.is_empty():
			_set_up()
		_set_open(true)
	else:
		%NoteTime.start()


func _set_open(open: bool) -> void:
	if open and menu.visible:
		menu.close()
	visible = open
	hud.visible = not open
	player.hands_off = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	_pause_or_not()
	if not open:
		get_tree().paused = false
		Settings.save()
		return
	_find()
	_line.grab_focus()
	_line.select_all()


## The menu does the same when it is open.
func _pause_or_not() -> void:
	if visible:
		get_tree().paused = not Online.is_playing()
		_show()


## The match comes first. The menu has already made room for it.
func _on_joined(_seat: int) -> void:
	if Online.links.size() == 1:
		visible = false


# --- The list -------------------------------------------------------------


func _fill() -> void:
	_values = ConsoleLine.all_values()
	for entry in _values:
		if not _headings.has(entry.group):
			_add_heading(entry)
		var row := OptionRow.new(entry.target, entry.property, ConsoleLine.help_of(entry.target)[entry.property.name])
		%List.add_child(row)
		_rows[entry] = row
	var titles := ["Match", "Movement", "Cards"]
	for thing: Resource in Settings.guns_then_blades + Settings.abilities:
		titles.append(thing.title)
	for title: String in [KeyBinds.capitalised(ConsoleLine.CHANGED)] + titles:
		var button := Button.new()
		button.theme_type_variation = &"Choice"
		button.text = title
		button.toggle_mode = true
		button.toggled.connect(func(is_on: bool) -> void: _type(title.to_lower() + " " if is_on else ""))
		%Groups.add_child(button)
		_shortcuts[title] = button


func _add_heading(first: ConsoleLine.Entry) -> void:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	var title := Label.new()
	title.text = first.group
	title.theme_type_variation = &"Heading"
	heading.add_child(title)
	var note := Label.new()
	note.theme_type_variation = &"Dim"
	note.text = _note_on(first.target)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note.clip_text = true
	heading.add_child(note)
	var reset := Button.new()
	reset.theme_type_variation = &"TextButton"
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(_reset.bind(first.group))
	heading.add_child(reset)
	%List.add_child(heading)
	_headings[first.group] = heading
	_resets[first.group] = reset


func _note_on(target: Resource) -> String:
	if target is MoveTuning:
		return "Movement"
	if target is Card:
		return "Card"
	return "" if target is MatchRules else target.role


## Puts words into the line, as if you had typed them.
func _type(text: String) -> void:
	_line.text = text
	_line.grab_focus()
	_line.caret_column = text.length()
	_find()


## Shows only what the line is about.
func _find() -> void:
	_read = ConsoleLine.new(_line.text, _values)
	var groups := {}
	for entry in _values:
		var is_found := entry in _read.found
		_rows[entry].visible = is_found
		if is_found:
			groups[entry.group] = true
	for group in _headings:
		_headings[group].visible = groups.has(group)
	for title in _shortcuts:
		_shortcuts[title].set_pressed_no_signal(_line.text.strip_edges().to_lower() == title.to_lower())
	%Scroll.scroll_vertical = 0
	_show()


func _show() -> void:
	if not visible or _read == null:
		return
	# What Enter has done stays there for as long as it is true. The rows stay as they
	# are, or one could go away while you move its slider.
	if _read.report == "" or not _read.is_true():
		_read = ConsoleLine.new(_line.text, _values)
	_answer.text = _read.report if _read.report else _read.answer
	_answer.add_theme_color_override("font_color", WRONG if _read.is_wrong else ACCENT if _read.orders else DIM)
	for group in _resets:
		_show_reset(_resets[group], group, "Reset %s" % group.to_lower())
	_show_reset(%Reset, "", "Reset all")
	var changed := _changed().size()
	%Copy.disabled = changed == 0
	_shortcuts["Changed"].text = "Changed (%d)" % changed if changed else "Changed"
	%UseMine.visible = Settings.is_led()
	%Subtitle.text = _whom_it_concerns()
	%Warning.visible = Settings.admin.left_behind != ""
	%Warning.text = "Your key is still in the game's folder: %s. Take it out before you give the folder to anybody." % Settings.admin.left_behind


func _show_reset(button: Button, group: String, text: String) -> void:
	var is_changed := not _changed(group).is_empty()
	if is_changed:
		_before_reset.erase(group)
	button.text = "Undo reset" if _before_reset.has(group) else text
	button.disabled = not is_changed and not _before_reset.has(group)


## Everything that is changed, or only what is in this group.
func _changed(group := "") -> Array[ConsoleLine.Entry]:
	return _values.filter(func(entry: ConsoleLine.Entry) -> bool:
		return group in ["", entry.group] and entry.is_changed())


func _whom_it_concerns() -> String:
	if Settings.is_led():
		return "Your friend hosts. What you change counts for everybody until you leave."
	if Online.is_playing():
		return "What you change counts for everybody right away."
	return "Everything you change here works right away."


# --- Orders ---------------------------------------------------------------


func _obey() -> void:
	_find()
	if _read.orders.is_empty():
		return
	if _said.is_empty() or _said[-1] != _line.text:
		_said.append(_line.text)
	_said_place = _said.size()
	var done := _read
	done.make_report()
	_carry_out(done.orders)
	_read = done
	_show()
	_line.select_all()


## The arrow keys bring back what you typed before.
func _on_line_input(event: InputEvent) -> void:
	var step := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
	if step == 0:
		return
	_line.accept_event()
	_said_place = clampi(_said_place + step, 0, _said.size())
	_type(_said[_said_place] if _said_place < _said.size() else "")


## Pressing it again takes the reset back, as long as nothing else has changed there.
func _reset(group: String) -> void:
	if _before_reset.has(group):
		ConsoleLine.carry_out(_before_reset[group])
		return
	var normal: Dictionary[ConsoleLine.Entry, Variant] = {}
	for entry in _changed(group):
		normal[entry] = entry.normal()
	_carry_out(normal)
	_show()


## Every group in which nothing is changed after this can get its changes back.
func _carry_out(wanted: Dictionary[ConsoleLine.Entry, Variant]) -> void:
	var before: Dictionary[String, Dictionary] = {}
	for group: String in [""] + _resets.keys():
		var changes: Dictionary[ConsoleLine.Entry, Variant] = {}
		for entry in _changed(group):
			changes[entry] = entry.value()
		if changes:
			before[group] = changes
	ConsoleLine.carry_out(wanted)
	for group in before:
		if _changed(group).is_empty():
			_before_reset[group] = before[group]


func _copy() -> void:
	DisplayServer.clipboard_set(_changes_as_text())
	%Copy.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	%Copy.text = "Copy changes"


## To send to somebody.
func _changes_as_text() -> String:
	var lines := PackedStringArray(["My 1v1 values:"])
	for entry in _changed():
		lines.append("%s = %s (was %s)" % [entry.title, entry.written(entry.value()), entry.written(entry.normal())])
	return "\n".join(lines)
