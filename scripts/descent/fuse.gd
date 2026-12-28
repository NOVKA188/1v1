class_name Fuse
extends Chore
## A fuse that lies somewhere on a floor below. Whoever walks over it takes it along in both hands,
## and it belongs into the box next to the elevator. It glows and beeps, so it can be found in the
## dark.

## How close somebody has to come, in metres. Whoever put it down has to go that far before they
## take it again, or stay there for so many seconds. Nobody else takes it right away either, because
## it is put down when there is something to shoot at.
const TAKES := 1.1
const LEAVES := 1.7
const STAYS := 3.0
const LIES := 1.0
const HIGH := 0.12
## On the ground it is so many times as big as in your hands, or nobody would see it.
const BIGGER := 1.9
const CARRIED_AT := 1.1
## Seconds between two beeps, how loud they are, in dB, how far they are heard as if it was right
## there, and from where on nobody hears them, in metres. They only have to tell that there is one in
## the next room, and nobody should get tired of them.
const BEEPS := 4.0
const LOUD := -17.0
const NEAR := 7.0
const FAR := 26.0

## The same for everybody who carries one.
static var _in_hand := Burden.new()

var _model: Node3D
var _light: OmniLight3D
var _beep: AudioStreamPlayer3D
var _wait := 0.0
## Where whoever carries it last stood on solid ground.
var _ground := Vector3.ZERO
## Whoever has put it down last, and how many seconds ago.
var _tired: Fighter
var _down_for := INF


func _init(what: ErrandPlan.Job) -> void:
	super(what)
	_ground = what.at
	_wait = fmod(what.at.x * 0.37 + what.at.z * 0.61, BEEPS)
	_model = _in_hand.model.instantiate()
	_model.position = Vector3(0.27 * BIGGER, HIGH, 0.0)
	_model.scale = Vector3.ONE * BIGGER
	rotation.y = what.at.x + what.at.z
	add_child(_model)
	_light = PlainShapes.lamp(self, TO_DO, 5.0, 1.1, Vector3.UP * 0.6)
	_beep = PlainShapes.voice(self, preload("res://audio/fuse_beep.wav"), LOUD, NEAR)
	_beep.max_distance = FAR


func step(errand: Errand, living: Array[Fighter], delta: float) -> void:
	_down_for += delta
	if not is_instance_valid(_tired) or _down_for > STAYS or not is_close(_tired, position, LEAVES):
		_tired = null
	if state == State.HELD:
		_go_along(errand)
	elif state == State.WAITS and errand.decides and _down_for > LIES:
		for who in living:
			if who != _tired and is_close(who, position, TAKES) and errand.is_free(who):
				errand.turn(self, State.HELD, who, position)
				return


func _go_along(errand: Errand) -> void:
	var is_there := is_instance_valid(holder) and not holder.down
	if is_there:
		position = holder.position + Vector3.UP * CARRIED_AT
		if holder.state.on_ground():
			_ground = holder.position
	if not errand.decides:
		return
	if not is_there:
		errand.turn(self, State.WAITS, null, _ground)
	elif errand.board.is_in_reach(holder):
		errand.turn(self, State.DONE, null, errand.board.position)


## They have had enough of it.
func put_down(errand: Errand) -> void:
	_tired = holder
	_down_for = 0.0
	errand.turn(self, State.WAITS, null, _ground)


func turn_to(next: State, who: Fighter, at: Vector3, quietly := false) -> void:
	free_hands()
	super(next, who, at, quietly)
	position = at
	if who:
		_ground = who.position
		who.burden = _in_hand
	_model.visible = next == State.WAITS
	_light.visible = next != State.DONE
	if not quietly:
		var sound := {
			State.WAITS: preload("res://audio/fuse_down.wav"), State.HELD: preload("res://audio/fuse_up.wav"),
			State.DONE: preload("res://audio/fuse_in.wav"),
		}[next] as AudioStream
		Effects.sound(self, at, sound, 0.0 if next == State.DONE else -5.0)


func free_hands() -> void:
	if is_instance_valid(holder):
		holder.burden = null


## The floor goes, and nobody takes anything along.
func _exit_tree() -> void:
	free_hands()


func _process(delta: float) -> void:
	_wait -= delta
	if state == State.WAITS and _wait <= 0.0:
		_wait = BEEPS
		if not _is_seen():
			_beep.play()
	# It shines up along with each beep.
	_light.light_energy = 0.7 + 0.9 * maxf(1.0 - (BEEPS - _wait) * 1.6, 0.0)


## Whoever sees it glow does not need to hear it, too.
func _is_seen() -> bool:
	var camera := get_viewport().get_camera_3d()
	var top := global_position + Vector3.UP * 0.5
	return camera != null and camera.global_position.distance_to(top) < Murk.HIDES and Trace.is_clear(self, camera.global_position, top)
