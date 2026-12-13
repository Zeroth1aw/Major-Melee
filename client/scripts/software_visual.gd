class_name SoftwareVisual
extends Node2D
##
##
##
##   SoftwareVisual
##     ├─ Rig
##     │    ├─ Body（AnimatedSprite2D：idle/run/jump/fall/block/attack）
##
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

const REST_ANGLE := 0.42
const WINDUP_ANGLE := -1.40
const SLASH_ANGLE := 0.35
const FOLLOW_ANGLE := 0.60
const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

const REST_PIVOT := Vector2(6.0, -40.0)
const WINDUP_PIVOT := Vector2(13.2, -106.2)
const SLASH_PIVOT := Vector2(-2.0, -58.4)
const FOLLOW_PIVOT := Vector2(5.0, -40.0)

const BACK_POS := Vector2(-2.0, -76.0)
const BACK_ANGLE := 2.35

const SHIELD_POS := Vector2(26.0, -58.0)
const PIVOT_SCALE := 1.6
const BODY_STRETCHES := [0, 1, 2, 3, 3, 2, 1, 0]

const FLIP_TIME := 0.42
const FLIP_CENTER := Vector2(0.0, -52.0)
const SLASH_RADIUS := 62.0

var fighter: FighterReplica
var _facing := 1
var _current_anim := ""
var _time := 0.0
var _attack_time := -1.0
var _logical_angle := REST_ANGLE
var _flip_time := -1.0
var _last_jumps := 0
var _blocking := false
var _weapon_drawn := false

@onready var _rig: Node2D = $Rig
@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _pivot: Node2D = $Rig/SwordPivot
@onready var _back_pivot: Node2D = $Rig/BackSwordPivot
@onready var _shield: Sprite2D = $Shield
@onready var _gadget: SoftwareGadget = $Gadget


func bind_fighter(value: FighterReplica) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	var requested := anim
	var target := anim

	if requested == "skill" and fighter != null:
		var slot := fighter.get_skill_cast_slot()
		if slot == 0:
			target = "throw"
		else:
			target = "operate"
		if slot == 1:
			_gadget.show_gadget("keyboard", 0.8)
		elif slot == 2:
			_gadget.show_gadget("laptop", 8.0)

	if requested == "sit":
		target = "operate"
		_gadget.show_gadget("laptop", 8.0)

	if requested != "skill" and requested != "sit":
		_gadget.hide_gadget_if("laptop")

	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(target):
		target = "idle"

	_weapon_drawn = requested == "attack"
	_update_weapon()

	if requested == "attack":
		_attack_time = 0.0
		_stop_flip()
	else:
		_attack_time = -1.0

	_blocking = requested == "block"
	if _shield != null:
		_shield.visible = _blocking

	if requested == "idle" or requested == "run" or requested == "block":
		_stop_flip()

	if target == _current_anim and _body.is_playing():
		return
	_current_anim = target
	_body.play(target)


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _body != null:
		_body.flip_h = _facing < 0
	if _pivot != null:
		_pivot.scale.x = float(_facing)
		_pivot.position.x = REST_PIVOT.x * _facing
	if _back_pivot != null:
		_back_pivot.scale.x = float(_facing)
		_back_pivot.position.x = BACK_POS.x * _facing
		_back_pivot.rotation = BACK_ANGLE * float(_facing)
	if _shield != null:
		_shield.position.x = SHIELD_POS.x * _facing
		_shield.flip_h = _facing < 0


func _update_weapon() -> void:
	if _pivot != null:
		_pivot.visible = _weapon_drawn
	if _back_pivot != null:
		_back_pivot.visible = not _weapon_drawn


func _stop_flip() -> void:
	if _flip_time < 0.0:
		return
	_flip_time = -1.0
	_rig.rotation = 0.0
	_rig.position = Vector2.ZERO


func _mirror(p: Vector2) -> Vector2:
	return Vector2(p.x * _facing, p.y)


func _process(delta: float) -> void:
	if fighter != null and _body != null:
		fighter.align_action_sprite(_body)
	if _pivot == null or _body == null:
		return
	_time += delta

	var jumps := int(fighter.movement.jumps) if fighter != null else 0
	if jumps > _last_jumps:
		if jumps >= 2:
			_flip_time = 0.0
		_last_jumps = jumps
	elif jumps < _last_jumps:
		_last_jumps = jumps

	if _flip_time >= 0.0:
		_flip_time += delta
		var k := clampf(_flip_time / FLIP_TIME, 0.0, 1.0)
		var flip_angle := ease(k, 0.55) * TAU * _facing
		_rig.rotation = flip_angle
		_rig.position = FLIP_CENTER - FLIP_CENTER.rotated(flip_angle)
		_logical_angle = REST_ANGLE
		_pivot.rotation = REST_ANGLE * _facing
		if k >= 1.0:
			_stop_flip()
		queue_redraw()
		return

	var angle := REST_ANGLE
	var pivot_pos := _mirror(REST_PIVOT)
	var lean := 0.0
	var lunge := 0.0

	if _attack_time >= 0.0:
		_attack_time = fighter.get_attack_art_time() if fighter != null else _attack_time + delta
		var t := _attack_time
		var active_end := WINDUP_TIME + ACTIVE_TIME
		var total := active_end + RECOVERY_TIME
		if t < WINDUP_TIME:
			var k := t / WINDUP_TIME
			angle = lerpf(REST_ANGLE, WINDUP_ANGLE, ease(k, 0.4))
			pivot_pos = _mirror(REST_PIVOT).lerp(_mirror(WINDUP_PIVOT), ease(k, 0.4))
			lean = -0.12 * k
			lunge = -3.0 * k
		elif t < active_end:
			var k := (t - WINDUP_TIME) / ACTIVE_TIME
			angle = lerpf(WINDUP_ANGLE, SLASH_ANGLE, ease(k, 2.6))
			pivot_pos = _mirror(WINDUP_PIVOT).lerp(_mirror(SLASH_PIVOT), ease(k, 2.6))
			lean = -0.12 + 0.30 * k
			lunge = lerpf(-3.0, 10.0, k)
		elif t < total:
			var k := (t - active_end) / RECOVERY_TIME
			angle = lerpf(SLASH_ANGLE, FOLLOW_ANGLE, smoothstep(0.0, 1.0, k))
			pivot_pos = _mirror(SLASH_PIVOT).lerp(
				_mirror(FOLLOW_PIVOT), smoothstep(0.0, 1.0, k)
			)
			lean = 0.18 * (1.0 - k)
			lunge = 10.0 * (1.0 - k)
		else:
			_attack_time = -1.0
			_weapon_drawn = false
			_update_weapon()

	_logical_angle = angle
	_pivot.rotation = angle * _facing
	_pivot.position = pivot_pos
	_rig.rotation = lean * _facing
	_rig.position = Vector2(lunge * _facing, 0.0)

	queue_redraw()


func _draw() -> void:
	if _attack_time < WINDUP_TIME or _attack_time > WINDUP_TIME + ACTIVE_TIME:
		return
	var k := clampf((_attack_time - WINDUP_TIME) / ACTIVE_TIME, 0.0, 1.0)
	var center := _pivot.position + _rig.position
	var a0 := WINDUP_ANGLE
	var a1 := _logical_angle
	var lo := minf(a0, a1)
	var hi := maxf(a0, a1)
	if hi - lo < 0.08:
		return

	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var steps := 20
	for i in range(steps + 1):
		var a := lerpf(lo, hi, float(i) / steps)
		var dir := Vector2(cos(a), sin(a))
		if _facing < 0:
			dir.x = -dir.x
		outer.append(center + dir * SLASH_RADIUS)
		inner.append(center + dir * (SLASH_RADIUS - 16.0))
	var crescent := PackedVector2Array(outer)
	for i in range(inner.size() - 1, -1, -1):
		crescent.append(inner[i])
	draw_colored_polygon(
		crescent, Color(0.35, 0.95, 1.0, 0.32 * (1.0 - k * 0.4))
	)

	var line := Color(0.7, 1.0, 1.0, 0.9 * (1.0 - k * 0.5))
	if _facing >= 0:
		draw_arc(center, SLASH_RADIUS, lo, hi, 20, line, 5.0, true)
	else:
		draw_arc(center, SLASH_RADIUS, PI - hi, PI - lo, 20, line, 5.0, true)
