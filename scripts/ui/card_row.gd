class_name CardRow
extends Control
## The cards that somebody has picked, as little pictures next to each other.

const BOX := 30.0
const GAP := 5.0
## The latest one jumps up a little for a moment.
const POP := 0.35
const POP_SECONDS := 0.3

## Whose they are. Nobody's as long as it is null.
var who: Fighter
## The first one is on the right, and further rows are above it.
@export var is_mirrored := false
## Abilities have signs of their own, where you see your own ones.
var with_abilities := true

var _shown := PackedInt32Array()
var _pop := 0.0


func _process(delta: float) -> void:
	var cards := who.cards if is_instance_valid(who) else PackedInt32Array()
	if cards != _shown:
		_pop = 1.0 if cards.size() == _shown.size() + 1 else 0.0
		_shown = cards
		custom_minimum_size.y = BOX if _kinds() else 0.0
		queue_redraw()
	elif _pop > 0.0:
		_pop = move_toward(_pop, 0.0, delta / POP_SECONDS)
		queue_redraw()


## Each one once, in the order in which they came.
func _kinds() -> Array[int]:
	var kinds: Array[int] = []
	for card in _shown:
		if card not in kinds and (with_abilities or not who.deck[card] is LearnedAbility):
			kinds.append(card)
	return kinds


func _draw() -> void:
	var kinds := _kinds()
	var columns := maxi(floori((size.x + GAP) / (BOX + GAP)), 1)
	for i in kinds.size():
		var place := Vector2(i % columns, i / columns) * (BOX + GAP)
		var at := Vector2(size.x - BOX - place.x, size.y - BOX - place.y) if is_mirrored else place
		var grown := BOX * POP * _pop * 0.5 if kinds[i] == _shown[-1] else 0.0
		SignPainter.card(self, Rect2(at, Vector2(BOX, BOX)).grow(grown), who.deck[kinds[i]], _shown.count(kinds[i]))
