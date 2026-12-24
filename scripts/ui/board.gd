extends PanelContainer
## Kills, deaths, assists and accuracy of both sides. It shows while you hold its key, and
## after the last kill until the next match starts.

const YOUR_COLOR := Color(1.0, 0.55, 0.47)
const THEIR_COLOR := Color(0.45, 0.88, 0.85)
const NOTE := "A: they blew themselves up after you had hurt them. Accuracy: how many shots hit, without the karambit"
const ALONE := "Nobody to fight. Press Esc and choose an opponent on the page Match"
const NUMBER_WIDTHS: Array[float] = [72.0, 72.0, 72.0, 116.0]
const EDGE := 14

## The labels of the first line, and those of both sides: a name and four words each.
var _head: Array[Label] = []
var _lines: Array[Array] = []
var _boxes: Array[Control] = []
var _ping := _label(&"HudSmall")

@onready var _game: Match = owner.game


func _ready() -> void:
	_head = _add_line(&"HudSmall", Color.WHITE)
	_lines = [_add_line(&"HudCallout", YOUR_COLOR), _add_line(&"HudCallout", THEIR_COLOR)]
	_lines[1][0].add_sibling(_ping)
	%Note.move_to_front()


func _process(_delta: float) -> void:
	var is_decided := _game.is_over() and _game.your_kills + _game.their_kills > 0
	visible = Input.is_action_pressed("scores") or is_decided
	if visible:
		_show()


func _show() -> void:
	var is_alone := _game.opponent == null
	for box in _boxes:
		box.visible = not is_alone
	%Note.text = ALONE if is_alone else NOTE
	_fill(_head, "First to %d" % Settings.rules.kills_to_win, ["K", "D", "A", "Accuracy"])
	_fill(_lines[0], "You", _game.yours.counts() + [_game.yours.accuracy()])
	_fill(_lines[1], _game.their_name(), _game.theirs.counts() + [_game.theirs.accuracy()])
	_ping.visible = _game.online != null
	if _ping.visible:
		_ping.text = "%d ms" % roundi(Online.link.ping * 1000.0)


func _fill(line: Array, title: String, words: Array) -> void:
	line[0].text = title
	for i in words.size():
		line[i + 1].text = str(words[i])


func _add_line(kind: StringName, color: Color) -> Array[Label]:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(color, 0.0 if color == Color.WHITE else 0.12)
	back.set_corner_radius_all(7)
	back.content_margin_left = EDGE
	back.content_margin_right = EDGE
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	$Layout.add_child(box)
	_boxes.append(box)

	var names := HBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 12)
	row.add_child(names)
	var line: Array[Label] = [_label(kind)]
	names.add_child(line[0])
	for width in NUMBER_WIDTHS:
		var word := _label(kind)
		word.custom_minimum_size.x = width
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(word)
		line.append(word)
	for label in line:
		label.modulate = color
	return line


func _label(kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	return label
