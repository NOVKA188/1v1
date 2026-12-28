class_name Match
extends Node3D
## One match, by the rules set in the menu: puts the arena, you and everybody else in
## place and keeps the score.
##
## With two of you it is a duel: whoever dies gives the other one the point, no matter
## how. With more it is a free for all, in which only your own kills count. In dodgeball
## that is the same, but a single rocket does nearly all the killing. In a match with cards,
## whoever gives away a point gets one of those for it. In sumo there is one point for each
## round, no matter how many of you there are. And on the floors below all of you are on the same
## side, and the points are the monsters that you got.

## The score changed, or what it is about.
signal scored
signal ended(winner: Fighter)
## Whether it counts or not.
signal somebody_died(who: Fighter, hit: Hit)
signal somebody_picked(who: Fighter, card: int)
## A friend who was called that is not there any more.
signal friend_left(title: String, is_lost: bool)

const MAPS := {
	MatchRules.Map.FIGURE_EIGHT: "res://scenes/arena/figure_eight",
	MatchRules.Map.PLAYGROUND: "res://scenes/arena/playground",
	MatchRules.Map.OCTAGON: "res://scenes/arena/octagon",
	MatchRules.Map.TEMPLE_TOWN: "res://scenes/arena/temple_town",
	MatchRules.Map.YIN_YANG: "res://scenes/arena/yin_yang",
	MatchRules.Map.COASTER_PARK: "res://scenes/arena/coaster_park",
	MatchRules.Map.LAUNCH_SITE: "res://scenes/arena/launch_site",
	MatchRules.Map.SKY_PILLAR: "res://scenes/arena/sky_pillar",
}
const BOT := preload("res://scenes/bot.tscn")
const FRIEND := preload("res://scenes/friend.tscn")
## A friend who did not choose a name, while there is only one.
const NAMELESS := "Friend"
## Seconds between the last kill and the next match.
const LAST_LOOK := 7.5
## Seconds everybody stands still at the start of an online match.
const GET_READY := 3.0
## A free for all waits this long for those who have the menu open. A duel waits for ever.
const PATIENCE := 10.0

## Whoever has each seat, or null, and what they have done.
var fighters: Array[Fighter] = []
var tallies: Array[Tally] = []
var arena: Node3D
## Only while you play with friends.
var online: OnlineMatch
var arsenal := Settings.guns
var dodgeball := Dodgeball.new()
var sumo := Sumo.new()
var descent := Descent.new()
var recorder := Recorder.new(self)

## Kills do not count until the next match starts.
var _is_over := false
## Seconds until the next match may start. Below zero it waits for somebody.
var _start_wait := 0.0
## The life of the first one in which the second one last hurt them, by their seats.
var _hurt_in: Dictionary[Vector2i, int] = {}
## What is in place right now. The menu may already say something else.
var _place := ""
var _mode := MatchRules.Mode.GUNS
var _paths: ArenaPaths
var _bot_kind := MatchRules.Opponent.NONE
## The graphics card knows how to draw everything with these. With others it starts anew.
var _edges := GameOptions.Smoothing.FULL

@onready var _player: Player = $Player


func _init() -> void:
	fighters.resize(Seat.MOST)
	for seat in Seat.MOST:
		tallies.append(Tally.new())


## Runs before the player gets ready, who needs an arena to stand in.
func _enter_tree() -> void:
	_bring_arena()


func _ready() -> void:
	_mode = Settings.rules.mode
	dodgeball.launcher = Dodgeball.launcher_among(arsenal)
	add_child(dodgeball)
	sumo.went_by.connect(_on_break_went_by)
	add_child(sumo)
	descent.ended.connect(_on_run_ended)
	descent.slain.connect(_on_slain)
	descent.rescue.got_up.connect(_on_got_up)
	add_child(descent)
	add_child(recorder)
	_take_seat(_player, Seat.FIRST)
	_watch(_player)
	Settings.changed.connect(_on_settings_changed)
	Online.joined.connect(_on_joined)
	Online.left.connect(_on_left)
	_bring_bots()
	restart()
	_use_health_packs()
	_use_brightness()
	_warm_up()


## The first picture after loading comes so late that nothing short would be seen in it.
func _warm_up() -> void:
	_edges = Settings.options.smooth_edges
	for i in 3:
		await get_tree().process_frame
	Effects.warm_up(_player)


func _physics_process(delta: float) -> void:
	_start_wait -= delta
	if Online.is_guest():
		return
	var is_time := _is_over and _start_wait <= 0.0
	if is_time or Input.is_action_just_pressed("respawn"):
		if online == null or online.away().is_empty() or (is_time and patience_left() <= 0.0):
			restart()


# --- Who is there ---------------------------------------------------------


func everybody() -> Array[Fighter]:
	return fighters.filter(func(who: Fighter) -> bool: return who != null)


func others() -> Array[Fighter]:
	return fighters.filter(func(who: Fighter) -> bool: return who != null and who != _player)


## Nobody carries the gun that its rockets belong to.
func is_dodgeball() -> bool:
	return _mode == MatchRules.Mode.DODGEBALL


func is_sumo() -> bool:
	return _mode == MatchRules.Mode.SUMO


func is_descent() -> bool:
	return _mode == MatchRules.Mode.DESCENT


## There is something to do: either somebody else is there, or everybody is against the monsters.
func is_on() -> bool:
	return is_descent() or not others().is_empty()


func is_duel() -> bool:
	return everybody().size() == 2


## The best one comes first.
func ranking() -> Array[Fighter]:
	var sorted := everybody()
	sorted.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var ones := tally_of(a)
		var twos := tally_of(b)
		if ones.points != twos.points:
			return ones.points > twos.points
		return ones.deaths < twos.deaths if ones.deaths != twos.deaths else a.seat < b.seat)
	return sorted


## The one you have to beat: the best of the others. Null while you are alone.
func rival() -> Fighter:
	for who in ranking():
		if who != _player:
			return who
	return null


func tally_of(who: Fighter) -> Tally:
	return tallies[who.seat]


## What every seat has, one after the other.
func counts() -> PackedInt32Array:
	var all := PackedInt32Array()
	for tally in tallies:
		all.append_array(tally.counts())
	return all


## What to call somebody. As long as there are only two of you, nobody needs a colour.
func name_of(who: Fighter) -> String:
	if who == _player:
		return "You"
	var friend := who as Friend
	if friend and friend.title:
		return friend.title
	if not is_duel():
		return Seat.NAMES[who.seat]
	return NAMELESS if friend else String(MatchRules.Opponent.find_key(_bot_kind)).capitalize()


func _take_seat(who: Fighter, seat: int) -> void:
	if fighters[who.seat] == who:
		fighters[who.seat] = null
	if fighters[seat]:
		_remove(fighters[seat])
	who.seat = seat
	fighters[seat] = who
	tallies[seat] = Tally.new()


func _add(who: Fighter, seat: int) -> void:
	_take_seat(who, seat)
	who.tuning = Settings.tuning
	who.rules = Settings.rules
	who.arsenal = Settings.guns
	who.abilities = Settings.abilities
	who.deck = Settings.cards
	add_child(who)
	_watch(who)
	if online:
		online.on_came(who)


func _remove(who: Fighter) -> void:
	fighters[who.seat] = null
	for pair: Vector2i in _hurt_in.keys():
		if who.seat in [pair.x, pair.y]:
			_hurt_in.erase(pair)
	recorder.forget(who)
	if online:
		online.on_went(who)
	who.free()


func _watch(who: Fighter) -> void:
	who.died.connect(_on_died.bind(who))
	who.fired.connect(_on_fired.bind(who))
	who.landed_hit.connect(_on_landed_hit)
	who.picked.connect(func(card: int) -> void: somebody_picked.emit(who, card))
	recorder.watch(who)


## The computer takes as many of the free seats as the rules ask for. Returns whether
## anybody is new or gone.
func _bring_bots(all_new := false) -> bool:
	var kind := Settings.rules.opponent
	var bots := everybody().filter(func(who: Fighter) -> bool: return who is Bot)
	var people := everybody().size() - bots.size()
	var wanted := 0
	if kind != MatchRules.Opponent.NONE and not is_descent():
		wanted = clampi(1 + Settings.rules.opponents - people, 0, Seat.MOST - people)
	var leaving := bots if all_new or kind != _bot_kind else bots.slice(wanted)
	_bot_kind = kind
	for bot in leaving:
		_remove(bot)
	var missing := wanted - bots.size() + leaving.size()
	for i in missing:
		_add(_new_bot(), fighters.find(null))
	return missing > 0 or not leaving.is_empty()


func _new_bot() -> Bot:
	var bot: Bot = BOT.instantiate()
	bot.skill = BotSkill.of(_bot_kind)
	bot.paths = _paths
	return bot


# --- From one match to the next -------------------------------------------


func restart() -> void:
	_give_places()
	# On the floors below, the elevator gives everybody time enough.
	var held := 0.0 if is_descent() else GET_READY if online else Sumo.HELD if is_sumo() else 0.0
	if online:
		online.tell_start(held)
	start(held)


func _give_places() -> void:
	var places := _places(everybody().size())
	if not is_duel():
		places.shuffle()
	for who in everybody():
		who.spawn = places.pop_front()


## Everybody back to their start, with a clean score. Nobody moves for that long. While you still
## wait for friends, nothing sets out for the floors below.
func start(held := 0.0, is_waiting := false) -> void:
	_is_over = false
	_hurt_in.clear()
	for seat in Seat.MOST:
		tallies[seat] = Tally.new()
	for who in everybody():
		who.offer = PackedInt32Array()
		who.cards = PackedInt32Array()
		who.start_over(held)
	for pack: HealthPack in Nearby.all(HealthPack.GROUP, self):
		pack.renew()
	dodgeball.begin(_mode == MatchRules.Mode.DODGEBALL, not Online.is_guest())
	recorder.begin()
	sumo.begin(is_sumo())
	descent.begin(is_descent(), not (is_waiting or Online.is_guest()))
	scored.emit()


## In sumo everybody goes back to their start after each round, and the score goes on.
func start_round(held: float) -> void:
	for who in everybody():
		who.start_over(held)
	sumo.begin(true)


func _next_round() -> void:
	if online:
		online.tell_round(Sumo.HELD)
	start_round(Sumo.HELD)


## A round with somebody new in it, or without somebody who has left, would not be fair.
func _begin_round_anew() -> void:
	if is_sumo() and not _is_over:
		_give_places()
		_next_round()


func _on_break_went_by() -> void:
	if not Online.is_guest():
		_next_round()


func is_over() -> bool:
	return _is_over


## Everybody who still has the menu open while the next match could start.
func missing() -> Array[Fighter]:
	var nobody: Array[Fighter] = []
	return online.away() if online and _is_over and _start_wait <= 0.0 else nobody


## Seconds until it starts without them.
func patience_left() -> float:
	return INF if is_duel() else maxf(PATIENCE + _start_wait, 0.0)


## That many spawns to start from. The first two are the sides of the map, which are fair
## for a duel. Each one after them is as far away as possible from all before it.
func _places(count: int) -> Array[Marker3D]:
	var places: Array[Marker3D] = [arena.get_node("SpawnA"), arena.get_node("SpawnB")]
	while places.size() < count:
		var best := places[0]
		var most := 0.0
		for spot: Marker3D in spawns():
			var room: float = places.map(func(taken: Marker3D) -> float:
				return taken.global_position.distance_to(spot.global_position)).min()
			if room > most:
				most = room
				best = spot
		places.append(best)
	return places.slice(0, count)


## In the same order in every game.
func spawns() -> Array[Node]:
	return Nearby.all(Fighter.SPAWNS, self)


func _bring_arena() -> void:
	_place = _wanted_place()
	if arena:
		arena.free()
	arena = load(_place).instantiate()
	add_child(arena)
	move_child(arena, 0)
	if _place != Descent.PLACE:
		_paths = load(_place.replace(".tscn", "_paths.res"))
		_paths.prepare()
		dodgeball.paths = _paths
	$Player.spawn = arena.get_node("SpawnA")
	recorder.watch_packs(Nearby.all(HealthPack.GROUP, self))
	if online:
		online.watch_packs()


## The floors below are not on the list of maps, because no two of them are the same.
func _wanted_place() -> String:
	return Descent.PLACE if Settings.rules.is_together() else MAPS[Settings.rules.map] + ".tscn"


func _use_health_packs() -> void:
	for pack: HealthPack in Nearby.all(HealthPack.GROUP, self):
		pack.visible = Settings.rules.health_packs or is_descent()


func _use_brightness() -> void:
	descent.murk.brightness = Settings.options.dark_floors / 100.0


func _on_settings_changed() -> void:
	var is_new_map := _place != _wanted_place()
	var is_new_mode := Settings.rules.mode != _mode
	_mode = Settings.rules.mode
	if is_new_map:
		for shot in Nearby.all(Projectile.GROUP, self):
			shot.free()
		_bring_arena()
	if not Online.is_guest():
		var are_new := _bring_bots(is_new_map)
		if is_new_map or is_new_mode or (are_new and online == null):
			restart()
		elif are_new:
			_begin_round_anew()
	_use_health_packs()
	_use_brightness()
	if Settings.options.smooth_edges != _edges:
		_warm_up()
	scored.emit()


# --- The score ------------------------------------------------------------


func _on_landed_hit(target: Target, hit: Hit) -> void:
	if hit.amount <= 0.0:
		return
	if target is Fighter:
		note_wound(target, target.life, hit.shooter)
	# Somebody else has fired what they sent back.
	if hit.gun and not hit.is_sent_back() and _counts_for_accuracy(hit.shooter, hit.gun):
		tally_of(hit.shooter).add_hit()


## Somebody hurt them in that life, so it may be an assist.
func note_wound(target: Fighter, life: int, by: Fighter) -> void:
	_hurt_in[Vector2i(target.seat, by.seat)] = life


func _on_fired(which: Gun, who: Fighter) -> void:
	if _counts_for_accuracy(who, which):
		tally_of(who).shots += 1


## How well a friend aims, their own game knows best.
func _counts_for_accuracy(who: Fighter, which: Gun) -> bool:
	return is_on() and not (who is Friend or which is Blade or _is_over)


func _on_died(hit: Hit, who: Fighter) -> void:
	somebody_died.emit(who, hit)
	if is_on() and not (_is_over or sumo.is_break()):
		var gets_it := _gets_the_point(hit, who)
		if not Online.is_guest():
			_count(hit, who, gets_it)
	_deal(hit, who)


## Nobody, as long as others are still in the round.
func _gets_the_point(hit: Hit, who: Fighter) -> Fighter:
	if is_descent():
		return null
	if is_sumo():
		return sumo.fall(who)
	if is_duel():
		return everybody()[1 - everybody().find(who)]
	return hit.shooter if hit.shooter != who else null


func _count(hit: Hit, who: Fighter, gets_it: Fighter) -> void:
	tally_of(who).deaths += 1
	if hit.shooter != who:
		tally_of(hit.shooter).kills += 1
	for other in everybody():
		if other != hit.shooter and other != who and _hurt_in.get(Vector2i(who.seat, other.seat)) == who.life:
			tally_of(other).assists += 1
	if gets_it:
		tally_of(gets_it).points += 1
		if tally_of(gets_it).points >= Settings.rules.kills_to_win:
			_end()
	scored.emit()
	if online:
		online.tell_score()


## In a free for all, nobody gets a card for jumping into the lava. Alone you do, to try them
## out. Every game deals to those that it moves.
func _deal(hit: Hit, who: Fighter) -> void:
	var is_worth_it := hit.shooter != who or everybody().size() < 3
	if Settings.rules.has_cards() and is_worth_it and not _is_over and who.decides_hits() and who.plays_cards():
		who.offer = Deck.deal(who.deck, who.cards)


func _on_run_ended(_is_won: bool) -> void:
	_end()
	if online:
		online.tell_score()


## On the floors below, monsters are what counts, for whoever got them.
func _on_slain(_who: Monster, hit: Hit) -> void:
	if hit and is_instance_valid(hit.shooter) and not (_is_over or Online.is_guest()):
		tally_of(hit.shooter).kills += 1
		tally_of(hit.shooter).points += 1
		scored.emit()
		if online:
			online.tell_score()


## On the floors below, helping somebody up is what an assist is anywhere else.
func _on_got_up(_who: Fighter, helper: Fighter) -> void:
	if helper and not (_is_over or Online.is_guest()):
		tally_of(helper).assists += 1
		scored.emit()
		if online:
			online.tell_score()


## The last one to die stays down, and everybody has a moment to look at it.
func _end() -> void:
	_is_over = true
	_start_wait = LAST_LOOK
	for who in everybody():
		who.offer = PackedInt32Array()
		if who.down:
			who.stay_down(INF)
	dodgeball.stop()
	sumo.stop()
	descent.stop()
	recorder.finish()
	ended.emit(ranking()[0])


# --- With friends ---------------------------------------------------------


## The first friend begins a new match, and the others drop into the one that is on. A
## guest has to know the host's rules before anything else.
func _on_joined(seat: int) -> void:
	var is_first := online == null
	if is_first:
		online = OnlineMatch.new(_player)
		add_child(online)
	if Online.is_guest():
		online.meet(seat)
		return
	if fighters[seat]:
		_remove(fighters[seat])
	online.meet(seat)
	bring_friend(seat)
	_bring_bots()
	if is_first:
		_wait_for_friends()
	elif _is_over:
		_start_wait = maxf(_start_wait, 0.0)
	else:
		online.tell_how_far(seat)
		_begin_round_anew()


## Nothing counts until everybody has closed the menu.
func _wait_for_friends() -> void:
	start(0.0, true)
	dodgeball.stop()
	sumo.stop()
	descent.stop()
	_is_over = true
	_start_wait = 0.0
	scored.emit()


func bring_friend(seat: int, is_person := true, title := "") -> void:
	var friend: Friend = FRIEND.instantiate()
	friend.is_person = is_person
	friend.title = title
	_add(friend, seat)
	scored.emit()


func rename(friend: Friend, title: String) -> void:
	friend.title = title
	scored.emit()


## The host says that they are gone.
func remove_friend(friend: Friend) -> void:
	if friend.is_person:
		friend_left.emit(name_of(friend), false)
	_remove(friend)
	scored.emit()


## You are a guest, and the host says where you sit. After that they say who else is there.
func sit_down(seat: int) -> void:
	for other in others():
		_remove(other)
	_take_seat(_player, seat)
	_player.spawn = _places(Seat.MOST)[seat]
	_wait_for_friends()


## The host's game keeps the score.
func show_score(counts: Array, is_the_end: bool) -> void:
	for seat in Seat.MOST:
		tallies[seat].take_counts(counts.slice(seat * Tally.COUNTED))
	if is_the_end:
		_end()
	scored.emit()


## Without the host, there is no match for a guest. And if you leave yourself, all of them
## are gone at once.
func _on_left(seat: int) -> void:
	if online == null:
		return
	var gone := fighters[seat] as Friend
	if Online.news != Online.News.NONE:
		friend_left.emit(name_of(gone) if gone else NAMELESS, Online.news == Online.News.LOST)
	online.forget(seat)
	if Online.is_playing():
		_remove(gone)
		_bring_bots()
		_begin_round_anew()
		scored.emit()
		return
	online.free()
	online = null
	for other in others():
		if other is Friend:
			_remove(other)
	_take_seat(_player, Seat.FIRST)
	Settings.give_back()
	_bring_bots()
	restart()
