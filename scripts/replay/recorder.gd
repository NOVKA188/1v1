class_name Recorder
extends Node
## Writes down what happens in the match, so that it can be shown again.
##
## Friends are shown a moment late, but what they do is heard of right away. In here it
## gets the time at which they are shown doing it. Only in a dodgeball match everything stays
## the way it was seen, because the rocket is never late.

const What := Recording.What
## Longer matches lose their beginning, a minute at a time.
const MOST := 15 * 60 * 120
const MINUTE := 60 * 120
## It goes on for this many ticks after the last kill.
const AFTERWARDS := 3 * 120
## Nobody is shown this many ticks late, unless the connection breaks.
const FAR_OFF := 120

var recording: Recording

var _match: Match
## The roles of those who are there, and the cards that they have as far as it is written down.
var _roles: Dictionary[Fighter, int] = {}
var _cards: Dictionary[Fighter, PackedInt32Array] = {}
## Ticks until it stops. Below zero nobody has won yet.
var _left := -1
## When the last round of a sumo match began.
var _round_began := 0
var _is_kept := false
## Files are written on the side, so that the game does not stop for it.
var _writing := -1


func _init(of_match: Match) -> void:
	_match = of_match
	_match.scored.connect(_note_standing)
	_match.dodgeball.went_on.connect(_note_rocket)
	_match.sumo.turned.connect(_note_round)
	# After everybody has moved, and the news of the others are in.
	process_physics_priority = 110


func _exit_tree() -> void:
	_keep()
	_wait_for_file()


## A new match, with those who are there right now.
func begin() -> void:
	_keep()
	_is_kept = false
	recording = Recording.new()
	recording.began = int(Time.get_unix_time_from_system())
	recording.map = Settings.rules.map
	recording.values = Settings.shared_changes()
	_left = -1
	_roles.clear()
	_cards.clear()
	_take_pictures()


## The last kill has been made.
func finish() -> void:
	_left = AFTERWARDS


## Nothing happens while you are alone, and on the floors below there is nobody to look out of the
## eyes of.
func is_running() -> bool:
	return recording != null and _left != 0 and not _match.others().is_empty() and not _match.is_descent()


func _physics_process(_delta: float) -> void:
	if not is_running():
		return
	recording.length += 1
	if _left > 0:
		_left -= 1
		if _left == 0:
			_keep()
	if recording.length % Recording.EVERY:
		return
	_take_pictures()
	if recording.length - recording.start > MOST:
		recording.forget_before(recording.start + MINUTE)


func _take_pictures() -> void:
	for who in _match.everybody():
		if not _roles.has(who):
			_give_role(who)
		recording.add_picture(_roles[who], Snapshot.of(who, recording.length / Recording.SECOND))
		recording.roles[_roles[who]].paintwork = who.paintwork
		if who.cards != _cards.get(who, PackedInt32Array()):
			_cards[who] = who.cards
			_note(What.CARDS, who, [who.cards])


## The packs of an arena that was just put in place.
func watch_packs(packs: Array[Node]) -> void:
	for i in packs.size():
		packs[i].gone.connect(func() -> void:
			if is_running():
				recording.note([recording.length, What.PACK, -1, i]))


## Everything a fighter does and that happens to them, from when they come.
func watch(who: Fighter) -> void:
	who.happened.connect(func(event: PlayerMover.Event, amount: float) -> void:
		_note(What.MOVE, who, [event, amount]))
	who.shot_left.connect(func(number: int, from: Vector3, way: Vector3) -> void:
		var guns := who.guns
		_note(What.SHOT, who, [guns.current, number, from, way, guns.is_heavy, who.zoomed, guns.burst]))
	who.load_changed.connect(func() -> void:
		_note(What.LOAD, who, [who.guns.current, who.guns.loaded[who.guns.current], who.guns.is_loading]))
	who.shot_burst.connect(func(number: int, at: Vector3) -> void: _note(What.BURST, who, [number, at]))
	who.wound_up.connect(func() -> void: _note(What.GESTURE, who, [who.guns.current, true]))
	who.twirled.connect(func() -> void: _note(What.GESTURE, who, [who.guns.current, false]))
	who.was_hit.connect(func(hit: Hit) -> void:
		_note(What.WOUND, who, [_role_of(hit.shooter), _cause(hit), hit.amount, hit.is_special, hit.from],
				_until(hit.shooter, hit.clocks.x)))
	who.died.connect(func(hit: Hit) -> void:
		var shot := _until(hit.shooter, hit.clocks.x)
		_note(What.DEATH, who, [_role_of(hit.shooter), _cause(hit), hit.push, hit.from, hit.is_special,
				hit.is_unscoped, hit.place, shot - _until(who, hit.clocks.y)], shot))
	who.used.connect(func(use: AbilityUse) -> void:
		if use.found:
			_note(What.ABILITY, who, [use.number, use.from, use.to]))
	who.stopped_using.connect(func(use: AbilityUse) -> void:
		_note(What.ABILITY_OVER, who, [use.number, use.at, use.landed]))
	who.shot_turned.connect(func(shot: Projectile, new_number: int, at: Vector3, velocity: Vector3) -> void:
		_note(What.TURN, who, [_role_of(shot.shooter), shot.number, new_number, at, velocity]))


func forget(who: Fighter) -> void:
	_roles.erase(who)
	_cards.erase(who)


## It happens that many ticks from now, or a little ago if that is below zero.
func _note(what: What, who: Fighter, more: Array, wait := _lag(who)) -> void:
	if is_running() and _roles.has(who):
		recording.note([recording.length + wait, what, _roles[who]] + more)


## Ticks until somebody is shown doing what this PC has just heard of.
func _lag(who: Fighter) -> int:
	var friend := who as Friend
	return mini(roundi(friend.playback.lag() * Recording.SECOND), FAR_OFF) if friend and not _is_dodgeball() else 0


## Ticks until somebody is shown the way they were at that time on the clock of their own
## game. None if there is no such time.
func _until(who: Fighter, time: float) -> int:
	if time <= 0.0 or _match.online == null or _is_dodgeball():
		return 0
	var ticks := roundi((time - _match.online.clock_of(who)) * Recording.SECOND)
	return ticks if absi(ticks) < FAR_OFF else 0


func _is_dodgeball() -> bool:
	return Settings.rules.mode == MatchRules.Mode.DODGEBALL


## If whoever hit it last has left, nobody else has to answer for it.
func _note_rocket(_is_ours: bool) -> void:
	var now := _match.dodgeball.course()
	if is_running():
		recording.note([recording.length, What.CHASE, _roles.get(now.by, recording.own), _role_of(now.after), now.at, now.velocity,
				now.age, now.is_turned, now.is_on_to_them, now.pace])


func _note_round(is_on: bool) -> void:
	if is_on:
		_round_began = recording.length
	if is_running():
		recording.note([recording.length, What.ROUND, -1, -1 if is_on else recording.length - _round_began])


## The score, and whether there are health packs, as soon as it is not what it was.
func _note_standing() -> void:
	if not is_running():
		return
	if recording.score(INF) != _match.counts():
		recording.note([recording.length, What.SCORE, -1, _match.counts()])
	var last := recording.last_of(What.PACKS, INF)
	if last.is_empty() or last[3] != Settings.rules.health_packs:
		recording.note([recording.length, What.PACKS, -1, Settings.rules.health_packs])


func _give_role(who: Fighter) -> void:
	var title := _match.name_of(who)
	var is_person := not who is Bot
	if who is Player and Settings.profile.your_name:
		title = Seat.clean_name(Settings.profile.your_name)
	elif who is Friend:
		is_person = who.is_person
	_roles[who] = recording.cast(who.seat, title, is_person)
	if who is Player:
		recording.own = _roles[who]


func _role_of(who: Fighter) -> int:
	return _roles.get(who, -1)


func _cause(hit: Hit) -> int:
	return hit.cause(Settings.guns, Settings.abilities)


## Makes a file of it, once and only if somebody fought.
func _keep() -> void:
	if _is_kept or not Archive.is_worth_it(recording):
		return
	_is_kept = true
	_wait_for_file()
	_writing = WorkerThreadPool.add_task(Archive.write.bind(Archive.about(recording), recording.to_data()))


func _wait_for_file() -> void:
	if _writing >= 0:
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1
