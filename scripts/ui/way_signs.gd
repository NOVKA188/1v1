class_name WaySigns
extends Control
## On the floors below you see where your friends are, also behind walls. If one of them is down,
## a ring shows the way there and how far they are on their way up. While you help them, it is
## right in front of you.
##
## One more sign shows where all of you have to go: to the elevator while you carry something that
## belongs there, to the main switch once that is all that is left to do, and then, door by door, to
## the way out.

const SHADE := Pointer.SHADE
const HELP := Color("ff6a50")
const UP_AGAIN := Color("86f0b4")
const LIFT := Color("ffcf8a")
const RUN := BuiltFloor.EXIT

## So many metres above a head, above somebody who is down, and above the ground of the elevator.
const ABOVE := 0.42
const ABOVE_DOWN := 1.5
const LIFT_HEIGHT := 1.5
## The ring from the middle of the screen, while you help somebody.
const HELPING := Vector2(0.0, 118.0)
const DOT := 4.5
const RING := 18.0
const CABIN := Vector2(20.0, 26.0)
const SWITCH := 12.0
## From the middle of a sign to the middle of its words, and from there to the arrow.
const WORDS_AWAY := 34.0
const ARROW_AWAY := 26.0


## The way to one of them, or to where all of you have to go if there is nobody.
class Spot:
	extends Pointer
	var who: Fighter
	## It also shows at the edge of the screen, with words.
	var is_urgent := false
	## Of the way up.
	var share := 0.0
	var words := Label.new()

	func _init(of: Fighter) -> void:
		who = of
		words.theme_type_variation = &"HudSmall"


## Only those that are there right now.
var spots: Array[Spot] = []

@onready var _player: Player = owner.player
@onready var _match: Match = owner.game


func _process(_delta: float) -> void:
	var wanted := _wanted()
	if wanted.is_empty() and spots.is_empty():
		return
	for spot: Spot in spots.duplicate():
		if spot.who not in wanted:
			spot.words.queue_free()
			spots.erase(spot)
	for who: Fighter in wanted:
		var place := spots.find_custom(func(spot: Spot) -> bool: return spot.who == who)
		if place < 0:
			place = spots.size()
			spots.append(Spot.new(who))
			add_child(spots[place].words)
		_update(spots[place])
	queue_redraw()


## Everybody else, and null for where all of you have to go.
func _wanted() -> Array:
	var descent := _match.descent
	if not descent.is_on() or descent.phase == Descent.Phase.OVER:
		return []
	var wanted: Array = _match.others()
	if _player.burden or descent.is_run() and not Elevator.holds(_player.position) or _is_switch_next():
		wanted.append(null)
	return wanted


## Not any more once you stand there.
func _is_switch_next() -> bool:
	var descent := _match.descent
	return descent.is_down_to_switch() and not Chore.is_close(_player, descent.errand.main_switch().job.stand(), Rescue.REACH)


func _goal() -> Vector3:
	var descent := _match.descent
	if _player.burden:
		return Switchboard.AT
	if descent.is_run():
		return descent.collapse.way_out.next_from(_player.position) + Vector3.UP * LIFT_HEIGHT
	return descent.errand.main_switch().position + Vector3.UP * LIFT_HEIGHT


func _color() -> Color:
	return LIFT if _player.burden else RUN if _match.descent.is_run() else Chore.TO_DO


func _update(spot: Spot) -> void:
	var there := _goal() if spot.who == null else Vector3.ZERO
	spot.is_urgent = spot.who == null or spot.who.down
	if spot.who:
		var stood := _match.descent.rescue.place_of(spot.who)
		there = stood + Vector3.UP * ABOVE_DOWN if spot.who.down else spot.who.head() + Vector3.UP * ABOVE
		spot.share = minf(_match.descent.rescue.progress_of(spot.who), 1.0)
	spot.find(there, self)
	var is_helping := spot.who != null and _match.descent.rescue.helps(_player, spot.who)
	if is_helping:
		spot.spot = size * 0.5 + HELPING
		spot.is_in_view = true
	spot.words.visible = spot.is_urgent
	if spot.is_urgent:
		var is_run := spot.who == null and _match.descent.is_run()
		var metres := _match.descent.collapse.way_out.metres_from(_player.position) if is_run else there.distance_to(_player.eyes())
		var distance := "%d m" % roundi(metres)
		spot.words.text = distance if spot.who == null else "Helping %s up" % _match.name_of(spot.who) if is_helping\
				else "%s %s" % [_match.name_of(spot.who), distance]
		spot.words.modulate = Color.WHITE if spot.who else _color()
		spot.words.reset_size()
		spot.words.position = spot.spot + Vector2(0.0, WORDS_AWAY) - spot.words.size * 0.5


# --- Drawing --------------------------------------------------------------


func _draw() -> void:
	for spot in spots:
		if spot.who == null and _is_switch_next() and not _player.burden:
			_draw_switch(spot.spot)
		elif spot.who == null:
			_draw_lift(spot.spot)
		elif spot.is_urgent:
			_draw_ring(spot.spot, spot.share)
		elif spot.is_in_view:
			draw_circle(spot.spot, DOT + 2.0, SHADE, true, -1.0, true)
			draw_circle(spot.spot, DOT, Seat.text_color(spot.who.color()), true, -1.0, true)
		if spot.is_urgent and not spot.is_in_view:
			_draw_arrow(spot)


## A cross in it, and the way up all around.
func _draw_ring(at: Vector2, share: float) -> void:
	draw_circle(at, RING + 3.0, Color(SHADE, 0.5), true, -1.0, true)
	draw_arc(at, RING, 0.0, TAU, 48, Color(HELP, 0.45 if share > 0.0 else 1.0), 3.0, true)
	if share > 0.0:
		draw_arc(at, RING, -PI * 0.5, -PI * 0.5 + TAU * share, 48, UP_AGAIN, 4.5, true)
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(at - way * 7.5, at + way * 7.5, Color.WHITE, 4.5, true)


## A cabin with a way down.
func _draw_lift(at: Vector2) -> void:
	var box := Rect2(at - CABIN * 0.5, CABIN)
	var color := _color()
	draw_rect(box.grow(3.0), Color(SHADE, 0.6))
	draw_rect(box, color, false, 2.5, true)
	draw_line(at + Vector2(0.0, -7.0), at + Vector2(0.0, 3.0), color, 3.0, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-5.5, 1.5), at + Vector2(5.5, 1.5), at + Vector2(0.0, 8.0)]), color)


## The same mark as on the map.
func _draw_switch(at: Vector2) -> void:
	for wide: float in [SWITCH + 4.0, SWITCH]:
		var tips := PackedVector2Array([at + Vector2.UP * wide, at + Vector2.RIGHT * wide, at + Vector2.DOWN * wide, at + Vector2.LEFT * wide])
		draw_colored_polygon(tips, Color(SHADE, 0.6) if wide > SWITCH else Chore.TO_DO)


## It is out of view, over there.
func _draw_arrow(spot: Spot) -> void:
	var tip := spot.spot + spot.points * (ARROW_AWAY + 9.0)
	var aside := spot.points.orthogonal() * 7.0
	var back := spot.spot + spot.points * ARROW_AWAY
	draw_colored_polygon(PackedVector2Array([tip, back + aside, back - aside]), _color() if spot.who == null else HELP)
