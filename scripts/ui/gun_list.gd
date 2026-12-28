extends GridContainer
## What you carry, with its key and the shots left in it. Where they are limited, those that you
## carry around count, too. The one you hold stands out.

const FAINT := Color(1.0, 1.0, 1.0, 0.45)

## One row for each of them: its key, its name and its shots.
var _rows: Array[Array] = []
var _shown: Array[int] = []

@onready var _player: Player = owner.player


func _ready() -> void:
	Settings.changed.connect(_name_them)


func _process(_delta: float) -> void:
	if _player.carried != _shown:
		_shown = _player.carried.duplicate()
		_name_them()
	for i in _shown.size():
		var gun := _player.arsenal[_shown[i]]
		var held := _shown[i] == _player.guns.current
		var row := _rows[i]
		row[2].text = "" if gun is Blade else str(_player.guns.loaded[_shown[i]] + maxi(_player.guns.spare[_shown[i]], 0))
		row[1].modulate = gun.color if held else FAINT
		row[0].modulate = Color.WHITE if held else FAINT
		row[2].modulate = row[0].modulate


## A match with abilities leaves you fewer guns.
func _name_them() -> void:
	while _rows.size() < _shown.size():
		_add_row()
	for i in _rows.size():
		var is_there := i < _shown.size()
		for label: Label in _rows[i]:
			label.visible = is_there
		if is_there:
			var gun := _player.arsenal[_shown[i]]
			_rows[i][0].text = Settings.keys.fill_in("{knife}" if gun is Blade else "{gun_%d}" % (i + 1))
			_rows[i][1].text = gun.title


func _add_row() -> void:
	var row: Array[Label] = [_label("HudKey"), _label("HudSmall"), _label("HudSmall")]
	row[2].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row[2].custom_minimum_size.x = 26.0
	_rows.append(row)


func _label(kind: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	add_child(label)
	return label
