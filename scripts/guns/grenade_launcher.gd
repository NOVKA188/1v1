class_name GrenadeLauncher
extends Launcher


func _init() -> void:
	title = "Grenade launcher"
	role = "Around corners. Bounces to where they hide."
	color = Color("8fdc4a")
	leaves = HurledBody
	model = preload("res://scenes/guns/grenade_launcher.tscn")
	shot_model = preload("res://scenes/guns/grenade.tscn")
	sound = preload("res://audio/grenade.wav")
	volume_db = -6.0
	heft = 0.6
	trick_time = 2.2
	trick_sounds = {0.5: preload("res://audio/drum_run.wav")}
	best_from = 5.0
	best_to = 16.0
	damage = 95.0
	fire_rate = 1.9
	zoom = 1.25
	shots = 4
	loads_singly = true
	loading_sounds = {0.72: SHOT_IN}
	resting_sounds = {0.4: SNAP}
	reload_time = 0.75
	pace_alone = 1.6
	might_alone = 1.7
	flight_speed = 24.0
	drop = 25.0
	fuse = 1.0
	lift = 5.0
	blast_damage = 85.0
	blast_radius = 5.0
	blast_push = 10.0
