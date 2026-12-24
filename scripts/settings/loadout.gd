class_name Loadout
extends Resource
## The guns you take into the arena, in the order of their keys. You choose them in
## the menu. The karambit always comes along and does not count.

const SIZE := 3

## By their titles, so that a later version can add guns without mixing these up.
@export var guns: PackedStringArray = ["Rifle", "Rocket launcher", "Rail gun"]


## The same guns with this one in that place. If you already carry it, the two trade
## places.
func with(title: String, place: int) -> PackedStringArray:
	var changed := guns.duplicate()
	var before := changed.find(title)
	if before >= 0:
		changed[before] = changed[place]
	changed[place] = title
	return changed


## Their numbers in a list of all guns.
func numbers(all: Array[Gun]) -> Array[int]:
	var found: Array[int] = []
	for title in guns:
		found.append(all.find_custom(func(gun: Gun) -> bool: return gun.title == title))
	return found


## Fills in for whatever makes no sense, as after somebody changed the file.
func mend(all: Array[Gun]) -> void:
	var known: Array[String] = []
	for gun in all:
		if not gun is Karambit:
			known.append(gun.title)
	var chosen: PackedStringArray = []
	for title: String in Array(guns) + Array(Loadout.new().guns):
		if title in known and title not in chosen and chosen.size() < SIZE:
			chosen.append(title)
	guns = chosen
