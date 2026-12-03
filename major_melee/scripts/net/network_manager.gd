extends Node
## Reusable host-client LAN session manager for Godot 4.x.
##
## This is a plain autoload: it has no dependency on DSH or on the editor
## bridge. Copy this file plus the multiplayer/ folder into any Godot 4.7
## project and register NetworkManager as an autoload.

signal host_started(port: int)
signal join_succeeded
signal join_failed(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal lobby_changed
signal game_started
signal server_left

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 1

var port := DEFAULT_PORT
var max_clients := MAX_CLIENTS
var auto_start_delay := 0.6
var auto_start := false
var is_game_started := false
var last_error := ""


func _ready() -> void:
	_apply_config()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	call_deferred("_start_from_args")


func _start_from_args() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--server"):
		auto_start = args.has("--auto-start")
		var server_port := int(_arg_value(args, "--port", str(port)))
		if host(server_port):
			print("[NET] HOST_READY port=%d" % server_port)
		return
	if args.has("--client"):
		var address := _arg_value(args, "--host", "127.0.0.1")
		var client_port := int(_arg_value(args, "--port", str(port)))
		if join(address, client_port):
			print("[NET] CLIENT_CONNECTING %s:%d" % [address, client_port])
		return


func host(port_number: int = -1) -> bool:
	_reset_peer()
	if port_number < 0:
		port_number = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port_number, max_clients)
	if err != OK:
		last_error = "Cannot host on port %d (error %d)." % [port_number, err]
		join_failed.emit(last_error)
		return false
	multiplayer.multiplayer_peer = peer
	port = port_number
	last_error = ""
	host_started.emit(port)
	lobby_changed.emit()
	return true


func join(address: String, port_number: int = -1) -> bool:
	_reset_peer()
	if port_number < 0:
		port_number = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port_number)
	if err != OK:
		last_error = "Cannot connect to %s:%d (error %d)." % [address, port_number, err]
		join_failed.emit(last_error)
		return false
	multiplayer.multiplayer_peer = peer
	port = port_number
	last_error = ""
	lobby_changed.emit()
	return true


func start_game() -> bool:
	if not is_server() or is_game_started:
		return false
	if get_player_ids().is_empty():
		return false
	begin_game.rpc()
	return true


@rpc("authority", "call_local", "reliable")
func begin_game() -> void:
	is_game_started = true
	print("[NET] GAME_STARTED server=%s" % str(multiplayer.is_server()))
	game_started.emit()


func disconnect_peer() -> void:
	_reset_peer()
	lobby_changed.emit()


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)


func is_server() -> bool:
	return is_online() and multiplayer.is_server()


func get_player_ids() -> Array:
	var ids: Array = []
	if not is_online():
		return ids
	ids.append(1)
	for id in multiplayer.get_peers():
		if id != 1:
			ids.append(id)
	return ids


func _on_peer_connected(peer_id: int) -> void:
	print("[NET] PEER_JOINED id=%d" % peer_id)
	peer_joined.emit(peer_id)
	lobby_changed.emit()
	if is_server() and auto_start and not is_game_started:
		_auto_start.call_deferred()


func _on_peer_disconnected(peer_id: int) -> void:
	print("[NET] PEER_LEFT id=%d" % peer_id)
	peer_left.emit(peer_id)
	lobby_changed.emit()


func _on_connected_to_server() -> void:
	last_error = ""
	print("[NET] CLIENT_CONNECTED id=%d" % multiplayer.get_unique_id())
	join_succeeded.emit()
	lobby_changed.emit()


func _on_connection_failed() -> void:
	last_error = "Connection failed. Check the host IP, port, and firewall."
	print("[NET] CONNECTION_FAILED")
	join_failed.emit(last_error)
	_reset_peer()


func _on_server_disconnected() -> void:
	print("[NET] SERVER_LEFT")
	server_left.emit()
	_reset_peer()
	lobby_changed.emit()


func _auto_start() -> void:
	await get_tree().create_timer(auto_start_delay).timeout
	if is_server() and not is_game_started and get_player_ids().size() >= 2:
		start_game()


func _apply_config() -> void:
	var config = get_node_or_null("/root/LanConfig")
	if config != null:
		port = config.get_int("network", "default_port", DEFAULT_PORT)
		max_clients = config.get_int("network", "max_clients", MAX_CLIENTS)
		auto_start_delay = config.get_number("network", "auto_start_delay_sec", auto_start_delay)
	print("[NET] CONFIG port=%d max_clients=%d" % [port, max_clients])


func _reset_peer() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		peer.close()
	multiplayer.multiplayer_peer = null
	is_game_started = false


func _arg_value(args: PackedStringArray, name: String, fallback: String) -> String:
	for index in range(args.size()):
		if args[index] == name and index + 1 < args.size():
			return args[index + 1]
	return fallback
