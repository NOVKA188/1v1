extends Control
## Tells you that you hit somebody, and that somebody hit you: a mark around the
## crosshair, the damage you just did, and arcs that point at whoever shot you.

const SPECIAL_COLOR := Color("ffc53d")
const KILL_COLOR := Color("ff5a45")
const HURT_COLOR := Color("ff5a45")

const MARK_SECONDS := 0.25
## Hits this close together add up to one number.
const CHAIN_SECONDS := 0.9
const HURT_SECONDS := 1.0
const HURT_RING := 96.0
## A hit that takes this much health draws the widest arc.
const WORST_HIT := 60.0

var _mark_left := 0.0
var _mark_color := Color.WHITE
var _damage := 0.0
var _chain_left := 0.0
## Hits on you: where each came from, how hard it was and the time it still shows.
var _wounds: Array[Dictionary] = []

@onready var _player: Player = owner.player
@onready var _total: Label = $Damage


func _ready() -> void:
	_player.landed_hit.connect(_on_landed_hit)
	_player.killed.connect(_on_killed)
	_player.was_hit.connect(_on_was_hit)
	_player.spawned.connect(_wounds.clear)


func _process(delta: float) -> void:
	_mark_left = maxf(_mark_left - delta, 0.0)
	_chain_left = maxf(_chain_left - delta, 0.0)
	if _chain_left == 0.0:
		_damage = 0.0
	_total.text = str(roundi(_damage)) if _damage > 0.0 else ""
	_total.modulate.a = minf(_chain_left / 0.25, 1.0)
	for wound in _wounds:
		wound.left -= delta
	_wounds = _wounds.filter(func(wound: Dictionary) -> bool: return wound.left > 0.0)
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	if _mark_left > 0.0:
		var share := _mark_left / MARK_SECONDS
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var from := middle + corner * lerpf(12.0, 7.0, share)
			var to := from + corner * 8.0
			draw_line(from, to, Color(0.08, 0.095, 0.14, 0.6 * share), 5.0, true)
			draw_line(from, to, Color(_mark_color, share), 2.5, true)

	for wound in _wounds:
		var way: Vector3 = (wound.from - _player.eyes()).rotated(Vector3.UP, -_player.yaw)
		var angle := atan2(way.x, -way.z) - PI * 0.5
		var half := lerpf(0.16, 0.5, wound.strength)
		var color := Color(HURT_COLOR, minf(wound.left / HURT_SECONDS * 1.4, 1.0) * 0.9)
		draw_arc(middle, HURT_RING, angle - half, angle + half, 24, color, 5.0, true)


func _on_landed_hit(target: Fighter, hit: Hit) -> void:
	_damage += hit.amount
	_mark(SPECIAL_COLOR if hit.is_special else Color.WHITE)
	# The sound of a kill comes instead.
	if target.health > 0.0:
		_play($HitHead if hit.is_special else $Hit)


## With a friend on another PC, it takes a moment until their game says so.
func _on_killed(_target: Fighter, _hit: Hit) -> void:
	_mark(KILL_COLOR)
	_play($Kill)


func _mark(color: Color) -> void:
	_chain_left = CHAIN_SECONDS
	_mark_left = MARK_SECONDS
	_mark_color = color
	_total.modulate = color


func _on_was_hit(hit: Hit) -> void:
	_play($Hurt)
	if hit.shooter != _player:
		_wounds.append({
			from = hit.shooter.eyes(),
			strength = clampf(hit.amount / WORST_HIT, 0.0, 1.0),
			left = HURT_SECONDS,
		})


func _play(sound: AudioStreamPlayer) -> void:
	sound.pitch_scale = randf_range(0.97, 1.03)
	sound.play()
