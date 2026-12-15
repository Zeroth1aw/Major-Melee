extends Node2D
## 战斗场景背景：猫咪竞技场（纸箱围挡 + 猫屋 + 三花猫吉祥物）。

const WORLD_SIZE := Vector2(1280.0, 720.0)
const FLOOR_Y := 640.0

const BG := preload("res://assets/ui/battle/cat_arena_bg.png")
const CAT := preload("res://assets/ui/battle/cat_mascot.png")

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := WORLD_SIZE.x
	var h := WORLD_SIZE.y

	# 底图（已压暗处理）
	draw_texture_rect(BG, Rect2(0.0, 0.0, w, h), false)

	# 三花猫吉祥物趴在猫屋开口前（轻微呼吸浮动）
	var bob := sin(_time * 1.6) * 3.0
	var cw := 170.0
	var ch := cw * float(CAT.get_height()) / float(CAT.get_width())
	draw_texture_rect(CAT, Rect2(572.0, 176.0 + bob, cw, ch), false)

	# 战斗基准元素
	draw_rect(Rect2(0.0, FLOOR_Y, w, 6.0), Color(1, 1, 1, 0.08), true)
	draw_rect(Rect2(0.0, 0.0, 18.0, FLOOR_Y), Color(0.0, 0.0, 0.0, 0.18), true)
	draw_rect(Rect2(w - 18.0, 0.0, 18.0, FLOOR_Y), Color(0.0, 0.0, 0.0, 0.18), true)
