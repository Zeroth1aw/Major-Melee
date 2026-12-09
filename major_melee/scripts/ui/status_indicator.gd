class_name FighterStatusIndicator
extends Node2D
## 在角色头顶绘制状态图标（断网 / 潮湿 / 眩晕）。
## 作为 Fighter 的子节点存在，所有角色通用。

const FONT_NAMES := [
	"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"
]

var _fighter: Fighter
var _font: Font
var _had_status := false


func _ready() -> void:
	_fighter = get_parent() as Fighter
	z_index = 5
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	font.allow_system_fallback = true
	_font = font


func _process(_delta: float) -> void:
	if _fighter == null:
		return
	var has_status := _fighter.is_disconnected() or _fighter.is_wet() \
			or _fighter.is_stunned() or _fighter.get_sigma_stacks() > 0 \
			or _fighter.is_skill_fail_flashing() or _fighter.get_l_charge_hint() > 0.0
	if has_status or _had_status:
		queue_redraw()
	_had_status = has_status


func _draw() -> void:
	if _fighter == null:
		return
	# 多个状态从上往下排，避免叠在一起
	var slot := 0
	if _fighter.is_disconnected():
		_draw_disconnect(-152.0)
		slot += 1
	if _fighter.is_wet():
		_draw_wet(-152.0 - 24.0 * slot)
		slot += 1
	if _fighter.is_stunned():
		_draw_stun(-152.0 - 24.0 * slot)
		slot += 1
	if _fighter.get_sigma_stacks() > 0:
		_draw_sigma(-152.0 - 24.0 * slot)
	if _fighter.is_skill_fail_flashing():
		_draw_skill_failed()
	if _fighter.get_l_charge_hint() > 0.0:
		_draw_l_charge_hint()


## L 充能不足提示：头顶闪现「L充能不足 xx%」，随提示计时消失
func _draw_l_charge_hint() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.55 + 0.45 * sin(t * 20.0)
	var y := -222.0
	_panel(y, 110.0, Color(1.0, 0.85, 0.4, a))
	var percent := int(100.0 * _fighter.get_l_charge() / _fighter.L_CHARGE_MAX)
	draw_string(
		_font, Vector2(-52.0, y + 17), "L充能不足 %d%%" % percent,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.9, 0.6, a)
	)


func _panel(y: float, width: float, border: Color) -> void:
	var panel := Rect2(-width * 0.5, y, width, 22)
	draw_rect(panel, Color(0.05, 0.03, 0.08, 0.92), true)
	draw_rect(panel, border, false, 1.5)


## 断网：地球 + 红色斜杠
func _draw_disconnect(y: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.72 + 0.28 * sin(t * 6.0)
	_panel(y, 48.0, Color(1.0, 0.22, 0.22, a))
	var c := Vector2(-13, y + 11)
	draw_circle(c, 6.0, Color(0.82, 0.9, 1.0, 0.9))
	draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), Color(0.25, 0.4, 0.6, 0.9), 1.0)
	draw_line(c + Vector2(0, -6), c + Vector2(0, 6), Color(0.25, 0.4, 0.6, 0.9), 1.0)
	draw_arc(c, 3.0, -PI / 2.0, PI / 2.0, 6, Color(0.25, 0.4, 0.6, 0.9), 1.0)
	draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), Color(1.0, 0.2, 0.2, a), 2.5)
	draw_string(
		_font, Vector2(-2, y + 17), "断网",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.82, 0.82, a)
	)


## 潮湿：蓝色水滴 + 「潮湿」
func _draw_wet(y: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.75 + 0.25 * sin(t * 5.0)
	_panel(y, 52.0, Color(0.35, 0.72, 1.0, a))
	# 水滴
	var c := Vector2(-15, y + 12)
	draw_colored_polygon(
		PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 2), c + Vector2(-5, 2)]),
		Color(0.55, 0.85, 1.0, 0.95)
	)
	draw_circle(c + Vector2(0, 2), 5.0, Color(0.55, 0.85, 1.0, 0.95))
	draw_circle(c + Vector2(-1.5, 1.5), 1.6, Color(0.9, 0.97, 1.0, 0.9))
	draw_string(
		_font, Vector2(-3, y + 17), "潮湿",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.82, 0.94, 1.0, a)
	)


## 眩晕：转圈的小星星 + 「眩晕」
func _draw_stun(y: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.75 + 0.25 * sin(t * 8.0)
	_panel(y, 52.0, Color(1.0, 0.85, 0.35, a))
	var c := Vector2(-15, y + 11)
	for i in 3:
		var ang := t * 7.0 + TAU * float(i) / 3.0
		var p := c + Vector2(cos(ang) * 5.0, sin(ang) * 3.0)
		draw_circle(p, 1.8, Color(1.0, 0.9, 0.45, 0.95))
	draw_string(
		_font, Vector2(-3, y + 17), "眩晕",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.94, 0.75, a)
	)


## σ：显示身上累计的 σ 数量和对应的技能释放概率
func _draw_sigma(y: float) -> void:
	var stacks := _fighter.get_sigma_stacks()
	var chance := _fighter.get_skill_chance()
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.8 + 0.2 * sin(t * 5.0)
	var label := "σ×%d  %.0f%%" % [stacks, chance * 100.0]
	var width := maxf(64.0, _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18.0)
	_panel(y, width, Color(0.72, 0.45, 1.0, a))

	# σ 符号
	draw_string(
		_font, Vector2(-width * 0.5 + 6.0, y + 17), "σ",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.86, 0.76, 1.0, a)
	)
	draw_string(
		_font, Vector2(-width * 0.5 + 18.0, y + 17), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.94, 0.88, 1.0, a)
	)


## 技能因 σ 判定失败：头顶闪一个红色的「技能失败」
func _draw_skill_failed() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.55 + 0.45 * sin(t * 20.0)
	var y := -196.0
	_panel(y, 76.0, Color(1.0, 0.35, 0.35, a))
	draw_string(
		_font, Vector2(-34.0, y + 17), "技能失败",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.7, 0.7, a)
	)
