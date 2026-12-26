class_name RocketLauncher
extends Launcher


func _init() -> void:
	title = "Rocket launcher"
	role = "Close to middle range. Aim at their feet, or at your own to fly."
	color = Color("ff5a45")
	leaves = CharredBody
	model = preload("res://scenes/guns/rocket_launcher.tscn")
	shot_model = preload("res://scenes/guns/rocket.tscn")
	sound = preload("res://audio/rocket.wav")
	volume_db = -6.0
	heft = 0.9
	trick_time = 2.1
	trick_sounds = {0.4: OUT, 0.68: TUMBLE, 1.27: SHOT_IN, 1.56: SNAP}
	best_from = 4.0
	best_to = 14.0
	damage = 75.0
	fire_rate = 1.25
	zoom = 1.25
	shots = 4
	loads_singly = true
	loading_sounds = {0.68: SHOT_IN}
	resting_sounds = {0.92: SNAP}
	reload_time = 0.9
	pace_alone = 1.5
	might_alone = 1.5
	flight_speed = 48.0
	blast_damage = 55.0
	blast_radius = 4.0
	blast_push = 10.5
