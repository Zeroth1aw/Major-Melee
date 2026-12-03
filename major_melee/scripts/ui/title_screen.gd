extends Control
## 开始界面（基础版）：标题 + 「开始游戏」/「退出游戏」。
##
## 整个界面用代码搭建，方便快速调整；场景文件只是挂了本脚本的空 Control。

const UIStyle = preload("res://scripts/ui/ui_style.gd")


func _ready() -> void:
	theme = UIStyle.theme()
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	# 底部一条七色装饰条，对应七个专业
	var stripes := HBoxContainer.new()
	stripes.add_theme_constant_override("separation", 0)
	stripes.anchor_left = 0.0
	stripes.anchor_right = 1.0
	stripes.anchor_top = 1.0
	stripes.anchor_bottom = 1.0
	stripes.offset_top = -10.0
	add_child(stripes)
	for data in CharacterDB.get_all():
		var stripe := ColorRect.new()
		stripe.color = Color(data.color.r, data.color.g, data.color.b, 0.85)
		stripe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripes.add_child(stripe)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	UIStyle.full_rect(center)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)

	var title := Label.new()
	title.text = "专业大乱斗"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "工程学科 · 本地双人对战"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 34.0)
	column.add_child(spacer)

	var start_button := Button.new()
	start_button.text = "开始游戏"
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.custom_minimum_size = Vector2(300.0, 58.0)
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.pressed.connect(_on_start_pressed)
	UIStyle.style_action_button(start_button, UIStyle.GOLD, 24, 58.0)
	column.add_child(start_button)

	var lan_button := Button.new()
	lan_button.text = "局域网对战"
	lan_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lan_button.custom_minimum_size = Vector2(300.0, 44.0)
	lan_button.focus_mode = Control.FOCUS_NONE
	lan_button.pressed.connect(_on_lan_pressed)
	UIStyle.style_ghost_button(lan_button, 18)
	column.add_child(lan_button)

	var exit_button := Button.new()
	exit_button.text = "退出游戏"
	exit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	exit_button.custom_minimum_size = Vector2(300.0, 44.0)
	exit_button.focus_mode = Control.FOCUS_NONE
	exit_button.pressed.connect(_on_exit_pressed)
	UIStyle.style_ghost_button(exit_button, 18)
	column.add_child(exit_button)

	var hint := Label.new()
	hint.text = "七大学科专业 · 同屏对战"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.32))
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -56.0
	hint.offset_bottom = -30.0
	add_child(hint)


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _on_lan_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()
