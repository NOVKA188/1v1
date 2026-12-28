extends "res://tests/fight_case.gd"
## How the figure holds its arms and legs. It goes through every way of moving, from one
## straight into another, with a gun and with everything the blades can do. After each
## step it is measured from the chest: x to its right, y up and z to its back.

const BONE := 0.3
const LEG := 0.43
const TRUNK_WIDE := 1.85
## Ticks for each way of moving, and when something is done with the hands in it.
const VISIT := 40
const BUSY := 8

var _fighter_shown: Dummy
var _body: PlayerBody
## The worst of each measure, and where it was.
var _worst: Dictionary[String, Array] = {}
var _last: Dictionary[String, Vector3] = {}
var _doing := ""
## How far up they are about to look.
var _looking := 0.0


## A gun with something for the left hand to do.
class Helped extends GunModel:
	var is_needed := false

	func _init() -> void:
		var end := Marker3D.new()
		end.name = "Muzzle"
		add_child(end)
		end.owner = self

	func helping_hand() -> Vector3:
		return Vector3(-0.08, -0.02, -0.12) if is_needed else Vector3.INF

	func help() -> float:
		return 1.0 if is_needed else 0.0


func test_arms_stay_out_of_the_body() -> void:
	await _go_through_everything()
	for side: String in ["left", "right"]:
		_at_most("%s arm in the trunk" % side, 0.03)
		_at_most("%s arm in the head" % side, 0.0)


func test_the_free_hand_stays_on_its_own_side() -> void:
	await _go_through_everything()
	_at_most("left hand over the middle", -0.05)
	_at_most("left hand behind the back", -0.28)
	_at_most("right hand behind the back", 0.0)
	_at_most("left hand behind", 0.35)


func test_nobody_sees_somebody_else_from_inside() -> void:
	await _go_through_everything()
	for part: MeshInstance3D in [_body.get_node("Head"), _body.get_node("Torso/Shoulders"), _body.get_node("Torso/Trunk")]:
		_check(part.visibility_range_begin >= part.get_aabb().get_longest_axis_size() * 0.5, "%s is gone right in front of the eyes" % part.name)
	_body.shadow_only = true
	_check(_body.get_node("Head").visibility_range_begin == 0.0, "your own shadow keeps its head")
	_body.shadow_only = false


func test_elbows_never_bend_the_wrong_way() -> void:
	await _go_through_everything()
	_at_most("left elbow inwards", 0.2)
	_at_most("right elbow inwards", 0.2)


func test_arms_and_legs_reach_without_stretching() -> void:
	await _go_through_everything()
	for limb: String in ["left arm", "right arm", "left leg", "right leg"]:
		_at_most(limb + " stretched", 0.003)


func test_nothing_jumps_from_one_moment_to_the_next() -> void:
	await _go_through_everything()
	for side: String in ["left", "right"]:
		_at_most("%s hand moved" % side, 0.32)
		_at_most("%s elbow moved" % side, 0.28)
		_at_most("%s foot moved" % side, 0.13)
		_at_most("%s knee moved" % side, 0.45)
	_at_most("neck moved", 0.13)


func test_the_left_hand_comes_to_help_and_goes_back() -> void:
	await _go_through_everything()
	_worst.clear()
	var gun := Helped.new()
	_body._gun.free()
	_body._gun = gun
	_body.add_child(gun)
	var ways := _ways_to_move()
	for i in range(0, ways.size(), 4):
		_doing = "to %s" % ways[i][0]
		_move(ways[i], 0.0)
		gun.is_needed = false
		_step(60)
		_doing = "help at %s" % ways[i][0]
		gun.is_needed = true
		_step(VISIT)
		var wanted := gun.transform * gun.helping_hand()
		var reach := wanted.distance_to(_body._chest * Vector3(-_body.SHOULDER_WIDTH, 0.0, 0.0))
		if reach < 2.0 * BONE:
			_near(_end(_body._forearms[0], BONE).distance_to(wanted), 0.0, 0.03, "%s, metres from the gun" % _doing)
		_doing = "back at %s" % ways[i][0]
		gun.is_needed = false
		_step(VISIT)
	_at_most("left hand moved", 0.28)
	_at_most("left elbow moved", 0.28)
	_at_most("left arm in the trunk", 0.03)
	_at_most("left elbow inwards", 0.2)


func test_showing_off_keeps_the_arms_right_too() -> void:
	await _go_through_everything()
	_worst.clear()
	var ways := _ways_to_move()
	var state := _fighter_shown.guns
	for which in SHOOTERS:
		var gun := _guns[which]
		_take_out(which)
		_move(ways[(which * 11) % ways.size()], [-50.0, 0.0, 40.0][which % 3])
		_step(40)
		state.twirl_left = gun.trick_time
		while state.twirl_left > 0.0:
			_doing = "showing off the %s after %.2f s" % [gun.title, state.showing(gun)]
			state.twirl_left -= TICK
			_step(1)
	for side: String in ["left", "right"]:
		_at_most("%s hand moved" % side, 0.28)
		_at_most("%s arm in the trunk" % side, 0.03)
		_at_most("%s arm in the head" % side, 0.0)
		_at_most("%s arm stretched" % side, 0.003)


func test_loading_keeps_the_arms_right_too() -> void:
	await _go_through_everything()
	_worst.clear()
	var ways := _ways_to_move()
	var state := _fighter_shown.guns
	for which in SHOOTERS:
		var gun := _guns[which]
		_take_out(which)
		_move(ways[(which * 11) % ways.size()], [-50.0, 0.0, 40.0][which % 3])
		_step(40)
		state.is_loading = true
		state.loaded[which] = 0
		# The next gun comes before this one is quite full.
		for tick in 200:
			_doing = "loading %s, %d ticks" % [gun.title, tick]
			state.load_left = gun.reload_time * (1.0 - tick / 230.0)
			_step(1)
		state.is_loading = false
	for side: String in ["left", "right"]:
		_at_most("%s hand moved" % side, 0.28)
		_at_most("%s arm in the trunk" % side, 0.03)
		_at_most("%s arm in the head" % side, 0.0)
		_at_most("%s arm stretched" % side, 0.003)


# --- Going through everything ---------------------------------------------


## Every way of moving three times, each time after another one.
func _go_through_everything() -> void:
	if _worst.has("neck moved") and _fighter_shown.guns.current == BAT:
		return
	await _empty_floor()
	_worst.clear()
	_last.clear()
	_fighter_shown = _fighter(Vector3.ZERO)
	_body = _fighter_shown.get_node("Body")
	for part: Node in [_fighter_shown, _body]:
		part.set_physics_process(false)
	var ways := _ways_to_move()
	var visit := 0
	for which: int in [RIFLE, KARAMBIT, KATANA, BUTTERFLY, BAT]:
		_take_out(which)
		for stride: int in [1, 7, 31]:
			for i in ways.size():
				var way: Array = ways[(i * stride) % ways.size()]
				visit += 1
				_move(way, [-60.0, 0.0, 60.0][visit % 3])
				var what := "with the %s, " % _guns[which].title.to_lower()
				for tick in VISIT:
					if _guns[which] is Blade and tick % 20 == BUSY:
						what = _play_with_it(visit + tick / 20)
					_doing = "%s%s after %s, looking %d" % [what, way[0], ways[((i - 1) * stride + ways.size() * stride) % ways.size()][0],
							rad_to_deg(_looking)]
					_step(1)
				_body._dash_left = 0.0


func _take_out(which: int) -> void:
	_fighter_shown.guns.current = which
	_fighter_shown.swapped.emit(_guns[which])


func _play_with_it(turn: int) -> String:
	var it := _fighter_shown
	it.guns.is_heavy = false
	match turn % 5:
		0:
			it.swapped.emit(it.gun())
			return "taking the %s out, " % it.gun().title.to_lower()
		1, 2:
			it.fired.emit(it.gun())
			return "an attack with the %s, " % it.gun().title.to_lower()
		3:
			it.wound_up.emit()
			it.guns.is_heavy = true
			return "winding up the %s, " % it.gun().title.to_lower()
	if turn % 2:
		it.guns.is_heavy = true
		it.fired.emit(it.gun())
		return "striking with the %s, " % it.gun().title.to_lower()
	it.twirled.emit()
	return "showing off the %s, " % it.gun().title.to_lower()


## Name, mode, velocity, and the wall there may be, all seen from the way they look.
func _ways_to_move() -> Array[Array]:
	var ways: Array[Array] = [["standing", Mode.GROUND, Vector3.ZERO], ["crouching", Mode.GROUND, Vector3.ZERO, true]]
	for angle in range(-180, 180, 45):
		var way := Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(angle))
		ways.append(["running %d°" % angle, Mode.GROUND, way * 9.0])
		ways.append(["sneaking %d°" % angle, Mode.GROUND, way * 4.0, true])
		ways.append(["sliding %d°" % angle, Mode.SLIDE, way * 13.0, true])
		ways.append(["rising %d°" % angle, Mode.AIR, way * 10.0 + Vector3.UP * 7.0])
		ways.append(["falling %d°" % angle, Mode.AIR, way * 10.0 + Vector3.DOWN * 10.0])
		ways.append(["dashing %d°" % angle, Mode.AIR, way * 30.0])
		ways.append(["riding %d°" % angle, Mode.RAIL, way * 17.0])
		ways.append(["riding up %d°" % angle, Mode.RAIL, way * 14.0 + Vector3.UP * 9.0])
		ways.append(["latched on at %d°" % angle, Mode.LATCH, Vector3.ZERO, false, -way])
	for side: float in [-1.0, 1.0]:
		for angle: float in [-60.0, 0.0, 60.0]:
			var turned := Basis(Vector3.UP, deg_to_rad(-angle))
			ways.append(["running along a wall, %d°" % angle, Mode.WALL_RUN, turned * Vector3.FORWARD * 12.0, false, turned * Vector3(-side, 0.0, 0.0)])
	ways.append(["dashing up", Mode.AIR, Vector3(0.0, 20.0, -20.0)])
	ways.append(["diving", Mode.AIR, Vector3.DOWN * 40.0])
	return ways


func _move(way: Array, looking: float) -> void:
	var s := _fighter_shown.state
	_looking = deg_to_rad(looking)
	s.mode = way[1]
	s.velocity = way[2]
	s.low = way.size() > 3 and way[3]
	s.wall_normal = way[4] if way.size() > 4 else Vector3.ZERO
	s.ground_normal = Vector3.UP
	if way[0].begins_with("dashing") or way[0] == "diving":
		_fighter_shown.happened.emit(Event.DIVE if way[0] == "diving" else Event.DASH, 0.0)
		_body._dash_left = 0.25


func _step(ticks: int) -> void:
	for tick in ticks:
		var s := _fighter_shown.state
		# As quick as a flick of the mouse.
		_fighter_shown.pitch = move_toward(_fighter_shown.pitch, _looking, 10.0 * TICK)
		if s.mode in [Mode.GROUND, Mode.WALL_RUN]:
			_fighter_shown.steps += s.flat_speed() * TICK / 2.4
		_body._physics_process(TICK)
		_measure()


# --- Measuring ------------------------------------------------------------


func _measure() -> void:
	var chest: Transform3D = _body.get_node("Torso").transform
	var from_chest := chest.affine_inverse()
	var head := from_chest * (_body.get_node("Head").position as Vector3)
	var now: Dictionary[String, Vector3] = {neck = chest.origin}
	for side in 2:
		var name: String = ["left", "right"][side]
		var out := side * 2.0 - 1.0
		var shoulder := from_chest * _start(_body._upper_arms[side], BONE)
		var elbow := from_chest * _end(_body._upper_arms[side], BONE)
		var hand := from_chest * _end(_body._forearms[side], BONE)
		now[name + " elbow"] = chest * elbow
		now[name + " hand"] = chest * hand
		now[name + " knee"] = _end(_body._thighs[side], LEG)
		now[name + " foot"] = _end(_body._shins[side], LEG)

		var inside := -INF
		var in_head := -INF
		for i in 9:
			for point: Vector3 in [shoulder.lerp(elbow, 0.45 + 0.55 * i / 8.0), elbow.lerp(hand, i / 8.0)]:
				inside = maxf(inside, _depth_in_trunk(point))
				in_head = maxf(in_head, 0.145 - point.distance_to(head))
		_note(name + " arm in the trunk", inside)
		_note(name + " arm in the head", in_head)
		_note(name + " elbow inwards", ((shoulder + hand) * 0.5 - elbow).x * out)
		# A hand that helps is not free.
		if side == 1 or _body._help == 0.0:
			_note(name + (" hand behind the back" if hand.z > -0.05 else " hand over the middle"), -hand.x * out)
		_note(name + " hand behind", hand.z)
		_note(name + " arm stretched", maxf(elbow.distance_to(from_chest * _start(_body._forearms[side], BONE)), shoulder.distance_to(hand) - BONE * 1.995))
		_note(name + " leg stretched", _end(_body._thighs[side], LEG).distance_to(_start(_body._shins[side], LEG)))
	for name in now:
		if _last.has(name):
			_note(name + " moved", now[name].distance_to(_last[name]))
	_last = now


## The two ends of a bone. The round parts of the figure lie along their y axis.
func _start(part: Node3D, bone: float) -> Vector3:
	return part.position - part.basis.y * bone * 0.5


func _end(part: Node3D, bone: float) -> Vector3:
	return part.position + part.basis.y * bone * 0.5


## How far a point is inside the trunk, which is wider than it is deep.
func _depth_in_trunk(point: Vector3) -> float:
	var middle := Vector3(0.0, clampf(point.y, -0.465, -0.025), 0.0)
	return 0.11 - Vector3(point.x / TRUNK_WIDE, point.y, point.z).distance_to(middle)


func _note(what: String, value: float) -> void:
	if not _worst.has(what) or value > _worst[what][0]:
		_worst[what] = [value, _doing]


func _at_most(what: String, limit: float) -> void:
	var worst: Array = _worst.get(what, [-INF, "never"])
	_check(worst[0] <= limit, "%s: %.3f m, at most %.2f (%s)" % [what, worst[0], limit, worst[1]])
