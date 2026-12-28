class_name Switchboard
extends Node3D
## The box on the wall next to the elevator. It has a socket for each fuse that is missing, and a
## lamp for everything else that there is to do on this floor. So whoever stands there sees at a
## glance how far it is.

const AT := Vector3(3.25, 1.45, -3.5)
## Whoever brings a fuse has to come this close to this place, in metres.
const STANDS := Vector3(3.25, 0.0, -4.6)
const REACH := 2.0
const GAP := 0.3
const HIGH := 0.8
const DEEP := 0.14

var _signs: Array[MeshInstance3D] = []


func _init(jobs: Array[ErrandPlan.Job]) -> void:
	position = AT
	# It looks into the first room.
	rotation.y = PI
	var wide := GAP * jobs.size() + 0.2
	PlainShapes.box(self, Vector3(wide, HIGH, DEEP), Vector3(0.0, 0.0, DEEP * 0.5), PlainShapes.painted(Chore.DARK))
	PlainShapes.box(self, Vector3(wide + 0.1, 0.07, DEEP + 0.08), Vector3(0.0, HIGH * 0.5, DEEP * 0.5), PlainShapes.painted(Chore.STEEL))
	for i in jobs.size():
		var x := (i - (jobs.size() - 1) * 0.5) * GAP
		var is_fuse := jobs[i].kind == ErrandPlan.Kind.FUSE
		var size := Vector3(0.13, 0.5, 0.1) if is_fuse else Vector3(0.17, 0.17, 0.06)
		PlainShapes.box(self, size + Vector3(0.05, 0.05, -0.03), Vector3(x, 0.0, DEEP + 0.01), PlainShapes.painted(Chore.STEEL.darkened(0.3)))
		_signs.append(PlainShapes.box(self, size, Vector3(x, 0.0, DEEP + 0.03), PlainShapes.shining(Color.BLACK)))


func is_in_reach(who: Fighter) -> bool:
	return Chore.is_close(who, STANDS, REACH)


## A fuse is only there once it is in. Everything else has a lamp that changes its colour.
func show_progress(chores: Array[Chore]) -> void:
	for i in chores.size():
		var is_fuse := chores[i] is Fuse
		_signs[i].visible = chores[i].is_done() or not is_fuse
		var color := Chore.READY if chores[i].is_done() and not is_fuse else Chore.TO_DO
		_signs[i].material_override = PlainShapes.shining(color)
