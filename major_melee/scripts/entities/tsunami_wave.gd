class_name TsunamiWave
extends ArenaEntity
## 海洋与水利 J：从角色一直延展到地图末端的正弦波。
##
## 规则：
##   - 施法瞬间从角色脚下开始，快速向面朝方向铺开，直到地图边缘
##   - 波形是一条横向的正弦水带，浪头随时间起伏
##   - 水带覆盖范围内的敌人：造成一次伤害，并被一路冲到地图边缘
##   - 铺满后维持一会儿就消失

const EXTEND_SPEED := 1500.0   # 波形铺开速度（像素/秒）
const HOLD_TIME := 0.75        # 铺满后维持多久
const FADE_TIME := 0.25        # 消退时间
const DAMAGE := 10.0           # 命中伤害
const WAVE_RANGE := 520.0      # 延伸长度（不再铺满整张地图）
const BASE_HEIGHT := 58.0      # 水墙基础高度（水面顶到地面的起点）
const WAVE_AMPLITUDE := 16.0   # 正弦振幅
const WAVE_LENGTH := 96.0      # 正弦波长
const PUSH_SPEED := 640.0      # 把敌人推向边缘的速度
const EDGE_LEFT := 42.0
const EDGE_RIGHT := 1238.0

var caster: Fighter
var direction := 1
var damage := DAMAGE

var _time := 0.0
var _progress := 0.0        # 已铺开的长度
var _total := 0.0           # 需要铺开的长度
var _hold := 0.0
var _fading := -1.0
var _hit: Array[int] = []
var _pushing: Array[Fighter] = []


func setup(fighter: Fighter, dir: int) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1


func _ready() -> void:
	z_index = 12


func _physics_process(delta: float) -> void:
	_time += delta

	if _total <= 0.0:
		var x := global_position.x
		var to_edge := (EDGE_RIGHT - x) if direction > 0 else (x - EDGE_LEFT)
		_total = minf(WAVE_RANGE, maxf(to_edge, 60.0))

	if _fading >= 0.0:
		_fading += delta
		if _fading >= FADE_TIME:
			queue_free()
			return
	else:
		_progress = minf(_progress + EXTEND_SPEED * delta, _total)
		if _progress >= _total:
			_hold += delta
			if _hold >= HOLD_TIME:
				_fading = 0.0

	_apply_hits(delta)
	queue_redraw()


## 命中：伤害只结算一次；推力每帧都在给，直到敌人被推到边缘
func _apply_hits(delta: float) -> void:
	var dir := float(direction)
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var offset := (target.global_position + Vector2(0.0, -40.0)) - global_position
		var along := offset.x * dir
		if along < -10.0 or along > _progress:
			continue
		# 水墙从地面一直涌到头顶：只要站在水带里就算命中
		if offset.y < -BASE_HEIGHT - WAVE_AMPLITUDE or offset.y > 20.0:
			continue
		var id := target.get_instance_id()
		if not _hit.has(id):
			_hit.append(id)
			_pushing.append(target)
			var dmg := damage
			if caster != null and is_instance_valid(caster):
				dmg *= caster.get_damage_multiplier()
			target.take_damage(dmg, caster, Vector2(dir * 260.0, -120.0))
			target.apply_wet()

	for i in range(_pushing.size() - 1, -1, -1):
		var target := _pushing[i]
		if target == null or not is_instance_valid(target) or target.is_dead:
			_pushing.remove_at(i)
			continue
		var limit := (EDGE_RIGHT - 22.0) if direction > 0 else (EDGE_LEFT + 22.0)
		var nx := target.global_position.x + dir * PUSH_SPEED * delta
		if direction > 0:
			target.global_position.x = minf(nx, limit)
		else:
			target.global_position.x = maxf(nx, limit)
		target.velocity.x = dir * PUSH_SPEED * 0.35
		if absf(target.global_position.x - limit) < 2.0:
			_pushing.remove_at(i)


func _draw() -> void:
	var dir := float(direction)
	var alpha := 1.0
	if _fading >= 0.0:
		alpha = 1.0 - clampf(_fading / FADE_TIME, 0.0, 1.0)

	# 水墙：每一列都从地面（y=0）一直画到正弦水面，保证「到地面都有水」
	for layer in 3:
		var t := float(layer) / 2.0
		var color := Color(0.16 + 0.24 * t, 0.52 + 0.26 * t, 0.95, (0.85 - 0.2 * t) * alpha)
		var height_scale := 1.0 - 0.18 * t
		var amp := WAVE_AMPLITUDE * (1.0 - 0.25 * t)
		var steps := int(maxf(_progress / 5.0, 10.0))
		for i in range(steps + 1):
			var k := float(i) / float(steps)
			var x := dir * _progress * k
			var phase := (x / WAVE_LENGTH) - _time * 7.0
			var top_y := -(BASE_HEIGHT * height_scale + sin(phase) * amp)
			draw_rect(Rect2(x - 6.0, top_y, 12.0, -top_y), color, true)

	# 水面高光线（沿正弦曲线）
	var crest := PackedVector2Array()
	var steps_line := 48
	for i in range(steps_line + 1):
		var k := float(i) / float(steps_line)
		var x := dir * _progress * k
		var phase := (x / WAVE_LENGTH) - _time * 7.0
		crest.append(Vector2(x, -(BASE_HEIGHT + sin(phase) * WAVE_AMPLITUDE)))
	draw_polyline(crest, Color(0.9, 0.97, 1.0, 0.9 * alpha), 2.0, true)

	# 波峰泡沫
	for i in 26:
		var k := float(i) / 25.0
		var x := dir * _progress * k
		var phase := (x / WAVE_LENGTH) - _time * 7.0
		if sin(phase) < 0.45:
			continue
		var y := -(BASE_HEIGHT + sin(phase) * WAVE_AMPLITUDE) - 2.0
		var r := 2.0 + 1.6 * (0.5 + 0.5 * sin(phase * 2.0 + _time * 5.0))
		draw_circle(Vector2(x, y), r, Color(0.95, 0.98, 1.0, 0.85 * alpha))

	# 前缘：一道竖直的浪头（同样从地面竖起）
	var front := Vector2(dir * _progress, 0.0)
	draw_line(front + Vector2(0.0, -(BASE_HEIGHT + WAVE_AMPLITUDE)), front,
			Color(0.9, 0.97, 1.0, 0.8 * alpha), 4.0, true)
	draw_circle(front + Vector2(0.0, -(BASE_HEIGHT + WAVE_AMPLITUDE)), 6.0,
			Color(0.95, 0.98, 1.0, 0.6 * alpha))


func capture_view() -> Array:
	return [direction, _time, _progress, _total, _hold, _fading]


func apply_view(values: Array) -> void:
	direction = values[0]
	_time = values[1]
	_progress = values[2]
	_total = values[3]
	_hold = values[4]
	_fading = values[5]
