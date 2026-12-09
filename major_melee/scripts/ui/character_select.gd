extends Control
## 选专业界面，两种模式：
## - 同屏（GameState.networked == false）：左右两栏 P1 / P2 各自选，选完即开。
## - 局域网（GameState.networked == true）：各自选一个专业并同步给对方；
##   双方都选好后，房主点「开始对战」，两端同时进入对战。
##
## 选择持久化在 GameState.p1_pick / p2_pick（联机按房主=p1、房客=p2），
## 从选技能界面返回后能恢复；进入战斗时才转正到 p1/p2_character。
## 选了交叉工程会先跳到选技能界面（J/K/L 各选一个原版技能）。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")
const INTERDISCIPLINARY := &"interdisciplinary"

const P1_COLOR := Color("#7cc4ff")
const P2_COLOR := Color("#ffb070")  # P2 强调色

# --- 同屏模式状态 ---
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


func _ready() -> void:
	theme = UIStyle.theme()
	if GameState.networked:
		_build_lan()
		_refresh_lan()
		_sync_my_side()  # 从选技能界面返回 / 刚连接上时，把我的选择同步给对方
	else:
		_build_local()
		_refresh()


## 我在联机里的号位：房主 = 1，房客 = 2。
func _my_side() -> int:
	return 1 if NetworkManager.is_server() else 2


func _get_pick(player: int) -> StringName:
	return GameState.p1_pick if player == 1 else GameState.p2_pick


## 某号位是否需要选技能（只有选了交叉工程才需要）。
func _needs_skills(player: int) -> bool:
	return _get_pick(player) == INTERDISCIPLINARY


## 开局前的技能校验：只有选了交叉工程的一侧必须选好 3 个技能。
func _skills_ok() -> bool:
	for player in [1, 2]:
		if _needs_skills(player) and not GameState.extra_skills_ready(player):
			return false
	return true


func _set_pick(player: int, id: StringName) -> void:
	if player == 1:
		GameState.p1_pick = id
	else:
		GameState.p2_pick = id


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
	AudioManager.play("ui_click")
	var previous := _get_pick(player)
	_set_pick(player, id)
	if previous != id:
		# 换角色时清掉该号位的交叉工程技能
		GameState.set_extra_skills(player, [] as Array[StringName])
	if id == INTERDISCIPLINARY:
		# 进入第二个界面：选三个技能（选完会回到本界面）
		GameState.skill_pick_player = player
		get_tree().change_scene_to_file("res://scenes/skill_select.tscn")
		return
	_refresh()


func _refresh() -> void:
	for player in [1, 2]:
		var chosen := _get_pick(player)
		for data in CharacterDB.get_all():
			var card: Button = _cards[player][data.id]
			var selected: bool = chosen == data.id
			card.text = ("▶ " if selected else "　") + "%s　·　%s" % [
				data.display_name, data.weapon_name
			]
			UIStyle.style_character_card(card, data.color, selected, 19)

		var pick: Label = _pick_labels[player]
		if chosen == &"":
			pick.text = "尚未选择"
			pick.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
		elif chosen == INTERDISCIPLINARY:
			if GameState.extra_skills_ready(player):
				pick.text = "已选择：交叉工程（技能已选好）"
				pick.add_theme_color_override("font_color", CharacterDB.get_data(chosen).color)
			else:
				pick.text = "已选择：交叉工程（还没选技能！）"
				pick.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		else:
			var data := CharacterDB.get_data(chosen)
			pick.text = "已选择：%s" % data.display_name
			pick.add_theme_color_override("font_color", data.color)

	var ready: bool = _get_pick(1) != &"" and _get_pick(2) != &""
	_start_button.visible = ready
	if ready:
		var blocked := not _skills_ok()
		_start_button.disabled = blocked
		if blocked:
			_status_label.text = "交叉工程还没选技能，点它的卡片去选技能"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		else:
			var d1 := CharacterDB.get_data(_get_pick(1))
			var d2 := CharacterDB.get_data(_get_pick(2))
			_status_label.text = "%s　VS　%s　　双方就绪，点击开始对战" % [d1.display_name, d2.display_name]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		_start_button.disabled = false
		var missing := PackedStringArray()
		if _get_pick(1) == &"":
			missing.append("P1")
		if _get_pick(2) == &"":
			missing.append("P2")
		_status_label.text = "等待 %s 选择专业" % "、".join(missing)
		_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)


func _on_start_pressed() -> void:
	if _get_pick(1) == &"" or _get_pick(2) == &"":
		return
	if not _skills_ok():
		return
	AudioManager.play("ui_confirm")
	_enter_match()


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
	AudioManager.play("ui_click")
	var previous := _get_pick(_my_side())
	_set_pick(_my_side(), id)
	if previous != id:
		GameState.set_extra_skills(_my_side(), [] as Array[StringName])
	if id == INTERDISCIPLINARY:
		GameState.skill_pick_player = _my_side()
		get_tree().change_scene_to_file("res://scenes/skill_select.tscn")
		return
	_sync_my_side()
	_refresh_lan()


## 把我这边的选择（专业 + 技能）同步给对方。
func _sync_my_side() -> void:
	if not NetworkManager.is_online():
		return
	var side := _my_side()
	var skills := GameState.get_extra_skills(side)
	var payload := PackedStringArray()
	for s in skills:
		payload.append(String(s))
	if NetworkManager.is_server():
		_net_side_sync.rpc(String(_get_pick(side)), payload)
	else:
		_net_side_sync.rpc_id(1, String(_get_pick(side)), payload)


## 收到对方的一侧同步：对方号位 = 我号位的对面。
@rpc("any_peer", "call_remote", "reliable")
func _net_side_sync(char_id: String, skills: PackedStringArray) -> void:
	var remote_side := 2 if NetworkManager.is_server() else 1
	_set_pick(remote_side, StringName(char_id))
	var arr: Array[StringName] = []
	for s in skills:
		arr.append(StringName(s))
	GameState.set_extra_skills(remote_side, arr)
	if GameState.networked:
		_refresh_lan()


func _refresh_lan() -> void:
	var my := _get_pick(_my_side())
	var remote := _get_pick(2 if _my_side() == 1 else 1)

	for data in CharacterDB.get_all():
		var card: Button = _net_cards[data.id]
		var selected: bool = my == data.id
		card.text = ("▶ " if selected else "　") + "%s　·　%s" % [
			data.display_name, data.weapon_name
		]
		UIStyle.style_character_card(card, data.color, selected, 17)

	if my == &"":
		_net_pick_label.text = "我的选择：尚未选择"
		_net_pick_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	elif my == INTERDISCIPLINARY:
		var ready: bool = GameState.extra_skills_ready(_my_side())
		_net_pick_label.text = "我的选择：交叉工程（%s）" % ("技能已选好" if ready else "还没选技能！")
		_net_pick_label.add_theme_color_override(
			"font_color", CharacterDB.get_data(my).color if ready else Color(1.0, 0.6, 0.4)
		)
	else:
		var my_data := CharacterDB.get_data(my)
		_net_pick_label.text = "我的选择：%s" % my_data.display_name
		_net_pick_label.add_theme_color_override("font_color", my_data.color)

	if remote == &"":
		_net_remote_label.text = "对方：尚未选择"
	else:
		var remote_data := CharacterDB.get_data(remote)
		var suffix := ""
		if remote == INTERDISCIPLINARY and not GameState.extra_skills_ready(2 if _my_side() == 1 else 1):
			suffix = "（对方还没选好技能）"
		_net_remote_label.text = "对方：%s%s" % [remote_data.display_name, suffix]

	var both_ready: bool = my != &"" and remote != &""
	var skills_ok := _skills_ok()
	if not NetworkManager.is_online():
		_net_status_label.text = "连接已断开"
		_net_start_button.visible = false
	elif NetworkManager.is_server():
		_net_start_button.visible = both_ready
		_net_start_button.disabled = not (both_ready and skills_ok)
		if both_ready and skills_ok:
			_net_status_label.text = "双方都准备好了，点击「开始对战」"
		elif both_ready:
			_net_status_label.text = "还有交叉工程的技能没选好"
		else:
			_net_status_label.text = "等待双方都选好专业（房主可开始）"
	else:
		_net_status_label.text = "等待房主开始对战…"
		_net_start_button.visible = false


func _on_net_start_pressed() -> void:
	if not NetworkManager.is_server():
		return
	var both_ready: bool = _get_pick(1) != &"" and _get_pick(2) != &""
	if not both_ready or not _skills_ok():
		return
	_net_start.rpc()


## 两端共用：把临时选择转正后进入对战场景。
func _enter_match() -> void:
	GameState.p1_character = GameState.p1_pick
	GameState.p2_character = GameState.p2_pick
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _leave_lan() -> void:
	if NetworkManager.is_online():
		NetworkManager.disconnect_peer()
	GameState.networked = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# --- RPC ---
@rpc("authority", "call_local", "reliable")
func _net_start() -> void:
	_enter_match()


# --- 联机断线兜底 ---
func _on_net_peer_left(_peer_id: int) -> void:
	# 房客断线：清掉 p2 侧的选择（房主视角）
	var remote_side := 2 if _my_side() == 1 else 1
	_set_pick(remote_side, &"")
	GameState.set_extra_skills(remote_side, [] as Array[StringName])
	if GameState.networked:
		_refresh_lan()


func _on_net_server_left() -> void:
	_set_pick(1, &"")
	GameState.set_extra_skills(1, [] as Array[StringName])
	if GameState.networked:
		_refresh_lan()


# ---------------------------------------------------------------- 公共

func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	if GameState.networked:
		_leave_lan()
	else:
		GameState.networked = false
		get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
