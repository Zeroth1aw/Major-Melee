extends Control
## 选专业界面：黑色背景 + 六道光束 + 交叉工程下方入口。
## 点击光束选择专业；悬停光束增亮、图案放大；选中后光束定住高亮。
##
## 同屏模式：轮流选择（P1 先选 → P2 后选 → 出现开始对战）。
## 局域网模式：各自点击光束选择并同步；交叉工程点击后进入选技能界面。
##
## 选择持久化在 GameState.p1_pick / p2_pick（联机按房主=p1、房客=p2），
## 从选技能界面返回后能恢复；进入战斗时才转正到 p1/p2_character。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")
const INTERDISCIPLINARY := &"interdisciplinary"

# --- 底图几何（单位：1280x720 设计坐标，光源/扇区角度从底图实测） ---
const LIGHT_POS := Vector2(644.0, 659.0)   # 底图光源位置（目测校正后实测）
const BEAM_REACH := 2000.0                 # 光束判定延伸长度（远超屏幕即可）

# 六道光束：key / 角度扇区（度，0=正上，负=左；按中心线追踪实测）/ 主题色
const BEAMS := [
	{"id": &"software", "deg_min": -87.0, "deg_max": -48.0, "color": Color(0.25, 0.9, 1.0)},
	{"id": &"electronic", "deg_min": -50.0, "deg_max": -25.0, "color": Color(0.72, 0.35, 1.0)},
	{"id": &"hydro", "deg_min": -25.0, "deg_max": -1.0, "color": Color(0.25, 0.55, 1.0)},
	{"id": &"civil", "deg_min": 0.0, "deg_max": 25.0, "color": Color(1.0, 0.82, 0.25)},
	{"id": &"management", "deg_min": 25.0, "deg_max": 49.0, "color": Color(0.92, 0.95, 1.0)},
	{"id": &"traffic", "deg_min": 48.0, "deg_max": 87.0, "color": Color(1.0, 0.3, 0.3)},
]

const STAGE_SCALE := 0.62      # 光束构图整体缩放（占上半屏）
const STAGE_POS := Vector2((1280.0 - 1280.0 * STAGE_SCALE) / 2.0, 0.0)
const EMBLEM_RADIUS := 470.0   # 图案距光源的距离（更靠外，处在光束内部）
const EMBLEM_SIZE := 112.0     # 图案显示尺寸（小一些）
const INTER_POS := Vector2(640.0, 520.0)  # 交叉工程入口（下半屏中央，舞台外屏幕坐标）
const INTER_SIZE := 110.0

var _beam_layers: Dictionary = {}     # char_id -> TextureRect（从底图抠出的光束图层）
var _emblems: Dictionary = {}         # char_id -> TextureRect
var _name_labels: Dictionary = {}     # char_id -> Label（悬停显示专业名）
var _hover_id := &""                  # 当前悬停的专业
var _intro_playing := true             # 入场动画播放中（屏蔽常规视觉刷新）
var _status_label: Label
var _start_button: Button
var _reset_button: Button
var _inter_rect := Rect2()            # 交叉工程点击区域（界面坐标）
var _top_bar: HBoxContainer = null
var _footer_bar: HBoxContainer = null


func _ready() -> void:
	theme = UIStyle.theme()
	_build()
	_play_entrance()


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


# ---------------------------------------------------------------- 界面构建

func _build() -> void:
	# 舞台：光束构图整体缩小到上半屏（舞台内仍是 1280x720 设计坐标）
	var stage := Control.new()
	stage.position = STAGE_POS
	stage.scale = Vector2.ONE * STAGE_SCALE
	stage.size = Vector2(1280.0, 720.0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/select/select_bg.png")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size = Vector2(1280.0, 720.0)
	stage.add_child(bg)

	# 光束图层（从底图抠出的单束透明贴图，整屏对齐；pivot 在光源 = 位似变换中心）
	for beam in BEAMS:
		var id: StringName = beam["id"]
		var layer := TextureRect.new()
		layer.texture = load("res://assets/ui/select/beam_%s.png" % id)
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.size = Vector2(1280, 720)
		layer.pivot_offset = LIGHT_POS
		stage.add_child(layer)
		_beam_layers[id] = layer
		# 入场前隐藏：光束缩在光源处、全透明
		layer.scale = Vector2.ONE * 0.05
		layer.modulate.a = 0.0

	# 图案（视觉层，输入由全屏 overlay 统一处理）
	for beam in BEAMS:
		var id: StringName = beam["id"]
		var mid: float = deg_to_rad((beam["deg_min"] + beam["deg_max"]) / 2.0)
		var pos := LIGHT_POS + Vector2(sin(mid), -cos(mid)) * EMBLEM_RADIUS
		_emblems[id] = _make_emblem(id, pos, EMBLEM_SIZE, stage)
	_emblems[INTERDISCIPLINARY] = _make_emblem(INTERDISCIPLINARY, INTER_POS, INTER_SIZE)
	for id in _emblems:
		var emblem: TextureRect = _emblems[id]
		emblem.modulate.a = 0.0
		emblem.scale = Vector2.ONE * 0.3
	for beam in BEAMS:
		_name_labels[beam["id"]] = _make_name_label(
			beam["id"], _emblems[beam["id"]].position + Vector2(EMBLEM_SIZE / 2.0, EMBLEM_SIZE * 0.62), stage)
	_name_labels[INTERDISCIPLINARY] = _make_name_label(
		INTERDISCIPLINARY, INTER_POS + Vector2(0.0, INTER_SIZE * 0.72))

	# 交叉工程点击区域
	_inter_rect = Rect2(INTER_POS - Vector2(INTER_SIZE, INTER_SIZE) * 0.6,
		Vector2(INTER_SIZE, INTER_SIZE) * 1.2)

	# 全屏输入层：悬停/点击判定（先于按钮添加，让按钮的输入优先）
	var overlay := Control.new()
	overlay.name = "Overlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(_on_overlay_input)
	add_child(overlay)
	UIStyle.full_rect(overlay)

	# 顶部状态栏
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.z_index = 5
	top.modulate.a = 0.0
	_top_bar = top
	add_child(top)
	UIStyle.full_rect(top)
	# 顶栏被 full_rect 拉成全屏大小说明：容器默认拦截鼠标，必须放行，
	# 否则光束点击全部被它吞掉（按钮是子控件不受影响）
	top.mouse_filter = Control.MOUSE_FILTER_PASS

	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(140.0, 40.0)
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back)
	top.add_child(back)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 27)
	_status_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_status_label.add_theme_constant_override("outline_size", 6)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_status_label)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(140.0, 0.0)
	top.add_child(balance)

	# 底部：重选 + 开始
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.anchor_left = 0.0
	footer.anchor_right = 1.0
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_top = -76.0
	footer.offset_bottom = -20.0
	footer.offset_right = -20.0
	footer.z_index = 5
	footer.modulate.a = 0.0
	_footer_bar = footer
	add_child(footer)
	footer.mouse_filter = Control.MOUSE_FILTER_PASS

	_reset_button = Button.new()
	_reset_button.text = "重新选择"
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.custom_minimum_size = Vector2(150.0, 46.0)
	_reset_button.pressed.connect(_on_reset_pressed)
	UIStyle.style_ghost_button(_reset_button)
	footer.add_child(_reset_button)

	_start_button = Button.new()
	_start_button.text = "开始对战 ▶"
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.custom_minimum_size = Vector2(220.0, 50.0)
	_start_button.visible = false
	_start_button.pressed.connect(_on_start_pressed)
	UIStyle.style_action_button(_start_button, UIStyle.GOLD, 20, 50.0)
	footer.add_child(_start_button)




func _make_emblem(id: StringName, pos: Vector2, size: float, parent: Node = null) -> TextureRect:
	var tex := TextureRect.new()
	tex.texture = load("res://assets/ui/select/emblem_%s.png" % id)
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.custom_minimum_size = Vector2(size, size)
	tex.size = Vector2(size, size)
	tex.position = pos - Vector2(size, size) * 0.5
	tex.pivot_offset = Vector2(size, size) * 0.5
	tex.scale = Vector2.ONE
	if parent != null:
		parent.add_child(tex)
	else:
		add_child(tex)
	return tex


func _make_name_label(id: StringName, pos: Vector2, parent: Node = null) -> Label:
	var label := Label.new()
	var text := "交叉工程"
	if id != INTERDISCIPLINARY:
		text = CharacterDB.get_data(id).display_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", UIStyle.GOLD)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(200.0, 26.0)
	label.position = pos - Vector2(100.0, 13.0)
	label.visible = false
	label.z_index = 4
	if parent != null:
		parent.add_child(label)
	else:
		add_child(label)
	return label


# ---------------------------------------------------------------- 输入判定

func _angle_deg_at(pos: Vector2) -> float:
	var d := pos - LIGHT_POS
	if d.y >= -1.0:
		return 999.0  # 光源下方不算光束
	return rad_to_deg(atan2(d.x, -d.y))


func _beam_at(pos: Vector2) -> StringName:
	var deg := _angle_deg_at(pos)
	for beam in BEAMS:
		if beam["deg_min"] <= deg and deg <= beam["deg_max"]:
			return beam["id"]
	return &""


var _debug_overlay_events := 0   # [临时诊断]

func _on_overlay_input(event: InputEvent) -> void:
	_debug_overlay_events += 1
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	var pos := mouse.position
	var hover := &""
	if _inter_rect.has_point(pos):
		hover = INTERDISCIPLINARY
	else:
		# 屏幕坐标 → 舞台坐标（光束判定都在舞台坐标系里做）
		hover = _beam_at((pos - STAGE_POS) / STAGE_SCALE)
	if hover != _hover_id:
		_hover_id = hover
		if hover != &"":
			AudioManager.play("hover", -6.0)
		_refresh()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hover != &"":
			_on_beam_clicked(hover)


func _on_beam_clicked(id: StringName) -> void:
	AudioManager.play("ui_click")
	if GameState.networked:
		var previous := _get_pick(_my_side())
		_set_pick(_my_side(), id)
		if previous != id:
			GameState.set_extra_skills(_my_side(), [] as Array[StringName])
		if id == INTERDISCIPLINARY:
			GameState.skill_pick_player = _my_side()
			get_tree().change_scene_to_file("res://scenes/skill_select.tscn")
			return
		_sync_my_side()
		_refresh()
		return

	# 同屏模式：轮到谁点谁的专业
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


@rpc("any_peer", "call_remote", "reliable")
func _net_side_sync(char_id: String, skills: PackedStringArray) -> void:
	var remote_side := 2 if NetworkManager.is_server() else 1
	_set_pick(remote_side, StringName(char_id))
	var arr: Array[StringName] = []
	for s in skills:
		arr.append(StringName(s))
	GameState.set_extra_skills(remote_side, arr)
	_refresh()


# ---------------------------------------------------------------- 刷新与动画

func _refresh() -> void:
	var both_ready: bool = _get_pick(1) != &"" and _get_pick(2) != &""
	var skills_ok := _skills_ok()

	# 状态文本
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
			_status_label.text = "交叉工程还没选技能，点它的图案去选技能"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		else:
			var d1 := CharacterDB.get_data(_get_pick(1))
			var d2 := CharacterDB.get_data(_get_pick(2))
			_status_label.text = "P1：%s　VS　P2：%s　　双方就绪！" % [d1.display_name, d2.display_name]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		_status_label.text = "轮到 P%d 选择专业（点击对应光束）" % GameState.select_turn
		_status_label.add_theme_color_override("font_color", UIStyle.GOLD)

	_start_button.visible = both_ready if not GameState.networked \
		else (both_ready and NetworkManager.is_server())
	_start_button.disabled = not skills_ok

	# 光束/图案视觉：悬停或已选中的高亮
	for beam in BEAMS:
		var id: StringName = beam["id"]
		var lit: bool = _hover_id == id or _get_pick(1) == id or _get_pick(2) == id
		_apply_beam_visual(id, lit)
	_apply_beam_visual(INTERDISCIPLINARY, _hover_id == INTERDISCIPLINARY)


func _pick_text(id: StringName, side: int) -> String:
	if id == &"":
		return "尚未选择"
	var data := CharacterDB.get_data(id)
	if id == INTERDISCIPLINARY and not GameState.extra_skills_ready(side):
		return "交叉工程（还没选技能）"
	return data.display_name


## 光束增亮/位似放大 + 图案放大 + 名称显示（带渐变动画）
func _apply_beam_visual(id: StringName, lit: bool) -> void:
	if _intro_playing:
		return
	var layer: TextureRect = _beam_layers.get(id)
	if layer != null:
		var bright := 1.45 if lit else 1.0
		create_tween().tween_property(layer, "modulate", Color(bright, bright, bright, 1.0), 0.12)
		var beam_scale := 1.06 if lit else 1.0
		create_tween().tween_property(layer, "scale", Vector2.ONE * beam_scale, 0.12)
	var emblem: TextureRect = _emblems.get(id)
	if emblem != null:
		var target_scale := 1.3 if lit else 1.0
		create_tween().tween_property(emblem, "scale", Vector2.ONE * target_scale, 0.12)
	var label: Label = _name_labels.get(id)
	if label != null:
		label.visible = lit


## 入场动画：从全黑开始，光束按从左到右的顺序从光源射出，随后图标弹出。
func _play_entrance() -> void:
	_intro_playing = true
	var interval := 0.3
	for i in BEAMS.size():
		var beam: Dictionary = BEAMS[i]
		var id: StringName = beam["id"]
		var delay := i * interval

		# 光束图层从光源位似射出（缩放围绕 pivot=光源）
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: AudioManager.play("swing", -10.0))
		tw.tween_property(_beam_layers[id], "scale", Vector2.ONE, 0.3) 			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_beam_layers[id], "modulate:a", 1.0, 0.3)

		# 图标随后弹出
		var tw2 := create_tween()
		tw2.tween_interval(delay + 0.18)
		tw2.tween_callback(func() -> void: AudioManager.play("hover"))
		tw2.tween_property(_emblems[id], "modulate:a", 1.0, 0.18)
		tw2.parallel().tween_property(_emblems[id], "scale", Vector2.ONE, 0.26) 			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 名称标签在各自图标出现后即可用
	for id in _name_labels:
		_name_labels[id].visible = false

	# 交叉工程入口最后出现
	var tw3 := create_tween()
	tw3.tween_interval(BEAMS.size() * interval + 0.1)
	tw3.tween_callback(func() -> void: AudioManager.play("hover"))
	tw3.tween_property(_emblems[INTERDISCIPLINARY], "modulate:a", 1.0, 0.2)
	tw3.parallel().tween_property(_emblems[INTERDISCIPLINARY], "scale", Vector2.ONE, 0.26) 		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 状态栏与按钮最后淡入；黑幕整体淡出露出地面，然后交还给常规视觉刷新
	var tw4 := create_tween()
	tw4.tween_interval(BEAMS.size() * interval + 0.35)
	tw4.tween_callback(func() -> void:
		_intro_playing = false
		for id in _name_labels:
			_name_labels[id].visible = false
		_refresh())

	if _top_bar != null:
		tw4.tween_property(_top_bar, "modulate:a", 1.0, 0.3)
	if _footer_bar != null:
		tw4.parallel().tween_property(_footer_bar, "modulate:a", 1.0, 0.3)


# ---------------------------------------------------------------- 按钮

func _on_start_pressed() -> void:
	if _get_pick(1) == &"" or _get_pick(2) == &"":
		return
	if not _skills_ok():
		return
	AudioManager.play("ui_confirm")
	_enter_match()


## 两端共用：把临时选择转正后进入对战场景。
func _enter_match() -> void:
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
