@abstract
class_name RayGun
extends Gun
## A gun whose shots arrive the moment you fire.

const REACH := 200.0

@export_range(1.0, 10.0, 0.1, "suffix:×") var head_bonus := 1.0
@export_range(1, 24, 1) var pellets := 1
@export_range(5.0, 200.0, 1.0, "suffix:m") var full_range := 200.0
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var push := 0.0


func shoot(shooter: Fighter, eyes: Vector3, aim: Vector3, number: int) -> void:
	# A blast of pellets counts as one hit, or it would sound like many.
	var hits := {}
	for way in _ways(shooter, aim, number):
		var found := Trace.line(shooter, eyes, eyes + way * REACH, shooter)
		shooter.shot_landed.emit(self, found)
		if found.block is RaisedWall:
			found.block.take(damage_at(found.distance))
		if found.target == null or not shooter.decides_hits():
			continue
		var hit: Hit = hits.get_or_add(found.target, Hit.new())
		hit.amount += damage_at(found.distance) * (head_bonus if found.head else 1.0) * might(shooter)
		hit.push += way * push
		hit.is_special = hit.is_special or (found.head and head_bonus > 1.0)
		hit.is_unscoped = has_scope and shooter.zoomed < SCOPED

	for target: Fighter in hits:
		var hit: Hit = hits[target]
		hit.shooter = shooter
		hit.gun = self
		hit.from = eyes
		target.take(hit)


## Where the pellets of a shot go, or its only one.
func _ways(shooter: Fighter, aim: Vector3, number: int) -> Array[Vector3]:
	var degrees := spread_at(shooter.zoomed)
	if pellets == 1:
		return [_strayed(aim, number, SPREAD_STEPS, degrees)]
	var ways: Array[Vector3] = []
	for i in pellets:
		ways.append(_strayed(aim, i, pellets, degrees))
	return ways


func damage_at(distance: float) -> float:
	return damage * minf(full_range / maxf(distance, 0.01), 1.0)
