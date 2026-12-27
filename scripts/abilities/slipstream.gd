class_name Slipstream
extends Ability
## The dash of a dodgeball match, straight to where you look. A rocket that is after you and
## meets you on the way, or your trail a moment later, flies off to where you look by then, as
## if you had hit it with a light swing.

## Others see a dash a moment late, and nobody should see the trail go out before it has faded.
const LATE := 0.15

@export_range(2.0, 30.0, 0.5, "suffix:m") var distance := 12.0
@export_range(0.05, 1.0, 0.01, "suffix:s") var seconds := 0.24
@export_range(0.0, 3.0, 0.05, "suffix:s") var stays := 0.25
@export_range(0.5, 5.0, 0.1, "suffix:m") var reach := 1.5


func _init() -> void:
	title = "Slipstream"
	role = "A dash to where you look. A rocket that meets your trail flies back"
	color = Color("b6ff4a")
	sound = preload("res://audio/slipstream.wav")
	volume_db = -10.0
	rush = 5.0
	moves_you = true
	sends_back = true
	mode = MatchRules.Mode.DODGEBALL
	cooldown = 8.0


func help() -> Dictionary:
	return super().merged({
		distance = "How far it takes you, unless a wall is in the way",
		seconds = "How long that takes",
		stays = "Your trail stays this long after that",
		reach = "How close to your trail a rocket has to come",
	})


func facts() -> String:
	return "%s m to where you look, and rockets fly back off your trail" % Words.number(distance)


## A cut through the air, and a ball that comes off it.
func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_colored_polygon([Vector2(1.5, 22.5), Vector2(11.0, 11.6), Vector2(22.5, 1.5), Vector2(14.0, 14.4)], ink)
	on.draw_circle(Vector2(6.0, 6.4), 3.4, ink, true, -1.0, true)


func aim(who: Fighter, way: Vector3) -> AbilityUse:
	return AbilityUse.new(who.middle(), who.middle() + way.normalized() * distance)


func start(who: Fighter, use: AbilityUse) -> void:
	if who.decides_hits():
		who.surge(use.from.direction_to(use.to), distance, seconds)


func lasts() -> float:
	return seconds + stays + LATE


func show(who: Fighter, use: AbilityUse) -> Node:
	var trail := SlipTrail.new(who, use.from, self)
	who.get_parent().add_child(trail)
	return trail


func go_on(who: Fighter, use: AbilityUse, _move: MoveCommand, trigger: GunCommand, delta: float) -> bool:
	if use.landed or use.seconds > seconds + stays:
		return true
	var trail: SlipTrail = use.sight
	for shot: Projectile in Nearby.all(Projectile.GROUP, who):
		if shot.can_be_batted_by(who) and trail.meets(shot, delta):
			# Alone in an arena it would fly along the trail and be sent back again and again.
			use.landed = true
			BaseballBat.knock_back(who, shot, trigger.aim)
			break
	return true
