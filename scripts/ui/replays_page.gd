extends ScrollContainer
## The page of the menu with your last matches, to watch them again.

signal picked(recording: Recording)

const GAP := 10
const HINT := "The last %d matches in which somebody died are kept here."

var game: Match

var _list := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _news := Label.new()


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	for box: VBoxContainer in [_list, _rows]:
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", GAP)
	add_child(_list)
	var top := HBoxContainer.new()
	var hint := Label.new()
	hint.text = HINT % Archive.MOST
	hint.theme_type_variation = &"Dim"
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(hint)
	top.add_child(_button("Show the files", _show_files, &"TextButton"))
	_list.add_child(top)
	_news.theme_type_variation = &"Dim"
	_list.add_child(_news)
	_list.add_child(_rows)
	visibility_changed.connect(_fill)


func _fill() -> void:
	if not is_visible_in_tree():
		return
	for old in _rows.get_children():
		old.free()
	_news.text = ""
	if Archive.is_worth_it(game.recorder.recording):
		_rows.add_child(_row_for_now(game.recorder.recording))
	for entry in Archive.entries():
		_rows.add_child(_row(entry))
	if _rows.get_child_count() == 0:
		_news.text = "There is nothing yet. Play a match first."
	_news.visible = _news.text != ""


func _row_for_now(recording: Recording) -> Control:
	return _line(Archive.about(recording), "This match so far", [_button("Watch", picked.emit.bind(recording))])


func _row(entry: Archive.Entry) -> Control:
	return _line(entry, _when(entry.began), [
		_button("Delete", _throw_away.bind(entry), &"TextButton"), _button("Watch", _watch.bind(entry))])


## Who had how many points, and below that where and when.
func _line(entry: Archive.Entry, when: String, buttons: Array[Button]) -> Control:
	var box := PanelContainer.new()
	box.theme_type_variation = &"Box"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", GAP * 2)
	words.add_child(names)
	for player in entry.players:
		var label := Label.new()
		label.text = "%s %d" % [player.title, player.points]
		label.modulate = Seat.text_color(Seat.COLORS[player.seat])
		names.add_child(label)
	var note := Label.new()
	note.theme_type_variation = &"Dim"
	note.text = "%s, %s, %s minutes" % [when, String(MatchRules.Map.find_key(entry.map)).capitalize(),
			Timeline.clock(entry.seconds * Recording.SECOND)]
	words.add_child(note)
	for button in buttons:
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(button)
	return box


func _button(text: String, pressed: Callable, kind := &"") -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = kind
	button.pressed.connect(pressed)
	return button


func _watch(entry: Archive.Entry) -> void:
	var recording := Archive.bring(entry.path)
	if recording:
		picked.emit(recording)
	else:
		_news.text = "That file is broken."
		_news.visible = true


func _throw_away(entry: Archive.Entry) -> void:
	Archive.throw_away(entry.path)
	_fill()


func _show_files() -> void:
	DirAccess.make_dir_recursive_absolute(Archive.folder)
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(Archive.folder))


## The way people say it.
static func _when(began: int) -> String:
	var then := Time.get_datetime_dict_from_unix_time(began + Archive.time_zone())
	var days := _day(int(Time.get_unix_time_from_system())) - _day(began)
	var day := "%d-%02d-%02d" % [then.year, then.month, then.day]
	if days == 0:
		day = "Today"
	elif days == 1:
		day = "Yesterday"
	return "%s at %d:%02d" % [day, then.hour, then.minute]


## Counts the days since 1970, as they are here.
static func _day(time: int) -> int:
	return (time + Archive.time_zone()) / 86400
