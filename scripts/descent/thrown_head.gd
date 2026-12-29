class_name ThrownHead
extends Node3D
## The shining head of a Thrower on its way. It bursts on whatever it meets. Somebody with a bat
## can send it back, and from then on it is after monsters.
##
## Every game lets its own copy fly, because it never does anything by chance, and only looks
## whether it meets one of its own fighters. Once it was sent back, the game of whoever did that
## looks whether it meets a monster. Either way, all others have to hear of it.

## It burst on somebody: on this fighter, or on whoever they sent it to.
signal met(who: Fighter, at: Vector3)

const GROUP := &"thrown_heads"
const DROP := 13.0
const SIZE := 0.2
## So close it has to come to somebody's body, in metres.
const CLOSE := 0.3
const BLAST := 2.3
## Whoever it does not meet itself still gets this share of it right next to the blast.
const NEARBY := 0.8
const PUSH := 9.0
const LONGEST := 4.0
## What it does to monsters, and how fast it flies if somebody sends it back.
const REVENGE := 90.0
const SENT_BACK := 26.0

## All of them share it. If each one brought its own, Godot would forget how to draw it whenever
## none is left.
static var _skin: StandardMaterial3D

var number := 0
var velocity := Vector3.ZERO
var harm := 1.0
## Whoever sent it back.
var turned_by: Fighter

var _age := 0.0


func _init(id: int, start: Vector3, how_fast: Vector3, how_hard: float) -> void:
	number = id
	position = start
	velocity = how_fast
	harm = how_hard


func _ready() -> void:
	add_to_group(GROUP)
	add_child(new_look())
	var light := OmniLight3D.new()
	light.light_color = MonsterKind.LIGHTS[MonsterKind.THROWER]
	light.light_specular = 0.0
	light.omni_range = 7.0
	light.light_energy = 1.6
	add_child(light)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = preload("res://audio/head_flies.wav")
	sound.volume_db = -2.0
	add_child(sound)
	sound.play()
	reset_physics_interpolation()


## Everybody sees it come, no matter how thick the fog is.
static func new_look() -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.mesh = SphereMesh.new()
	look.mesh.radius = SIZE
	look.mesh.height = SIZE * 2.0
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_skin.albedo_color = MonsterKind.LIGHTS[MonsterKind.THROWER]
		_skin.disable_fog = true
	look.material_override = _skin
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return look


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= DROP * delta
	var next := position + velocity * delta
	var found := Trace.line(self, position, next, turned_by, SIZE, turned_by != null and turned_by.decides_hits())
	if turned_by == null:
		for who: Fighter in Nearby.all(Fighter.GROUP, self):
			if not who.down and who.decides_hits() and who.distance_to(next) < CLOSE:
				met.emit(who, next)
				burst(next, who)
				return
	if found.target:
		met.emit(turned_by, found.point)
	if found.target or found.normal != Vector3.ZERO or _age > LONGEST:
		burst(found.point + found.normal * 0.05, found.target)
		return
	position = next


## Somebody with a bat meets it.
func turn(by: Fighter, from: Vector3, way: Vector3) -> void:
	turned_by = by
	position = from
	velocity = way * SENT_BACK + Vector3.UP * 1.5
	_age = 0.0
	reset_physics_interpolation()


## Everybody near it gets some of it, unless there is a wall in between.
func burst(at: Vector3, struck: Target = null) -> void:
	Effects.blast(self, at, BLAST, MonsterKind.LIGHTS[MonsterKind.THROWER])
	Effects.sound(self, at, preload("res://audio/head_bursts.wav"), 1.0, randf_range(0.92, 1.08))
	DepthLamp.take_blast(self, at, BLAST)
	for who: Target in Nearby.all(Target.TARGETS, self):
		if who.down or (who is Fighter) != (turned_by == null):
			continue
		var share := NEARBY * (1.0 - who.distance_to(at) / BLAST)
		if who == struck:
			share = 1.0
		elif share <= 0.0 or not Trace.is_clear(self, at, who.middle()):
			continue
		if who is Fighter and who.decides_hits():
			who.take(_hit_on(who, at, MonsterKind.DAMAGE[MonsterKind.THROWER] * harm * share, share))
		elif who is Monster and turned_by.decides_hits():
			who.take(_hit_on(turned_by, at, REVENGE * share, share))
	queue_free()


func _hit_on(shooter: Fighter, at: Vector3, amount: float, share: float) -> Hit:
	var hit := Hit.new()
	hit.shooter = shooter
	hit.from = at
	hit.amount = amount
	hit.push = (velocity.normalized() + Vector3.UP * 0.4) * PUSH * share
	if turned_by == null:
		hit.monster = MonsterKind.THROWER
	else:
		hit.is_special = true
		hit.gun = shooter.gun()
	return hit
