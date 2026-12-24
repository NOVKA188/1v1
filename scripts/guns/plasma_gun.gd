class_name PlasmaGun
extends Launcher


func _init() -> void:
	title = "Plasma gun"
	role = "Close to middle range. A stream of bolts that keeps a path closed."
	color = Color("35d3ea")
	model = preload("res://scenes/guns/plasma_gun.tscn")
	shot_model = preload("res://scenes/guns/bolt.tscn")
	sound = preload("res://audio/plasma.wav")
	volume_db = -12.0
	heft = 0.2
	best_from = 4.0
	best_to = 15.0
	damage = 12.0
	fire_rate = 10.0
	zoom = 1.4
	shots = 40
	reload_pause = 0.5
	reload_time = 0.04
	spread = 0.6
	flight_speed = 50.0
	blast_damage = 6.0
	blast_radius = 1.2
	blast_push = 1.5
