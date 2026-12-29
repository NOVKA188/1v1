@abstract
class_name Blade
extends Gun
## A weapon for whoever is within arm's reach. Everybody always carries one of them on top
## of their guns. It is handled like a gun that never has to be loaded: the left mouse
## button slashes or stabs, and the right one strikes hard, but only after a moment. In
## the back that kills, whoever it is.

## From within this many degrees of straight behind them, they cannot see it coming.
const BEHIND := 65.0
## More health than anybody can have.
const DEADLY := 10000.0

@export_range(1.0, 150.0, 1.0) var heavy_damage := 65.0
@export_range(0.0, 1.0, 0.05, "suffix:s") var heavy_delay := 0.2
@export_range(0.1, 3.0, 0.05, "suffix:s") var heavy_pause := 0.9
@export_range(1.0, 5.0, 0.1, "suffix:×") var behind_bonus := 2.0
@export_range(0.5, 8.0, 0.1, "suffix:m") var reach := 2.4
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var push := 2.0

## It meets whoever is within this many degrees of where you aim.
var width := 50.0
var heavy_width := 35.0
## What you hear when it comes out, while and when it strikes hard, and when it is shown off.
var draw_sound: AudioStream
var ready_sound: AudioStream
var heavy_sound: AudioStream
var trick_sound: AudioStream


## It holds no shots, so these say nothing about it.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"zoom", &"shots", &"reload_time", &"spread", &"zoom_spread", &"recoil", &"kickback",
			&"pace_alone", &"might_alone"]:
		property.usage = PROPERTY_USAGE_NONE


func shoot(shooter: Fighter, eyes: Vector3, aim: Vector3, _number: int) -> void:
	var is_heavy := shooter.guns.is_heavy
	var found := _meet(shooter, eyes, aim, heavy_width if is_heavy else width)
	shooter.shot_landed.emit(self, found)
	DepthLamp.take_shot(shooter, eyes, found.point)
	if found.block is RaisedWall:
		found.block.take(heavy_damage if is_heavy else damage)
	if found.target == null or not shooter.decides_hits():
		return
	var hit := Hit.new()
	hit.amount = heavy_damage if is_heavy else damage
	if _is_behind(shooter, found.target):
		hit.amount = DEADLY if is_heavy else damage * behind_bonus
		hit.is_special = hit.amount > damage
	hit.push = throw(shooter, found.target, aim)
	hit.shooter = shooter
	hit.gun = self
	hit.from = eyes
	found.target.take(hit)


## Which way it pushes somebody, and how hard.
func throw(_shooter: Fighter, _target: Target, aim: Vector3) -> Vector3:
	return aim * push


## Whoever is nearest and close enough, not too far aside and not behind a wall.
## Otherwise the wall ahead, if it is within reach.
func _meet(shooter: Fighter, eyes: Vector3, aim: Vector3, how_wide: float) -> Trace:
	var found := Trace.line(shooter, eyes, eyes + aim * reach, shooter, 0.0, false)
	var nearest := reach
	for each: Target in Nearby.all(Target.TARGETS, shooter):
		if each == shooter or each.down or each.is_friend_of(shooter):
			continue
		var at := each.nearest_point(eyes)
		var away := eyes.distance_to(at)
		if away > nearest or not _is_ahead(each, eyes, aim, how_wide):
			continue
		if Trace.is_clear(shooter, eyes, at) or Trace.is_clear(shooter, eyes, each.middle()):
			nearest = away
			found = Trace.new()
			found.target = each
			found.point = at
			found.distance = away
	return found


func _is_ahead(who: Target, eyes: Vector3, aim: Vector3, how_wide: float) -> bool:
	for spot: Vector3 in [who.nearest_point(eyes), who.middle(), who.eyes()]:
		if aim.angle_to(spot - eyes) < deg_to_rad(how_wide):
			return true
	return false


func _is_behind(shooter: Fighter, target: Target) -> bool:
	var way := target.position - shooter.position
	way.y = 0.0
	return Vector3.FORWARD.rotated(Vector3.UP, target.yaw).angle_to(way) < deg_to_rad(BEHIND)
