class_name FirstLook
extends Control
## All that the screen shows only later and in a way of its own. Effects.warm_up() lets the
## graphics card see it before a fight, together with what stands in the world.

const CRITICAL := preload("res://scripts/ui/critical.gdshader")


func _ready() -> void:
	var edges := ColorRect.new()
	edges.material = ShaderMaterial.new()
	edges.material.shader = CRITICAL
	edges.size = Vector2.ONE
	add_child(edges)


## It draws a line in another way than a circle or a text.
func _draw() -> void:
	draw_line(Vector2.ZERO, Vector2.ONE, Color.WHITE, 1.0, true)
