class_name Karambit
extends Blade
## A curved blade with a ring for the finger. It is good at everything a blade can do, and
## the one you have until you choose another.


func _init() -> void:
	title = "Karambit"
	role = "Within arm's reach. Quick slashes, a bit of everything."
	color = Color("ff6bb0")
	leaves = SlicedBody
	model = preload("res://scenes/guns/karambit.tscn")
	sound = preload("res://audio/slash.wav")
	draw_sound = preload("res://audio/draw_blade.wav")
	heavy_sound = preload("res://audio/slash_heavy.wav")
	trick_sound = preload("res://audio/twirl.wav")
	volume_db = -9.0
	heft = 0.12
	best_from = 0.0
	best_to = 2.2
	damage = 30.0
	fire_rate = 2.5
