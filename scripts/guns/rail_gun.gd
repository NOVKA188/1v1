class_name RailGun
extends RayGun


func _init() -> void:
	title = "Rail gun"
	role = "Long range. One exact shot, then a long wait."
	color = Color("c57bff")
	leaves = DissolvedBody
	model = preload("res://scenes/guns/rail_gun.tscn")
	sound = preload("res://audio/rail.wav")
	volume_db = -5.0
	heft = 1.6
	trick_time = 1.55
	trick_sounds = {0.36: preload("res://audio/rail_turn.wav"), 0.93: CAUGHT}
	trick_waits = false
	has_scope = true
	resting_sounds = {0.05: preload("res://audio/charge.wav")}
	best_from = 18.0
	best_to = 80.0
	damage = 60.0
	head_bonus = 1.5
	fire_rate = 0.6
	zoom = 4.0
	shots = 3
	in_a_box = 6
	reload_time = 3.0
	recoil = 2.0
	push = 6.0
	kickback = 3.0
