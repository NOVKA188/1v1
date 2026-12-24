class_name DesertEagle
extends RayGun


func _init() -> void:
	title = "Desert Eagle"
	role = "Middle range. One shot to the head is enough. Zoom in for it, and hold on tight."
	color = Color("f2e3c2")
	model = preload("res://scenes/guns/desert_eagle.tscn")
	sound = preload("res://audio/desert_eagle.wav")
	volume_db = -5.0
	heft = 1.0
	best_from = 6.0
	best_to = 22.0
	damage = 34.0
	head_bonus = 3.0
	fire_rate = 1.7
	zoom = 1.6
	shots = 7
	reload_time = 2.2
	spread = 2.5
	recoil = 8.0
	push = 3.0
	kickback = 2.0
