class_name Burden
extends Gun
## Something that takes both hands. It is held like a gun, but nobody can fire it, and the real
## ones have to wait until it is put down. So far there is only one: a fuse from the floors below.


func _init() -> void:
	title = "Fuse"
	color = Color("ffb52e")
	model = preload("res://scenes/guns/fuse.tscn")
	shots = 1


func shoot(_shooter: Fighter, _eyes: Vector3, _aim: Vector3, _number: int) -> void:
	pass
