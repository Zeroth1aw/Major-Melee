extends Control
## 交叉工程选技能界面：J / K / L 三个槽位，各从其他 6 个专业的对应技能中选一个。
## 选满 3 个后「确认」返回选专业界面。
##
## 谁在选由 GameState.skill_pick_player 决定（1 = P1/房主，2 = P2/房客）；
## 结果写入 GameState.p{N}_extra_skills。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

var _columns: Dictionary = {}   # slot -> {key: Button}
var _picked: Dictionary = {0: &"", 1: &"", 2: &""}
var _status_label: Label
var _confirm_button: Button


func _ready() -> void:
	theme = UIStyle.theme()
	# 之前选过的话预填，方便反悔重选
	var existing := GameState.get_extra_skills(GameState.skill_pick_player)
	if existing.size() == 3:
		for slot in 3:
			_picked[slot] = existing[slot]
	_build()
	_refresh()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	UIStyle.full_rect(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# --- 顶部：返回 + 标题 ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	var back := Button.new()
	back.text = "← 不选了，返回选专业"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(190.0, 40.0)
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back)
	top.add_child(back)

	var player := GameState.skill_pick_player
	var title := Label.new()
	title.text = "交叉工程 · P%d 选择三个技能" % player
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(190.0, 0.0)
	top.add_child(balance)

	var hint := Label.new()
	hint.text = "每个槽位各选一个：J / K / L 的技能都来自其他专业的原版技能，效果完全相同"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	root.add_child(hint)

	# --- 三列技能 ---
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)

	var slot_names := ["J 槽位", "K 槽位", "L 槽位"]
	for slot in 3:
		row.add_child(_make_slot_panel(slot, slot_names[slot]))

	# --- 底部：状态 + 确认 ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	root.add_child(footer)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)

	_confirm_button = Button.new()
	_confirm_button.text = "确认技能 ✓"
	_confirm_button.focus_mode = Control.FOCUS_NONE
	_confirm_button.custom_minimum_size = Vector2(200.0, 50.0)
	_confirm_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_confirm_button.pressed.connect(_on_confirm_pressed)
	UIStyle.style_action_button(_confirm_button, UIStyle.GOLD, 20, 50.0)
	footer.add_child(_confirm_button)


func _make_slot_panel(slot: int, slot_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var header := Label.new()
	header.text = slot_name
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 22)
	header.add_theme_color_override("font_color", Color(0.4, 0.9, 0.85))
	column.add_child(header)

	_columns[slot] = {}
	for entry in SkillCatalog.get_by_slot(slot):
		var card := Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 46.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_card_pressed.bind(slot, entry["key"]))
		column.add_child(card)
		_columns[slot][entry["key"]] = card
		UIStyle.style_character_card(card, entry["char_color"], false, 15)

	return panel


func _on_card_pressed(slot: int, key: StringName) -> void:
	AudioManager.play("ui_click")
	# 每列单选：再点已选中的可取消
	_picked[slot] = &"" if _picked[slot] == key else key
	_refresh()


func _refresh() -> void:
	for slot in 3:
		for entry_key in _columns[slot]:
			var card: Button = _columns[slot][entry_key]
			var selected: bool = _picked[slot] == entry_key
			var entry := SkillCatalog.get_entry(entry_key)
			var meta_text := "充能制 · 命中充能" if slot == 2 else "冷却 %.0fs" % float(entry["cooldown"])
			card.text = ("▶ " if selected else "　") + "%s\n　　%s · %s" % [
				entry["name"], entry["char_name"], meta_text
			]
			UIStyle.style_character_card(card, entry["char_color"], selected, 15)

	var picked_count := 0
	for slot in 3:
		if _picked[slot] != &"":
			picked_count += 1
	if picked_count < 3:
		var missing := PackedStringArray()
		for slot in 3:
			if _picked[slot] == &"":
				missing.append(["J", "K", "L"][slot])
		_status_label.text = "还没有选：%s 槽位" % "、".join(missing)
		_status_label.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	else:
		_status_label.text = "三个槽位都选好了，点击「确认技能」"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	_confirm_button.disabled = picked_count < 3


func _on_confirm_pressed() -> void:
	if _picked[0] == &"" or _picked[1] == &"" or _picked[2] == &"":
		return
	AudioManager.play("ui_confirm")
	var skills: Array[StringName] = [_picked[0], _picked[1], _picked[2]]
	if NetworkManager.is_online():
		MatchSession.choose(SkillCatalog.INTERDISCIPLINARY_ID, skills)
	else:
		GameState.set_pick(GameState.skill_pick_player, SkillCatalog.INTERDISCIPLINARY_ID, skills)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
