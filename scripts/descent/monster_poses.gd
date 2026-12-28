class_name MonsterPoses
extends RefCounted
## How monsters hold themselves, one function for each kind. All of them follow from what a
## monster is up to and for how long, how far it has come, and a number of its own, so that every
## game shows the same without being told.

const State := Monster.State
const Part := MonsterShape.Part


static func pose(shape: MonsterShape, who: Monster) -> void:
	match who.kind:
		MonsterKind.CRAWLER:
			_crawl(shape, who)
		MonsterKind.STATUE:
			_freeze(shape, who)
		MonsterKind.THROWER:
			_throw(shape, who)
		MonsterKind.BRUTE:
			_charge(shape, who)
		MonsterKind.GIANT:
			_tower(shape, who as Giant)
		MonsterKind.STALKER:
			_stalk(shape, who)


## Up and down again between 0 and 1.
static func _bump(share: float) -> float:
	return sin(clampf(share, 0.0, 1.0) * PI)


## How far whoever is afraid shakes to one side, in metres.
static func _tremble(who: Monster) -> float:
	return sin(who.clock * 52.0 + who.number) * 0.011


## Points on both sides, the left one first.
static func _both(x: float, y: float, z: float) -> Array[Vector3]:
	return [Vector3(-x, y, z), Vector3(x, y, z)]


# --- Crawler --------------------------------------------------------------


## On all fours, with knees and elbows high above the back.
static func _crawl(shape: MonsterShape, who: Monster) -> void:
	var hips := Vector3(0.0, 0.5, 0.3)
	var neck := Vector3(0.0, 0.52, -0.25)
	var hands := _both(0.46, 0.04, -0.62)
	var feet := _both(0.42, 0.04, 0.62)
	var eyes := 1.0
	match who.state:
		State.ASLEEP:
			hips = Vector3(0.0, 0.24, 0.2)
			neck = Vector3(0.0, 0.2, -0.16)
			hands = _both(0.26, 0.04, -0.3)
			feet = _both(0.3, 0.04, 0.12)
			eyes = 0.0
		State.WARN:
			var shake := sin(who.clock * 70.0) * 0.025
			hips = Vector3(shake, 0.62, 0.42)
			neck = Vector3(-shake, 0.26, -0.1)
			hands = _both(0.56, 0.04, -0.3)
			eyes = 1.8
		State.ATTACK:
			hips = Vector3(0.0, 0.5, 0.35)
			neck = Vector3(0.0, 0.62, -0.25)
			hands = _both(0.28, 0.62, -0.98)
			feet = _both(0.24, 0.3, 1.05)
			eyes = 1.8
		State.REST:
			hips.y = 0.36
			neck.y = 0.3
			eyes = 0.6
		State.COWER:
			# As flat as it gets, with its hands over its head.
			hips = Vector3(_tremble(who), 0.2, 0.24)
			neck = Vector3(-_tremble(who), 0.13, -0.12)
			hands = _both(0.1, 0.33, -0.42)
			feet = _both(0.32, 0.04, 0.16)
			eyes = 0.2
		_:
			for i in 4:
				# The left hand goes with the right foot.
				var phase := who.gait * 3.4 + (0.0 if i in [0, 3] else PI)
				var step := Vector3(0.0, maxf(sin(phase), 0.0) * 0.2, cos(phase) * 0.3)
				if i < 2:
					hands[i] += step
				else:
					feet[i - 2] += step
			hips.x += sin(who.gait * 3.4) * 0.05
	var head := neck + Vector3(0.0, 0.1, -0.27)
	shape.ball(Part.HEAD, head, 0.17)
	shape.tube(Part.TRUNK, hips, neck, 0.12, 0.17)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.17, 0.0, 0.0), neck + Vector3(0.17, 0.0, 0.0), 0.09)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + out * 0.17, hands[side], Vector2(0.44, 0.5), out + Vector3.UP * 1.6, Vector3(0.075, 0.055, 0.04))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.1, feet[side], Vector2(0.46, 0.52), out + Vector3.UP * 1.8, Vector3(0.085, 0.06, 0.04))
		shape.ball(Part.EYE_L + side, head + Vector3(out.x * 0.07, 0.04, -0.14), 0.032, eyes)


# --- Statue ---------------------------------------------------------------


## It never moves while somebody can see it, but each time it stands there in another way. The
## closer it is, the further it reaches out.
static func _freeze(shape: MonsterShape, who: Monster) -> void:
	if who.state == State.COWER:
		# The only thing that it ever does while somebody looks.
		_stand(shape, Vector3(0.0, 0.42, 0.12), Vector3(0.0, 0.86, -0.12), _both(0.07, 1.06, -0.32),
				[Vector3(-0.13, 0.07, -0.22), Vector3(0.13, 0.07, 0.2)], 0.0, Vector3(0.0, 0.22, -0.14))
		return
	var reach := 1.0 - clampf((who.gap - 1.5) / 4.5, 0.0, 1.0) if who.state != State.ASLEEP else 0.0
	if who.state in [State.WARN, State.ATTACK]:
		reach = 1.0
	stand_still(shape, who.variant, reach, who.state == State.ATTACK)


## Those that are made of stone never do anything else.
static func stand_still(shape: MonsterShape, variant: int, reach := 0.0, strikes := false) -> void:
	var hands := _both(0.32, 0.86, -0.02)
	match variant % 4:
		0:
			# It covers its face.
			hands = _both(0.07, 1.62, -0.2)
		1:
			hands = [Vector3(-0.3, 0.86, 0.0), Vector3(0.24, 1.35, -0.5)]
		2:
			hands = [Vector3(-0.42, 1.78, -0.2), Vector3(0.3, 0.86, 0.02)]
	for side in 2:
		hands[side] = hands[side].lerp(Vector3(side * 0.44 - 0.22, 1.5, -0.62), reach)
	if strikes:
		hands[1] = Vector3(0.1, 1.1, -0.7)
	var step := 0.16 if variant % 2 else -0.16
	var feet: Array[Vector3] = [Vector3(-0.1, 0.07, -step), Vector3(0.1, 0.07, step)]
	_stand(shape, Vector3(0.0, 0.93, 0.0), Vector3(0.0, 1.42, -reach * 0.16), hands, feet, 0.0)


## Somebody with a wall behind them, and their head on their chest.
static func sit(shape: MonsterShape) -> void:
	_stand(shape, Vector3(0.0, 0.14, -0.04), Vector3(0.03, 0.63, 0.06), [Vector3(-0.42, 0.06, -0.18), Vector3(0.36, 0.07, -0.36)],
			[Vector3(-0.17, 0.07, -0.88), Vector3(0.24, 0.07, -0.7)], 0.0, Vector3(0.05, 0.19, -0.17))


## Somebody on their face, with one arm stretched out.
static func lie(shape: MonsterShape) -> void:
	_stand(shape, Vector3(0.0, 0.13, 0.2), Vector3(0.05, 0.13, -0.32), [Vector3(-0.42, 0.06, -0.88), Vector3(0.6, 0.06, 0.2)],
			[Vector3(-0.2, 0.06, 1.06), Vector3(0.24, 0.06, 0.98)], 0.0, Vector3(0.05, 0.0, -0.28))


## Somebody on two legs, with the same measures as you.
static func _stand(shape: MonsterShape, hips: Vector3, neck: Vector3, hands: Array[Vector3], feet: Array[Vector3], eyes: float, up := Vector3(0.0, 0.27, -0.02)) -> void:
	var head := neck + up
	shape.ball(Part.HEAD, head, 0.165)
	shape.tube(Part.TRUNK, hips, neck, 0.15, 0.17)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.23, 0.0, 0.0), neck + Vector3(0.23, 0.0, 0.0), 0.085)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + out * 0.27, hands[side], Vector2(0.31, 0.31), out * 0.6 + Vector3(0.0, -1.0, 0.3), Vector3(0.075, 0.07, 0.065))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.1, feet[side], Vector2(0.44, 0.44), Vector3(0.0, 0.5, -1.0), Vector3(0.1, 0.09, 0.08))
		shape.ball(Part.EYE_L + side, head + Vector3(out.x * 0.065, 0.02, -0.135), 0.036, eyes)


# --- Thrower --------------------------------------------------------------


## Thin, tall and slow, with arms down to its knees. Its head is a lamp that it takes off.
static func _throw(shape: MonsterShape, who: Monster) -> void:
	var sway := sin(who.gait * 2.2) * 0.05
	var hips := Vector3(sway, 1.05, 0.0)
	var neck := Vector3(-sway, 1.62, -0.06)
	var swing := sin(who.gait * 2.2) * 0.3
	var hands: Array[Vector3] = [Vector3(-0.32, 0.72, swing * 0.6), Vector3(0.32, 0.72, -swing * 0.6)]
	var feet: Array[Vector3] = [Vector3(-0.12, 0.06 + maxf(cos(who.gait * 2.2), 0.0) * 0.08, -swing),
			Vector3(0.12, 0.06 + maxf(-cos(who.gait * 2.2), 0.0) * 0.08, swing)]
	var head := neck + Vector3(0.0, 0.32, 0.0)
	var size := 1.0
	var glow := 1.0
	match who.state:
		State.ASLEEP:
			neck = Vector3(0.0, 1.5, -0.24)
			head = neck + Vector3(0.0, 0.2, -0.2)
			glow = 0.12
		State.WARN:
			var up := smoothstep(0.25, 0.8, who.clock / Thrower.WARNS)
			hands[1] = head.lerp(Vector3(0.45, 2.15, 0.35), up)
			head = hands[1] + Vector3(0.0, 0.1, 0.0)
			glow = 1.0 + 1.2 * up
		State.ATTACK:
			hands[1] = Vector3(0.12, 1.35, -0.75)
			neck.z -= 0.18
			size = 0.0
		State.REST:
			size = smoothstep(0.45, 0.95, who.clock / Thrower.RESTS)
			hands = [Vector3(-0.2, 1.75, -0.12), Vector3(0.2, 1.75, -0.12)]
		State.COWER:
			# It holds its hands over its light.
			hips = Vector3(_tremble(who), 0.42, 0.2)
			neck = Vector3(-_tremble(who), 0.92, -0.08)
			head = neck + Vector3(0.0, 0.18, -0.16)
			hands = _both(0.1, 1.12, -0.42)
			feet = _both(0.18, 0.06, -0.12)
			glow = 0.08
	shape.ball(Part.HEAD, head, 0.2 * size, glow)
	shape.tube(Part.TRUNK, hips, neck, 0.1, 0.13)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.2, -0.02, 0.0), neck + Vector3(0.2, -0.02, 0.0), 0.07)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + out * 0.23, hands[side], Vector2(0.46, 0.5), out * 0.7 + Vector3(0.0, -0.6, 0.5), Vector3(0.06, 0.05, 0.045))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.08, feet[side], Vector2(0.52, 0.52), Vector3.FORWARD, Vector3(0.075, 0.065, 0.055))
		# Two dark holes in the light.
		shape.ball(Part.EYE_L + side, head + Vector3(out.x * 0.08, 0.02, -0.165) * size, 0.045 * size)


# --- Brute ----------------------------------------------------------------


## As wide as a door, with a small head between its shoulders.
static func _charge(shape: MonsterShape, who: Monster) -> void:
	var phase := who.gait * 1.7
	var hips := Vector3(sin(phase) * 0.08, 1.0 + absf(cos(phase)) * 0.05, 0.05)
	var neck := Vector3(-sin(phase) * 0.08, 1.78, -0.2)
	var hands: Array[Vector3] = [Vector3(-0.72, 0.72, -0.12 + sin(phase) * 0.4), Vector3(0.72, 0.72, -0.12 - sin(phase) * 0.4)]
	var feet: Array[Vector3] = [Vector3(-0.27, 0.1 + maxf(cos(phase), 0.0) * 0.16, -sin(phase) * 0.45),
			Vector3(0.27, 0.1 + maxf(-cos(phase), 0.0) * 0.16, sin(phase) * 0.45)]
	var eyes := 1.0
	match who.state:
		State.ASLEEP:
			hips = Vector3(0.0, 0.5, 0.2)
			neck = Vector3(0.0, 1.15, -0.2)
			hands = _both(0.5, 0.16, -0.4)
			feet = _both(0.36, 0.1, -0.45)
			eyes = 0.0
		State.WARN:
			# First it draws itself up, and then it bends down to run.
			var share := who.clock / Brute.WARNS
			var up := _bump(share * 1.4)
			hips.x = 0.0
			neck = Vector3(sin(who.clock * 60.0) * 0.02, 1.72 + up * 0.2, -0.45 + up * 0.55)
			hands = _both(0.75 + up * 0.35, 0.95 + up * 0.75, -0.2)
			feet = _both(0.36, 0.1, 0.1)
			eyes = 2.0
		State.ATTACK:
			hips = Vector3(0.0, 0.95, 0.3)
			neck = Vector3(0.0, 1.38, -0.5)
			var stride := who.gait * 1.3
			hands = [Vector3(-0.62, 0.75, 0.25 + sin(stride) * 0.35), Vector3(0.62, 0.75, 0.25 - sin(stride) * 0.35)]
			feet = [Vector3(-0.25, 0.1 + maxf(cos(stride), 0.0) * 0.2, 0.2 - sin(stride) * 0.6),
					Vector3(0.25, 0.1 + maxf(-cos(stride), 0.0) * 0.2, 0.2 + sin(stride) * 0.6)]
			eyes = 2.0
		State.REST:
			var reel := sin(who.clock * 5.0) * 0.12
			hips = Vector3(0.0, 0.62, 0.2)
			neck = Vector3(reel, 1.3, -0.12)
			hands = _both(0.55, 0.14, -0.5)
			feet = [Vector3(-0.3, 0.1, 0.65), Vector3(0.3, 0.1, -0.3)]
			eyes = 0.35
		State.COWER:
			hips = Vector3(_tremble(who), 0.5, 0.25)
			neck = Vector3(-_tremble(who), 0.98, -0.22)
			hands = _both(0.2, 1.3, -0.55)
			feet = _both(0.36, 0.1, -0.35)
			eyes = 0.15
	var head := neck + Vector3(0.0, 0.2, -0.24)
	shape.ball(Part.HEAD, head, 0.17)
	shape.tube(Part.TRUNK, hips, neck, 0.27, 0.36)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.38, -0.02, 0.0), neck + Vector3(0.38, -0.02, 0.0), 0.23)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + out * 0.5 + Vector3(0.0, -0.06, 0.0), hands[side], Vector2(0.55, 0.58), out + Vector3(0.0, -0.2, 0.6), Vector3(0.17, 0.14, 0.19))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.2, feet[side], Vector2(0.52, 0.52), Vector3.FORWARD, Vector3(0.2, 0.16, 0.13))
		shape.ball(Part.EYE_L + side, head + Vector3(out.x * 0.07, 0.03, -0.14), 0.036, eyes)


# --- Stalker --------------------------------------------------------------


## It stands there without a move, but its head sinks to one side, very slowly. When it has had
## enough, it throws its arms out and screams, and then it runs bent down, with long steps.
static func _stalk(shape: MonsterShape, who: Monster) -> void:
	var share := who.clock / Stalker.SCREAMS
	var shake := sin(who.clock * 75.0) * 0.035
	match who.state:
		State.LURK:
			loom(shape, minf(who.clock * 0.06, 0.4))
		State.SCREAM:
			var out := smoothstep(0.0, 0.25, share)
			_stretch(shape, Vector3(0.0, 1.16, 0.05), Vector3(shake, 1.86, 0.1 - out * 0.4),
					_both(0.34 + out * 0.66, 0.62 + out * 1.0, -0.1 - out * 0.35), _both(0.13 + out * 0.12, 0.05, 0.0), Vector3(-shake * 2.0, 0.22, -0.14), 1.0 + out * 1.4)
		State.WARN:
			_run(shape, who, [Vector3(-0.5, 1.2, -0.95), Vector3(0.55, 2.5, 0.05)])
		State.ATTACK:
			_run(shape, who, [Vector3(-0.6, 1.0, 0.1), Vector3(-0.25, 0.75, -1.35)])
		_:
			var swing := sin(who.gait * 1.5) * 0.5
			_run(shape, who, [Vector3(-0.42, 0.95, -0.75 + swing), Vector3(0.42, 0.95, -0.75 - swing)])


## Bent down, with its head ahead of the rest. If it stands still, it only waits for you.
static func _run(shape: MonsterShape, who: Monster, hands: Array[Vector3]) -> void:
	var phase := who.gait * 1.5
	var feet: Array[Vector3] = [Vector3(-0.14, 0.05 + maxf(cos(phase), 0.0) * 0.35, -sin(phase) * 0.72),
			Vector3(0.14, 0.05 + maxf(-cos(phase), 0.0) * 0.35, sin(phase) * 0.72)]
	_stretch(shape, Vector3(0.0, 1.02 + absf(cos(phase)) * 0.06, 0.12), Vector3(-sin(phase) * 0.06, 1.55, -0.5), hands, feet, Vector3(0.0, 0.17, -0.2), 1.8)


## Taller than any door, with arms down to its knees. It only stands there and looks at you.
static func loom(shape: MonsterShape, tilt := 0.05) -> void:
	_stretch(shape, Vector3(0.0, 1.2, 0.0), Vector3(0.0, 1.92, -0.1), _both(0.34, 0.62, -0.1), _both(0.13, 0.05, 0.0), Vector3(sin(tilt) * 0.26, cos(tilt) * 0.25, -0.1), 1.0)


## Somebody who is far too long and thin.
static func _stretch(shape: MonsterShape, hips: Vector3, neck: Vector3, hands: Array[Vector3], feet: Array[Vector3], up: Vector3, eyes: float) -> void:
	var head := neck + up
	var aside := Vector3(up.y, -up.x, 0.0).normalized()
	shape.ball(Part.HEAD, head, 0.15)
	shape.tube(Part.TRUNK, hips, neck, 0.09, 0.13)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.21, -0.03, 0.0), neck + Vector3(0.21, -0.03, 0.0), 0.07)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + out * 0.25, hands[side], Vector2(0.62, 0.68), out + Vector3(0.0, 0.0, 0.6), Vector3(0.055, 0.045, 0.035))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.08, feet[side], Vector2(0.6, 0.6), Vector3.FORWARD, Vector3(0.07, 0.055, 0.045))
		shape.ball(Part.EYE_L + side, head + aside * out.x * 0.06 + Vector3(0.0, 0.02, -0.125), 0.024, eyes)


# --- Giant ----------------------------------------------------------------


## The figure from the door with a lamp for a head. It is built as big as you, and then drawn
## many times as big.
static func _tower(shape: MonsterShape, who: Giant) -> void:
	var phase := who.gait * 0.95
	var hips := Vector3(sin(phase) * 0.03, 0.9, 0.0)
	var neck := Vector3(-sin(phase) * 0.03, 1.38, 0.0)
	var hands: Array[Vector3] = [Vector3(-0.36, 0.82, sin(phase) * 0.2), Vector3(0.36, 0.82, -sin(phase) * 0.2)]
	var feet: Array[Vector3] = [Vector3(-0.12, 0.08 + maxf(cos(phase), 0.0) * 0.1, -sin(phase) * 0.3),
			Vector3(0.12, 0.08 + maxf(-cos(phase), 0.0) * 0.1, sin(phase) * 0.3)]
	var glow := 1.0
	var turn := 0.0
	var share := who.clock / float(Giant.WARN_TIMES[who.act])
	match [who.state, who.act]:
		[Monster.State.ASLEEP, _]:
			hips = Vector3(0.0, 0.42, 0.1)
			neck = Vector3(0.0, 0.88, -0.14)
			hands = _both(0.3, 0.07, -0.35)
			feet = _both(0.2, 0.08, -0.3)
			glow = 0.03
		[Monster.State.WARN, Giant.Act.STOMP]:
			var up := smoothstep(0.0, 0.7, share)
			feet = [Vector3(-0.14, 0.08, 0.05), Vector3(0.14, 0.08 + up * 0.55, -0.12 - up * 0.2)]
			hands = _both(0.5 + up * 0.1, 0.9 + up * 0.35, 0.0)
			neck.z = up * 0.1
		[Monster.State.ATTACK, Giant.Act.STOMP]:
			hips.y = 0.78
			neck = Vector3(0.0, 1.22, -0.12)
			feet = [Vector3(-0.14, 0.08, 0.18), Vector3(0.14, 0.08, -0.34)]
			hands = _both(0.44, 0.62, -0.1)
		[Monster.State.WARN, Giant.Act.SLAM]:
			hands[1] = Vector3(0.72, 1.5, 0.35)
			neck.x = 0.06
		[Monster.State.ATTACK, Giant.Act.SLAM]:
			var swept := smoothstep(0.0, 0.25, who.clock)
			hands[1] = Vector3(0.75, 0.75, -0.2).lerp(Vector3(-0.5, 0.45, -0.6), swept)
			neck = Vector3(-0.08, 1.24, -0.22)
			hips.y = 0.82
		[Monster.State.WARN, Giant.Act.SPIN]:
			hips.y = 0.74
			neck = Vector3(0.0, 1.16, -0.1)
			hands = [Vector3(0.3, 1.0, -0.3), Vector3(-0.3, 1.0, -0.3)]
		[Monster.State.ATTACK, Giant.Act.SPIN]:
			turn = who.clock / float(Giant.TIMES[who.act]) * TAU
			hands = _both(0.92, 0.75, 0.0)
			for side in 2:
				hands[side] = hands[side].rotated(Vector3.UP, turn)
			hips.y = 0.84
		[Monster.State.WARN, Giant.Act.BEAM], [Monster.State.ATTACK, Giant.Act.BEAM]:
			# It holds its head with both hands.
			hands = _both(0.2, 1.58, -0.1)
			glow = 1.6
		[_, Giant.Act.CALL]:
			if who.state != Monster.State.REST:
				hands = _both(0.62, 1.95, -0.05)
				neck.z = 0.12
				glow = 0.15 + 0.1 * sin(who.clock * 40.0)
		[Monster.State.REST, _]:
			neck = Vector3(0.0, 1.28, -0.16)
			hands = _both(0.34, 0.72, -0.12)
			glow = 0.8
	var head := neck + Vector3(0.0, 0.17, 0.0)
	shape.ball(Part.HEAD, head, 0.2, glow)
	shape.tube(Part.TRUNK, hips, neck + Vector3.DOWN * 0.14, 0.16, 0.18)
	shape.tube(Part.SHOULDERS, neck + Vector3(-0.22, -0.14, 0.0), neck + Vector3(0.22, -0.14, 0.0), 0.09)
	for side in 2:
		var out := Vector3(side * 2.0 - 1.0, 0.0, 0.0)
		var arm := out.rotated(Vector3.UP, turn)
		shape.limb(Part.UPPER_L + side, Part.FOREARM_L + side, neck + arm * 0.27 + Vector3.DOWN * 0.14, hands[side], Vector2(0.33, 0.33), arm * 0.8 + Vector3(0.0, -0.8, 0.3), Vector3(0.08, 0.075, 0.07))
		shape.limb(Part.THIGH_L + side, Part.SHIN_L + side, hips + out * 0.1, feet[side], Vector2(0.43, 0.43), Vector3.FORWARD, Vector3(0.1, 0.09, 0.085))
		shape.ball(Part.EYE_L + side, head, 0.0)
