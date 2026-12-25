class_name ButterflyKnife
extends Blade
## A small knife with a handle that folds around the blade. No other blade is as quick, but
## it only reaches those right in front of you, and each hit hurts less.


func _init() -> void:
	title = "Butterfly knife"
	role = "Right in their face. Two quick cuts and a stab."
	attack = "hit"
	trick = "flips it around"
	trick_time = 3.6
	color = Color("e66bff")
	leaves = StabbedBody
	model = preload("res://scenes/guns/butterfly_knife.tscn")
	sound = preload("res://audio/knife_stab.wav")
	draw_sound = preload("res://audio/knife_draw.wav")
	heavy_sound = preload("res://audio/knife_heavy.wav")
	trick_sound = preload("res://audio/knife_flips.wav")
	volume_db = -9.0
	heft = 0.08
	best_from = 0.0
	best_to = 1.8
	damage = 25.0
	fire_rate = 3.0
	heavy_damage = 50.0
	heavy_delay = 0.15
	heavy_pause = 0.7
	reach = 2.0
	push = 1.0
	width = 40.0
	heavy_width = 30.0
