class_name CivilFX
extends Node2D
## 土木工程的前景特效层（z_index = 1，画在角色和锤子前面）。
##
## 目前只有 J 钻头冲击：机身、钻夹头、旋转钻杆和钻尖火花全部用代码画，
## 因为 AI 出图时经常把电钻漏掉（参考图模式下尤其明显）。
##
## 需要一个与之同级的 CivilVisual 作为宿主，读取它的朝向和 fighter 状态。

const HAND := Vector2(14.0, -64.0)      # 拳头位置（世界坐标，面朝右时）
const TIP := Vector2(52.0, -64.0)       # 钻头尖端
const BODY := Color(0.30, 0.32, 0.36)
const ACCENT := Color(0.95, 0.55, 0.15)
const METAL := Color(0.78, 0.82, 0.88)
const DARK := Color(0.12, 0.13, 0.16)

var visual: CivilVisual
var _time := 0.0


func _ready() -> void:
	visual = get_parent() as CivilVisual


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if visual == null or visual.fighter == null:
		return
	if visual.fighter.is_drilling():
		_draw_drill(visual.get_facing())


func _mirror(p: Vector2, facing: int) -> Vector2:
	return Vector2(p.x * facing, p.y)


func _draw_drill(facing: int) -> void:
	var hand := _mirror(HAND, facing)
	var tip := _mirror(TIP, facing)
	var dir := Vector2(float(facing), 0.0)

	# 机身：握把 + 主箱体 + 橙色装饰条
	draw_rect(Rect2(hand + Vector2(-8.0, -8.0), Vector2(13.0, 18.0)), BODY, true)
	draw_rect(Rect2(hand + Vector2(3.0, -12.0), Vector2(23.0, 20.0)), BODY, true)
	draw_rect(Rect2(hand + Vector2(5.0, -4.0), Vector2(18.0, 5.0)), ACCENT, true)
	draw_rect(Rect2(hand + Vector2(-8.0, -8.0), Vector2(13.0, 18.0)), DARK, false, 1.0)
	draw_rect(Rect2(hand + Vector2(3.0, -12.0), Vector2(23.0, 20.0)), DARK, false, 1.0)

	# 钻夹头 + 螺旋钻杆
	var chuck: Vector2 = hand + Vector2(26.0 * facing, -9.0)
	draw_rect(Rect2(chuck + Vector2(minf(0.0, 7.0 * facing), 0.0), Vector2(7.0, 17.0)),
			Color(0.20, 0.22, 0.26), true)
	var bit_start: Vector2 = chuck + Vector2(7.0 * facing, 0.0)
	draw_line(bit_start, tip, METAL, 3.0, true)
	var spin := fmod(_time * 14.0, 1.0)
	for i in 5:
		var t := fmod(float(i) / 5.0 + spin, 1.0)
		var p := bit_start.lerp(tip, t)
		var half := lerpf(4.0, 1.5, t)
		draw_line(p + Vector2(0.0, -half), p + Vector2(2.0 * facing, half),
				Color(0.55, 0.60, 0.68), 1.0, true)

	# 向后拉的速度线
	for i in 3:
		var y := -62.0 + float(i) * 9.0
		var length := 26.0 + 10.0 * sin(_time * 30.0 + float(i))
		var start := _mirror(Vector2(-6.0, y), facing)
		draw_line(start, start - dir * length, Color(1.0, 1.0, 1.0, 0.28), 2.0, true)

	# 钻尖火花
	var spark := 0.5 + 0.5 * sin(_time * 26.0)
	draw_circle(tip, 4.0 + spark * 3.5, Color(1.0, 0.85, 0.35, 0.55))
	draw_circle(tip, 2.0 + spark * 1.5, Color(1.0, 1.0, 0.85, 0.95))
	for i in 5:
		var a := _time * 24.0 + float(i) * TAU / 5.0
		var from := tip + Vector2(cos(a), sin(a)) * (5.0 + spark * 4.0)
		var to := tip + Vector2(cos(a), sin(a)) * (12.0 + spark * 8.0)
		draw_line(from, to, Color(1.0, 0.8, 0.3, 0.75), 1.6, true)
