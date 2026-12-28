class_name Omen
## The sign that somebody has left everywhere on the floors below: a ring, and in it an eye with
## three slits. Those who lived there drew it after a dream, and it is open further on each floor. The
## game never says what it is.

const AROUND := 18
const LID := 7
const SMALL_LID := 4
## How high it is open at most, and how far its slits are apart, as shares of the ring.
const OPEN := 0.62
const APART := 0.2
## How far a line may be from where it should be.
const SHAKES := 0.03


## Around the middle of a wall or of the ground, from point to point: from, to, from, to.
static func lines(radius: float, opens: float, chance: RandomNumberGenerator) -> PackedVector2Array:
	var found := PackedVector2Array()
	_draw(found, AROUND, func(share: float) -> Vector2: return Vector2.from_angle(share * TAU + 0.4), radius, chance)
	_draw_eye(found, LID, radius, opens, chance)
	return found


## Without its ring, wide open, and as if nobody had drawn it by hand.
static func eye(radius: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	_draw_eye(found, SMALL_LID, radius, 1.0, null)
	return found


static func _draw_eye(found: PackedVector2Array, lid_lines: int, radius: float, opens: float, chance: RandomNumberGenerator) -> void:
	for lid: float in [1.0, -1.0]:
		_draw(found, lid_lines, func(share: float) -> Vector2:
			return Vector2(share * 2.0 - 1.0, lid * OPEN * opens * sin(share * PI)) * 0.96, radius, chance)
	for slit: float in [-1.0, 0.0, 1.0]:
		var high := OPEN * opens * (0.72 if slit == 0.0 else 0.55)
		if high * radius > 0.03:
			found.append(Vector2(slit * APART, -high) * radius)
			found.append(Vector2(slit * APART, high) * radius)


static func _draw(found: PackedVector2Array, count: int, at: Callable, radius: float, chance: RandomNumberGenerator) -> void:
	var before := (at.call(0.0) as Vector2) * radius
	for i in count:
		var shake := Vector2(chance.randf_range(-SHAKES, SHAKES), chance.randf_range(-SHAKES, SHAKES)) if chance else Vector2.ZERO
		var next := ((at.call((i + 1.0) / count) as Vector2) + shake) * radius
		found.append(before)
		found.append(next)
		before = next
