extends Control
## The cards that one can be yours of after you died, each with its key below. The one that
## you have picked stays there until you are back.

const BOX := Vector2(340.0, 96.0)
const GAP := 16.0
## From the lower edge of the screen. There is room for the keys, and below them for the health
## of whoever you watch in the killcam.
const BELOW := 160.0
const KEY_BELOW := 18.0
const ICON := 54.0
const EDGE := 20.0
const TITLE := 24
const LETTERS := 18
const KEY := 22
const LINES := 2
const DIM := Color(1.0, 1.0, 1.0, 0.78)
## They come up from that far below in so many seconds.
const COMES := 0.2
const FAR := 26.0
## What you did not pick fades to this in the same time.
const LEFT_OVER := 0.22

var _shown := PackedInt32Array()
## Which of them is yours, by its place. Below zero none.
var _taken := -1
## Seconds since they came, or since you took one.
var _age := 0.0

@onready var _player: Player = owner.player


func _ready() -> void:
	hide()
	_player.picked.connect(_on_picked)
	_player.spawned.connect(_clear)


func _process(delta: float) -> void:
	_age += delta
	if _player.offer.is_empty() and _taken < 0:
		# Nobody gets anything after the last kill.
		_clear()
	elif _player.offer and _player.offer != _shown:
		_shown = _player.offer
		_taken = -1
		_age = 0.0
		show()
	if visible and _age - delta < COMES:
		queue_redraw()


func _on_picked(card: int) -> void:
	_taken = _shown.find(card)
	_age = 0.0
	$Taken.play()


func _clear() -> void:
	_shown = PackedInt32Array()
	_taken = -1
	hide()


func _draw() -> void:
	var share := ease(minf(_age / COMES, 1.0), 0.4)
	var whole := _shown.size() * (BOX.x + GAP) - GAP
	for place in _shown.size():
		var at := Vector2((size.x - whole) * 0.5 + place * (BOX.x + GAP), size.y - BELOW - BOX.y)
		var strength := 1.0
		if _taken < 0:
			at.y += FAR * (1.0 - share)
			strength = share
		elif place != _taken:
			strength = lerpf(1.0, LEFT_OVER, share)
		_draw_card(Rect2(at, BOX), _player.deck[_shown[place]], place == _taken, strength)
		if _taken < 0:
			var key := Settings.keys.fill_in("{gun_%d}" % (place + 1))
			SignPainter.words(self, at + Vector2(BOX.x * 0.5, BOX.y + KEY_BELOW), key, KEY, Color(1.0, 1.0, 1.0, strength))


## The picture on the left, and next to it the name above what it does.
func _draw_card(where: Rect2, card: Card, is_taken: bool, strength: float) -> void:
	var color := Color(card.color, strength)
	var back := Color(SignPainter.INK, 0.82 * strength)
	SignPainter.box(self, where, back, color if is_taken else Color.TRANSPARENT)
	card.draw_icon(self, where.position + Vector2(EDGE + ICON * 0.5, BOX.y * 0.5), ICON, color)
	var font := get_theme_font("font", "HudSmall")
	var left := where.position.x + EDGE * 2.0 + ICON
	var width := where.end.x - left - EDGE * 0.5
	var line := card.line()
	width = _even_width(font, line, width)
	var rows := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width, LETTERS, LINES).y
	var top := where.get_center().y - (font.get_height(TITLE) + rows) * 0.5
	draw_string(font, Vector2(left, top + font.get_ascent(TITLE)), card.title, HORIZONTAL_ALIGNMENT_LEFT, width, TITLE,
			Color(card.color.lerp(Color.WHITE, 0.35), strength))
	draw_multiline_string(font, Vector2(left, top + font.get_height(TITLE) + font.get_ascent(LETTERS)), line,
			HORIZONTAL_ALIGNMENT_LEFT, width, LETTERS, LINES, Color(DIM, DIM.a * strength))


## How wide a text may get so that both of its lines are about as long, and no word stands alone.
func _even_width(font: Font, text: String, most: float) -> float:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x * 0.5
	if width * LINES <= most:
		return most
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, most, LETTERS).y
	while width < most and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, LETTERS).y > height:
		width += 4.0
	return minf(width, most)
