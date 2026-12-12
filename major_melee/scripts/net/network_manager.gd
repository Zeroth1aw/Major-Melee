extends Node
## Transport and seat ownership. Only the server assigns seats.

signal host_started(port: int)
signal join_succeeded
signal join_failed(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal server_left

const DEFAULT_PORT := 7777
const SERVER := 1

var dedicated := OS.has_feature("dedicated_server") or OS.get_cmdline_user_args().has("--dedicated")
var port := DEFAULT_PORT
var local_side := 0
var _seats: Dictionary[int, int] = {}
var _connecting := false


func _ready() -> void:
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_connected)
	multiplayer.peer_disconnected.connect(_disconnected)
	multiplayer.connected_to_server.connect(_joined)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_lost_server)
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if not dedicated and not args.has("--server") and not args.has("--client"):
		return
	var port_text := _option(args, "--port", str(DEFAULT_PORT))
	var number := port_text.to_int() if port_text.is_valid_int() else 0
	if number < 1 or number > 65535:
		push_error("Invalid server port")
		get_tree().quit(2)
		return
	if dedicated:
		get_tree().change_scene_to_file(MatchSession.SERVER_IDLE)
	else:
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
		await get_tree().scene_changed
	if args.has("--client") and not dedicated:
		join(_option(args, "--host", "127.0.0.1"), number)
	elif not host(number):
		get_tree().quit(1)


func _option(args: PackedStringArray, key: String, fallback: String) -> String:
	var i := args.find(key)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else fallback


func host(number: int = DEFAULT_PORT) -> bool:
	disconnect_peer()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(number, 2 if dedicated else 1)
	if err != OK:
		push_error("Cannot listen on port %d: %s" % [number, error_string(err)])
		return false
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	port = number
	if not dedicated:
		_assign(SERVER)
	host_started.emit(port)
	print("[NET] Listening port=%d dedicated=%s" % [port, dedicated])
	return true


func join(address: String, number: int = DEFAULT_PORT) -> bool:
	disconnect_peer()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, number)
	if err != OK:
		join_failed.emit(error_string(err))
		return false
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_connecting = true
	multiplayer.multiplayer_peer = peer
	port = number
	return true


func disconnect_peer() -> void:
	_connecting = false
	_seats.clear()
	local_side = 0
	if is_online():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func is_server() -> bool:
	return is_online() and multiplayer.is_server()


func side_for(peer_id: int) -> int:
	return _seats.get(peer_id, 0)


func full() -> bool:
	return _seats.size() == 2


func _assign(id: int) -> void:
	var side := 2 if _seats.values().has(1) else 1
	_seats[id] = side
	if id == SERVER:
		local_side = side
	else:
		_receive_seat.rpc_id(id, side)
	print("[NET] Assigned peer=%d side=%d" % [id, side])


@rpc("authority", "reliable")
func _receive_seat(side: int) -> void:
	local_side = side


func _connected(id: int) -> void:
	if not is_server() and id != SERVER:
		return
	# ENet monitors each link independently, including while the round is frozen.
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	transport.get_peer(id).set_timeout(16, 5000, 15000)
	if is_server():
		if full():
			transport.disconnect_peer(id)
			return
		_assign(id)
		peer_joined.emit(id)


func _disconnected(id: int) -> void:
	if _seats.erase(id):
		peer_left.emit(id)


func _joined() -> void:
	_connecting = false
	join_succeeded.emit()


func _failed() -> void:
	if _connecting:
		disconnect_peer()
		join_failed.emit("Connection failed. Check the address and port.")


func _lost_server() -> void:
	disconnect_peer()
	server_left.emit()
