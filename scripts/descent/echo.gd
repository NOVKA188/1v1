class_name Echo
extends RefCounted
## Lets the floors below answer: whatever is to be heard there comes back from the walls, for
## longer in the baths than in the offices, and hardly at all in the elevator. It is a single
## effect on everything at once, so it costs next to nothing. No other mode has it.

## Where it is among the effects of the main bus. It comes before the one that keeps everything
## from getting too loud.
const EFFECT := 0
## In a hallway the walls are closer, and in the elevator they are all around you. That changes how
## long it rings and how loud it is.
const IN_HALLWAY := Vector2(0.9, 1.25)
const IN_CABIN := Vector2(0.3, 0.5)
## How quickly it follows from one room into the next, per second.
const PACE := 3.0
## Behind a wall, only what is lower than this gets through as before, in Hz.
const DULL := 850.0
const CLEAR := 5000.0


static func of_main_bus() -> AudioEffectReverb:
	return AudioServer.get_bus_effect(0, EFFECT)


## What is left of it from the last time does not come back.
func begin() -> void:
	of_main_bus().room_size = 0.0
	of_main_bus().wet = 0.0
	AudioServer.set_bus_effect_enabled(0, EFFECT, true)


func stop() -> void:
	AudioServer.set_bus_effect_enabled(0, EFFECT, false)


## Without a room you are in the elevator.
func follow(theme: DepthTheme, room: RoomPlan, delta: float) -> void:
	var shares := IN_CABIN
	if room:
		shares = IN_HALLWAY if room.is_hallway() else Vector2.ONE
	var step := 1.0 - exp(-PACE * delta)
	var effect := of_main_bus()
	effect.room_size = lerpf(effect.room_size, theme.echoes.x * shares.x, step)
	effect.damping = theme.echoes.y
	effect.wet = lerpf(effect.wet, theme.echoes.z * shares.y, step)


static func muffle(sound: AudioStreamPlayer3D, is_behind_a_wall: bool) -> void:
	sound.attenuation_filter_cutoff_hz = DULL if is_behind_a_wall else CLEAR
