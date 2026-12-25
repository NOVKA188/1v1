extends HBoxContainer
## The two abilities you have with you: whether they are ready, how long they still go on,
## or how long you have to wait. Nothing in a match without any.

const BOX := 52.0
const GAP := 10
## Room for the key below the box.
const KEY_ROOM := 24.0
const ICON := 32.0
const ROUND := 8.0
const BACK := Color(0.08, 0.095, 0.14, 0.62)
const FAINT := Color(1.0, 1.0, 1.0, 0.22)
const INK := Color(0.08, 0.095, 0.14)
const NUMBER := 24
const KEY := 17
## A sign that is ready again jumps up a little for a moment.
const POP := 0.18
const POP_SECONDS := 0.25

var _signs: Array[Control] = []
var _pops: Array[float] = [0.0, 0.0]

@onready var _player: Player = owner.player


func _ready() -> void:
	add_theme_constant_override("separation", GAP)
	for place in Loadout.ABILITIES:
		var sign := Control.new()
		sign.custom_minimum_size = Vector2(BOX, BOX + KEY_ROOM)
		sign.mouse_filter = MOUSE_FILTER_IGNORE
		sign.draw.connect(_draw_sign.bind(sign, place))
		sign.hide()
		add_child(sign)
		_signs.append(sign)
	_player.ready_again.connect(func(number: int) -> void: _pops[maxi(_player.equipped.find(number), 0)] = 1.0)


func _process(delta: float) -> void:
	for place in _signs.size():
		_pops[place] = move_toward(_pops[place], 0.0, delta / POP_SECONDS)
		_signs[place].visible = place < _player.equipped.size()
		_signs[place].queue_redraw()


func _draw_sign(on: Control, place: int) -> void:
	var number := _player.equipped[place]
	var ability := _player.abilities[number]
	var use := _player.uses.use_of(number)
	var wait := _player.uses.wait[number]
	var middle := Vector2(BOX, BOX) * 0.5
	var box := Rect2(Vector2.ZERO, Vector2(BOX, BOX)).grow(BOX * POP * 0.5 * _pops[place])
	if use:
		# What is left of it sinks, and the icon stands out against that.
		_draw_box(on, box, BACK)
		_draw_box(on, _share_of(box, 1.0 - use.seconds / ability.lasts()), ability.color)
		ability.draw_icon(on, middle, ICON, Color.WHITE)
	elif wait > 0.0:
		_draw_box(on, box, BACK)
		_draw_box(on, _share_of(box, 1.0 - _player.uses.share_left(number)), Color(ability.color, 0.2))
		ability.draw_icon(on, middle, ICON, FAINT)
		_draw_text(on, middle, str(ceili(wait)), NUMBER, Color.WHITE)
	else:
		_draw_box(on, box, BACK, ability.color)
		ability.draw_icon(on, middle, ICON * (1.0 + POP * _pops[place]), ability.color)
	var key := Settings.keys.fill_in("{ability_%d}" % (place + 1))
	_draw_text(on, Vector2(BOX * 0.5, BOX + KEY_ROOM * 0.55), key, KEY, Color(1.0, 1.0, 1.0, 0.85))


## The lower part of it, that much.
func _share_of(box: Rect2, share: float) -> Rect2:
	var height := box.size.y * clampf(share, 0.0, 1.0)
	return Rect2(box.position.x, box.end.y - height, box.size.x, height)


func _draw_box(on: Control, box: Rect2, color: Color, rim := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(minf(ROUND, box.size.y * 0.5)))
	if rim.a > 0.0:
		style.set_border_width_all(2)
		style.border_color = rim
	on.draw_style_box(style, box)


func _draw_text(on: Control, middle: Vector2, text: String, letters: int, color: Color) -> void:
	var font := get_theme_font("font", "HudSmall")
	var size_of_it := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
	var at := middle + Vector2(-size_of_it.x * 0.5, (font.get_ascent(letters) - font.get_descent(letters)) * 0.5)
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 6, Color(INK, 0.7))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)
