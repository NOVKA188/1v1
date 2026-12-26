class_name Shockwave
extends Ability
## Throws everybody around you away and sends their shots back where you look. A floor or a
## wall that you aim at from close by throws you off it.

## This close, a wall or a floor in front of you throws you off.
const CLOSE := 3.0
## At the very edge, there is still this share of the push.
const LEAST := 0.5
## Everybody is thrown up a bit, or the floor would hold them.
const LIFT := 0.45

@export_range(2.0, 20.0, 0.5, "suffix:m") var reach := 7.0
@export_range(2.0, 40.0, 1.0, "suffix:m/s") var push := 17.0
@export_range(0.0, 20.0, 1.0) var damage := 10.0
@export_range(0.0, 30.0, 1.0, "suffix:m/s") var own_push := 13.0


func _init() -> void:
	title = "Shockwave"
	role = "Throws everybody near you away, turns shots around, and lifts you off the floor you aim at"
	color = Color("7fe3ff")
	sound = preload("res://audio/shockwave.wav")
	volume_db = -5.0
	heft = 0.4
	rush = 7.0
	cooldown = 8.0


func help() -> Dictionary:
	return super().merged({
		reach = "How close they have to be",
		push = "How hard it throws them. Far away, it is half as much",
		damage = "What it takes from them. It never kills anybody by itself",
		own_push = "How hard it throws you off a floor or a wall that you aim at",
	})


func facts() -> String:
	return "Reaches %d m, throws with %d m/s, %d damage" % [reach, push, damage]


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_circle(Vector2(12.0, 12.0), 2.6, ink, true, -1.0, true)
	for ring: Array in [[6.4, 2.2], [10.4, 2.2]]:
		for side in 4:
			var middle := side * PI * 0.5
			on.draw_arc(Vector2(12.0, 12.0), ring[0], middle - 0.55, middle + 0.55, 12, ink, ring[1], true)


func start(who: Fighter, use: AbilityUse) -> void:
	_show_wave(who)
	if not who.decides_hits():
		return
	for other: Fighter in Nearby.all(Fighter.GROUP, who):
		if other != who and not other.down:
			_throw(other, who)
	var way := (use.to - use.from).normalized()
	for shot: Projectile in Nearby.all(Projectile.GROUP, who):
		if shot.shooter != who and shot.global_position.distance_to(who.middle()) < reach:
			who.turn_shot(shot, shot.global_position, way * shot.gun.flight_speed)
	if not Trace.is_clear(who, use.from, use.from + way * CLOSE):
		# Whoever is falling already wants to go up all the same.
		who.shove(-way * own_push + Vector3.UP * maxf(-who.state.velocity.y, 0.0) * maxf(-way.y, 0.0))


func _throw(other: Fighter, who: Fighter) -> void:
	var far := other.distance_to(who.middle())
	if far > reach or not Trace.is_clear(who, who.middle(), other.middle()):
		return
	var share := lerpf(1.0, LEAST, far / reach)
	var way := ((other.middle() - who.middle()) * Vector3(1.0, 0.3, 1.0)).normalized()
	var hit := Hit.new()
	hit.ability = self
	hit.shooter = who
	hit.from = who.middle()
	hit.amount = damage
	hit.push = (way + Vector3.UP * LIFT).normalized() * push * share
	other.take(hit)


func _show_wave(who: Fighter) -> void:
	var at := who.middle()
	Effects.ball(who, at, color, 0.6, reach, 0.3, 0.32)
	Effects.ring(who, at, Vector3.UP, color.lerp(Color.WHITE, 0.5), reach, 0.36)
	Effects.glow(who, at, color, 3.0, reach * 1.6, 0.3)
