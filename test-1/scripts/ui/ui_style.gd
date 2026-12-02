extends RefCounted
## 菜单 / 结算面板共用的视觉工具。
##
## 通过 preload 使用：
##   const UIStyle = preload("res://scripts/ui/ui_style.gd")
##   theme = UIStyle.theme()
##
## 字体统一用系统里的微软雅黑，保证中文正常显示（Godot 默认字体对中文覆盖不全）。

const FONT_NAMES := [
	"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"
]

const BG_COLOR := Color("#0d1018")
const PANEL_BG := Color(0.075, 0.095, 0.135, 0.94)
const PANEL_BORDER := Color(0.22, 0.28, 0.38, 1.0)
const TEXT_COLOR := Color(0.94, 0.96, 1.0)
const MUTED_COLOR := Color(0.62, 0.68, 0.78)
const GOLD := Color("#ffd479")

static var _theme: Theme = null


## 全局主题：中文系统字体 + 默认字号 18
static func theme() -> Theme:
	if _theme == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(FONT_NAMES)
		font.allow_system_fallback = true
		_theme = Theme.new()
		_theme.default_font = font
		_theme.default_font_size = 18
	return _theme


static func full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 通用面板样式（半透明深色底 + 圆角 + 描边）
static func panel_style(
		bg := PANEL_BG,
		border := PANEL_BORDER,
		radius := 14,
		border_width := 2,
		content_margin := 18.0
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(content_margin)
	return style


static func flat_style(
		bg: Color,
		border: Color,
		radius := 10,
		border_width := 1
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


## 主要操作按钮（开始游戏 / 开始对战 / 结算按钮）
static func style_action_button(
		button: Button,
		accent := GOLD,
		font_size := 22,
		min_height := 54.0
) -> void:
	button.custom_minimum_size = Vector2(0.0, min_height)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", accent)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	button.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	button.add_theme_stylebox_override("normal", flat_style(
		Color(accent.r, accent.g, accent.b, 0.12), Color(accent.r, accent.g, accent.b, 0.65), 12, 2
	))
	button.add_theme_stylebox_override("hover", flat_style(
		Color(accent.r, accent.g, accent.b, 0.28), accent, 12, 2
	))
	button.add_theme_stylebox_override("pressed", flat_style(
		Color(accent.r, accent.g, accent.b, 0.4), accent, 12, 3
	))
	button.add_theme_stylebox_override("disabled", flat_style(
		Color(0.16, 0.18, 0.22, 0.5), Color(0.3, 0.33, 0.4, 0.6), 12, 1
	))


## 次要操作按钮（返回标题等）
static func style_ghost_button(button: Button, font_size := 16) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", MUTED_COLOR)
	button.add_theme_color_override("font_hover_color", TEXT_COLOR)
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	button.add_theme_stylebox_override("normal", flat_style(
		Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.12), 10, 1
	))
	button.add_theme_stylebox_override("hover", flat_style(
		Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3), 10, 1
	))
	button.add_theme_stylebox_override("pressed", flat_style(
		Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.4), 10, 1
	))


## 选人卡片：normal 用角色颜色描边，selected 加粗并带一层同色底
static func style_character_card(button: Button, color: Color, selected: bool, font_size := 20) -> void:
	var border := color if selected else Color(color.r, color.g, color.b, 0.35)
	var bg := Color(color.r, color.g, color.b, 0.22) if selected else Color(1, 1, 1, 0.035)
	var hover_bg := Color(color.r, color.g, color.b, 0.3) if selected else Color(1, 1, 1, 0.09)
	var border_width := 3 if selected else 1
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color(1, 1, 1) if selected else Color(0.86, 0.9, 0.97))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	button.add_theme_stylebox_override("normal", flat_style(bg, border, 10, border_width))
	button.add_theme_stylebox_override("hover", flat_style(
		hover_bg, color if selected else Color(color.r, color.g, color.b, 0.8), 10, 2
	))
	button.add_theme_stylebox_override("pressed", flat_style(
		Color(color.r, color.g, color.b, 0.38), color, 10, 3
	))
