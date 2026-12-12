class_name ArenaEntity
extends Node2D
## Only authority instances run physics. Replicas consume render state.

func _enter_tree() -> void:
	if NetworkManager.is_server():
		add_to_group("replicated_entities")


func capture_view() -> Array:
	return []


func apply_view(_values: Array) -> void:
	pass
