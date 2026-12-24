extends Node
## What others see of a fighter's shots, dashes and heavy landings: lines, marks and dust.

const CUT := preload("res://audio/cut.wav")
const SCRAPE := preload("res://audio/scrape.wav")
## A line this wide for a gun that fires one shot at a time.
const THICK := 0.07
const THIN := 0.018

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

var _dash_left := 0.0
var _trail_from := Vector3.ZERO
var _ticks := 0
var _trails := TRAILS
var _trail_ticks := TRAIL_TICKS

@onready var _fighter: Fighter = get_parent()
@onready var _body: PlayerBody = $"../Body"


func _ready() -> void:
	_fighter.shot_landed.connect(_on_shot_landed)
	_fighter.happened.connect(_on_happened)
	_fighter.spawned.connect(func() -> void: _dash_left = 0.0)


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
		PlayerMover.Event.DASH, PlayerMover.Event.DIVE:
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
	Effects.ring(_fighter, below.point, below.normal, DUST * lerpf(0.6, 1.0, strength), _fighter.color().lightened(0.35))
	Effects.chips(_fighter, below.point + below.normal * 0.1, below.normal, color.darkened(0.3), 16, 6.0)


func _on_shot_landed(gun: Gun, where: Trace) -> void:
	if gun is Karambit:
		_on_cut(where)
		return
	var heavy := gun is RailGun
	Effects.streak(_fighter, _fighter.muzzle(), where.point, gun.color,
			THICK if heavy else THIN, 0.45 if heavy else 0.08)
	var few: bool = gun.pellets > 1
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, 2 if few else 5)
	elif where.normal != Vector3.ZERO:
		var color := Color.WHITE
		if where.block is ArenaBlock:
			color = where.block.color()
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), 2 if few else 5)
		Effects.mark(_fighter, where.point, where.normal, color.darkened(0.45))


## The karambit leaves a scratch in a wall.
func _on_cut(where: Trace) -> void:
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, 8)
		Effects.sound(_fighter, where.point, CUT, -7.0)
	elif where.normal != Vector3.ZERO:
		var color := Color.WHITE
		if where.block is ArenaBlock:
			color = where.block.color()
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), 4)
		Effects.scratch(_fighter, where.point, where.normal, color.darkened(0.45))
		Effects.sound(_fighter, where.point, SCRAPE, -13.0)
