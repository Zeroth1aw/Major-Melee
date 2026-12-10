extends Control
## 选择联机方式界面：同屏联机 / 局域网联机 / 服务器联机（待开发，置灰）。

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")


func _ready() -> void:
	theme = UIStyle.theme()
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UIStyle.full_rect(bg)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	UIStyle.full_rect(center)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)

	var title := Label.new()
	title.text = "选择联机方式"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	column.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 26.0)
	column.add_child(spacer)

	column.add_child(_make_mode_button("同屏联机", "一台电脑上两位玩家同时操作", _on_local_pressed))
	column.add_child(_make_mode_button("局域网联机", "同一局域网内两台电脑对战", _on_lan_pressed))

	var server_button := _make_mode_button("服务器联机", "暂未开放，敬请期待", Callable(), true)
	column.add_child(server_button)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0.0, 22.0)
	column.add_child(spacer2)

	var back := Button.new()
	back.text = "← 返回标题"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(200.0, 40.0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	UIStyle.style_ghost_button(back)
	column.add_child(back)


func _make_mode_button(text: String, hint: String, pressed: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.disabled = disabled
	if hint.is_empty():
		button.text = text
	else:
		button.text = "%s　·　%s" % [text, hint]
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(420.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if pressed.is_valid():
		button.pressed.connect(pressed)
	if disabled:
		UIStyle.style_ghost_button(button, 18)
		button.modulate = Color(1, 1, 1, 0.45)
	else:
		UIStyle.style_action_button(button, UIStyle.GOLD, 19, 56.0)
	return button


func _on_local_pressed() -> void:
	AudioManager.play("ui_confirm")
	GameState.networked = false
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _on_lan_pressed() -> void:
	AudioManager.play("ui_confirm")
	GameState.networked = true
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
