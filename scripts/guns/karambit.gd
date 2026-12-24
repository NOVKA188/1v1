class_name Karambit
extends Gun
## A curved blade with a ring for the finger. Everybody always carries it on top of
## their guns. It is handled like a gun that never has to be loaded: the left mouse
## button slashes, and the right one strikes hard, but only after a moment. In the back
## that kills, whoever it is.

## It meets whoever is within this many degrees of where you aim.
const SLASH_WIDTH := 50.0
const STRIKE_WIDTH := 35.0
## From within this many degrees of straight behind them, they cannot see it coming.
const BEHIND := 65.0
## More health than anybody can have.
const DEADLY := 10000.0

@export_range(1.0, 150.0, 1.0) var heavy_damage := 65.0
@export_range(0.0, 1.0, 0.05, "suffix:s") var heavy_delay := 0.2
@export_range(0.1, 3.0, 0.05, "suffix:s") var heavy_pause := 0.9
@export_range(1.0, 5.0, 0.1, "suffix:×") var behind_bonus := 2.0
@export_range(0.5, 8.0, 0.1, "suffix:m") var reach := 2.4
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var push := 2.0


func _init() -> void:
	title = "Karambit"
	role = "Within arm's reach. Quick slashes, and a heavy strike that always kills from behind."
	color = Color("ff6bb0")
	model = preload("res://scenes/guns/karambit.tscn")
	sound = preload("res://audio/slash.wav")
	volume_db = -9.0
	heft = 0.12
	best_from = 0.0
	best_to = 2.2
	damage = 30.0
	fire_rate = 2.5


## It holds no shots, so these say nothing about it.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"zoom", &"shots", &"reload_time", &"spread", &"zoom_spread", &"recoil", &"kickback"]:
		property.usage = PROPERTY_USAGE_NONE


func shoot(shooter: Fighter, eyes: Vector3, aim: Vector3, _number: int) -> void:
	var is_heavy := shooter.guns.is_heavy
	var found := _meet(shooter, eyes, aim, STRIKE_WIDTH if is_heavy else SLASH_WIDTH)
	shooter.shot_landed.emit(self, found)
	if found.target == null or not shooter.decides_hits():
		return
	var hit := Hit.new()
	hit.amount = heavy_damage if is_heavy else damage
	if _is_behind(shooter, found.target):
		hit.amount = DEADLY if is_heavy else damage * behind_bonus
		hit.is_special = hit.amount > damage
	hit.push = aim * push
	hit.shooter = shooter
	hit.gun = self
	hit.from = eyes
	found.target.take(hit)


## Whoever is nearest and close enough, not too far aside and not behind a wall.
## Otherwise the wall ahead, if it is within reach.
func _meet(shooter: Fighter, eyes: Vector3, aim: Vector3, width: float) -> Trace:
	var found := Trace.line(shooter, eyes, eyes + aim * reach, shooter, 0.0, false)
	var nearest := reach
	for fighter: Fighter in shooter.get_tree().get_nodes_in_group(Fighter.GROUP):
		var at := fighter.nearest_point(eyes)
		var away := eyes.distance_to(at)
		if fighter == shooter or fighter.down or away > nearest or not _is_ahead(fighter, eyes, aim, width):
			continue
		if Trace.is_clear(shooter, eyes, at) or Trace.is_clear(shooter, eyes, fighter.middle()):
			nearest = away
			found = Trace.new()
			found.target = fighter
			found.point = at
			found.distance = away
	return found


func _is_ahead(fighter: Fighter, eyes: Vector3, aim: Vector3, width: float) -> bool:
	for spot: Vector3 in [fighter.nearest_point(eyes), fighter.middle(), fighter.eyes()]:
		if aim.angle_to(spot - eyes) < deg_to_rad(width):
			return true
	return false


func _is_behind(shooter: Fighter, target: Fighter) -> bool:
	var way := target.position - shooter.position
	way.y = 0.0
	return Vector3.FORWARD.rotated(Vector3.UP, target.yaw).angle_to(way) < deg_to_rad(BEHIND)
