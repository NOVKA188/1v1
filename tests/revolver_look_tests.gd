extends "res://tests/fight_case.gd"
## How a revolver shows and sounds how many of its bullets are ready, for its fighter and
## for everybody else.

var _gun: Revolver = _guns[REVOLVER]


func test_a_chamber_lights_up_for_every_bullet_that_gets_ready() -> void:
	var state := _full()
	var model := _model()
	_look(model, state)
	_check(_lit(model, "Light*") == 0 and _lit(model, "Vent*") == 0 and _lit(model, "Glow") == 0, "dark at rest")
	var last := 0.0
	for bullets in range(1, Revolver.CHAMBERS + 1):
		state.charged = bullets
		_look(model, state)
		_check(_lit(model, "Light*") == bullets and _lit(model, "Vent*") == bullets,
				"%d ready, %d chambers and %d openings lit" % [bullets, _lit(model, "Light*"), _lit(model, "Vent*")])
		var wide: float = model.get_node("Held/Glow").scale.x
		_check(_lit(model, "Glow") == 1 and wide > last, "and the light at the muzzle is %.0f mm wide" % (wide * 1000.0))
		last = wide
	state.charged = 0
	_look(model, state)
	_check(_lit(model, "Light*") == 0 and _lit(model, "Vent*") == 0 and _lit(model, "Glow") == 0, "dark again without a bullet")
	model.free()


func test_lights_follow_when_several_come_or_go_at_once() -> void:
	var state := _full()
	var model := _model()
	for bullets: int in [4, 0, 1, 5, 2, 0]:
		state.charged = bullets
		_look(model, state, 1)
		_check(_lit(model, "Light*") == bullets and _lit(model, "Vent*") == bullets, "%d at once" % bullets)
	model.free()


func test_each_bullet_turns_the_cylinder_and_pulls_the_hammer() -> void:
	var state := _full()
	var model := _model()
	_look(model, state)
	var cylinder: Node3D = model.get_node("Held/Crane/Cylinder")
	var hammer: Node3D = model.get_node("Held/Hammer")
	for bullets in range(1, Revolver.CHAMBERS + 1):
		var before := cylinder.basis
		var back := hammer.rotation.x
		state.charged = bullets
		_look(model, state)
		_near(rad_to_deg(before.x.angle_to(cylinder.basis.x)), 360.0 / Revolver.CHAMBERS, 0.5, "degrees on with number %d" % bullets)
		_check(hammer.rotation.x > back + 0.05, "the hammer goes back to %.0f degrees" % rad_to_deg(hammer.rotation.x))
		var newest: Node3D
		for light: Node3D in cylinder.find_children("Light*"):
			if light.visible and (newest == null or (cylinder.basis * light.position).y > (cylinder.basis * newest.position).y):
				newest = light
		_near((cylinder.basis * newest.position).x, 0.0, 0.001, "metres aside is the one under the hammer")
	model.free()


func test_it_only_trembles_with_all_of_them() -> void:
	var state := _full()
	var model := _model()
	for bullets in range(Revolver.CHAMBERS + 1):
		state.charged = bullets
		_look(model, state)
		var furthest := 0.0
		for i in 60:
			_look(model, state, 1)
			furthest = maxf(furthest, model.get_node("Held").position.length())
		if bullets < Revolver.CHAMBERS:
			_check(furthest < 0.0001, "calm with %d" % bullets)
		else:
			_between(furthest, 0.0006, 0.003, "metres with all %d" % bullets)
	model.free()


func test_new_bullets_come_in_a_ring() -> void:
	var g := Hands.new([_gun])
	g.state.loaded[0] = 0
	var model := _model()
	_look(model, g.state)
	g.press_reload()
	var open := 0.0
	var seen := {}
	while g.state.is_loading:
		g.wait(TICK)
		_look(model, g.state, 1)
		open = maxf(open, model.get_node("Held/Crane").rotation.z)
		for part: String in ["Cases", "Loader"]:
			if model.get_node("Held/" + part).visible:
				seen[part] = g.state.loading(_gun)
		if not model.get_node("Held/Crane/Cylinder/Rims").visible:
			seen["empty"] = true
	_check(open > 1.0, "the cylinder swings out by %.0f degrees" % rad_to_deg(open))
	_check(seen.has("empty") and seen.has("Cases") and seen.has("Loader"), "old cases fall out, and new ones come")
	_look(model, g.state)
	_check(model.get_node("Held/Crane/Cylinder/Rims").visible and absf(model.get_node("Held/Crane").rotation.z) < 0.001, "then it is shut and full")
	model.free()


func test_everybody_hears_a_click_for_every_bullet() -> void:
	await _face_off(6.0)
	_shooter.take_out(REVOLVER)
	await _wait(0.4)
	var clicks := await _clicks(_gun.charge_time * (Revolver.CHAMBERS + 1.5))
	_check(clicks.size() == Revolver.CHAMBERS, "%d of them" % clicks.size())
	for i in clicks.size() - 1:
		_check(clicks[i + 1] > clicks[i], "number %d is higher (%.2f)" % [i + 2, clicks[i + 1]])
	_check(_player_of(_gun.full_sound).playing, "one more sound tells that all of them are ready")
	_shooter.quiet_for = 30.0
	_shooter.guns.charged = 0
	_shooter._trigger.fire = false
	await _wait(0.1)
	_check(_shooter.quiet_for >= 30.0, "nothing to hear when they are gone")
	await _clicks(0.0)
	_check(_shooter.quiet_for < 1.0, "and whoever gets one ready is not silent")


func test_more_bullets_sound_and_look_heavier() -> void:
	await _face_off(6.0)
	_shooter.take_out(REVOLVER)
	await _wait(0.4)
	var model: GunModel = _shooter.get_node("Body")._gun
	var sizes := []
	for bullets: int in [1, 3, Revolver.CHAMBERS]:
		_shooter.guns.loaded[REVOLVER] = _gun.shots
		await _clicks(_gun.charge_time * (bullets - 0.5))
		_shooter._trigger.fire = false
		await _wait(2.0 * TICK)
		_check(_shooter.guns.burst == bullets, "%d leave" % bullets)
		_check(_player_of(_gun.sound).playing, "you hear the shot")
		var blow := _player_of(_gun.burst_sound)
		if bullets == 1:
			_check(blow == null, "and nothing else")
		else:
			_check(blow.playing, "with a blow of %.1f dB at %.2f" % [blow.volume_db, blow.pitch_scale])
		sizes.append([model._flash.scale.x / 1.1, blow.volume_db if blow else -INF])
		await _wait(1.2)
	_check(sizes[1][0] > sizes[0][0] and sizes[2][0] > sizes[1][0], "flashes of %.2f, %.2f and %.2f" % [sizes[0][0], sizes[1][0], sizes[2][0]])
	_check(sizes[2][1] > sizes[1][1], "the more, the louder")


## Holds the trigger that long, and returns how high each click was.
func _clicks(seconds: float) -> Array[float]:
	var heard: Array[float] = []
	_shooter._trigger.fire = true
	for i in maxi(roundi(seconds / TICK), 4):
		await tree.physics_frame
		await tree.process_frame
		var sound := _player_of(_gun.charge_sound)
		if sound and sound.playing and (heard.is_empty() or sound.pitch_scale != heard[-1]):
			heard.append(sound.pitch_scale)
	return heard


## What plays that sound of the shooter, if it was ever needed.
func _player_of(stream: AudioStream) -> AudioStreamPlayer3D:
	for sound: AudioStreamPlayer3D in _shooter.get_node("Sounds").find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.stream == stream:
			return sound
	return null


func _full() -> GunState:
	return Hands.new([_gun]).state


func _model() -> GunModel:
	var model: GunModel = _gun.model.instantiate()
	stage.add_child(model)
	return model


## Lets it move for a while.
func _look(model: GunModel, state: GunState, ticks := 90) -> void:
	for i in ticks:
		model.step(TICK)
		model.work(state, _gun)


func _lit(model: GunModel, which: String) -> int:
	return model.find_children(which).filter(func(light: Node3D) -> bool: return light.visible).size()
