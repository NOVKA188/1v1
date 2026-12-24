extends Node
## What others see and hear of a fighter's shots: flashes, lines and marks.

const EXPLOSION := preload("res://audio/explosion.wav")
## A line this wide for a gun that fires one shot at a time.
const THICK := 0.07
const THIN := 0.018

@onready var _fighter: Fighter = get_parent()


func _ready() -> void:
	_fighter.shot_landed.connect(_on_shot_landed)


func _on_shot_landed(gun: RayGun, where: Trace) -> void:
	var heavy := gun is RailGun
	Effects.streak(_fighter, _fighter.muzzle(), where.point, gun.color,
			THICK if heavy else THIN, 0.45 if heavy else 0.08)
	var few := gun.pellets > 1
	if where.target:
		Effects.chips(_fighter, where.point, where.point - where.target.middle(), Color.WHITE, 2 if few else 5)
	elif where.normal != Vector3.ZERO:
		var color := Color.WHITE
		if where.block is ArenaBlock:
			color = where.block.color()
		Effects.chips(_fighter, where.point, where.normal, color.lightened(0.25), 2 if few else 5)
		Effects.mark(_fighter, where.point, where.normal, color.darkened(0.45))
