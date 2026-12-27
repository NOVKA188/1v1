class_name Swap
extends Ability
## You trade places with whoever is closest to your crosshair, and still have them in front
## of you as before. You keep your speed, and they lose theirs. They go on looking where they
## looked, so somebody who looked at you has you behind them now. And what was about to hit
## you hits them, even if it is their own.

## The thin line between the two places ends so many metres before each of them. Otherwise it
## would cover half of what whoever stands there sees.
const LINE := 0.05
const LINE_SECONDS := 0.3
const GAP := 2.5
## This far from the middle of the chest, a shoulder that shows around a corner is enough.
const SHOULDER := 0.3

@export_range(5.0, 100.0, 1.0, "suffix:m") var reach := 30.0
@export_range(1.0, 60.0, 1.0, "suffix:°") var wide := 20.0


func _init() -> void:
	title = "Swap"
	role = "Trades places with whoever you look at. You come out behind them"
	color = Color("ff7ad9")
	sound = preload("res://audio/swap_done.wav")
	volume_db = -5.0
	rush = 8.0
	cooldown = 12.0


func help() -> Dictionary:
	return super().merged({
		reach = "How far away they may be",
		wide = "How far they may be from your crosshair",
	})


func facts() -> String:
	return "Up to %d m away. What was about to hit you hits them" % reach


func _draw(on: CanvasItem, ink: Color) -> void:
	for side: float in [1.0, -1.0]:
		var line := PackedVector2Array()
		for point: Vector2 in [Vector2(-9.0, 4.0), Vector2(8.0, 4.0)]:
			line.append(Vector2(12.0, 12.0) - point * side)
		on.draw_polyline(line, ink, 2.4, true)
		var tip := Vector2(12.0, 12.0) - Vector2(10.5, 4.0) * side
		on.draw_colored_polygon([tip, tip + Vector2(5.6, -4.4) * side, tip + Vector2(5.6, 4.4) * side], ink)


func aim(who: Fighter, way: Vector3) -> AbilityUse:
	var target := _whom(who, way)
	var use := AbilityUse.new(who.middle(), target.middle() if target else who.middle(), target != null)
	use.target = target
	return use


## Out of all that they can see, the one closest to where they look. If they look at several
## who stand behind each other, that is the first one.
func _whom(who: Fighter, way: Vector3) -> Fighter:
	var eyes := who.eyes()
	var others := Nearby.all(Fighter.GROUP, who).filter(func(other: Fighter) -> bool:
		return other != who and not (other.down or other.is_safe() or other.is_hidden()) and other.distance_to(eyes) < reach)
	others.sort_custom(func(one: Fighter, other: Fighter) -> bool: return one.distance_to(eyes) < other.distance_to(eyes))
	var closest: Fighter = null
	var least := deg_to_rad(wide)
	for other: Fighter in others:
		var angle := way.angle_to(other.nearest_point(eyes + way * other.distance_to(eyes)) - eyes)
		if angle < least and _can_see(who, other):
			closest = other
			least = angle
	return closest


## Whether they see any of somebody: the middle, the top of the head or a shoulder.
func _can_see(who: Fighter, other: Fighter) -> bool:
	var eyes := who.eyes()
	var top := other.eyes() + Vector3.UP * Fighter.HEAD_RADIUS
	var chest := other.middle().lerp(top, 0.5)
	var aside := eyes.direction_to(chest).cross(Vector3.UP).normalized() * SHOULDER
	return [other.middle(), top, chest + aside, chest - aside].any(
			func(at: Vector3) -> bool: return Trace.is_clear(who, eyes, at))


func start(who: Fighter, use: AbilityUse) -> void:
	var light := color.lerp(Color.WHITE, 0.4)
	var way := use.from.direction_to(use.to)
	if use.from.distance_to(use.to) > GAP * 2.0:
		Effects.streak(who, use.from + way * GAP, use.to - way * GAP, light, LINE, LINE_SECONDS)
	for place: Vector3 in [use.from, use.to]:
		Effects.ring(who, place, Vector3.UP, light, 1.8, 0.35)
		Effects.glow(who, place, color, 2.5, 6.0, 0.25)
	if use.target:
		_trade(who, use.target)
	# Whoever uses it is heard at the other end.
	Effects.sound(who, use.from, sound, volume_db)


func _trade(who: Fighter, target: Fighter) -> void:
	var hit := Hit.new()
	hit.ability = self
	hit.shooter = who
	hit.from = who.position
	var way := target.position - who.position
	var from_eyes := (target.middle() - target.position) - (who.eyes() - who.position)
	who.put_at(target.position, PI, _rise(from_eyes - way) - _rise(from_eyes + way))
	target.take(hit)
	# A shot flies right through whoever fired it, so these are not theirs any more.
	for shot: Projectile in Nearby.all(Projectile.GROUP, who):
		if shot.shooter == target and shot.gun.fuse == 0.0 and shot.velocity != Vector3.ZERO:
			who.turn_shot(shot, shot.global_position, shot.velocity, shot.force)


## How far up that points, in radians.
func _rise(way: Vector3) -> float:
	return asin(clampf(way.normalized().y, -1.0, 1.0))


func touch(target: Fighter, hit: Hit) -> void:
	var there := target.position
	target.put_at(hit.from)
	target.state.velocity = Vector3.ZERO
	# In their own game they are there already, and often that cannot be seen here yet.
	var seen := hit.shooter.position
	if not hit.shooter.decides_hits() and seen.distance_to(hit.from) < seen.distance_to(there):
		hit.shooter.put_at(there)
