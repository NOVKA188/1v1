class_name Killcam
extends CanvasLayer
## While you wait to be back, you see how they got you, through their eyes. And after the
## last kill of a match, everybody sees that one.

const What := Recording.What
## Seconds in which you first look at what is left of you.
const LOOK := Player.LOOK
## It goes on for this many seconds after the kill, so that you see what is left of you. Nothing
## is, if you were pushed into a deadly place. Then there is more to see before that.
const AFTERWARDS := 1.2
const AFTER_A_FALL := 0.3
## If there is something better to see, it asks again after so many seconds.
const LOOKS_AGAIN := 0.1
## Nobody would understand anything shorter.
const SHORTEST := 1.8
const FINAL := 4.0
const EDGE := 5.0
const FADE := 0.18

@export var game: Match
@export var hud: CanvasLayer
@export var player: Player

var stage := ReplayStage.new()

var _recording: Recording
var _is_final := false
## Whoever got you.
var _killer: Fighter
## Seconds until it starts. Below zero it does not.
var _wait := -1.0
var _end := 0.0
var _sight: Sight

@onready var _screen: Control = $Screen


func _ready() -> void:
	add_child(stage)
	_screen.visible = false
	_screen.draw.connect(_draw_frame)
	player.died.connect(_on_died)
	player.spawned.connect(stop)
	game.ended.connect(func(_winner: Fighter) -> void: _get_ready(true))
	stage.left.connect(_clean_up)
	Settings.changed.connect(_prepare)
	_prepare()


func _physics_process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_start()
	elif is_on():
		if stage.at >= _end or (_is_final and not player.hands_off and Input.is_action_just_pressed("jump")):
			stop()


func _process(delta: float) -> void:
	if is_on():
		%Cover.color.a = move_toward(%Cover.color.a, 0.0, delta / FADE)
		%Hint.text = _hint()


func _hint() -> String:
	if _is_final:
		return Settings.keys.fill_in("{jump}: skip")
	if not player.may_be_back():
		return game.sumo.what_comes()
	var what := "Pick a card" if player.offer else Settings.keys.fill_in("{jump}: back now")
	return "%s    %.1f" % [what, maxf(player.down_left, 0.0)]


func is_on() -> bool:
	return stage.is_shown()


func stop() -> void:
	_wait = -1.0
	stage.stop()


## It is over, or somebody wants to see a whole replay instead.
func _clean_up() -> void:
	_sight.queue_free()
	_screen.visible = false
	hud.give_way(false)


## So that nobody has to wait for the arena later.
func _prepare() -> void:
	if Settings.options.killcam and not Settings.rules.is_together():
		stage.bring_arena(Settings.rules.map)


func _on_died(hit: Hit) -> void:
	_killer = hit.shooter
	_get_ready(false)


func _get_ready(is_final: bool) -> void:
	stop()
	if Settings.options.killcam and game.recorder.is_running():
		_is_final = is_final
		_recording = game.recorder.recording
		_wait = LOOK


## Shows as much of what led to the kill as there is time for. It ends when you are back.
## As long as they make fun of you, you see that instead.
func _start() -> void:
	if not _is_final and is_instance_valid(_killer) and _killer.is_gloating():
		_wait = LOOKS_AGAIN
		return
	var kill := _recording.last_before(INF, func(event: Array) -> bool:
		return event[1] == What.DEATH and (_is_final or event[2] == _recording.own))
	if kill.is_empty() or not Recording.is_kill(kill) or ReplayStage.shown:
		return
	var time_left := FINAL if _is_final else player.down_left
	var is_fall: bool = not _is_final and kill[9] != DeadlyPlace.Kind.NONE
	_end = kill[0] + (AFTER_A_FALL if is_fall else AFTERWARDS) * Recording.SECOND
	var from := maxf(_end - time_left * Recording.SECOND, _start_of_life(kill[3], kill[0]))
	var seconds := (_end - from) / Recording.SECOND
	if seconds < SHORTEST or time_left < SHORTEST:
		return
	if not _is_final and time_left - seconds > 0.05:
		_wait = time_left - seconds
		return

	stage.tuning = Settings.tuning
	stage.rules = Settings.rules
	stage.arsenal = Settings.guns
	stage.abilities = Settings.abilities
	stage.deck = Settings.cards
	stage.play(_recording, from)
	stage.watch(kill[3])
	stage.show_in(get_viewport())
	hud.give_way(true)
	_show_sight(kill)


## When the life began in which they made that kill.
func _start_of_life(role: int, at: int) -> float:
	var last := _recording.look(role, at)
	var start := at
	while start > 0:
		var before := _recording.look(role, start - Recording.EVERY)
		if before == null or before.life != last.life:
			break
		start -= Recording.EVERY
	return start


func _show_sight(kill: Array) -> void:
	_sight = preload("res://scenes/ui/sight.tscn").instantiate()
	_sight.player = stage.star
	_screen.add_child(_sight)
	_screen.move_child(_sight, 0)
	%Title.text = "Final kill" if _is_final else "Killcam"
	%Line.text = _recording.tell(kill, Settings.guns, Settings.abilities)
	%Line.modulate = Seat.text_color(stage.star.color())
	%Cover.color.a = 1.0
	_screen.visible = true
	_screen.queue_redraw()


## Everybody can see at once that this is not the match, and whose eyes these are.
func _draw_frame() -> void:
	if stage.star:
		_screen.draw_rect(Rect2(Vector2.ZERO, _screen.size).grow(-EDGE * 0.5), stage.star.color(), false, EDGE)
