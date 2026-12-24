class_name Nearby
## Finds what is in the same arena as somebody. A replay has an arena of its own, and the
## groups of the tree hold the things of both.


static func all(group: StringName, near: Node3D) -> Array[Node]:
	var world := near.get_world_3d()
	return near.get_tree().get_nodes_in_group(group).filter(func(each: Node3D) -> bool:
		return each.get_world_3d() == world)
