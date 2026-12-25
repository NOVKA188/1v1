class_name Archive
## The last matches, each in a file of its own. They are made of plain values, and nothing
## in them can run, so you can also give them to others.

const ENDING := "1v1replay"
## So that nobody takes another file for one of these.
const MARK := "1v1r"
## Goes up when files from before could not be shown any more.
const FORMAT := 1
## How many there are. After that, a new one takes the place of the oldest.
const MOST := 20
## Nothing real is bigger. This is before it is packed.
const BIGGEST := 1 << 26
## Bytes before the head: the mark, the format, how long the head and the rest are, and a
## sum of each that tells whether it is still whole.
const START := 48
const SUM := 16

## Where they are. Tests use one of their own, or none at all.
static var folder := "user://replays"


## What the list says about a match.
class Entry:
	var path := ""
	## Seconds since 1970.
	var began := 0
	var map := MatchRules.Map.FIGURE_EIGHT
	var seconds := 0.0
	var players: Array[Contender] = []


class Contender:
	var title := ""
	var seat := 0
	var is_person := true
	var points := 0


## Whether there is a fight in it.
static func is_worth_it(recording: Recording) -> bool:
	return folder != "" and recording != null and recording.deaths().any(Recording.is_kill)


## Returns where it is, or nothing if it could not be written.
static func keep(recording: Recording) -> String:
	return write(about(recording), recording.to_data())


## The same with everything taken out of the recording before, which may go on meanwhile.
static func write(entry: Entry, data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var title := Time.get_datetime_string_from_unix_time(entry.began + time_zone(), true).replace(":", ".")
	var path := folder.path_join("%s.%s" % [title, ENDING])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	var players := entry.players.map(func(one: Contender) -> Array:
		return [one.title, one.seat, one.is_person, one.points])
	var head := var_to_bytes({began = entry.began, map = entry.map, seconds = entry.seconds, players = players})
	var body := var_to_bytes(data)
	var packed := body.compress(FileAccess.COMPRESSION_ZSTD)
	file.store_buffer(MARK.to_ascii_buffer())
	for number: int in [FORMAT, head.size(), body.size()]:
		file.store_32(number)
	for part: PackedByteArray in [_sum(head), _sum(packed), head, packed]:
		file.store_buffer(part)
	file.close()
	var paths := _paths()
	for old in paths.slice(0, maxi(paths.size() - MOST, 0)):
		DirAccess.remove_absolute(old)
	return path


## The newest one comes first.
static func entries() -> Array[Entry]:
	var found: Array[Entry] = []
	for path in _paths():
		var entry := _entry(path)
		if entry:
			found.append(entry)
	found.sort_custom(func(a: Entry, b: Entry) -> bool: return a.began > b.began)
	return found


## Returns null if it cannot be shown.
static func bring(path: String) -> Recording:
	var bytes := FileAccess.get_file_as_bytes(path)
	if not _is_one(bytes):
		return null
	var rest := bytes.slice(START + bytes.decode_u32(8))
	if _sum(rest) != bytes.slice(START - SUM, START):
		return null
	var body := rest.decompress(bytes.decode_u32(12), FileAccess.COMPRESSION_ZSTD)
	return Recording.from_data(bytes_to_var(body)) if body else null


static func throw_away(path: String) -> void:
	DirAccess.remove_absolute(path)


## The points are those at the end. If somebody took the seat of another, only the last one
## counts.
static func about(recording: Recording) -> Entry:
	var entry := Entry.new()
	entry.began = recording.began
	entry.map = recording.map
	entry.seconds = (recording.length - recording.start) / Recording.SECOND
	var score := recording.score(INF)
	var by_seat: Dictionary[int, Contender] = {}
	for role in recording.roles:
		by_seat[role.seat] = _contender(role.title, role.seat, role.is_person, score[role.seat * Tally.COUNTED])
	entry.players.assign(by_seat.values())
	_put_best_first(entry.players)
	return entry


static func _entry(path: String) -> Entry:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var start := file.get_buffer(START)
	if not _is_one(start):
		return null
	var packed := file.get_buffer(mini(start.decode_u32(8), file.get_length()))
	if _sum(packed) != start.slice(START - SUM * 2, START - SUM):
		return null
	var head: Variant = bytes_to_var(packed)
	if not head is Dictionary or not Form.fits(
			[head.get("began"), head.get("map"), head.get("seconds"), head.get("players")],
			[TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_ARRAY]) or head.map not in MatchRules.Map.values():
		return null
	var entry := Entry.new()
	entry.path = path
	entry.began = head.began
	entry.map = head.map
	entry.seconds = head.seconds
	for one: Variant in head.players:
		if not one is Array or not Form.fits(one, [TYPE_STRING, TYPE_INT, TYPE_BOOL, TYPE_INT])\
				or one[1] not in range(Seat.MOST):
			return null
		entry.players.append(_contender(one[0], one[1], one[2], one[3]))
	_put_best_first(entry.players)
	return entry


static func _contender(title: String, seat: int, is_person: bool, points: int) -> Contender:
	var made := Contender.new()
	made.title = title
	made.seat = seat
	made.is_person = is_person
	made.points = points
	return made


static func _put_best_first(players: Array[Contender]) -> void:
	players.sort_custom(func(a: Contender, b: Contender) -> bool: return a.points > b.points)


## By its first bytes.
static func _is_one(bytes: PackedByteArray) -> bool:
	return bytes.size() >= START and bytes.slice(0, 4) == MARK.to_ascii_buffer()\
			and bytes.decode_u32(4) == FORMAT and bytes.decode_u32(12) <= BIGGEST


static func _sum(bytes: PackedByteArray) -> PackedByteArray:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_MD5)
	if bytes:
		sum.update(bytes)
	return sum.finish()


## Their names begin with the time, so they are in order.
static func _paths() -> Array[String]:
	var found: Array[String] = []
	if not DirAccess.dir_exists_absolute(folder):
		return found
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == ENDING:
			found.append(folder.path_join(file))
	found.sort()
	return found


## Seconds that the clock on the wall is ahead of the one everybody shares.
static func time_zone() -> int:
	return Time.get_time_zone_from_system().bias * 60
