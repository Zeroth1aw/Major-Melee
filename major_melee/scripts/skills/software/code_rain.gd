class_name CodeRain
extends ArenaEntity
## 软件工程 L 技能：真实 Windows 蓝屏（BSOD）+「文字雨」，最长持续 7 秒。
## 本次蓝屏累计造成 30 点伤害后，会提前淡出消失。
##
## 视觉与规则：
##   - 纯蓝背景上，蓝屏正文按参考图排成整行长句，一行一行向下滚动
##   - 所有语句左对齐（与参考图一致），像整屏蓝屏文字在向下滚动
##   - 某一行碰到敌对角色：这一行立即消失，对方扣 10 点真实伤害
##   - 节点 z_index = -5：在舞台背景(-10)之上、角色(0)之下，
##     所以角色完整显示在蓝屏前方，无需高亮
##   - HUD 在 CanvasLayer(3)，仍在最上层

const WORLD_SIZE := Vector2(1280.0, 720.0)  # 与 main.tscn 的世界尺寸一致
const DEFAULT_DURATION := 7.0               # 持续时间（秒）
const DAMAGE := 10.0                        # 每行命中伤害（真实伤害）
const MAX_TOTAL_DAMAGE := 30.0              # 本次蓝屏最多造成这么多伤害，达到后消失
const FONT_SIZE := 20
const LINE_HEIGHT := 31.0                   # 行距
const SCROLL_SPEED := 52.0                  # 向下滚动速度（像素/秒）
const TEXT_X := 44.0                        # 左边距，与参考图一致
const START_Y := 145.0                      # 初始第一行的位置（避开 HUD）
const INITIAL_LINES := 18                   # 初始铺满屏幕的行数
const SPAWN_INTERVAL := LINE_HEIGHT / SCROLL_SPEED  # 顶部补行的间隔，保持行距

## 蓝屏正文（照 BSOD 截图排版；部分行刻意很长，接近占满整行宽度）
const BSOD_LINES := [
	"A process or thread crucial to system operation has unexpectedly exited or been terminated.",
	"",
	"If this is the first time you've seen this stop error screen, restart your computer.",
	"If this screen appears again, follow these steps:",
	"",
	"Check to make sure any new hardware or software is properly installed. If this is a new installation,",
	"ask your hardware or software manufacturer for any windows updates you might need.",
	"",
	"If problems continue, disable or remove any newly installed hardware or software. Disable BIOS memory options",
	"such as caching or shadowing. If you need to use Safe Mode to remove or disable components, restart",
	"your computer, press F8 to select Advanced Startup Options, and then select Safe Mode.",
	"",
	"Technical information:",
	"",
	"*** STOP: 0x000000F4 (0x00000003, 0x82702020, 0x82702194, 0x81123160)",
	"",
	"Beginning dump of physical memory",
	"Physical memory dump complete.",
]

var caster: Fighter       # 释放者（不会砸到自己）
var duration := DEFAULT_DURATION

var _elapsed := 0.0
var _spawn_timer := 0.0
var _lines: Array[Dictionary] = []
var _next_text := 0
var _damage_dealt := 0.0      # 本次蓝屏已造成的总伤害
var _font: Font


func setup(fighter: Fighter, seconds := DEFAULT_DURATION) -> void:
	caster = fighter
	duration = seconds


func _ready() -> void:
	# -5：盖住舞台(-10)，但位于角色(0)之下；HUD 在 CanvasLayer(3) 最上层
	z_index = -5

	# 使用等宽字体，接近真实蓝屏的字形
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray([
		"Consolas", "Courier New", "Lucida Console", "monospace",
	])
	_font = system_font

	if not NetworkManager.is_online() or NetworkManager.is_server():
		_prefill_lines()


## 初始铺满屏幕：直接呈现参考图里的整段蓝屏正文
func _prefill_lines() -> void:
	_lines.clear()
	for i in INITIAL_LINES:
		_lines.append({
			"text": BSOD_LINES[i % BSOD_LINES.size()],
			"y": START_Y + float(i) * LINE_HEIGHT,
		})
	_next_text = INITIAL_LINES % BSOD_LINES.size()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	# 整屏语句向下滚动
	for i in range(_lines.size() - 1, -1, -1):
		var line: Dictionary = _lines[i]
		line["y"] = float(line["y"]) + SCROLL_SPEED * delta

		# 滚出屏幕底部就移除
		if float(line["y"]) > WORLD_SIZE.y + LINE_HEIGHT:
			_lines.remove_at(i)
			continue

		# 语句碰到敌对角色：这一行消失 + 扣血
		if _try_hit_line(line):
			_lines.remove_at(i)

	# 从顶部补充新行，保持文字雨持续
	_spawn_timer += delta
	while _spawn_timer >= SPAWN_INTERVAL:
		_spawn_timer -= SPAWN_INTERVAL
		_lines.append({
			"text": BSOD_LINES[_next_text % BSOD_LINES.size()],
			"y": -LINE_HEIGHT,
		})
		_next_text += 1

	if _elapsed >= duration:
		queue_free()
		return
	queue_redraw()


## 单行语句与对手相交则扣血，并让该行消失（返回 true）
func _try_hit_line(line: Dictionary) -> bool:
	var text := str(line["text"])
	if text.is_empty():
		return false
	if _damage_dealt >= MAX_TOTAL_DAMAGE:
		return false
	if caster == null or not is_instance_valid(caster):
		return false

	var text_width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var line_rect := Rect2(
		TEXT_X,
		float(line["y"]) - float(FONT_SIZE),
		text_width,
		float(FONT_SIZE) + 6.0
	)

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var target_pos := target.global_position
		var hit_box := Rect2(target_pos.x - 20.0, target_pos.y - 74.0, 40.0, 74.0)
		if line_rect.intersects(hit_box):
			target.take_true_damage(DAMAGE, caster)
			_damage_dealt += DAMAGE
			# 达到 30 点总伤害后，蓝屏在很短时间内淡出并消失
			if _damage_dealt >= MAX_TOTAL_DAMAGE:
				duration = minf(duration, _elapsed + 0.25)
			return true
	return false


func _draw() -> void:
	# 淡入 / 淡出
	var alpha := 1.0
	alpha = minf(alpha, _elapsed / 0.15)
	alpha = minf(alpha, maxf((duration - _elapsed) / 0.4, 0.0))

	# 真实蓝屏的纯蓝底色
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.0, 0.0, 0.67, 1.0 * alpha), true)

	# 整行长句向下滚动（左对齐，与参考图一致）
	for line in _lines:
		var text := str(line["text"])
		if text.is_empty():
			continue
		var y := float(line["y"])
		if y < 140.0 or y > WORLD_SIZE.y + LINE_HEIGHT:
			continue
		draw_string(
			_font, Vector2(TEXT_X, y), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color(1.0, 1.0, 1.0, 0.95 * alpha)
		)


func capture_view() -> Array:
	var lines := PackedVector2Array()
	for line in _lines:
		lines.append(Vector2(BSOD_LINES.find(line.text), line.y))
	return [_elapsed, duration, lines]


func apply_view(values: Array) -> void:
	_elapsed = values[0]
	duration = values[1]
	_lines.clear()
	for line in values[2]:
		_lines.append({"text": BSOD_LINES[int(line.x)], "y": line.y})
