class_name OnlineMatch
extends Node
## Keeps one match the same in up to five games. Each game decides about its own player:
## where they are, what their shots hit, which packs they take and when they die. The
## host's game does the same for the computer's fighters. It also has the rules, keeps the
## score and starts every match.
##
## Guests only talk to the host, who passes on what the others have to know. Whatever is
## about a fighter says so with their seat. A guest can only speak for their own, whatever
## they say.

enum Say {
	# The host tells the guests how things are.
	RULES, SEAT, HERE, GONE, START, SCORE, PINGS, TICKET, ANSWER,
	# A guest tells the host.
	NAME, WISH,
	# Every game tells about its own fighters.
	MOVE, SHOT, LOAD, BURST, HIT, DEATH, PACK, GESTURE, ACCURACY, PAINT, ABILITY, ABILITY_OVER, TURN, CHASE, CARDS,
	# The host again.
	ROUND,
	# On the floors below, the host and then every game about its own fighters.
	BELOW, BELOW_BY,
}

const FROM_THE_HOST := {
	Say.RULES: [TYPE_DICTIONARY],
	# Where you sit, and which match this is. After that comes who else is there.
	Say.SEAT: [TYPE_INT, TYPE_INT],
	# Seat, whether it is a person, and their name.
	Say.HERE: [TYPE_INT, TYPE_BOOL, TYPE_STRING],
	Say.GONE: [TYPE_INT],
	# Which match this is, at which spawn you start, and seconds in which nobody moves.
	Say.START: [TYPE_INT, TYPE_INT, TYPE_FLOAT],
	# The same for the next round of a match that goes on.
	Say.ROUND: [TYPE_INT, TYPE_INT, TYPE_FLOAT],
	# What each seat has, and whether that was the end.
	Say.SCORE: [TYPE_PACKED_INT32_ARRAY, TYPE_BOOL],
	# Milliseconds from each seat to the host and back.
	Say.PINGS: [TYPE_PACKED_INT32_ARRAY],
	# How a guest who is the admin changes the host's values. More about it in Wishes.
	Say.TICKET: [TYPE_PACKED_BYTE_ARRAY],
	Say.ANSWER: [TYPE_INT],
	# In which match and on which floor, what it is about, and the rest. See DescentPost.
	Say.BELOW: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_ARRAY],
}
const FROM_A_GUEST := {
	Say.NAME: [TYPE_STRING],
	Say.WISH: [TYPE_INT, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_BYTE_ARRAY],
}
## The first number is always the seat of whom it is about.
const ABOUT_A_FIGHTER := {
	Say.MOVE: [TYPE_INT, TYPE_INT, TYPE_FLOAT],
	# Gun, number of the shot, from where, which way, whether it is a heavy strike, how
	# far they have zoomed in and how many bullets it was.
	Say.SHOT: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_FLOAT, TYPE_INT],
	# Gun, the shots that are in it, and whether more are going in.
	Say.LOAD: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL],
	Say.BURST: [TYPE_INT, TYPE_INT, TYPE_VECTOR3],
	# Whom they hit and in which of their lives, with what (see Hit.cause), damage, whether
	# it was a special hit and one without the scope, push, from where, and the times on
	# both clocks.
	Say.HIT: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_BOOL, TYPE_VECTOR3, TYPE_VECTOR3,
			TYPE_VECTOR2],
	# In which match and life, by whom, with what, push, from where, whether it was a special hit
	# and one without the scope, the kind of place or of monster if that was what killed them,
	# and the times on both clocks.
	Say.DEATH: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL, TYPE_INT,
			TYPE_INT, TYPE_VECTOR2],
	Say.PACK: [TYPE_INT, TYPE_INT],
	# Blade, and whether they wind up for a heavy strike or only show it off.
	Say.GESTURE: [TYPE_INT, TYPE_INT, TYPE_BOOL],
	# In which match, how many shots they fired and how many of them hit.
	Say.ACCURACY: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT],
	# A piece of what they have painted. More about it in PaintPost.
	Say.PAINT: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_PACKED_BYTE_ARRAY],
	# Ability, from where, and where to.
	Say.ABILITY: [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	# Ability, where it ended, and whether it did what it is for.
	Say.ABILITY_OVER: [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_BOOL],
	# Whose shot they turned around, its old and its new number, from where and how fast it
	# goes on.
	Say.TURN: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	# What the game of that fighter has decided about the rocket of a dodgeball match: in which
	# match, the count of that, who hit it last, and whom it is after or -1 if it is over. Then
	# where it is, how fast, seconds since it left the bat, whether anybody has hit it at all,
	# whether it has pointed at them since, and how much of its speed a curve has left it.
	Say.CHASE: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_BOOL,
			TYPE_BOOL, TYPE_FLOAT],
	# In which match, and all the cards that they have by now.
	Say.CARDS: [TYPE_INT, TYPE_INT, TYPE_PACKED_INT32_ARRAY],
	# In which match and on which floor, what it is about, and the rest. See DescentPost.
	Say.BELOW_BY: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_ARRAY],
}
## Pictures of everybody go out every so many ticks, and messages as soon as there are any.
const EVERY := 2
## The rules only this often, or moving a slider would send hundreds. The same goes for
## how well you aim, and for paint.
const RULES_EVERY := 24
const PINGS_EVERY := 120
## Pictures of one fighter that the host passes on at once. Packets do not arrive evenly.
const MOST_PICTURES := 2
## With paint, only this many bytes of messages may be on their way to a game at once. The
## rest of each packet stays free for shots and moves.
const PAINT_UP_TO := Link.PORTION - 300


## Another game this one talks to: the host's, or that of a guest.
class Contact:
	var seat := 0
	var link: Link
	var wishes: Wishes
	var paint := PaintPost.new()
	var has_news := false
	## They have changed values, so they are the admin.
	var has_wished := false


var _player: Player
var _match: Match
## By their seats.
var _contacts: Dictionary[int, Contact] = {}
var _ticks := 0
var _sent_rules := {}
var _sent_name := ""
var _sent_accuracy := {}
## Counts the matches and their rounds, so that nothing from the last one counts in this one.
var _round := 0
## What guests have sent since the last time, by seat: pictures for all other guests.
var _pictures := {}
## Milliseconds from each seat to the host, as the host says.
var _pings := PackedInt32Array()
## What you have painted, packed, and whether you have gone on since then.
var _own_paint := Settings.paintwork.to_bytes()
var _is_repainted := false
## What the others have painted, by their seats, and whether you want to see it.
var _paints: Dictionary[int, PackedByteArray] = {}
var _shows_paints := Settings.options.paint_of_others
## For everything on the floors below.
var _below: DescentPost


func _init(player: Player) -> void:
	_player = player
	# After everybody has moved, so what is sent is not a tick old.
	process_physics_priority = 100


func _ready() -> void:
	_match = get_parent()
	_sent_rules = Settings.shared_changes()
	_sent_name = _own_name()
	_below = DescentPost.new(_match.descent, func(seat: int) -> Fighter: return _fighter_at(seat, null), Online.is_host)
	_below.said.connect(func(floor_number: int, what: int, rest: Array) -> void:
		_tell_all([Say.BELOW, _round, floor_number, what, rest]))
	_below.done.connect(func(who: Fighter, floor_number: int, what: int, rest: Array) -> void:
		_tell_all([Say.BELOW_BY, who.seat, _round, floor_number, what, rest]))
	add_child(_below)
	_match.descent.their_clock = func() -> float: return clock_of(_match.fighters[Seat.FIRST])
	_match.descent.furnished.connect(watch_packs)
	for who in _own_fighters():
		_speak_for(who)
	watch_packs()
	_match.dodgeball.went_on.connect(_on_rocket_went_on)
	Settings.paintwork.changed.connect(_on_repainted)
	Settings.changed.connect(_on_settings_changed)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks % RULES_EVERY == 0:
		tell_rules()
		_tell_wishes()
		_tell_name()
		_tell_accuracy()
		_tell_paint()
	if _ticks % PINGS_EVERY == 0:
		_tell_pings()
		_measure_ways()
	_send()


## Somebody is there: a new guest, or the host if you are one.
func meet(seat: int) -> void:
	var contact := Contact.new()
	contact.seat = seat
	contact.link = Online.links[seat]
	contact.link.heard.connect(_on_heard.bind(contact))
	contact.link.seen.connect(_on_seen.bind(contact))
	contact.wishes = Wishes.new(Settings.admin, contact.link.session)
	contact.paint.arrived.connect(_on_paint_arrived.bind(contact))
	_contacts[seat] = contact
	if Online.is_host:
		_tell([Say.RULES, _sent_rules], contact)
		_tell([Say.SEAT, seat, _round], contact)
		for who in _match.everybody():
			_tell(_introduction(who), contact)
		_tell([Say.TICKET, contact.wishes.give_ticket()], contact)
		for painter in _paints:
			contact.paint.post(painter, _paints[painter])
	else:
		_tell([Say.NAME, _sent_name], contact)
		Settings.wished.connect(contact.wishes.add)
	if _own_paint:
		contact.paint.post(_player.seat, _own_paint)


## They are gone.
func forget(seat: int) -> void:
	if _contacts[seat].has_wished:
		Settings.give_back()
	_contacts.erase(seat)
	_pictures.erase(seat)
	_forget_paint(seat)


## The time on the clock of the game that moves them, in what this one shows.
func clock_of(who: Fighter) -> float:
	var friend := who as Friend
	return friend.playback.shown() if friend else _ticks / Snapshot.TICKS


## Everybody who has the menu open.
func away() -> Array[Fighter]:
	return _match.everybody().filter(func(who: Fighter) -> bool:
		var friend := who as Friend
		return friend.is_person and friend.is_away if friend else who == _player and _player.hands_off)


## Milliseconds between their game and the host's, there and back. In a duel it is the
## other one who has it. Below 0 if there is nothing to say.
func ping_of(who: Fighter) -> int:
	if _match.is_duel():
		return -1 if who == _player else _ping(_contacts.values()[0])
	if _contacts.has(who.seat) and Online.is_host:
		return _ping(_contacts[who.seat])
	if who == _player and Online.is_guest():
		return _ping(_contacts[Seat.FIRST])
	return _pings[who.seat] if who.seat < _pings.size() else -1


func _ping(contact: Contact) -> int:
	return roundi(contact.link.ping * 1000.0)


# --- What the match has to say --------------------------------------------


## Somebody has just been put into the arena.
func on_came(who: Fighter) -> void:
	if who is Friend:
		who.struck.connect(_on_struck.bind(who))
	else:
		_speak_for(who)
	if Online.is_host:
		_tell_others(_introduction(who), who.seat)


func on_went(who: Fighter) -> void:
	if Online.is_host:
		_tell_others([Say.GONE, who.seat], who.seat)


## The packs of an arena that was just put in place.
func watch_packs() -> void:
	var packs := _packs()
	for i in packs.size():
		packs[i].taken.connect(func(by: Fighter) -> void: _tell_all([Say.PACK, by.seat, i]))


func tell_rules() -> void:
	if not Online.is_host:
		return
	var rules := Settings.shared_changes()
	if rules != _sent_rules:
		_sent_rules = rules
		_tell_all([Say.RULES, rules])


func tell_start(held: float) -> void:
	tell_rules()
	_round += 1
	for contact: Contact in _contacts.values():
		_tell_start(held, contact)


func tell_round(held: float) -> void:
	_round += 1
	for contact: Contact in _contacts.values():
		_tell_start(held, contact, Say.ROUND)


## For somebody who comes in the middle of a match. They start far away from everybody.
func tell_how_far(seat: int) -> void:
	var newcomer := _match.fighters[seat]
	newcomer.spawn = newcomer.best_spawn()
	_tell_start(0.0, _contacts[seat])
	_tell(_score(), _contacts[seat])
	for who in _match.others():
		_tell(_accuracy(who), _contacts[seat])
	for who in _match.everybody():
		if who.cards:
			_tell(_cards_of(who), _contacts[seat])
	if _match.is_descent():
		for news in _below.how_far():
			_tell([Say.BELOW, _round] + news, _contacts[seat])
		for who in _match.everybody():
			if who.down:
				_tell([Say.BELOW_BY, who.seat, _round] + _below.where_it_is(who), _contacts[seat])


func tell_score() -> void:
	_tell_all(_score())


func _tell_start(held: float, to: Contact, what := Say.START) -> void:
	_tell([what, _round, _match.spawns().find(_match.fighters[to.seat].spawn), held], to)


func _cards_of(who: Fighter) -> Array:
	return [Say.CARDS, who.seat, _round, who.cards]


func _score() -> Array:
	return [Say.SCORE, _match.counts(), _match.is_over()]


func _introduction(who: Fighter) -> Array:
	var friend := who as Friend
	return [Say.HERE, who.seat, not who is Bot, friend.title if friend else _sent_name if who == _player else ""]


## Whatever a fighter does that this game decides about.
func _speak_for(who: Fighter) -> void:
	who.happened.connect(func(event: PlayerMover.Event, amount: float) -> void:
		_tell_all([Say.MOVE, who.seat, event, amount]))
	who.fired.connect(func(_gun: Gun) -> void:
		var guns := who.guns
		_tell_all([Say.SHOT, who.seat, guns.current, guns.fired, who.eyes(), who.aim(), guns.is_heavy, who.zoomed,
				guns.burst]))
	who.load_changed.connect(func() -> void:
		var guns := who.guns
		_tell_all([Say.LOAD, who.seat, guns.current, guns.loaded[guns.current], guns.is_loading]))
	who.wound_up.connect(func() -> void: _tell_all([Say.GESTURE, who.seat, who.guns.current, true]))
	who.twirled.connect(func() -> void: _tell_all([Say.GESTURE, who.seat, who.guns.current, false]))
	who.shot_burst.connect(func(number: int, at: Vector3) -> void: _tell_all([Say.BURST, who.seat, number, at]))
	who.used.connect(func(use: AbilityUse) -> void:
		if use.found:
			_tell_all([Say.ABILITY, who.seat, use.number, use.from, use.to]))
	who.stopped_using.connect(func(use: AbilityUse) -> void:
		_tell_all([Say.ABILITY_OVER, who.seat, use.number, use.at, use.landed]))
	who.shot_turned.connect(func(shot: Projectile, new_number: int, at: Vector3, velocity: Vector3) -> void:
		_tell_all([Say.TURN, who.seat, shot.shooter.seat, shot.number, new_number, at, velocity]))
	who.picked.connect(func(_card: int) -> void: _tell_all(_cards_of(who)))
	_below.watch(who)
	who.died.connect(func(hit: Hit) -> void:
		var clocks := hit.clocks if hit.clocks else _clocks(hit.shooter, who)
		_tell_all([Say.DEATH, who.seat, _round, _life(who), hit.shooter.seat, _cause(hit), hit.push, hit.from,
				hit.is_special, hit.is_unscoped, hit.place, hit.monster, clocks]))


func _on_rocket_went_on(is_ours: bool) -> void:
	if is_ours:
		var now := _match.dodgeball.course()
		_tell_all([Say.CHASE, _player.seat, _round, _match.dodgeball.count, _seat_of(now.by), _seat_of(now.after), now.at,
				now.velocity, now.age, now.is_turned, now.is_on_to_them, now.pace])


## A shot from here hit a friend, so their game has to hear about it.
func _on_struck(hit: Hit, who: Friend) -> void:
	_tell([Say.HIT, hit.shooter.seat, who.seat, who.life, _cause(hit), hit.amount, hit.is_special, hit.is_unscoped,
			hit.push, hit.from, _clocks(hit.shooter, who)], _contacts[who.seat if Online.is_host else Seat.FIRST])


func _clocks(shooter: Fighter, target: Fighter) -> Vector2:
	return Vector2(clock_of(shooter), clock_of(target))


func _tell_name() -> void:
	if _own_name() == _sent_name:
		return
	_sent_name = _own_name()
	_tell_all(_introduction(_player) if Online.is_host else [Say.NAME, _sent_name])


func _tell_accuracy() -> void:
	for who in _own_fighters():
		var accuracy := _accuracy(who)
		if _sent_accuracy.get(who.seat) != accuracy:
			_sent_accuracy[who.seat] = accuracy
			_tell_all(accuracy)


func _accuracy(who: Fighter) -> Array:
	var tally := _match.tally_of(who)
	return [Say.ACCURACY, who.seat, _round, tally.shots, tally.hits]


func _tell_pings() -> void:
	if Online.is_host and not _match.is_duel():
		var pings := PackedInt32Array()
		for seat in Seat.MOST:
			pings.append(_ping(_contacts[seat]) if _contacts.has(seat) else -1)
		_tell_all([Say.PINGS, pings])


## How long it takes to hear back from each friend. Between two guests, everything goes by way
## of the host.
func _measure_ways() -> void:
	for who in _match.everybody():
		var friend := who as Friend
		var contact: Contact = _contacts.get(who.seat if Online.is_host else Seat.FIRST)
		if friend and contact:
			var from_there := _pings[who.seat] if who.seat < _pings.size() else 0
			friend.ping = contact.link.ping + maxi(from_there, 0) / 1000.0


## Those that this game decides about: your player, and the computer's if you host.
func _own_fighters() -> Array[Fighter]:
	return _match.everybody().filter(func(who: Fighter) -> bool:
		return who == _player or (Online.is_host and who is Bot))


## What the admin changed since the last time, if this is their PC and they are a guest.
func _tell_wishes() -> void:
	if Online.is_guest():
		var contact := _contacts[Seat.FIRST]
		var bundle := contact.wishes.next()
		if bundle:
			_tell([Say.WISH] + bundle, contact)


func _tell(message: Array, to: Contact) -> void:
	to.link.tell(message)
	to.has_news = true


func _tell_all(message: Array) -> void:
	for contact: Contact in _contacts.values():
		_tell(message, contact)


## Everybody but whoever sits there.
func _tell_others(message: Array, seat: int) -> void:
	for contact: Contact in _contacts.values():
		if contact.seat != seat:
			_tell(message, contact)


# --- Pictures -------------------------------------------------------------


## A guest sends pictures of their own player. A host sends each guest one bundle with
## those of everybody else, and of the monsters on the floors below.
func _send() -> void:
	var is_time := _ticks % EVERY == 0
	if is_time:
		for who in _own_fighters():
			var picture := Snapshot.of(who, _ticks / Snapshot.TICKS)
			picture.away = who == _player and _player.hands_off
			_pictures[who.seat] = [_framed(who.seat, picture.to_bytes())]
	var below := _below.pictures(_ticks / Snapshot.TICKS) if is_time and Online.is_host else PackedByteArray()
	for contact: Contact in _contacts.values():
		if is_time:
			var piece := contact.paint.next(PAINT_UP_TO - contact.link.waiting())
			if piece:
				_tell([Say.PAINT] + piece, contact)
			contact.link.send(_bundle_for(contact) + below)
		elif contact.has_news:
			contact.link.send()
		contact.has_news = false
	if is_time:
		_pictures.clear()


func _bundle_for(contact: Contact) -> PackedByteArray:
	var bundle := PackedByteArray()
	for seat: int in _pictures:
		if seat != contact.seat:
			for picture: PackedByteArray in _pictures[seat]:
				bundle.append_array(picture)
	return bundle


## With the seat in front.
func _framed(seat: int, picture: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([seat]) + picture


func _on_seen(bundle: PackedByteArray, from: Contact) -> void:
	var next := 0
	while next + Snapshot.SIZE < bundle.size() and bundle[next] != MonsterPicture.MARK:
		var seat := from.seat if Online.is_host else bundle[next]
		var bytes := bundle.slice(next + 1, next + 1 + Snapshot.SIZE)
		next += Snapshot.SIZE + 1
		var picture := Snapshot.from_bytes(bytes)
		var friend := _friend_at(seat)
		if picture == null or friend == null:
			continue
		friend.playback.add(picture)
		if Online.is_host:
			var waiting: Array = _pictures.get_or_add(seat, [])
			waiting.append(_framed(seat, bytes))
			if waiting.size() > MOST_PICTURES:
				waiting.pop_front()
	if Online.is_guest():
		_below.show_pictures(bundle.slice(next))


# --- Paint ----------------------------------------------------------------


## It changes all the time while you paint, so the others get it once you play on.
func _tell_paint() -> void:
	if not _is_repainted or _player.hands_off:
		return
	_is_repainted = false
	_own_paint = Settings.paintwork.to_bytes()
	for contact: Contact in _contacts.values():
		contact.paint.post(_player.seat, _own_paint)


func _on_repainted() -> void:
	_is_repainted = true


## A host only passes it on when all of it is here, because it goes to everybody at their
## own pace.
func _on_paint_arrived(seat: int, paint: PackedByteArray, from: Contact) -> void:
	if Paintwork.from_bytes(paint) == null:
		return
	_paints[seat] = paint
	_dress(seat)
	if Online.is_host:
		for contact: Contact in _contacts.values():
			if contact != from:
				contact.paint.post(seat, paint)


## Whoever takes that seat next may not have painted anything.
func _forget_paint(seat: int) -> void:
	_paints.erase(seat)
	for contact: Contact in _contacts.values():
		contact.paint.forget(seat)


func _on_settings_changed() -> void:
	if Settings.options.paint_of_others != _shows_paints:
		_shows_paints = Settings.options.paint_of_others
		for seat in _paints:
			_dress(seat)


func _dress(seat: int) -> void:
	var friend := _friend_at(seat)
	if friend:
		friend.paintwork = Paintwork.from_bytes(_paints[seat]) if _shows_paints else Paintwork.new()


# --- What the other games say ---------------------------------------------


func _on_heard(message: Array, from: Contact) -> void:
	if _has_form(message, FROM_THE_HOST) and Online.is_guest():
		_hear_host(message, from)
	elif _has_form(message, FROM_A_GUEST) and Online.is_host:
		_hear_guest(message, from)
	elif _has_form(message, ABOUT_A_FIGHTER):
		if Online.is_host:
			message[1] = from.seat
		var who := _friend_at(message[1])
		if who and _hear_about(who, message, from) and Online.is_host:
			_tell_others(message, from.seat)


func _hear_host(message: Array, host: Contact) -> void:
	match message[0]:
		Say.RULES:
			Settings.borrow(host.wishes.on_top_of(message[1]))
		Say.SEAT when message[1] in range(Seat.FIRST + 1, Seat.MOST):
			_round = message[2]
			_match.sit_down(message[1])
		Say.HERE when message[1] in range(Seat.MOST) and message[1] != _player.seat:
			var title := Seat.clean_name(message[3])
			if _friend_at(message[1]):
				_match.rename(_friend_at(message[1]), title)
			else:
				_match.bring_friend(message[1], message[2], title)
		Say.GONE when _friend_at(message[1]):
			_match.remove_friend(_friend_at(message[1]))
			_forget_paint(message[1])
		Say.START when message[2] in range(_match.spawns().size()):
			_round = message[1]
			_player.spawn = _match.spawns()[message[2]]
			_match.start(message[3])
		Say.ROUND when _match.is_sumo() and message[2] in range(_match.spawns().size()):
			_round = message[1]
			_player.spawn = _match.spawns()[message[2]]
			_match.start_round(message[3])
		Say.SCORE when message[1].size() == Seat.MOST * Tally.COUNTED:
			_match.show_score(message[1], message[2])
		Say.PINGS:
			_pings = message[1]
		Say.TICKET:
			host.wishes.ticket = message[1]
		Say.ANSWER:
			Settings.borrow(host.wishes.answered(message[1]))
		Say.BELOW when message[1] == _round and _match.is_descent():
			_below.hear_host(message[2], message[3], message[4])


func _hear_guest(message: Array, guest: Contact) -> void:
	match message[0]:
		Say.NAME:
			var friend := _friend_at(guest.seat)
			_match.rename(friend, Seat.clean_name(message[1]))
			_tell_others(_introduction(friend), guest.seat)
		Say.WISH:
			var wanted := guest.wishes.hear(message[1], message[2], message[3])
			if wanted:
				guest.has_wished = true
				Settings.grant(wanted)
				tell_rules()
				_tell([Say.ANSWER, message[1]], guest)


## Returns whether it is true for everybody.
func _hear_about(who: Friend, message: Array, from: Contact) -> bool:
	match message[0]:
		Say.MOVE when message[2] in PlayerMover.Event.values():
			who.show_move(message[2], message[3])
		Say.SHOT when _is_gun(message[2]):
			who.show_shot(message[2], message[3], message[4], message[5], message[6], clampf(message[7], 0.0, 1.0),
					message[8])
		Say.LOAD when _is_gun(message[2]):
			who.show_loading(message[2], message[3], message[4])
		Say.BURST:
			who.show_burst(message[2], message[3])
		Say.HIT when _is_weapon(message[4]) and message[2] in range(Seat.MOST):
			_hear_hit(who, message)
			return false
		Say.DEATH when message[2] == _round and _can_kill(message[5], message[10], message[11]):
			var last := _hit(_fighter_at(message[4], who), message[5], message[6], message[7])
			last.is_special = message[8]
			last.is_unscoped = message[9]
			last.place = message[10]
			last.monster = message[11]
			last.clocks = message[12]
			who.die_in(message[3] & 255, last)
		Say.PACK when message[2] in range(_packs().size()):
			_packs()[message[2]].go_away(from.link.ping * 0.5)
		# Only a blade can be wound up, but everything can be shown off.
		Say.GESTURE when _is_gun(message[2]) and (Settings.guns[message[2]] is Blade or not message[3]):
			who.show_gesture(message[3], message[2])
		Say.ACCURACY when message[2] == _round:
			_match.tally_of(who).shots = message[3]
			_match.tally_of(who).hits = message[4]
		Say.PAINT:
			from.paint.take(who.seat, message[2], message[3], message[4])
			return false
		Say.ABILITY when message[2] in range(Settings.abilities.size()):
			who.show_ability(message[2], message[3], message[4])
		Say.ABILITY_OVER:
			who.show_end_of_ability(message[2], message[3], message[4])
		Say.TURN when _fighter_at(message[2], null):
			who.show_turn(_fighter_at(message[2], null), message[3], message[4], message[5], message[6])
		Say.CHASE when message[2] == _round:
			var now := DodgeRocket.Course.new()
			now.after = _fighter_at(message[5], null)
			now.by = _fighter_at(message[4], now.after)
			now.at = message[6]
			now.velocity = message[7]
			now.age = message[8]
			now.is_turned = message[9]
			now.is_on_to_them = message[10]
			now.pace = message[11]
			_match.dodgeball.hear(message[3], now, who.ping * 0.5)
		Say.CARDS when message[2] == _round and Settings.rules.has_cards() and Deck.is_fair(Settings.cards, message[3]):
			who.show_cards(message[3])
		Say.BELOW_BY when message[2] == _round and _match.is_descent():
			return _below.hear_about(who, message[3], message[4], message[5])
		_:
			return false
	return true


## Only the game that moves them can tell what a hit does to somebody.
func _hear_hit(shooter: Friend, message: Array) -> void:
	var target := _match.fighters[message[2]]
	if target is Friend:
		if Online.is_host and target != shooter:
			if message[5] > 0.0:
				_match.note_wound(target, message[3], shooter)
			_tell(message, _contacts[target.seat])
	elif target and message[3] == _life(target):
		var hit := _hit(shooter, message[4], message[8], message[9])
		hit.amount = maxf(message[5], 0.0)
		hit.is_special = message[6]
		hit.is_unscoped = message[7]
		hit.clocks = message[10]
		target.take(hit)


func _hit(shooter: Fighter, cause: int, push: Vector3, from: Vector3) -> Hit:
	var hit := Hit.new()
	hit.shooter = shooter
	hit.set_cause(cause, Settings.guns, Settings.abilities)
	hit.push = push
	hit.from = from
	return hit


func _has_form(message: Array, forms: Dictionary) -> bool:
	return forms.has(message[0]) and Form.fits(message.slice(1), forms[message[0]])


## Null unless somebody sits there whose game is another one.
func _friend_at(seat: int) -> Friend:
	return _fighter_at(seat, null) as Friend


func _fighter_at(seat: int, otherwise: Fighter) -> Fighter:
	var found := _match.fighters[seat] if seat in range(Seat.MOST) else null
	return found if found else otherwise


func _seat_of(who: Fighter) -> int:
	return who.seat if who else -1


func _is_gun(number: int) -> bool:
	return number in range(Settings.guns.size())


## A gun or an ability has that number.
func _is_weapon(cause: int) -> bool:
	return Hit.new().set_cause(cause, Settings.guns, Settings.abilities)


## Something has to have killed them, and be it only the place or a monster.
func _can_kill(cause: int, place: int, monster: int) -> bool:
	var is_nothing := place == DeadlyPlace.Kind.NONE and monster == Hit.NOTHING
	return place in DeadlyPlace.Kind.values() and monster in range(Hit.NOTHING, MonsterKind.NAMES.size())\
			and (_is_weapon(cause) or (cause == Hit.NOTHING and not is_nothing))


func _cause(hit: Hit) -> int:
	return hit.cause(Settings.guns, Settings.abilities)


## The way snapshots count lives.
func _life(fighter: Fighter) -> int:
	return fighter.life % 256


func _packs() -> Array[Node]:
	return Nearby.all(HealthPack.GROUP, _match)


func _own_name() -> String:
	return Seat.clean_name(Settings.profile.your_name)
