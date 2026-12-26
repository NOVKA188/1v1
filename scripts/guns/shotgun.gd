class_name Shotgun
extends RayGun


func _init() -> void:
	title = "Shotgun"
	role = "Right next to them, where one full blast is enough. Then a pause."
	color = Color("ff8a3d")
	leaves = TornBody
	model = preload("res://scenes/guns/shotgun.tscn")
	sound = preload("res://audio/shotgun.wav")
	volume_db = -4.0
	heft = 1.5
	trick_time = 2.0
	trick_sounds = {0.55: preload("res://audio/pump.wav")}
	best_from = 0.0
	best_to = 6.0
	damage = 8.0
	fire_rate = 1.0
	zoom = 1.25
	shots = 6
	loads_singly = true
	loading_sounds = {0.6: SHOT_IN}
	resting_sounds = {0.42: preload("res://audio/pump.wav")}
	reload_time = 0.55
	recoil = 2.5
	spread = 5.0
	zoom_spread = 0.2
	push = 0.7
	kickback = 8.0
	pellets = 14
	full_range = 6.0
