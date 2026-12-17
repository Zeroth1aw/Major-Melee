extends Control
## Health is public. Cooldowns and numeric status feedback are shown locally.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

const BAR_WIDTH := 380.0
const BAR_HEIGHT := 24.0
const PIP_HEIGHT := 40.0
const PIP_WIDTH := 88.0

var _fighters: Array[FighterReplica] = []
var same_screen := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_fighters()


func _process(_delta: float) -> void:
	if _fighters.is_empty():
		_refresh_fighters()
	queue_redraw()


func _refresh_fighters() -> void:
	_fighters.clear()
	for node in get_tree().get_nodes_in_group("fighters"):
		if node is FighterReplica:
			_fighters.append(node)
	_fighters.sort_custom(func(a: FighterReplica, b: FighterReplica) -> bool:
		return a.player_slot < b.player_slot)


func _view_size() -> Vector2:
	# Anchors cannot size this control under a Node2D parent (the FULL_RECT
	# preset applied after add_child even resets it to zero), so layout always
	# reads the viewport instead of `size`.
	return get_viewport_rect().size


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var view := _view_size()
	for fighter in _fighters:
		if fighter == null or fighter.data == null:
			continue
		var index := _fighters.find(fighter)
		var stride := (view.x - 80.0 - BAR_WIDTH) / maxf(_fighters.size() - 1, 1)
		var x := 40.0 + index * stride
		_draw_player(fighter, Vector2(x, 34.0), font)
	_draw_help(font)


func _draw_player(fighter: FighterReplica, origin: Vector2, font: Font) -> void:
	var x := origin.x
	var y := origin.y

	var title := String(fighter.data.display_name)
	if same_screen:
		title = "P%d  %s" % [fighter.local_slot, title]
	else:
		# Networked play: every fighter is driven by the default P1 keys.
		var you := "（你）" if fighter.local_slot != 0 else ""
		title = "P%d  %s%s" % [fighter.player_slot, title, you]
	draw_string(font, Vector2(x, y - 10.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.92))

	draw_rect(Rect2(x, y, BAR_WIDTH, BAR_HEIGHT), Color(0, 0, 0, 0.55), true)
	var ratio := clampf(fighter.health / maxf(fighter.data.max_health, 1.0), 0.0, 1.0)
	if ratio > 0.0:
		draw_rect(
			Rect2(x + 3.0, y + 3.0, (BAR_WIDTH - 6.0) * ratio, BAR_HEIGHT - 6.0),
			fighter.data.color, true
		)
	draw_rect(Rect2(x, y, BAR_WIDTH, BAR_HEIGHT), Color(1, 1, 1, 0.25), false, 1.0)
	var hp_text := "%d / %d" % [ceili(fighter.health), int(fighter.data.max_health)]
	draw_string(font, Vector2(x + 8.0, y + 17.0), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95))

	# Same-screen remote seats never exist; in LAN/server play every fighter
	# shows the shared P1 key layout so all players can read the controls.
	if same_screen and fighter.local_slot == 0:
		return
	var row_y := y + BAR_HEIGHT + 6.0
	var buff_x := x
	for buff in fighter.get_buffs():
		var buff_id := String(buff.get("id", ""))
		if buff_id == "sea_blessing":
			_draw_blessing_icon(Vector2(buff_x, row_y), float(buff.get("remaining", 0.0)), font)
			buff_x += 56.0
			continue
		var label := "%s %.1fs" % [buff_id, float(buff.get("remaining", 0.0))]
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var box_width := label_width + 12.0
		draw_rect(Rect2(buff_x, row_y, box_width, 18.0), Color(0.2, 0.6, 0.4, 0.55), true)
		draw_string(font, Vector2(buff_x + 6.0, row_y + 13.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 1, 0.9))
		buff_x += box_width + 6.0

	if fighter.is_bugged():
		var bug_label := "BUG %.1fs" % fighter.get_bug_remaining()
		var bug_width := font.get_string_size(bug_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		draw_rect(Rect2(buff_x, row_y, bug_width, 18.0), Color(0.55, 0.12, 0.12, 0.65), true)
		draw_string(font, Vector2(buff_x + 6.0, row_y + 13.0), bug_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.72, 0.72))

	var pip_y := row_y + 24.0
	var keys := _ability_keys(fighter.local_slot)
	var labels: Array = ["普攻"]
	for i in 3:
		if i < fighter.data.skill_names.size():
			labels.append(fighter.data.skill_names[i])
		else:
			labels.append("技能%d" % (i + 1))
	var total_cds: Array = [fighter.data.attack_cooldown]
	var remaining_cds: Array = [fighter.get_attack_cooldown_remaining()]
	for i in 3:
		total_cds.append(fighter.get_skill_cooldown_total(i))
		remaining_cds.append(fighter.get_skill_cooldown(i))
	total_cds[3] = fighter.L_CHARGE_MAX
	remaining_cds[3] = fighter.L_CHARGE_MAX - fighter.get_l_charge()

	for i in 4:
		var px := x + float(i) * (PIP_WIDTH + 8.0)
		var total := maxf(float(total_cds[i]), 0.001)
		var remaining := clampf(float(remaining_cds[i]), 0.0, total)
		var is_ready := remaining <= 0.0
		draw_rect(Rect2(px, pip_y, PIP_WIDTH, PIP_HEIGHT), Color(0, 0, 0, 0.5), true)
		if not is_ready:
			var fill_height := PIP_HEIGHT * (remaining / total)
			draw_rect(
				Rect2(px, pip_y + PIP_HEIGHT - fill_height, PIP_WIDTH, fill_height),
				Color(0.12, 0.18, 0.4, 0.85) if i < 3 else Color(0.55, 0.35, 0.08, 0.85), true
			)
		draw_rect(Rect2(px, pip_y, PIP_WIDTH, PIP_HEIGHT), Color(1, 1, 1, 0.22), false, 1.0)
		var text_color := Color(1, 1, 1, 0.95) if is_ready else Color(1, 1, 1, 0.45)
		draw_string(font, Vector2(px + 4.0, pip_y + 14.0), "[%s]" % keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, text_color)
		draw_string(font, Vector2(px + 4.0, pip_y + 30.0), str(labels[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, text_color)
		if not is_ready:
			if i == 3:
				var charge_ratio := int(100.0 * (1.0 - remaining / total))
				draw_string(
					font, Vector2(px + PIP_WIDTH - 40.0, pip_y + 14.0),
					"%d%%" % charge_ratio, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
					Color(1.0, 0.85, 0.4, 0.9)
				)
			else:
				draw_string(
					font, Vector2(px + PIP_WIDTH - 24.0, pip_y + 14.0),
					"%.1f" % remaining, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.85, 0.4, 0.9)
				)

	if fighter.is_blocking():
		draw_string(font, Vector2(x, pip_y + PIP_HEIGHT + 16.0), "格挡中", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 0.85, 1.0))


func _ability_keys(slot: int) -> PackedStringArray:
	return PackedStringArray(["/", "B", "N", "M"] if slot == 2 else ["U", "J", "K", "L"])


func _draw_blessing_icon(pos: Vector2, remaining: float, font: Font) -> void:
	var size_px := 22.0
	var rect := Rect2(pos, Vector2(size_px, size_px))
	draw_rect(rect, Color(0.06, 0.16, 0.34, 0.9), true)
	draw_rect(rect, Color(0.45, 0.75, 1.0, 0.95), false, 1.5)
	var c := pos + Vector2(size_px * 0.5, size_px * 0.55)
	draw_arc(c, 6.5, PI * 0.15, PI * 1.15, 10, Color(0.85, 0.96, 1.0), 2.0, true)
	draw_line(c + Vector2(5.5, -3.5), c + Vector2(7.0, -7.5), Color(0.85, 0.96, 1.0), 1.8, true)
	draw_line(c + Vector2(-6.0, 2.5), c + Vector2(-9.0, -1.5), Color(0.85, 0.96, 1.0), 1.8, true)
	draw_line(c + Vector2(-6.0, 2.5), c + Vector2(-9.0, 5.5), Color(0.85, 0.96, 1.0), 1.8, true)
	draw_string(
		font, pos + Vector2(size_px + 6.0, size_px * 0.72),
		"%.0fs" % ceilf(remaining), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(0.75, 0.92, 1.0)
	)


func _draw_help(font: Font) -> void:
	var lines := [
		"A/D 移动   W 跳跃   U 普攻   J/K/L 技能   S 格挡",
		"Esc 退出房间 · 结算后可在原房间准备再战",
	]
	if same_screen:
		lines.insert(1, "P2   ←/→ 移动   ↑ 跳跃   / 普攻   B/N/M 技能   ↓ 格挡")
	var view := _view_size()
	for i in lines.size():
		var text: String = lines[i]
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var alpha := 0.6 if i < 2 else 0.4
		draw_string(
			font, Vector2((view.x - text_size.x) * 0.5, view.y - 22.0 - float(lines.size() - 1 - i) * 20.0),
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, alpha)
		)
