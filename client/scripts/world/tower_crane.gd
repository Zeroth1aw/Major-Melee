class_name TowerCrane
extends Node2D
##
##

const HEIGHT := 260.0
const MAX_HP := 80.0
const ARM_LENGTH := 190.0
const COUNTER_LENGTH := 55.0
const ARM_AIM_LIMIT := PI / 3
const ARM_AIM_SPEED := 1.6
const CHAIN_LENGTH := 30.0
const HOOK_SPEED := 450.0
const HOOK_MAX_REACH := 700.0
const HOOK_RELAUNCH_CD := 1.0
const GROUND_Y := 640.0
const WALL_LEFT := 40.0
const WALL_RIGHT := 1240.0
const ARM_ROTATE_SPEED := 0.75
const SWING_AMPLITUDE := 0.6
const SWING_SPEED := 2.4
const CARRY_STUN := 4.0
const COLLAPSE_TIME := 0.9
const LIFETIME := 20.0

enum HookState { SWING, EXTEND, RETRACT_EMPTY, RETRACT_CARRY }

var hp := MAX_HP

var _time := 0.0
var _lifetime := LIFETIME
var _arm_aim := 0.0
var _aim_axis := 0.0
var _collapsing := false
var _collapse_time := 0.0
var _hit_flash := 0.0

var _hook_state: HookState = HookState.SWING
var _hook_dir := Vector2(0.0, 1.0)
var _hook_len := CHAIN_LENGTH
var _relaunch_cd := 0.0


func _ready() -> void:
	z_index = -3

func _local_arm_tip() -> Vector2:
	return Vector2(0.0, -HEIGHT - 6.0) + Vector2(
		sin(_arm_aim) * ARM_LENGTH,
		-cos(_arm_aim) * 8.0
	)

func _swing_dir() -> Vector2:
	var swing := sin(_time * SWING_SPEED) * SWING_AMPLITUDE
	return Vector2(sin(swing), cos(swing))

func _local_hook_position() -> Vector2:
	var tip := _local_arm_tip()
	if _hook_state == HookState.SWING:
		return tip + _swing_dir() * CHAIN_LENGTH
	return tip + _hook_dir * _hook_len

func _draw() -> void:
	var fall_angle := 0.0
	if _collapsing:
		var t := clampf(_collapse_time / COLLAPSE_TIME, 0.0, 1.0)
		fall_angle = t * t * 1.25

	draw_set_transform(Vector2.ZERO, fall_angle, Vector2.ONE)
	_draw_tower()
	_draw_arm_and_hook()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _collapsing:
		_draw_hp_bar()

func _draw_tower() -> void:
	var steel := Color("#d9a13b")
	if _hit_flash > 0.0:
		steel = Color.WHITE

	draw_line(Vector2(-16.0, 0.0), Vector2(-9.0, -HEIGHT), steel, 5.0, true)
	draw_line(Vector2(16.0, 0.0), Vector2(9.0, -HEIGHT), steel, 5.0, true)

	var sections := 7
	for i in range(1, sections + 1):
		var t := float(i) / float(sections)
		var prev_t := float(i - 1) / float(sections)
		var half := lerpf(16.0, 9.0, t)
		var prev_half := lerpf(16.0, 9.0, prev_t)
		var y := -HEIGHT * t
		var prev_y := -HEIGHT * prev_t
		draw_line(Vector2(-half, y), Vector2(half, y), Color("#b8832c"), 2.0, true)
		draw_line(Vector2(-prev_half, prev_y), Vector2(half, y), Color("#8a6b3a"), 1.5, true)
		draw_line(Vector2(prev_half, prev_y), Vector2(-half, y), Color("#8a6b3a"), 1.5, true)

	draw_rect(Rect2(-22.0, -HEIGHT - 6.0, 44.0, 7.0), Color("#e8c46a"), true)
	draw_rect(Rect2(-14.0, -HEIGHT - 22.0, 28.0, 17.0), Color("#2d3440"), true)
	draw_rect(Rect2(-14.0, -HEIGHT - 22.0, 28.0, 5.0), Color("#9fd0ff"), true)

func _draw_arm_and_hook() -> void:
	var steel := Color("#d9a13b")
	if _hit_flash > 0.0:
		steel = Color.WHITE

	var top := Vector2(0.0, -HEIGHT - 12.0)
	var tip := _local_arm_tip()

	draw_line(top, tip, steel, 5.0, true)
	draw_line(top + Vector2(0.0, 6.0), tip + Vector2(0.0, 3.0), Color("#b8832c"), 2.0, true)
	for i in range(1, 6):
		var t := float(i) / 6.0
		var p := top.lerp(tip, t)
		draw_line(p, p + Vector2(0.0, 6.0), Color("#8a6b3a"), 1.5, true)

	var counter := top - Vector2(sin(_arm_aim) * COUNTER_LENGTH, 8.0)
	draw_line(top, counter, steel, 4.0, true)
	draw_rect(Rect2(counter - Vector2(10.0, 6.0), Vector2(20.0, 12.0)), Color("#7a5a2a"), true)

	var hook := _local_hook_position()
	draw_line(tip, hook, Color("#9aa3ad"), 2.0, true)
	var hook_color := Color("#e0b34a") if _hook_state != HookState.SWING else Color("#454b55")
	draw_circle(hook, 7.0, hook_color)
	for side in [-1.0, 1.0]:
		var claw_dir := _hook_dir.rotated(side * 0.55) if _hook_state != HookState.SWING \
				else Vector2(side * 0.45, 0.9)
		draw_line(hook, hook + claw_dir * 10.0, hook_color, 3.0, true)

func _draw_hp_bar() -> void:
	var bar_w := 90.0
	var y := -HEIGHT - 132.0
	draw_rect(Rect2(-bar_w * 0.5, y, bar_w, 8.0), Color(0.0, 0.0, 0.0, 0.65), true)
	draw_rect(
		Rect2(-bar_w * 0.5 + 1.0, y + 1.0, (bar_w - 2.0) * hp / MAX_HP, 6.0),
		Color("#5ee08a"), true
	)

func apply_view(values: Array) -> void:
	hp = values[0]
	_time = values[1]
	_lifetime = values[2]
	_arm_aim = values[3]
	_collapsing = values[4]
	_collapse_time = values[5]
	_hit_flash = values[6]
	_hook_state = values[7]
	_hook_dir = values[8]
	_hook_len = values[9]
	_relaunch_cd = values[10]
