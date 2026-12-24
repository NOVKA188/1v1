class_name OnlineMatch
extends Node
## Keeps one match the same in two games. Each game decides about its own player:
## where they are, what their shots hit, which packs they take and when they die.
## The host's game also has the rules, keeps the score and starts every match.

enum Say { RULES, START, SCORE, MOVE, SHOT, BURST, HIT, DEATH, PACK, KNIFE, TICKET, WISH, ANSWER, ACCURACY, LOAD }

## What has to come with each of these.
const FORMS := {
	Say.RULES: [TYPE_DICTIONARY],
	# Which match this is.
	Say.START: [TYPE_INT],
	# Kills, deaths and assists of the host, those of the guest, and whether that was
	# the end.
	Say.SCORE: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL],
	Say.MOVE: [TYPE_INT, TYPE_FLOAT],
	# Gun, number of the shot, from where, which way, whether it is a heavy strike and
	# how far they have zoomed in.
	Say.SHOT: [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_FLOAT],
	# Gun, the shots that are in it, and whether more are going in.
	Say.LOAD: [TYPE_INT, TYPE_INT, TYPE_BOOL],
	Say.BURST: [TYPE_INT, TYPE_VECTOR3],
	# In which of your lives, gun, damage, whether it was a special hit and one without the
	# scope, push, from where.
	Say.HIT: [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3],
	# In which match and life, whether they did it themselves, gun, push, from where, and
	# whether it was a special hit and one without the scope.
	Say.DEATH: [TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL],
	Say.PACK: [TYPE_INT],
	# Whether they wind up for a heavy strike, or only spin it for show.
	Say.KNIFE: [TYPE_BOOL],
	# How a guest who is the admin changes the host's values. More about it in Wishes.
	Say.TICKET: [TYPE_PACKED_BYTE_ARRAY],
	Say.WISH: [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_BYTE_ARRAY],
	Say.ANSWER: [TYPE_INT],
	# In which match, how many shots they fired and how many of them hit.
	Say.ACCURACY: [TYPE_INT, TYPE_INT, TYPE_INT],
}
## A snapshot goes out every so many ticks.
const EVERY := 2
## The rules only this often, or moving a slider would send hundreds. The same goes for
## how well you aim.
const RULES_EVERY := 24

var friend: Friend

var _link: Link
var _player: Player
var _match: Match
var _ticks := 0
var _has_news := false
var _sent_rules := {}
var _sent_accuracy := []
## Counts the matches, so that nothing from the last one counts in this one.
var _round := 0
var _wishes: Wishes


func _init(link: Link, player: Player) -> void:
	_link = link
	_player = player
	# After everybody has moved, so what is sent is not a tick old.
	process_physics_priority = 100


func _ready() -> void:
	_match = get_parent()
	_link.heard.connect(_on_heard)
	_link.seen.connect(_on_seen)
	_player.happened.connect(func(event: PlayerMover.Event, amount: float) -> void:
		_tell([Say.MOVE, event, amount]))
	_player.fired.connect(func(_gun: Gun) -> void:
		var guns := _player.guns
		_tell([Say.SHOT, guns.current, guns.fired, _player.eyes(), _player.aim(), guns.is_heavy, _player.zoomed]))
	_player.load_changed.connect(func() -> void:
		var guns := _player.guns
		_tell([Say.LOAD, guns.current, guns.loaded[guns.current], guns.is_loading]))
	_player.wound_up.connect(func() -> void: _tell([Say.KNIFE, true]))
	_player.twirled.connect(func() -> void: _tell([Say.KNIFE, false]))
	_player.shot_burst.connect(func(number: int, at: Vector3) -> void: _tell([Say.BURST, number, at]))
	_player.died.connect(func(hit: Hit) -> void:
		_tell([Say.DEATH, _round, _life(_player), hit.shooter == _player, _number(hit.gun), hit.push, hit.from,
				hit.is_special, hit.is_unscoped]))
	watch_packs()
	_wishes = Wishes.new(Settings.admin, _link.session)
	if Online.is_host:
		tell_rules()
		_tell([Say.TICKET, _wishes.give_ticket()])
	elif Settings.admin.is_here():
		Settings.wished.connect(_wishes.add)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks % RULES_EVERY == 0:
		if Online.is_host:
			tell_rules()
		else:
			_tell_wishes()
		_tell_accuracy()
	if _ticks % EVERY == 0 or _has_news:
		_has_news = false
		var picture := Snapshot.of(_player, _ticks / Snapshot.TICKS)
		picture.away = _player.hands_off
		_link.send(picture.to_bytes())


## Nobody has the menu open.
func both_are_here() -> bool:
	return friend != null and not friend.is_away and not _player.hands_off


## Follows a friend who has just been put into the arena.
func follow(new_friend: Friend) -> void:
	friend = new_friend
	friend.struck.connect(func(hit: Hit) -> void:
		_tell([Say.HIT, friend.life, _number(hit.gun), hit.amount, hit.is_special, hit.is_unscoped, hit.push, hit.from]))


## The packs of an arena that was just put in place.
func watch_packs() -> void:
	var packs := _packs()
	for i in packs.size():
		packs[i].taken.connect(func(by: Fighter) -> void:
			if by == _player:
				_tell([Say.PACK, i]))


func tell_rules() -> void:
	var rules := Settings.shared_changes()
	if rules != _sent_rules:
		_sent_rules = rules
		_tell([Say.RULES, rules])


func tell_start() -> void:
	tell_rules()
	_round += 1
	_tell([Say.START, _round])


func _tell_accuracy() -> void:
	var accuracy := [_round, _match.yours.shots, _match.yours.hits]
	if accuracy != _sent_accuracy:
		_sent_accuracy = accuracy
		_tell([Say.ACCURACY] + accuracy)


func tell_score() -> void:
	_tell([Say.SCORE] + _match.yours.counts() + _match.theirs.counts() + [_match.is_over()])


## What the admin changed since the last time, if this is their PC.
func _tell_wishes() -> void:
	var bundle := _wishes.next()
	if bundle:
		_tell([Say.WISH] + bundle)


func _tell(message: Array) -> void:
	_link.tell(message)
	_has_news = true


# --- What the friend's game says ------------------------------------------


func _on_seen(bytes: PackedByteArray) -> void:
	var picture := Snapshot.from_bytes(bytes)
	if picture and friend:
		friend.playback.add(picture)


func _on_heard(message: Array) -> void:
	if not _is_complete(message) or (friend == null and message[0] != Say.RULES):
		return
	match message[0]:
		Say.RULES when not Online.is_host:
			Settings.borrow(_wishes.on_top_of(message[1]))
			if friend == null:
				_match.play_online()
		Say.START when not Online.is_host:
			_round = message[1]
			_match.start(Match.GET_READY)
		Say.SCORE when not Online.is_host:
			_match.show_score(message.slice(4, 7), message.slice(1, 4), message[7])
		Say.MOVE when message[1] in PlayerMover.Event.values():
			friend.show_move(message[1], message[2])
		Say.SHOT when _is_gun(message[1]):
			friend.show_shot(message[1], message[2], message[3], message[4], message[5], clampf(message[6], 0.0, 1.0))
		Say.LOAD when _is_gun(message[1]):
			friend.show_loading(message[1], message[2], message[3])
		Say.BURST:
			friend.show_burst(message[1], message[2])
		Say.HIT when _is_gun(message[2]) and message[1] == _life(_player):
			var hit := _hit(friend, message[2], message[6], message[7])
			hit.amount = maxf(message[3], 0.0)
			hit.is_special = message[4]
			hit.is_unscoped = message[5]
			_player.take(hit)
		Say.DEATH when _is_gun(message[4]) and message[1] == _round and message[2] == friend.life:
			var last := _hit(friend if message[3] else _player, message[4], message[5], message[6])
			last.is_special = message[7]
			last.is_unscoped = message[8]
			friend.die(last)
		Say.PACK when message[1] in range(_packs().size()):
			_packs()[message[1]].go_away(_link.ping * 0.5)
		Say.KNIFE:
			friend.show_knife(message[1])
		Say.TICKET when not Online.is_host:
			_wishes.ticket = message[1]
		Say.WISH when Online.is_host:
			var wanted := _wishes.hear(message[1], message[2], message[3])
			if wanted:
				Settings.grant(wanted)
				tell_rules()
				_tell([Say.ANSWER, message[1]])
		Say.ACCURACY when message[1] == _round:
			_match.theirs.shots = message[2]
			_match.theirs.hits = message[3]
		Say.ANSWER when not Online.is_host:
			Settings.borrow(_wishes.answered(message[1]))


func _hit(shooter: Fighter, gun: int, push: Vector3, from: Vector3) -> Hit:
	var hit := Hit.new()
	hit.shooter = shooter
	hit.gun = Settings.guns[gun]
	hit.push = push
	hit.from = from
	return hit


func _is_complete(message: Array) -> bool:
	var form: Array = FORMS.get(message[0], [TYPE_NIL])
	if message.size() != form.size() + 1:
		return false
	for i in form.size():
		var value: Variant = message[i + 1]
		if typeof(value) != form[i] or (value is float and not is_finite(value))\
				or (value is Vector3 and not value.is_finite()):
			return false
	return true


func _is_gun(number: int) -> bool:
	return number in range(Settings.guns.size())


func _number(gun: Gun) -> int:
	return Settings.guns.find(gun)


## The way snapshots count lives.
func _life(fighter: Fighter) -> int:
	return fighter.life % 256


func _packs() -> Array[Node]:
	return get_tree().get_nodes_in_group(HealthPack.GROUP)
