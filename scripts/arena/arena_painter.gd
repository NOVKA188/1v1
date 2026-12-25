class_name ArenaPainter
extends Node3D
## Draws all blocks below it together, in a few big pieces. An arena of hundreds of blocks
## would take too long if each one was drawn on its own.

## Metres. Whatever is in one square of the ground goes into one piece, so that pieces out
## of sight can be left out.
const SQUARE := 24.0


func _ready() -> void:
	# Without a screen there is nobody to draw for.
	if DisplayServer.get_name() == "headless":
		return
	var pieces := {}
	for block: ArenaBlock in find_children("*", "ArenaBlock", true, false):
		var place := global_transform.affine_inverse() * block.global_transform
		var square := Vector2i(floori(place.origin.x / SQUARE + 0.5), floori(place.origin.z / SQUARE + 0.5))
		if not pieces.has(square):
			pieces[square] = BlockMesh.new()
		pieces[square].add(block, place)
	for piece: BlockMesh in pieces.values():
		var shape := MeshInstance3D.new()
		shape.mesh = piece.finish()
		add_child(shape, false, Node.INTERNAL_MODE_BACK)
