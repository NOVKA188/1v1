class_name Revolver
extends RayGun
## Hold the trigger, and one bullet after the other gets ready. Let go, and all of them
## leave at once. The first always goes where you aim. The more there are, the further the
## others stray.

## As many bullets as this can leave at once.
const CHAMBERS := 6
const OPEN := preload("res://audio/revolver_open.wav")
const SHUT := preload("res://audio/revolver_shut.wav")

@export_range(0.05, 1.0, 0.01, "suffix:s") var charge_time := 0.2

## What more bullets add to the sound of a shot, and what you hear when one gets ready and
## when all of them are.
var burst_sound := preload("res://audio/revolver_burst.wav")
var charge_sound := preload("res://audio/revolver_charge.wav")
var full_sound := preload("res://audio/revolver_full.wav")


func _init() -> void:
	title = "Revolver"
	role = "Close to middle range. Hold, then let go of up to six bullets at once."
	color = Color("5b8cff")
	leaves = ShotApartBody
	model = preload("res://scenes/guns/revolver.tscn")
	sound = preload("res://audio/revolver.wav")
	volume_db = -4.0
	loading_sounds = {
		0.05: OPEN, 0.18: preload("res://audio/revolver_cases.wav"),
		0.51: preload("res://audio/revolver_in.wav"), 0.85: SHUT,
	}
	heft = 0.6
	trick_time = 2.4
	trick_sounds = {
		0.16: preload("res://audio/revolver_twirl.wav"), 0.9: OPEN,
		1.08: preload("res://audio/revolver_run.wav"), 1.76: SHUT,
	}
	best_from = 4.0
	best_to = 14.0
	damage = 28.0
	head_bonus = 1.8
	fire_rate = 3.0
	zoom = 1.6
	shots = 6
	in_a_box = 12
	reload_time = 2.6
	pace_alone = 0.85
	spread = 6.0
	zoom_spread = 0.35
	recoil = 2.0
	push = 1.5
	kickback = 1.5
	full_range = 14.0


## One pellet is one bullet here.
func _validate_property(property: Dictionary) -> void:
	if property.name == &"pellets":
		property.usage = PROPERTY_USAGE_NONE


func spread_at(zoomed: float, bullets := 1) -> float:
	return super(zoomed) * maxi(bullets - 1, 0) / (CHAMBERS - 1)


func _ways(shooter: Fighter, aim: Vector3, _number: int) -> Array[Vector3]:
	var bullets := shooter.guns.burst
	var degrees := spread_at(shooter.zoomed, bullets)
	var ways: Array[Vector3] = [aim]
	for i in bullets - 1:
		ways.append(_strayed(aim, i, bullets - 1, degrees))
	return ways
