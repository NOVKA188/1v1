class_name ConsoleLine
extends RefCounted
## Understands a line typed into the console. Words like "rail damage" find values,
## "rail damage 80" gives one of them a new value and "reset rail" undoes changes. So does
## "turn health packs off", in any order.

const HINT := "Words find values. \"rail damage 80\" and Enter changes one, \"reset rail\" undoes changes."
const CHANGED := "changed"
const RESET := "reset"
const SET := "set"
const TURN := "turn"
## So many are listed by name if the words fit more than one: the same number of all melee
## weapons.
const LISTED := 4
## Other words for the same thing.
const ALSO := {
	"rail": ["sniper"],
	"karambit": ["melee"],
	"katana": ["melee", "sword"],
	"butterfly": ["melee", "balisong"],
	"baseball": ["melee"],
	"zoom": ["scope"],
	"health": ["hp"],
	"shots": ["ammo"],
	"reveal": ["camping", "quiet", "silent"],
}


## One value that can be found.
class Entry:
	var target: Resource
	var property: Dictionary
	## What it is called, and where it belongs.
	var title := ""
	var group := ""
	var name_words: PackedStringArray
	var words: PackedStringArray

	func value() -> Variant:
		return target.get(property.name)

	func normal() -> Variant:
		return Settings.default_of(target, property.name)

	func is_changed() -> bool:
		return not Settings.is_default(target, property.name)

	func written(which: Variant) -> String:
		return OptionRow.written(property, which)


## The values that the words fit.
var found: Array[Entry] = []
## The new values that Enter gives them.
var orders: Dictionary[Entry, Variant] = {}
## What Enter would do, or what is missing.
var answer := ""
## Nothing can come of this line, whatever is added to it.
var is_wrong := false
## What Enter has done.
var report := ""


## Every value that all players of a match share, in the order of the explanations.
static func all_values() -> Array[Entry]:
	var all: Array[Entry] = []
	for target: Resource in [Settings.rules, Settings.tuning] + Settings.guns + Settings.abilities + Settings.cards:
		var help := help_of(target)
		var properties := Settings.exported(target)
		properties.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return help.keys().find(a.name) < help.keys().find(b.name))
		for property in properties:
			var entry := Entry.new()
			entry.target = target
			entry.property = property
			entry.name_words = property.name.split("_")
			var plain := " ".join(entry.name_words)
			var has_title := target is Gun or target is Ability or target is Card
			entry.title = KeyBinds.capitalised("%s %s" % [target.title, plain] if has_title else plain)
			entry.group = target.title if has_title else property.group
			var kind := "movement" if target is MoveTuning else "cards" if target is Card else ""
			entry.words = ("%s %s %s" % [entry.group.to_lower(), kind, plain]).split(" ", false)
			for word: String in ALSO:
				if word in entry.words:
					entry.words.append_array(ALSO[word])
			all.append(entry)
	return all


static func help_of(target: Resource) -> Dictionary:
	if target is Gun:
		return Gun.HELP
	if target is Ability or target is Card:
		return target.help()
	return MoveTuning.HELP if target is MoveTuning else MatchRules.HELP


## Gives each of these values what it should be. Those of one gun change together.
static func carry_out(wanted: Dictionary[Entry, Variant]) -> void:
	var values: Dictionary[Resource, Dictionary] = {}
	for entry in wanted:
		values.get_or_add(entry.target, {})[entry.property.name] = wanted[entry]
	for target in values:
		Settings.change_all(target, values[target])


func _init(text: String, all: Array[Entry]) -> void:
	# On some keyboards, the key that opens the console leaves an accent for the first letter.
	for sign: String in ["=", "_", ":", "^", "`", "´"]:
		text = text.replace(sign, " ")
	var words := text.to_lower().split(" ", false)
	if words and words[0] in [SET, TURN]:
		words.remove_at(0)
		if words.size() > 1 and words[0] in ["on", "off"]:
			words = words.slice(1) + words.slice(0, 1)
	if words.is_empty():
		found = all
		answer = HINT
	elif words[0] == RESET:
		_read_reset(words.slice(1), all)
	elif _find(words, all):
		_describe(words)
	else:
		_read_order(words, all)


## Writes down what is about to happen, before the old values are gone.
func make_report() -> void:
	var first: Entry = orders.keys()[0]
	report = "%s is %s now. It was %s." % [first.title, first.written(orders[first]), first.written(first.value())]
	if orders.size() > 1:
		report = "%d values are back to normal." % orders.size()


## What was reported is still so.
func is_true() -> bool:
	return orders.keys().all(func(entry: Entry) -> bool: return entry.value() == orders[entry])


# --- Finding --------------------------------------------------------------


## Each word has to begin one of the words of a value.
func _find(words: PackedStringArray, all: Array[Entry]) -> bool:
	found = all.filter(func(entry: Entry) -> bool:
		return Array(words).all(func(word: String) -> bool:
			return _begins(entry.words, word) or (word == CHANGED and entry.is_changed())))
	return not found.is_empty()


static func _begins(words: PackedStringArray, beginning: String) -> bool:
	return Array(words).any(func(word: String) -> bool: return word.begins_with(beginning))


## The one that is meant. "Run speed" also fits the speed of a wall run, but then
## somebody would have said so. And "opponent" is not the start of "opponents".
func _pick(words: PackedStringArray) -> Entry:
	if found.size() == 1:
		return found[0]
	var said := found.filter(func(entry: Entry) -> bool:
		return Array(entry.name_words).all(func(part: String) -> bool:
			return Array(words).any(func(word: String) -> bool:
				return word.length() >= mini(3, part.length()) and part.begins_with(word))))
	if said.size() > 1:
		said = said.filter(func(entry: Entry) -> bool:
			return Array(entry.name_words).all(func(part: String) -> bool: return part in words))
	return said[0] if said.size() == 1 else null


func _describe(words: PackedStringArray) -> void:
	var one := _pick(words)
	if one:
		answer = "%s is %s. It can be %s." % [one.title, one.written(one.value()), _choices(one)]
	else:
		answer = "%d values" % found.size()


# --- Orders ---------------------------------------------------------------


## The words in front name a value, and the rest is what it should be.
func _read_order(words: PackedStringArray, all: Array[Entry]) -> void:
	for count in range(words.size() - 1, 0, -1):
		var names := words.slice(0, count)
		if not _find(names, all):
			continue
		var one := _pick(names)
		if one:
			found = [one]
			_order(one, " ".join(words.slice(count)))
		else:
			answer = _which()
		return
	if words[0] == CHANGED:
		answer = "Nothing is changed there." if words.size() > 1 else "Nothing is changed."
	elif [CHANGED, RESET, SET, TURN].any(func(word: String) -> bool: return word.begins_with(words[0])):
		# They are not done with the word.
		answer = HINT
	else:
		_nothing_fits(words)


func _order(one: Entry, text: String) -> void:
	var value: Variant = _read_value(one, text)
	var stop := ""
	if value is float:
		var limits := OptionRow.limits_of(one.property)
		stop = ", the highest it goes" if value > limits[1] else ", the lowest it goes" if value < limits[0] else ""
		value = clampf(value, limits[0], limits[1])
		if one.property.type == TYPE_INT:
			value = roundi(value)
	if value == null:
		answer = "%s can be %s." % [one.title, _choices(one)]
	elif value == one.value():
		answer = "%s is %s already." % [one.title, one.written(value)]
	else:
		orders[one] = value
		answer = "Enter: %s from %s to %s%s" % [one.title, one.written(one.value()), one.written(value), stop]


func _read_reset(words: PackedStringArray, all: Array[Entry]) -> void:
	if not _find(words, all):
		_nothing_fits(words)
		return
	var one := _pick(words)
	for entry: Entry in [one] if one else found:
		if entry.is_changed():
			orders[entry] = entry.normal()
	if orders.is_empty():
		answer = "Nothing is changed there." if words else "Nothing is changed."
		return
	found.assign(orders.keys())
	if orders.size() == 1:
		answer = "Enter: %s back from %s to %s" % [found[0].title,
				found[0].written(found[0].value()), found[0].written(found[0].normal())]
	else:
		answer = "Enter: %d values back to normal" % orders.size()


func _nothing_fits(words: PackedStringArray) -> void:
	is_wrong = true
	answer = "No value fits \"%s\"." % " ".join(words)


## There is more than one for these words.
func _which() -> String:
	if found.size() <= LISTED:
		return "Which one? %s" % ", ".join(found.map(func(entry: Entry) -> String: return entry.title))
	# A word that some of them have, but not all.
	for entry in found:
		for word in entry.words:
			if entry.group != "Match" and not found.all(func(other: Entry) -> bool: return word in other.words):
				return "That fits %d values. Add a word, like \"%s\"." % [found.size(), word]
	return "That fits %d values." % found.size()


func _choices(entry: Entry) -> String:
	var property := entry.property
	if property.type == TYPE_BOOL:
		return "on or off"
	if property.hint == PROPERTY_HINT_ENUM:
		var names := OptionRow.choices(property)
		return "%s or %s" % [", ".join(names.slice(0, -1)), names[-1]]
	var limits := OptionRow.limits_of(property)
	return "%s to %s" % [entry.written(limits[0]).get_slice(" ", 0), entry.written(limits[1])]


## Null if it makes no sense. A number is on a step of the slider, but may be past its ends.
static func _read_value(entry: Entry, text: String) -> Variant:
	var property := entry.property
	if property.type == TYPE_BOOL:
		if text in ["on", "yes", "true", "1"]:
			return true
		return false if text in ["off", "no", "false", "0"] else null
	if property.hint == PROPERTY_HINT_ENUM:
		var names := Array(OptionRow.choices(property)).map(func(each: String) -> String: return each.to_lower())
		var fitting := names.filter(func(each: String) -> bool: return each.begins_with(text))
		return Settings.choice_numbers(property)[names.find(fitting[0])] if fitting.size() == 1 else null
	var number := text.replace(",", ".").replace(" ", "").rstrip("abcdefghijklmnopqrstuvwxyz%°×/²")
	if not number.is_valid_float():
		return null
	var value := number.to_float()
	var on_step := snappedf(value, OptionRow.limits_of(property)[2])
	# Snapping can leave a tiny rest, and then this would not count as the normal value.
	return value if is_equal_approx(value, on_step) else on_step
