extends Node
## 断线兜底（两层）：
## 1. 信号层：NetworkManager 的 peer_left / server_left（对方优雅退出时立刻触发）。
## 2. 心跳层：进程崩溃 / 拔网线等静默掉线时 ENet 不会报任何信号，
##    所以每秒互发一次心跳，超过 5 秒没收到就判定对方失联。
##
## 触发后：当前界面之上弹出提示，约 2 秒后断开并退回标题界面。
## 已在标题界面时静默忽略，避免自己主动断线返回标题时误触发。

const GameState = preload("res://scripts/core/game_state.gd")

const HEARTBEAT_INTERVAL := 1.0
const HEARTBEAT_TIMEOUT_MS := 30000
const MESSAGE := "对方已断开连接，正在返回标题界面…"

var _armed := false        # 有对端在线时才开始心跳监测
var _last_beat_ms := 0     # 最近一次收到心跳的时刻（server=房客 ack / client=房主 hb）
var _handling := false     # 防止重复触发
var _notice_layer: CanvasLayer = null  # 断线提示层（切回标题后释放）


func _ready() -> void:
	# 房主不在 host_started 时 arm：没有房客时心跳没有对端，
	# 会让「空等房客超过 30 秒」的房主被误判失联踢回标题。
	NetworkManager.join_succeeded.connect(_arm)
	NetworkManager.peer_joined.connect(_on_peer_up)
	NetworkManager.peer_left.connect(_on_peer_left)
	NetworkManager.server_left.connect(_on_server_left)

	var timer := Timer.new()
	timer.wait_time = HEARTBEAT_INTERVAL
	timer.autostart = true
	timer.timeout.connect(_on_heartbeat_tick)
	add_child(timer)


# ---------------------------------------------------------------- 心跳

func _on_peer_up(_peer_id: int) -> void:
	_arm()


func _arm() -> void:
	_armed = true
	_last_beat_ms = Time.get_ticks_msec()


## 每秒：服务器广播心跳；双方各自检查是否超时。
func _on_heartbeat_tick() -> void:
	if not NetworkManager.is_online() or not _armed or _handling:
		return
	var elapsed := Time.get_ticks_msec() - _last_beat_ms
	if OS.has_feature("editor") or OS.get_environment("MM_DEBUG_HEARTBEAT") != "":
		print("[NET] HB tick server=%s elapsed=%d" % [NetworkManager.is_server(), elapsed])
	if NetworkManager.is_server():
		# 双保险：没有对端时不发心跳、不计超时（避免空等房客时误判）
		if NetworkManager.get_player_ids().size() < 2:
			return
		_hb.rpc()
		if Time.get_ticks_msec() - _last_beat_ms > HEARTBEAT_TIMEOUT_MS:
			print("[NET] HEARTBEAT_TIMEOUT server-side")
			_handle_disconnect()
	else:
		if Time.get_ticks_msec() - _last_beat_ms > HEARTBEAT_TIMEOUT_MS:
			print("[NET] HEARTBEAT_TIMEOUT client-side")
			_handle_disconnect()


## 房客收到房主心跳 → 回 ack，并刷新自己的计时。
@rpc("authority", "call_remote", "reliable")
func _hb() -> void:
	_last_beat_ms = Time.get_ticks_msec()
	_hb_ack.rpc_id(1)


## 房主收到房客 ack → 刷新计时。
@rpc("any_peer", "call_remote", "reliable")
func _hb_ack() -> void:
	_last_beat_ms = Time.get_ticks_msec()


# ---------------------------------------------------------------- 信号层

func _on_peer_left(_peer_id: int) -> void:
	_armed = false
	_handle_disconnect()


func _on_server_left() -> void:
	_armed = false
	_handle_disconnect()


# ---------------------------------------------------------------- 处理

func _handle_disconnect() -> void:
	if _handling:
		return
	_handling = true
	_armed = false
	# 等两帧：让「自己主动断线返回标题」的场景切换先落地，再判断是否真的需要兜底
	await get_tree().process_frame
	await get_tree().process_frame

	var current := get_tree().current_scene
	if current != null and current.scene_file_path == "res://scenes/title.tscn":
		_handling = false
		return

	print("[NET] DISCONNECT_RETURN scene=%s" % current.scene_file_path)
	_show_notice()
	# 留时间让人看清提示
	await get_tree().create_timer(2.0).timeout

	if not is_inside_tree():
		return
	# 等待期间用户可能已自己返回标题，此时只清理提示层即可
	var after := get_tree().current_scene
	if after != null and after.scene_file_path == "res://scenes/title.tscn":
		_clear_notice()
		_handling = false
		return
	if NetworkManager.is_online():
		NetworkManager.disconnect_peer()
	GameState.reset_all()
	_clear_notice()
	_handling = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _clear_notice() -> void:
	if _notice_layer != null and is_instance_valid(_notice_layer):
		_notice_layer.queue_free()
	_notice_layer = null


## 全屏半透明遮罩 + 居中提示条，出现在任何界面之上。
func _show_notice() -> void:
	_clear_notice()
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.name = "DisconnectNotice"
	get_tree().root.add_child(layer)
	_notice_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var label := Label.new()
	label.text = MESSAGE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	label.custom_minimum_size = Vector2(420.0, 60.0)
	panel.add_child(label)
