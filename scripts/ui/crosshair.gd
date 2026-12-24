extends Control
## A dot to aim with. Around it: how far the pellets of a shotgun spread, a ring when
## a wall is close enough to grab, the time left while hanging on or running along
## it, and a mark for each wall kick left.

const RING := 20.0
const SHADE := Color(0.08, 0.095, 0.14, 0.55)
const FAINT := Color(1.0, 1.0, 1.0, 0.35)
const WARNING := Color("ff8a5c")

## Guns that stray less than this many degrees just hit the dot.
const WIDE := 2.0

@onready var _player: Player = owner.player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _player.down:
		return
	var s := _player.state
	var middle := size * 0.5
	_spread(middle)
	draw_circle(middle, 4.0, SHADE, true, -1.0, true)
	draw_circle(middle, 2.5, Color.WHITE, true, -1.0, true)
	if s.on_ground():
		return

	var on_wall := s.mode in [MoveState.Mode.LATCH, MoveState.Mode.WALL_RUN]
	if on_wall:
		var left := s.latch_left / maxf(Settings.tuning.latch_time, 0.01)
		if s.mode == MoveState.Mode.WALL_RUN:
			left = s.run_left / maxf(Settings.tuning.wall_run_time, 0.01)
		var color := Color.WHITE if left > 0.3 else WARNING
		_ring(middle, 1.0, SHADE, 6.0)
		_ring(middle, left, color, 3.0)
	elif s.wall_time < 0.05:
		_ring(middle, 1.0, FAINT, 2.0)

	if on_wall or s.wall_time < 0.5 or s.kicks_left < Settings.tuning.wall_kicks:
		_kicks_left(middle + Vector2(0.0, RING + 14.0), s.kicks_left)


func _spread(middle: Vector2) -> void:
	var degrees := _player.gun().spread
	if degrees < WIDE:
		return
	var view := tan(deg_to_rad(get_viewport().get_camera_3d().fov) * 0.5)
	var radius := size.y * 0.5 * tan(deg_to_rad(degrees)) / view
	# Four pieces, so it cannot be mistaken for the ring of a wall.
	for i in 4:
		var turn := PI * 0.5 * i + PI * 0.25
		draw_arc(middle, radius, turn - 0.5, turn + 0.5, 16, SHADE, 4.0, true)
		draw_arc(middle, radius, turn - 0.5, turn + 0.5, 16, Color(1.0, 1.0, 1.0, 0.7), 2.0, true)


func _ring(middle: Vector2, share: float, color: Color, width: float) -> void:
	if share > 0.0:
		draw_arc(middle, RING, -PI / 2.0, -PI / 2.0 + TAU * share, 48, color, width, true)


func _kicks_left(middle: Vector2, left: int) -> void:
	const GAP := 12.0
	var total := Settings.tuning.wall_kicks
	for i in total:
		var at := middle + Vector2((i - (total - 1) * 0.5) * GAP, 0.0)
		draw_circle(at, 4.5, SHADE, true, -1.0, true)
		draw_circle(at, 3.0, Color.WHITE if i < left else Color(1.0, 1.0, 1.0, 0.2), true, -1.0, true)
