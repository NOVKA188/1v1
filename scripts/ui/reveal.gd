extends Control
## Whoever makes no sound for too long is given away. If that is one of the others, an
## arrow and the distance show you the way, at the edge of the screen while they are out
## of view. If it is about to be you, a few words tell you, and an eye that opens.

const COLOR := Reveals.COLOR
const SHADE := Color(0.08, 0.095, 0.14, 0.85)

## Seconds before the others see you that you hear of it.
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
## From the arrow to the middle of the text. At its side, a text wider than this needs
## more room.
const TEXT_AWAY := 30.0
const TEXT_WIDE := 36.0
const POPS_FOR := 0.25

## The eye, below the crosshair.
const EYE := Vector2(0.0, 104.0)
const EYE_WIDE := 21.0


## The way to whoever has a seat.
class Way:
	## Where the arrow is and where it points.
	var spot := Vector2.ZERO
	var points := Vector2.DOWN
	## For somebody right behind you, either side is as good. It stays where it was.
	var side := 1.0
	## Bigger for a moment when it appears.
	var pop := 0.0
	var clearness := 0.0
	var distance: Label
	## Around the arrow. With more than two of you it is their colour.
	var rim := SHADE


## By their seats.
var _ways: Array[Way] = []
var _was_revealed := false
var _second := 0

@onready var _player: Player = owner.player
@onready var _match: Match = owner.game
@onready var _reveals: Reveals = _match.get_node("Reveals")


func _ready() -> void:
	for seat in Seat.MOST:
		var way := Way.new()
		way.distance = $Distance.duplicate()
		add_child(way.distance)
		_ways.append(way)
	$Distance.free()


func _process(delta: float) -> void:
	_warn()
	for seat in Seat.MOST:
		_point(_ways[seat], _match.fighters[seat], delta)


# --- If it is you ---------------------------------------------------------


func _warn() -> void:
	var left := _reveals.left
	var second := ceili(left) if left <= WARNING else 0
	if _player.is_revealed:
		$Warning.text = "They can see you"
		$Warning.modulate = COLOR
	elif second > 0:
		$Warning.text = "Make a sound or they see you in %d" % second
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


# --- If it is one of the others -------------------------------------------


func _point(way: Way, who: Fighter, delta: float) -> void:
	var was_shown := way.clearness > 0.0
	way.clearness = _reveals.clearness_of(who) if who and who != _player else 0.0
	var is_shown := way.clearness > 0.0
	if is_shown and not was_shown:
		way.pop = 1.0
		$Revealed.play()
	way.pop = move_toward(way.pop, 0.0, delta / POPS_FOR)
	if is_shown or was_shown:
		queue_redraw()
	way.distance.visible = is_shown
	if not is_shown:
		return

	_find(way, who.head() + Vector3.UP * ABOVE)
	way.distance.text = "%d m" % roundi(who.position.distance_to(_player.position))
	way.rim = SHADE
	if not _match.is_duel():
		way.distance.text = "%s %s" % [_match.name_of(who), way.distance.text]
		way.rim = who.color()
	way.distance.modulate = Color(COLOR, way.clearness)
	way.distance.reset_size()
	var away := TEXT_AWAY + absf(way.points.x) * maxf(way.distance.size.x - TEXT_WIDE, 0.0) * 0.5
	way.distance.position = way.spot - way.points * away - way.distance.size * 0.5


## The place on the screen, or the closest one at its edge.
func _find(way: Way, there: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var seen := camera.global_transform.affine_inverse() * there
	var middle := size * 0.5
	var room := Rect2(LEFT, TOP, size.x - LEFT - RIGHT, size.y - TOP - BOTTOM)
	if seen.z < 0.0:
		var spot := camera.unproject_position(there)
		if Rect2(Vector2.ZERO, size).has_point(spot):
			way.spot = spot.clamp(room.position, room.end)
			way.points = Vector2.DOWN
			return
		way.points = (spot - middle).normalized()
	else:
		var turned := absf(atan2(seen.x, -seen.z)) / PI
		if turned < 0.96:
			way.side = signf(seen.x)
		var steep := -seen.y / Vector2(seen.x, seen.z).length()
		way.points = Vector2(way.side, steep + (turned * 2.0 - 1.0) * LOWER).normalized()
	var to := way.points
	var across := (room.end.x - middle.x if to.x > 0.0 else middle.x - room.position.x) / maxf(absf(to.x), 0.001)
	var down := (room.end.y - middle.y if to.y > 0.0 else middle.y - room.position.y) / maxf(absf(to.y), 0.001)
	way.spot = middle + to * minf(across, down)


# --- Drawing --------------------------------------------------------------


func _draw() -> void:
	for seat in Seat.MOST:
		if _ways[seat].clearness > 0.0:
			_arrow(_ways[seat])
	if $Warning.visible:
		var open := 1.0 if _player.is_revealed else 1.0 - _reveals.left / WARNING
		_eye(size * 0.5 + EYE, clampf(open, 0.0, 1.0), $Warning.modulate)


func _arrow(way: Way) -> void:
	var big := ARROW * (1.0 + way.pop * 0.9)
	var aside := way.points.orthogonal()
	var corners := PackedVector2Array([way.spot + way.points * big * 0.7,
			way.spot - way.points * big * 0.5 + aside * big, way.spot - way.points * big * 0.5 - aside * big])
	var line := corners.duplicate()
	line.append(corners[0])
	if way.rim != SHADE:
		draw_polyline(line, Color(SHADE, SHADE.a * way.clearness), 14.0, true)
		draw_polyline(line, Color(way.rim, way.clearness), 9.0, true)
	draw_polyline(line, Color(SHADE, SHADE.a * way.clearness), 6.0 if way.rim == SHADE else 3.0, true)
	draw_colored_polygon(corners, Color(COLOR, way.clearness))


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
