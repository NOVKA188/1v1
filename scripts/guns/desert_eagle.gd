class_name DesertEagle
extends RayGun


func _init() -> void:
	title = "Desert Eagle"
	role = "Middle range. One shot to the head is enough, but it kicks like a horse."
	color = Color("f2e3c2")
	model = preload("res://scenes/guns/desert_eagle.tscn")
	sound = preload("res://audio/desert_eagle.wav")
	volume_db = -5.0
	heft = 1.0
	best_from = 6.0
	best_to = 22.0
	damage = 40.0
	head_bonus = 2.5
	fire_rate = 2.0
	zoom = 1.6
	shots = 7
	reload_pause = 0.5
	reload_time = 0.2
	spread = 0.3
	push = 3.0
	kickback = 2.0
