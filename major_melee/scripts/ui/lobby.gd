extends Control
## 局域网联机房间界面：创建房间 / 加入房间。
##
## 创建房间：自动开 7777 端口，显示本机 IP（点击复制）；
##           房客加入后出现「开始选专业」，点击后双方进入选专业界面。
## 加入房间：输入房主 IP 后「搜索房间并加入」；加入成功后等待房主开始选专业。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

var _status_label: Label
var _player_list_label: Label

# 初始视图：两个入口按钮
var _entry_box: VBoxContainer
var _host_room_button: Button
var _join_room_button: Button

# 创建房间视图
var _host_view: VBoxContainer
var _start_select_button: Button

# 加入房间视图
var _join_view: VBoxContainer
var _ip_edit: LineEdit
var _search_button: Button

var _back_button: Button
var _join_started_ms := 0   # 发起加入的时刻（0=未在连接），用于超时判断
var _guest_joined := false  # 房主视角：房客是否已加入


func _ready() -> void:
	theme = UIStyle.theme()
	NetworkManager.host_started.connect(_on_host_started)
	NetworkManager.join_succeeded.connect(_on_join_succeeded)
	NetworkManager.join_failed.connect(_on_join_failed)
	NetworkManager.peer_joined.connect(_on_peer_joined)
	NetworkManager.peer_left.connect(_on_peer_left)
	NetworkManager.server_left.connect(_on_server_left)
	_build()
	_show_entry()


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
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(520.0, 0.0)
	panel.add_child(box)

	var title := Label.new()
	title.text = "局域网联机"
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

	_player_list_label = Label.new()
	_player_list_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_list_label.add_theme_font_size_override("font_size", 14)
	_player_list_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_player_list_label.text = "已连接玩家：无"
	box.add_child(_player_list_label)

	# --- 初始视图：创建房间 / 加入房间 ---
	_entry_box = VBoxContainer.new()
	_entry_box.add_theme_constant_override("separation", 12)
	box.add_child(_entry_box)

	_host_room_button = Button.new()
	_host_room_button.text = "创建房间"
	_host_room_button.focus_mode = Control.FOCUS_NONE
	_host_room_button.custom_minimum_size = Vector2(320.0, 54.0)
	_host_room_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_host_room_button.pressed.connect(_on_host_room_pressed)
	UIStyle.style_action_button(_host_room_button, UIStyle.GOLD, 20, 54.0)
	_entry_box.add_child(_host_room_button)

	_join_room_button = Button.new()
	_join_room_button.text = "加入房间"
	_join_room_button.focus_mode = Control.FOCUS_NONE
	_join_room_button.custom_minimum_size = Vector2(320.0, 54.0)
	_join_room_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_room_button.pressed.connect(_on_join_room_pressed)
	UIStyle.style_action_button(_join_room_button, UIStyle.GOLD, 20, 54.0)
	_entry_box.add_child(_join_room_button)

	# --- 创建房间视图：IP 列表 + 等待 + 开始选专业 ---
	_host_view = VBoxContainer.new()
	_host_view.add_theme_constant_override("separation", 10)
	box.add_child(_host_view)

	var ip_hint := Label.new()
	ip_hint.text = "本机 IP（点击复制，默认端口 %d）" % NetworkManager.DEFAULT_PORT
	ip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_hint.add_theme_font_size_override("font_size", 14)
	ip_hint.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_host_view.add_child(ip_hint)

	for entry in _local_ips():
		var ip_button := Button.new()
		ip_button.text = "%s　·　%s（%s）" % [entry["ip"], entry["name"], entry["kind"]]
		ip_button.focus_mode = Control.FOCUS_NONE
		ip_button.custom_minimum_size = Vector2(380.0, 36.0)
		ip_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ip_button.pressed.connect(_on_ip_copy_pressed.bind(entry["ip"]))
		UIStyle.style_ghost_button(ip_button, 15)
		_host_view.add_child(ip_button)

	_start_select_button = Button.new()
	_start_select_button.text = "开始选专业 ▶"
	_start_select_button.focus_mode = Control.FOCUS_NONE
	_start_select_button.custom_minimum_size = Vector2(320.0, 52.0)
	_start_select_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_select_button.visible = false
	_start_select_button.pressed.connect(_on_start_select_pressed)
	UIStyle.style_action_button(_start_select_button, UIStyle.GOLD, 19, 52.0)
	_host_view.add_child(_start_select_button)

	# --- 加入房间视图：IP 输入 + 搜索并加入 ---
	_join_view = VBoxContainer.new()
	_join_view.add_theme_constant_override("separation", 10)
	box.add_child(_join_view)

	var ip_label := Label.new()
	ip_label.text = "房主 IP（默认端口 %d）" % NetworkManager.DEFAULT_PORT
	ip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_label.add_theme_font_size_override("font_size", 14)
	ip_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_join_view.add_child(ip_label)

	_ip_edit = LineEdit.new()
	_ip_edit.text = "192.168."
	_ip_edit.placeholder_text = "输入房主 IP，例如 192.168.1.23"
	_ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_edit.custom_minimum_size = Vector2(320.0, 44.0)
	_ip_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_view.add_child(_ip_edit)

	_search_button = Button.new()
	_search_button.text = "搜索房间并加入"
	_search_button.focus_mode = Control.FOCUS_NONE
	_search_button.custom_minimum_size = Vector2(320.0, 50.0)
	_search_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_search_button.pressed.connect(_on_search_pressed)
	UIStyle.style_action_button(_search_button, UIStyle.GOLD, 18, 50.0)
	_join_view.add_child(_search_button)

	# --- 返回 ---
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
	box.add_child(spacer)

	_back_button = Button.new()
	_back_button.text = "← 返回标题"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.custom_minimum_size = Vector2(200.0, 40.0)
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(_back_button, 16)
	box.add_child(_back_button)


# --- 视图切换 ---
func _show_entry() -> void:
	_entry_box.visible = true
	_host_view.visible = false
	_join_view.visible = false
	_status_label.text = "选择创建房间或加入房间"


func _show_host_view() -> void:
	_entry_box.visible = false
	_host_view.visible = true
	_join_view.visible = false


func _show_join_view() -> void:
	_entry_box.visible = false
	_host_view.visible = false
	_join_view.visible = true


# --- 连接动作 ---
func _on_host_room_pressed() -> void:
	AudioManager.play("ui_click")
	if NetworkManager.is_online():
		return
	if NetworkManager.host(NetworkManager.DEFAULT_PORT):
		_show_host_view()
		_status_label.text = "房间已创建（端口 %d），等待房客加入…" % NetworkManager.port
	else:
		_status_label.text = "创建失败：端口 %d 可能被占用（请关掉其他游戏实例后重试）" % NetworkManager.DEFAULT_PORT


func _on_join_room_pressed() -> void:
	AudioManager.play("ui_click")
	if NetworkManager.is_online():
		return
	_show_join_view()
	_status_label.text = "输入房主 IP 后点击「搜索房间并加入」"


func _on_search_pressed() -> void:
	AudioManager.play("ui_click")
	if NetworkManager.is_online():
		return
	var ip := _ip_edit.text.strip_edges()
	if ip.is_empty():
		_status_label.text = "请先输入房主 IP"
		return
	_search_button.disabled = true
	NetworkManager.join(ip, NetworkManager.DEFAULT_PORT)
	_join_started_ms = Time.get_ticks_msec()
	_status_label.text = "正在搜索房间 %s:%d …" % [ip, NetworkManager.DEFAULT_PORT]


func _on_ip_copy_pressed(ip: String) -> void:
	DisplayServer.clipboard_set(ip)
	_status_label.text = "已复制 IP：%s，发给房客即可" % ip


func _on_start_select_pressed() -> void:
	if not NetworkManager.is_server():
		return
	if not _guest_joined:
		return
	_net_goto_select.rpc()


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	if NetworkManager.is_online():
		NetworkManager.disconnect_peer()
	GameState.networked = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# --- 进入选专业 ---
func _enter_select() -> void:
	GameState.networked = true
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


# --- RPC ---
@rpc("authority", "call_local", "reliable")
func _net_goto_select() -> void:
	_enter_select()


# --- NetworkManager 信号 ---
func _on_host_started(_port: int) -> void:
	_show_host_view()
	_status_label.text = "房间已创建（端口 %d），等待房客加入…" % NetworkManager.port


func _on_join_succeeded() -> void:
	AudioManager.play("ui_confirm")
	_join_started_ms = 0
	_search_button.disabled = true
	_status_label.text = "已加入房间，等待房主开始选专业…"
	_player_list_label.text = "已连接玩家：房主、我"


func _on_join_failed(reason: String) -> void:
	_join_started_ms = 0
	_search_button.disabled = false
	_status_label.text = reason


func _on_peer_joined(_peer_id: int) -> void:
	_guest_joined = true
	_status_label.text = "房客已加入！点击「开始选专业」进入选专业界面。"
	_start_select_button.visible = true
	_player_list_label.text = "已连接玩家：房主、房客"


func _on_peer_left(_peer_id: int) -> void:
	_guest_joined = false
	_start_select_button.visible = false
	_status_label.text = "房客已离开，继续等待新的房客加入…"
	_player_list_label.text = "已连接玩家：房主"


func _on_server_left() -> void:
	_join_started_ms = 0
	_search_button.disabled = false
	_status_label.text = "房主已断开连接。"
	_player_list_label.text = "已连接玩家：无"


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()


# --- 连接超时检测：加入后 8 秒仍未连上则提示并复位 ---
func _process(_delta: float) -> void:
	if _join_started_ms > 0 and not NetworkManager.is_online():
		if Time.get_ticks_msec() - _join_started_ms > 8000:
			_join_started_ms = 0
			_search_button.disabled = false
			_status_label.text = "未搜索到房间。请检查房主 IP、端口 %d，以及防火墙是否放行。" % NetworkManager.DEFAULT_PORT
			NetworkManager.disconnect_peer()


## 本机 IPv4 地址列表，每项带网卡名标注（房客填其中一个即可）。
## 用 get_local_interfaces() 把地址和网卡名对上，方便辨认该发哪个给房客。
## 严格校验是否为可用的 IPv4 地址：
## 4 段纯数字点分十进制（拒绝 IPv6 / 带作用域后缀的地址），
## 且排除回环 127.* 和没用的链路本地 169.254.*。
func _is_ipv4(addr: String) -> bool:
	var parts := addr.split(".", false)
	if parts.size() != 4:
		return false
	for part in parts:
		if part.is_empty() or part.length() > 3:
			return false
		if not part.is_valid_int():
			return false
		var octet := int(part)
		if octet < 0 or octet > 255:
			return false
	if addr.begins_with("127.") or addr.begins_with("169.254."):
		return false
	return true


## 地址类型标注：RFC1918 私有段 = 内网（热点/路由器/ZeroTier），其余 = 公网
func _addr_kind(addr: String) -> String:
	var parts := addr.split(".", false)
	if parts.size() != 4:
		return ""
	var a := int(parts[0])
	var b := int(parts[1])
	if a == 10 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168):
		return "内网"
	return "公网"


## 是否为无线网卡（Windows：WLAN；部分系统叫 Wi-Fi / 无线网络连接）
func _is_wlan(name: String) -> bool:
	var lower := name.to_lower()
	return lower.contains("wlan") or lower.contains("wi-fi") or lower.contains("wifi") 			or lower.contains("无线")


func _local_ips() -> Array:
	# 只显示无线网卡（WLAN）的 IPv4；没有无线网卡时回退到全部 IPv4，保证房间仍可用
	var result: Array = []
	var seen := {}
	for info in IP.get_local_interfaces():
		var adapter := String(info["name"])
		for addr in info["addresses"]:
			var addr_text := String(addr)
			if _is_ipv4(addr_text) and not seen.has(addr_text) and _is_wlan(adapter):
				seen[addr_text] = true
				result.append({
					"ip": addr_text,
					"name": adapter,
					"kind": _addr_kind(addr_text),
				})
	if result.is_empty():
		# 没有无线网卡（比如插网线）：回退显示全部 IPv4，保证房间仍可用
		for addr in IP.get_local_addresses():
			var addr_text := String(addr)
			if _is_ipv4(addr_text) and not seen.has(addr_text):
				seen[addr_text] = true
				result.append({"ip": addr_text, "name": "网络", "kind": _addr_kind(addr_text)})
	return result
