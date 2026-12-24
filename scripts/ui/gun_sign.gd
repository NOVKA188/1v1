extends Control
## Tells what the gun in your hands is busy with, around the crosshair. While it
## is being loaded, a ring fills up. Between two shots of a slow gun, two arcs run out.

const RING := 50.0
const SHADE := Color(0.08, 0.095, 0.14, 0.6)
const FAINT := Color(1.0, 1.0, 1.0, 0.25)
const FREE := Color("f0b445")
## Guns that fire more often than this per second need no sign between two shots.
const SLOW := 2.5
## Half as wide as the arc on each side right after a shot.
const ARC := 0.75
const WORDS_BELOW := 78.0

@onready var _player: Player = owner.player
@onready var _font := get_theme_font("font", "HudText")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var gun := _player.gun()
	if _player.down or gun is Karambit:
		return
	var guns := _player.guns
	var middle: Vector2 = %Crosshair.center()
	if guns.is_loading:
		_loading(middle, gun, guns.filled(gun))
		return
	if _player.fires_for_free() and guns.loaded[guns.current] > 0:
		_endless(middle + Vector2(0.0, WORDS_BELOW - 7.0))
	# A scope has an arc for this in its rim.
	if gun.fire_rate <= SLOW and not _player.is_scoped():
		_wait(middle, guns.cooldown(gun))


func _loading(middle: Vector2, gun: Gun, share: float) -> void:
	draw_arc(middle, RING, 0.0, TAU, 64, SHADE, 10.0, true)
	draw_arc(middle, RING, 0.0, TAU, 64, FAINT, 5.0, true)
	if share > 0.0:
		draw_arc(middle, RING, -PI * 0.5, -PI * 0.5 + TAU * share, 64, gun.color, 5.0, true)
	if gun.loads_singly:
		for i in gun.shots:
			var way := Vector2.UP.rotated(TAU * i / gun.shots)
			draw_line(middle + way * (RING - 5.0), middle + way * (RING + 5.0), SHADE, 3.0, true)
	var place := middle + Vector2(-100.0, WORDS_BELOW)
	draw_string_outline(_font, place, "RELOADING", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 22, 6, SHADE)
	draw_string(_font, place, "RELOADING", HORIZONTAL_ALIGNMENT_CENTER, 200.0, 22, gun.color.lerp(Color.WHITE, 0.35))


func _wait(middle: Vector2, left: float) -> void:
	if left <= 0.0:
		return
	for side: float in [0.0, PI]:
		draw_arc(middle, RING, side - ARC * left, side + ARC * left, 24, SHADE, 6.0, true)
		draw_arc(middle, RING, side - ARC * left, side + ARC * left, 24, Color(1.0, 1.0, 1.0, 0.8), 2.5, true)


## An eight on its side: shots use up nothing.
func _endless(middle: Vector2) -> void:
	var line := PackedVector2Array()
	for i in 41:
		var turn := TAU * i / 40.0
		line.append(middle + Vector2(cos(turn), sin(turn) * cos(turn)) * 15.0 / (1.0 + sin(turn) ** 2))
	draw_polyline(line, SHADE, 7.0, true)
	draw_polyline(line, FREE, 3.0, true)
