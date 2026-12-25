class_name Katana
extends Blade
## A long sword. It hits harder than the other blades, reaches further and gets whoever is
## anywhere in front, but between two of its wide cuts there is time to get away.


func _init() -> void:
	title = "Katana"
	role = "Keeps people at a distance. Wide, hard cuts, one at a time."
	attack = "cut"
	trick = "shows both sides"
	trick_time = 4.2
	color = Color("ff3345")
	leaves = Halves
	model = preload("res://scenes/guns/katana.tscn")
	sound = preload("res://audio/katana_cut.wav")
	draw_sound = preload("res://audio/katana_draw.wav")
	ready_sound = preload("res://audio/katana_ready.wav")
	heavy_sound = preload("res://audio/katana_heavy.wav")
	trick_sound = preload("res://audio/katana_show.wav")
	volume_db = -10.0
	heft = 0.3
	best_from = 0.0
	best_to = 2.7
	damage = 45.0
	fire_rate = 1.3
	heavy_damage = 90.0
	heavy_delay = 0.35
	heavy_pause = 1.3
	reach = 2.9
	push = 3.0
	width = 55.0
	heavy_width = 40.0
