class_name CloakLook
extends Node
## Lets almost nothing be seen of somebody for as long as it is there: a faint shape, a bit
## clearer when they are fast or close.

## Shares of a solid figure: for somebody who stands still far away, and what speed and being
## close add to it.
const FAINT := 0.05
const BY_SPEED := 0.1
const BY_NEAR := 0.22
const FAST := 16.0
## At least this much of your own figure, so that you can still play.
const OWN := 0.4
## A hit gives them away for a moment.
const FLICKER := 0.3
const FLICKERS := 0.7
## It takes a little time to show a change, so it goes in steps.
const STEP := 0.01

var _who: Fighter
var _near := 0.0
var _flicker_left := 0.0


func _init(who: Fighter, near: float) -> void:
	_who = who
	_near = near
	_who.was_hit.connect(func(_hit: Hit) -> void: _flicker_left = FLICKER)


func _ready() -> void:
	_process(0.0)


func _exit_tree() -> void:
	if is_instance_valid(_who):
		_who.show_as_clear_as(1.0)


func _process(delta: float) -> void:
	if not is_instance_valid(_who) or is_queued_for_deletion():
		return
	_flicker_left -= delta
	var clear := FAINT + BY_SPEED * minf(_who.state.flat_speed() / FAST, 1.0)
	var camera := get_viewport().get_camera_3d()
	if camera and _near > 0.0:
		var far := camera.global_position.distance_to(_who.middle())
		clear += BY_NEAR * clampf(1.0 - far / _near, 0.0, 1.0)
	if _who.is_seen_from_behind():
		clear = maxf(clear, OWN)
	if _flicker_left > 0.0:
		clear = FLICKERS
	_who.show_as_clear_as(1.0 if _who.is_revealed else snappedf(clear, STEP))
