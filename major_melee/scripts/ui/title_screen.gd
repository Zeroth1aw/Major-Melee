extends Control
## 主界面 1：纯黑占位背景 + 「开始游戏」，右下角「退出游戏」。
##
## 整个界面用代码搭建，方便快速调整；场景文件只是挂了本脚本的空 Control。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")


func _ready() -> void:
	if NetworkManager.dedicated:
		return
	theme = UIStyle.theme()
	GameState.reset()
	_build()
	if not MatchSession.notice.is_empty():
		var message := AcceptDialog.new()
		message.dialog_text = MatchSession.notice
		MatchSession.notice = ""
		add_child(message)
		message.popup_centered()


func _build() -> void:
	# 纯黑占位背景（后续换正式素材）
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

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

	# 右下角：音量滑条 + 退出
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 8)
	volume_row.anchor_left = 1.0
	volume_row.anchor_right = 1.0
	volume_row.anchor_top = 1.0
	volume_row.anchor_bottom = 1.0
	volume_row.offset_left = -300.0
	volume_row.offset_top = -100.0
	volume_row.offset_right = -20.0
	volume_row.offset_bottom = -64.0
	add_child(volume_row)

	var volume_label := Label.new()
	volume_label.text = "音量"
	volume_label.add_theme_font_size_override("font_size", 15)
	volume_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	volume_row.add_child(volume_label)

	var volume_slider := HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = AudioManager.get_master_volume()
	volume_slider.custom_minimum_size = Vector2(140.0, 24.0)
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_slider.focus_mode = Control.FOCUS_NONE
	volume_slider.value_changed.connect(func(v: float) -> void: AudioManager.set_master_volume(v))
	volume_row.add_child(volume_slider)

	# 右下角退出
	var exit_button := Button.new()
	exit_button.text = "退出游戏"
	exit_button.focus_mode = Control.FOCUS_NONE
	exit_button.custom_minimum_size = Vector2(160.0, 40.0)
	exit_button.anchor_left = 1.0
	exit_button.anchor_right = 1.0
	exit_button.anchor_top = 1.0
	exit_button.anchor_bottom = 1.0
	exit_button.offset_left = -180.0
	exit_button.offset_top = -60.0
	exit_button.offset_right = -20.0
	exit_button.offset_bottom = -20.0
	exit_button.pressed.connect(_on_exit_pressed)
	UIStyle.style_ghost_button(exit_button, 16)
	add_child(exit_button)


func _on_start_pressed() -> void:
	AudioManager.play("ui_confirm")
	get_tree().change_scene_to_file("res://scenes/mode_select.tscn")


func _on_exit_pressed() -> void:
	AudioManager.play("ui_click")
	get_tree().quit()
