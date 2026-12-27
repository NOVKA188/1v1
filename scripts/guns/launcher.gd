@abstract
class_name Launcher
extends Gun
## A gun whose shots take time to arrive and burst when they do.

@export_range(5.0, 100.0, 1.0, "suffix:m/s") var flight_speed := 35.0
@export_range(0.0, 50.0, 1.0, "suffix:m/s²") var drop := 0.0
@export_range(0.0, 4.0, 0.1, "suffix:s") var fuse := 0.0
@export_range(0.0, 150.0, 1.0) var blast_damage := 50.0
@export_range(0.0, 8.0, 0.1, "suffix:m") var blast_radius := 3.0
@export_range(0.0, 25.0, 0.5, "suffix:m/s") var blast_push := 10.0

## Thrown a little above where you aim, in degrees.
var lift := 0.0
## How the shot looks on its way.
var shot_model: PackedScene


func shoot(shooter: Fighter, eyes: Vector3, aim: Vector3, number: int) -> void:
	var way := lifted(_strayed(aim, number, SPREAD_STEPS, spread_at(shooter.zoomed)))
	var shot := Projectile.new(self, shooter, way * flight_speed, number)
	shot.bounces = shooter.perks.bounces
	shooter.get_parent().add_child(shot)
	shot.place(eyes, shooter.muzzle())


## The way it is thrown if you aim like this.
func lifted(aim: Vector3) -> Vector3:
	var side := aim.cross(Vector3.UP).normalized()
	return aim if side == Vector3.ZERO else aim.rotated(side, deg_to_rad(lift))


## Goes off at a point: hurts and throws everybody near it who is not behind a
## wall. Whoever was hit directly takes the full damage instead.
func burst(at: Vector3, shooter: Fighter, struck: Fighter = null, shot: Projectile = null) -> void:
	if not shooter.decides_hits():
		return
	for fighter: Fighter in Nearby.all(Fighter.GROUP, shooter):
		if fighter.down:
			continue
		var share := 1.0 - fighter.distance_to(at) / maxf(blast_radius, 0.01)
		if fighter == struck:
			share = 1.0
		elif share <= 0.0 or not _reaches(fighter, at):
			continue
		var hit := Hit.new()
		hit.amount = damage if fighter == struck else blast_damage * share
		if fighter != shooter:
			hit.amount *= might(shooter) * (shot.force if shot else 1.0)
			hit.is_special = shot != null and shot.is_turned
		hit.push = (fighter.middle() - at).normalized() * blast_push * share
		hit.shooter = shooter
		hit.gun = self
		hit.from = at
		fighter.take(hit)


## Low cover shields your legs but not your head, so both count.
func _reaches(fighter: Fighter, at: Vector3) -> bool:
	for spot: Vector3 in [fighter.middle(), fighter.nearest_point(at), fighter.eyes()]:
		if Trace.is_clear(fighter, at, spot):
			return true
	return false
