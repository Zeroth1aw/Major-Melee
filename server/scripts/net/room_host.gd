extends Node

const ARENA := preload("res://scenes/arena.tscn")
const MAX_PEERS := 24
const MAX_ROOMS := 8
const LOAD_SECONDS := 20
const BATCH_BYTES := 1050
const CODE_REUSE_DELAY_MS := 120000

enum Phase { LOBBY, LOADING, PLAYING, RESULTS }

class Room:
	var id: int
	var code: String
	var owner: int
	var capacity: int
	var members: Dictionary[int, Dictionary] = {}
	var loaded: Dictionary[int, bool] = {}
	var phase := Phase.LOBBY
	var match_id := 0
	var viewport: SubViewport
	var arena: MatchArena

var _rooms: Dictionary[String, Room] = {}
var _membership: Dictionary[int, Room] = {}
var _connected: Dictionary[int, bool] = {}
var _room_id := 0
var _match_id := 0
var _player_id := 0
var _retired_codes: Dictionary[String, int] = {}


func _ready() -> void:
	var port := Gateway.PORT
	var args := OS.get_cmdline_user_args()
	var index := args.find("--port")
	if index >= 0:
		if index + 1 == args.size() or not args[index + 1].is_valid_int():
			push_error("Expected a numeric UDP port")
			get_tree().quit(2)
			return
		port = args[index + 1].to_int()
	if port < 1 or port > 65535:
		push_error("Port must be between 1 and 65535")
		get_tree().quit(2)
		return
	var network := ENetMultiplayerPeer.new()
	var err := network.create_server(port, MAX_PEERS)
	if err != OK:
		push_error("Could not listen on UDP %d: %s" % [port, error_string(err)])
		get_tree().quit(1)
		return
	network.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = network
	multiplayer.peer_disconnected.connect(_disconnected)
	Gateway.requested.connect(_request)
	Gateway.input_received.connect(_input_received)
	print("[NET] Listening port=%d protocol=%d" % [port, Gateway.VERSION])


func _send(peer: int, event: String, data: Dictionary = {}) -> void:
	Gateway.update.rpc_id(peer, event, data)


func _broadcast(room: Room, event: String, data: Dictionary) -> void:
	for peer: int in room.members:
		_send(peer, event, data)


func _error(peer: int, reason: String) -> void:
	_send(peer, "error", {"reason": reason})


func _request(peer: int, operation: String, data: Dictionary) -> void:
	if operation == "hello":
		if data.get("version") != Gateway.VERSION:
			_error(peer, "version")
			return
		if not _connected.has(peer):
			_connected[peer] = true
			_send(peer, "welcome", {"characters": _catalog(), "skills": SkillCatalog.get_all()})
		return
	if not _connected.has(peer):
		return
	var room: Room = _membership.get(peer)
	match operation:
		"create":
			var capacity: Variant = data.get("capacity", 2)
			if capacity is int and capacity in [2, 3]:
				_create(peer, capacity, room)
		"join":
			var code: Variant = data.get("code", "")
			if code is String and code.length() == 6:
				_join(peer, code, room)
			else:
				_error(peer, "invalid_code")
		"leave":
			if room:
				_leave(peer, room, false)
		"choose":
			if _in_room(room, data) and room.phase in [Phase.LOBBY, Phase.RESULTS]:
				_choose(peer, room, data)
		"ready":
			if _in_room(room, data) and room.phase in [Phase.LOBBY, Phase.RESULTS]:
				_ready_player(peer, room)
		"loaded":
			if _in_room(room, data) and room.phase == Phase.LOADING and data.get("match_id") == room.match_id:
				room.loaded[peer] = true
				if room.loaded.size() == room.members.size():
					room.phase = Phase.PLAYING
					room.arena.process_mode = Node.PROCESS_MODE_INHERIT
					_broadcast(room, "play", {"match_id": room.match_id})
					print("[NET] Playing room=%d match=%d players=%d" % [room.id, room.match_id, room.members.size()])


func _in_room(room: Room, data: Dictionary) -> bool:
	return room != null and room.id == data.get("room_id")


func _catalog() -> Array:
	var characters := []
	for character: CharacterData in CharacterDB.get_all():
		characters.append({"id": character.id, "label": character.display_name})
	return characters


func _create(peer: int, capacity: int, previous: Room) -> void:
	if _rooms.size() >= MAX_ROOMS and (previous == null or previous.owner != peer):
		_error(peer, "room_limit")
		return
	var now := Time.get_ticks_msec()
	for retired: String in _retired_codes.keys():
		if _retired_codes[retired] <= now:
			_retired_codes.erase(retired)
	var code := ""
	for attempt in 64:
		code = "%06d" % randi_range(0, 999999)
		if not _rooms.has(code) and not _retired_codes.has(code):
			break
		code = ""
	if code.is_empty():
		_error(peer, "room_limit")
		return
	var room := Room.new()
	_room_id += 1
	room.id = _room_id
	room.code = code
	room.owner = peer
	room.capacity = capacity
	_rooms[code] = room
	if previous:
		_leave(peer, previous, false)
	_add_member(peer, room)
	print("[NET] Created room=%d owner=%d" % [room.id, peer])


func _join(peer: int, code: String, previous: Room) -> void:
	var room: Room = _rooms.get(code)
	if room == null:
		_error(peer, "invalid_code")
	elif room == previous:
		_publish(room)
	elif room.members.size() >= room.capacity:
		_error(peer, "full")
	elif room.phase not in [Phase.LOBBY, Phase.RESULTS]:
		_error(peer, "in_progress")
	else:
		if previous:
			_leave(peer, previous, false)
		_add_member(peer, room)


func _add_member(peer: int, room: Room) -> void:
	var defaults := CharacterDB.get_ids()
	var choice := defaults[room.members.size() % defaults.size()]
	_player_id += 1
	room.members[peer] = {"player_id": _player_id, "character": choice, "skills": PackedStringArray(), "ready": false}
	_membership[peer] = room
	_reset_ready(room)
	_publish(room)


func _choose(peer: int, room: Room, data: Dictionary) -> void:
	var id: Variant = data.get("character")
	var keys: Variant = data.get("skills")
	if (not id is StringName and not id is String) or not keys is PackedStringArray or keys.size() > 3:
		_error(peer, "invalid_pick")
		return
	var skill_keys: Array[StringName] = []
	skill_keys.assign(keys)
	if not SkillCatalog.valid_pick(StringName(id), skill_keys) or String(id).is_empty():
		_error(peer, "invalid_pick")
		return
	room.members[peer].character = StringName(id)
	room.members[peer].skills = keys
	_reset_ready(room)
	_publish(room)


func _reset_ready(room: Room) -> void:
	for member: Dictionary in room.members.values():
		member.ready = false


func _ready_player(peer: int, room: Room) -> void:
	var member := room.members[peer]
	if member.character == SkillCatalog.INTERDISCIPLINARY_ID and member.skills.size() != 3:
		_error(peer, "invalid_pick")
		return
	member.ready = not member.ready
	_publish(room)
	if room.members.size() < room.capacity:
		return
	for player: Dictionary in room.members.values():
		if not player.ready:
			return
	_load(room)


func _roster(room: Room) -> Dictionary:
	var roster := {}
	for member: Dictionary in room.members.values():
		roster[member.player_id] = member
	return roster


func _publish(room: Room) -> void:
	var roster := _roster(room)
	var owner_id: int = room.members[room.owner].player_id
	for peer: int in room.members:
		_send(peer, "room", {"room_id": room.id, "code": room.code, "owner": owner_id,
			"members": roster, "capacity": room.capacity, "you": room.members[peer].player_id, "phase": room.phase})


func _load(room: Room) -> void:
	_clear_match(room)
	_match_id += 1
	room.match_id = _match_id
	room.phase = Phase.LOADING
	room.loaded.clear()
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	room.viewport = viewport
	room.arena = ARENA.instantiate() as MatchArena
	viewport.add_child(room.arena)
	var views := room.arena.populate(_roster(room))
	room.arena.resolved.connect(_finish.bind(room, room.match_id))
	room.arena.snapshot.connect(_snapshot.bind(room, room.match_id))
	room.arena.presentation_event.connect(_effect.bind(room, room.match_id))
	_broadcast(room, "load", {"room_id": room.id, "match_id": room.match_id, "views": views})
	_loading_timeout(room.code, room.id, room.match_id)


func _loading_timeout(code: String, id: int, match_id: int) -> void:
	await get_tree().create_timer(LOAD_SECONDS).timeout
	var room: Room = _rooms.get(code)
	if room and room.id == id and room.match_id == match_id and room.phase == Phase.LOADING:
		_cancel_match(room)


func _input_received(peer: int, id: int, sequence: int, axis: float, held: int, pressed: int) -> void:
	var room: Room = _membership.get(peer)
	if room and room.phase == Phase.PLAYING and room.match_id == id:
		room.arena.input_for(room.members[peer].player_id, sequence, axis, held, pressed)


func _effect(player: int, event: String, room: Room, id: int) -> void:
	if room.phase == Phase.PLAYING and room.match_id == id:
		_broadcast(room, "effect", {"match_id": id, "player_id": player, "event": event})


func _snapshot(tick: int, fighters: Array, entities: Array, ids: PackedInt64Array, room: Room, id: int) -> void:
	if room.phase != Phase.PLAYING or room.match_id != id:
		return
	for peer: int in room.members:
		var batch := []
		var bytes := 0
		for entry: Array in entities:
			var size := var_to_bytes(entry).size()
			if bytes + size > BATCH_BYTES and not batch.is_empty():
				Gateway.frame.rpc_id(peer, id, tick, [], batch, PackedInt64Array())
				batch = []
				bytes = 0
			batch.append(entry)
			bytes += size
		if not batch.is_empty():
			Gateway.frame.rpc_id(peer, id, tick, [], batch, PackedInt64Array())
		Gateway.frame.rpc_id(peer, id, tick, fighters, [], ids)


func _finish(winner: int, states: Array, room: Room, id: int) -> void:
	if room.phase != Phase.PLAYING or room.match_id != id:
		return
	room.phase = Phase.RESULTS
	_reset_ready(room)
	_broadcast(room, "result", {"match_id": id, "winner": winner, "states": states})
	_publish(room)
	_clear_match(room)
	print("[NET] Finished room=%d match=%d winner=%d" % [room.id, id, winner])


func _clear_match(room: Room) -> void:
	if is_instance_valid(room.viewport):
		room.viewport.process_mode = Node.PROCESS_MODE_DISABLED
		room.viewport.queue_free()
	room.viewport = null
	room.arena = null


func _cancel_match(room: Room) -> void:
	_clear_match(room)
	room.phase = Phase.LOBBY
	_reset_ready(room)
	_broadcast(room, "cancelled", {"room_id": room.id})
	_publish(room)


func _leave(peer: int, room: Room, disconnected: bool) -> void:
	var player_id: int = room.members[peer].player_id
	room.members.erase(peer)
	_membership.erase(peer)
	if not disconnected:
		_send(peer, "left", {"room_id": room.id})
	if peer == room.owner:
		_broadcast(room, "closed", {"room_id": room.id})
		for remaining: int in room.members:
			_membership.erase(remaining)
		room.members.clear()
		room.phase = Phase.LOBBY
		_rooms.erase(room.code)
		_retired_codes[room.code] = Time.get_ticks_msec() + CODE_REUSE_DELAY_MS
		_clear_match(room)
	elif room.phase == Phase.LOADING:
		_cancel_match(room)
	elif room.phase == Phase.PLAYING:
		room.arena.forfeit(player_id)
		_publish(room)
	else:
		_reset_ready(room)
		_publish(room)


func _disconnected(peer: int) -> void:
	_connected.erase(peer)
	var room: Room = _membership.get(peer)
	if room:
		_leave(peer, room, true)
