@abstract
class_name Ability
extends Resource
## What one ability does, in numbers. Every one is a script of its own that fills them in,
## as with guns. There is only one of each for everybody, so whatever is about a single
## fighter goes into an AbilityUse or into their notes.
##
## The game of whoever uses it decides what it does to them and to others. All the other
## games only show it, and so does a replay. They ask Fighter.decides_hits().

const ICON := 24.0

var title := ""
var role := ""
var color := Color.WHITE
## What everybody hears when it begins, and when it is over.
var sound: AudioStream
var end_sound: AudioStream
var volume_db := -8.0
## How much it shakes your own view, from 0 to 1, and how many degrees it widens it for a
## moment.
var heft := 0.0
var rush := 0.0
## It takes you somewhere. The computer wants one that does and one that does not.
var moves_you := false
## Nothing hits you while it goes on, or hardly anybody sees you, or shots fly back as from a
## bat.
var protects := false
var hides := false
var sends_back := false
## The kind of match it is for. You choose two of those for a match with abilities. In any other
## everybody has all that there are for it.
var mode := MatchRules.Mode.ABILITIES

@export_range(0.5, 40.0, 0.5, "suffix:s") var cooldown := 8.0


## What each of its numbers means, for the console.
func help() -> Dictionary:
	return {cooldown = "You can use it again this long after you began to"}


## The numbers that somebody wants to know who has to choose, in a few words.
@abstract func facts() -> String


## Its picture, made of plain shapes: that wide and high, around that place.
func draw_icon(on: CanvasItem, middle: Vector2, size: float, ink: Color) -> void:
	on.draw_set_transform(middle - Vector2.ONE * size * 0.5, 0.0, Vector2.ONE * size / ICON)
	_draw(on, ink)
	on.draw_set_transform(Vector2.ZERO)


## The same on a square that is ICON wide and high.
@abstract func _draw(on: CanvasItem, ink: Color) -> void


## The key went down, and the crosshair points that way. Says where it starts and where it
## goes, and whether there is anything to use it on. Only the game of whoever uses it asks.
func aim(who: Fighter, way: Vector3) -> AbilityUse:
	return AbilityUse.new(who.eyes(), who.eyes() + way)


## What it does at once, in every game. If it only finds out here where it really goes, it
## says so in the use before the others hear of it.
@abstract func start(who: Fighter, use: AbilityUse) -> void


## How many seconds it goes on at most. Without any, there is only the start.
func lasts() -> float:
	return 0.0


## Puts up what can be seen as long as it goes on, and says what that is. A replay that
## begins in the middle of it starts here.
func show(_who: Fighter, _use: AbilityUse) -> Node:
	return null


## One more tick of it, before they move and fire. It can still change what they are about
## to do. Returns false once it is over. Only the game of whoever uses it asks.
func go_on(_who: Fighter, _use: AbilityUse, _move: MoveCommand, _trigger: GunCommand, _delta: float) -> bool:
	return true


## It is over, because of the time or the key, or because whoever used it died.
func stop(_who: Fighter, _use: AbilityUse) -> void:
	pass


## One more tick for somebody who has it with them, whether they use it or not. What it has
## to remember about them goes into the notes, which are empty in every new life.
func watch(_who: Fighter, _notes: Dictionary, _delta: float) -> void:
	pass


## What it remembers about somebody, see watch().
func notes_of(who: Fighter) -> Dictionary:
	return who.uses.notes[who.abilities.find(self)]


## What a hit with it does to somebody, apart from the damage and the push. Their own game
## asks, and so does the one that hit them, because it takes a moment to hear from there.
func touch(_target: Fighter, _hit: Hit) -> void:
	pass
