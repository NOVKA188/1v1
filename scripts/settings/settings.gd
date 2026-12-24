extends Node
## Holds everything the player can change, applies it and remembers it.
##
## Only values that differ from the defaults are saved, so better defaults in a
## later version reach everyone who never touched them.

signal changed

var path := "user://settings.cfg"
var options := GameOptions.new()
var keys := KeyBinds.new()
var tuning := MoveTuning.new()
var rules := MatchRules.new()
## In the order of their keys.
var guns: Array[Gun] = [
	Rifle.new(), Shotgun.new(), RocketLauncher.new(),
	RailGun.new(), GrenadeLauncher.new(), PlasmaGun.new(),
]

## An untouched copy of each kind of values. Exported programs cannot look up
## what a script's defaults were.
var _untouched := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var sections := _sections()
	for section: String in sections:
		_load(section, sections[section])
	_free_chosen_keys()
	_apply()
	_apply_keys()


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
	change_all(target, values)


func change_all(target: Resource, values: Dictionary) -> void:
	for property: String in values:
		target.set(property, values[property])
	if target == keys:
		_apply_keys()
	else:
		_apply()
	changed.emit()


func reset(target: Resource) -> void:
	var defaults := {}
	for property in exported(target):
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
	file.save(path)


## What goes where in the file.
func _sections() -> Dictionary:
	var sections := {"options": options, "keys": keys, "movement": tuning, "match": rules}
	for gun in guns:
		sections[gun.title.to_lower()] = gun
	return sections


func _store(file: ConfigFile, section: String, target: Resource) -> void:
	var values := changes(target)
	for property: String in values:
		file.set_value(section, property, values[property])


func _load(section: String, target: Resource) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section(section):
		return
	for property in exported(target):
		var value: Variant = file.get_value(section, property.name, target.get(property.name))
		if typeof(value) != property.type:
			continue
		if property.hint == PROPERTY_HINT_ENUM and value not in range(property.hint_string.split(",").size()):
			continue
		target.set(property.name, value)


func _apply() -> void:
	AudioServer.set_bus_volume_linear(0, options.volume / 100.0)
	Engine.max_fps = int(options.frame_limit)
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


## A new version may bring an action whose key you already use for something else.
## Your choice wins.
func _free_chosen_keys() -> void:
	var chosen := changes(keys)
	for action: String in chosen:
		for other in exported(keys):
			if not chosen.has(other.name):
				keys.set(other.name, _without(keys.get(other.name), chosen[action]))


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
	# Without this, a mistake could lock you out of the menu.
	InputMap.action_add_event(&"menu", KeyBinds.event_for("Escape"))
