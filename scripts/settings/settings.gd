extends Node
## Holds everything the player can change, applies it and remembers it.
##
## Only values that differ from the defaults are saved, so better defaults in a
## later version reach everyone who never touched them.

signal changed

var path := "user://settings.cfg"
var options := GameOptions.new()
var tuning := MoveTuning.new()


func _ready() -> void:
	_load("options", options)
	_load("movement", tuning)
	_apply()
	get_window().size_changed.connect(_notice_fullscreen)


func _exit_tree() -> void:
	save()


func change(target: Resource, property: StringName, value: Variant) -> void:
	if target.get(property) == value:
		return
	target.set(property, value)
	_apply()
	changed.emit()


func change_all(target: Resource, values: Dictionary) -> void:
	for property: String in values:
		target.set(property, values[property])
	_apply()
	changed.emit()


func reset(target: Resource) -> void:
	var defaults := {}
	for property in exported(target):
		defaults[property.name] = default_of(target, property.name)
	change_all(target, defaults)


func default_of(target: Resource, property: StringName) -> Variant:
	return (target.get_script() as Script).get_property_default_value(property)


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
## Each one also names the export group it belongs to.
func exported(target: Resource) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var group := ""
	for property in target.get_property_list():
		var usage: int = property.usage
		if usage & PROPERTY_USAGE_CATEGORY:
			group = ""
		elif usage & PROPERTY_USAGE_GROUP:
			group = property.name
		elif usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			property.group = group
			found.append(property)
	return found


func save() -> void:
	var file := ConfigFile.new()
	_store(file, "options", options)
	_store(file, "movement", tuning)
	file.save(path)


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
		if typeof(value) == property.type:
			target.set(property.name, value)


func _apply() -> void:
	AudioServer.set_bus_volume_linear(0, options.volume / 100.0)
	Engine.max_fps = int(options.frame_limit)
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED)
	if options.fullscreen != _is_fullscreen():
		get_window().mode = Window.MODE_FULLSCREEN if options.fullscreen else Window.MODE_WINDOWED


## Keeps the option right when the window is switched with F11 or Alt+Enter.
func _notice_fullscreen() -> void:
	if options.fullscreen != _is_fullscreen():
		options.fullscreen = _is_fullscreen()
		changed.emit()


func _is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
