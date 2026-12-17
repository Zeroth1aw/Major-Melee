extends Control
## Character selection overlay with six beams and an Interdisciplinary tile.
## Signals connect this overlay to the lobby.
## The lobby owns room state, while this overlay handles presentation and local seat selection.

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const INTERDISCIPLINARY := &"interdisciplinary"

signal pick_changed(seat: int, character: StringName)
signal skills_requested(seat: int)
signal confirm_pressed
signal back_pressed

# Layout uses viewport coordinates at 1280 by 720.
const LIGHT_POS := Vector2(640.0, 620.0)   # Beam origin.
const BEAM_REACH := 1250.0                 # Beam length extends past the top edge.
const EMBLEM_RADIUS := 400.0               # Distance from the origin to each icon.
const EMBLEM_SIZE := 120.0                 # Base icon size.
const INTER_POS := Vector2(640.0, 545.0)   # Center of the Interdisciplinary tile.
const INTER_SIZE := 130.0

# Beam angles are in degrees from up, with negative offsets on the left.
const BEAMS := [
	{"id": &"software", "deg_min": -87.0, "deg_max": -58.0},
	{"id": &"electronic", "deg_min": -56.0, "deg_max": -35.0},
	{"id": &"hydro", "deg_min": -33.0, "deg_max": -14.0},
	{"id": &"civil", "deg_min": 14.0, "deg_max": 33.0},
	{"id": &"management", "deg_min": 35.0, "deg_max": 56.0},
	{"id": &"traffic", "deg_min": 58.0, "deg_max": 87.0},
]

const FLOW_SPEED := 0.5    # Speed of the moving light.

var _beam_textures := {}          # Character ID to icon texture.
var _beam_progress := {}          # Character ID to entrance progress.
var _emblem_alpha := {}           # Character ID to icon opacity.
var _emblem_scale := {}           # Character ID to entrance scale.
var _hover_scale := {}            # Character ID to hover scale.
var _hover_id := &""
var _portrait: Texture2D = null
var _portrait_alpha := 0.0            # Portrait opacity.
var _portrait_rise := 0.0             # Portrait rise progress.
var _glow_alpha := 1.0                # Portrait glow, faded after the entrance.
var _portrait_alt_tex: Texture2D = null   # Alternate artwork selected by clicking.
var _portrait_alt := false                # Whether the alternate artwork is active.
var _portrait_mix := 0.0                  # Blend from the illustration to the alternate art.
var _entrance_done := false               # Whether the entrance has finished.
var _time := 0.0
var _status_label: Label
var _confirm_button: Button
var _reset_button: Button
var _top_bar: HBoxContainer
var _footer_bar: HBoxContainer

# Room state supplied by the lobby.
var _partner_mode := false        # Same-screen players choose one seat at a time.
var _capacity := 2
var _labels := {}                 # Character ID to display name.
var _skill_names := {}            # Character ID to skill names.
var _colors := {}                 # Character ID to color.
var _picks := {1: &"", 2: &""}    # Character by seat. Seat 1 is local online.
var _picks_skills := {1: PackedStringArray(), 2: PackedStringArray()}
var _ready_state := {1: false, 2: false}
var _turn := 1                    # Current seat in same-screen mode.
var _p1_confirmed := false        # P1 has confirmed and P2 is choosing.
var _roster_text := ""            # Roster status for three-player matches.
var _result_text := ""            # Result shown while choosing a rematch.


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
	_emblem_alpha[INTERDISCIPLINARY] = 0.0
	_emblem_scale[INTERDISCIPLINARY] = 1.0
	_hover_scale[INTERDISCIPLINARY] = 1.0
	_portrait = load("res://assets/ui/select/portrait.png")
	_portrait_alt_tex = load("res://assets/ui/select/portrait_alt.png")
	_build()


## catalog = {"characters": [{id, label}], "skills": [{key, char_id, char_name, char_color, slot, name, desc, cooldown}]}
func setup(config: Dictionary) -> void:
	_partner_mode = bool(config.get("partner_mode", false))
	_capacity = int(config.get("capacity", 2))
	for entry: Dictionary in config.get("characters", []):
		_labels[StringName(entry["id"])] = String(entry["label"])
	for entry: Dictionary in config.get("skills", []):
		var char_id := StringName(entry["char_id"])
		if not _skill_names.has(char_id):
			_skill_names[char_id] = ["", "", ""]
			_colors[char_id] = Color(entry["char_color"])
		_skill_names[char_id][int(entry["slot"])] = String(entry["name"])
	_refresh()


## Room updates contain each player's character, skills, and readiness.
func sync_members(members: Dictionary, you_id: int, partner_id: int) -> void:
	if _partner_mode:
		var me: Dictionary = members.get(you_id, {})
		var partner: Dictionary = members.get(partner_id, {})
		_picks[1] = StringName(me.get("character", &""))
		_picks_skills[1] = _to_skills(me.get("skills", PackedStringArray()))
		_picks[2] = StringName(partner.get("character", &""))
		_picks_skills[2] = _to_skills(partner.get("skills", PackedStringArray()))
		# The server's P1 pick determines whose turn it is.
		if _picks[1] == &"":
			_p1_confirmed = false
	else:
		var mine: Dictionary = members.get(you_id, {})
		_picks[1] = StringName(mine.get("character", &""))
		_picks_skills[1] = _to_skills(mine.get("skills", PackedStringArray()))
		_ready_state[1] = bool(mine.get("ready", false))
		_picks[2] = &""
		_ready_state[2] = false
		var lines := PackedStringArray()
		var count := 0
		for id: int in members:
			count += 1
			var player: Dictionary = members[id]
			var ready := "已准备" if bool(player.get("ready", false)) else "等待准备"
			var you_mark := "（你）" if id == you_id else ""
			lines.append("P%d %s%s %s" % [count, _label_for(StringName(player.get("character", &""))), you_mark, ready])
		_roster_text = "　|　".join(lines)
	_refresh()


func set_result(text: String) -> void:
	_result_text = text
	_refresh()


func _to_skills(value: Variant) -> PackedStringArray:
	var keys := PackedStringArray()
	if value is PackedStringArray:
		keys = value
	elif value is Array:
		for key: Variant in value:
			keys.append(StringName(key))
	return keys


func _label_for(id: StringName) -> String:
	if id == &"":
		return "尚未选择"
	return String(_labels.get(id, String(id)))


func _my_seat() -> int:
	return (2 if _p1_confirmed else 1) if _partner_mode else 1


func _needs_skills(seat: int) -> bool:
	return _picks[seat] == INTERDISCIPLINARY


func _skills_ok(seat: int) -> bool:
	return not _needs_skills(seat) or _picks_skills[seat].size() == 3


func _can_start() -> bool:
	if not _partner_mode:
		return _picks[1] != &"" and _skills_ok(1)
	var seat := _my_seat()
	return _picks[seat] != &"" and _skills_ok(seat)


# Layout

func _build() -> void:
	# Draw black behind the child controls.
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_board_input)

	# Build the status bar last and let clicks pass to the beams.
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 16)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_top_bar.modulate.a = 0.0
	add_child(_top_bar)
	# Limit the bar to the top 60 pixels so the beams stay clickable.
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
	back.pressed.connect(func() -> void: back_pressed.emit())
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

	# Footer buttons.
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

	_confirm_button = Button.new()
	_confirm_button.text = "开始对战 ▶"
	_confirm_button.focus_mode = Control.FOCUS_NONE
	_confirm_button.custom_minimum_size = Vector2(220.0, 50.0)
	_confirm_button.visible = false
	_confirm_button.pressed.connect(_on_confirm_pressed)
	UIStyle.style_action_button(_confirm_button, UIStyle.GOLD, 20, 50.0)
	_footer_bar.add_child(_confirm_button)


func _play_entrance() -> void:
	# Raise the portrait and fade its glow in first.
	var tw_p := create_tween()
	tw_p.tween_interval(0.2)
	tw_p.tween_callback(func() -> void: AudioManager.play("skill_cast"))
	tw_p.tween_method(func(v: float) -> void: _portrait_alpha = v, 0.0, 1.0, 1.0)
	tw_p.parallel().tween_method(func(v: float) -> void: _portrait_rise = v, 0.0, 1.0, 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Reveal the beams from left to right.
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
	# Fade the glow after the entrance.
	var tw7 := create_tween()
	tw7.tween_interval(BEAMS.size() * 0.3 + 0.6)
	tw7.tween_method(func(v: float) -> void: _glow_alpha = v, 1.0, 0.0, 0.6)
	tw7.tween_callback(func() -> void:
		_entrance_done = true)


var _rotation_clock := 0.0            # Artwork rotation timer.
var _entrance_played := false         # Play the entrance once the room is full.

## The lobby plays the entrance once when the room fills.
func announce() -> void:
	if _entrance_played:
		return
	_entrance_played = true
	_play_entrance()


func _process(delta: float) -> void:
	_time += delta
	if _entrance_done:
		_rotation_clock += delta
		if _rotation_clock >= 30.0:
			_rotation_clock = 0.0
			_toggle_portrait()
	queue_redraw()


# Input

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
		# Scale the beam around its origin on hover.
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
	var seat := _my_seat()
	var previous: StringName = _picks[seat]
	_picks[seat] = id
	if previous != id:
		_picks_skills[seat] = PackedStringArray()
	if id == INTERDISCIPLINARY:
		skills_requested.emit(seat)
		return
	pick_changed.emit(seat, id)
	_refresh()


func _on_reset_pressed() -> void:
	AudioManager.play("ui_back")
	if _partner_mode:
		_picks = {1: &"", 2: &""}
		_picks_skills = {1: PackedStringArray(), 2: PackedStringArray()}
		_p1_confirmed = false
	else:
		_picks_skills[1] = PackedStringArray()
	_refresh()


func _on_confirm_pressed() -> void:
	if not _can_start():
		return
	AudioManager.play("ui_confirm")
	if _partner_mode and not _p1_confirmed:
		# Confirm P1 before selecting P2.
		_p1_confirmed = true
		_refresh()
		return
	confirm_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		back_pressed.emit()


# State updates

func _refresh() -> void:
	_reset_button.visible = _partner_mode
	if not _result_text.is_empty():
		_status_label.text = "%s　　%s" % [_result_text, _status_suffix()]
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	elif _partner_mode:
		var seat := _my_seat()
		if _picks[seat] == &"":
			_status_label.text = "轮到 P%d 选择专业（点击光束或下方交叉工程）" % seat
			_status_label.add_theme_color_override("font_color", UIStyle.GOLD)
		elif not _skills_ok(seat):
			_status_label.text = "交叉工程还没选技能，点下方方形区域去选技能"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		else:
			_status_label.text = "P%d：%s　　请点击下方「确认」" % [seat, _label_for(_picks[seat])]
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		_status_label.text = _roster_text if not _roster_text.is_empty() else "等待成员…"
		_status_label.add_theme_color_override("font_color", UIStyle.GOLD)

	_confirm_button.visible = true
	_confirm_button.text = _confirm_text()
	_confirm_button.disabled = not _can_start() if _result_text.is_empty() else false


func _status_suffix() -> String:
	if _partner_mode:
		return ""
	if _ready_state[1]:
		return "已准备，等待开始"
	return ""


## A rematch with new characters clears both selections.
func rematch() -> void:
	_result_text = ""
	_picks = {1: &"", 2: &""}
	_picks_skills = {1: PackedStringArray(), 2: PackedStringArray()}
	_ready_state = {1: false, 2: false}
	_p1_confirmed = false
	_refresh()


func _confirm_text() -> String:
	if not _result_text.is_empty():
		return "再来一局"
	if _partner_mode:
		return "P2 确认，开始对战 ▶" if _p1_confirmed else "P1 确认 ✓"
	if _ready_state[1]:
		return "取消准备"
	return "准备"


# Drawing

func _draw() -> void:
	# Draw the full-screen background below the child controls.
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color.BLACK, true)

	# Raise the portrait and fade its glow after the entrance.
	if _portrait != null and _portrait_alpha > 0.0:
		var rise := _portrait_rise
		var y_off := (1.0 - rise) * 150.0
		var glow_a := _glow_alpha * _portrait_alpha
		if glow_a > 0.01:
			var glow_c := Color(1.0, 0.9, 0.6, (0.16 + 0.04 * sin(_time * 2.0)) * glow_a)
			for i in 4:
				draw_circle(Vector2(640.0, 300.0), 120.0 + i * 60.0, glow_c)
			# Glow rays.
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
		var lit: bool = _hover_id == id or _picks[1] == id or _picks[2] == id
		var hover_k: float = _hover_scale[id]
		_draw_beam(beam, progress, lit, hover_k)

	# Fit the portrait between the Civil and Hydro beams.
	if _portrait != null and _portrait_alpha > 0.0:
		# The artwork's baked edges align with the inner beams at ten degrees.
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

	# Show the name and three skills for the hovered beam.
	if _hover_id != &"" and _hover_id != INTERDISCIPLINARY:
		var mid: float = deg_to_rad((0.0))
		for beam in BEAMS:
			if beam["id"] == _hover_id:
				mid = deg_to_rad((beam["deg_min"] + beam["deg_max"]) / 2.0)
		var pos := LIGHT_POS + Vector2(sin(mid), -cos(mid)) * EMBLEM_RADIUS
		var hover_scale: float = _emblem_scale[_hover_id] * 1.3
		# Draw labels above the icon to avoid covering neighboring beams.
		var base_y: float = pos.y - EMBLEM_SIZE * hover_scale * 0.5 - 34.0
		var font := ThemeDB.fallback_font
		var cx := pos.x - 130.0
		# Character name followed by three skill names.
		var display_name := _label_for(_hover_id)
		draw_string_outline(font, Vector2(cx, base_y), display_name,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 26, 6, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(cx, base_y), display_name,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 26, UIStyle.GOLD)
		var names: Array = _skill_names.get(_hover_id, [])
		var skill_text := "　".join(names) if names.size() > 0 else ""
		draw_string_outline(font, Vector2(cx, base_y + 30.0), skill_text,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16, 5, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(cx, base_y + 30.0), skill_text,
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16, Color(0.92, 0.92, 1.0, 0.95))

	# Interdisciplinary tile with a text label.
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
	var color: Color = _colors.get(id, Color(0.7, 0.7, 0.8))
	var reach := BEAM_REACH * progress * hover_k
	var spread := 1.0 + (0.08 if lit else 0.0)   # Widen the hovered beam.
	var base_alpha := (0.55 if lit else 0.38) * progress

	# Fade each beam from its source using vertex colors.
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

	# Animated light streaks.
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
