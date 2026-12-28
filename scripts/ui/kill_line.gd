class_name KillLine
extends FeedLine
## One line of the kill feed: who, with what, and whom.

const GOLD := Color("ffc53d")
const MARK := Vector2(22.0, 24.0)
const SCOPE := Vector2(26.0, 26.0)
const PLACE := Vector2(26.0, 26.0)
const MONSTER := Vector2(30.0, 28.0)
const ROCKET := Vector2(46.0, 18.0)
const LAVA := Color("ff7a2e")
const WATER := Color("6cc7e4")


## By their kinds. What glows on them has its own colour here, too.
static var MONSTERS: Array[Callable] = [_draw_crawler, _draw_statue, _draw_thrower, _draw_brute, _draw_giant, _draw_stalker]


## Nobody did it if they blew themselves up or fell somewhere. Then there is only the one name.
## A gun without a picture is the one that the rockets of a dodgeball match belong to.
func _init(killer: String, killer_color: Color, picture: GunPicture, hit: Hit, victim: String, victim_color: Color, is_yours: bool) -> void:
	super(is_yours)
	if killer:
		_add_words(killer, Seat.text_color(killer_color))
	if picture:
		_add_gun(picture)
	elif hit.ability:
		_add_picture(PLACE, hit.ability.draw_icon.bind(PLACE * 0.5, PLACE.x, FAINT))
	elif hit.gun:
		_add_picture(ROCKET, _draw_rocket)
	if hit.is_unscoped:
		_add_picture(SCOPE, _draw_no_scope)
		_add_words("No scope", GOLD)
	if hit.is_sent_back():
		_add_picture(MARK, _draw_sent_back)
	elif hit.is_special:
		_add_picture(MARK, _draw_mark.bind(hit.gun is Blade))
	if hit.place == DeadlyPlace.Kind.VOID:
		_add_picture(PLACE, _draw_fall)
	elif hit.place == DeadlyPlace.Kind.LAVA:
		_add_picture(PLACE, _draw_lava)
	elif hit.place == DeadlyPlace.Kind.SHARKS:
		_add_picture(PLACE, _draw_shark)
	if hit.monster != Hit.NOTHING:
		_add_picture(MONSTER, MONSTERS[hit.monster])
	_add_words(victim, Seat.text_color(victim_color))


func _add_gun(picture: GunPicture) -> void:
	var shape := TextureRect.new()
	shape.texture = picture.get_texture()
	shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shape.custom_minimum_size = picture.shown
	shape.size_flags_vertical = SIZE_SHRINK_CENTER
	shape.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_child(shape)


## On its way to whoever stands on the right.
static func _draw_rocket(on: Control) -> void:
	var nose := PackedVector2Array([Vector2(33.0, 3.5), Vector2(39.5, 5.0), Vector2(46.0, 9.0), Vector2(39.5, 13.0), Vector2(33.0, 14.5)])
	on.draw_colored_polygon(nose, FAINT)
	on.draw_rect(Rect2(9.0, 3.5, 22.0, 11.0), FAINT)
	on.draw_colored_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(7.0, 3.5), Vector2(7.0, 14.5), Vector2(0.0, 18.0)]), FAINT)


## A scope, crossed out.
static func _draw_no_scope(on: Control) -> void:
	var middle := SCOPE * 0.5
	on.draw_arc(middle, 9.5, 0.0, TAU, 32, FAINT, 2.5, true)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		on.draw_line(middle + way * 3.0, middle + way * 12.5, FAINT, 2.0, true)
	on.draw_line(middle + Vector2(-11.0, 11.0), middle + Vector2(11.0, -11.0), GOLD, 3.5, true)


## A small figure. Its head is gold if that was hit, or there is a gold blade in its back.
static func _draw_mark(on: Control, from_behind: bool) -> void:
	var shoulders := PackedVector2Array([Vector2(4.0, 23.0)])
	for i in 13:
		shoulders.append(Vector2(13.0, 22.0) + Vector2.from_angle(PI + PI * i / 12.0) * Vector2(9.0, 7.5))
	shoulders.append(Vector2(22.0, 23.0))
	on.draw_colored_polygon(shoulders, FAINT)
	on.draw_circle(Vector2(13.0, 7.0), 6.0, FAINT if from_behind else GOLD, true, -1.0, true)
	if from_behind:
		on.draw_colored_polygon([Vector2(-3.0, 13.5), Vector2(12.0, 18.5), Vector2(-3.0, 21.5), Vector2(0.5, 17.8)], GOLD)


## An arrow that came from them, turned around and goes back.
static func _draw_sent_back(on: Control) -> void:
	var line := PackedVector2Array([Vector2(21.0, 19.5)])
	for i in 13:
		line.append(Vector2(8.5, 13.0) + Vector2.from_angle(PI * 0.5 + PI * i / 12.0) * 6.5)
	line.append(Vector2(14.0, 6.5))
	on.draw_polyline(line, GOLD, 3.4, true)
	on.draw_colored_polygon(PackedVector2Array([Vector2(13.5, 0.0), Vector2(22.5, 6.5), Vector2(13.5, 13.0)]), GOLD)


## Somebody falls head first, with arms and legs in the air.
static func _draw_fall(on: Control) -> void:
	for limb: Array in [[Vector2(14.5, 14.5), Vector2(11.0, 8.0), 5.5], [Vector2(11.5, 8.0), Vector2(14.5, 1.5), 2.8],
			[Vector2(10.5, 8.0), Vector2(4.5, 4.0), 2.8], [Vector2(15.0, 13.5), Vector2(21.5, 9.0), 2.6],
			[Vector2(13.5, 15.0), Vector2(6.0, 16.5), 2.6]]:
		on.draw_line(limb[0], limb[1], FAINT, limb[2], true)
	on.draw_circle(Vector2(17.5, 20.0), 4.2, FAINT, true, -1.0, true)


## A drop over the waves it comes from.
static func _draw_lava(on: Control) -> void:
	var drop := PackedVector2Array([Vector2(13.0, 0.0)])
	for i in 13:
		drop.append(Vector2(13.0, 8.0) + Vector2.from_angle(-0.35 + (PI + 0.7) * i / 12.0) * 4.2)
	on.draw_colored_polygon(drop, GOLD)
	_draw_waves(on, LAVA)


## A fin over the waves.
static func _draw_shark(on: Control) -> void:
	on.draw_colored_polygon(PackedVector2Array([Vector2(4.0, 14.5), Vector2(9.0, 7.0), Vector2(18.5, 0.5),
			Vector2(17.5, 7.5), Vector2(20.5, 14.5)]), FAINT)
	_draw_waves(on, WATER)


static func _draw_waves(on: Control, color: Color) -> void:
	for height: float in [18.0, 23.5]:
		var wave := PackedVector2Array()
		for i in 25:
			wave.append(Vector2(1.0 + i, height + sin(i * TAU / 12.0) * 1.8))
		on.draw_polyline(wave, color, 2.8, true)


## Low, on all fours.
static func _draw_crawler(on: Control) -> void:
	for leg: Array in [[7.0, 1.0, 3.0], [11.0, 7.5, 9.0], [17.0, 20.0, 18.5], [21.0, 27.0, 25.0]]:
		on.draw_polyline(PackedVector2Array([Vector2(leg[0], 16.0), Vector2(leg[1], 11.0), Vector2(leg[2], 26.0)]), FAINT, 2.6, true)
	on.draw_line(Vector2(7.0, 15.5), Vector2(20.0, 14.5), FAINT, 7.0, true)
	on.draw_circle(Vector2(24.5, 13.0), 4.3, FAINT, true, -1.0, true)
	_draw_glow(on, Vector2(26.0, 12.5), MonsterKind.CRAWLER)


## Stiff, with one arm out.
static func _draw_statue(on: Control) -> void:
	_draw_figure(on, 13.0, 4.0, 8.0)
	on.draw_line(Vector2(15.0, 11.5), Vector2(26.5, 9.0), FAINT, 3.0, true)


## Its head is in its hand.
static func _draw_thrower(on: Control) -> void:
	_draw_figure(on, 11.0, 0.0, 8.0)
	on.draw_line(Vector2(13.0, 11.5), Vector2(22.5, 7.0), FAINT, 3.0, true)
	on.draw_circle(Vector2(24.0, 5.0), 4.6, MonsterKind.LIGHTS[MonsterKind.THROWER], true, -1.0, true)


## Broader than it is high.
static func _draw_brute(on: Control) -> void:
	on.draw_colored_polygon(PackedVector2Array([Vector2(2.0, 9.0), Vector2(28.0, 9.0), Vector2(22.5, 19.0), Vector2(7.5, 19.0)]), FAINT)
	for side: float in [-1.0, 1.0]:
		on.draw_line(Vector2(15.0 + side * 11.5, 10.0), Vector2(15.0 + side * 12.5, 22.0), FAINT, 4.0, true)
		on.draw_line(Vector2(15.0 + side * 4.5, 18.0), Vector2(15.0 + side * 4.5, 27.0), FAINT, 5.0, true)
	on.draw_circle(Vector2(15.0, 5.5), 4.0, FAINT, true, -1.0, true)
	_draw_glow(on, Vector2(15.0, 5.5), MonsterKind.BRUTE)


## Its head is a lamp that looks down on somebody.
static func _draw_giant(on: Control) -> void:
	_draw_figure(on, 10.0, 0.0, 6.0)
	on.draw_colored_polygon(PackedVector2Array([Vector2(12.0, 3.0), Vector2(30.0, 17.0), Vector2(20.0, 27.0)]),
			Color(MonsterKind.LIGHTS[MonsterKind.GIANT], 0.45))
	on.draw_circle(Vector2(10.5, 3.5), 3.5, MonsterKind.LIGHTS[MonsterKind.GIANT], true, -1.0, true)


## Far too long and thin, with arms down to its knees.
static func _draw_stalker(on: Control) -> void:
	on.draw_circle(Vector2(15.0, 3.6), 3.4, FAINT, true, -1.0, true)
	on.draw_line(Vector2(15.0, 7.0), Vector2(15.0, 16.0), FAINT, 3.6, true)
	for side: float in [-1.0, 1.0]:
		on.draw_line(Vector2(15.0 + side * 1.0, 15.5), Vector2(15.0 + side * 2.2, 28.0), FAINT, 1.8, true)
		on.draw_polyline(PackedVector2Array([Vector2(15.0, 7.8), Vector2(15.0 + side * 4.6, 9.0), Vector2(15.0 + side * 6.0, 21.5)]), FAINT, 1.5, true)
		on.draw_circle(Vector2(15.0 + side * 1.4, 3.4), 0.9, MonsterKind.LIGHTS[MonsterKind.STALKER], true, -1.0, true)


## The figure on a restroom door, without a head if that has no size.
static func _draw_figure(on: Control, x: float, head: float, shoulders: float) -> void:
	if head > 0.0:
		on.draw_circle(Vector2(x, 4.5), head, FAINT, true, -1.0, true)
	on.draw_line(Vector2(x, shoulders + 2.5), Vector2(x, 18.0), FAINT, 7.0, true)
	for side: float in [-1.0, 1.0]:
		on.draw_line(Vector2(x + side * 2.0, 17.0), Vector2(x + side * 2.3, 27.5), FAINT, 3.0, true)
		on.draw_line(Vector2(x + side * 4.8, shoulders + 1.0), Vector2(x + side * 5.0, 18.0), FAINT, 2.2, true)


static func _draw_glow(on: Control, at: Vector2, kind: int) -> void:
	on.draw_circle(at, 1.9, MonsterKind.LIGHTS[kind], true, -1.0, true)
