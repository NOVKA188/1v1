extends Control
## Tells what the gun in your hands is busy with, by a thin ring close around the dot.
## While it is being loaded, the ring fills up in its colour. Between two shots of a slow
## gun, a white one runs out. For a revolver, it has a piece for each bullet, and those
## that are ready light up.

const RING := 11.0
const WIDTH := 2.0
const SHADE := Color(0.08, 0.095, 0.14, 0.5)
const WAITING := Color(1.0, 1.0, 1.0, 0.85)
const NOT_READY := Color(1.0, 1.0, 1.0, 0.3)
## Radians between two bullets.
const GAP := 0.36
const FREE := Color("f0b445")
## Guns that fire more often than this per second need no sign between two shots.
const SLOW := 2.5
const ENDLESS_BELOW := 58.0

@onready var _player: Fighter = owner.player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var gun := _player.gun()
	if _player.down or gun is Blade or gun is Burden:
		return
	var guns := _player.guns
	var middle: Vector2 = %Crosshair.center()
	if guns.is_loading:
		_ring(middle, guns.filled(gun), gun.color)
		return
	if _player.fires_for_free() and guns.loaded[guns.current] > 0:
		_endless(middle + Vector2(0.0, ENDLESS_BELOW))
	if guns.charged > 0:
		_bullets(middle, gun, mini(guns.loaded[guns.current], Revolver.CHAMBERS))
	# A scope has an arc for this in its rim.
	if gun.fire_rate <= SLOW and guns.cooldown(gun) > 0.0 and not _player.is_scoped():
		_ring(middle, guns.cooldown(gun), WAITING)


func _ring(middle: Vector2, share: float, color: Color) -> void:
	draw_arc(middle, RING, 0.0, TAU, 32, SHADE, WIDTH + 2.0, true)
	draw_arc(middle, RING, -PI * 0.5, -PI * 0.5 + TAU * share, 32, color, WIDTH, true)


## The next one lights up little by little. Nobody knows that of a friend.
func _bullets(middle: Vector2, revolver: Revolver, count: int) -> void:
	var guns := _player.guns
	var next := 1.0 - guns.charge_left / revolver.charge_time if guns.charge_left > 0.0 else 0.0
	for i in count:
		var from := -PI * 0.5 + TAU * i / Revolver.CHAMBERS + GAP * 0.5
		var length := TAU / Revolver.CHAMBERS - GAP
		var share := 1.0 if i < guns.charged else next if i == guns.charged else 0.0
		draw_arc(middle, RING, from - 0.08, from + length + 0.08, 12, SHADE, WIDTH + 2.0, true)
		draw_arc(middle, RING, from, from + length, 12, NOT_READY, WIDTH, true)
		if share > 0.0:
			draw_arc(middle, RING, from, from + length * share, 12, revolver.color.lerp(Color.WHITE, 0.3), WIDTH, true)


## An eight on its side: shots use up nothing.
func _endless(middle: Vector2) -> void:
	var line := PackedVector2Array()
	for i in 41:
		var turn := TAU * i / 40.0
		line.append(middle + Vector2(cos(turn), sin(turn) * cos(turn)) * 15.0 / (1.0 + sin(turn) ** 2))
	draw_polyline(line, SHADE, 7.0, true)
	draw_polyline(line, FREE, 3.0, true)
