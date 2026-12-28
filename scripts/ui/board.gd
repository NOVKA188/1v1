extends PanelContainer
## Kills, deaths, assists and accuracy of everybody, and which cards they have. In a duel you
## come first, and otherwise the best one. On the floors below there is a map as well. It shows
## while you hold its key, and after the last kill until the next match starts.

const NOTE := "A: they died of something else after you had hurt them. Accuracy: how many shots hit, without melee weapons"
const NOTE_BELOW := "Saves: how often they helped somebody up. Accuracy: how many shots hit, without melee weapons"
const ALONE := "Nobody to fight. Press Esc and choose an opponent on the page Match"
const NUMBER_WIDTHS: Array[float] = [72.0, 72.0, 72.0, 116.0]
const EDGE := 14


## One line: a name, the way to that player's game, and four words. Below it are their cards.
class Line extends PanelContainer:
	var title: Label
	var ping: Label
	var words: Array[Label] = []
	var cards := CardRow.new()

	var _back := StyleBoxFlat.new()

	func _init(kind: StringName) -> void:
		_back.bg_color = Color.TRANSPARENT
		_back.set_corner_radius_all(7)
		_back.content_margin_left = EDGE
		_back.content_margin_right = EDGE
		add_theme_stylebox_override("panel", _back)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 2)
		add_child(rows)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		rows.add_child(row)
		cards.hide()
		rows.add_child(cards)
		var names := HBoxContainer.new()
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.add_theme_constant_override("separation", 12)
		row.add_child(names)
		title = _label(kind, names)
		ping = _label(&"HudSmall", names)
		for width in NUMBER_WIDTHS:
			var word := _label(kind, row)
			word.custom_minimum_size.x = width
			word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			words.append(word)

	func fill(name_there: String, written: Array) -> void:
		title.text = name_there
		for i in written.size():
			words[i].text = str(written[i])

	func paint(color: Color) -> void:
		_back.bg_color = Color(color, 0.12)
		for label: Label in [title, ping] + words:
			label.modulate = color

	func _label(kind: StringName, parent: Node) -> Label:
		var label := Label.new()
		label.theme_type_variation = kind
		parent.add_child(label)
		return label


var _head: Line
## As many as there can be players. The rest of them are hidden.
var _lines: Array[Line] = []
var _map := FloorMap.new()

@onready var _game: Match = owner.game
@onready var _player: Player = owner.player


func _ready() -> void:
	_head = Line.new(&"HudSmall")
	$Layout.add_child(_head)
	for seat in Seat.MOST:
		_lines.append(Line.new(&"HudLine"))
		$Layout.add_child(_lines[seat])
	$Layout.add_child(_map)
	%Note.move_to_front()


func _process(_delta: float) -> void:
	var is_decided := _game.is_over() and _game.tally_of(_game.ranking()[0]).points > 0
	visible = Input.is_action_pressed("scores") or (is_decided and not owner.gives_way)
	if visible:
		_show()


func _show() -> void:
	var is_below := _game.is_descent()
	var is_alone := _game.others().is_empty() and not is_below
	%Note.text = ALONE if is_alone else NOTE_BELOW if is_below else NOTE
	_head.visible = not is_alone
	if is_below:
		_head.fill("Floor %d" % _game.descent.number, ["Kills", "Downs", "Saves", "Accuracy"])
	else:
		_head.fill("First to %d" % Settings.rules.kills_to_win, ["K", "D", "A", "Accuracy"])
	_map.visible = is_below and _game.descent.built != null and not _game.descent.plan.is_bottom()
	if _map.visible:
		_map.show_floor(_game.descent, _player)
	grow_vertical = GROW_DIRECTION_BOTH if is_below else GROW_DIRECTION_END
	var order := [_player, _game.rival()] if _game.is_duel() and not is_below else [] if is_alone else _game.ranking()
	for i in _lines.size():
		_lines[i].visible = i < order.size()
		if i < order.size():
			_show_one(order[i], _lines[i])


func _show_one(who: Fighter, line: Line) -> void:
	var tally := _game.tally_of(who)
	line.paint(Seat.text_color(who.color()))
	line.cards.who = who
	line.cards.visible = not who.cards.is_empty()
	line.fill(_game.name_of(who), [tally.kills, tally.deaths, tally.assists, tally.accuracy()])
	var ping := _game.online.ping_of(who) if _game.online else -1
	line.ping.visible = ping >= 0
	line.ping.text = "%d ms" % ping
