class_name Scrawl
extends RefCounted
## Letters out of a few straight lines. If somebody has painted them on a wall in a hurry, none of
## those is quite where it should be.

## The lines of each letter, from point to point: how far to the right and how far up, on a field
## that is four wide and six high.
const LETTERS := {
	"A": "00 26 40,12 32", "B": "33 44 45 36 06 00 30 41 42 33 03", "C": "45 36 16 05 01 10 30 41",
	"D": "00 06 26 44 42 20 00", "E": "46 06 00 40,03 33", "F": "46 06 00,03 33", "G": "45 36 16 05 01 10 30 41 43 23",
	"H": "00 06,40 46,03 43", "I": "00 06", "K": "00 06,46 02,13 40", "L": "06 00 40", "M": "00 06 23 46 40",
	"N": "00 06 40 46", "O": "10 01 05 16 36 45 41 30 10", "P": "00 06 36 45 44 33 03", "Q": "10 01 05 16 36 45 41 30 10,22 40",
	"R": "00 06 36 45 44 33 03,23 40",
	"S": "45 36 16 05 04 13 33 42 41 30 10 01", "T": "06 46,26 20", "U": "06 01 10 30 41 46", "V": "06 20 46",
	"W": "06 10 24 30 46", "Y": "06 23 46,23 20", "9": "10 30 41 45 36 16 05 04 13 43",
}
const HIGH := 6.0
## Between two letters, two words and two rows, in the same measure.
const GAP := 1.5
const SPACE := 2.5
const ROW := 8.0
## How far a point may be from where it should be.
const SHAKES := 0.3


## One line of a letter.
class Line:
	var from := Vector2.ZERO
	var to := Vector2.ZERO


## How wide a text is if its letters are so high.
static func width_of(text: String, high: float) -> float:
	var widest := 0.0
	for row in text.split("\n"):
		widest = maxf(widest, _width(row))
	return widest * high / HIGH


## Its rows are below each other, all of them around the middle of the lowest one. Without any luck
## every line is just where it should be.
static func lines_of(text: String, high: float, chance: RandomNumberGenerator = null) -> Array[Line]:
	var found: Array[Line] = []
	var rows := text.split("\n")
	for i in rows.size():
		var at := Vector2(-_width(rows[i]) * 0.5, (rows.size() - 1 - i) * ROW)
		for letter in rows[i]:
			_write(letter, at, found, chance)
			at.x += _advance(letter)
	for line in found:
		line.from *= high / HIGH
		line.to *= high / HIGH
	return found


static func _write(letter: String, at: Vector2, found: Array[Line], chance: RandomNumberGenerator) -> void:
	for stroke: String in LETTERS.get(letter, "").split(",", false):
		var before := Vector2.INF
		for point in stroke.split(" "):
			var next := at + Vector2(int(point[0]), int(point[1]))
			if chance:
				next += Vector2(chance.randf_range(-SHAKES, SHAKES), chance.randf_range(-SHAKES, SHAKES))
			if before != Vector2.INF:
				var line := Line.new()
				line.from = before
				line.to = next
				found.append(line)
			before = next


static func _width(row: String) -> float:
	var wide := -GAP
	for letter in row:
		wide += _advance(letter)
	return wide


static func _advance(letter: String) -> float:
	return SPACE if letter == " " else (0.0 if letter == "I" else 4.0) + GAP
