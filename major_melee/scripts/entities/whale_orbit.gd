class_name WhaleOrbit
extends ArenaEntity
## 海洋与水利 K：召唤鲸鱼绕着自己转圈。
##
## 规则：
##   - 生成后跟随施法者，几条鲸鱼沿固定半径绕圈游动（不画提示圈）
##   - 游到身边的敌人每隔一小段时间被击退 + 掉血
##   - 持续若干秒后消失

const WHALE_COUNT := 3
const ORBIT_RADIUS := 108.0
const ORBIT_SPEED := 2.2           # 弧度/秒
const HIT_RADIUS := 130.0          # 判定半径
const DAMAGE := 8.0
const HIT_INTERVAL := 0.55
const DURATION := 4.0

const BODY := Color(0.20, 0.42, 0.78)
const BELLY := Color(0.62, 0.82, 1.0)
const OUTLINE := Color(0.06, 0.14, 0.30)

var caster: Fighter
var _time := 0.0
var _duration := DURATION
var _hit_times: Dictionary = {}


func setup(fighter: Fighter, duration := DURATION) -> void:
	caster = fighter
	_duration = duration


func _ready() -> void:
	z_index = 8


func _physics_process(delta: float) -> void:
	_time += delta
	if caster != null and is_instance_valid(caster):
		global_position = caster.global_position
	_check_hits()
	queue_redraw()
	if _time >= _duration:
		queue_free()


func _check_hits() -> void:
	if caster == null or not is_instance_valid(caster):
		return
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var offset := target.global_position - global_position
		if offset.distance_to(Vector2(0.0, -40.0)) > HIT_RADIUS:
			continue
		var id := target.get_instance_id()
		var last := float(_hit_times.get(id, -999.0))
		if _time - last < HIT_INTERVAL:
			continue
		_hit_times[id] = _time
		var dir := 1.0 if offset.x >= 0.0 else -1.0
		target.take_damage(DAMAGE * _damage_scale(), caster, Vector2(dir * 300.0, -150.0))
		# 鲸鱼撞到人：对方短暂眩晕，技能随即结束
		target.apply_stun()
		queue_free()
		return


func _damage_scale() -> float:
	if caster != null and is_instance_valid(caster):
		return caster.get_damage_multiplier()
	return 1.0


func _draw() -> void:
	for i in WHALE_COUNT:
		var angle := _time * ORBIT_SPEED + TAU * float(i) / float(WHALE_COUNT)
		var bob := sin(_time * 2.6 + float(i) * 1.9) * 10.0
		var pos := Vector2(
			cos(angle) * ORBIT_RADIUS,
			-46.0 + sin(angle) * ORBIT_RADIUS * 0.55 + bob
		)
		# 鲸鱼朝向：沿运动切线方向，靠左右判断是否需要镜像
		var dir := 1.0 if sin(angle) < 0.0 else -1.0
		_draw_whale(pos, dir, float(i))


## 一只侧视的小蓝鲸：纺锤形身体 + 背鳍 + 胸鳍 + 尾鳍 + 喷水
func _draw_whale(pos: Vector2, dir: float, seed_idx: float) -> void:
	var scale_factor := 1.0 + 0.06 * sin(_time * 3.0 + seed_idx)
	var length := 27.0 * scale_factor
	var height := 7.5 * scale_factor

	# 身体：用参数化纺锤形轮廓（不会自交），头圆尾细
	var body := PackedVector2Array()
	var steps := 24
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var taper := 0.45 + 0.55 * (0.5 + 0.5 * cos(a))   # 尾部收细
		var x := cos(a) * length * dir
		var y := sin(a) * height * taper
		body.append(pos + Vector2(x, y))
	draw_colored_polygon(body, BODY)
	draw_polyline(body, OUTLINE, 1.0, true)

	# 腹部亮色（用较亮的细线沿腹侧勾一条，避免再叠一个多边形）
	var belly := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var taper := 0.45 + 0.55 * (0.5 + 0.5 * cos(a))
		belly.append(pos + Vector2(cos(a) * length * 0.78 * dir, 3.0 + sin(a) * height * taper * 0.45))
	draw_polyline(belly, BELLY, 3.0, true)

	# 背鳍
	var top := pos + Vector2(-2.0 * dir, -height * 0.85)
	draw_colored_polygon(
		PackedVector2Array([top + Vector2(5.0 * dir, 0.0), top + Vector2(-2.0 * dir, -7.0),
				top + Vector2(-5.0 * dir, 1.0)]),
		BODY
	)
	# 胸鳍
	draw_line(pos + Vector2(2.0 * dir, 2.0), pos + Vector2(-3.0 * dir, 8.0), BODY, 3.0, true)
	# 尾鳍：两瓣
	var tail := pos + Vector2(-length * dir, 0.0)
	draw_colored_polygon(
		PackedVector2Array([tail, tail + Vector2(-8.0 * dir, -8.0), tail + Vector2(-2.0 * dir, -1.0)]),
		BODY
	)
	draw_colored_polygon(
		PackedVector2Array([tail, tail + Vector2(-8.0 * dir, 7.0), tail + Vector2(-2.0 * dir, 1.0)]),
		BODY
	)
	# 眼睛
	draw_circle(pos + Vector2(length * 0.62 * dir, -1.0), 1.6, OUTLINE)

	# 喷水（从头顶喷出的小水柱）
	var spray_h := 6.0 + 4.0 * absf(sin(_time * 2.2 + seed_idx))
	var spout := pos + Vector2(length * 0.25 * dir, -height)
	draw_line(spout, spout + Vector2(0.0, -spray_h), Color(0.85, 0.95, 1.0, 0.75), 1.4, true)
	draw_circle(spout + Vector2(0.0, -spray_h), 2.0, Color(0.9, 0.97, 1.0, 0.7))


func capture_view() -> Array:
	return [_time, _duration]


func apply_view(values: Array) -> void:
	_time = values[0]
	_duration = values[1]
