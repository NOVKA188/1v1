@tool
class_name BreakingRim
extends Node3D
## What lies around the middle of a sumo ring. It breaks off, one ring after the other, so that
## nobody can keep out of the way for ever. Only the middle always stays.
##
## How much of it is left follows from the time alone. So all games of an online match and every
## replay come to the same, without a word about it.

const GROUP := &"breaking_rims"
const BREAKS := preload("res://audio/rim_breaks.wav")
## For each ring where it begins and where it ends, in metres from the middle, and after how
## many seconds it breaks off.
const RINGS := [[6.5, 8.0, 15.0], [5.0, 6.5, 25.0], [3.5, 5.0, 35.0]]
const SIDES := 16
## Before that it shakes for so many seconds, by up to so many metres.
const SHAKES := 2.5
const TREMBLE := 0.035
## The last piece of a ring goes so many seconds after the first one.
const SPREAD := 0.6
## A piece goes down as quickly as whoever stands on it, and topples outwards. After so many
## seconds the clouds have it.
const FALLS := 26.0
const TOPPLES := 0.3
const OUT_OF_SIGHT := 1.6
## Whoever jumps further than that to another moment, in seconds, hears nothing of what is between.
const AT_ONCE := 0.1
## Metres from its top to its foot, which nobody ever gets to see.
const DEEP := 16.0
const TOP := 0.6
## The bales of straw along the edge: about how long, how wide and how high they are.
const BALE := Vector3(1.6, 0.13, 0.34)
## How much of this colour is in a piece that shakes.
const DANGER := Color("d8392b")
const REDDENS := 0.4

@export var floor_color := Color("dbb385")
@export var stone_color := Color("8c828c")
@export var straw_color := Color("e6c56a")

var _pieces: Array[Piece] = []
## Seconds since it began, and after how many it was over. It stands still while it does not run.
var _clock := 0.0
var _over_at := INF
var _runs := false


class Piece:
	var solid := StaticBody3D.new()
	## Null without a screen.
	var look: MeshInstance3D
	var firm: Mesh
	var loose: Mesh
	## When its ring begins to break off, and when it goes itself.
	var ring_breaks_at := 0.0
	var breaks_at := 0.0
	## Seconds since it went, the way it is shown right now. Below zero it is still there.
	var gone := INF
	## It topples around the inner edge of its foot.
	var foot := Vector3.ZERO
	var out := Vector3.ZERO


## The one in the same arena, or null. Most maps have none.
static func near(who: Node3D) -> BreakingRim:
	var rims := Nearby.all(GROUP, who)
	return rims[0] if rims else null


func _ready() -> void:
	add_to_group(GROUP)
	for ring: Array in RINGS:
		for side in SIDES:
			_add_piece(ring[0], ring[1], ring[2], side)
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	if _runs:
		_go_to(_clock + delta)


## All of it is back, and after a while it begins to break.
func begin() -> void:
	_runs = true
	_over_at = INF
	_go_to(0.0)


## Whatever does not shake by now stays where it is.
func hold() -> void:
	_over_at = minf(_over_at, _clock)


## All of it is back, and stays.
func mend() -> void:
	_runs = false
	_over_at = INF
	_go_to(0.0)


## The way it was so many seconds after it had begun, if it was over after so many. For whoever
## shows it again.
func go_to(seconds: float, over_at := INF) -> void:
	_runs = false
	_over_at = over_at
	_go_to(seconds)


## So far from the middle there will still be a floor in so many seconds.
func reaches(ahead := 0.0) -> float:
	var radius: float = RINGS[-1][0]
	for ring: Array in RINGS:
		if _clock + ahead < ring[2] or not _is_doomed(ring[2]):
			radius = maxf(radius, ring[1])
	return radius * cos(PI / SIDES)


## The way from the middle to there, on the flat. One metre long.
func towards(place: Vector3) -> Vector3:
	var way := (place - global_position) * Vector3(1.0, 0.0, 1.0)
	return way.normalized() if way.length() > 0.1 else Vector3.RIGHT


## Whether a ring that should break off at that time has begun to shake before it was over.
func _is_doomed(breaks_at: float) -> bool:
	return breaks_at - SHAKES < _over_at


func _go_to(seconds: float) -> void:
	var before := _clock
	_clock = seconds
	for piece in _pieces:
		_show(piece)
	for ring: Array in RINGS:
		var shakes_from: float = ring[2] - SHAKES
		if before < shakes_from and _clock >= shakes_from and _clock - before < AT_ONCE and _is_doomed(ring[2]):
			Effects.sound(self, global_position + Vector3.UP, BREAKS)


## Hardly ever is there anything to do: most of the time a piece just lies there, or is gone.
func _show(piece: Piece) -> void:
	var gone := -INF
	if _is_doomed(piece.ring_breaks_at):
		gone = _clock - piece.breaks_at
	gone = clampf(gone, -SHAKES - 1.0, OUT_OF_SIGHT)
	if gone == piece.gone:
		return
	piece.gone = gone
	piece.solid.collision_layer = PlayerMover.WORLD_LAYER if gone < 0.0 else 0
	if piece.look == null:
		return
	piece.look.visible = gone < OUT_OF_SIGHT
	piece.look.mesh = piece.firm if gone < -SHAKES else piece.loose
	piece.look.transform = Transform3D.IDENTITY
	if gone >= 0.0:
		piece.look.transform = _falling(piece, gone)
	elif gone >= -SHAKES:
		piece.look.position = _trembling(piece, 1.0 + gone / SHAKES)


## More and more of it, and never the same way as the piece next to it.
func _trembling(piece: Piece, share: float) -> Vector3:
	var beat := _clock * 47.0 + piece.breaks_at * 100.0
	return (piece.out * sin(beat) + Vector3.UP * (sin(beat * 1.31) * 0.4 - 0.8)) * TREMBLE * lerpf(0.4, 1.0, share)


static func _falling(piece: Piece, seconds: float) -> Transform3D:
	var turn := Basis(Vector3.UP.cross(piece.out), TOPPLES * seconds * seconds)
	var down := Vector3.DOWN * 0.5 * FALLS * seconds * seconds
	return Transform3D(turn, piece.foot - turn * piece.foot + down)


# --- Building it ----------------------------------------------------------


func _add_piece(inner: float, outer: float, breaks_at: float, side: int) -> void:
	var piece := Piece.new()
	piece.ring_breaks_at = breaks_at
	piece.breaks_at = breaks_at + SPREAD * fposmod(side * 0.618, 1.0)
	piece.out = Vector3.RIGHT.rotated(Vector3.UP, TAU * side / SIDES)
	piece.foot = piece.out * inner * cos(PI / SIDES) + Vector3.DOWN * DEEP
	var shape := ConvexPolygonShape3D.new()
	shape.points = _corners(inner, outer, side, -DEEP, 0.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	piece.solid.collision_mask = 0
	piece.solid.add_child(collision)
	add_child(piece.solid, false, Node.INTERNAL_MODE_BACK)
	if DisplayServer.get_name() != "headless":
		piece.firm = _draw(inner, outer, side, 0.0)
		piece.loose = _draw(inner, outer, side, REDDENS)
		piece.look = MeshInstance3D.new()
		add_child(piece.look, false, Node.INTERNAL_MODE_BACK)
	_pieces.append(piece)
	_show(piece)


func _draw(inner: float, outer: float, side: int, red: float) -> Mesh:
	var mesh := BlockMesh.new()
	_draw_hull(mesh, _corners(inner, outer, side, -TOP, 0.0), floor_color.lerp(DANGER, red))
	_draw_hull(mesh, _corners(inner, outer, side, -DEEP, -TOP), stone_color.lerp(DANGER, red))
	draw_bales(mesh, outer, side, straw_color.lerp(DANGER, red))
	return mesh.finish()


static func _draw_hull(mesh: BlockMesh, corners: PackedVector3Array, color: Color) -> void:
	var block := ArenaBlock.new()
	block.shape = ArenaBlock.Shape.HULL
	block.trimmed = false
	block.corners = corners
	block.paint = color
	mesh.add(block, Transform3D.IDENTITY)
	block.free()


## Along the outer edge of one side.
static func draw_bales(mesh: BlockMesh, radius: float, side: int, color: Color) -> void:
	var length := 2.0 * radius * sin(PI / SIDES)
	var count := maxi(roundi(length / BALE.x), 1)
	var block := ArenaBlock.new()
	block.trimmed = false
	block.paint = color
	block.size = Vector3(BALE.z, BALE.y, length / count - 0.12)
	for i in count:
		var at := Vector3(radius * cos(PI / SIDES) - BALE.z * 0.5, 0.0, length * ((i + 0.5) / count - 0.5))
		mesh.add(block, Transform3D(Basis.IDENTITY, at).rotated(Vector3.UP, TAU * side / SIDES))
	block.free()


static func _corners(inner: float, outer: float, side: int, low: float, high: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	for turn: float in [side - 0.5, side + 0.5]:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / SIDES)
		for radius: float in [inner, outer]:
			found.append(way * radius + Vector3.UP * low)
			found.append(way * radius + Vector3.UP * high)
	return found
