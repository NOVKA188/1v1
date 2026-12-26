extends Control
## While the rocket of a dodgeball match is after you, there is a ring around it. As long as
## it is out of view, the ring is at the edge of the screen with an arrow in it. A second
## ring closes in, and when the two meet it is time to swing.

const SHADE := Color(0.08, 0.095, 0.14, 0.5)
const CALM := Color(1.0, 1.0, 1.0, 0.85)
const NOW := Color("ffc53d")

## Nobody looks at the edge of the screen, so there it is bigger.
const RING := 26.0
const RING_AT_EDGE := 40.0
const LINE := 3.0
## The corners of the arrow, ahead and aside, for a ring of 1.
const ARROW: Array[Vector2] = [Vector2(0.62, 0.0), Vector2(-0.38, 0.5), Vector2(-0.16, 0.0), Vector2(-0.38, -0.5)]
## The second ring is there from so many seconds before, and that much wider then.
const SHOWS := 0.8
const WIDER := 74.0
const FURTHER_IN := 44.0
const FLAT := Vector3(1.0, 0.0, 1.0)

var pointer := Pointer.new()
## Seconds until it is time to swing, or INF.
var until_time := INF

var _bat: BaseballBat
var _was_after_you := false

@onready var _player: Player = owner.player
@onready var _match: Match = owner.game


func _ready() -> void:
	pointer.further_in = FURTHER_IN
	var place := _match.arsenal.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)
	_bat = _match.arsenal[place]


func is_shown() -> bool:
	return _was_after_you


func ring() -> float:
	return RING if pointer.is_in_view else RING_AT_EDGE


func _process(_delta: float) -> void:
	var rocket := _match.dodgeball.rocket
	var is_after_you := is_instance_valid(rocket) and rocket.target == _player and not _player.down
	if is_after_you and not _was_after_you:
		$OnYou.play()
	if is_after_you or _was_after_you:
		queue_redraw()
	_was_after_you = is_after_you
	until_time = INF
	if is_after_you:
		pointer.find(rocket.seen_at(), self)
		until_time = rocket.comes_within(_bat.reach, _player.state.velocity * FLAT) - _bat.early_for(rocket.velocity.length())


func _draw() -> void:
	if not is_shown():
		return
	var is_time := until_time <= 0.0
	var color := NOW if is_time else CALM
	_ring(ring(), color)
	if not pointer.is_in_view:
		_arrow(color)
	if until_time < SHOWS and not is_time:
		var far := until_time / SHOWS
		_ring(ring() + WIDER * far, Color(CALM, CALM.a * (1.0 - far)))


func _arrow(color: Color) -> void:
	var corners := PackedVector2Array()
	for corner in ARROW:
		var way := pointer.points * corner.x + pointer.points.orthogonal() * corner.y
		corners.append(pointer.spot + way * ring())
	_line(corners + PackedVector2Array([corners[0]]), color)
	draw_colored_polygon(corners, color)


func _ring(radius: float, color: Color) -> void:
	var line := PackedVector2Array()
	for i in 49:
		line.append(pointer.spot + Vector2.from_angle(TAU * i / 48.0) * radius)
	_line(line, color)


func _line(line: PackedVector2Array, color: Color) -> void:
	draw_polyline(line, Color(SHADE, SHADE.a * color.a), LINE + 2.0, true)
	draw_polyline(line, color, LINE, true)
