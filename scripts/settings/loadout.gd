class_name Loadout
extends Resource
## What you take into the arena: three guns, in the order of their keys, and one blade.
## You choose them in the menu.

const SIZE := 3

## By their titles, so that a later version can add guns without mixing these up.
@export var guns: PackedStringArray = ["Rifle", "Rocket launcher", "Rail gun"]
@export var blade := "Karambit"


## The same guns with this one in that place. If you already carry it, the two trade
## places.
func with(title: String, place: int) -> PackedStringArray:
	var changed := guns.duplicate()
	var before := changed.find(title)
	if before >= 0:
		changed[before] = changed[place]
	changed[place] = title
	return changed


## The numbers of the guns in a list of everything there is.
func numbers(all: Array[Gun]) -> Array[int]:
	var found: Array[int] = []
	for title in guns:
		found.append(all.find_custom(func(gun: Gun) -> bool: return gun.title == title))
	return found


## The same with the blade, which comes last.
func packed(all: Array[Gun]) -> Array[int]:
	var found := numbers(all)
	found.append(all.find_custom(func(gun: Gun) -> bool: return gun.title == blade))
	return found


## Fills in for whatever makes no sense, as after somebody changed the file.
func mend(all: Array[Gun]) -> void:
	var known: Array[String] = []
	var blades: Array[String] = []
	for gun in all:
		(blades if gun is Blade else known).append(gun.title)
	if blade not in blades:
		blade = Loadout.new().blade
	var chosen: PackedStringArray = []
	for title: String in Array(guns) + Array(Loadout.new().guns):
		if title in known and title not in chosen and chosen.size() < SIZE:
			chosen.append(title)
	guns = chosen
