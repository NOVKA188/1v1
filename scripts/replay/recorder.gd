class_name Recorder
extends Node
## Writes down what happens in the match, so that it can be shown again.

const What := Recording.What
## Longer matches lose their beginning, a minute at a time.
const MOST := 15 * 60 * 120
const MINUTE := 60 * 120
## It goes on for this many ticks after the last kill.
const AFTERWARDS := 3 * 120

var recording: Recording

var _match: Match
## The roles of those who are there.
var _roles: Dictionary[Fighter, int] = {}
## Ticks until it stops. Below zero nobody has won yet.
var _left := -1


func _init(of_match: Match) -> void:
	_match = of_match
	# After everybody has moved, and the news of the others are in.
	process_physics_priority = 110


## A new match, with those who are there right now.
func begin() -> void:
	recording = Recording.new()
	recording.map = Settings.rules.map
	recording.values = Settings.shared_changes()
	_left = -1
	_roles.clear()
	for who in _match.everybody():
		_give_role(who)


## The last kill has been made.
func finish() -> void:
	_left = AFTERWARDS


## Nothing happens while you are alone.
func is_running() -> bool:
	return recording != null and _left != 0 and not _match.others().is_empty()


func _physics_process(_delta: float) -> void:
	if not is_running():
		return
	recording.length += 1
	_left = maxi(_left - 1, 0) if _left > 0 else _left
	if recording.length % Recording.EVERY:
		return
	for who in _match.everybody():
		if not _roles.has(who):
			_give_role(who)
		var role := recording.roles[_roles[who]]
		role.pictures.append_array(Snapshot.of(who, recording.length / Recording.SECOND).to_bytes())
	if recording.length - _first() > MOST:
		recording.forget_before(_first() + MINUTE)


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
		_note(What.SHOT, who, [who.guns.current, number, from, way, who.guns.is_heavy, who.zoomed]))
	who.load_changed.connect(func() -> void:
		_note(What.LOAD, who, [who.guns.current, who.guns.loaded[who.guns.current], who.guns.is_loading]))
	who.shot_burst.connect(func(number: int, at: Vector3) -> void: _note(What.BURST, who, [number, at]))
	who.wound_up.connect(func() -> void: _note(What.KNIFE, who, [true]))
	who.twirled.connect(func() -> void: _note(What.KNIFE, who, [false]))
	who.was_hit.connect(func(hit: Hit) -> void:
		_note(What.WOUND, who, [_role_of(hit.shooter), _number(hit.gun), hit.amount, hit.is_special, hit.from]))
	who.died.connect(func(hit: Hit) -> void:
		_note(What.DEATH, who, [_role_of(hit.shooter), _number(hit.gun), hit.push, hit.from, hit.is_special,
				hit.is_unscoped, hit.place, 0]))


func note_score(counts: PackedInt32Array) -> void:
	if is_running():
		recording.note([recording.length, What.SCORE, -1, counts])


func forget(who: Fighter) -> void:
	_roles.erase(who)


func _note(what: What, who: Fighter, more: Array) -> void:
	if is_running() and _roles.has(who):
		recording.note([recording.length, what, _roles[who]] + more)


func _give_role(who: Fighter) -> void:
	_roles[who] = recording.cast(who.seat, _match.name_of(who), not who is Bot)
	if who is Player:
		recording.own = _roles[who]


func _role_of(who: Fighter) -> int:
	return _roles.get(who, -1)


func _number(gun: Gun) -> int:
	return Settings.guns.find(gun)


## When what is left of the recording begins.
func _first() -> int:
	return recording.roles[0].start if recording.roles else 0
