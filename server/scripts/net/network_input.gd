class_name NetworkInput
extends Node
## Only the authority interprets raw buttons, including reversed controls.
## Held state is replaceable. Press edges must survive loss and reordering.

const ATTACK := 1
const BLOCK := 2
const JUMP := 4
const STUN := 8
const BLADE := 16
const FIRST_SKILL := 32
const ACTIONS := ["attack", "block", "jump", "stun", "toggle_code_blade", "skill1", "skill2", "skill3"]
const STALE_MS := 300

@onready var fighter := get_parent() as Fighter
var _axis := 0.0
var _held := 0
var _pressed := 0
var _sequence := 0
var _last_edge := 0
var _last_update := 0


func _ready() -> void:
	process_physics_priority = -100


func _physics_process(_delta: float) -> void:
	if fighter.is_dead:
		return
	if Time.get_ticks_msec() - _last_update > STALE_MS:
		_axis = 0.0
		_held = 0
	_apply()
	_pressed = 0


func _apply() -> void:
	var reversed := fighter.is_bugged()
	fighter.set_move_axis(-_axis if reversed else _axis)
	fighter.set_blocking((_held & (ATTACK if reversed else BLOCK)) != 0)
	if _pressed & JUMP:
		fighter.request_jump()
	if _pressed & (BLOCK if reversed else ATTACK):
		fighter.request_attack()
	if _pressed & STUN:
		fighter.request_stun_shot()
	for slot in 3:
		if _pressed & (FIRST_SKILL << slot):
			fighter.request_skill(slot)
			break
	if _pressed & BLADE and fighter.uses_code_blade():
		fighter.toggle_code_blade()


func receive(sequence: int, axis: float, held: int, pressed: int) -> void:
	if not is_finite(axis) or absf(axis) > 1.0 or held & ~3 or pressed & ~255 or sequence <= 0:
		return
	# A reliable edge may arrive after newer motion. Keep the edge only.
	if sequence > _sequence:
		_sequence = sequence
		_axis = axis
		_held = held
		_last_update = Time.get_ticks_msec()
	if pressed and sequence > _last_edge:
		_last_edge = sequence
		_pressed |= pressed
