extends Control
## 选专业界面：纯黑背景 + 程序绘制光束（占上半屏）+ 交叉工程方形入口（下半屏）。
## 所有光束/图案/名称都在根控件 _draw() 里绘制，输入由根控件 gui_input 处理，
## 没有中间控件层级，不存在遮挡问题。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")
const INTERDISCIPLINARY := &"interdisciplinary"

# --- 几何（直接用屏幕坐标，窗口 1280x720） ---
const LIGHT_POS := Vector2(640.0, 620.0)   # 光源
const BEAM_REACH := 1250.0                 # 光束长度（射出画面顶部）
const EMBLEM_RADIUS := 400.0               # 图案距光源
const EMBLEM_SIZE := 120.0                 # 图案基础尺寸
const INTER_POS := Vector2(640.0, 545.0)   # 交叉工程方形区域中心
const INTER_SIZE := 130.0

# 六道光束：key / 角度扇区（度，0=正上，负=左）
const BEAMS := [
	{"id": &"software", "deg_min": -87.0, "deg_max": -58.0},
	{"id": &"electronic", "deg_min": -56.0, "deg_max": -35.0},
	{"id": &"hydro", "deg_min": -33.0, "deg_max": -14.0},
	{"id": &"civil", "deg_min": 14.0, "deg_max": 33.0},
	{"id": &"management", "deg_min": 35.0, "deg_max": 56.0},
	{"id": &"traffic", "deg_min": 58.0, "deg_max": 87.0},
]

const FLOW_SPEED := 0.5    # 光纹流速

var _beam_textures := {}          # char_id -> 图案纹理
var _beam_progress := {}          # char_id -> 入场进度 0~1
var _emblem_alpha := {}           # char_id -> 图案透明度 0~1
var _emblem_scale := {}           # char_id -> 图案缩放（入场弹出用）
var _hover_scale := {}            # char_id -> 光束悬停缩放 1~1.08
var _hover_id := &""
var _portrait: Texture2D = null
var _portrait_alpha := 0.0            # 真人照片透明度
var _portrait_rise := 0.0             # 真人照片升起进度 0~1
var _glow_alpha := 1.0                # 照片光芒强度（入场结束后淡出）
var _portrait_alt_tex: Texture2D = null   # 备选展示图（点击切换）
var _portrait_alt := false                # 当前是否显示备选图
var _portrait_mix := 0.0                  # 切换混合度 0=儿童画 1=备选图
var _entrance_done := false               # 入场动画是否结束
var _time := 0.0
var _status_label: Label
var _start_button: Button
var _reset_button: Button
var _top_bar: HBoxContainer
var _footer_bar: HBoxContainer


func _ready() -> void:
	theme = UIStyle.theme()
	for beam in BEAMS:
		var id: StringName = beam["id"]
		_beam_textures[id] = load("res://assets/ui/select/emblem_%s.png" % id)
		_beam_progress[id] = 0.0
		_emblem_alpha[id] = 0.0
		_emblem_scale[id] = 1.0
		_hover_scale[id] = 1.0
	_beam_textures[INTERDISCIPLINARY] = null
	_portrait = load("res://assets/ui/select/portrait.png")
	_portrait_alt_tex = load("res://assets/ui/select/portrait_alt.png")
	_emblem_alpha[INTERDISCIPLINARY] = 0.0
	_emblem_scale[INTERDISCIPLINARY] = 1.0
	_hover_scale[INTERDISCIPLINARY] = 1.0
	_build()
	_play_entrance()
	# 联机：进入/返回本界面时把我这边的「专业+技能」补发给对方
	if GameState.networked and NetworkManager.is_online():
		_sync_my_side.call_deferred()
		_resync_left = 6.0
	# 断线清理：对方掉线时清掉对方一侧的选择
	NetworkManager.peer_left.connect(_on_remote_left)
	NetworkManager.peer_joined.connect(_on_peer_joined_resync)
	NetworkManager.server_left.connect(_on_server_left)
	SelectSync.side_synced.connect(_on_side_synced)
	SelectSync.match_started.connect(_on_match_started)


var _rotation_clock := 0.0            # 展示图轮换计时
var _resync_left := 0.0               # 选人同步重发剩余时间（秒）
var _resync_clock := 0.0              # 重发节拍

func _process(delta: float) -> void:
	_time += delta
	if _entrance_done:
		_rotation_clock += delta
		if _rotation_clock >= 30.0:
			_rotation_clock = 0.0
			_toggle_portrait()
	# 联机：进入界面/选择变更后 6 秒内每秒重发一次我这边的状态
	#（实测 RPC 投递可能滞后于连接建立，一次性发送会丢）
	if GameState.networked and _resync_left > 0.0:
		_resync_left -= delta
		_resync_clock += delta
		if _resync_clock >= 1.0:
			_resync_clock = 0.0
			_sync_my_side()
	queue_redraw()


func _my_side() -> int:
	return 1 if NetworkManager.is_server() else 2


func _get_pick(player: int) -> StringName:
	return GameState.p1_pick if player == 1 else GameState.p2_pick


func _set_pick(player: int, id: StringName) -> void:
	if player == 1:
		GameState.p1_pick = id
	else:
		GameState.p2_pick = id


func _needs_skills(player: int) -> bool:
	return _get_pick(player) == INTERDISCIPLINARY


func _skills_ok() -> bool:
	for player in [1, 2]:
		if _needs_skills(player) and not GameState.extra_skills_ready(player):
			return false
	return true


# ---------------------------------------------------------------- 构建

func _build() -> void:
	# 纯黑背景由 _draw() 自己绘制（子控件会盖住父控件的 _draw 内容）
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_board_input)

	# 顶部状态栏（后添加 = 输入优先；容器 PASS 放行光束点击）
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 16)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_bar.modulate.a = 0.0
	add_child(_top_bar)
	# 只占顶部 60px 条：不要 full_rect，否则会盖住光束区域、拦截点击
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = 60.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS

	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(140.0, 40.0)
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back)
	_top_bar.add_child(back)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 27)
	_status_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_status_label.add_theme_constant_override("outline_size", 6)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_child(_status_label)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(140.0, 0.0)
	balance.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_bar.add_child(balance)

	# 底部按钮
	_footer_bar = HBoxContainer.new()
	_footer_bar.add_theme_constant_override("separation", 16)
	_footer_bar.alignment = BoxContainer.ALIGNMENT_END
	_footer_bar.anchor_left = 0.0
	_footer_bar.anchor_right = 1.0
	_footer_bar.anchor_top = 1.0
	_footer_bar.anchor_bottom = 1.0
	_footer_bar.offset_top = -76.0
	_footer_bar.offset_bottom = -20.0
	_footer_bar.offset_right = -20.0
	_footer_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_footer_bar.modulate.a = 0.0
	add_child(_footer_bar)

	_reset_button = Button.new()
	_reset_button.text = "重新选择"
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.custom_minimum_size = Vector2(150.0, 46.0)
	_reset_button.pressed.connect(_on_reset_pressed)
	UIStyle.style_ghost_button(_reset_button)
	_footer_bar.add_child(_reset_button)

	_start_button = Button.new()
	_start_button.text = "开始对战 ▶"
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.custom_minimum_size = Vector2(220.0, 50.0)
	_start_button.visible = false
	_start_button.pressed.connect(_on_start_pressed)
	UIStyle.style_action_button(_start_button, UIStyle.GOLD, 20, 50.0)
	_footer_bar.add_child(_start_button)


func _play_entrance() -> void:
	# 1) 真人照片最先出现：缓缓升起并发光
	var tw_p := create_tween()
	tw_p.tween_interval(0.2)
	tw_p.tween_callback(func() -> void: AudioManager.play("skill_cast"))
	tw_p.tween_method(func(v: float) -> void: _portrait_alpha = v, 0.0, 1.0, 1.0)
	tw_p.parallel().tween_method(func(v: float) -> void: _portrait_rise = v, 0.0, 1.0, 1.2) 		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2) 光束随后出现（从左到右）
	var beam_start := 1.2
	var interval := 0.3
	for i in BEAMS.size():
		var id: StringName = BEAMS[i]["id"]
		var delay := beam_start + i * interval
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: AudioManager.play("swing", -10.0))
		tw.tween_method(func(v: float) -> void: _beam_progress[id] = v, 0.0, 1.0, 0.3) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var tw2 := create_tween()
		tw2.tween_interval(delay + 0.18)
		tw2.tween_callback(func() -> void: AudioManager.play("hover"))
		tw2.tween_method(func(v: float) -> void: _emblem_alpha[id] = v, 0.0, 1.0, 0.2)
		tw2.parallel().tween_method(func(v: float) -> void: _emblem_scale[id] = v, 0.3, 1.0, 0.26) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw3 := create_tween()
	tw3.tween_interval(beam_start + BEAMS.size() * interval + 0.3)
	tw3.tween_callback(func() -> void: AudioManager.play("hover"))
	tw3.tween_method(func(v: float) -> void: _emblem_alpha[INTERDISCIPLINARY] = v, 0.0, 1.0, 0.2)
	if _top_bar != null:
		var tw4 := create_tween()
		tw4.tween_property(_top_bar, "modulate:a", 1.0, 0.3)
	if _footer_bar != null:
		var tw5 := create_tween()
		tw5.tween_property(_footer_bar, "modulate:a", 1.0, 0.3)
	# 入场结束后光芒淡出消失
	var tw7 := create_tween()
	tw7.tween_interval(BEAMS.size() * 0.3 + 0.6)
	tw7.tween_method(func(v: float) -> void: _glow_alpha = v, 1.0, 0.0, 0.6)
	tw7.tween_callback(func() -> void:
		_entrance_done = true)



# ---------------------------------------------------------------- 输入

func _angle_deg_at(pos: Vector2) -> float:
	var d := pos - LIGHT_POS
	if d.y >= -1.0:
		return 999.0
	return rad_to_deg(atan2(d.x, -d.y))


func _beam_at(pos: Vector2) -> StringName:
	var deg := _angle_deg_at(pos)
	for beam in BEAMS:
		if beam["deg_min"] <= deg and deg <= beam["deg_max"]:
			return beam["id"]
	return &""


func _inter_rect() -> Rect2:
	return Rect2(INTER_POS - Vector2(INTER_SIZE, INTER_SIZE) * 0.6,
		Vector2(INTER_SIZE, INTER_SIZE) * 1.2)


func _on_board_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	var pos := mouse.position
	var hover := &""
	if _inter_rect().has_point(pos):
		hover = INTERDISCIPLINARY
	else:
		hover = _beam_at(pos)
	if hover != _hover_id:
		var old_hover := _hover_id
		_hover_id = hover
		if hover != &"":
			AudioManager.play("hover", -6.0)
		# 光束位似放大/还原（围绕光源）
		if old_hover != &"" and old_hover != INTERDISCIPLINARY:
			create_tween().tween_method(
				func(v: float) -> void: _hover_scale[old_hover] = v,
				_hover_scale[old_hover], 1.0, 0.12)
		if hover != &"" and hover != INTERDISCIPLINARY:
			create_tween().tween_method(
				func(v: float) -> void: _hover_scale[hover] = v,
				_hover_scale[hover], 1.08, 0.12)
		_refresh()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hover != &"":
			_on_beam_clicked(hover)


func _toggle_portrait() -> void:
	_portrait_alt = not _portrait_alt
	create_tween().tween_method(func(v: float) -> void: _portrait_mix = v,
		_portrait_mix, 1.0 if _portrait_alt else 0.0, 0.5)


func _on_beam_clicked(id: StringName) -> void:
	AudioManager.play("ui_click")
	if GameState.networked:
		var previous := _get_pick(_my_side())
		_set_pick(_my_side(), id)
		if previous != id:
			GameState.set_extra_skills(_my_side(), [] as Array[StringName])
		# 必须先同步再跳界面：交叉工程跳选技能时不走后面的同步
		_sync_my_side()
		_resync_left = 6.0
		if id == INTERDISCIPLINARY:
			GameState.skill_pick_player = _my_side()
			get_tree().change_scene_to_file("res://scenes/skill_select.tscn")
			return
		_refresh()
		return

	var player := GameState.select_turn
	var previous := _get_pick(player)
	_set_pick(player, id)
	if previous != id:
		GameState.set_extra_skills(player, [] as Array[StringName])
	if id == INTERDISCIPLINARY:
		GameState.skill_pick_player = player
		GameState.select_turn = 2 if player == 1 else 1
		get_tree().change_scene_to_file("res://scenes/skill_select.tscn")
		return
	GameState.select_turn = 2 if player == 1 else 1
	_refresh()


func _sync_my_side() -> void:
	if not NetworkManager.is_online():
		return
	var side := _my_side()
	SelectSync.send_side_sync(side, _get_pick(side), GameState.get_extra_skills(side))


## 收到对方一侧的同步：写入对方号位
func _on_side_synced(side: int, char_id: StringName, skills: Array[StringName]) -> void:
	var remote_side := 2 if _my_side() == 1 else 1
	_set_pick(remote_side, char_id)
	GameState.set_extra_skills(remote_side, skills)
	_refresh()


## 房主广播开始：两端转正选择并进入对战
func _on_match_started(p1: StringName, p2: StringName) -> void:
	GameState.p1_character = p1
	GameState.p2_character = p2
	get_tree().change_scene_to_file("res://scenes/main.tscn")


## 对方连接注册（房主端可能滞后）：立即补发我这边的选择
func _on_peer_joined_resync(_peer_id: int) -> void:
	if GameState.networked:
		_sync_my_side()
		_resync_left = 6.0


## 对方断线：清掉对方一侧的选择，避免残留导致开始判定错乱
func _on_remote_left(_peer_id: int) -> void:
	var remote_side := 2 if _my_side() == 1 else 1
	_set_pick(remote_side, &"")
	GameState.set_extra_skills(remote_side, [] as Array[StringName])
	_refresh()


func _on_server_left() -> void:
	_set_pick(1, &"")
	GameState.set_extra_skills(1, [] as Array[StringName])
	_refresh()


# ---------------------------------------------------------------- 刷新

func _refresh() -> void:
	var both_ready: bool = _get_pick(1) != &"" and _get_pick(2) != &""
	var skills_ok := _skills_ok()

	if GameState.networked:
		if not NetworkManager.is_online():
			_status_label.text = "连接已断开"
		else:
			var my := _get_pick(_my_side())
			var remote := _get_pick(2 if _my_side() == 1 else 1)
			_status_label.text = "我的选择：%s　|　对方：%s" % [
				_pick_text(my, _my_side()), _pick_text(remote, 2 if _my_side() == 1 else 1)
			]
			_status_label.add_theme_color_override("font_color", UIStyle.GOLD)
	elif both_ready:
		if not skills_ok:
			_status_label.text = "交叉工程还没选技能，点下方方形区域去选技能"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		else:
			var d1 := CharacterDB.get_data(_get_pick(1))
			var d2 := CharacterDB.get_data(_get_pick(2))
			_status_label.text = "P1：%s　VS　P2：%s　　双方就绪！" % [d1.display_name, d2.display_name]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		_status_label.text = "轮到 P%d 选择专业" % GameState.select_turn
		_status_label.add_theme_color_override("font_color", UIStyle.GOLD)

	_start_button.visible = both_ready if not GameState.networked \
		else (both_ready and NetworkManager.is_server())
	_start_button.disabled = not skills_ok


func _pick_text(id: StringName, side: int) -> String:
	if id == &"":
		return "尚未选择"
	var data := CharacterDB.get_data(id)
	if id == INTERDISCIPLINARY and not GameState.extra_skills_ready(side):
		return "交叉工程（还没选技能）"
	return data.display_name


# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	# 全屏纯黑（父控件自身绘制在子控件之下，所以背景必须画在这里）
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color.BLACK, true)

	# 真人照片：最先出现，缓缓升起，背后发光（入场结束后光芒淡出）
	if _portrait != null and _portrait_alpha > 0.0:
		var rise := _portrait_rise
		var y_off := (1.0 - rise) * 150.0
		var glow_a := _glow_alpha * _portrait_alpha
		if glow_a > 0.01:
			var glow_c := Color(1.0, 0.9, 0.6, (0.16 + 0.04 * sin(_time * 2.0)) * glow_a)
			for i in 4:
				draw_circle(Vector2(640.0, 300.0), 120.0 + i * 60.0, glow_c)
			# 光芒射线
			for i in 8:
				var a := deg_to_rad(-90.0 + i * 45.0 + sin(_time * 1.3) * 8.0)
				var dir := Vector2(sin(a), -cos(a))
				draw_line(Vector2(640.0, 300.0) + dir * 140.0,
					Vector2(640.0, 300.0) + dir * (420.0 + 30.0 * sin(_time * 1.7 + i)),
					Color(1.0, 0.9, 0.6, 0.10 * glow_a), 4.0, true)
		draw_texture_rect(_portrait, Rect2(0.0, y_off, 1280.0, 720.0), false,
			Color(1, 1, 1, _portrait_alpha))
		if _portrait_mix > 0.0 and _portrait_alt_tex != null:
			draw_texture_rect(_portrait_alt_tex, Rect2(0.0, y_off, 1280.0, 720.0), false,
				Color(1, 1, 1, _portrait_alpha * _portrait_mix))

	_draw_light()

	for beam in BEAMS:
		var id: StringName = beam["id"]
		var progress: float = _beam_progress[id]
		if progress <= 0.0:
			continue
		var lit := _hover_id == id or _get_pick(1) == id or _get_pick(2) == id
		var hover_k: float = _hover_scale[id]
		_draw_beam(beam, progress, lit, hover_k)

	# 真人照片：三角贴合土木/海洋光束之间的空隙
	if _portrait != null and _portrait_alpha > 0.0:
		# 整屏贴图（梯形已烘焙在贴图内，边缘与两束内边线 ±10° 精确对齐）
		draw_texture_rect(_portrait, Rect2(0.0, 0.0, 1280.0, 720.0), false,
			Color(1, 1, 1, _portrait_alpha))

	for beam in BEAMS:
		var id: StringName = beam["id"]
		var alpha: float = _emblem_alpha[id]
		if alpha <= 0.0:
			continue
		var mid: float = deg_to_rad((beam["deg_min"] + beam["deg_max"]) / 2.0)
		var pos := LIGHT_POS + Vector2(sin(mid), -cos(mid)) * EMBLEM_RADIUS
		var scale: float = _emblem_scale[id] * (1.3 if _hover_id == id else 1.0)
		var tex: Texture2D = _beam_textures[id]
		var size := EMBLEM_SIZE * scale
		draw_texture_rect(tex, Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size)),
			false, Color(1, 1, 1, alpha))

	# 悬停光束：显示专业名称 + 三个技能名称
	if _hover_id != &"" and _hover_id != INTERDISCIPLINARY:
		var data := CharacterDB.get_data(_hover_id)
		var mid: float = deg_to_rad((0.0))
		for beam in BEAMS:
			if beam["id"] == _hover_id:
				mid = deg_to_rad((beam["deg_min"] + beam["deg_max"]) / 2.0)
		var pos := LIGHT_POS + Vector2(sin(mid), -cos(mid)) * EMBLEM_RADIUS
		var hover_scale: float = _emblem_scale[_hover_id] * 1.3
		# 文字画在图案上方（下方会压住相邻光束的图案）
		var base_y: float = pos.y - EMBLEM_SIZE * hover_scale * 0.5 - 34.0
		var font := ThemeDB.fallback_font
		var cx := pos.x - 130.0
		# 专业名（最上）+ 三个技能名（其下）
		draw_string_outline(font, Vector2(cx, base_y), data.display_name,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 26, 6, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(cx, base_y), data.display_name,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 26, UIStyle.GOLD)
		var skill_text := "　".join(data.skill_names) if data.skill_names.size() > 0 else ""
		draw_string_outline(font, Vector2(cx, base_y + 30.0), skill_text,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16, 5, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(cx, base_y + 30.0), skill_text,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16, Color(0.92, 0.92, 1.0, 0.95))

	# 交叉工程方形入口（无图标，方框 + 文字）
	var inter_alpha: float = _emblem_alpha[INTERDISCIPLINARY]
	if inter_alpha > 0.0:
		var rect := _inter_rect().grow(-6.0)
		var lit := _hover_id == INTERDISCIPLINARY
		var border := Color(0.9, 0.75, 1.0, 1.0 * inter_alpha) if lit \
				else Color(0.6, 0.55, 0.8, 0.9 * inter_alpha)
		var fill := Color(0.55, 0.4, 0.85, 0.35 * inter_alpha) if lit \
				else Color(0.35, 0.3, 0.55, 0.22 * inter_alpha)
		draw_rect(rect, fill, true)
		draw_rect(rect, border, false, 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, rect.position + Vector2(0.0, rect.size.y * 0.5 - 6.0),
			"交叉工程", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20,
			Color(0.95, 0.9, 1.0, 1.0 * inter_alpha))
		draw_string(font, rect.position + Vector2(0.0, rect.size.y * 0.5 + 16.0),
			"（需选技能）", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13,
			Color(0.8, 0.75, 0.95, 0.85 * inter_alpha))


func _draw_light() -> void:
	var glow := Color(1.0, 0.85, 0.45)
	for i in 5:
		var r := 18.0 + i * 16.0
		draw_circle(LIGHT_POS, r, Color(glow.r, glow.g, glow.b, 0.10))
	draw_circle(LIGHT_POS, 16.0, Color(1.0, 1.0, 0.85, 0.9))
	draw_circle(LIGHT_POS, 8.0, Color(1.0, 1.0, 1.0, 1.0))
	draw_line(LIGHT_POS + Vector2(-260.0, 0.0), LIGHT_POS + Vector2(260.0, 0.0),
		Color(glow.r, glow.g, glow.b, 0.35), 5.0, true)
	draw_line(LIGHT_POS + Vector2(-130.0, 0.0), LIGHT_POS + Vector2(130.0, 0.0),
		Color(1.0, 1.0, 0.9, 0.5), 3.0, true)


func _draw_beam(beam: Dictionary, progress: float, lit: bool, hover_k: float) -> void:
	var id: StringName = beam["id"]
	var color: Color = CharacterDB.get_data(id).color
	var reach := BEAM_REACH * progress * hover_k
	var spread := 1.0 + (0.08 if lit else 0.0)   # 悬停时光束整体变宽
	var base_alpha := (0.55 if lit else 0.38) * progress

	# 光楔：顶点色（光源亮 → 远端渐隐）
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.append(LIGHT_POS)
	colors.append(Color(color.r, color.g, color.b, base_alpha))
	var steps := 10
	var inner: float = beam["deg_min"] + 2.0
	var outer: float = beam["deg_max"] - 2.0
	for i in steps + 1:
		var t := float(i) / steps
		var a := deg_to_rad(lerpf(inner, outer, t) * spread)
		points.append(LIGHT_POS + Vector2(sin(a), -cos(a)) * reach)
		colors.append(Color(color.r, color.g, color.b, base_alpha * 0.18))
	draw_polygon(points, colors)

	# 流动光纹
	var inner_r: float = beam["deg_min"] + 4.0
	var outer_r: float = beam["deg_max"] - 4.0
	var width := (outer_r - inner_r) / 4.0
	for i in 4:
		var a := deg_to_rad(inner_r + width * (i + 0.5))
		var dir := Vector2(sin(a), -cos(a))
		var phase := fmod(_time * FLOW_SPEED + float(i) * 0.27 + a * 0.05, 1.0)
		var r0 := 70.0 + phase * (reach - 140.0)
		var c := Color(1.0, 1.0, 1.0, 0.35 * (1.0 - phase * 0.6) * progress)
		draw_line(LIGHT_POS + dir * r0, LIGHT_POS + dir * (r0 + reach * 0.12), c, 3.0, true)


# ---------------------------------------------------------------- 按钮

func _on_start_pressed() -> void:
	if _get_pick(1) == &"" or _get_pick(2) == &"":
		return
	if not _skills_ok():
		return
	AudioManager.play("ui_confirm")
	if GameState.networked:
		# 联机：广播给两端（含房主本地），由 match_started 信号统一进入
		SelectSync.send_start(GameState.p1_pick, GameState.p2_pick)
	else:
		GameState.p1_character = GameState.p1_pick
		GameState.p2_character = GameState.p2_pick
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_reset_pressed() -> void:
	AudioManager.play("ui_back")
	GameState.p1_pick = &""
	GameState.p2_pick = &""
	GameState.p1_extra_skills = []
	GameState.p2_extra_skills = []
	GameState.select_turn = 1
	_refresh()


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	if GameState.networked:
		if NetworkManager.is_online():
			NetworkManager.disconnect_peer()
	GameState.networked = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
