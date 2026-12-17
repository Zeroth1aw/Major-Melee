extends Control
##

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const TitleRunners = preload("res://scripts/ui/title_runners.gd")

# Theme colors for the seven disciplines.
const PILLAR_COLORS := [
	Color("#d08a3e"), Color("#3fa9f5"), Color("#5ee08a"), Color("#c58af9"),
	Color("#e0c060"), Color("#f05a5a"), Color("#4fd1c5"),
]
const WATER_Y := 560.0

var _ink_tex: Texture2D = preload("res://assets/ui/title/shuimu_ink.png")
var _seal_tex: Texture2D = preload("res://assets/ui/title/shuimu_seal.png")

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _ready() -> void:
	theme = UIStyle.theme()
	_build()


func _build() -> void:
	# Draw runners between the background and the controls.
	var runners := TitleRunners.new()
	add_child(runners)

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

	var tutorial_button := Button.new()
	tutorial_button.text = "技能图鉴"
	tutorial_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tutorial_button.custom_minimum_size = Vector2(200.0, 44.0)
	tutorial_button.focus_mode = Control.FOCUS_NONE
	tutorial_button.pressed.connect(_on_tutorial_pressed)
	UIStyle.style_ghost_button(tutorial_button)
	column.add_child(tutorial_button)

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


# Campus pond background and seven light beams.

func _draw() -> void:
	var w := 1280.0
	var h := 720.0
	# Night sky gradient.
	_draw_gradient(Rect2(0, 0, w, WATER_Y), Color("#070b16"), Color("#0d1526"))
	# Seven beams rise from the water toward the title.
	for i in 7:
		_draw_pillar(i)
	# College calligraphy and seal on the right.
	if _ink_tex != null:
		var iw := 282.0
		var ih := iw * float(_ink_tex.get_height()) / float(_ink_tex.get_width())
		draw_texture_rect(_ink_tex, Rect2(942.0, 52.0, iw, ih), false,
			Color(1, 1, 1, 0.9))
	if _seal_tex != null:
		var sw := 92.0
		var sh := sw * float(_seal_tex.get_height()) / float(_seal_tex.get_width())
		draw_texture_rect(_seal_tex, Rect2(1150.0, 372.0, sw, sh), false,
			Color(1, 1, 1, 0.92))
	# Place the moon and halo at the top left.
	_draw_moon(Vector2(212, 122))
	# Water surface.
	_draw_gradient(Rect2(0, WATER_Y, w, h - WATER_Y), Color("#0b1220"), Color("#060a12"))
	draw_line(Vector2(0, WATER_Y), Vector2(w, WATER_Y), Color(0.6, 0.7, 0.9, 0.10), 2.0)
	_draw_water_shimmer()
	_draw_moon_reflection(Vector2(1058, 118))
	# Lotus and reed silhouettes.
	_draw_lotus(w)
	# Glow behind the title.
	for i in 2:
		draw_circle(Vector2(640, 235), 70.0 + i * 46.0, Color(1.0, 0.84, 0.47, 0.028 - i * 0.01))


func _draw_gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	var points := PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0),
		rect.position + rect.size, rect.position + Vector2(0, rect.size.y)])
	var colors := PackedColorArray([top, top, bottom, bottom])
	draw_polygon(points, colors)


func _draw_moon(pos: Vector2) -> void:
	for i in 3:
		draw_circle(pos, 46.0 + i * 34.0, Color(0.85, 0.9, 1.0, 0.05 - i * 0.014))
	draw_circle(pos, 34.0, Color(0.92, 0.95, 1.0, 0.85))
	draw_circle(pos + Vector2(-8, -6), 26.0, Color(1.0, 1.0, 1.0, 0.35))


func _draw_pillar(i: int) -> void:
	var color: Color = PILLAR_COLORS[i]
	var base_x := 640.0 + (i - 3) * 138.0
	var top_x := 640.0 + (i - 3) * 20.0
	var sway := sin(_time * 0.9 + i * 0.8) * 4.0
	var alpha := (0.15 if i != 3 else 0.18) * (0.75 + 0.25 * sin(_time * 1.3 + i * 1.1))
	var points := PackedVector2Array([
		Vector2(base_x - 15.0, WATER_Y), Vector2(base_x + 15.0, WATER_Y),
		Vector2(top_x + 3.0 + sway, 185.0), Vector2(top_x - 3.0 + sway, 185.0),
	])
	var colors := PackedColorArray([
		Color(color.r, color.g, color.b, alpha), Color(color.r, color.g, color.b, alpha),
		Color(color.r, color.g, color.b, alpha * 0.15), Color(color.r, color.g, color.b, alpha * 0.15),
	])
	draw_polygon(points, colors)
	# Particles rising through the beams.
	for k in 4:
		var t := fmod(_time * (0.14 + 0.03 * k) + i * 0.37 + k * 0.25, 1.0)
		var y: float = lerp(WATER_Y, 190.0, t)
		var cx: float = lerp(base_x, top_x + sway, 1.0 - t)
		draw_circle(Vector2(cx + sin(_time * 2.0 + k + i) * 6.0, y),
			2.5 - k * 0.4, Color(color.r, color.g, color.b, 0.5 * (1.0 - t)))


func _draw_water_shimmer() -> void:
	for i in 14:
		var y := WATER_Y + 14.0 + i * 11.0
		var phase := fmod(_time * 0.25 + i * 0.31, 1.0)
		var cx := 200.0 + 880.0 * phase
		var width := 40.0 + 30.0 * sin(_time * 0.8 + i)
		var alpha := 0.05 * (1.0 - i / 14.0)
		draw_line(Vector2(cx - width * 0.5, y), Vector2(cx + width * 0.5, y),
			Color(0.65, 0.75, 0.95, alpha), 2.0, true)


func _draw_moon_reflection(pos: Vector2) -> void:
	for i in 9:
		var y := WATER_Y + 10.0 + i * 15.0
		var wobble := sin(_time * 1.4 + i * 0.9) * 10.0
		var half := 26.0 - i * 2.2
		var alpha := 0.16 * (1.0 - i / 9.0)
		draw_line(Vector2(pos.x - half + wobble, y), Vector2(pos.x + half + wobble, y),
			Color(1.0, 0.95, 0.8, alpha), 3.0, true)


func _draw_lotus(w: float) -> void:
	var ink := Color(0.04, 0.07, 0.14, 0.96)
	# Lotus leaves and stems on each shore.
	var leaves := [
		Vector2(120, 600), Vector2(230, 622), Vector2(90, 646),
		Vector2(1120, 604), Vector2(1010, 630), Vector2(1190, 644),
	]
	for leaf: Vector2 in leaves:
		_ellipse(leaf, 62.0, 16.0, ink)
		draw_line(Vector2(leaf.x, leaf.y + 14.0), Vector2(leaf.x, leaf.y + 60.0), ink, 3.0, true)
	# Two reeds on each shore.
	var reeds := [
		Vector2(58, 560), Vector2(172, 548), Vector2(1236, 556), Vector2(1088, 542),
	]
	for reed: Vector2 in reeds:
		var tilt: float = signf(reed.x - 640.0) * 10.0
		var top := reed + Vector2(tilt, -110.0)
		draw_line(reed, top, ink, 2.5, true)
		_ellipse(top, 6.5, 16.0, ink)


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polygon(points, PackedColorArray([color]))


func _on_start_pressed() -> void:
	AudioManager.play("ui_confirm")
	get_tree().change_scene_to_file("res://scenes/mode_select.tscn")


func _on_tutorial_pressed() -> void:
	AudioManager.play("ui_confirm")
	get_tree().change_scene_to_file("res://scenes/tutorial.tscn")


func _on_exit_pressed() -> void:
	AudioManager.play("ui_click")
	get_tree().quit()
