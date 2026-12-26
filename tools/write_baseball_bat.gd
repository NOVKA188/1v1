extends "res://tools/shaper.gd"
## Shapes the baseball bat from a few numbers and saves the parts, one for each colour. Run
## it after changing a number here:
##   godot --headless --path . -s tools/write_baseball_bat.gd
##
## It is about as long as a real one, 84 cm, and at 6.6 cm just as thick as one may be.

## The hand holds it at 0. From there the thick end goes down and the knob is on top.
const KNOB := 0.075
const END := 0.765
const THICK := 0.033
const THIN := 0.0125
## Where it gets thicker, and where it is as thick as it gets.
const WIDENS := 0.2
const WIDE := 0.47
## The tape around the handle goes down to here, and its turns lie over each other.
const TAPE := 0.225
const TURN := 0.018
const OVERLAP := 0.0014
const SIDES := 32
## The handle is thin, so that this many are enough for it.
const TAPE_SIDES := 16
## The two rings around it, and the cap of its end.
const RINGS: Array[Vector2] = [Vector2(0.435, 0.018), Vector2(0.464, 0.007)]
const CAP := 0.038
const HIGHER := 0.0009


func _initialize() -> void:
	_save(_knob(), "bat_knob")
	_save(_tape(), "bat_tape")
	_save(_barrel(), "bat_barrel")
	_save(_rings(), "bat_rings")
	_save(_cap(), "bat_cap")
	quit()


## Half as thick as it is there.
func _radius(down: float) -> float:
	return lerpf(THIN, THICK, smoothstep(0.0, 1.0, clampf(inverse_lerp(WIDENS, WIDE, down), 0.0, 1.0)))


func _ring(down: float, radius: float, sides := SIDES) -> PackedVector3Array:
	return _oval(Vector3.DOWN * down, Vector3.RIGHT * radius, Vector3.BACK * radius, sides)


func _round(places: Array, sharp: Array[int] = []) -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	for place: Array in places:
		rings.append(_ring(place[0], place[1]))
	_tube(tool, rings, sharp)
	return _finish(tool)


## It keeps the bat from slipping out of the hand.
func _knob() -> ArrayMesh:
	var places: Array = []
	for i in 13:
		var turn := PI * i / 12.0
		places.append([-KNOB + 0.011 - cos(turn) * 0.011, THIN + 0.0125 * sin(turn) ** 0.7])
	places.append([-KNOB + 0.03, THIN])
	return _round(places)


## Wound around the handle, each turn over the one before.
func _tape() -> ArrayMesh:
	var tool := _start()
	var rings: Array[PackedVector3Array] = []
	var from := -KNOB + 0.022
	var steps := roundi((TAPE - from) / 0.003)
	for i in steps + 1:
		var down := lerpf(from, TAPE, float(i) / steps)
		var ring := _ring(down, 1.0, TAPE_SIDES)
		for side in TAPE_SIDES:
			var along := fposmod((down - from) / TURN - float(side) / TAPE_SIDES, 1.0)
			var out := _radius(down) + 0.0012 + OVERLAP * along
			ring[side] = Vector3(ring[side].x * out, ring[side].y, ring[side].z * out)
		rings.append(ring)
	_tube(tool, rings)
	return _finish(tool)


func _barrel() -> ArrayMesh:
	var places: Array = []
	var steps := 40
	for i in steps + 1:
		var down := lerpf(TAPE - 0.004, END - CAP, float(i) / steps)
		places.append([down, _radius(down)])
	return _round(places)


func _rings() -> ArrayMesh:
	var tool := _start()
	for number in RINGS.size():
		var from := RINGS[number].x
		var to := from + RINGS[number].y
		var rings: Array[PackedVector3Array] = []
		for place: Array in [[from, 0.0], [from + 0.0004, HIGHER], [to - 0.0004, HIGHER], [to, 0.0]]:
			rings.append(_ring(place[0], _radius(place[0]) + place[1]))
		_tube(tool, rings, [1, 2], number * 0.5, number * 0.5 + 0.5)
	return _finish(tool)


## Its end is round, with a hollow in the middle.
func _cap() -> ArrayMesh:
	var places: Array = [[END - CAP - 0.0005, THICK], [END - CAP, THICK + HIGHER]]
	for i in 9:
		var turn := PI * 0.5 * i / 8.0
		places.append([END - 0.02 + 0.02 * sin(turn), THICK + HIGHER - 0.017 * (1.0 - cos(turn))])
	places.append([END - 0.001, THICK - 0.021])
	places.append([END - 0.006, THICK - 0.026])
	return _round(places, [1])
