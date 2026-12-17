extends Control
## Choose a borrowed skill for each of the J, K, and L slots.
## Return to character selection after confirming all three skills.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

signal skills_confirmed(seat: int, skills: PackedStringArray)
signal cancelled

var _seat := 1
var _columns := {}   # slot -> {key: Button}
var _picked := {0: &"", 1: &"", 2: &""}
var _catalog: Array = []          # Skill catalog provided by the lobby.
var _slot_entries := {}           # slot -> Array[entry]
var _status_label: Label
var _confirm_button: Button
var _title_label: Label


func setup(seat: int, existing: PackedStringArray, catalog: Array) -> void:
	_seat = seat
	_catalog = catalog
	_slot_entries.clear()
	for slot in 3:
		var entries: Array = []
		for entry: Dictionary in catalog:
			if int(entry["slot"]) == slot and StringName(entry["char_id"]) != &"interdisciplinary":
				entries.append(entry)
		_slot_entries[slot] = entries
	# Prefill existing selections.
	_picked = {0: &"", 1: &"", 2: &""}
	if existing.size() == 3:
		for slot in 3:
			_picked[slot] = existing[slot]
	if is_inside_tree():
		_build_columns()
		_refresh()


func _ready() -> void:
	theme = UIStyle.theme()
	_build()
	_refresh()


func _build() -> void:
	for child in get_children():
		child.queue_free()
	_columns = {}

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.09, 0.97)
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

	# Header controls.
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

	_title_label = Label.new()
	_title_label.text = "交叉工程 · P%d 选择三个技能" % _seat
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", UIStyle.GOLD)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_label)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(190.0, 0.0)
	top.add_child(balance)

	var hint := Label.new()
	hint.text = "每个槽位各选一个：J / K / L 的技能都来自其他专业的原版技能，效果完全相同"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	root.add_child(hint)

	# Three skill columns.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)

	var slot_names := ["J 槽位", "K 槽位", "L 槽位"]
	for slot in 3:
		row.add_child(_make_slot_panel(slot, slot_names[slot]))

	# Status and confirmation.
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
	for entry: Dictionary in _slot_entries.get(slot, []):
		var card := Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(0.0, 46.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_card_pressed.bind(slot, StringName(entry["key"])))
		column.add_child(card)
		_columns[slot][StringName(entry["key"])] = card
		UIStyle.style_character_card(card, Color(entry["char_color"]), false, 15)

	return panel


func _build_columns() -> void:
	_build()


func _entry(key: StringName) -> Dictionary:
	for entry: Dictionary in _catalog:
		if StringName(entry["key"]) == key:
			return entry
	return {}


func _on_card_pressed(slot: int, key: StringName) -> void:
	AudioManager.play("ui_click")
	# A second click clears the selection for that slot.
	_picked[slot] = &"" if _picked[slot] == key else key
	_refresh()


func _refresh() -> void:
	if _columns.is_empty():
		return
	for slot in 3:
		for entry_key: StringName in _columns[slot]:
			var card: Button = _columns[slot][entry_key]
			var selected: bool = _picked[slot] == entry_key
			var entry := _entry(entry_key)
			var meta_text := "充能制 · 命中充能" if slot == 2 else "冷却 %.0fs" % float(entry.get("cooldown", 0))
			card.text = ("▶ " if selected else "　") + "%s\n　　%s · %s" % [
				entry.get("name", ""), entry.get("char_name", ""), meta_text
			]
			UIStyle.style_character_card(card, Color(entry.get("char_color", Color.WHITE)), selected, 15)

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
	var skills := PackedStringArray([_picked[0], _picked[1], _picked[2]])
	skills_confirmed.emit(_seat, skills)


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
