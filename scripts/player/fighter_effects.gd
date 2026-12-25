extends Node
## What can be seen of a fighter's shots, dashes, heavy landings and end: lines, marks,
## dust and sparks.

const CUT := preload("res://audio/cut.wav")
const SCRAPE := preload("res://audio/scrape.wav")
const RAIL_HIT := preload("res://audio/rail_hit.wav")
const SHOTGUN_HIT := preload("res://audio/shotgun_hit.wav")
## How wide the line of a shot is, and how long it can be seen.
const THIN := 0.018
const THIN_SECONDS := 0.08
## The same for heavy guns. They also light up what is around.
const HEAVY := 1.0
const THICK := 0.034
const THICK_SECONDS := 0.12
## A hole that the pellets of one blast leave in a wall is at least and at most this wide.
const HOLE := Vector2(0.3, 1.5)
## So heavy is a blast that has everything. A lighter one throws up less.
const FULL_BLAST := 1.5

## A dash leaves lines behind that start here from the feet, one piece every so many ticks.
const TRAILS := [Vector3(0, 0.35, 0), Vector3(0, 0.95, 0), Vector3(0, 1.5, 0)]
const TRAIL_TICKS := 5
## One straight down is over sooner. Its lines go all around the body.
const DROP_TRAILS := [Vector3(0.36, 1.2, 0), Vector3(-0.36, 1.2, 0), Vector3(0, 1.2, 0.36), Vector3(0, 1.2, -0.36)]
const DROP_TICKS := 2
const TRAIL_SECONDS := 0.35
## Seconds after the start of a dash in which they may still be on the way.
const DASHING := 0.3
## Slower than this, in m/s, the dash is over.
const DASH_SPEED := 18.0

## The hardest landings send a ring this far over the floor, in metres.
const DUST := 2.6
## A friend's landing is heard of while they still show up to this high above the floor.
const FLOOR_REACH := 6.0

## Whoever is stabbed is not further away than this.
const SIGHT := 5.0

## They are your own, and you look out of this fighter's eyes.
@export var own := false

## Where the pellets of a blast went, or several bullets of a revolver, until all of them
## have landed.
var _pellets: Array[Trace] = []

var _dash_left := 0.0
var _trail_from := Vector3.ZERO
var _ticks := 0
var _trails := TRAILS
var _trail_ticks := TRAIL_TICKS

@onready var _fighter: Fighter = get_parent()
@onready var _body: PlayerBody = $"../Body"


func _ready() -> void:
	_fighter.shot_landed.connect(_on_shot_landed)
	_fighter.fired.connect(_on_fired)
	_fighter.died.connect(_on_died)
	_fighter.happened.connect(_on_happened)
	_fighter.spawned.connect(func() -> void: _dash_left = 0.0)
	_fighter.passed_gate.connect(func(_turn: float) -> void: _trail_from = _fighter.position)


## A friend's moves are heard of a moment before they show, so this goes by how far
## the fighter really got.
func _physics_process(delta: float) -> void:
	if _dash_left <= 0.0:
		return
	_dash_left -= delta
	_ticks += 1
	if _ticks % _trail_ticks:
		return
	var at := _fighter.position
	# Whoever looks through their own eyes would only have the lines in the way.
	if at.distance_to(_trail_from) > DASH_SPEED * _trail_ticks * delta and not _body.shadow_only:
		for start: Vector3 in _trails:
			Effects.streak(_fighter, _trail_from + start, at + start, _fighter.color().lightened(0.35), 0.05, TRAIL_SECONDS)
	_trail_from = at


func _on_happened(event: PlayerMover.Event, amount: float) -> void:
	match event:
		PlayerMover.Event.DASH, PlayerMover.Event.DIVE, PlayerMover.Event.LAUNCH:
			var goes_down := event == PlayerMover.Event.DIVE
			_trails = DROP_TRAILS if goes_down else TRAILS
			_trail_ticks = DROP_TICKS if goes_down else TRAIL_TICKS
			_dash_left = DASHING
			_trail_from = _fighter.position
			_ticks = 0
		PlayerMover.Event.LAND:
			if amount >= Fighter.HEAVY_LANDING:
				_raise_dust(amount)


func _raise_dust(impact: float) -> void:
	var at := _fighter.position
	var below := Trace.line(_fighter, at + Vector3.UP, at + Vector3.DOWN * FLOOR_REACH, _fighter, 0.0, false)
	if below.normal == Vector3.ZERO:
		return
	var color := Color.WHITE
	if below.block is ArenaBlock:
		color = below.block.color()
	var strength := clampf(inverse_lerp(Fighter.HEAVY_LANDING, Fighter.HARDEST_LANDING, impact), 0.0, 1.0)
	Effects.ring(_fighter, below.point, below.normal, _fighter.color().lightened(0.35), DUST * lerpf(0.6, 1.0, strength), 0.45)
	Effects.chips(_fighter, below.point + below.normal * 0.1, below.normal, color.darkened(0.3), 16, 6.0)


func _on_fired(gun: Gun) -> void:
	var heft := gun.heft_of(_fighter.guns.burst)
	if not gun is RayGun or heft < HEAVY and _pellets.is_empty():
		return
	var at := _fighter.muzzle()
	var way := _fighter.look()
	Effects.glow(_fighter, at, gun.color.lerp(Color.WHITE, 0.4), 2.2 * heft, 7.0, 0.12)
	if gun is RailGun or _pellets:
		Effects.ring(_fighter, at, way, gun.color.lerp(Color.WHITE, 0.4), 0.38, 0.14)
	if _pellets:
		var strength := heft / FULL_BLAST
		Effects.sparks(_fighter, at, way, gun.color, ceili(26 * strength), 22.0, 24.0, 0.22)
		_show_blast(gun, strength)
	else:
		Effects.sparks(_fighter, at, way, gun.color, 12, 17.0, 14.0, 0.18)


## Not in your own face, though. You should see who got you.
func _on_died(hit: Hit) -> void:
	if hit.place == DeadlyPlace.Kind.LAVA:
		Effects.splash(_fighter, _fighter.position, DeadlyPlace.LAVA_LIGHT)
		return
	if hit.place == DeadlyPlace.Kind.VOID:
		Effects.swallow(_fighter, _fighter.position, DeadlyPlace.CLOUD)
		return
	var at := _fighter.middle()
	var way := (at - hit.from).normalized()
	if own:
		Effects.leftovers(_fighter, at, way, _fighter.color(), Remains.force_of(hit))
	elif hit.gun is ButterflyKnife:
		var line := _fighter.spine()
		var look := hit.shooter.look()
		var inside := Geometry3D.get_closest_points_between_segments(line[0], line[1], hit.from, hit.from + look * SIGHT)[0]
		Effects.prick(_fighter, inside - look * PlayerMover.RADIUS, look, _fighter.color(), hit.gun.color)
	elif not hit.cuts_in_two():
		Effects.burst(_fighter, at, way, _fighter.color(), Remains.force_of(hit))


func _on_shot_landed(gun: Gun, where: Trace) -> void:
	if gun is Blade:
		_on_cut(where)
		return
	if gun is RailGun:
		_on_rail(gun, where)
		return
	var bullets := _fighter.guns.burst
	var is_heavy := gun.heft_of(bullets) >= HEAVY
	Effects.streak(_fighter, _fighter.muzzle(), where.point, gun.color,
			THICK if is_heavy else THIN, THICK_SECONDS if is_heavy else THIN_SECONDS)
	if gun.pellets > 1 or bullets > 1:
		_pellets.append(where)
		if where.normal != Vector3.ZERO and where.target == null:
			Effects.mark(_fighter, where.point, where.normal, _color_at(where).darkened(0.45), 1.5)
		return
	var count := 9 if is_heavy else 5
	var speed := 7.5 if is_heavy else 5.0
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, count, speed)
	elif where.normal != Vector3.ZERO:
		var color := _color_at(where)
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), count, speed, 1.35 if is_heavy else 1.0)
		Effects.mark(_fighter, where.point, where.normal, color.darkened(0.45), 1.3 if is_heavy else 1.0)
	else:
		return
	if is_heavy:
		Effects.sparks(_fighter, where.point, _way_out(where), gun.color, 8, 10.0, 55.0, 0.25)


## A whole blast lands at once. It tears at everybody who is in its way, and where the rest
## of it meets a wall, dust and crumbs fly.
func _show_blast(gun: Gun, strength: float) -> void:
	var groups := {}
	for where in _pellets:
		if where.target or where.normal != Vector3.ZERO:
			var what: Variant = where.target if where.target else where.normal.snappedf(0.1)
			groups.get_or_add(what, []).append(where)
	for group: Array in groups.values():
		var share: float = strength * group.size() / _pellets.size()
		var first: Trace = group[0]
		var out := _way_out(first)
		var at := Vector3.ZERO
		for where: Trace in group:
			at += where.point / group.size()
		if first.target:
			# Whoever it blew to pieces already has a flash and a ring of their own.
			if not first.target.down:
				Effects.ball(_fighter, at, Color.WHITE, 0.15, 0.2 + 0.45 * share, 1.0, 0.08)
				Effects.ring(_fighter, at, out, gun.color.lerp(Color.WHITE, 0.5), 0.4 + 1.1 * share, 0.22)
			Effects.sparks(_fighter, at, out, gun.color, ceili(18 * share), 12.0, 60.0, 0.3)
			Effects.chips(_fighter, at, -out + Vector3.UP * 0.3, first.target.color(), ceili(30 * share), 5.0 + 8.0 * share, 2.2)
			continue
		var wide := 0.0
		for where: Trace in group:
			wide = maxf(wide, where.point.distance_to(at))
		wide = clampf(wide, HOLE.x, HOLE.y)
		var color := _color_at(first).lightened(0.25)
		Effects.ring(_fighter, at + out * 0.05, out, color.lightened(0.4), wide * 1.2 + 0.3 * share, 0.2)
		Effects.chips(_fighter, at + out * 0.05, out, color, ceili(36 * share), 5.0 + 7.0 * share, 2.6)
		if share > 0.25:
			Effects.sound(_fighter, at, SHOTGUN_HIT, -9.0 + linear_to_db(strength))
	_pellets.clear()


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


## A blade leaves a scratch in a wall.
func _on_cut(where: Trace) -> void:
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, 8)
		Effects.sound(_fighter, where.point, CUT, -7.0)
	elif where.normal != Vector3.ZERO:
		var color := _color_at(where)
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), 4)
		Effects.scratch(_fighter, where.point, where.normal, color.darkened(0.45))
		Effects.sound(_fighter, where.point, SCRAPE, -13.0)
