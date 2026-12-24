extends Node
## What can be seen of a fighter's shots, dashes and end: lines, marks and sparks.

const CUT := preload("res://audio/cut.wav")
const SCRAPE := preload("res://audio/scrape.wav")
const RAIL_HIT := preload("res://audio/rail_hit.wav")
## How wide the line of a shot is, and how long it can be seen.
const THIN := 0.018
const THIN_SECONDS := 0.08
## The same for guns at least as heavy as a shotgun. They also light up what is around.
const HEAVY := 1.0
const THICK := 0.034
const THICK_SECONDS := 0.12

## A dash leaves lines behind at these heights, one piece every so many ticks.
const TRAILS := [0.35, 0.95, 1.5]
const TRAIL_TICKS := 5
const TRAIL_SECONDS := 0.35
## Seconds after the start of a dash in which they may still be on the way.
const DASHING := 0.3
## Slower than this, in m/s, the dash is over.
const DASH_SPEED := 18.0

## They are your own, and you look out of this fighter's eyes.
@export var own := false

var _dash_left := 0.0
var _trail_from := Vector3.ZERO
var _ticks := 0

@onready var _fighter: Fighter = get_parent()


func _ready() -> void:
	_fighter.shot_landed.connect(_on_shot_landed)
	_fighter.fired.connect(_on_fired)
	_fighter.died.connect(_on_died)
	_fighter.happened.connect(_on_happened)
	_fighter.spawned.connect(func() -> void: _dash_left = 0.0)


## A friend's moves are heard of a moment before they show, so this goes by how far
## the fighter really got.
func _physics_process(delta: float) -> void:
	if _dash_left <= 0.0:
		return
	_dash_left -= delta
	_ticks += 1
	if _ticks % TRAIL_TICKS:
		return
	var at := _fighter.position
	if at.distance_to(_trail_from) > DASH_SPEED * TRAIL_TICKS * delta:
		for height: float in TRAILS:
			var up := Vector3.UP * height
			Effects.streak(_fighter, _trail_from + up, at + up, _fighter.color().lightened(0.35), 0.05, TRAIL_SECONDS)
	_trail_from = at


func _on_happened(event: PlayerMover.Event, _amount: float) -> void:
	if event == PlayerMover.Event.DASH:
		_dash_left = DASHING
		_trail_from = _fighter.position
		_ticks = 0


func _on_fired(gun: Gun) -> void:
	if not gun is RayGun or gun.heft < HEAVY:
		return
	var at := _fighter.muzzle()
	var way := Vector3.FORWARD.rotated(Vector3.RIGHT, _fighter.pitch).rotated(Vector3.UP, _fighter.yaw)
	Effects.glow(_fighter, at, gun.color.lerp(Color.WHITE, 0.4), 2.2 * gun.heft, 7.0, 0.12)
	Effects.sparks(_fighter, at, way, gun.color, 12, 17.0, 14.0, 0.18)
	if gun is RailGun:
		Effects.ring(_fighter, at, way, gun.color.lerp(Color.WHITE, 0.4), 0.38, 0.14)


## Not in your own face, though. You should see who got you.
func _on_died(hit: Hit) -> void:
	var at := _fighter.middle()
	var way := (at - hit.from).normalized()
	if own:
		Effects.leftovers(_fighter, at, way, _fighter.color(), Remains.force_of(hit))
	else:
		Effects.burst(_fighter, at, way, _fighter.color(), Remains.force_of(hit))


func _on_shot_landed(gun: Gun, where: Trace) -> void:
	if gun is Karambit:
		_on_cut(where)
		return
	if gun is RailGun:
		_on_rail(gun, where)
		return
	var is_heavy := gun.heft >= HEAVY
	Effects.streak(_fighter, _fighter.muzzle(), where.point, gun.color,
			THICK if is_heavy else THIN, THICK_SECONDS if is_heavy else THIN_SECONDS)
	var many: bool = gun.pellets > 1
	var count := 3 if many else 9 if is_heavy else 5
	var speed := 7.5 if is_heavy else 5.0
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, count, speed)
	elif where.normal != Vector3.ZERO:
		var color := _color_at(where)
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), count, speed, 1.35 if is_heavy else 1.0)
		Effects.mark(_fighter, where.point, where.normal, color.darkened(0.45), 1.3 if is_heavy else 1.0)
	else:
		return
	if is_heavy and not many:
		Effects.sparks(_fighter, where.point, _way_out(where), gun.color, 8, 10.0, 55.0, 0.25)


## The rail gun leaves its beam in the air, and something bursts wherever that ends.
func _on_rail(gun: Gun, where: Trace) -> void:
	Effects.beam(_fighter, _fighter.muzzle(), where.point, gun.color)
	if where.target == null and where.normal == Vector3.ZERO:
		return
	var at := where.point
	var out := _way_out(where)
	Effects.ball(_fighter, at, Color.WHITE, 0.3, 0.5, 1.0, 0.08)
	Effects.ball(_fighter, at, gun.color, 0.3, 0.95, 0.5, 0.2)
	Effects.ring(_fighter, at + out * 0.04, out, gun.color.lerp(Color.WHITE, 0.5), 1.5, 0.32)
	Effects.glow(_fighter, at + out * 0.3, gun.color, 6.0, 8.0, 0.25)
	Effects.sparks(_fighter, at, out, gun.color, 20, 13.0, 60.0, 0.5)
	Effects.sound(_fighter, at, RAIL_HIT, -7.0)
	if where.target:
		Effects.chips(_fighter, at, -out, where.target.color(), 14, 11.0, 1.8)
	else:
		var color := _color_at(where)
		Effects.chips(_fighter, at, out, color.lightened(0.25), 14, 9.0, 2.0)
		Effects.burn(_fighter, at, out, gun.color, color.darkened(0.55), 4.5)


## Out of the wall, or back to the shooter if it met somebody.
func _way_out(where: Trace) -> Vector3:
	return where.normal if where.normal != Vector3.ZERO else (_fighter.eyes() - where.point).normalized()


func _color_at(where: Trace) -> Color:
	return where.block.color() if where.block is ArenaBlock else Color.WHITE


## The karambit leaves a scratch in a wall.
func _on_cut(where: Trace) -> void:
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, 8)
		Effects.sound(_fighter, where.point, CUT, -7.0)
	elif where.normal != Vector3.ZERO:
		var color := _color_at(where)
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), 4)
		Effects.scratch(_fighter, where.point, where.normal, color.darkened(0.45))
		Effects.sound(_fighter, where.point, SCRAPE, -13.0)
