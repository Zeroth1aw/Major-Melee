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
var _select: Control              # Character selection overlay.
var _skill_overlay: Control       # Interdisciplinary skill overlay.
var _catalog := {"characters": [], "skills": []}
var _skill_pick_seat := 1
var _waiting: VBoxContainer       # Waiting overlay for incomplete rooms.
var _waiting_label: Label
var _waiting_copy: Button         # Copy the host address in LAN rooms.
var _result_panel: CenterContainer # Results and rematch options.
var _result_title: Label
var _result_status: Label
var _result_restart: Button        # Restart with current characters.
var _result_repick: Button         # Restart after selecting new characters.
var _result_ready: Button          # A guest accepts the host's rematch.
var _result_exit: Button           # Exit the room.
var _winner_id := 0
var _repick_synced := false        # Clear the guest's selection once when the host chooses again.
var _skill_selecting := false      # Room updates leave the skill selection overlay open.
var _dropout_overlay: Control      # Opponent departure overlay.
var _dropout_label: Label
var _dropout_at_ms := 0            # Time when the return to the title screen began.
var _last_frame_ms := 0            # Time of the latest server frame.
var _exit_match_button: Button    # Leave the match during play.
var _back_button: Button         # Return to the title screen.
var _lan_create_group: PanelContainer  # Room creation controls shared by LAN and campus modes.
var _lan_join_group: PanelContainer    # Room join controls shared by LAN and campus modes.
var _lan_create_box: VBoxContainer
var _lan_join_box: VBoxContainer
var _addr_group: PanelContainer        # Campus server address controls.
var _addr_box: VBoxContainer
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
	# Track frame arrivals to detect a stalled match connection.
	Gateway.framed.connect(func(_match_id: int, _tick: int, _f: Array, _e: Array, _ids: PackedInt64Array) -> void:
		_last_frame_ms = Time.get_ticks_msec())
	_build()
	_apply_mode()
	_show_room()
	if _mode() == Session.Mode.SAME_SCREEN:
		# Start a companion and open character selection directly in same-screen mode.
		_panel.visible = false
		_create.call_deferred()


func _process(_delta: float) -> void:
	if _dropout_at_ms > 0:
		if Time.get_ticks_msec() - _dropout_at_ms > 2500:
			_dropout_at_ms = -1
			_disconnect()
			get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	if arena != null and arena.playing:
		# Detect a connection failure after three seconds without server frames.
		if _last_frame_ms > 0 and Time.get_ticks_msec() - _last_frame_ms > 3000:
			_start_dropout("与对方失去连接")
			return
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
	# Group the server address, room creation, and room join controls.
	_lan_create_group = _make_lan_group("创建房间（房主）")
	_lan_create_box = _lan_create_group.get_meta("box")
	_lan_join_group = _make_lan_group("加入房间（房客）")
	_lan_join_box = _lan_join_group.get_meta("box")
	_addr_group = _make_lan_group("服务端地址")
	_addr_box = _addr_group.get_meta("box")
	_entrance.add_child(_addr_group)
	_entrance.add_child(_lan_create_group)
	_entrance.add_child(_lan_join_group)
	_lan_create_group.visible = false
	_lan_join_group.visible = false
	_addr_group.visible = false

	_back_button = _button(_entrance, "返回主菜单", _back)
	_selection = VBoxContainer.new()
	_selection.add_theme_constant_override("separation", 8)
	_top.add_child(_selection)
	_room_code = Label.new()
	_selection.add_child(_room_code)
	_copy_code = _button(_selection, "复制房间码", func() -> void: DisplayServer.clipboard_set(String(room.code)))
	_invite_address = OptionButton.new()
	_selection.add_child(_invite_address)
	_copy_address = _button(_selection, "复制本机地址（发给对方）", _copy_invite_address)
	_roster = Label.new()
	_selection.add_child(_roster)
	_ready_button = _button(_selection, "准备", func() -> void: _request("ready"))
	_recreate_button = _button(_selection, "重新创建房间", _create)
	_button(_selection, "退出房间", _leave_room)
	# The character overlay handles selection once a room opens.
	_selection.visible = false

	# Show a short notice before returning to the title screen.
	_dropout_overlay = Control.new()
	_dropout_overlay.visible = false
	add_child(_dropout_overlay)
	UIStyle.full_rect(_dropout_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dropout_overlay.add_child(dim)
	UIStyle.full_rect(dim)
	_dropout_label = Label.new()
	_dropout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dropout_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dropout_label.add_theme_font_size_override("font_size", 30)
	_dropout_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_dropout_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_dropout_label.add_theme_constant_override("outline_size", 6)
	_dropout_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dropout_overlay.add_child(_dropout_label)
	UIStyle.full_rect(_dropout_label)

	# Add the character and Interdisciplinary skill overlays.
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

	# Offer a rematch with the current or new characters.
	_result_panel = CenterContainer.new()
	_result_panel.visible = false
	_result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_result_panel)
	UIStyle.full_rect(_result_panel)
	var result_panel_box := PanelContainer.new()
	result_panel_box.custom_minimum_size = Vector2(420.0, 0.0)
	result_panel_box.add_theme_stylebox_override("panel", UIStyle.panel_style(UIStyle.PANEL_BG, UIStyle.GOLD, 1, 12, 24.0))
	_result_panel.add_child(result_panel_box)
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 12)
	result_panel_box.add_child(result_box)
	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 34)
	_result_title.add_theme_color_override("font_color", UIStyle.GOLD)
	result_box.add_child(_result_title)
	_result_status = Label.new()
	_result_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_status.add_theme_font_size_override("font_size", 15)
	_result_status.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	result_box.add_child(_result_status)
	_result_restart = _button(result_box, "直接重新开始", _on_result_restart)
	_result_repick = _button(result_box, "重新选角色再战", _on_result_repick)
	_result_ready = _button(result_box, "立即重开", _on_result_accept)
	_result_exit = _button(result_box, "退出", _on_select_back)
	# Show the result buttons after a match finishes.
	_result_restart.visible = false
	_result_repick.visible = false
	_result_ready.visible = false
	_result_exit.visible = false

	# Wait for all seats before launching the selection entrance.
	_waiting = VBoxContainer.new()
	_waiting.alignment = BoxContainer.ALIGNMENT_CENTER
	_waiting.add_theme_constant_override("separation", 14)
	_waiting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.visible = false
	add_child(_waiting)
	UIStyle.full_rect(_waiting)
	_waiting_label = Label.new()
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_label.add_theme_font_size_override("font_size", 30)
	_waiting_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_waiting_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_waiting_label.add_theme_constant_override("outline_size", 6)
	_waiting_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.add_child(_waiting_label)
	_waiting_copy = Button.new()
	_waiting_copy.text = "复制房主地址"
	_waiting_copy.focus_mode = Control.FOCUS_NONE
	_waiting_copy.custom_minimum_size = Vector2(260.0, 46.0)
	_waiting_copy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_waiting_copy.pressed.connect(func() -> void:
		var address := _invite_text()
		if not address.is_empty():
			AudioManager.play("ui_click")
			DisplayServer.clipboard_set(address))
	UIStyle.style_action_button(_waiting_copy, UIStyle.GOLD, 17, 46.0)
	_waiting.add_child(_waiting_copy)

	# Show the exit button during a match.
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
		# The LAN companion finds its only available room from the host address.
		_send_or_connect("join", {"code": ""})
		return
	var code := _join_code.text.strip_edges()
	if code.length() != 6 or not code.is_valid_int() or code.begins_with("+") or code.begins_with("-"):
		_status.text = "请输入六位数字"
		return
	_send_or_connect("join", {"code": code})


func _mode() -> int:
	return Session.mode


func _make_lan_group(header: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var label := Label.new()
	label.text = header
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.85))
	box.add_child(label)
	panel.set_meta("box", box)
	return panel


func _top_back() -> void:
	# Pin the back button to the top left.
	_move_node(_back_button, self)
	_back_button.anchor_left = 0.0
	_back_button.anchor_right = 0.0
	_back_button.anchor_top = 0.0
	_back_button.anchor_bottom = 0.0
	_back_button.offset_left = 16.0
	_back_button.offset_top = 10.0
	_back_button.offset_right = 156.0
	_back_button.offset_bottom = 50.0
	_back_button.visible = true


func _move_node(node: Control, parent: Control) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	parent.add_child(node)


func _apply_mode() -> void:
	## Configure the entrance for the selected mode.
	var mode := _mode()
	var title := _top.get_child(0) as Label
	if mode == Session.Mode.LAN_HOST or mode == Session.Mode.LAN_JOIN:
		title.text = "局域网对战"
		_capacity.visible = false
		_campus_address.visible = false
		_join_code.visible = false
		_create_button.text = "创建房间"
		# Room creation and address sharing.
		_move_node(_create_button, _lan_create_box)
		_move_node(_invite_address, _lan_create_box)
		_move_node(_copy_address, _lan_create_box)
		_fill_invite_addresses(Gateway.PORT)
		_create_button.visible = true
		_invite_address.visible = true
		_copy_address.visible = true
		# Host address and join action.
		_move_node(_address, _lan_join_box)
		_move_node(_join_button, _lan_join_box)
		_address.visible = true
		_join_button.visible = true
		_addr_group.visible = false
		_lan_create_group.visible = true
		_lan_join_group.visible = true
		_top_back()
	else:
		title.text = "校园服务器对战"
		_lan_create_group.visible = true
		_lan_join_group.visible = true
		_addr_group.visible = true
		# Both actions use the dedicated server address.
		_move_node(_campus_address, _addr_box)
		_campus_address.visible = true
		# Player count and room creation.
		_move_node(_capacity, _lan_create_box)
		_move_node(_create_button, _lan_create_box)
		_capacity.visible = true
		_create_button.visible = true
		_create_button.text = "创建房间"
		# Room code and join action.
		_move_node(_join_code, _lan_join_box)
		_move_node(_join_button, _lan_join_box)
		_join_code.visible = true
		_join_button.visible = true
		_address.visible = false
		_invite_address.visible = false
		_copy_address.visible = false
		_top_back()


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
	# LAN guests use the entered address. Hosts and same-screen clients use loopback.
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
			_select.setup({"partner_mode": _mode() == Session.Mode.SAME_SCREEN,
				"characters": _catalog["characters"], "skills": _catalog["skills"]})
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
		"opponent_left":
			if arena != null and int(data.get("room_id", -1)) == int(room.get("room_id", -2)):
				_start_dropout("对方已退出对局")
		"left", "closed":
			if room.get("room_id") == data.room_id:
				if _leaving and _local_server.port > 0:
					_disconnect()
				_leaving = false
				if event == "closed" and arena != null and arena.playing:
					_start_dropout("对方已退出对局，房间已关闭")
				else:
					_exit_room("房间已关闭" if event == "closed" else "")
		"load":
			if room.get("room_id") == data.room_id:
				_load_match(data)
		"play":
			if arena and arena.match_id == data.match_id:
				arena.playing = true
				# Reset the frame timer before the new match starts.
				_last_frame_ms = Time.get_ticks_msec()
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
	_skill_selecting = true
	_skill_pick_seat = seat
	_skill_overlay.setup(seat, _member_skills(seat), _catalog["skills"])
	_select.hide()
	_skill_overlay.show()


func _on_skills_confirmed(seat: int, skills: PackedStringArray) -> void:
	_arena_result = ""
	_request("choose", {"character": &"interdisciplinary", "skills": skills, "seat": seat})
	_show_select_overlay()


func _show_select_overlay() -> void:
	_skill_selecting = false
	_skill_overlay.hide()
	_select.show()


func _on_exit_match() -> void:
	AudioManager.play("ui_back")
	_on_select_back()


func _on_select_confirm() -> void:
	if not _arena_result.is_empty():
		_start_rematch()
		return
	_request("ready")


## Accept a rematch while keeping the current character.
func _on_result_accept() -> void:
	AudioManager.play("ui_confirm")
	_request("ready")


func _on_result_restart() -> void:
	AudioManager.play("ui_confirm")
	# Start the local rematch or wait for online players to ready up.
	_request("ready")


func _on_result_repick() -> void:
	AudioManager.play("ui_confirm")
	_start_rematch()


## Clear the selections on the server before returning to character selection.
func _start_rematch() -> void:
	_arena_result = ""
	_clear_arena()
	var clear := {"character": &"", "skills": PackedStringArray(), "seat": 1}
	_request("choose", clear)
	if int(room.get("local_partner", 0)) > 0:
		clear["seat"] = 2
		_request("choose", clear)
	_select.rematch()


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


func _invite_text() -> String:
	if _invite_address.item_count <= 0:
		return ""
	var index := _invite_address.selected if _invite_address.selected >= 0 else 0
	return _invite_address.get_item_text(index)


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
	var result_active := inside and not _arena_result.is_empty()
	var partner := int(room.get("local_partner", 0))
	var is_host: bool = partner > 0 or int(room.get("owner", 0)) == int(room.get("you", -1))
	# Return the guests to character selection when the host chooses again.
	var others_cleared := false
	var others_ready := false
	if inside:
		for id: int in room.members:
			if id == room.you:
				continue
			others_cleared = others_cleared or String(room.members[id].get("character", &"")) == ""
			others_ready = others_ready or bool(room.members[id].get("ready", false))
	_panel.visible = not inside
	_waiting.visible = inside and not arena and not full and not result_active
	if _waiting.visible:
		if _mode() == Session.Mode.CAMPUS:
			_waiting_label.text = "房间码 %s　·　等待玩家加入（%d/%d）…　Esc 退出房间" % [room.code, room.members.size(), int(room.get("capacity", 2))]
		else:
			_waiting_label.text = "等待玩家加入（%d/%d）…　Esc 退出房间" % [room.members.size(), int(room.get("capacity", 2))]
			_waiting_copy.visible = _invite_text() != ""
			_waiting_copy.text = "复制房主地址（%s）" % _invite_text()

	# The host can request readiness or clear selections for a new pick.
	if result_active and not is_host:
		if others_ready:
			others_cleared = false
		elif others_cleared and not _repick_synced:
			_repick_synced = true
			_arena_result = ""
			_clear_arena()
			_request("choose", {"character": &"", "skills": PackedStringArray(), "seat": 1})
			_select.rematch()
			result_active = false

	# Keep the final arena frame behind the results.
	var show_result := result_active
	_result_panel.visible = show_result
	_select.visible = inside and not arena and full and not show_result and not _skill_selecting
	# Keep the overlay open until the player closes it.
	_skill_overlay.visible = _skill_selecting and inside and not arena
	if show_result:
		_exit_match_button.hide()
		_result_title.text = _arena_result
		_result_restart.visible = is_host
		_result_repick.visible = is_host
		var me: Dictionary = room.members.get(room.you, {})
		_result_ready.visible = not is_host and others_ready and not bool(me.get("ready", false))
		_result_exit.visible = true
		if is_host:
			_result_status.text = "等待对方准备…" if bool(me.get("ready", false)) else "选择再战方式"
			_result_restart.disabled = bool(me.get("ready", false))
		elif bool(me.get("ready", false)):
			_result_status.text = "已确认，即将开始…"
		elif others_ready:
			_result_status.text = "房主请求立即重开：是否立即重新开始？"
		else:
			_result_status.text = "等待房主操作…"
	if not inside:
		return
	if full and not show_result and not arena:
		_select.announce()
	_select.sync_members(room.members, room.you, partner)
	_select.set_result("" if show_result else _arena_result)


func _show_result(winner: int) -> void:
	_winner_id = winner
	_repick_synced = false
	_arena_result = _winner_text()
	AudioManager.play("win" if winner == room.you else "lose" if winner != 0 else "win")


func _winner_text() -> String:
	if _winner_id == 0:
		return "平局"
	for id: int in room.members:
		if id == _winner_id:
			return "%s 获胜！" % _member_label(StringName(room.members[id].get("character", &"")))
	return "比赛结束"


func _member_label(character: StringName) -> String:
	for entry: Dictionary in _catalog.get("characters", []):
		if StringName(entry["id"]) == character:
			return String(entry["label"])
	return String(character)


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
	_result_panel.hide()
	_exit_match_button.show()
	_request("loaded", {"match_id": data.match_id})


func _clear_arena() -> void:
	_exit_match_button.hide()
	_result_panel.hide()
	if arena:
		arena.playing = false
		remove_child(arena)
		arena.queue_free()
		arena = null
	_arena_result = ""


## Show a departure notice before returning to the title screen.
func _start_dropout(text: String) -> void:
	if _dropout_at_ms != 0:
		return
	_dropout_at_ms = Time.get_ticks_msec()
	_dropout_label.text = text + "，即将返回主界面…"
	_exit_match_button.hide()
	_result_panel.hide()
	_dropout_overlay.show()
	AudioManager.play("lose")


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
		# Escape leaves the room while the selection overlay is unavailable.
		_on_select_back()
