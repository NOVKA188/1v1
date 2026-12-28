class_name Rescue
extends Node3D
## Whoever goes down on the floors below stays there until a friend has stood next to them for a
## while. A ring on the floor shows where, and how far that is. Whoever is all alone gets up by
## themselves, but only once on each floor.
##
## The game of whoever is down decides when they are up again. All others see it a moment later.

signal went_down(who: Fighter)
## Somebody helped them, or nobody did if they were alone.
signal got_up(who: Fighter, helper: Fighter)

const SECONDS := 3.0
## How close a friend has to be to the middle of the ring, in metres.
const REACH := 1.9
## They get up with this share of their health.
const SHARE := 0.5
## With nobody there it goes back at this share of its pace.
const GOES_BACK := 0.5
const ALONE := 4.0
## Another game says that somebody is up when it was nearly done here.
const NEARLY := 0.7
const HEIGHT := 0.03


## What it knows about one of them.
class Case:
	## Where they last stood on solid ground.
	var stood := Vector3.ZERO
	## From 0 to 1.
	var done := 0.0
	## Whoever stands next to them now, and whoever did last.
	var helper: Fighter
	var last_helper: Fighter
	var ring: MeshInstance3D
	## They can still get up by themselves on this floor.
	var has_strength := true


## By the ids of those they are about, because somebody may leave.
var _cases: Dictionary[int, Case] = {}


## A new floor, and new strength.
func begin_floor() -> void:
	for case: Case in _cases.values():
		case.has_strength = true


func stop() -> void:
	for case: Case in _cases.values():
		if case.ring:
			case.ring.queue_free()
	_cases.clear()


func step(everybody: Array[Fighter], delta: float) -> void:
	for id: int in _cases.keys():
		if not is_instance_id_valid(id):
			if _cases[id].ring:
				_cases[id].ring.queue_free()
			_cases.erase(id)
	for who in everybody:
		var case: Case = _cases.get_or_add(who.get_instance_id(), Case.new())
		if who.down:
			_help(who, case, everybody, delta)
		else:
			_watch(who, case)


## How far somebody is on their way up, from 0 to 1.
func progress_of(who: Fighter) -> float:
	var case := _case_of(who)
	return case.done if case else 0.0


## Where they get up again.
func place_of(who: Fighter) -> Vector3:
	var case := _case_of(who)
	return case.stood if case else who.position


## Their own game knows best where they went down.
func hear_place(who: Fighter, at: Vector3) -> void:
	var case: Case = _cases.get_or_add(who.get_instance_id(), Case.new())
	case.stood = at
	if case.ring:
		_lay(case)


## Whoever stands next to them right now, or null.
func helper_of(who: Fighter) -> Fighter:
	var case := _case_of(who)
	return case.helper if case and who.down else null


## Whether they are close enough to somebody who is down. There may be more than one.
func helps(helper: Fighter, who: Fighter) -> bool:
	return who.down and not helper.down and _is_next_to(place_of(who), helper)


## They will get up without any help.
func is_strong(who: Fighter, everybody: Array[Fighter]) -> bool:
	var case := _case_of(who)
	return everybody.size() == 1 and (case == null or case.has_strength)


## Nobody is left who could help.
func is_hopeless(everybody: Array[Fighter]) -> bool:
	return everybody.all(func(who: Fighter) -> bool: return who.down and not is_strong(who, everybody))


func _case_of(who: Fighter) -> Case:
	return _cases.get(who.get_instance_id())


func _watch(who: Fighter, case: Case) -> void:
	if case.ring:
		case.ring.queue_free()
		case.ring = null
		if case.done >= NEARLY or who.decides_hits():
			got_up.emit(who, case.last_helper)
	case.done = 0.0
	case.helper = null
	case.last_helper = null
	if who.state.on_ground():
		case.stood = who.position


func _help(who: Fighter, case: Case, everybody: Array[Fighter], delta: float) -> void:
	if case.ring == null:
		case.ring = new_ring(who.color())
		add_child(case.ring)
		_lay(case)
		went_down.emit(who)
	var alone := is_strong(who, everybody)
	var helpers := everybody.filter(func(other: Fighter) -> bool: return helps(other, who))
	case.helper = helpers[0] if helpers else null
	if helpers:
		case.last_helper = helpers[0]
	if helpers or alone:
		case.done += delta / (ALONE if alone else SECONDS)
	else:
		case.done = maxf(case.done - delta / SECONDS * GOES_BACK, 0.0)
	case.ring.set_instance_shader_parameter(&"filled", minf(case.done, 1.0))
	if case.done >= 1.0 and who.decides_hits():
		if alone:
			case.has_strength = false
		who.get_up(case.stood, SHARE)


func _lay(case: Case) -> void:
	case.ring.global_position = case.stood + Vector3.UP * HEIGHT


func _is_next_to(place: Vector3, who: Fighter) -> bool:
	var gap := who.position - place
	return Vector2(gap.x, gap.z).length() < REACH and absf(gap.y) < 2.0


static func new_ring(color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = REACH
	disc.bottom_radius = REACH
	disc.height = HEIGHT
	ring.mesh = disc
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = ShaderMaterial.new()
	ring.material_override.shader = preload("res://scripts/descent/rescue_ring.gdshader")
	ring.material_override.set_shader_parameter("radius", REACH)
	ring.material_override.set_shader_parameter("color", color)
	return ring
