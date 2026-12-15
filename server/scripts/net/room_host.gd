extends Node

const ARENA := preload("res://scenes/arena.tscn")
const MAX_PEERS := 24
const MAX_ROOMS := 8
const LOAD_SECONDS := 20
const BATCH_BYTES := 1050
const CODE_REUSE_DELAY_MS := 120000
const LOCAL_LEASE_TIMEOUT_MS := 8000

enum Phase { LOBBY, LOADING, PLAYING, RESULTS }

class Room:
	var id: int
	var code: String
	var owner: int
	var capacity: int
	var members: Dictionary[int, Dictionary] = {}
	var local_partner: Dictionary = {}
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
var _same_screen := false
var _lease_file := ""
var _lease_token := ""
var _lease_updated_at := 0


func _ready() -> void:
	var port := Gateway.PORT
	var args := OS.get_cmdline_user_args()
	_same_screen = args.has("--same-screen")
	_lease_file = _option(args, "--lease-file")
	var ready_file := _option(args, "--ready-file")
	var index := args.find("--port")
	if index >= 0:
		if index + 1 == args.size() or not args[index + 1].is_valid_int():
			push_error("Expected a numeric UDP port")
			get_tree().quit(2)
			return
		port = args[index + 1].to_int()
	if port < 0 or port > 65535 or (port == 0 and ready_file.is_empty()):
		push_error("Invalid UDP port")
		get_tree().quit(2)
		return
	var network := ENetMultiplayerPeer.new()
	if _same_screen:
		network.set_bind_ip("127.0.0.1")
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
	port = network.host.get_local_port()
	if not ready_file.is_empty():
		var ready := FileAccess.open(ready_file, FileAccess.WRITE)
		if not ready:
			push_error("Could not publish the local server port")
			get_tree().quit(1)
			return
		ready.store_string(str(port))
		ready.close()
	if not _lease_file.is_empty():
		_lease_updated_at = Time.get_ticks_msec()
		var watchdog := Timer.new()
		watchdog.wait_time = 1.0
		watchdog.timeout.connect(_check_local_lease)
		add_child(watchdog)
		watchdog.start()
	# 测试钩子：仅当传入 --test-forfeit-file 时激活，写 "kill <player_id>" 到文件即击杀该角色。
	var forfeit_file := _option(args, "--test-forfeit-file")
	if not forfeit_file.is_empty():
		var watcher := Timer.new()
		watcher.wait_time = 0.2
		watcher.timeout.connect(func() -> void:
			var text := FileAccess.get_file_as_string(forfeit_file).strip_edges()
			var dbg := FileAccess.open(forfeit_file + ".dbg", FileAccess.WRITE)
			if dbg:
				for room: Room in _rooms.values():
					dbg.store_line(str("tick=", Time.get_ticks_msec(), " room=", room.id, " phase=", room.phase, " loaded=", room.loaded, " members=", room.members.size()))
				dbg.close()
			if not text.begins_with("kill"):
				return
			for room: Room in _rooms.values():
				if room.phase != Phase.PLAYING or room.arena == null:
					continue
				var wanted := int(text.get_slice(" ", 1)) if text.get_slice(" ", 1).is_valid_int() else -1
				var pids: Array[int] = []
				for member_peer: int in room.members:
					pids.append(int(room.members[member_peer].get("player_id", 0)))
				if not room.local_partner.is_empty():
					pids.append(int(room.local_partner.get("player_id", 0)))
				for pid: int in pids:
					if wanted <= 0 or pid == wanted:
						DirAccess.remove_absolute(forfeit_file)
						room.arena.forfeit(pid)
						return)
		add_child(watcher)
		watcher.start()
	print("[NET] Listening port=%d protocol=%d" % [port, Gateway.VERSION])




func _option(args: PackedStringArray, key: String) -> String:
	var index := args.find(key)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else ""


func _check_local_lease() -> void:
	var token := FileAccess.get_file_as_string(_lease_file)
	var now := Time.get_ticks_msec()
	if not token.is_empty() and token != _lease_token:
		_lease_token = token
		_lease_updated_at = now
	if not FileAccess.file_exists(_lease_file) or now - _lease_updated_at >= LOCAL_LEASE_TIMEOUT_MS:
		get_tree().quit()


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
			if not _lease_file.is_empty() and not _is_local_peer(peer):
				_error(peer, "host_only")
				return
			var capacity: Variant = data.get("capacity", 2)
			if capacity is int and capacity in [2, 3]:
				_create(peer, 2 if _same_screen else capacity, room)
		"join":
			var code: Variant = data.get("code", "")
			if code is String and code.length() == 6:
				_join(peer, code, room)
			elif code is String and code.is_empty():
				# 空房间码：局域网 companion server 场景，服务端只有一个可加入
				# 房间时直接加入（校园服务器房间多，仍必须带码）
				var joinable: Array = []
				for candidate: Room in _rooms.values():
					if candidate.phase in [Phase.LOBBY, Phase.RESULTS] and candidate.members.size() < candidate.capacity:
						joinable.append(candidate)
				if joinable.size() == 1:
					_join(peer, joinable[0].code, room)
				else:
					_error(peer, "invalid_code")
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


func _is_local_peer(peer: int) -> bool:
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var address := transport.get_peer(peer).get_remote_address()
	return address in ["127.0.0.1", "::1", "::ffff:127.0.0.1"]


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
	if _same_screen:
		# 同屏 P2 初始未选角色（由玩家轮流选择，守卫保证未选不能开局）
		room.local_partner = _new_player(&"")
	_add_member(peer, room)
	print("[NET] Created room=%d owner=%d" % [room.id, peer])


func _join(peer: int, code: String, previous: Room) -> void:
	var room: Room = _rooms.get(code)
	if room == null:
		_error(peer, "invalid_code")
	elif room == previous:
		_publish(room)
	elif _same_screen or room.members.size() >= room.capacity:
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
	room.members[peer] = _new_player(choice)
	_membership[peer] = room
	_reset_ready(room)
	_publish(room)


func _new_player(character: StringName) -> Dictionary:
	_player_id += 1
	return {"player_id": _player_id, "character": character, "skills": PackedStringArray(), "ready": false}


func _choose(peer: int, room: Room, data: Dictionary) -> void:
	var player := room.members[peer]
	if data.get("seat", 1) == 2:
		if room.local_partner.is_empty() or peer != room.owner:
			return
		player = room.local_partner
	var id: Variant = data.get("character")
	var keys: Variant = data.get("skills")
	if (not id is StringName and not id is String) or not keys is PackedStringArray or keys.size() > 3:
		_error(peer, "invalid_pick")
		return
	# 空角色 = 清空该号位的选择（「再来一局」重选专业用）
	if String(id).is_empty():
		player.character = &""
		player.skills = PackedStringArray()
		player.ready = false  # 只重置改选择者自己的准备，不影响对方
		_publish(room)
		return
	var skill_keys: Array[StringName] = []
	skill_keys.assign(keys)
	if not SkillCatalog.valid_pick(StringName(id), skill_keys):
		_error(peer, "invalid_pick")
		return
	player.character = StringName(id)
	player.skills = keys
	player.ready = false  # 只重置改选择者自己的准备，不影响对方
	_publish(room)


func _reset_ready(room: Room) -> void:
	for member: Dictionary in room.members.values():
		member.ready = false
	if not room.local_partner.is_empty():
		room.local_partner.ready = false


func _ready_player(peer: int, room: Room) -> void:
	var member := room.members[peer]
	if String(member.character).is_empty():
		_error(peer, "invalid_pick")
		return
	if member.character == SkillCatalog.INTERDISCIPLINARY_ID and member.skills.size() != 3:
		_error(peer, "invalid_pick")
		return
	if not room.local_partner.is_empty():
		var partner := room.local_partner
		if String(partner.character).is_empty():
			_error(peer, "invalid_pick")
			return
		if partner.character == SkillCatalog.INTERDISCIPLINARY_ID and partner.skills.size() != 3:
			_error(peer, "invalid_pick")
			return
		_load(room)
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
	if not room.local_partner.is_empty():
		roster[room.local_partner.player_id] = room.local_partner
	return roster


func _publish(room: Room) -> void:
	var roster := _roster(room)
	var owner_id: int = room.members[room.owner].player_id
	for peer: int in room.members:
		_send(peer, "room", {"room_id": room.id, "code": room.code, "owner": owner_id,
			"members": roster, "capacity": room.capacity, "you": room.members[peer].player_id,
			"local_partner": room.local_partner.get("player_id", 0), "phase": room.phase})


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
		var player: int = room.members[peer].player_id
		if (held & Gateway.SECOND_LOCAL_SEAT) != 0:
			if room.local_partner.is_empty() or peer != room.owner:
				return
			player = room.local_partner.player_id
			held &= ~Gateway.SECOND_LOCAL_SEAT
		room.arena.input_for(player, sequence, axis, held, pressed)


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
		# 通知剩余玩家对方已退出，客户端据此返回主界面
		_broadcast(room, "opponent_left", {"room_id": room.id, "player_id": player_id})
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
