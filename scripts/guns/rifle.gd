class_name Rifle
extends RayGun


func _init() -> void:
	title = "Rifle"
	role = "Middle range. Steady fire for whoever keeps the aim on them."
	color = Color("ffc53d")
	leaves = LimpBody
	model = preload("res://scenes/guns/rifle.tscn")
	sound = preload("res://audio/rifle.wav")
	volume_db = -7.0
	heft = 0.22
	trick_time = 2.3
	trick_sounds = {0.4: OUT, 0.88: IN, 1.68: SNAP}
	best_from = 9.0
	best_to = 26.0
	damage = 9.0
	head_bonus = 1.5
	fire_rate = 10.0
	zoom = 1.6
	shots = 30
	reload_time = 2.2
	pace_alone = 1.3
	might_alone = 1.2
	spread = 0.5
	push = 0.5
	full_range = 20.0
