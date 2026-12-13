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
@onready var _match_sync: Node = get_node("/root/MatchSync")
var _axis := 0.0
var _held := 0
var _pressed := 0
var _sequence := 0
var _last_update := 0


func _ready() -> void:
	process_physics_priority = -100


func _physics_process(_delta: float) -> void:
	if fighter.data == null or fighter.is_dead:
		return
	var online := NetworkManager.is_online()
	if online and MatchSession.phase != MatchSession.Phase.PLAYING:
		return
	if not online or NetworkManager.local_side == fighter.player_index:
		var prefix := "p1_" if online else "p%d_" % fighter.player_index
		var axis := Input.get_axis(prefix + "left", prefix + "right")
		var held := int(Input.is_action_pressed(prefix + "attack")) | (int(Input.is_action_pressed(prefix + "block")) << 1)
		var pressed := 0
		for i in ACTIONS.size():
			var action: String = ACTIONS[i] if ACTIONS[i] == "toggle_code_blade" else prefix + ACTIONS[i]
			if Input.is_action_just_pressed(action):
				pressed |= 1 << i
		if online and not NetworkManager.is_server():
			_sequence += 1
			if pressed:
				_match_sync.rpc_id(1, &"buttons", MatchSession.round_id, _sequence, axis, held, pressed)
			else:
				_match_sync.rpc_id(1, &"motion", MatchSession.round_id, _sequence, axis, held)
			return
		_axis = axis
		_held = held
		_pressed = pressed
	elif not NetworkManager.is_server():
		return
	elif Time.get_ticks_msec() - _last_update > STALE_MS:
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
	_pressed |= pressed
