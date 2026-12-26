extends Control
## While the rocket of a dodgeball match is after you, there is a thin ring around it. As long
## as it is out of view, the ring is at the edge of the screen with an arrow in it. A second
## ring closes in, and when the two meet it is time to swing.

const SHADE := Color(0.08, 0.095, 0.14, 0.5)
const CALM := Color(1.0, 1.0, 1.0, 0.8)
const NOW := Color("ffc53d")

const RING := 14.0
const LINE := 2.0
## How far the arrow reaches ahead and to the sides.
const ARROW := Vector2(4.5, 7.0)
## The second ring is there from so many seconds before, and that wide then.
const SHOWS := 0.8
const WIDE := 88.0
const FLAT := Vector3(1.0, 0.0, 1.0)

var pointer := Pointer.new()
## Seconds until it is time to swing, or INF.
var until_time := INF

var _bat: BaseballBat
var _was_after_you := false

@onready var _player: Player = owner.player
@onready var _match: Match = owner.game


func _ready() -> void:
	var place := _match.arsenal.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)
	_bat = _match.arsenal[place]


func is_shown() -> bool:
	return _was_after_you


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
	_ring(RING, color)
	if not pointer.is_in_view:
		var tip := pointer.spot + pointer.points * ARROW.x
		var aside := pointer.points.orthogonal() * ARROW.y
		var back := pointer.spot - pointer.points * ARROW.x
		_line([back + aside, tip, back - aside], color)
	if until_time < SHOWS and not is_time:
		var far := until_time / SHOWS
		_ring(lerpf(RING, WIDE, far), Color(CALM, CALM.a * (1.0 - far)))


func _ring(radius: float, color: Color) -> void:
	var line := PackedVector2Array()
	for i in 49:
		line.append(pointer.spot + Vector2.from_angle(TAU * i / 48.0) * radius)
	_line(line, color)


func _line(line: PackedVector2Array, color: Color) -> void:
	draw_polyline(line, Color(SHADE, SHADE.a * color.a), LINE + 2.0, true)
	draw_polyline(line, color, LINE, true)
