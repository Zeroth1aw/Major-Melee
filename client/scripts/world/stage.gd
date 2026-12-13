extends Node2D
## Placeholder arena art for the prototype. Replace with a real level scene later.

const WORLD_SIZE := Vector2(1280.0, 720.0)
const FLOOR_Y := 640.0


func _draw() -> void:
	var w := WORLD_SIZE.x
	var h := WORLD_SIZE.y

	draw_rect(Rect2(0.0, 0.0, w, h), Color("#141a2e"), true)
	draw_rect(Rect2(0.0, h * 0.35, w, h * 0.65), Color("#1d2742"), true)
	draw_rect(Rect2(0.0, h * 0.55, w, h * 0.45), Color("#243257"), true)

	draw_circle(Vector2(w * 0.5, 250.0), 140.0, Color(0.3, 0.45, 0.8, 0.10))
	draw_circle(Vector2(w * 0.5, 250.0), 70.0, Color(0.4, 0.6, 1.0, 0.10))

	var skyline := [
		Rect2(40, 430, 90, 210), Rect2(150, 390, 60, 250), Rect2(230, 460, 110, 180),
		Rect2(360, 410, 70, 230), Rect2(450, 470, 90, 170), Rect2(560, 420, 80, 220),
		Rect2(660, 455, 100, 185), Rect2(790, 400, 70, 240), Rect2(880, 465, 110, 175),
		Rect2(1010, 415, 80, 225), Rect2(1110, 470, 100, 170),
	]
	for building in skyline:
		draw_rect(building, Color("#1a2238"), true)

	draw_rect(Rect2(0.0, FLOOR_Y, w, h - FLOOR_Y), Color("#2b3346"), true)
	draw_rect(Rect2(0.0, FLOOR_Y, w, 6.0), Color("#7d8db3"), true)
	for i in range(1, 16):
		var gx := float(i) * 80.0
		draw_line(Vector2(gx, FLOOR_Y + 10.0), Vector2(gx, h), Color(1, 1, 1, 0.035), 2.0)

	draw_line(Vector2(w * 0.5, FLOOR_Y - 220.0), Vector2(w * 0.5, FLOOR_Y), Color(1, 1, 1, 0.10), 2.0)
	draw_rect(Rect2(0.0, 0.0, 18.0, FLOOR_Y), Color("#11162a"), true)
	draw_rect(Rect2(w - 18.0, 0.0, 18.0, FLOOR_Y), Color("#11162a"), true)
	draw_line(Vector2(18.0, FLOOR_Y), Vector2(18.0, 0.0), Color(0.55, 0.65, 0.9, 0.25), 2.0)
	draw_line(Vector2(w - 18.0, FLOOR_Y), Vector2(w - 18.0, 0.0), Color(0.55, 0.65, 0.9, 0.25), 2.0)
