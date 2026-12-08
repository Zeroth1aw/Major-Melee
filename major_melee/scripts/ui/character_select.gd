extends Control
## 选专业界面，两种模式：
## - 同屏（GameState.networked == false）：左右两栏 P1 / P2 各自选，选完即开。
## - 局域网（GameState.networked == true）：各自选一个专业并同步给对方；
##   双方都选好后，房主点「开始对战」，两端同时进入对战。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

const P1_COLOR := Color("#7cc4ff")
const P2_COLOR := Color("#ffb070")  # P2 强调色

# --- 同屏模式状态 ---
var _selected: Dictionary = {1: &"", 2: &""}
var _cards: Dictionary = {1: {}, 2: {}}
var _pick_labels: Dictionary = {}
var _status_label: Label
var _start_button: Button

# --- 局域网模式状态 ---
var _net_cards: Dictionary = {}
var _net_pick_label: Label
var _net_remote_label: Label
var _net_status_label: Label
var _net_start_button: Button
var _my_pick: StringName = &""
var _remote_pick: StringName = &""


func _ready() -> void:
	theme = UIStyle.theme()
	GameState.reset()
	if GameState.networked:
		_build_lan()
		_refresh_lan()
	else:
		_build_local()
		_refresh()


# ---------------------------------------------------------------- 同屏模式

func _build_local() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	UIStyle.full_rect(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# --- 顶部：返回 + 标题 ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	top.add_child(_make_back_button())

	var title := Label.new()
	title.text = "选择你的专业"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(140.0, 0.0)
	top.add_child(balance)

	# --- 中部：P1 / VS / P2 ---
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)

	row.add_child(_make_player_panel(1))

	var vs := Label.new()
	vs.text = "VS"
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.custom_minimum_size = Vector2(56.0, 0.0)
	vs.add_theme_font_size_override("font_size", 42)
	vs.add_theme_color_override("font_color", Color(1, 0.85, 0.4, 0.85))
	row.add_child(vs)

	row.add_child(_make_player_panel(2))

	# --- 底部：状态 + 开始对战 ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	root.add_child(footer)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)

	_start_button = Button.new()
	_start_button.text = "开始对战 ▶"
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.custom_minimum_size = Vector2(240.0, 54.0)
	_start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_button.visible = false
	_start_button.pressed.connect(_on_start_pressed)
	UIStyle.style_action_button(_start_button, UIStyle.GOLD, 22, 54.0)
	footer.add_child(_start_button)


func _make_back_button() -> Button:
	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(140.0, 40.0)
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back)
	return back


func _make_player_panel(player: int) -> PanelContainer:
	var accent := P1_COLOR if player == 1 else P2_COLOR

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(accent.r, accent.g, accent.b, 0.4), 14, 2, 16.0
	))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var header := Label.new()
	header.text = "P%d 玩家" % player
	header.add_theme_font_size_override("font_size", 26)
	header.add_theme_color_override("font_color", accent)
	column.add_child(header)

	var pick := Label.new()
	pick.text = "尚未选择"
	pick.add_theme_font_size_override("font_size", 14)
	pick.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	column.add_child(pick)
	_pick_labels[player] = pick

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(list)

	for data in CharacterDB.get_all():
		var card := Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 50.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_card_pressed.bind(player, data.id))
		list.add_child(card)
		_cards[player][data.id] = card
		UIStyle.style_character_card(card, data.color, false, 19)

	return panel


func _on_card_pressed(player: int, id: StringName) -> void:
	_selected[player] = id
	_refresh()


func _refresh() -> void:
	for player in [1, 2]:
		var chosen: StringName = _selected[player]
		for data in CharacterDB.get_all():
			var card: Button = _cards[player][data.id]
			var selected := chosen == data.id
			card.text = ("▶ " if selected else "　") + "%s　·　%s" % [
				data.display_name, data.weapon_name
			]
			UIStyle.style_character_card(card, data.color, selected, 19)

		var pick: Label = _pick_labels[player]
		if chosen == &"":
			pick.text = "尚未选择"
			pick.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
		else:
			var data := CharacterDB.get_data(chosen)
			pick.text = "已选择：%s" % data.display_name
			pick.add_theme_color_override("font_color", data.color)

	var ready: bool = _selected[1] != &"" and _selected[2] != &""
	_start_button.visible = ready
	if ready:
		var d1 := CharacterDB.get_data(_selected[1])
		var d2 := CharacterDB.get_data(_selected[2])
		_status_label.text = "%s　VS　%s　　双方就绪，点击开始对战" % [d1.display_name, d2.display_name]
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		var missing := PackedStringArray()
		if _selected[1] == &"":
			missing.append("P1")
		if _selected[2] == &"":
			missing.append("P2")
		_status_label.text = "等待 %s 选择专业" % "、".join(missing)
		_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)


func _on_start_pressed() -> void:
	if _selected[1] == &"" or _selected[2] == &"":
		return
	GameState.p1_character = _selected[1]
	GameState.p2_character = _selected[2]
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# ---------------------------------------------------------------- 局域网模式

func _build_lan() -> void:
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
	box.custom_minimum_size = Vector2(520.0, 0.0)
	panel.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	box.add_child(top)

	top.add_child(_make_back_button())

	var title := Label.new()
	title.text = "选择你的专业（联机）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(140.0, 0.0)
	top.add_child(balance)

	_net_pick_label = Label.new()
	_net_pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_pick_label.add_theme_font_size_override("font_size", 15)
	_net_pick_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_net_pick_label.text = "我的选择：尚未选择"
	box.add_child(_net_pick_label)

	_net_remote_label = Label.new()
	_net_remote_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_remote_label.add_theme_font_size_override("font_size", 15)
	_net_remote_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_net_remote_label.text = "对方：尚未选择"
	box.add_child(_net_remote_label)

	var char_list := VBoxContainer.new()
	char_list.add_theme_constant_override("separation", 4)
	box.add_child(char_list)
	for data in CharacterDB.get_all():
		var card := Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 42.0)
		card.pressed.connect(_on_net_card_pressed.bind(data.id))
		char_list.add_child(card)
		_net_cards[data.id] = card
		UIStyle.style_character_card(card, data.color, false, 17)

	_net_status_label = Label.new()
	_net_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_status_label.add_theme_font_size_override("font_size", 15)
	_net_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	box.add_child(_net_status_label)

	_net_start_button = Button.new()
	_net_start_button.text = "开始对战 ▶"
	_net_start_button.focus_mode = Control.FOCUS_NONE
	_net_start_button.custom_minimum_size = Vector2(280.0, 50.0)
	_net_start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_net_start_button.visible = false
	_net_start_button.pressed.connect(_on_net_start_pressed)
	UIStyle.style_action_button(_net_start_button, UIStyle.GOLD, 20, 50.0)
	box.add_child(_net_start_button)

	# 断线兜底
	NetworkManager.peer_left.connect(_on_net_peer_left)
	NetworkManager.server_left.connect(_on_net_server_left)


func _on_net_card_pressed(id: StringName) -> void:
	_my_pick = id
	if NetworkManager.is_online() and not NetworkManager.is_server():
		_net_pick.rpc_id(1, String(id))
	elif NetworkManager.is_server():
		# 房主把自己的选择广播给房客
		_net_remote.rpc(String(id))
	_refresh_lan()


func _refresh_lan() -> void:
	for data in CharacterDB.get_all():
		var card: Button = _net_cards[data.id]
		var selected: bool = _my_pick == data.id
		card.text = ("▶ " if selected else "　") + "%s　·　%s" % [
			data.display_name, data.weapon_name
		]
		UIStyle.style_character_card(card, data.color, selected, 17)

	if _my_pick == &"":
		_net_pick_label.text = "我的选择：尚未选择"
		_net_pick_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	else:
		var my_data := CharacterDB.get_data(_my_pick)
		_net_pick_label.text = "我的选择：%s" % my_data.display_name
		_net_pick_label.add_theme_color_override("font_color", my_data.color)

	if _remote_pick == &"":
		_net_remote_label.text = "对方：尚未选择"
	else:
		var remote_data := CharacterDB.get_data(_remote_pick)
		_net_remote_label.text = "对方：%s" % remote_data.display_name

	var both_ready: bool = _my_pick != &"" and _remote_pick != &""
	if not NetworkManager.is_online():
		_net_status_label.text = "连接已断开"
		_net_start_button.visible = false
	elif NetworkManager.is_server():
		_net_start_button.visible = both_ready
		if both_ready:
			_net_status_label.text = "双方都选好了，点击「开始对战」"
		else:
			_net_status_label.text = "等待双方都选好专业（房主可开始）"
	else:
		_net_status_label.text = "等待房主开始对战…"
		_net_start_button.visible = false


func _on_net_start_pressed() -> void:
	if not NetworkManager.is_server():
		return
	if _my_pick == &"" or _remote_pick == &"":
		return
	_net_start.rpc(String(_my_pick), String(_remote_pick))


func _enter_match(p1: String, p2: String) -> void:
	GameState.p1_character = StringName(p1)
	GameState.p2_character = StringName(p2)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _leave_lan() -> void:
	if NetworkManager.is_online():
		NetworkManager.disconnect_peer()
	GameState.networked = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# --- RPC ---
@rpc("any_peer", "call_remote", "reliable")
func _net_pick(id: String) -> void:
	if not NetworkManager.is_server():
		return
	_remote_pick = StringName(id)
	_refresh_lan()


@rpc("authority", "call_remote", "reliable")
func _net_remote(id: String) -> void:
	_remote_pick = StringName(id)
	_refresh_lan()


@rpc("authority", "call_local", "reliable")
func _net_start(p1: String, p2: String) -> void:
	_enter_match(p1, p2)


# --- 联机断线兜底 ---
func _on_net_peer_left(_peer_id: int) -> void:
	_remote_pick = &""
	_refresh_lan()


func _on_net_server_left() -> void:
	_my_pick = &""
	_remote_pick = &""
	_refresh_lan()


# ---------------------------------------------------------------- 公共

func _on_back_pressed() -> void:
	if GameState.networked:
		_leave_lan()
	else:
		GameState.networked = false
		get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
