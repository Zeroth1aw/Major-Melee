extends Control
## Skill guide with character, controls, and rules tabs.

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const TutorialData = preload("res://scripts/ui/tutorial_data.gd")

enum Tab { SKILLS, BASIC, RULES }

const TAB_NAMES := ["角色技能", "基础操作", "特殊规则"]

var _tab := Tab.SKILLS
var _current_id := "civil"
var _tab_buttons: Array[Button] = []
var _skills_page: Control
var _basic_page: Control
var _rules_page: Control
var _char_buttons := {}   # id -> Button
var _detail_box: VBoxContainer


func _ready() -> void:
	theme = UIStyle.theme()
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	# Navigation header and tabs.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_left = 16.0
	top.offset_right = -16.0
	top.offset_top = 10.0
	top.offset_bottom = 60.0
	add_child(top)

	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(140.0, 40.0)
	back.pressed.connect(_on_back)
	UIStyle.style_ghost_button(back)
	top.add_child(back)

	var title := Label.new()
	title.text = "技能图鉴"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var balance := Control.new()
	balance.custom_minimum_size = Vector2(140.0, 0.0)
	top.add_child(balance)

	for i in TAB_NAMES.size():
		var tab := Button.new()
		tab.text = TAB_NAMES[i]
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(120.0, 40.0)
		tab.pressed.connect(_switch_tab.bind(i))
		UIStyle.style_ghost_button(tab)
		top.add_child(tab)
		_tab_buttons.append(tab)

	# Pages share the same display area.
	var body := Control.new()
	body.anchor_left = 0.0
	body.anchor_right = 1.0
	body.anchor_top = 0.0
	body.anchor_bottom = 1.0
	body.offset_top = 70.0
	body.offset_left = 16.0
	body.offset_right = -16.0
	body.offset_bottom = -16.0
	add_child(body)

	_skills_page = _build_skills_page()
	body.add_child(_skills_page)
	UIStyle.full_rect(_skills_page)
	_basic_page = _build_text_page("基础操作", TutorialData.BASIC_LINES)
	body.add_child(_basic_page)
	UIStyle.full_rect(_basic_page)
	_rules_page = _build_rules_page()
	body.add_child(_rules_page)
	UIStyle.full_rect(_rules_page)

	_switch_tab(Tab.SKILLS)


func _build_skills_page() -> Control:
	var page := Control.new()
	# Character list.
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(240.0, 0.0)
	list_panel.anchor_right = 0.0
	list_panel.anchor_bottom = 1.0
	list_panel.offset_right = 240.0
	list_panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))
	page.add_child(list_panel)

	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list)

	for entry: Dictionary in TutorialData.characters():
		var button := Button.new()
		button.text = String(entry["label"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.pressed.connect(_select_character.bind(String(entry["id"])))
		UIStyle.style_character_card(button, entry["color"], false, 16)
		list.add_child(button)
		_char_buttons[String(entry["id"])] = button

	# Character details.
	var detail_panel := PanelContainer.new()
	detail_panel.anchor_left = 1.0
	detail_panel.anchor_right = 1.0
	detail_panel.anchor_bottom = 1.0
	detail_panel.offset_left = -1080.0
	detail_panel.offset_right = -12.0
	detail_panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))
	page.add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(detail_scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 12)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(_detail_box)

	_select_character(_current_id)
	return page


func _build_text_page(title_text: String, lines: Array) -> Control:
	var panel := PanelContainer.new()
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 12.0
	panel.offset_right = -12.0
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	box.add_child(title)
	for line: String in lines:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 18)
		box.add_child(label)
	return panel


func _build_rules_page() -> Control:
	var panel := PanelContainer.new()
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 12.0
	panel.offset_right = -12.0
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		UIStyle.PANEL_BG, Color(0.31, 0.82, 0.77, 0.35), 14, 2, 14.0
	))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	for rule: Dictionary in TutorialData.RULES:
		var title := Label.new()
		title.text = "◆ " + String(rule["title"])
		title.add_theme_font_size_override("font_size", 21)
		title.add_theme_color_override("font_color", UIStyle.GOLD)
		box.add_child(title)
		var text := Label.new()
		text.text = String(rule["text"])
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override("font_size", 17)
		box.add_child(text)
	return panel


func _select_character(id: String) -> void:
	_current_id = id
	for char_id: String in _char_buttons:
		var button: Button = _char_buttons[char_id]
		var entry := TutorialData.find_character(char_id)
		UIStyle.style_character_card(button, entry.get("color", Color.WHITE), char_id == id, 16)
	for child in _detail_box.get_children():
		child.queue_free()

	var entry := TutorialData.find_character(id)
	if entry.is_empty():
		return

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	_detail_box.add_child(header)
	var emblem := TextureRect.new()
	var texture: Texture2D = load("res://assets/ui/select/emblem_%s.png" % id)
	if texture != null:
		emblem.texture = texture
		emblem.custom_minimum_size = Vector2(64.0, 64.0)
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		header.add_child(emblem)
	var name_label := Label.new()
	name_label.text = "%s　·　武器：%s　·　生命 %d" % [entry["label"], entry["weapon"], entry["hp"]]
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", UIStyle.GOLD)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(name_label)

	var slot_names := ["J 技能", "K 技能", "L 技能"]
	for i in 3:
		var skill: Dictionary = entry["skills"][i]
		var card := PanelContainer.new()
		var color: Color = entry["color"]
		card.add_theme_stylebox_override("panel", UIStyle.panel_style(
			Color(color.r, color.g, color.b, 0.10), Color(color.r, color.g, color.b, 0.55), 10, 1, 10.0
		))
		_detail_box.add_child(card)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		box.add_child(head)
		var slot_label := Label.new()
		slot_label.text = "[%s] %s" % [slot_names[i], skill["name"]]
		slot_label.add_theme_font_size_override("font_size", 19)
		slot_label.add_theme_color_override("font_color", UIStyle.GOLD)
		head.add_child(slot_label)
		var tag := Label.new()
		tag.text = String(skill["tag"])
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_color_override("font_color", Color(0.4, 0.9, 0.85))
		head.add_child(tag)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(spacer)
		var cost := Label.new()
		cost.text = String(skill["cost"])
		cost.add_theme_font_size_override("font_size", 15)
		cost.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		head.add_child(cost)
		var desc := Label.new()
		desc.text = String(skill["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 16)
		box.add_child(desc)


func _switch_tab(tab: int) -> void:
	_tab = tab as Tab
	_skills_page.visible = _tab == Tab.SKILLS
	_basic_page.visible = _tab == Tab.BASIC
	_rules_page.visible = _tab == Tab.RULES
	for i in _tab_buttons.size():
		_tab_buttons[i].modulate = Color(1, 1, 1, 1.0 if i == _tab else 0.45)


func _on_back() -> void:
	AudioManager.play("ui_back")
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back()
