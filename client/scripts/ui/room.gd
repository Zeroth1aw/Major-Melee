extends Control
## Common lobby for the campus server and companion servers.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const CharacterSelectScript := preload("res://scripts/ui/character_select.gd")
const SkillSelectScript := preload("res://scripts/ui/skill_select.gd")
const MESSAGES := {
	"version": "客户端和服务端版本不兼容",
	"invalid_code": "房间码无效或房间已关闭",
	"full": "房间已满",
	"in_progress": "比赛进行中，结算后可加入",
	"room_limit": "当前房间已满，请稍后重试",
	"invalid_pick": "请选好角色和技能",
	"host_only": "请在房主电脑上创建房间",
}
const LAYOUT_WIDTH := 460.0
const ROOM_REQUEST_TIMEOUT_MS := 8000

var room: Dictionary = {}
var arena: ArenaView
var _local_server := LocalServer.new()
var _network_ready := false
var _changing_room := false
var _leaving := false
var _pending: Dictionary = {}
var _endpoint := ""
var _room_request_deadline := 0
var _panel: PanelContainer
var _top: VBoxContainer
var _entrance: VBoxContainer
var _selection: VBoxContainer
var _status: Label
var _room_code: Label
var _copy_code: Button
var _invite_address: OptionButton
var _copy_address: Button
var _roster: Label
var _create_button: Button
var _join_button: Button
var _join_code: LineEdit
var _campus_address: LineEdit
var _address: LineEdit
var _capacity: OptionButton
var _select: Control              # 光束选专业浮层
var _skill_overlay: Control       # 交叉工程选技能浮层
var _catalog := {"characters": [], "skills": []}
var _skill_pick_seat := 1
var _waiting: Label               # 未满员时的等待提示
var _exit_match_button: Button    # 对局中的退出按钮
var _back_button: Button         # 返回主菜单
var _ready_button: Button
var _recreate_button: Button
var _arena_result := ""


func _ready() -> void:
	theme = UIStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Gateway.updated.connect(_event)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_connection_failed)
	add_child(_local_server)
	_build()
	_apply_mode()
	_show_room()
	if _mode() == Session.Mode.SAME_SCREEN:
		# 同屏：跳过入口面板，直接启动本机服务端并建房，进光束选角色页
		_panel.visible = false
		_create.call_deferred()


func _process(_delta: float) -> void:
	if _room_request_deadline == 0 or Time.get_ticks_msec() < _room_request_deadline:
		return
	var message := "房间请求超时" if _network_ready else "连接服务端超时（请检查房主防火墙是否放行 UDP 7777）"
	var failed_endpoint := _endpoint
	_disconnect()
	_exit_room("%s（%s），请重试" % [message, failed_endpoint])


func _build() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = LAYOUT_WIDTH
	_panel.add_theme_stylebox_override("panel", UIStyle.panel_style(UIStyle.PANEL_BG, UIStyle.GOLD, 1, 12, 24.0))
	center.add_child(_panel)
	_top = VBoxContainer.new()
	_top.add_theme_constant_override("separation", 10)
	_panel.add_child(_top)
	var title := Label.new()
	title.text = "Major Melee · 对战"
	title.add_theme_font_size_override("font_size", 29)
	_top.add_child(title)
	_status = Label.new()
	_top.add_child(_status)
	_entrance = VBoxContainer.new()
	_top.add_child(_entrance)
	_capacity = OptionButton.new()
	_capacity.add_item("双人对战", 2)
	_capacity.add_item("三人混战", 3)
	_entrance.add_child(_capacity)
	_campus_address = LineEdit.new()
	_campus_address.placeholder_text = "校园服务端地址与端口"
	_campus_address.text = _campus_endpoint()
	_entrance.add_child(_campus_address)
	_create_button = _button(_entrance, "创建房间", _create)
	_address = LineEdit.new()
	_address.placeholder_text = "房主地址与端口"
	_entrance.add_child(_address)
	_join_code = LineEdit.new()
	_join_code.placeholder_text = "输入六位房间码"
	_join_code.max_length = 6
	_join_code.text_submitted.connect(func(_submitted: String) -> void: _join())
	_entrance.add_child(_join_code)
	_join_button = _button(_entrance, "加入房间", _join)
	_back_button = _button(_entrance, "返回主菜单", _back)
	_selection = VBoxContainer.new()
	_selection.add_theme_constant_override("separation", 8)
	_top.add_child(_selection)
	_room_code = Label.new()
	_selection.add_child(_room_code)
	_copy_code = _button(_selection, "复制房间码", func() -> void: DisplayServer.clipboard_set(String(room.code)))
	_invite_address = OptionButton.new()
	_selection.add_child(_invite_address)
	_copy_address = _button(_selection, "复制局域网地址", _copy_invite_address)
	_roster = Label.new()
	_selection.add_child(_roster)
	_ready_button = _button(_selection, "准备", func() -> void: _request("ready"))
	_recreate_button = _button(_selection, "重新创建房间", _create)
	_button(_selection, "退出房间", _leave_room)
	# 进房后的选人已由光束浮层接管，这套旧选择面板不再显示
	_selection.visible = false

	# 光束选专业 + 交叉工程选技能浮层（房间内替代旧下拉框选人）
	_select = CharacterSelectScript.new()
	_select.visible = false
	add_child(_select)
	UIStyle.full_rect(_select)
	_select.pick_changed.connect(_on_pick_changed)
	_select.skills_requested.connect(_on_skills_requested)
	_select.confirm_pressed.connect(_on_select_confirm)
	_select.back_pressed.connect(_on_select_back)
	_skill_overlay = SkillSelectScript.new()
	_skill_overlay.visible = false
	add_child(_skill_overlay)
	UIStyle.full_rect(_skill_overlay)
	_skill_overlay.skills_confirmed.connect(_on_skills_confirmed)
	_skill_overlay.cancelled.connect(_show_select_overlay)

	# 未满员等待提示（全员到齐才显示选专业浮层并播入场动画）
	_waiting = Label.new()
	_waiting.text = "等待玩家加入…"
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_waiting.add_theme_font_size_override("font_size", 30)
	_waiting.add_theme_color_override("font_color", UIStyle.GOLD)
	_waiting.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_waiting.add_theme_constant_override("outline_size", 6)
	_waiting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.visible = false
	add_child(_waiting)
	UIStyle.full_rect(_waiting)

	# 对局中的退出按钮（右上角，结算/返回房间后隐藏）
	_exit_match_button = Button.new()
	_exit_match_button.text = "退出对局"
	_exit_match_button.focus_mode = Control.FOCUS_NONE
	_exit_match_button.custom_minimum_size = Vector2(120.0, 38.0)
	_exit_match_button.anchor_left = 1.0
	_exit_match_button.anchor_right = 1.0
	_exit_match_button.offset_left = -136.0
	_exit_match_button.offset_right = -16.0
	_exit_match_button.offset_top = 12.0
	_exit_match_button.offset_bottom = 50.0
	_exit_match_button.visible = false
	_exit_match_button.pressed.connect(_on_exit_match)
	add_child(_exit_match_button)
	UIStyle.style_ghost_button(_exit_match_button)


func _button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _create() -> void:
	if _changing_room:
		return
	var capacity := int(room.get("capacity", _capacity.get_selected_id()))
	if _mode() in [Session.Mode.SAME_SCREEN, Session.Mode.LAN_HOST] and _local_server.port == 0:
		var same_screen := _mode() == Session.Mode.SAME_SCREEN
		_changing_room = true
		_status.text = "正在启动本机服务端…"
		var result := await _local_server.start(same_screen)
		_changing_room = false
		if result != OK:
			_panel.visible = true
			_status.text = "缺少服务端组件，请完整解压游戏包" if result == ERR_FILE_NOT_FOUND else "本机服务端启动失败（UDP 7777 被占用或被防火墙拦截）"
			return
		if not same_screen:
			_fill_invite_addresses(_local_server.port)
	_send_or_connect("create", {"capacity": capacity})


func _join() -> void:
	if _mode() != Session.Mode.CAMPUS:
		# 局域网：只凭房主地址加入（服务器在仅有唯一可加入房间时自动匹配）
		_send_or_connect("join", {"code": ""})
		return
	var code := _join_code.text.strip_edges()
	if code.length() != 6 or not code.is_valid_int() or code.begins_with("+") or code.begins_with("-"):
		_status.text = "请输入六位数字"
		return
	_send_or_connect("join", {"code": code})


func _mode() -> int:
	return Session.mode


func _apply_mode() -> void:
	## 入口面板按所选联机方式裁剪：同屏没有入口（自动建房）。
	var mode := _mode()
	var title := _top.get_child(0) as Label
	if mode == Session.Mode.LAN_HOST or mode == Session.Mode.LAN_JOIN:
		title.text = "局域网对战"
		_capacity.visible = false
		_campus_address.visible = false
		# 建房与加入同屏：创建房间 / 房主地址 + 房间码加入 / 本机地址分享
		_create_button.visible = true
		_create_button.text = "创建房间"
		_address.visible = true
		_join_code.visible = false
		_join_button.visible = true
		_invite_address.visible = true
		_copy_address.visible = true
		_fill_invite_addresses(Gateway.PORT)
		_invite_address.get_parent().remove_child(_invite_address)
		_copy_address.get_parent().remove_child(_copy_address)
		# 分组排序：建房区（创建/本机地址/复制）→ 加入区（房主地址/加入）→ 返回
		_entrance.add_child(_invite_address)
		_entrance.add_child(_copy_address)
		for node: Control in [_invite_address, _copy_address, _address, _join_button, _back_button]:
			_entrance.move_child(node, _entrance.get_child_count())
	else:
		title.text = "校园服务器对战"
		_capacity.visible = true
		_campus_address.visible = true
		_create_button.visible = true
		_create_button.text = "创建房间"
		_address.visible = false
		_join_code.visible = true
		_join_button.visible = true
		_invite_address.visible = false
		_copy_address.visible = false


func _fill_invite_addresses(port: int) -> void:
	_invite_address.clear()
	var addresses: Array[String] = []
	var overlay_addresses: Array[String] = []
	for address: String in IP.get_local_addresses():
		if address.is_valid_ip_address() and not ":" in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			var octets := address.split(".")
			if octets[0] == "100" and int(octets[1]) >= 64 and int(octets[1]) <= 127:
				overlay_addresses.append(address)
			else:
				addresses.append(address)
	addresses.append_array(overlay_addresses)
	for address in addresses:
		_invite_address.add_item("%s:%d" % [address, port])
	if _invite_address.item_count == 0:
		_invite_address.add_item("未找到可分享的局域网地址")


func _copy_invite_address() -> void:
	var entry := _invite_address.get_item_text(_invite_address.selected)
	if ":" in entry:
		DisplayServer.clipboard_set(entry)


func _campus_endpoint() -> String:
	var host: String = ProjectSettings.get_setting("network/major_melee/server_host", "127.0.0.1")
	var port := int(ProjectSettings.get_setting("network/major_melee/server_port", Gateway.PORT))
	var args := OS.get_cmdline_user_args()
	var index := args.find("--host")
	if index >= 0 and index + 1 < args.size():
		host = args[index + 1]
	index = args.find("--port")
	if index >= 0 and index + 1 < args.size():
		port = args[index + 1].to_int()
	if ":" in host and not host.begins_with("["):
		host = "[%s]" % host
	return "%s:%d" % [host, port]


func _send_or_connect(operation: String, data: Dictionary) -> void:
	if _changing_room or not _pending.is_empty():
		return
	var host := "127.0.0.1"
	var port := _local_server.port
	var mode := _mode()
	# 局域网加入也走输入的房主地址；建房/同屏走本机服务端
	var join_by_address: bool = mode == Session.Mode.CAMPUS \
		or (mode in [Session.Mode.LAN_HOST, Session.Mode.LAN_JOIN] and operation == "join")
	if join_by_address:
		var campus := mode == Session.Mode.CAMPUS
		var entry := _campus_address if campus else _address
		var address := entry.text.strip_edges().rsplit(":", true, 1)
		if address.size() == 1 and campus:
			address.append(str(ProjectSettings.get_setting("network/major_melee/server_port", Gateway.PORT)))
		host = address[0].strip_edges().trim_prefix("[").trim_suffix("]")
		if address.size() != 2 or host.is_empty() or not address[1].strip_edges().is_valid_int():
			_status.text = "请输入校园服务端地址和端口" if campus else "请输入房主地址和端口，例如 192.168.1.8:7777"
			return
		port = address[1].strip_edges().to_int()
	if port < 1 or port > 65535:
		_status.text = "服务端端口配置无效"
		return
	var endpoint := "[%s]:%d" % [host, port] if ":" in host else "%s:%d" % [host, port]
	if _network_ready and endpoint == _endpoint:
		_changing_room = true
		_room_request_deadline = Time.get_ticks_msec() + ROOM_REQUEST_TIMEOUT_MS
		Gateway.request.rpc_id(Gateway.AUTHORITY, operation, data)
		return
	if _network_ready:
		_disconnect()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(host, port) != OK:
		_status.text = "无法连接服务端（%s）" % endpoint
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_status.text = "正在连接 %s…" % endpoint
	_pending = {"operation": operation, "data": data}
	_endpoint = endpoint
	_changing_room = true
	_room_request_deadline = Time.get_ticks_msec() + ROOM_REQUEST_TIMEOUT_MS
	multiplayer.multiplayer_peer = peer


func _connected() -> void:
	Gateway.request.rpc_id(Gateway.AUTHORITY, "hello", {"version": Gateway.VERSION})


func _connection_failed() -> void:
	var failed_endpoint := _endpoint
	var message := "已与服务端断开连接" if _network_ready else "无法连接服务端"
	_disconnect()
	_exit_room("%s（%s）" % [message, failed_endpoint] if not failed_endpoint.is_empty() else message)


func _disconnect() -> void:
	_changing_room = false
	_network_ready = false
	_leaving = false
	_pending.clear()
	_endpoint = ""
	_room_request_deadline = 0
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_local_server.stop()


func _request(operation: String, extra: Dictionary = {}) -> void:
	if not room.is_empty() and _network_ready:
		var fields := {"room_id": room.room_id}
		fields.merge(extra)
		Gateway.request.rpc_id(Gateway.AUTHORITY, operation, fields)


func _event(event: String, data: Dictionary) -> void:
	match event:
		"welcome":
			_network_ready = true
			_catalog = {"characters": data.get("characters", []), "skills": data.get("skills", [])}
			_select.setup({"characters": _catalog["characters"], "skills": _catalog["skills"]})
			_status.text = ""
			if not _pending.is_empty():
				Gateway.request.rpc_id(Gateway.AUTHORITY, _pending.operation, _pending.data)
				_pending.clear()
		"error":
			_room_request_deadline = 0
			_changing_room = false
			if data.reason == "version":
				_connection_failed()
			_status.text = MESSAGES.get(data.reason, "操作失败")
		"room":
			_room_request_deadline = 0
			_changing_room = false
			room = data
			_show_room()
		"left", "closed":
			if room.get("room_id") == data.room_id:
				if _leaving and _local_server.port > 0:
					_disconnect()
				_leaving = false
				_exit_room("房间已关闭" if event == "closed" else "")
		"load":
			if room.get("room_id") == data.room_id:
				_load_match(data)
		"play":
			if arena and arena.match_id == data.match_id:
				arena.playing = true
		"effect":
			if arena and arena.match_id == data.match_id:
				arena.effect(data.event)
		"result":
			if arena and arena.match_id == data.match_id:
				arena.finish(data.states)
				_show_result(data.winner)
		"cancelled":
			_clear_arena()
			_status.text = "加载未完成，已返回房间"
			_show_room()


func _on_pick_changed(seat: int, character: StringName) -> void:
	_arena_result = ""
	_request("choose", {"character": character, "skills": PackedStringArray(), "seat": seat})


func _on_skills_requested(seat: int) -> void:
	_skill_pick_seat = seat
	_skill_overlay.setup(seat, _member_skills(seat), _catalog["skills"])
	_select.hide()
	_skill_overlay.show()


func _on_skills_confirmed(seat: int, skills: PackedStringArray) -> void:
	_arena_result = ""
	_request("choose", {"character": &"interdisciplinary", "skills": skills, "seat": seat})
	_show_select_overlay()


func _show_select_overlay() -> void:
	_skill_overlay.hide()
	_select.show()


func _on_exit_match() -> void:
	AudioManager.play("ui_back")
	_on_select_back()


func _on_select_confirm() -> void:
	_arena_result = ""
	_request("ready")


func _on_select_back() -> void:
	if int(room.get("local_partner", 0)) > 0:
		_back()
	else:
		_leave_room()


func _member_skills(seat: int) -> PackedStringArray:
	var player_id: int = room.you
	if seat == 2:
		player_id = int(room.get("local_partner", 0))
	var player: Dictionary = room.members.get(player_id, {})
	return _to_packed(player.get("skills", PackedStringArray()))


func _to_packed(value: Variant) -> PackedStringArray:
	var keys := PackedStringArray()
	if value is PackedStringArray:
		keys = value
	elif value is Array:
		for key: Variant in value:
			keys.append(StringName(key))
	return keys


func _show_room() -> void:
	var inside := not room.is_empty()
	var full: bool = inside and room.members.size() >= int(room.get("capacity", 2))
	_panel.visible = not inside
	_select.visible = inside and not arena and full
	_skill_overlay.visible = false
	_waiting.visible = inside and not arena and not full
	if _waiting.visible:
		_waiting.text = "等待玩家加入（%d/%d）…　Esc 退出房间" % [room.members.size(), int(room.get("capacity", 2))]
	if not inside:
		return
	if full:
		_select.announce()
	var partner := int(room.get("local_partner", 0))
	_select.sync_members(room.members, room.you, partner)
	_select.set_result(_arena_result)


func _show_result(winner: int) -> void:
	if winner == 0:
		_arena_result = "平局"
		return
	if room.get("local_partner", 0):
		_arena_result = "P1 获胜" if winner == room.you else "P2 获胜"
		AudioManager.play("win")
		return
	_arena_result = "你获胜了" if winner == room.you else "比赛结束，你输了"
	AudioManager.play("win" if winner == room.you else "lose")


func _load_match(data: Dictionary) -> void:
	_clear_arena()
	arena = ArenaView.new()
	add_child(arena)
	move_child(arena, 0)
	var local_ids := PackedInt64Array([room.you])
	var partner := int(room.get("local_partner", 0))
	if partner:
		local_ids.append(partner)
	arena.setup(data.match_id, data.views, local_ids)
	_panel.hide()
	_select.hide()
	_skill_overlay.hide()
	_waiting.hide()
	_exit_match_button.show()
	_request("loaded", {"match_id": data.match_id})


func _clear_arena() -> void:
	_exit_match_button.hide()
	if arena:
		arena.playing = false
		remove_child(arena)
		arena.queue_free()
		arena = null
	_arena_result = ""


func _exit_room(message: String) -> void:
	_clear_arena()
	room = {}
	_status.text = message
	_show_room()


func _back() -> void:
	_disconnect()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _leave_room() -> void:
	_leaving = true
	_request("leave")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if room.is_empty():
		_back()
	elif not _select.visible:
		# 等待加入阶段还没有选人浮层，Esc 直接退出房间
		_on_select_back()
