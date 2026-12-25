class_name SlicedBody
extends CutBody
## Three claws went right through. The four slices slide apart to both sides.

const CLAWS := 3
## How far a cut bends aside on its way through.
const BENDS_BY := 0.16
const SLIDES := 2.1
const PUSHED := 1.4
const FALLS := 2.2


func _come_apart() -> void:
	_aim_at(middle)
	var most := Vector2(FAR, -FAR)
	var wide := 0.0
	for look: MeshInstance3D in looks.values():
		for end in _ends(look):
			var here := end - middle
			most = Vector2(minf(most.x, here.dot(across) - look.mesh.radius), maxf(most.y, here.dot(across) + look.mesh.radius))
			wide = maxf(wide, absf(here.dot(along)))
	bend = BENDS_BY / (wide * wide)
	_tell(&"bend", bend)
	for i in CLAWS + 1:
		var from := lerpf(most.x, most.y, float(i) / (CLAWS + 1)) if i > 0 else -FAR
		var to := lerpf(most.x, most.y, float(i + 1) / (CLAWS + 1)) if i < CLAWS else FAR
		var way := 1.0 if i % 2 else -1.0
		for piece in _slice(from, to):
			var off := along * way * SLIDES + across * (i - CLAWS * 0.5) * 0.7
			piece.fly_off(velocity * 0.6 + hit.push * 0.5 + aim * PUSHED + off + Vector3.UP * 1.2,
					_over(off) * FALLS + any_way() * 0.8, BEAT)
	for look: MeshInstance3D in looks.values():
		look.free()
	_cool_down()
	if not is_own:
		_after(BEAT, _show_claws.bind((most.y - most.x) / (CLAWS + 1)))


## What hangs in the air behind them, with that much space between two claws.
func _show_claws(apart: float) -> void:
	for i in CLAWS:
		Effects.slit(self, middle + across * apart * (i - (CLAWS - 1) * 0.5), along * 2.2, hit.gun.color, 0.1, 0.5)
	Effects.glow(self, middle, hit.gun.color, 1.3, 4.0, 0.3)
	Effects.sparks(self, middle, along, hit.gun.color, 18, 15.0, 22.0, 0.35)
	Effects.chips(self, middle, along + Vector3.UP * 0.4, color, 16, 7.0, 1.8)
