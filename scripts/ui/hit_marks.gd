extends Control
## Tells you that you hit somebody, and that somebody hit you: a mark around the
## crosshair, the damage you just did, and arcs that point at whoever shot you. A kill
## has a bigger mark, a ring in their colour, a glow at the edges of the screen and a sound, but a
## monster only has the first two. There are too many of them, and the dark should stay quiet.

const SPECIAL_COLOR := Color("ffc53d")
const KILL_COLOR := Color("ff5a45")
const HURT_COLOR := Color("ff5a45")

const MARK_SECONDS := 0.25
## A hit that takes this much health sounds harder, and its mark is bigger.
const HARD := 45.0
const KILL_SECONDS := 0.6
## The mark of a kill jumps out this far, and settles there.
const KILL_OUT := 26.0
const KILL_REST := 17.0
const KILL_RING := 84.0
## How strong the glow is at its brightest, and how deep it reaches into the screen.
const GLOW := 0.42
const GLOW_DEPTH := 0.17
## Hits this close together add up to one number.
const CHAIN_SECONDS := 0.9
const HURT_SECONDS := 1.0
const HURT_RING := 96.0
## A hit that takes this much health draws the widest arc.
const WORST_HIT := 60.0

var _mark_left := 0.0
var _mark_color := Color.WHITE
var _mark_is_hard := false
var _kill_left := 0.0
var _kill_is_special := false
## The colour of whoever died, and whether the edges of the screen glow in it.
var _their_color := Color.WHITE
var _kill_glows := false
var _damage := 0.0
var _chain_left := 0.0
## Hits on you: where each came from, how hard it was and the time it still shows.
var _wounds: Array[Dictionary] = []

@onready var _player: Fighter = owner.player
@onready var _total: Label = $Damage


func _ready() -> void:
	_player.landed_hit.connect(_on_landed_hit)
	_player.killed.connect(_on_killed)
	_player.was_hit.connect(_on_was_hit)
	_player.spawned.connect(func() -> void: _wounds.clear())


func _process(delta: float) -> void:
	_mark_left = maxf(_mark_left - delta, 0.0)
	_kill_left = maxf(_kill_left - delta, 0.0)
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
	if _kill_left > 0.0:
		_draw_kill(middle, 1.0 - _kill_left / KILL_SECONDS)
	elif _mark_left > 0.0:
		var share := _mark_left / MARK_SECONDS
		if _mark_is_hard:
			_cross(middle, lerpf(17.0, 8.0, share), 13.0, 3.5, Color(_mark_color, share))
		else:
			_cross(middle, lerpf(12.0, 7.0, share), 8.0, 2.5, Color(_mark_color, share))

	for wound in _wounds:
		var way: Vector3 = (wound.from - _player.eyes()).rotated(Vector3.UP, -_player.yaw)
		var angle := atan2(way.x, -way.z) - PI * 0.5
		var half := lerpf(0.16, 0.5, wound.strength)
		var color := Color(HURT_COLOR, minf(wound.left / HURT_SECONDS * 1.4, 1.0) * 0.9)
		draw_arc(middle, HURT_RING, angle - half, angle + half, 24, color, 5.0, true)


## Four short lines around the middle.
func _cross(middle: Vector2, out: float, length: float, width: float, color: Color) -> void:
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var from := middle + corner * out
		var to := from + corner * length
		draw_line(from, to, Color(0.08, 0.095, 0.14, 0.6 * color.a), width * 2.0, true)
		draw_line(from, to, color, width, true)


## The time runs from 0 to 1.
func _draw_kill(middle: Vector2, time: float) -> void:
	if _kill_glows:
		_glow_at_edges(Color(_their_color.lerp(Color.WHITE, 0.25), GLOW * pow(1.0 - time, 2.0)))
	var solid := minf((1.0 - time) * 2.5, 1.0)
	var ring := lerpf(12.0, KILL_RING, ease(time, 0.3))
	draw_arc(middle, ring, 0.0, TAU, 64, Color(_their_color.lerp(Color.WHITE, 0.35), pow(1.0 - time, 1.5)),
			lerpf(9.0, 1.5, ease(time, 0.4)), true)
	var out := lerpf(5.0, KILL_OUT, time / 0.1) if time < 0.1 else lerpf(KILL_OUT, KILL_REST, ease((time - 0.1) / 0.9, 0.2))
	_cross(middle, out * 0.7, 15.0, 5.0, Color(SPECIAL_COLOR if _kill_is_special else KILL_COLOR, solid))


func _glow_at_edges(color: Color) -> void:
	var depth := size.y * GLOW_DEPTH
	var clear := Color(color, 0.0)
	var outer := [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	var inner := [Vector2(depth, depth), Vector2(size.x - depth, depth), size - Vector2(depth, depth), Vector2(depth, size.y - depth)]
	for i in 4:
		var next := (i + 1) % 4
		draw_polygon([outer[i], outer[next], inner[next], inner[i]], [color, color, clear, clear])


func _on_landed_hit(target: Target, hit: Hit) -> void:
	# A stab in the back takes everything they have.
	_damage += minf(hit.amount, target.most_health()) if hit.amount >= Blade.DEADLY else hit.amount
	_mark(SPECIAL_COLOR if hit.is_special else Color.WHITE)
	_mark_is_hard = hit.amount >= HARD
	# The sound of a kill comes instead.
	if target.health > 0.0:
		_play($HitHead if hit.is_special else $Hit)
		if _mark_is_hard:
			_play($HitHard)


## With a friend on another PC, it takes a moment until their game says so.
func _on_killed(target: Target, hit: Hit) -> void:
	_mark(SPECIAL_COLOR if hit.is_special else KILL_COLOR)
	_kill_left = KILL_SECONDS
	_kill_is_special = hit.is_special
	_their_color = target.color()
	_kill_glows = not target is Monster
	if _kill_glows:
		_play($KillSpecial if hit.is_special else $Kill)


func _mark(color: Color) -> void:
	_chain_left = CHAIN_SECONDS
	_mark_left = MARK_SECONDS
	_mark_color = color
	_total.modulate = color


func _on_was_hit(hit: Hit) -> void:
	_play($Hurt)
	var is_monster := hit.monster != Hit.NOTHING
	if hit.shooter != _player or is_monster:
		_wounds.append({
			from = hit.from if is_monster else hit.shooter.eyes(),
			strength = clampf(hit.amount / WORST_HIT, 0.0, 1.0),
			left = HURT_SECONDS,
		})


func _play(sound: AudioStreamPlayer) -> void:
	sound.pitch_scale = randf_range(0.97, 1.03)
	sound.play()
