class_name GrenadeLauncher
extends Launcher


func _init() -> void:
	title = "Grenade launcher"
	role = "Around corners. Bounces to where they hide."
	color = Color("8fdc4a")
	model = preload("res://scenes/guns/grenade_launcher.tscn")
	shot_model = preload("res://scenes/guns/grenade.tscn")
	sound = preload("res://audio/grenade.wav")
	volume_db = -6.0
	heft = 0.6
	best_from = 5.0
	best_to = 16.0
	damage = 85.0
	fire_rate = 1.9
	zoom = 1.25
	shots = 4
	reload_pause = 0.6
	reload_time = 0.6
	flight_speed = 24.0
	drop = 25.0
	fuse = 1.25
	lift = 5.0
	blast_damage = 75.0
	blast_radius = 4.5
	blast_push = 10.0
