extends Node3D
## A sound for every move and every shot, plus slide and wind noise that follow
## the fighter's speed. Whatever others can hear of it starts Fighter.quiet_for again. On the
## floors below there are only steps and shots, so that you hear what else is there.

const Event := PlayerMover.Event

## Falls softer than this make no sound.
const QUIET_LANDING := 2.0
const HARD_LANDING := 20.0
const WIND_STARTS := 9.0
const WIND_FULL := 22.0
## Shots carry this much further than footsteps.
const LOUD := 3.0
## Right beside you, others sound this many dB louder than your own moves do.
const CLOSEST := 4.0
## Hands at work on a gun, in dB.
const HANDLING := -16.0
## Your opponent should hear a revolver get ready from across a room. Each further bullet
## clicks that much higher than the one before.
const CLICKING := -12.0
const CLICK_STEP := 1.12
## The blow that more bullets put behind the first crack: how much quieter than that it is
## with two of them and with all, in dB, and how high it sounds.
const BLOW := Vector2(-11.0, -1.0)
const BLOW_PITCH := Vector2(1.24, 1.0)

## The sounds of whoever you are are as loud as they come and from no particular side.
@export var own := false:
	set(value):
		own = value
		for sound: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
			_hear_from_inside(sound, own)

var _shots := {}
## The sounds of loading and the like, and how far that was a moment ago.
var _handling := {}
## The sounds of abilities.
var _powers := {}
var _rested := 1.0
var _loading := -1.0
var _showing := -1.0
var _charged := 0

@onready var _fighter: Fighter = get_parent()
@onready var _steps_heard := 0
@onready var _loudest_scrape: float = $SlideLoop.volume_linear
@onready var _loudest_wind: float = $Wind.volume_linear
@onready var _loudest_ride: float = $RailLoop.volume_linear
@onready var _land_volume: float = $Land.volume_linear


func _ready() -> void:
	_fighter.happened.connect(_on_happened)
	_fighter.fired.connect(_on_fired)
	_fighter.swapped.connect(_on_swapped)
	_fighter.wound_up.connect(_on_wound_up)
	_fighter.twirled.connect(_on_twirled)
	_fighter.died.connect(_on_died)
	_fighter.used.connect(_on_used)
	_fighter.stopped_using.connect(_on_stopped_using)
	# The health pack makes a sound of its own, and so do gates.
	_fighter.healed.connect(func(_amount: float) -> void: _be_heard())
	# Nobody else hears these.
	_fighter.sheathed.connect(func() -> void: $Sheathed.play())
	_fighter.clicked.connect(func() -> void: $Click.play())
	_fighter.ready_again.connect(_on_ready_again)
	for sound: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D"):
		_place(sound)
	for loop: AudioStreamPlayer3D in [$SlideLoop, $RailLoop, $Wind]:
		loop.volume_linear = 0.0
		loop.play()


func _process(delta: float) -> void:
	var s := _fighter.state
	var speed := s.velocity.length()

	var is_calm := _fighter.rules.is_together()
	var scrape := 0.0
	if s.mode == MoveState.Mode.SLIDE and not is_calm:
		scrape = clampf(speed / 14.0, 0.2, 1.0)
		$SlideLoop.pitch_scale = remap(clampf(speed, 4.0, 22.0), 4.0, 22.0, 0.8, 1.25)
	_fade($SlideLoop, scrape * _loudest_scrape, delta * 8.0 * _loudest_scrape)

	var ride := 1.0 if s.mode == MoveState.Mode.RAIL and not _fighter.down else 0.0
	if ride > 0.0:
		$RailLoop.pitch_scale = remap(clampf(speed, 4.0, 22.0), 4.0, 22.0, 0.65, 1.2)
	_fade($RailLoop, ride * _loudest_ride, delta * 12.0 * _loudest_ride)

	var wind := 0.0 if is_calm else clampf(inverse_lerp(WIND_STARTS, WIND_FULL, speed), 0.0, 1.0)
	$Wind.pitch_scale = lerpf(0.9, 1.3, wind)
	_fade($Wind, wind * _loudest_wind, delta * 3.0 * _loudest_wind)
	if scrape > 0.0 or wind > 0.0 or ride > 0.0:
		_be_heard()

	_listen_to_gun()
	if int(_fighter.steps) != _steps_heard:
		_steps_heard = int(_fighter.steps)
		if not s.low:
			$Step.play()
			_be_heard()


func _on_died(hit: Hit) -> void:
	match hit.place:
		DeadlyPlace.Kind.VOID:
			_play($Lost)
		DeadlyPlace.Kind.LAVA:
			_play($BurnUp)
		DeadlyPlace.Kind.SHARKS:
			_play($Eaten)
		_:
			# On the floors below nobody is lost yet, and it sounds like that.
			if not _fighter.rules.is_together():
				_play($FallApart)


func _on_happened(event: Event, amount: float) -> void:
	if _fighter.rules.is_together():
		return
	match event:
		Event.JUMP:
			_play($Jump)
		Event.HOP:
			# Every hop of a good chain sounds a little higher than the last.
			_play($Jump, remap(clampf(_fighter.state.flat_speed(), 9.0, 20.0), 9.0, 20.0, 1.0, 1.4))
		Event.SLIDE_JUMP:
			_play($Jump, 1.15)
		Event.EDGE:
			_play($Edge)
		Event.PERFECT_EDGE:
			_play($PerfectEdge)
		Event.LAND:
			if amount > QUIET_LANDING:
				var weight := clampf(amount / HARD_LANDING, 0.2, 1.0)
				$Land.volume_linear = _land_volume * weight
				_play($Land, lerpf(1.25, 0.9, weight))
			if amount >= Fighter.HEAVY_LANDING:
				var weight := inverse_lerp(Fighter.HEAVY_LANDING, Fighter.HARDEST_LANDING, amount)
				_play($Slam, lerpf(1.1, 0.9, minf(weight, 1.0)))
		Event.BUMP:
			$Land.volume_linear = _land_volume * clampf(amount / HARD_LANDING, 0.2, 1.0)
			_play($Land, 1.35)
		Event.SLIDE:
			_play($Slide)
		Event.LATCH:
			_play($Latch)
		Event.WALL_RUN:
			_play($Latch, 1.35)
		Event.KICK:
			_play($Kick)
		Event.JUMP_PAD:
			_play($Pad)
		Event.SPEED_TILE:
			_play($Tile)
		Event.LAUNCH:
			_play($Launch)
		Event.DASH:
			_play($Dash)
		Event.DIVE:
			_play($Dive)
		Event.GATE:
			_be_heard()
		Event.RAIL:
			_play($RailOn)


func _on_used(use: AbilityUse) -> void:
	if use.found:
		_play(_player_of(use.ability.sound, use.ability.volume_db))
	elif own:
		$Click.play()


func _on_ready_again(_number: int) -> void:
	if own:
		$Ready.play()


func _on_stopped_using(use: AbilityUse) -> void:
	if use.ability.end_sound and not _fighter.down:
		_play(_player_of(use.ability.end_sound, use.ability.volume_db))


## A quick strike comes before there is anything to hear.
func _on_wound_up() -> void:
	$Twirl.stop()
	var ready_sound := (_fighter.gun() as Blade).ready_sound
	if ready_sound:
		_play_new($Twirl, ready_sound)


## Guns only click and clatter now and then. See Gun.trick_sounds.
func _on_twirled() -> void:
	if _fighter.gun() is Blade:
		_play_new($Twirl, _fighter.gun().trick_sound)


func _on_fired(gun: Gun) -> void:
	$Twirl.stop()
	$DrawBlade.stop()
	if gun is Blade and _fighter.guns.is_heavy:
		_play_new($Strike, gun.heavy_sound)
	else:
		_play(_shot(gun, gun.sound))
		if gun is Revolver and _fighter.guns.burst > 1:
			_play_blow(gun, _fighter.guns.burst)


## The more bullets leave at once, the deeper and louder.
func _play_blow(gun: Revolver, bullets: int) -> void:
	var share := inverse_lerp(2.0, Revolver.CHAMBERS, bullets)
	var sound := _shot(gun, gun.burst_sound)
	sound.volume_db = gun.volume_db + lerpf(BLOW.x, BLOW.y, share)
	_place(sound)
	_play(sound, lerpf(BLOW_PITCH.x, BLOW_PITCH.y, share))


func _on_swapped(gun: Gun) -> void:
	for sound: AudioStreamPlayer3D in _handling.values():
		sound.stop()
	$Twirl.stop()
	$DrawBlade.stop()
	if gun is Blade:
		_play_new($DrawBlade, gun.draw_sound)
	else:
		_play($Swap)


## Loading, showing off, and what a gun does between two shots, each sound in its moment.
func _listen_to_gun() -> void:
	var gun := _fighter.gun()
	var rested := 1.0 - _fighter.guns.cooldown(gun)
	var loading := _fighter.guns.loading(gun)
	var showing := _fighter.guns.showing(gun)
	if not _fighter.down:
		_play_passed(gun.resting_sounds, _rested, rested)
		_play_passed(gun.loading_sounds, _loading, loading)
		_play_passed(gun.trick_sounds, _showing, showing)
		if gun is Revolver and _fighter.guns.charged > _charged:
			_count_bullets(gun, _fighter.guns.charged)
	# It is over, or something else came first.
	if showing < 0.0 and _showing >= 0.0:
		for stream: AudioStream in gun.trick_sounds.values():
			_hands(stream).stop()
	_rested = rested
	_loading = loading
	_showing = showing
	_charged = _fighter.guns.charged


func _play_passed(sounds: Dictionary, before: float, now: float) -> void:
	for moment: float in sounds:
		if before < moment and now >= moment:
			_play(_hands(sounds[moment]))


## You can hear how many are ready, and that there are no more to come.
func _count_bullets(gun: Revolver, bullets: int) -> void:
	_play(_hands(gun.charge_sound, CLICKING), CLICK_STEP ** (bullets - 1))
	if bullets == Revolver.CHAMBERS:
		_play(_hands(gun.full_sound, CLICKING))


func _hands(stream: AudioStream, volume := HANDLING) -> AudioStreamPlayer3D:
	if not _handling.has(stream):
		_handling[stream] = _new_player(stream, volume)
	return _handling[stream]


## The one for a sound of an ability.
func _player_of(stream: AudioStream, volume_db: float) -> AudioStreamPlayer3D:
	if not _powers.has(stream):
		_powers[stream] = _new_player(stream, volume_db)
	return _powers[stream]


func _new_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = volume_db
	add_child(sound)
	_place(sound)
	return sound


## Every gun has players of its own, so swapping does not cut off the last shot.
func _shot(gun: Gun, stream: AudioStream) -> AudioStreamPlayer3D:
	if not _shots.has(stream):
		var sound := AudioStreamPlayer3D.new()
		sound.stream = stream
		sound.volume_db = gun.volume_db
		sound.max_polyphony = 4
		if not gun is Blade:
			sound.unit_size *= LOUD
		add_child(sound)
		_place(sound)
		_shots[stream] = sound
	return _shots[stream]


func _place(sound: AudioStreamPlayer3D) -> void:
	sound.max_db = sound.volume_db + CLOSEST
	_hear_from_inside(sound, own)


static func _hear_from_inside(sound: AudioStreamPlayer3D, is_inside: bool) -> void:
	sound.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if is_inside\
			else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	sound.panning_strength = 0.0 if is_inside else 1.0


func _be_heard() -> void:
	_fighter.quiet_for = 0.0


## The same sound twice in a row gets tiring, so each one varies a little.
func _play(sound: AudioStreamPlayer3D, pitch := 1.0) -> void:
	sound.pitch_scale = pitch * randf_range(0.96, 1.04)
	sound.play()
	_be_heard()


## Every blade sounds different.
func _play_new(sound: AudioStreamPlayer3D, stream: AudioStream) -> void:
	sound.stream = stream
	_play(sound)


func _fade(sound: AudioStreamPlayer3D, goal: float, step: float) -> void:
	sound.volume_linear = move_toward(sound.volume_linear, goal, step)
