class_name SkillGhost
extends Node2D
##

const GHOST_ALPHA := 0.55
const SKILL_ANIM := "skill"
const OPERATE_ANIM := "sit"

var _fighter: FighterReplica
var _keys: Array[StringName] = []
var _layers: Dictionary = {}
var _last_state := -1
var _last_facing := 0


func setup(fighter: FighterReplica, keys: Array[StringName]) -> void:
	_fighter = fighter
	_keys = keys
	z_index = 2
	visible = false


func _process(_delta: float) -> void:
	if _fighter == null or _fighter.data == null:
		visible = false
		return
	var slot := _fighter.get_skill_cast_slot()
	var active: bool = slot >= 0 and slot < 3 \
		and (_fighter.state == FighterReplica.State.SKILL or _fighter.state == FighterReplica.State.OPERATE)
	var red_slot := _find_slot(&"traffic_0")
	var red_ghost := false
	if not active and red_slot >= 0 and _fighter.is_red_light_active():
		slot = red_slot
		active = true
		red_ghost = true
	if not active:
		visible = false
		_last_state = -1
		return

	visible = true
	modulate = Color(1, 1, 1, GHOST_ALPHA)
	for other_slot in _layers:
		var other: Node = _layers[other_slot]
		other.visible = other_slot == slot
	var layer := _get_layer(slot)
	if layer == null:
		return
	layer.visible = true
	if _last_facing != _fighter.facing:
		_last_facing = _fighter.facing
		if layer.has_method("set_facing"):
			layer.set_facing(_fighter.facing)
	if not red_ghost and _last_state != int(_fighter.state):
		_last_state = int(_fighter.state)
		var anim := OPERATE_ANIM if _fighter.state == FighterReplica.State.OPERATE else SKILL_ANIM
		if layer.has_method("play_anim"):
			layer.play_anim(anim)


func _find_slot(key: StringName) -> int:
	for i in _keys.size():
		if _keys[i] == key:
			return i
	return -1


func _get_layer(slot: int) -> Node:
	if _layers.has(slot):
		return _layers[slot]
	var key := _keys[slot]
	var char_id := StringName(String(key).rstrip("0123456789").trim_suffix("_"))
	var scene: PackedScene = FighterView.CHARACTER_VISUAL_SCENES.get(char_id)
	if scene == null:
		return null
	var layer := scene.instantiate()
	add_child(layer)
	if layer.has_method("bind_fighter"):
		layer.bind_fighter(_fighter)
	if layer.has_method("set_facing"):
		layer.set_facing(_fighter.facing)
	_layers[slot] = layer
	return layer
