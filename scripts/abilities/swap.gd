class_name Swap
extends Ability
## Throws a ball, and whoever it meets trades places with you. Both of you keep the speed you
## have, and go on looking where you looked.

## The ball sinks a little on its way, in m/s², and meets whoever is this close to its middle.
const DROP := 6.0
const WIDTH := 0.3

@export_range(10.0, 120.0, 1.0, "suffix:m/s") var speed := 45.0
@export_range(5.0, 100.0, 1.0, "suffix:m") var reach := 30.0


func _init() -> void:
	title = "Swap"
	role = "Throws a ball. Whoever it meets trades places with you"
	color = Color("ff7ad9")
	sound = preload("res://audio/swap_throw.wav")
	cooldown = 9.0


func help() -> Dictionary:
	return super().merged({
		speed = "How fast the ball flies",
		reach = "How far it gets",
	})


func facts() -> String:
	return "The ball flies %d m with %d m/s" % [reach, speed]


func _draw(on: CanvasItem, ink: Color) -> void:
	for side: float in [1.0, -1.0]:
		var line := PackedVector2Array()
		for point: Vector2 in [Vector2(-9.0, 4.0), Vector2(8.0, 4.0)]:
			line.append(Vector2(12.0, 12.0) - point * side)
		on.draw_polyline(line, ink, 2.4, true)
		var tip := Vector2(12.0, 12.0) - Vector2(10.5, 4.0) * side
		on.draw_colored_polygon([tip, tip + Vector2(5.6, -4.4) * side, tip + Vector2(5.6, 4.4) * side], ink)


func start(_who: Fighter, _use: AbilityUse) -> void:
	pass


func lasts() -> float:
	return reach / speed


func show(who: Fighter, use: AbilityUse) -> Node:
	var ball := SwapBall.new(self, who, use)
	who.get_parent().add_child(ball)
	return ball


## Where the ball is after so many seconds.
func place_after(use: AbilityUse, seconds: float) -> Vector3:
	return use.from + (use.to - use.from).normalized() * speed * seconds + Vector3.DOWN * 0.5 * DROP * seconds ** 2


func go_on(who: Fighter, use: AbilityUse, _move: MoveCommand, _trigger: GunCommand, delta: float) -> bool:
	var met := Trace.line(who, place_after(use, use.seconds - delta), place_after(use, use.seconds), who, WIDTH)
	if met.target == null and met.block == null:
		return true
	use.at = met.point
	use.landed = met.target != null
	if met.target:
		_trade(who, met.target)
	return false


func _trade(who: Fighter, target: Fighter) -> void:
	var there := target.position
	var hit := Hit.new()
	hit.ability = self
	hit.shooter = who
	hit.from = who.position
	target.take(hit)
	who.put_at(there)


func touch(target: Fighter, hit: Hit) -> void:
	target.put_at(hit.from)


func stop(who: Fighter, use: AbilityUse) -> void:
	if not use.landed:
		Effects.ball(who, use.at if use.at else place_after(use, use.seconds), color, 0.2, 0.05, 0.8, 0.2)
		return
	for place: Vector3 in [use.at, who.middle()]:
		Effects.ring(who, place, Vector3.UP, color.lerp(Color.WHITE, 0.4), 1.8, 0.35)
		Effects.ball(who, place, color, 0.5, 1.3, 0.5, 0.25)
		Effects.glow(who, place, color, 2.5, 6.0, 0.25)
		Effects.sound(who, place, preload("res://audio/swap_done.wav"), -5.0)
