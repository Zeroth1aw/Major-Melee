extends Control
## 局域网联机大厅：Host / Join + 选人 + 开始。
## 房主创建服务器并选人；客户端加入并选人；房主点「开始」后双方进入对战。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

var _selected: StringName = &""          # 本地玩家选的角色
var _remote_selected: StringName = &""  # 远端玩家选的角色（房主视角才有意义）
var _char_buttons: Dictionary = {}
var _pick_label: Label
var _status_label: Label
var _host_button: Button
var _join_button: Button
var _start_button: Button
var _ip_edit: LineEdit
var _port_spin: SpinBox
var _host_ip_label: Label
var _player_list_label: Label
var _join_started_ms := 0   # 发起加入的时刻（0=未在连接），用于超时判断


func _ready() -> void:
	theme = UIStyle.theme()
	NetworkManager.host_started.connect(_on_host_started)
	NetworkManager.join_succeeded.connect(_on_join_succeeded)
	NetworkManager.join_failed.connect(_on_join_failed)
	NetworkManager.peer_joined.connect(_on_peer_joined)
	NetworkManager.peer_left.connect(_on_peer_left)
	NetworkManager.server_left.connect(_on_server_left)
	_build()
	_refresh()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	var center := CenterContainer.new()
	add_child(center)
	UIStyle.full_rect(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(1.0, 0.85, 0.45, 0.4), 16, 2, 28.0
	))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(480.0, 0.0)
	panel.add_child(box)

	var title := Label.new()
	title.text = "局域网对战"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	box.add_child(title)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)

	# 本机 IP（房主用它告诉房客该填哪个 IP）
	_host_ip_label = Label.new()
	_host_ip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_host_ip_label.add_theme_font_size_override("font_size", 13)
	_host_ip_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_host_ip_label.text = "本机 IP：" + _format_local_ips()
	box.add_child(_host_ip_label)

	# 已连接玩家列表
	_player_list_label = Label.new()
	_player_list_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_list_label.add_theme_font_size_override("font_size", 14)
	_player_list_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_player_list_label.text = "已连接玩家：无"
	box.add_child(_player_list_label)

	# --- 选人 ---
	_pick_label = Label.new()
	_pick_label.text = "尚未选择角色"
	_pick_label.add_theme_font_size_override("font_size", 14)
	_pick_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	box.add_child(_pick_label)

	var char_list := VBoxContainer.new()
	char_list.add_theme_constant_override("separation", 4)
	box.add_child(char_list)
	for data in CharacterDB.get_all():
		var card := Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 40.0)
		card.pressed.connect(_on_character_pressed.bind(data.id))
		char_list.add_child(card)
		_char_buttons[data.id] = card
		UIStyle.style_character_card(card, data.color, false, 17)

	# --- Host / Join ---
	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 8)
	box.add_child(net_row)

	_host_button = Button.new()
	_host_button.text = "创建主机 (Host)"
	_host_button.focus_mode = Control.FOCUS_NONE
	_host_button.pressed.connect(_on_host_pressed)
	UIStyle.style_action_button(_host_button, UIStyle.GOLD, 17, 40.0)
	net_row.add_child(_host_button)

	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "主机 IP"
	_ip_edit.custom_minimum_size = Vector2(150.0, 40.0)
	net_row.add_child(_ip_edit)

	_join_button = Button.new()
	_join_button.text = "加入 (Join)"
	_join_button.focus_mode = Control.FOCUS_NONE
	_join_button.pressed.connect(_on_join_pressed)
	UIStyle.style_ghost_button(_join_button, 16)
	net_row.add_child(_join_button)

	_port_spin = SpinBox.new()
	_port_spin.min_value = 1024
	_port_spin.max_value = 65535
	_port_spin.step = 1
	_port_spin.value = NetworkManager.port
	_port_spin.custom_minimum_size = Vector2(100.0, 40.0)
	net_row.add_child(_port_spin)

	# --- 开始 / 返回 ---
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	box.add_child(action_row)

	_start_button = Button.new()
	_start_button.text = "开始对战 ▶"
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.pressed.connect(_on_start_pressed)
	_start_button.disabled = true
	UIStyle.style_action_button(_start_button, UIStyle.GOLD, 19, 46.0)
	action_row.add_child(_start_button)

	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back, 16)
	action_row.add_child(back)


# --- 连接 ---
func _on_host_pressed() -> void:
	if NetworkManager.is_online():
		return
	if NetworkManager.host(int(_port_spin.value)):
		_status_label.text = "已创建主机，端口 %d。\n告诉对方你的 IP：%s" % [NetworkManager.port, _format_local_ips()]
		_refresh()


func _on_join_pressed() -> void:
	if NetworkManager.is_online():
		return
	var ip := _ip_edit.text.strip_edges()
	if ip.is_empty():
		_status_label.text = "请输入主机 IP"
		return
	NetworkManager.join(ip, int(_port_spin.value))
	_join_started_ms = Time.get_ticks_msec()
	_status_label.text = "正在连接 %s:%d ..." % [ip, int(_port_spin.value)]
	_refresh()


func _on_start_pressed() -> void:
	if not NetworkManager.is_server():
		return
	if _selected == &"" or _remote_selected == &"":
		_status_label.text = "双方都选好角色才能开始"
		return
	var p1 := String(_selected)
	var p2 := String(_remote_selected)
	_net_start.rpc(p1, p2)


func _on_back_pressed() -> void:
	if NetworkManager.is_online():
		NetworkManager.disconnect_peer()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# --- 选人 ---
func _on_character_pressed(id: StringName) -> void:
	_selected = id
	if NetworkManager.is_online() and not NetworkManager.is_server():
		_net_character.rpc_id(1, String(id))
	_refresh()


# --- 进入对战 ---
func _enter_match(p1: String, p2: String) -> void:
	GameState.p1_character = StringName(p1)
	GameState.p2_character = StringName(p2)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# --- RPC ---
@rpc("any_peer", "call_remote", "reliable")
func _net_character(id: String) -> void:
	if not NetworkManager.is_server():
		return
	_remote_selected = StringName(id)
	_refresh()


@rpc("authority", "call_local", "reliable")
func _net_start(p1: String, p2: String) -> void:
	_enter_match(p1, p2)


# --- NetworkManager 信号 ---
func _on_host_started(_port: int) -> void:
	_refresh()


func _on_join_succeeded() -> void:
	_join_started_ms = 0
	_status_label.text = "已连接，等待房主开始。"
	if _selected != &"":
		_net_character.rpc_id(1, String(_selected))
	_refresh()


func _on_join_failed(reason: String) -> void:
	_join_started_ms = 0
	_status_label.text = reason
	_refresh()


func _on_peer_joined(_peer_id: int) -> void:
	_status_label.text = "对方已加入！双方选好角色后点「开始对战」。"
	_refresh()


func _on_peer_left(_peer_id: int) -> void:
	_remote_selected = &""
	_refresh()


func _on_server_left() -> void:
	_status_label.text = "主机已断开。"
	_refresh()


# --- 刷新 ---
func _refresh() -> void:
	# 已连接玩家列表
	var ids: Array = NetworkManager.get_player_ids()
	if ids.is_empty():
		_player_list_label.text = "已连接玩家：无"
	else:
		var names := PackedStringArray()
		for id in ids:
			names.append("房主" if id == 1 else "房客 P%d" % id)
		_player_list_label.text = "已连接玩家：" + "、".join(names)

	for data in CharacterDB.get_all():
		var card: Button = _char_buttons[data.id]
		var selected: bool = _selected == data.id
		card.text = ("▶ " if selected else "　") + "%s　·　%s" % [data.display_name, data.weapon_name]
		UIStyle.style_character_card(card, data.color, selected, 17)

	if _selected == &"":
		_pick_label.text = "尚未选择角色"
		_pick_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	else:
		var data := CharacterDB.get_data(_selected)
		_pick_label.text = "已选择：%s" % data.display_name
		_pick_label.add_theme_color_override("font_color", data.color)

	if not NetworkManager.is_online():
		_host_button.disabled = false
		_join_button.disabled = false
		_start_button.disabled = true
		_start_button.visible = false
	elif NetworkManager.is_server():
		_host_button.disabled = true
		_join_button.disabled = true
		_start_button.visible = true
		_start_button.disabled = _selected == &"" or _remote_selected == &""
	else:
		_host_button.disabled = true
		_join_button.disabled = true
		_start_button.visible = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()


## 连接超时检测：加入后 8 秒仍未连上则提示并复位。
func _process(_delta: float) -> void:
	if _join_started_ms > 0 and not NetworkManager.is_online():
		if Time.get_ticks_msec() - _join_started_ms > 8000:
			_join_started_ms = 0
			_status_label.text = "连接超时。请检查对方 IP、端口，以及防火墙是否放行 UDP %d。" % int(_port_spin.value)
			NetworkManager.disconnect_peer()


## 本机 IPv4 地址列表（房主告诉房客用哪个 IP）。
func _format_local_ips() -> String:
	var ips := PackedStringArray()
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.contains(":") and not addr.begins_with("127."):
			ips.append(addr)
	if ips.is_empty():
		return "（未检测到）"
	return "、".join(ips)
