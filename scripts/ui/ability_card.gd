class_name AbilityCard
extends ChoiceCard
## One ability on the menu's page where you choose two of them.

const PICTURE := Vector2(0.0, 84.0)
const ICON := 58.0

var ability: Ability


func _init(shown: Ability) -> void:
	ability = shown
	super(ability.title, ability.color, ability.role, _picture(), ["{ability_1}", "{ability_2}"] as Array[String])


func _picture() -> Control:
	var frame := Control.new()
	frame.custom_minimum_size = PICTURE
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.draw.connect(func() -> void: ability.draw_icon(frame, frame.size * 0.5, ICON, ability.color))
	return frame


func _is_at(place: int) -> bool:
	return Settings.loadout.abilities[place] == ability.title


func _put_at(place: int) -> void:
	Settings.change(Settings.loadout, &"abilities", Settings.loadout.with_ability(ability.title, place))


func _sum_up() -> String:
	return "%s. Ready again after %s s" % [ability.facts(), Words.number(ability.cooldown)]
