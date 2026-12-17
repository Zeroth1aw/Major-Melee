extends Control
## Mode selection for same-screen, LAN, and dedicated servers.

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

	column.add_child(_make_mode_button("同屏联机", "一台电脑上两位玩家同时操作", Session.Mode.SAME_SCREEN))
	column.add_child(_make_mode_button("局域网联机", "同一局域网内两台电脑对战", Session.Mode.LAN_HOST))
	column.add_child(_make_mode_button("服务器联机", "连接校园服务器，房间码加入", Session.Mode.CAMPUS))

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


func _make_mode_button(text: String, hint: String, mode: Session.Mode) -> Button:
	var button := Button.new()
	button.text = "%s　·　%s" % [text, hint]
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(420.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_on_mode_pressed.bind(mode))
	UIStyle.style_action_button(button, UIStyle.GOLD, 19, 56.0)
	return button


func _on_mode_pressed(mode: Session.Mode) -> void:
	AudioManager.play("ui_confirm")
	Session.mode = mode
	get_tree().change_scene_to_file("res://scenes/room.tscn")


func _on_back_pressed() -> void:
	AudioManager.play("ui_back")
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_back_pressed()
