extends Node
## Holds everything the player can change, applies it and remembers it.
##
## Only values that differ from the defaults are saved, so better defaults in a
## later version reach everyone who never touched them.

signal changed
## The admin changed something in a match that a friend hosts. It is in use here, but
## the friend has to hear about it.
signal wished(section: String, values: Dictionary)

## Up to version 0.6.0 these did what now has another key. Whoever gave that one away
## keeps the old one.
const KEYS_BEFORE := {dash = "E", latch = "Shift"}
## Nobody else has a say in these, and a match does not depend on them.
const PERSONAL := ["options", "keys", "loadout", "profile"]
## The most frames per second behind the open menu, and while you are in another window.
const MENU_FRAMES := 60
const AWAY_FRAMES := 30

var path := "user://settings.cfg"
## Tests put one of their own here.
var admin: Admin
var options := GameOptions.new()
var keys := KeyBinds.new()
var loadout := Loadout.new()
var profile := Profile.new()
## What you have painted on your figure and your weapons. It has a file of its own.
var paintwork := Paintwork.new()
var tuning := MoveTuning.new()
var rules := MatchRules.new()
## Replays and messages know them by their place in here, so a new one goes to the end.
var guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
	DesertEagle.new(), Karambit.new(), Katana.new(), ButterflyKnife.new(),
	Revolver.new(), BaseballBat.new(),
]
## The same goes for these.
var abilities: Array[Ability] = [
	Grapple.new(), Shockwave.new(), Blink.new(), Rewind.new(),
	Barrier.new(), Swap.new(), Cloak.new(), Overdrive.new(),
	Slipstream.new(),
]
## And for these.
var cards: Array[Card] = [
	DoubleDash.new(), LongBreath.new(), Featherweight.new(), ThickSkin.new(), QuickHands.new(), SpareHands.new(),
	BouncingShots.new(), Vampire.new(), QuickHealer.new(), PartingGift.new(), StickyFeet.new(), Stomp.new(),
	LearnedAbility.new(0, abilities[0], "A line that pulls you where you aim"),
	LearnedAbility.new(1, abilities[1], "Throws everybody near you away"),
	LearnedAbility.new(2, abilities[2], "A jump ahead in no time"),
	LearnedAbility.new(3, abilities[3], "Takes you back to where you just were"),
	LearnedAbility.new(4, abilities[4], "A wall that stops their shots"),
	LearnedAbility.new(5, abilities[5], "You trade places and end up behind them"),
	LearnedAbility.new(6, abilities[6], "Hardly anybody can see you for a while"),
	LearnedAbility.new(7, abilities[7], "Faster feet and hands for a while"),
]
## The order of the menus: first everything that shoots, then the blades.
var guns_then_blades: Array[Gun]:
	get:
		return guns.filter(func(gun: Gun) -> bool: return not gun is Blade)\
				+ guns.filter(func(gun: Gun) -> bool: return gun is Blade)

## The version whose news you have read. Empty after an update from one that had none yet.
var news_read := ""
## The menu keeps these two up to date. They decide how many pictures are worth drawing.
var is_menu_open := false:
	set(on):
		is_menu_open = on
		_limit_frames()
var is_with_friends := false:
	set(on):
		is_with_friends = on
		_limit_frames()

var _is_away := false
## An untouched copy of each kind of values. Exported programs cannot look up
## what a script's defaults were.
var _untouched := {}
## Your own changes, by section, while other values are in use.
var _put_aside := {}
## Those are the ones of a friend whose match you play. Otherwise it is your match, and
## the admin changed something in it.
var _is_led := false
## What the file says about values that only the admin can change. On other PCs they
## have no effect, but they stay in the file.
var _unused := {}
var _is_repainted := false
## The map that each mode was played on last. Abilities, dodgeball and sumo have one that was
## made for them.
var _maps := {
	MatchRules.Mode.GUNS: MatchRules.Map.FIGURE_EIGHT,
	MatchRules.Mode.ABILITIES: MatchRules.Map.YIN_YANG,
	MatchRules.Mode.DODGEBALL: MatchRules.Map.LAUNCH_SITE,
	MatchRules.Mode.CARDS: MatchRules.Map.FIGURE_EIGHT,
	MatchRules.Mode.SUMO: MatchRules.Map.SKY_PILLAR,
	MatchRules.Mode.DESCENT: MatchRules.Map.FIGURE_EIGHT,
}


## Not only when it is ready, because the match picks its map before that.
func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if admin == null:
		admin = Admin.new()
		admin.look_for_key(OS.get_executable_path().get_base_dir())
	var sections := _sections()
	for section: String in sections:
		_load(section, sections[section])
	_load_old_quality()
	_load_news_read()
	_free_chosen_keys()
	loadout.mend(guns, abilities)
	_load_paint()
	_apply()
	_apply_keys()


## A sound that moves gets new volumes in every step of the match. The engine throws the
## old ones away two pictures later, even if its thread that mixes the sounds is still
## reading them, and that crashed the game on an overloaded PC. Waiting for the thread once
## a picture rules it out, and takes next to no time.
func _process(_delta: float) -> void:
	AudioServer.lock()
	AudioServer.unlock()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_is_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_limit_frames()


## Runs ahead of the menu, so Alt+Enter does not also press a button there.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		change(options, &"fullscreen", not options.fullscreen)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	save()


func change(target: Resource, property: StringName, value: Variant) -> void:
	if target.get(property) == value:
		return
	var values := {property: value}
	if target == keys:
		# One key does one thing, so the other actions give it up.
		for other in exported(keys):
			if other.name != property:
				values[other.name] = _without(keys.get(other.name), value)
	elif target == rules and property == &"mode":
		_maps[rules.mode] = rules.map
		values.map = _maps[value]
	change_all(target, values)


func change_all(target: Resource, values: Dictionary) -> void:
	for property: String in values:
		target.set(property, values[property])
	if _put_aside:
		_remember(target, values.keys())
	if target == keys:
		_apply_keys()
	else:
		_apply()
	changed.emit()


## Everything, or only the values with these names.
func reset(target: Resource, names: Array = []) -> void:
	var defaults := {}
	for property in exported(target):
		if names.is_empty() or property.name in names:
			defaults[property.name] = default_of(target, property.name)
	change_all(target, defaults)


func default_of(target: Resource, property: StringName) -> Variant:
	var kind: GDScript = target.get_script()
	if not _untouched.has(kind):
		_untouched[kind] = kind.new()
	return _untouched[kind].get(property)


func is_default(target: Resource, property: StringName) -> bool:
	return target.get(property) == default_of(target, property)


## Every value that is not at its default, by name.
func changes(target: Resource) -> Dictionary:
	var found := {}
	for property in exported(target):
		if not is_default(target, property.name):
			found[property.name] = target.get(property.name)
	return found


## What everybody in an online match has to play by.
func shared_changes() -> Dictionary:
	var found := {}
	for section: String in _shared_sections():
		found[section] = changes(_sections()[section])
	return found


## Plays by a friend's values from now on. Yours are kept, and only they are saved.
func borrow(theirs: Dictionary) -> void:
	_put_own_aside()
	_is_led = true
	_use(theirs)


## Changes what the admin wants while they play in your match. Your own values come
## back when they leave.
func grant(wishes: Dictionary) -> void:
	_put_own_aside()
	var sections := _sections()
	for section: String in _shared_sections():
		var wanted: Variant = wishes.get(section)
		if wanted is Dictionary:
			for property in exported(sections[section]):
				if _fits(property, wanted.get(property.name)):
					sections[section].set(property.name, wanted[property.name])
	_apply()
	changed.emit()


func give_back() -> void:
	if _put_aside:
		var own := _put_aside
		_put_aside = {}
		_is_led = false
		_use(own)


## Looks for the admin's key again, see Admin. Once it is there, what the file says about
## values that only the admin can change counts, too.
func find_admin() -> bool:
	admin.look_again([OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)])
	if not admin.is_here():
		return false
	for section: String in _unused:
		var target: Resource = _sections()[section]
		for property in exported(target):
			var value: Variant = _unused[section].get(property.name)
			if not _fits(property, value):
				continue
			if _put_aside:
				_put_aside[section][property.name] = value
			else:
				target.set(property.name, value)
	_unused.clear()
	_apply()
	changed.emit()
	return true


## The admin's own values, for a match that a friend hosts.
func use_own() -> void:
	for section: String in _put_aside:
		var target: Resource = _sections()[section]
		var wanted := {}
		for property in exported(target):
			var value: Variant = _put_aside[section].get(property.name, default_of(target, property.name))
			if value != target.get(property.name):
				wanted[property.name] = value
		if wanted:
			change_all(target, wanted)


## Everything a match depends on, by section, as it is with these changes. They are copies,
## for looking at another match without changing this one.
func with_values(values: Dictionary) -> Dictionary:
	var copies := {}
	for section: String in _shared_sections():
		copies[section] = _sections()[section].get_script().new()
	_put_into(copies, values)
	return copies


## All cards, with the ones among such copies in place of those in use.
func cards_with(copies: Dictionary) -> Array[Card]:
	var found: Array[Card] = []
	for card in cards:
		found.append(card if card is LearnedAbility else copies.get(card.title.to_lower(), card))
	return found


## You play by the values of a friend who hosts.
func is_led() -> bool:
	return _is_led


## Whether a friend's values are in use here, and all you can do is look at them.
func is_borrowed(target: Resource) -> bool:
	return _is_led and not admin.is_here() and _sections().find_key(target) in _shared_sections()


## Whether you can change this one without being the admin.
func is_for_everybody(property: Dictionary) -> bool:
	return _sections().find_key(property.target) in PERSONAL\
			or (property.target == rules and property.name in MatchRules.FOR_EVERYBODY)


## The values of a resource that can be changed, in the order they are written.
## Each one also knows its export group and the resource it belongs to.
func exported(target: Resource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var group := ""
	for property in target.get_property_list():
		if property.usage & PROPERTY_USAGE_GROUP:
			group = property.name
		elif property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_EDITOR:
			property.group = group
			property.target = target
			found.append(property)
	return found


func save() -> void:
	var file := ConfigFile.new()
	var sections := _sections()
	for section: String in sections:
		_store(file, section, sections[section])
	file.set_value("news", "read", news_read)
	file.save(path)
	if _is_repainted:
		_is_repainted = false
		var paint := FileAccess.open(_paint_file(), FileAccess.WRITE)
		if paint:
			paint.store_buffer(paintwork.to_bytes(Paintwork.MOST_UNPACKED))


func _paint_file() -> String:
	return path.get_basename() + ".paint"


func _load_paint() -> void:
	var saved := Paintwork.from_bytes(FileAccess.get_file_as_bytes(_paint_file()))
	if saved:
		paintwork = saved
	_watch_paint()


func _watch_paint() -> void:
	paintwork.changed.connect(func() -> void: _is_repainted = true)


## What goes where in the file.
func _sections() -> Dictionary:
	var sections := {"options": options, "keys": keys, "loadout": loadout, "profile": profile,
			"movement": tuning, "match": rules}
	for gun in guns:
		sections[gun.title.to_lower()] = gun
	for ability in abilities:
		sections[ability.title.to_lower()] = ability
	for card in cards:
		# Those that give you an ability only have its numbers.
		if not card is LearnedAbility:
			sections[card.title.to_lower()] = card
	return sections


## Everything a match depends on.
func _shared_sections() -> Array:
	return _sections().keys().filter(func(section: String) -> bool: return section not in PERSONAL)


func _put_own_aside() -> void:
	if _put_aside.is_empty():
		_put_aside = shared_changes()


## You changed these while other values are in use.
func _remember(target: Resource, names: Array) -> void:
	var section: Variant = _sections().find_key(target)
	if section not in _shared_sections():
		return
	if _is_led:
		var values := {}
		for title: String in names:
			values[title] = target.get(title)
		wished.emit(section, values)
		return
	# Your own match, so it stays changed after the admin has left.
	for title: String in names:
		if is_default(target, title):
			_put_aside[section].erase(title)
		else:
			_put_aside[section][title] = target.get(title)


func _use(values: Dictionary) -> void:
	var shared := {}
	for section: String in _shared_sections():
		shared[section] = _sections()[section]
	_put_into(shared, values)
	_apply()
	changed.emit()


## Whatever is not among these values goes back to its default.
func _put_into(targets: Dictionary, values: Dictionary) -> void:
	for section: String in targets:
		var target: Resource = targets[section]
		var wanted: Variant = values.get(section)
		for property in exported(target):
			var value: Variant = wanted.get(property.name) if wanted is Dictionary else null
			target.set(property.name, value if _fits(property, value) else default_of(target, property.name))


func _store(file: ConfigFile, section: String, target: Resource) -> void:
	var values: Dictionary = _put_aside.get(section, changes(target))
	for property: String in values:
		file.set_value(section, property, values[property])
	for property: String in _unused.get(section, {}):
		file.set_value(section, property, _unused[section][property])


func _load(section: String, target: Resource) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section(section):
		return
	for property in exported(target):
		var value: Variant = file.get_value(section, property.name, target.get(property.name))
		if not (admin.is_here() or is_for_everybody(property)):
			if file.has_section_key(section, property.name):
				_unused.get_or_add(section, {})[property.name] = value
		elif _fits(property, value):
			target.set(property.name, value)


## Up to version 0.16.0, a single switch turned off what cost the most.
func _load_old_quality() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK and not file.get_value("options", "high_quality", true):
		options.use(GameOptions.Quality.MEDIUM)


## Whoever starts the game for the first time has missed nothing.
func _load_news_read() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		news_read = str(file.get_value("news", "read", ""))
	else:
		news_read = ProjectSettings.get_setting("application/config/version")


## What each choice stands for. They are written as "First:0,Second:1".
static func choice_numbers(property: Dictionary) -> Array:
	return Array(property.hint_string.split(",")).map(func(text: String) -> int: return text.get_slice(":", 1).to_int())


## Whether the menu could have set this value.
func _fits(property: Dictionary, value: Variant) -> bool:
	if typeof(value) != property.type:
		return false
	if property.hint == PROPERTY_HINT_ENUM:
		return value in choice_numbers(property)
	if property.hint == PROPERTY_HINT_RANGE:
		var limits: PackedStringArray = property.hint_string.split(",")
		return value >= limits[0].to_float() - 0.0001 and value <= limits[1].to_float() + 0.0001
	return true


func _apply() -> void:
	AudioServer.set_bus_volume_linear(0, options.volume / 100.0)
	_limit_frames()
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED)
	var window := get_window()
	var is_fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if options.fullscreen and not is_fullscreen:
		window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	elif is_fullscreen and not options.fullscreen:
		window.mode = Window.MODE_WINDOWED
		window.size = DisplayServer.screen_get_usable_rect(window.current_screen).size * 3 / 4
		window.move_to_center()


## Nobody needs many pictures of the menu, and even fewer while they are in another window.
## Friends still have to hear from this game often enough.
func _limit_frames() -> void:
	var most := options.most_frames(DisplayServer.screen_get_refresh_rate(get_window().current_screen))
	if is_menu_open:
		most = mini(most, MENU_FRAMES)
	if _is_away and not is_with_friends:
		most = mini(most, AWAY_FRAMES)
	Engine.max_fps = most


## A new version may bring an action whose key you already use for something else, or
## give one of your keys to another action. Your choice wins.
func _free_chosen_keys() -> void:
	_free_right_mouse()
	var chosen := changes(keys)
	for action: String in chosen:
		for other in exported(keys):
			if not chosen.has(other.name):
				keys.set(other.name, _without(keys.get(other.name), chosen[action]))
	for action: String in KEYS_BEFORE:
		var key: String = KEYS_BEFORE[action]
		if not chosen.has(action) and default_of(keys, action)[0] not in keys.get(action) and is_free(key):
			keys.set(action, PackedStringArray([key]) + keys.get(action))


## Whether nothing that you do is on this key.
func is_free(key: String) -> bool:
	return exported(keys).all(func(action: Dictionary) -> bool: return key not in keys.get(action.name))


## Up to version 0.5 it grabbed walls. So it is in the file of whoever changed the other
## key for that, but not because they want it there instead of the zoom.
func _free_right_mouse() -> void:
	if "right mouse" in keys.latch and not changes(keys).has("zoom"):
		keys.latch = _without(keys.latch, ["right mouse"])
		if keys.latch.is_empty():
			keys.latch = default_of(keys, &"latch")


func _without(names: PackedStringArray, taken: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(names).filter(func(key: String) -> bool: return key not in taken))


func _apply_keys() -> void:
	for property in exported(keys):
		var action: StringName = property.name
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key: String in keys.get(action):
			var event := KeyBinds.event_for(key)
			if event:
				InputMap.action_add_event(action, event)
