extends Node
## Fixed RPC surface. This file must be identical in both projects.

signal requested(peer: int, operation: String, data: Dictionary)
signal input_received(peer: int, match_id: int, sequence: int, axis: float, held: int, pressed: int)
signal updated(event: String, data: Dictionary)
signal framed(match_id: int, tick: int, fighters: Array, entities: Array, active_ids: PackedInt64Array)

const VERSION := 1
const PORT := 7777
const AUTHORITY := 1
const SECOND_LOCAL_SEAT := 1 << 2


@rpc("any_peer", "reliable")
func request(operation: String, data: Dictionary) -> void:
	if multiplayer.is_server():
		requested.emit(multiplayer.get_remote_sender_id(), operation, data)


@rpc("any_peer", "unreliable_ordered")
func motion(match_id: int, sequence: int, axis: float, held: int) -> void:
	if multiplayer.is_server():
		input_received.emit(multiplayer.get_remote_sender_id(), match_id, sequence, axis, held, 0)


@rpc("any_peer", "reliable")
func buttons(match_id: int, sequence: int, axis: float, held: int, pressed: int) -> void:
	if multiplayer.is_server():
		input_received.emit(multiplayer.get_remote_sender_id(), match_id, sequence, axis, held, pressed)


@rpc("authority", "reliable")
func update(event: String, data: Dictionary) -> void:
	updated.emit(event, data)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func frame(match_id: int, tick: int, fighters: Array, entities: Array, active_ids: PackedInt64Array) -> void:
	framed.emit(match_id, tick, fighters, entities, active_ids)
