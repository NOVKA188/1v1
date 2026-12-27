class_name Deck
## Says who may get which cards. The cards themselves stand in Settings.

## You choose between so many of them.
const CHOICE := 3


## Different ones that somebody may still get. In the end there may be fewer, or none.
static func deal(cards: Array[Card], held: PackedInt32Array) -> PackedInt32Array:
	var left := range(cards.size()).filter(func(number: int) -> bool: return may_have(cards, held, number))
	left.shuffle()
	return PackedInt32Array(left.slice(0, CHOICE))


## Whether somebody who holds these may get that one on top.
static func may_have(cards: Array[Card], held: PackedInt32Array, number: int) -> bool:
	if cards[number] is LearnedAbility and Perks.of(cards, held).abilities.size() >= Loadout.ABILITIES:
		return false
	return held.count(number) < cards[number].most


## Whether somebody can have come to hold these, for what other games and files say.
static func is_fair(cards: Array[Card], held: PackedInt32Array) -> bool:
	for i in held.size():
		if held[i] not in range(cards.size()) or not may_have(cards, held.slice(0, i), held[i]):
			return false
	return true
