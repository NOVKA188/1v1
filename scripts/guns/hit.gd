class_name Hit
extends RefCounted
## One hit on somebody: how much it hurts, where it pushes and who did it.

## See cause().
const NOTHING := -1

var amount := 0.0
var push := Vector3.ZERO
## On the head, from behind with a blade, or with a shot that was somebody else's before.
var is_special := false
## With a gun that has a scope, but without looking through it.
var is_unscoped := false
## No shot killed them, but a place like this. The shooter is then whoever had hit them
## right before, or themselves if nobody had, and there may be no gun.
var place := DeadlyPlace.Kind.NONE
## Or a monster of this kind did it, see MonsterKind. Then the shooter is whoever was hit.
var monster := NOTHING
var shooter: Fighter
var gun: Gun
## The ability that did it, if it was no gun.
var ability: Ability
## Where it came from.
var from := Vector3.ZERO
## In an online match, every game has its own clock. These are the times of the shooter and
## of whoever was hit, as the shooter saw them. Zero means that it was right now.
var clocks := Vector2.ZERO


## With a shot that flew another way until they turned it around.
func is_sent_back() -> bool:
	return is_special and gun is Launcher


## The gun or the ability that did it, as one number for messages and replays. Guns count
## up from 0 and abilities down from -2, by their place in the lists of all there are.
func cause(guns: Array[Gun], abilities: Array[Ability]) -> int:
	return NOTHING - 1 - abilities.find(ability) if ability else guns.find(gun)


## The other way around. It leaves both empty and says false if the number means nothing.
func set_cause(number: int, guns: Array[Gun], abilities: Array[Ability]) -> bool:
	var which := NOTHING - 1 - number
	gun = guns[number] if number in range(guns.size()) else null
	ability = abilities[which] if which in range(abilities.size()) else null
	return gun != null or ability != null


## The kind of dead body that is left of whoever it killed. Abilities throw them away.
func leaves() -> GDScript:
	if place != DeadlyPlace.Kind.NONE:
		return LostBody
	if ability:
		return HurledBody
	return gun.leaves if gun else LimpBody
