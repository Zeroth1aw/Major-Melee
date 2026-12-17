class_name StickmanVisual
extends Node2D
##
##
##   IDLE -> "idle"    RUN -> "run"      JUMP -> "jump"    FALL -> "fall"
##   ATTACK -> "attack" SKILL -> "skill" BLOCK -> "block"  HIT -> "hit"
##   DEAD -> "dead"
##
##

var fighter: FighterReplica
var _anim := "idle"
var _time := 0.0
var _facing := 1
var _body_color := Color.WHITE
var _weapon_style := "sword"


func bind_fighter(value: FighterReplica) -> void:
	fighter = value
	if fighter.data != null:
		_body_color = fighter.data.color
		_weapon_style = fighter.data.weapon_style
	_anim = "idle"
	set_facing(fighter.facing)


func play_anim(anim: String) -> void:
	_anim = anim


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	scale = Vector2(float(_facing), 1.0)


func _process(delta: float) -> void:
	_time += delta
	# Ghosted fighters are translucent, matching the Traffic character.
	modulate.a = 0.35 if fighter != null and fighter.is_phantom() else 1.0
	queue_redraw()


func _draw() -> void:
	if fighter == null or fighter.data == null:
		return
	_draw_stickman()


# ============================================================================
# ============================================================================
func _draw_stickman() -> void:
	var t := _time
	var hip := Vector2(0.0, -30.0)
	var shoulder := Vector2(0.0, -54.0)
	var head_center := Vector2(0.0, -67.0)
	var left_foot := Vector2(-7.0, 0.0)
	var right_foot := Vector2(7.0, 0.0)
	var left_hand := Vector2(-9.0, -38.0)
	var right_hand := Vector2(9.0, -38.0)
	var body_offset := Vector2.ZERO
	var weapon_angle := 0.55
	var dead := false
	var is_civil := String(fighter.character_id) == "civil"
	var operating := _anim == "sit"

	match _anim:
		"run":
			var phase := sin(t * 13.0)
			left_foot = Vector2(-8.0 - phase * 11.0, -maxf(0.0, phase) * 7.0)
			right_foot = Vector2(8.0 + phase * 11.0, -maxf(0.0, -phase) * 7.0)
			left_hand = Vector2(-11.0, -38.0 - phase * 7.0)
			right_hand = Vector2(11.0, -38.0 + phase * 7.0)
			body_offset = Vector2(2.0, -absf(phase) * 2.0)
			weapon_angle = 0.4
		"jump":
			left_foot = Vector2(-11.0, -10.0)
			right_foot = Vector2(9.0, 2.0)
			left_hand = Vector2(-12.0, -52.0)
			right_hand = Vector2(13.0, -50.0)
			weapon_angle = 0.9
		"fall":
			left_foot = Vector2(-10.0, 0.0)
			right_foot = Vector2(10.0, 0.0)
			left_hand = Vector2(-15.0, -46.0)
			right_hand = Vector2(15.0, -46.0)
			weapon_angle = 0.6
		"attack":
			var progress := fighter.get_attack_progress()
			weapon_angle = lerpf(-1.05, 0.55, sin(clampf(progress, 0.0, 1.0) * PI * 0.75))
			right_hand = Vector2(16.0, -48.0)
			left_hand = Vector2(-8.0, -44.0)
			left_foot = Vector2(-9.0, 0.0)
			right_foot = Vector2(9.0, 0.0)
			body_offset = Vector2(3.0, 0.0)
		"skill":
			weapon_angle = 0.0
			right_hand = Vector2(17.0, -50.0)
			left_hand = Vector2(12.0, -42.0)
			left_foot = Vector2(-9.0, 0.0)
			right_foot = Vector2(9.0, 0.0)
			body_offset = Vector2(3.0, 0.0)
		"block":
			weapon_angle = -PI * 0.5
			right_hand = Vector2(15.0, -40.0)
			left_hand = Vector2(12.0, -46.0)
			left_foot = Vector2(-8.0, 0.0)
			right_foot = Vector2(8.0, 0.0)
		"hit":
			body_offset = Vector2(-6.0, 0.0)
			left_hand = Vector2(-14.0, -50.0)
			right_hand = Vector2(14.0, -50.0)
			weapon_angle = 0.9
		"dead":
			dead = true
		"sit":
			left_foot = Vector2(-4.0, -12.0)
			right_foot = Vector2(10.0, -12.0)
			left_hand = Vector2(-6.0, -30.0)
			right_hand = Vector2(8.0, -30.0)
			body_offset = Vector2(0.0, -6.0)
		_:
			body_offset = Vector2(0.0, sin(t * 2.5) * 1.3)
			weapon_angle = 0.55

	draw_circle(Vector2(0.0, -2.0), 15.0, Color(0.0, 0.0, 0.0, 0.16))

	if fighter.is_rewind_animating():
		_draw_rewind_keycap()

	if dead:
		_draw_dead()
		return

	hip += body_offset
	shoulder += body_offset
	head_center += body_offset
	left_hand += body_offset
	right_hand += body_offset
	left_foot += body_offset
	right_foot += body_offset

	draw_line(hip, left_foot, _body_color, 4.0, true)
	draw_line(hip, right_foot, _body_color, 4.0, true)
	draw_line(hip, shoulder, _body_color, 4.5, true)
	draw_line(shoulder, left_hand, _body_color, 3.5, true)
	draw_line(shoulder, right_hand, _body_color, 3.5, true)
	draw_circle(head_center, 10.0, _body_color)
	draw_circle(head_center + Vector2(4.0, -1.0), 1.6, Color(0.08, 0.08, 0.1))

	if is_civil and _anim != "block":
		_draw_hard_hat(head_center + Vector2(0.0, -2.0), 1.0)

	var civil_block := _anim == "block" and is_civil
	var firewall := _anim == "block" and fighter.uses_code_blade()
	if operating:
		pass
	elif civil_block:
		_draw_helmet_shield()
	elif firewall:
		_draw_firewall()
	elif fighter.is_drilling():
		_draw_drill(right_hand)
	else:
		_draw_weapon(right_hand, weapon_angle)

	if _anim == "skill":
		var pulse := 0.5 + 0.5 * sin(t * 18.0)
		var tip := right_hand + Vector2.RIGHT.rotated(weapon_angle) * _weapon_length()
		draw_circle(tip, 9.0 + pulse * 4.0, Color(_body_color.r, _body_color.g, _body_color.b, 0.35))

	if fighter.local_slot > 0 and fighter.is_bugged():
		_draw_bug_badge()


func _weapon_length() -> float:
	match _weapon_style:
		"hammer": return 24.0
		"spear": return 42.0
		"trident": return 40.0
		"scroll": return 16.0
		"sign": return 26.0
		"code_sword": return 52.0
		_: return 34.0   # sword


func _draw_weapon(hand: Vector2, angle: float) -> void:
	if _weapon_style == "code_sword":
		_draw_code_blade(hand)
		return

	var dir := Vector2.RIGHT.rotated(angle)
	var tip := hand + dir * _weapon_length()
	var metal := Color(0.78, 0.8, 0.86)
	var handle := Color(0.55, 0.4, 0.22)

	match _weapon_style:
		"hammer":
			draw_line(hand, tip, handle, 4.0, true)
			draw_rect(Rect2(tip - Vector2(7.0, 9.0), Vector2(14.0, 18.0)), metal, true)
		"spear":
			draw_line(hand, tip, handle, 3.0, true)
			_draw_triangle(tip, dir, 12.0, 7.0, metal)
		"trident":
			draw_line(hand, tip, metal, 3.0, true)
			var ortho := dir.orthogonal()
			draw_line(tip, tip + dir * 10.0, metal, 3.0, true)
			draw_line(tip + ortho * 8.0, tip + ortho * 8.0 + dir * 10.0, metal, 2.0, true)
			draw_line(tip - ortho * 8.0, tip - ortho * 8.0 + dir * 10.0, metal, 2.0, true)
		"scroll":
			draw_line(hand, tip, Color(0.85, 0.78, 0.55), 5.0, true)
			draw_circle(tip, 5.0, Color(0.9, 0.85, 0.6))
		"sign":
			draw_line(hand, tip, Color(0.6, 0.6, 0.65), 3.0, true)
			draw_rect(Rect2(tip - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), Color(0.9, 0.3, 0.3), true)
		_:
			draw_line(hand, tip, metal, 3.5, true)
			draw_line(hand - dir.orthogonal() * 6.0, hand + dir.orthogonal() * 6.0, handle, 3.0, true)


# ============================================================================
# ============================================================================

func _draw_code_blade(hand: Vector2) -> void:
	var full_text := "ciallo~world~"
	var font_size := 9
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(full_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var blade_length := maxf(text_width + 20.0, 72.0)

	var fill := PackedVector2Array([
		hand + Vector2(2.0, -7.0),
		hand + Vector2(blade_length - 12.0, -6.0),
		hand + Vector2(blade_length, 0.0),
		hand + Vector2(blade_length - 12.0, 6.0),
		hand + Vector2(2.0, 7.0),
	])
	var outline := PackedVector2Array([
		hand + Vector2(2.0, -7.0),
		hand + Vector2(blade_length - 12.0, -6.0),
		hand + Vector2(blade_length, 0.0),
		hand + Vector2(blade_length - 12.0, 6.0),
		hand + Vector2(2.0, 7.0),
		hand + Vector2(2.0, -7.0),
	])
	if fighter.code_blade_active:
		draw_colored_polygon(fill, Color(0.10, 0.16, 0.28, 0.55))
		draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.92), 1.8, true)

	draw_line(hand + Vector2(-10.0, 0.0), hand + Vector2(0.0, 0.0), Color(0.35, 0.25, 0.15), 3.0, true)
	draw_line(hand + Vector2(0.0, -7.0), hand + Vector2(0.0, 7.0), Color(0.75, 0.78, 0.85), 3.0, true)
	draw_circle(hand + Vector2(-10.0, 0.0), 2.0, Color(0.85, 0.7, 0.3))

	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var baseline_y := hand.y + (ascent - descent) * 0.5
	var start := Vector2(hand.x + 7.0, baseline_y)
	if fighter.code_blade_active:
		_draw_text_local(start, full_text, font_size, Color(1.0, 1.0, 1.0, 0.98))
	else:
		_draw_text_local(start, full_text, font_size, Color(0.52, 0.55, 0.63, 0.95))


# ============================================================================
# ============================================================================

func _draw_hard_hat(center: Vector2, scale_factor: float) -> void:
	var radius := 10.0 * scale_factor
	var points := PackedVector2Array()
	for i in 13:
		var angle := PI + PI * float(i) / 12.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, Color("#f2c230"))
	draw_line(
		center + Vector2(-radius * 1.3, 0.0),
		center + Vector2(radius * 1.3, 0.0),
		Color("#c9991a"), 3.0 * scale_factor, true
	)
	draw_line(
		center + Vector2(-radius * 0.45, -radius * 0.75),
		center + Vector2(radius * 0.45, -radius * 0.75),
		Color(1.0, 1.0, 1.0, 0.8), 2.0 * scale_factor, true
	)


func _draw_helmet_shield() -> void:
	draw_line(Vector2(16.0, -40.0), Vector2(26.0, -40.0), Color(0.45, 0.35, 0.2), 3.0, true)
	_draw_hard_hat(Vector2(34.0, -40.0), 1.9)


func _draw_drill(hand: Vector2) -> void:
	var body := Color(0.62, 0.66, 0.72)
	var accent := Color("#e08a2e")
	var base := hand + Vector2(2.0, 0.0)
	var tip := hand + Vector2(60.0, 0.0)
	draw_colored_polygon(
		PackedVector2Array([
			base + Vector2(0.0, -8.0),
			tip + Vector2(-10.0, -4.0),
			tip,
			tip + Vector2(-10.0, 4.0),
			base + Vector2(0.0, 8.0),
		]),
		body
	)
	var spin := fmod(_time * 12.0, 1.0)
	for i in 4:
		var t := (float(i) + spin) / 4.0
		var x := lerpf(4.0, 46.0, t)
		var half_height := lerpf(8.0, 4.0, t)
		draw_line(
			hand + Vector2(x, -half_height),
			hand + Vector2(x + 7.0, half_height),
			accent, 2.0, true
		)
	_draw_triangle(tip, Vector2.RIGHT, 8.0, 4.0, Color(0.85, 0.88, 0.95))
	var flicker := 0.35 + 0.35 * sin(_time * 40.0)
	draw_line(hand + Vector2(-28.0, -10.0), hand + Vector2(-8.0, -10.0), Color(1, 1, 1, flicker * 0.5), 2.0, true)
	draw_line(hand + Vector2(-34.0, 0.0), hand + Vector2(-10.0, 0.0), Color(1, 1, 1, flicker * 0.7), 2.0, true)
	draw_line(hand + Vector2(-28.0, 10.0), hand + Vector2(-8.0, 10.0), Color(1, 1, 1, flicker * 0.5), 2.0, true)


func _draw_firewall() -> void:
	var fill := PackedVector2Array([
		Vector2(27.0, -12.0), Vector2(57.0, -20.0), Vector2(57.0, -42.0),
		Vector2(42.0, -58.0), Vector2(27.0, -42.0),
	])
	var outline := PackedVector2Array([
		Vector2(27.0, -12.0), Vector2(57.0, -20.0), Vector2(57.0, -42.0),
		Vector2(42.0, -58.0), Vector2(27.0, -42.0), Vector2(27.0, -12.0),
	])
	draw_colored_polygon(fill, Color(0.87, 0.94, 1.0, 0.88))
	draw_polyline(outline, Color(0.13, 0.33, 0.62, 0.95), 2.0, true)

	var colors := [Color("#f25022"), Color("#7fba00"), Color("#00a4ef"), Color("#ffb900")]
	var origin := Vector2(32.0, -48.0)
	var cell := 9.0
	for i in 4:
		var col := i % 2
		var row := int(i / 2.0)
		var offset := Vector2(col * (cell + 2.0), row * (cell + 2.0))
		draw_rect(Rect2(origin + offset, Vector2(cell, cell)), colors[i], true)

	for i in 2:
		var line_y := -24.0 + float(i) * 7.0
		draw_line(Vector2(31.0, line_y), Vector2(54.0, line_y - 4.0), Color(0.55, 0.72, 0.95, 0.6), 2.0, true)


func _draw_bug_badge() -> void:
	var y := -98.0
	draw_circle(Vector2(0.0, y), 7.0, Color(0.86, 0.2, 0.18))
	draw_circle(Vector2(-6.0, y - 2.0), 3.5, Color(0.12, 0.12, 0.14))
	draw_line(Vector2(0.0, y - 7.0), Vector2(0.0, y + 7.0), Color(0.1, 0.1, 0.1), 1.0, true)
	draw_circle(Vector2(-2.5, y - 2.0), 1.5, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(3.0, y + 2.0), 1.5, Color(0.1, 0.1, 0.1))

	var font := ThemeDB.fallback_font
	var label := "BUG %.1fs" % fighter.get_bug_remaining()
	var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	_draw_text_local(Vector2(-label_width * 0.5, y - 14.0), label, 10, Color(1.0, 0.55, 0.55))


func _draw_rewind_keycap() -> void:
	var progress := fighter.get_rewind_anim_progress()
	var press := sin(clampf(progress * 3.0, 0.0, 1.0) * PI)  # 0 -> 1 -> 0
	var cap_size := Vector2(62.0, 24.0)
	var cap_pos := Vector2(-cap_size.x * 0.5, -122.0 + press * 3.0)
	draw_rect(Rect2(cap_pos, cap_size), Color(0.12, 0.13, 0.16, 0.95), true)
	draw_rect(Rect2(cap_pos, cap_size), Color(0.85, 0.9, 0.95, 0.9), false, 2.0)
	draw_rect(Rect2(cap_pos + Vector2(3.0, 3.0), cap_size - Vector2(6.0, 6.0)), Color(0.25, 0.6, 1.0, 0.35), true)
	_draw_text_local(cap_pos + Vector2(8.0, 17.0), "Ctrl+Z", 11, Color(1, 1, 1))


func _draw_text_local(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if _facing > 0:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	else:
		var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_set_transform(Vector2(pos.x + text_width, pos.y), 0.0, Vector2(-1.0, 1.0))
		draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_triangle(base: Vector2, dir: Vector2, length: float, width: float, color: Color) -> void:
	var ortho := dir.orthogonal()
	draw_colored_polygon(
		PackedVector2Array([base, base + dir * length, base + ortho * width]), color
	)


func _draw_dead() -> void:
	draw_line(Vector2(-26.0, -6.0), Vector2(10.0, -6.0), _body_color, 4.0, true)
	draw_circle(Vector2(20.0, -8.0), 9.0, _body_color)
	draw_line(Vector2(-20.0, -6.0), Vector2(-30.0, -14.0), _body_color, 3.0, true)
	draw_line(Vector2(-6.0, -6.0), Vector2(-4.0, 0.0), _body_color, 3.0, true)
	draw_line(Vector2(0.0, -6.0), Vector2(6.0, -1.0), _body_color, 3.0, true)
