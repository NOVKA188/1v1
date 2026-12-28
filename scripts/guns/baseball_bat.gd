class_name BaseballBat
extends Blade
## Not a blade at all, but it is held and swung like one. It takes little health and throws
## whoever it meets far away, over everything that is low. The faster you come, the further
## they fly. And it sends every shot back that takes its time to arrive.

## At least that much of the way they go up, or the floor would hold them.
const RISE := 0.4
## A light swing makes a shot this many times as fast. So the longer it goes back and forth,
## the harder it gets to meet it.
const LIVELIER := 1.1
## But never faster than this, in m/s, or nobody could see it any more.
const FASTEST := 100.0
## Metres that a shot flies within reach before it gets whoever holds the bat.
const WITHIN_REACH := 2.1

@export_range(0.0, 60.0, 0.5, "suffix:m/s") var heavy_push := 27.0
@export_range(0.0, 1.0, 0.05, "suffix:s") var swing_time := 0.2
@export_range(1.0, 3.0, 0.1, "suffix:×") var home_run := 1.5


func _init() -> void:
	title = "Baseball bat"
	role = "Hardly hurts, but throws them far away. Bats rockets back."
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


## Away from you, whichever way they came. Whoever is falling goes up all the same. In sumo a
## run-up counts for less, and whoever is hurt flies further, but no higher. That would only give
## them more time to come back.
func throw(shooter: Fighter, target: Target, aim: Vector3) -> Vector3:
	var away := (aim * Vector3(1.0, 0.0, 1.0)).normalized()
	var rise := maxf(aim.y, RISE)
	var strength := heavy_push if shooter.guns.is_heavy else push
	var along := strength * sqrt(1.0 - rise * rise)
	var run_up := shooter.state.velocity.dot(away)
	if shooter.rules.has_rounds():
		along *= Sumo.push_on(target.health / target.most_health())
		run_up = shooter.state.lasting(run_up) * Sumo.RUN_UP
	along += maxf(run_up - target.moving().dot(away), 0.0)
	return away * along + Vector3.UP * (strength * rise + maxf(-target.moving().y, 0.0))


## For as long as somebody swings: every shot within reach flies to where they aim, and is
## theirs from now on. So do the heads that are thrown on the floors below.
func send_back(who: Fighter, aim: Vector3) -> void:
	var is_heavy := who.guns.is_heavy
	for head: ThrownHead in Nearby.all(ThrownHead.GROUP, who):
		if head.turned_by == null and _reaches(who, head.position, aim, heavy_width if is_heavy else width):
			who.head_turned.emit(head, who.eyes(), aim)
			head.turn(who, who.eyes(), aim)
	for shot: Projectile in Nearby.all(Projectile.GROUP, who):
		if not _meets(who, shot, aim, heavy_width if is_heavy else width):
			continue
		if is_heavy:
			knock_back(who, shot, aim, home_run, home_run)
		else:
			knock_back(who, shot, aim)
		if shot is DodgeRocket:
			# It may be back before anybody could swing a second time.
			who.guns.fire_wait[who.guns.current] = 0.0


## One shot flies to where they aim, so many times as fast as it came and hitting so many times as
## hard. Without a bat it is the same as with a light swing.
static func knock_back(who: Fighter, shot: Projectile, aim: Vector3, livelier := LIVELIER, harder := 1.0) -> void:
	var speed := minf(maxf(shot.velocity.length(), shot.least_speed()) * livelier, FASTEST)
	who.turn_shot(shot, shot.start_from(who), shot.gun.lifted(aim) * speed, harder)


## A swing may begin a little too early or too late and still meets a shot of that speed. The
## middle of all these moments is so many seconds before it comes within reach.
func early_for(speed: float) -> float:
	return (swing_time - WITHIN_REACH / speed) * 0.5


func _meets(who: Fighter, shot: Projectile, aim: Vector3, how_wide: float) -> bool:
	if not shot.can_be_batted_by(who):
		return false
	return _reaches(who, shot.global_position, aim, how_wide)


func _reaches(who: Fighter, at: Vector3, aim: Vector3, how_wide: float) -> bool:
	var way := at - who.eyes()
	return way.length() < reach and aim.angle_to(way) < deg_to_rad(how_wide) and Trace.is_clear(who, who.eyes(), at)
