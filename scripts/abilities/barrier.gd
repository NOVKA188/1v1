class_name Barrier
extends Ability
## Raises a wall across your view for a while. It stops shots and people, and you can run,
## hang and jump on it as on any other. Enough damage breaks it.

## Where there is nothing to look at, it rises so many metres ahead, if the floor is not
## further down than this.
const AHEAD := 4.0
const DEEPEST := 6.0
## Steeper than this is no floor.
const FLOOR := 0.7

@export_range(3.0, 40.0, 1.0, "suffix:m") var reach := 12.0
@export_range(1.0, 15.0, 0.5, "suffix:m") var width := 5.0
@export_range(1.0, 8.0, 0.5, "suffix:m") var height := 3.0
@export_range(1.0, 20.0, 0.5, "suffix:s") var seconds := 6.0
@export_range(10.0, 1000.0, 10.0) var strength := 150.0


func _init() -> void:
	title = "Barrier"
	role = "Raises a wall where you look, for cover or to run on"
	color = Color("ffd84d")
	sound = preload("res://audio/wall_up.wav")
	heft = 0.15
	cooldown = 11.0


func help() -> Dictionary:
	return super().merged({
		reach = "How far away it can rise",
		width = "How wide it is",
		height = "How high it is. A jump and one kick off it take you onto 3 m",
		seconds = "It stands for this long",
		strength = "The damage it takes until it breaks",
	})


func facts() -> String:
	return "%s × %s m for %s s, %d damage break it" % [String.num(width, 1), String.num(height, 1),
			String.num(seconds, 1), strength]


func _draw(on: CanvasItem, ink: Color) -> void:
	for row in 3:
		var y := 4.0 + row * 5.8
		var middle := 9.4 if row % 2 else 14.6
		on.draw_rect(Rect2(2.0, y, middle - 2.7, 4.4), ink)
		on.draw_rect(Rect2(middle + 0.7, y, 22.0 - middle - 0.7, 4.4), ink)


## It starts on the floor, and goes to where its other side looks.
func aim(who: Fighter, way: Vector3) -> AbilityUse:
	var eyes := who.eyes()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, who.yaw)
	var met := Trace.line(who, eyes, eyes + way * reach, who, 0.0, false)
	if met.block == null:
		met = Trace.line(who, eyes, eyes + ahead * AHEAD, who, 0.0, false)
	var at := met.point
	if met.normal.y < FLOOR:
		# In front of a wall, not inside it.
		at -= ahead * RaisedWall.THICK
	var below := Trace.line(who, at + Vector3.UP * 0.1, at + Vector3.DOWN * DEEPEST, who, 0.0, false)
	return AbilityUse.new(below.point, below.point + ahead, below.normal.y > FLOOR)


func start(_who: Fighter, _use: AbilityUse) -> void:
	pass


func lasts() -> float:
	return seconds


## It stops at a ceiling.
func show(who: Fighter, use: AbilityUse) -> Node:
	var above := Trace.line(who, use.from + Vector3.UP * 0.1, use.from + Vector3.UP * height, who, 0.0, false)
	var wall := RaisedWall.new(who, use, Vector2(width, above.point.y - use.from.y), strength)
	who.get_parent().add_child(wall)
	return wall


func stop(_who: Fighter, use: AbilityUse) -> void:
	if is_instance_valid(use.sight):
		use.sight.fall(use.landed)
