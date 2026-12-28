class_name Player
extends Fighter
## You. Reads the keys and the mouse.

## Seconds in which you look at what is left of you, before anything else happens.
const LOOK := 1.0
## Whoever is out in sumo looks on from so many metres beside the middle of the ring, and above it.
const SEAT := Vector2(12.0, 4.5)
## Whoever only wanted another gun when they died does not pick a card with that key.
const NOT_YET := 0.5
## Degrees turned per mouse count at sensitivity 1.
const DEGREES_PER_COUNT := 0.022
## Closer than this, aiming from the eyes at what is under the crosshair would
## bend the shot too far.
const NEAREST_AIM := 1.0

## The menu is open while the game goes on, so the keys are not meant for you.
var hands_off := false:
	set(on):
		hands_off = on
		# Nor does a revolver go off because its trigger is let go now.
		guns.charged = 0

var _slide_key := DoublePress.new()
## You do not want to wait any longer.
var _is_impatient := false
var _looks_on_from := Vector3.INF

@onready var _view: PlayerView = $View


func _ready() -> void:
	Input.use_accumulated_input = false
	tuning = Settings.tuning
	rules = Settings.rules
	arsenal = Settings.guns
	abilities = Settings.abilities
	deck = Settings.cards
	paintwork = Settings.paintwork
	_pack()
	guns.current = carried[0]
	super()
	Settings.changed.connect(_on_settings_changed)


func _physics_process(delta: float) -> void:
	var was_down_for := down_time if down else INF
	super(delta)
	if down and was_down_for < LOOK and down_time >= LOOK:
		_take_a_seat()


## The ring is what matters now, and not the void that you fell into.
func _take_a_seat() -> void:
	var ring := BreakingRim.near(self)
	if ring == null or may_be_back():
		return
	var out := ring.towards(lies_at())
	_looks_on_from = ring.global_position + out * SEAT.x + Vector3.UP * SEAT.y
	yaw = atan2(out.x, out.z)
	pitch = -atan2(SEAT.y, SEAT.x)


func looks_on_from() -> Vector3:
	return _looks_on_from


## Against a friend, new guns have to wait for this. Nobody should get a fresh one in
## the middle of a fight.
func appear_at(spot: Node3D) -> void:
	_pack()
	super(spot)


func _stand_up(at: Vector3, with_health: float) -> void:
	_is_impatient = false
	_looks_on_from = Vector3.INF
	super(at, with_health)


## Takes along what you chose for a match of this kind.
func _pack() -> void:
	carry(Settings.loadout.packed(arsenal, rules.mode))
	equip(perks.abilities if rules.has_cards() else Settings.loadout.equipped(abilities, rules.mode))


## On the floors below, a gun that nobody has fired yet would be a present.
func _on_settings_changed() -> void:
	if not (Online.is_playing() or rules.is_together()):
		_pack()


func _paint() -> void:
	super()
	_view.paint(color())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_around(event.screen_relative)


## Turns you by that many counts of the mouse.
func look_around(counts: Vector2) -> void:
	var degrees := Settings.options.mouse_sensitivity * DEGREES_PER_COUNT
	if _view.closer > 1.0:
		degrees *= Settings.options.zoom_sensitivity / _view.closer
	var turn := counts * deg_to_rad(degrees)
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, -MAX_PITCH, MAX_PITCH)


## How many times closer you want to see things right now.
func wanted_zoom() -> float:
	var hands_free := not (hands_off or down) and held_left <= 0.0 and guns.raise_left <= 0.0
	return gun().zoom if hands_free and Input.is_action_pressed("zoom") else 1.0


func is_scoped() -> bool:
	return _view.is_scoped()


func own_camera() -> Camera3D:
	return _view.camera()


func is_seen_from_behind() -> bool:
	return Settings.options.third_person


## Long enough to see how they got you, or to pick a card.
func _wait_after(hit: Hit) -> float:
	return super(hit) if hit.shooter == self and not rules.has_cards() else rules.time_out()


## Whoever dies while hopping still has that key down, so only a press after the first look
## counts. Nor does anybody want to be back without the card that they could have.
func _wants_back() -> bool:
	if down_time >= LOOK and down_left < INF and offer.is_empty() and not hands_off and Input.is_action_just_pressed("jump"):
		_is_impatient = true
	return _is_impatient


## The keys of your guns pick them, from the left to the right.
func _look_at_offer() -> void:
	if down_time < NOT_YET or hands_off:
		return
	for place in offer.size():
		if Input.is_action_just_pressed("gun_%d" % (place + 1)):
			pick(offer[place])
			return


func muzzle() -> Vector3:
	return super() if _view.is_behind() else _view.muzzle()


func free_hand() -> Vector3:
	return super() if _view.is_behind() else _view.free_hand()


func _decide(delta: float) -> void:
	if hands_off:
		_do_nothing()
		return
	_command.move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	_command.yaw = yaw
	_command.pitch = pitch
	_command.jump = Input.is_action_pressed("jump")
	_command.jump_pressed = Input.is_action_just_pressed("jump")
	_command.slide = Input.is_action_pressed("slide")
	_command.slide_pressed = Input.is_action_just_pressed("slide")
	_command.dive_pressed = _slide_key.step(_command.slide_pressed, not state.on_ground(), delta)
	_command.latch = Input.is_action_pressed("latch")
	_command.dash_pressed = Input.is_action_just_pressed("dash")
	_command.kick_by_keys = Settings.options.wall_jump == GameOptions.WallJump.KEYS

	_trigger.fire = Input.is_action_pressed("fire") or Input.is_action_just_pressed("fire")
	_trigger.second = Input.is_action_pressed("zoom")
	_trigger.reload = Input.is_action_just_pressed("reload")
	# The key that takes out the blade also shows it off when it is in hand already.
	_trigger.show_off = Input.is_action_just_pressed("inspect") or (Input.is_action_just_pressed("knife") and gun() is Blade)
	_trigger.choose = _chosen_gun()
	zoomed = clampf(inverse_lerp(1.0, maxf(gun().zoom, 1.01), _view.closer), 0.0, 1.0)
	for place in Loadout.ABILITIES:
		_keys.pressed[place] = Input.is_action_just_pressed("ability_%d" % (place + 1))
		_keys.held[place] = Input.is_action_pressed("ability_%d" % (place + 1))
	if _trigger.fire or guns.wants_fire or guns.charged > 0 or gun() is Blade:
		_trigger.aim = _aim()
	if _keys.pressed.has(true) or uses.wanted.max() > 0.0:
		_keys.aim = _aim()


func _chosen_gun() -> int:
	for place in carried.size() - 1:
		if Input.is_action_just_pressed("gun_%d" % (place + 1)):
			return carried[place]
	if Input.is_action_just_pressed("knife"):
		return carried[-1]
	var place := carried.find(guns.current)
	if Input.is_action_just_pressed("next_gun"):
		return carried[(place + 1) % carried.size()]
	if Input.is_action_just_pressed("previous_gun"):
		return carried[place - 1]
	if Input.is_action_just_pressed("last_gun"):
		return guns.last
	return -1


## From the eyes to whatever is under the crosshair, also in third person.
func _aim() -> Vector3:
	var sight := _view.sight()
	var ahead := -sight.basis.z
	# In third person, nothing between the camera and you counts.
	var start := sight.origin + ahead * maxf((eyes() - sight.origin).dot(ahead), 0.0)
	var target := Trace.line(self, start, start + ahead * RayGun.REACH, self).point
	var way := target - eyes()
	return way.normalized() if way.dot(ahead) > NEAREST_AIM else ahead
