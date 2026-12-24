extends Control
## A dot to aim with. Around it: how far the pellets of a shotgun spread, a ring with
## the stamina you have left, a faint one when a wall is close enough to grab, and a
## mark for each wall kick and dash you have before you must land.

const RING := 20.0
const SHADE := Color(0.08, 0.095, 0.14, 0.55)
const FAINT := Color(1.0, 1.0, 1.0, 0.35)
const USED := Color(1.0, 1.0, 1.0, 0.2)
const WARNING := Color("ff8a5c")
## On a wall, the ring warns you when only this much stamina is left.
const LITTLE := 0.3

## Guns that stray less than this many degrees just hit the dot.
const WIDE := 1.0

@onready var _player: Player = owner.player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _player.down or _player.is_scoped():
		return
	var s := _player.state
	var middle := size * 0.5
	_spread(middle)
	draw_circle(middle, 4.0, SHADE, true, -1.0, true)
	draw_circle(middle, 2.5, Color.WHITE, true, -1.0, true)

	var on_wall := s.mode in [MoveState.Mode.LATCH, MoveState.Mode.WALL_RUN]
	if s.stamina < 1.0:
		_stamina(middle, s.stamina, on_wall)
	if s.on_ground():
		return
	var near := s.wall_time < 0.5
	if s.wall_time < 0.05 and not on_wall:
		_ring(middle, 1.0, FAINT, 2.0)
	if on_wall or near or s.kicks_left < Settings.tuning.wall_kicks or s.dashes_left < Settings.tuning.air_dashes:
		_moves_left(middle + Vector2(0.0, RING + 14.0), s)


func _spread(middle: Vector2) -> void:
	var degrees := _player.gun().spread_at(_player.zoomed)
	if degrees < WIDE:
		return
	var view := tan(deg_to_rad(get_viewport().get_camera_3d().fov) * 0.5)
	var radius := size.y * 0.5 * tan(deg_to_rad(degrees)) / view
	# Four pieces, so it cannot be mistaken for the ring of a wall.
	for i in 4:
		var turn := PI * 0.5 * i + PI * 0.25
		draw_arc(middle, radius, turn - 0.5, turn + 0.5, 16, SHADE, 4.0, true)
		draw_arc(middle, radius, turn - 0.5, turn + 0.5, 16, Color(1.0, 1.0, 1.0, 0.7), 2.0, true)


## White once there is enough for a dash. A notch marks how much that is.
func _stamina(middle: Vector2, left: float, on_wall: bool) -> void:
	var cost := Settings.tuning.dash_cost
	var color := Color.WHITE if left >= cost else Color(1.0, 1.0, 1.0, 0.6)
	if on_wall and left < LITTLE:
		color = WARNING
	_ring(middle, 1.0, SHADE, 6.0)
	_ring(middle, left, color, 3.0)
	if cost > 0.0 and cost < 1.0:
		var way := Vector2.UP.rotated(TAU * cost)
		draw_line(middle + way * (RING - 4.0), middle + way * (RING + 4.0), SHADE, 4.0, true)
		draw_line(middle + way * (RING - 3.0), middle + way * (RING + 3.0), Color.WHITE, 1.5, true)


func _ring(middle: Vector2, share: float, color: Color, width: float) -> void:
	if share > 0.0:
		draw_arc(middle, RING, -PI / 2.0, -PI / 2.0 + TAU * share, 48, color, width, true)


## A dot for each wall kick, then an arrow for each dash.
func _moves_left(middle: Vector2, s: MoveState) -> void:
	const GAP := 12.0
	var kicks := Settings.tuning.wall_kicks
	var dashes := Settings.tuning.air_dashes
	for i in kicks + dashes:
		var at := middle + Vector2((i - (kicks + dashes - 1) * 0.5) * GAP, 0.0)
		if i < kicks:
			draw_circle(at, 4.5, SHADE, true, -1.0, true)
			draw_circle(at, 3.0, Color.WHITE if i < s.kicks_left else USED, true, -1.0, true)
		else:
			var arrow := [at + Vector2(-1.5, -4.0), at + Vector2(2.5, 0.0), at + Vector2(-1.5, 4.0)]
			draw_polyline(arrow, SHADE, 5.0, true)
			draw_polyline(arrow, Color.WHITE if i - kicks < s.dashes_left else USED, 2.5, true)
