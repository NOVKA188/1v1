extends GridContainer
## Every gun with its key and the shots left in it. The one you hold stands out.

const FAINT := Color(1.0, 1.0, 1.0, 0.45)

## One row for each gun: its key, its name and its shots.
var _rows: Array[Array] = []

@onready var _player: Player = owner.player


func _ready() -> void:
	for i in Settings.guns.size():
		var row: Array[Label] = [_label("HudKey"), _label("HudSmall"), _label("HudSmall")]
		row[1].text = Settings.guns[i].title
		row[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row[2].custom_minimum_size.x = 26.0
		_rows.append(row)
	Settings.changed.connect(_show_keys)
	_show_keys()


func _process(_delta: float) -> void:
	for i in _rows.size():
		var held := i == _player.guns.current
		var row := _rows[i]
		row[2].text = str(_player.guns.loaded[i])
		row[1].modulate = Settings.guns[i].color if held else FAINT
		row[0].modulate = Color.WHITE if held else FAINT
		row[2].modulate = row[0].modulate


func _show_keys() -> void:
	for i in _rows.size():
		_rows[i][0].text = Settings.keys.fill_in("{gun_%d}" % (i + 1))


func _label(kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	add_child(label)
	return label
