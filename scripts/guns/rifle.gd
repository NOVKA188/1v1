class_name Rifle
extends RayGun


func _init() -> void:
	title = "Rifle"
	role = "Middle range. Steady fire for whoever keeps the aim on them."
	color = Color("ffc53d")
	model = preload("res://scenes/guns/rifle.tscn")
	sound = preload("res://audio/rifle.wav")
	volume_db = -7.0
	heft = 0.22
	best_from = 9.0
	best_to = 26.0
	damage = 8.0
	head_bonus = 1.5
	fire_rate = 10.0
	zoom = 1.6
	shots = 30
	reload_pause = 0.5
	reload_time = 0.04
	spread = 0.5
	push = 0.5
	full_range = 20.0
