extends Node2D
## Cat arena background with cardboard walls and a calico mascot.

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

	# Darkened background art.
	draw_texture_rect(BG, Rect2(0.0, 0.0, w, h), false)

	# Animate the mascot's breathing near the cat house.
	var bob := sin(_time * 1.6) * 3.0
	var cw := 170.0
	var ch := cw * float(CAT.get_height()) / float(CAT.get_width())
	draw_texture_rect(CAT, Rect2(572.0, 176.0 + bob, cw, ch), false)

	# Arena reference geometry.
	draw_rect(Rect2(0.0, FLOOR_Y, w, 6.0), Color(1, 1, 1, 0.08), true)
	draw_rect(Rect2(0.0, 0.0, 18.0, FLOOR_Y), Color(0.0, 0.0, 0.0, 0.18), true)
	draw_rect(Rect2(w - 18.0, 0.0, 18.0, FLOOR_Y), Color(0.0, 0.0, 0.0, 0.18), true)
