class_name Loadout
extends Resource
## What you take into the arena: three guns, in the order of their keys, and one blade. A
## match with abilities leaves you only the first gun, but gives you two of those as well.
## You choose all of them in the menu. In dodgeball and sumo everybody has the same: a bat, and
## in dodgeball the ability that is made for it. Cards come on top of this.

const SIZE := 3
const ABILITIES := 2

## By their titles, so that a later version can add guns without mixing these up.
@export var guns: PackedStringArray = ["Rifle", "Rocket launcher", "Rail gun"]
@export var blade := "Karambit"
@export var abilities: PackedStringArray = ["Grapple", "Shockwave"]


## The same guns with this one in that place. If you already carry it, the two trade
## places.
func with(title: String, place: int) -> PackedStringArray:
	return _put_in(guns, title, place)


func with_ability(title: String, place: int) -> PackedStringArray:
	return _put_in(abilities, title, place)


func _put_in(some: PackedStringArray, title: String, place: int) -> PackedStringArray:
	var changed := some.duplicate()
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


## All that anybody takes into a match of dodgeball or sumo.
static func only_a_bat(all: Array[Gun]) -> Array[int]:
	var bat: Array[int] = [all.find_custom(func(gun: Gun) -> bool: return gun is BaseballBat)]
	return bat


## Those you take into a match of that kind, and the blade, which comes last.
func packed(all: Array[Gun], mode := MatchRules.Mode.GUNS) -> Array[int]:
	if mode in [MatchRules.Mode.DODGEBALL, MatchRules.Mode.SUMO]:
		return only_a_bat(all)
	var found := numbers(all)
	if mode == MatchRules.Mode.ABILITIES:
		found.resize(1)
	found.append(all.find_custom(func(gun: Gun) -> bool: return gun.title == blade))
	return found


## The numbers of the abilities you take into a match of that kind, in a list of all there are.
func equipped(all: Array[Ability], mode: MatchRules.Mode) -> Array[int]:
	if mode != MatchRules.Mode.ABILITIES:
		return made_for(mode, all)
	var found: Array[int] = []
	for title in abilities:
		found.append(all.find_custom(func(ability: Ability) -> bool: return ability.title == title))
	return found


## The numbers of all the abilities that there are for a match of that kind.
static func made_for(mode: MatchRules.Mode, all: Array[Ability]) -> Array[int]:
	var found: Array[int] = []
	for i in all.size():
		if all[i].mode == mode:
			found.append(i)
	return found


## Fills in for whatever makes no sense, as after somebody changed the file.
func mend(all: Array[Gun], all_abilities: Array[Ability]) -> void:
	var known: Array[String] = []
	var blades: Array[String] = []
	for gun in all:
		(blades if gun is Blade else known).append(gun.title)
	if blade not in blades:
		blade = Loadout.new().blade
	guns = _without_nonsense(guns, Loadout.new().guns, known)
	abilities = _without_nonsense(abilities, Loadout.new().abilities,
			made_for(MatchRules.Mode.ABILITIES, all_abilities).map(func(i: int) -> String: return all_abilities[i].title))


## As many as there are to start with, all different, and only what is known.
func _without_nonsense(chosen: PackedStringArray, otherwise: PackedStringArray, known: Array) -> PackedStringArray:
	var good: PackedStringArray = []
	for title: String in Array(chosen) + Array(otherwise):
		if title in known and title not in good and good.size() < otherwise.size():
			good.append(title)
	return good
