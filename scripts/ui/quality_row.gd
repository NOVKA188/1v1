class_name QualityRow
extends HBoxContainer
## The first line of the page Graphics: a few qualities to choose from. Each of them sets
## most of the values below at once. A mix of your own is none of them.

const TEXTS := {
	GameOptions.Quality.LOW: "For a weak PC. It looks plain, and asks for far less of your graphics card",
	GameOptions.Quality.MEDIUM: "As sharp as High, with simple shadows and edges",
	GameOptions.Quality.HIGH: "Everything on. If the game runs slowly, try one of the others",
	-1: "A mix of your own",
}

var _text := Label.new()
var _buttons: Array


func _init() -> void:
	add_theme_constant_override("separation", int(OptionRow.GAP))
	add_child(OptionRow.words("Quality", _text))
	var names := GameOptions.Quality.keys().map(func(title: String) -> String: return title.capitalize())
	var row := OptionRow.choice_buttons(names)
	add_child(row)
	_buttons = row.get_children()
	for quality in _buttons.size():
		_buttons[quality].pressed.connect(_choose.bind(quality))
	# So that the buttons stand where those below do.
	var gap := OptionRow.undo_button()
	gap.disabled = true
	add_child(gap)


func _ready() -> void:
	Settings.changed.connect(_show_choice)
	_show_choice()


func _choose(quality: GameOptions.Quality) -> void:
	Settings.change_all(Settings.options, GameOptions.QUALITIES[quality])


func _show_choice() -> void:
	var chosen := Settings.options.quality()
	_text.text = TEXTS[chosen]
	for quality in _buttons.size():
		_buttons[quality].set_pressed_no_signal(quality == chosen)
