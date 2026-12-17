class_name ArenaEntity
extends Node2D

func capture_view() -> Array:
	return []


func arena_members(group: StringName) -> Array[Node]:
	return get_parent().get_children().filter(func(node: Node) -> bool: return node.is_in_group(group))
