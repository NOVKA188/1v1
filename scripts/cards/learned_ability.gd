class_name LearnedAbility
extends Card
## Gives you one of the abilities, for the same keys as in a match with those. It has no
## numbers but those of the ability itself.

## Its place in the list of all abilities.
var number := 0

var _ability: Ability
var _line := ""


func _init(which: int, ability: Ability, says: String) -> void:
	number = which
	title = ability.title
	color = ability.color
	_ability = ability
	_line = says


func line() -> String:
	return _line


func add_to(perks: Perks) -> void:
	perks.abilities.append(number)


func _draw(on: CanvasItem, ink: Color) -> void:
	_ability._draw(on, ink)
