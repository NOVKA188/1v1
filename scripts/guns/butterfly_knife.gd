class_name ButterflyKnife
extends Blade
## A small knife with a handle that folds around the blade. It stabs faster than anything
## else, but only right in front of you, and each stab hurts less.


func _init() -> void:
	title = "Butterfly knife"
	role = "Right in their face. One quick stab after the other."
	attack = "stab"
	trick = "flips it around"
	trick_time = 3.1
	color = Color("e66bff")
	model = preload("res://scenes/guns/butterfly_knife.tscn")
	sound = preload("res://audio/knife_stab.wav")
	draw_sound = preload("res://audio/knife_draw.wav")
	heavy_sound = preload("res://audio/knife_heavy.wav")
	trick_sound = preload("res://audio/knife_flips.wav")
	volume_db = -9.0
	heft = 0.08
	best_from = 0.0
	best_to = 1.7
	damage = 20.0
	fire_rate = 4.5
	heavy_damage = 45.0
	heavy_delay = 0.1
	heavy_pause = 0.6
	reach = 1.9
	push = 1.0
	width = 30.0
	heavy_width = 25.0
