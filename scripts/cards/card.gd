@abstract
class_name Card
extends Resource
## A card that somebody may pick after they died. It counts from their next life on, until
## the match is over. Every one is a script of its own that fills in its numbers, as with
## guns. There is only one of each for everybody, and what all the cards of a single fighter
## add up to stands in their Perks.

const ICON := 24.0

var title := ""
var color := Color.WHITE
## Nobody gets it more often than this in a match.
var most := 1


## What it does for you, in a few words, because there is not much time to read them.
@abstract func line() -> String


## What each of its numbers means, for the console.
func help() -> Dictionary:
	return {}


## Puts what it does on top of what the other cards of a fighter do.
@abstract func add_to(perks: Perks) -> void


## Its picture, made of plain shapes: that wide and high, around that place.
func draw_icon(on: CanvasItem, middle: Vector2, size: float, ink: Color) -> void:
	on.draw_set_transform(middle - Vector2.ONE * size * 0.5, 0.0, Vector2.ONE * size / ICON)
	_draw(on, ink)
	on.draw_set_transform(Vector2.ZERO)


## The same on a square that is ICON wide and high.
@abstract func _draw(on: CanvasItem, ink: Color) -> void
