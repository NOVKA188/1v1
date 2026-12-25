class_name RaisedWall
extends ArenaBlock
## The wall that somebody raised with an ability. It is a block like any other as long as it
## stands, in every game. The one of whoever raised it decides when it breaks.

const GROUP := &"raised_walls"
const THICK := 0.5
## It goes this far into the floor, which may be a slope.
const FOOT := 0.6
const RISES_IN := 0.15
## There is this much air between it and those it pushes aside.
const AIR := 0.02
## So much of its colour is left right before it breaks.
const WORN := 0.35
const BREAKS := preload("res://audio/wall_breaks.wav")
const SINKS := preload("res://audio/wall_down.wav")

var _who: Fighter
var _use: AbilityUse
var _strength := 0.0
var _left := 0.0


func _init(who: Fighter, use: AbilityUse, wide_and_high: Vector2, how_strong: float) -> void:
	_who = who
	_use = use
	_strength = how_strong
	_left = how_strong
	role = Role.TEAM
	team_color = who.color()
	size = Vector3(wide_and_high.x, wide_and_high.y + FOOT, THICK)
	transform = Transform3D(Basis.looking_at(use.to - use.from), use.from + Vector3.DOWN * FOOT)
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(GROUP)


func _ready() -> void:
	super()
	if _use.seconds > RISES_IN:
		return
	var tween := create_tween()
	tween.tween_method(_rise, 0.05, 1.0, RISES_IN)
	_make_room()


func _rise(share: float) -> void:
	_mesh.scale.y = share
	_mesh.position.y = size.y * share * 0.5


## Whoever stands on the spot goes up with it, and whoever is only close goes aside. Every
## game does that with those it moves.
func _make_room() -> void:
	var half := size * 0.5
	for who: Fighter in Nearby.all(Fighter.GROUP, self):
		var at := to_local(who.position)
		var beside := Vector2(absf(at.x) - half.x, absf(at.z) - half.z)
		if who.down or not who.decides_hits() or at.y > size.y or at.y < -PlayerMover.LOW_HEIGHT\
				or maxf(beside.x, beside.y) > PlayerMover.RADIUS:
			continue
		var top := Vector3(at.x, size.y + AIR, at.z)
		var aside := Vector3(at.x, at.y, (half.z + PlayerMover.RADIUS + AIR) * (1.0 if at.z >= 0.0 else -1.0))
		var other_side := Vector3(at.x, at.y, -aside.z)
		var places: Array[Vector3] = [aside, top, other_side]
		if beside.y < 0.0:
			places = [top, aside, other_side]
		for place in places:
			if who.fits_at(to_global(place)):
				who.put_at(to_global(place))
				break


## Every game counts what it has taken, to show it. Only one of them breaks it.
func take(amount: float) -> void:
	_left -= amount
	_mesh.material_override.set_shader_parameter(&"color",
			team_color.lerp(Color.WHITE, (1.0 - WORN) * clampf(1.0 - _left / _strength, 0.0, 1.0)))
	if _left <= 0.0 and _who.decides_hits():
		_who.stop_using(_use, global_position, true)


## Something went off there, which hurts it as much as anybody else.
static func take_blast(near: Node3D, at: Vector3, gun: Launcher) -> void:
	for wall: RaisedWall in Nearby.all(GROUP, near):
		var far := wall.nearest_point(at).distance_to(at)
		if far < Projectile.OFF_WALL * 2.0:
			wall.take(gun.damage)
		elif far < gun.blast_radius:
			wall.take(gun.blast_damage * (1.0 - far / gun.blast_radius))


func nearest_point(to: Vector3) -> Vector3:
	var half := size * 0.5
	var from_middle := to_local(to) - Vector3.UP * half.y
	return to_global(from_middle.clamp(-half, half) + Vector3.UP * half.y)


## What can be seen and heard when it is gone.
func fall(is_broken: bool) -> void:
	var high := size.y - FOOT
	var pieces := ceili(size.x)
	for i in pieces:
		var x := (i + 0.5) / pieces * size.x - size.x * 0.5
		for y: float in [0.3, 0.7]:
			var at := to_global(Vector3(x, FOOT + high * y, 0.0))
			var way := Vector3(randf_range(-1.0, 1.0), 0.4, randf_range(-1.0, 1.0)) if is_broken else Vector3.DOWN
			Effects.chips(_who, at, way, team_color, 12 if is_broken else 5, 7.0 if is_broken else 3.0, 3.0)
	Effects.sound(_who, to_global(Vector3.UP * size.y * 0.5), BREAKS if is_broken else SINKS, -4.0 if is_broken else -10.0)
