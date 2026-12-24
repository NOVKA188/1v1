extends Control
## Whoever stays in one spot for too long is given away. If that is the other one, an
## arrow and the distance show you the way, at the edge of the screen while they are out
## of view. If it is about to be you, a few words tell you, and an eye that opens.

const COLOR := Reveals.COLOR
const SHADE := Color(0.08, 0.095, 0.14, 0.85)

## Seconds before the other side sees you that you hear of it.
const WARNING := 3.0

## The arrow floats this many metres above their head.
const ABOVE := 0.42
## It never gets closer than this to the left, the top, the right and the bottom.
const LEFT := 70.0
const TOP := 70.0
const RIGHT := 70.0
const BOTTOM := 200.0
## How far the arrow slides down at the side for somebody straight behind you.
const LOWER := 0.35
const ARROW := 13.0
## From the arrow to the middle of the text.
const TEXT_AWAY := 30.0
const POPS_FOR := 0.25

## The eye, below the crosshair.
const EYE := Vector2(0.0, 104.0)
const EYE_WIDE := 21.0

## Where the arrow is and where it points.
var _spot := Vector2.ZERO
var _way := Vector2.DOWN
## For somebody right behind you, either side is as good. It stays where it was.
var _side := 1.0
## Bigger for a moment when it appears.
var _pop := 0.0
var _was_revealed := false
var _saw_them := false
var _second := 0

@onready var _player: Player = owner.player
@onready var _match: Match = owner.game
@onready var _reveals: Reveals = _match.get_node("Reveals")


func _process(delta: float) -> void:
	_warn()
	_point(delta)


# --- If it is you ---------------------------------------------------------


func _warn() -> void:
	var left := _reveals.left
	var second := ceili(left) if left <= WARNING else 0
	if _player.is_revealed:
		$Warning.text = "They can see you"
		$Warning.modulate = COLOR
	elif second > 0:
		$Warning.text = "Move or they see you in %d" % second
		$Warning.modulate = Color.WHITE
	var was_visible: bool = $Warning.visible
	$Warning.visible = _player.is_revealed or second > 0
	if $Warning.visible or was_visible:
		queue_redraw()

	if second > 0 and second != _second:
		$Warn.play()
	if _player.is_revealed and not _was_revealed:
		$Revealed.play()
	_second = second
	_was_revealed = _player.is_revealed


# --- If it is the other one -----------------------------------------------


func _point(delta: float) -> void:
	var clearness := _reveals.clearness
	var is_shown := clearness > 0.0
	if is_shown and not _saw_them:
		_pop = 1.0
		$Revealed.play()
	_saw_them = is_shown
	_pop = move_toward(_pop, 0.0, delta / POPS_FOR)
	if is_shown or $Distance.visible:
		queue_redraw()
	$Distance.visible = is_shown
	if not is_shown:
		return

	var other := _match.opponent
	_find(other.head() + Vector3.UP * ABOVE)
	$Distance.text = "%d m" % roundi(other.position.distance_to(_player.position))
	$Distance.modulate = Color(COLOR, clearness)
	$Distance.position = _spot - _way * TEXT_AWAY - $Distance.size * 0.5


## The place on the screen, or the closest one at its edge.
func _find(there: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var seen := camera.global_transform.affine_inverse() * there
	var middle := size * 0.5
	var room := Rect2(LEFT, TOP, size.x - LEFT - RIGHT, size.y - TOP - BOTTOM)
	if seen.z < 0.0:
		var spot := camera.unproject_position(there)
		if Rect2(Vector2.ZERO, size).has_point(spot):
			_spot = spot.clamp(room.position, room.end)
			_way = Vector2.DOWN
			return
		_way = (spot - middle).normalized()
	else:
		var turned := absf(atan2(seen.x, -seen.z)) / PI
		if turned < 0.96:
			_side = signf(seen.x)
		var steep := -seen.y / Vector2(seen.x, seen.z).length()
		_way = Vector2(_side, steep + (turned * 2.0 - 1.0) * LOWER).normalized()
	var across := (room.end.x - middle.x if _way.x > 0.0 else middle.x - room.position.x) / maxf(absf(_way.x), 0.001)
	var down := (room.end.y - middle.y if _way.y > 0.0 else middle.y - room.position.y) / maxf(absf(_way.y), 0.001)
	_spot = middle + _way * minf(across, down)


# --- Drawing --------------------------------------------------------------


func _draw() -> void:
	if $Distance.visible:
		_arrow(Color(COLOR, _reveals.clearness), ARROW * (1.0 + _pop * 0.9))
	if $Warning.visible:
		var open := 1.0 if _player.is_revealed else 1.0 - _reveals.left / WARNING
		_eye(size * 0.5 + EYE, clampf(open, 0.0, 1.0), $Warning.modulate)


func _arrow(color: Color, big: float) -> void:
	var aside := _way.orthogonal()
	var corners := PackedVector2Array([
		_spot + _way * big * 0.7, _spot - _way * big * 0.5 + aside * big, _spot - _way * big * 0.5 - aside * big])
	var line := corners.duplicate()
	line.append(corners[0])
	draw_polyline(line, Color(SHADE, SHADE.a * color.a), 6.0, true)
	draw_colored_polygon(corners, color)


## Two lids and what is between them. Closed, it is only a line.
func _eye(at: Vector2, open: float, color: Color) -> void:
	var lids := PackedVector2Array()
	for i in 33:
		var turn := TAU * i / 32.0
		# A lens instead of a round shape, so the corners are sharp.
		var x := cos(turn)
		lids.append(at + Vector2(x, signf(sin(turn)) * (1.0 - x * x) * 0.62 * open) * EYE_WIDE)
	draw_polyline(lids, SHADE, 7.0, true)
	draw_polyline(lids, color, 3.0, true)
	if open > 0.3:
		draw_circle(at, EYE_WIDE * 0.33 * open, color, true, -1.0, true)
