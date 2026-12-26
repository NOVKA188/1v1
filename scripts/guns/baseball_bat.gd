class_name BaseballBat
extends Blade
## Not a blade at all, but it is held and swung like one. It takes little health and throws
## whoever it meets far away, over everything that is low. The faster you come, the further
## they fly.

## At least that much of the way they go up, or the floor would hold them.
const RISE := 0.4

@export_range(0.0, 60.0, 0.5, "suffix:m/s") var heavy_push := 27.0


func _init() -> void:
	title = "Baseball bat"
	role = "Hardly hurts, but throws them far away. Best next to an edge."
	trick_time = 4.0
	color = Color("2fe0a6")
	leaves = BattedBody
	model = preload("res://scenes/guns/baseball_bat.tscn")
	sound = preload("res://audio/bat_swing.wav")
	draw_sound = preload("res://audio/bat_draw.wav")
	heavy_sound = preload("res://audio/bat_heavy.wav")
	trick_sound = preload("res://audio/bat_show.wav")
	volume_db = -9.0
	heft = 0.3
	best_from = 0.0
	best_to = 2.5
	damage = 10.0
	fire_rate = 1.6
	heavy_damage = 20.0
	heavy_delay = 0.4
	heavy_pause = 1.3
	reach = 2.7
	push = 15.0
	width = 60.0
	heavy_width = 45.0


## Away from you, whichever way they came. Whoever is falling goes up all the same.
func throw(shooter: Fighter, target: Fighter, aim: Vector3) -> Vector3:
	var away := (aim * Vector3(1.0, 0.0, 1.0)).normalized()
	var rise := maxf(aim.y, RISE)
	var way := away * sqrt(1.0 - rise * rise) + Vector3.UP * rise
	var meeting := (shooter.state.velocity - target.state.velocity).dot(away)
	return way * (heavy_push if shooter.guns.is_heavy else push) + away * maxf(meeting, 0.0) \
			+ Vector3.UP * maxf(-target.state.velocity.y, 0.0)
