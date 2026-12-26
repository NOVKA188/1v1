class_name PlasmaGun
extends Launcher


func _init() -> void:
	title = "Plasma gun"
	role = "Close to middle range. A stream of bolts that keeps a path closed."
	color = Color("35d3ea")
	leaves = MeltedBody
	model = preload("res://scenes/guns/plasma_gun.tscn")
	shot_model = preload("res://scenes/guns/bolt.tscn")
	sound = preload("res://audio/plasma.wav")
	volume_db = -12.0
	heft = 0.2
	trick_time = 2.4
	trick_sounds = {0.4: preload("res://audio/ball_run.wav"), 1.8: SHOT_IN}
	best_from = 4.0
	best_to = 15.0
	damage = 14.0
	fire_rate = 10.0
	zoom = 1.4
	shots = 40
	reload_time = 2.4
	pace_alone = 1.4
	might_alone = 1.4
	spread = 0.6
	flight_speed = 50.0
	blast_damage = 6.0
	blast_radius = 1.2
	blast_push = 1.5
