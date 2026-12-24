class_name Shotgun
extends RayGun


func _init() -> void:
	title = "Shotgun"
	role = "Right next to them. One big blast, then a pause."
	color = Color("ff8a3d")
	model = preload("res://scenes/guns/shotgun.tscn")
	sound = preload("res://audio/shotgun.wav")
	volume_db = -5.0
	heft = 1.0
	best_from = 0.0
	best_to = 6.0
	damage = 6.0
	fire_rate = 1.1
	zoom = 1.2
	shots = 6
	loads_singly = true
	loading_sounds = {0.6: SHOT_IN}
	resting_sounds = {0.33: preload("res://audio/pump.wav")}
	reload_time = 0.55
	recoil = 1.5
	spread = 5.0
	zoom_spread = 0.5
	push = 0.5
	kickback = 6.0
	pellets = 14
	full_range = 8.0
