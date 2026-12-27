extends "res://tests/test_case.gd"
## Plays matches with cards in the real game: who gets to pick, with which keys, and what
## everybody sees of it.

const Level := MatchRules.Opponent
const CARDS := MatchRules.Mode.CARDS
const THICK_SKIN := 3
const VAMPIRE := 7
const GRAPPLE := 12

var _game: Variant
var _player: Variant
var _settings: Variant
var _hud: Variant


func prepare() -> void:
	_settings = tree.root.get_node("Settings")
	_settings.rules.opponent = Level.TARGET
	_settings.rules.kills_to_win = 20
	_settings.rules.mode = CARDS
	_settings.options.killcam = false
	_game = load("res://scenes/main.tscn").instantiate()
	stage.add_child(_game)
	_player = _game.get_node("Player")
	_hud = _game.get_node("Hud")
	await _wait(0.2)


# --- Who gets to pick -----------------------------------------------------


func test_whoever_dies_picks_one_of_three_cards_and_keeps_it() -> void:
	await _begin()
	_check(_player.offer.is_empty() and _player.cards.is_empty(), "everybody starts without any")
	for times in 3:
		_beat(_player, _game.rival())
		_check(_player.offer.size() == Deck.CHOICE and Deck.is_fair(_settings.cards, _player.cards + _player.offer.slice(0, 1)),
				"there are three to choose from (%s)" % _player.offer)
		var wanted: int = _player.offer[1]
		await _wait(0.6)
		await _tap("gun_2")
		_check(_player.offer.is_empty() and _player.cards.size() == times + 1 and _player.cards[-1] == wanted, "the second key takes the second one")
		_check(_player.down, "which does not bring you back by itself")
		await _come_back()
		_check(_player.cards.size() == times + 1 and _player.health == _player.most_health(), "it is there in your next life")


func test_you_get_none_in_other_modes() -> void:
	for mode: MatchRules.Mode in [MatchRules.Mode.GUNS, MatchRules.Mode.ABILITIES, MatchRules.Mode.DODGEBALL, MatchRules.Mode.SUMO]:
		await _begin(Level.TARGET, mode)
		_beat(_player, _game.rival())
		_check(_player.offer.is_empty() and not _choice().visible, "%s has nothing to choose" % MatchRules.Mode.find_key(mode))


func test_alone_and_in_a_duel_your_own_fault_is_enough() -> void:
	await _begin()
	_beat(_player, _player)
	_check(_player.offer.size() == Deck.CHOICE, "they got the point, so you get a card")
	await _begin(Level.NONE)
	_beat(_player, _player)
	_check(_player.offer.size() == Deck.CHOICE, "alone, that is how you try them out")
	await _begin(Level.TARGET, CARDS, 2)
	_beat(_player, _player)
	_check(_player.offer.is_empty(), "with three of you, a jump into the lava is not worth one")
	await _come_back()
	_beat(_player, _game.rival())
	_check(_player.offer.size() == Deck.CHOICE, "but somebody else is")


func test_the_last_kill_deals_nothing() -> void:
	_settings.rules.kills_to_win = 2
	await _begin()
	_beat(_player, _game.rival())
	await _come_back()
	_beat(_player, _game.rival())
	_check(_game.is_over() and _player.offer.is_empty() and not _choice().visible, "there is no next life in this match")
	_settings.rules.kills_to_win = 20


func test_whoever_still_chooses_when_the_match_ends_gets_nothing() -> void:
	_settings.rules.kills_to_win = 1
	await _begin(Level.TARGET, CARDS, 2)
	_player.offer = PackedInt32Array([0, 1, 2])
	await _wait(0.05)
	_check(_choice().visible, "you are about to pick one")
	var others: Array = _game.others()
	_beat(others[0], others[1])
	await _wait(0.05)
	_check(_player.offer.is_empty() and _player.cards.is_empty() and not _choice().visible, "but it is over")
	_settings.rules.kills_to_win = 20


func test_a_new_match_starts_without_cards() -> void:
	await _begin()
	_player.cards = PackedInt32Array([THICK_SKIN, VAMPIRE])
	_player.offer = PackedInt32Array([0, 1, 2])
	_near(_player.most_health(), 100.0 + _settings.cards[THICK_SKIN].more_health, 0.01, "health with a thick skin")
	_game.restart()
	_check(_player.cards.is_empty() and _player.offer.is_empty() and _player.health == 100.0, "everybody is as they were")
	_player.cards = PackedInt32Array([THICK_SKIN])
	_settings.change(_settings.rules, &"mode", MatchRules.Mode.GUNS)
	_check(_player.cards.is_empty() and _player.most_health() == 100.0, "another mode begins without them, too")


# --- How you pick ---------------------------------------------------------


func test_you_choose_before_you_come_back() -> void:
	await _begin()
	_beat(_player, _game.rival())
	_near(_player.down_left, _settings.rules.respawn_after + MatchRules.TO_READ, 0.01, "there is time to read, seconds")
	await _wait(Fighter.RESPAWN_TIME)
	await _tap("jump")
	_check(_player.down and _player.offer.size() == Deck.CHOICE, "a jump does not take you back without a card")
	await _tap("gun_1")
	_check(_player.cards.size() == 1, "first you pick")
	await _tap("jump")
	_check(not _player.down, "then it does")


func test_whoever_cannot_decide_gets_any_of_them() -> void:
	await _begin()
	_beat(_player, _game.rival())
	var offered: PackedInt32Array = _player.offer
	await _wait(_settings.rules.respawn_after + MatchRules.TO_READ + 0.2)
	_check(not _player.down and _player.offer.is_empty(), "the time is over")
	_check(_player.cards.size() == 1 and _player.cards[0] in offered, "one of the three is yours all the same")


func test_the_keys_only_pick_when_they_are_meant_to() -> void:
	await _begin()
	_beat(_player, _game.rival())
	await _tap("gun_1")
	_check(_player.cards.is_empty(), "right after you died you only wanted another gun")
	await _wait(0.6)
	_player.hands_off = true
	await _tap("gun_1")
	_check(_player.cards.is_empty(), "in the menu you do something else")
	_player.hands_off = false
	await _tap("gun_3")
	_check(_player.cards.size() == 1, "now it is yours")
	var held: int = _player.guns.current
	await _tap("gun_1")
	_check(_player.cards.size() == 1 and _player.guns.current == held, "and only one of them")


func test_an_ability_you_learn_has_a_key_and_a_sign() -> void:
	await _begin()
	var signs: Array = _hud.get_node("Screen/Abilities").get_children()
	_check(_player.equipped.is_empty() and _player.carried.size() == 4, "you begin with three guns and a blade")
	_beat(_player, _game.rival())
	_player.offer = PackedInt32Array([GRAPPLE])
	await _wait(0.6)
	await _tap("gun_1")
	await _come_back()
	await _wait(0.05)
	_check(_player.equipped == [0] and _player.carried.size() == 4, "now there is a grapple as well")
	_check(signs.filter(func(sign: Control) -> bool: return sign.is_visible_in_tree()).size() == 1, "with its sign")
	_player.held_left = 0.0
	await _tap("ability_1")
	_check(_player.uses.share_left(0) > 0.0, "and its key")


# --- What everybody sees --------------------------------------------------


func test_the_screen_shows_what_there_is_to_choose() -> void:
	await _begin()
	var sight: Control = _hud.get_node("%Sight")
	_check(not _choice().visible and sight.is_visible_in_tree(), "nothing of it while you fight")
	_beat(_player, _game.rival())
	await _wait(0.3)
	_check(_choice().visible and _choice()._shown == _player.offer, "it is there when you are down")
	_check(not sight.is_visible_in_tree(), "and the rest makes room")
	await _wait(0.3)
	var wanted: int = _player.offer[2]
	await _tap("gun_3")
	_check(_choice().visible and _choice()._shown[_choice()._taken] == wanted, "what you took stays for a while")
	await _come_back()
	await _wait(0.05)
	_check(not _choice().visible and sight.is_visible_in_tree(), "until you are back")


## Every one of them has to say what it does in the little room there is.
func test_every_card_fits_into_its_box() -> void:
	var font: Font = _choice().get_theme_font("font", "HudSmall")
	for card: Card in _settings.cards:
		var room: float = _choice().BOX.x - _choice().ICON - _choice().EDGE * 2.5
		var title := font.get_string_size(card.title, HORIZONTAL_ALIGNMENT_LEFT, -1, _choice().TITLE).x
		_check(title <= room, "%s is %.0f of %.0f pixels wide" % [card.title, title, room])
		var rows := font.get_multiline_string_size(card.line(), HORIZONTAL_ALIGNMENT_LEFT, room, _choice().LETTERS).y
		_check(rows <= font.get_height(_choice().LETTERS) * 2.0 + 1.0, "\"%s\" takes no more than two lines" % card.line())


func test_you_always_see_your_cards_and_with_tab_those_of_everybody() -> void:
	await _begin()
	var row: CardRow = _hud.get_node("%Sight").get_node("%Cards")
	var them: Fighter = _game.rival()
	_player.cards = PackedInt32Array([THICK_SKIN, GRAPPLE, THICK_SKIN, VAMPIRE])
	them.cards = PackedInt32Array([GRAPPLE])
	await _wait(0.05)
	_check(row._kinds() == [THICK_SKIN, VAMPIRE], "yours stand next to your health, but the abilities have a sign already")
	Input.action_press("scores")
	await _wait(0.1)
	var lines: Array = _hud.get_node("%Board")._lines
	_check(lines[0].cards.who == _player and lines[0].cards._kinds() == [THICK_SKIN, GRAPPLE, VAMPIRE], "the board has all of them")
	_check(lines[1].cards.who == them and lines[1].cards._kinds() == [GRAPPLE], "and theirs")
	Input.action_release("scores")
	_game.restart()
	Input.action_press("scores")
	await _wait(0.1)
	_check(not lines[0].cards.visible and not lines[1].cards.visible, "with nothing to show there is no room for it")
	Input.action_release("scores")
	await _wait(0.1)


func test_the_killcam_shows_the_cards_of_whoever_got_you() -> void:
	_settings.options.killcam = true
	await _begin()
	var killcam: Variant = _game.get_node("Killcam")
	_game.rival().cards = PackedInt32Array([VAMPIRE, GRAPPLE])
	_player.cards = PackedInt32Array([THICK_SKIN])
	await _wait(3.0)
	_beat(_player, _game.rival())
	await _wait(_player.down_left - 2.5)
	_check(killcam.is_on() and _choice().visible, "you see how they did it, and choose")
	var row: CardRow = killcam._sight.get_node("%Cards")
	_check(row._kinds() == [VAMPIRE, GRAPPLE], "what they have is next to their health, with the abilities")
	var hint: Label = killcam.get_node("%Hint")
	_check(hint.text.begins_with("Pick a card"), "nothing promises that you can be back already (%s)" % hint.text)
	await _tap("gun_1")
	await _wait(0.05)
	_check("back now" in hint.text, "before you have one (%s)" % hint.text)
	await _come_back()
	_settings.options.killcam = false


# --- The computer ---------------------------------------------------------


func test_the_computer_picks_a_card_when_it_comes_back() -> void:
	await _begin(Level.EASY)
	var them: Fighter = _game.rival()
	var feed: Control = _hud.get_node("Screen/KillFeed")
	for times in 2:
		_beat(them, _player)
		_check(them.offer.size() == Deck.CHOICE and them.cards.size() == times, "they get three to choose from")
		feed.clear()
		await _wait(them.down_left + 0.05)
		_check(them.offer.is_empty() and them.cards.size() == times + 1, "and are back with one of them")
		_check(feed.lines.size() == 1 and feed.lines[0] is PickLine, "you hear which one it is")
		var said: Array = feed.lines[0].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		_check(said == ["Easy", _settings.cards[them.cards[-1]].title], "that is what it says: %s" % [said])
	_check(them.health == them.most_health(), "with all the health that leaves them")
	await _begin(Level.EASY)
	_check(_game.rival().cards.is_empty(), "a new match starts without")


func test_a_dummy_and_a_target_stay_as_they_are() -> void:
	for level: Level in [Level.DUMMY, Level.TARGET]:
		await _begin(level)
		_beat(_game.rival(), _player)
		_check(_game.rival().offer.is_empty(), "%s gets nothing" % Level.find_key(level))


# --- Helpers --------------------------------------------------------------


## A new match in which nobody can do anything before a minute is over, apart from dying.
func _begin(level := Level.TARGET, mode := CARDS, opponents := 1) -> void:
	_settings.rules.mode = mode
	_settings.rules.opponents = opponents
	_settings.rules.opponent = level
	_settings.changed.emit()
	_game.start(60.0)
	for who: Fighter in _game.others():
		who._gloater.temper = 0.0
	await _wait(0.05)


func _beat(who: Fighter, by: Fighter) -> void:
	var hit := Hit.new()
	hit.amount = 10000.0
	hit.shooter = by
	hit.gun = _settings.guns[0]
	who.take(hit)


func _come_back() -> void:
	_player.stay_down(0.0)
	await _wait(0.05)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _physics_ticks(2)
	Input.action_release(action)
	await _physics_ticks(1)


func _choice() -> Variant:
	return _hud.get_node("Screen/Choice")
