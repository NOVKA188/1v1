extends GridContainer
## What you carry, with its key and the shots left in it. The one you hold stands out.

const FAINT := Color(1.0, 1.0, 1.0, 0.45)

## One row for each of them: its key, its name and its shots.
var _rows: Array[Array] = []
var _shown: Array[int] = []

@onready var _player: Player = owner.player


func _ready() -> void:
	for i in _player.carried.size():
		var row: Array[Label] = [_label("HudKey"), _label("HudSmall"), _label("HudSmall")]
		row[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row[2].custom_minimum_size.x = 26.0
		_rows.append(row)
	Settings.changed.connect(_show_keys)
	_show_keys()


func _process(_delta: float) -> void:
	if _player.carried != _shown:
		_shown = _player.carried.duplicate()
		for i in _rows.size():
			_rows[i][1].text = _player.arsenal[_shown[i]].title
	for i in _rows.size():
		var gun := _player.arsenal[_shown[i]]
		var held := _shown[i] == _player.guns.current
		var row := _rows[i]
		row[2].text = "" if gun is Karambit else str(_player.guns.loaded[_shown[i]])
		row[1].modulate = gun.color if held else FAINT
		row[0].modulate = Color.WHITE if held else FAINT
		row[2].modulate = row[0].modulate


func _show_keys() -> void:
	for i in _rows.size():
		_rows[i][0].text = Settings.keys.fill_in("{gun_%d}" % (i + 1) if i < Loadout.SIZE else "{knife}")


func _label(kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	add_child(label)
	return label
