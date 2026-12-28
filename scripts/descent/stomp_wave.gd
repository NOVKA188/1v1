class_name StompWave
extends GhostLight
## Runs over the floor from where the Giant has stomped. Whoever is in the air while it passes is
## fine. Every game has its own, and only looks after its own fighters.

const PACE := 13.0
const FURTHEST := 30.0
## Whoever has their feet higher than this is over it, in metres.
const HIGH := 0.45
const THICK := 0.4
const LOOKS_HIGH := 0.9

var _from: Giant
var _at := Vector3.ZERO
var _radius := 1.5
var _got: Array[Fighter] = []


func _init(who: Giant, at: Vector3) -> void:
	super()
	_from = who
	_at = at


func _physics_process(delta: float) -> void:
	_radius += PACE * delta
	if _radius > FURTHEST or not is_instance_valid(_from):
		queue_free()
		return
	spread(_at, _radius, LOOKS_HIGH, 1.0 - _radius / FURTHEST * 0.6)
	for who in _from.lair.own:
		var way := who.position - _at
		var away := Vector2(way.x, way.z).length()
		if who not in _got and absf(away - _radius) < THICK and who.position.y - _at.y < HIGH:
			_got.append(who)
			_from.stomp_on(who, way)
