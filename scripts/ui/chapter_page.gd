class_name ChapterPage
extends ScrollContainer
## A page of the menu that explains something, line by line. Names in braces become your
## keys.

const KEY_WIDTH := 190.0
const GAP := 10

var _list := VBoxContainer.new()
## The texts as they are written, by the label that shows each of them.
var _texts := {}


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", GAP)
	add_child(_list)


func _ready() -> void:
	Settings.changed.connect(_fill_in)
	_fill_in()


## Each line has two parts: what it is about, and what there is to say. Returns the row
## with the title.
func _add_chapter(title: String, lines: Array) -> HBoxContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"Box"
	_list.add_child(box)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	box.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", GAP)
	words.add_child(top)
	var heading := _label(title)
	heading.theme_type_variation = &"Heading"
	top.add_child(heading)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	words.add_child(grid)
	for line: Array in lines:
		var key := _label(line[0])
		key.theme_type_variation = &"Key"
		key.custom_minimum_size.x = KEY_WIDTH
		key.size_flags_vertical = SIZE_SHRINK_BEGIN
		grid.add_child(key)
		var what := _label(line[1])
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		grid.add_child(what)
	return top


## What some words in braces stand for right now, apart from keys.
func _meanings() -> Dictionary:
	return {}


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	_texts[label] = text
	return label


func _fill_in() -> void:
	var meanings := _meanings()
	for label: Label in _texts:
		var text: String = _texts[label]
		for word: String in meanings:
			text = text.replace("{%s}" % word, meanings[word])
		label.text = Settings.keys.fill_in(text)
