class_name ArenaView
extends Node2D

const FIGHTER := preload("res://scenes/fighter.tscn")
const STAGE := preload("res://scripts/world/stage.gd")
const HUD := preload("res://scripts/ui/hud.gd")
const ENTITY_SCRIPTS := {
	"BugProjectile": preload("res://scripts/entities/bug_projectile.gd"),
	"DynamiteProjectile": preload("res://scripts/entities/dynamite.gd"),
	"SigmaProjectile": preload("res://scripts/entities/sigma_projectile.gd"),
	"Truck": preload("res://scripts/entities/truck.gd"),
	"TsunamiWave": preload("res://scripts/entities/tsunami_wave.gd"),
	"WaterBall": preload("res://scripts/entities/water_ball.gd"),
	"WhaleOrbit": preload("res://scripts/entities/whale_orbit.gd"),
	"TowerCrane": preload("res://scripts/world/tower_crane.gd"),
	"ConstructionWorker": preload("res://scripts/world/worker.gd"),
	"CodeRain": preload("res://scripts/skills/software/code_rain.gd"),
	"Jammer": preload("res://scripts/skills/electronic/jammer.gd"),
}
const ACTIONS := ["attack", "block", "jump", "stun", "toggle_code_blade", "skill1", "skill2", "skill3"]

var fighters: Dictionary[int, FighterReplica] = {}
var match_id: int
var playing := false
var _local_players := 1
var _sequence := 0
var _tick := 0
var _entities: Dictionary[int, Node2D] = {}


func setup(id: int, roster: Array, local_player_ids: PackedInt64Array) -> void:
	match_id = id
	_local_players = local_player_ids.size()
	var stage := STAGE.new()
	stage.z_index = -10
	add_child(stage)
	for index in roster.size():
		var info: Dictionary = roster[index]
		var fighter := FIGHTER.instantiate() as FighterReplica
		fighter.local_slot = local_player_ids.find(info.player_id) + 1
		fighter.player_slot = index + 1
		fighter.scale = Vector2(1.25, 1.25)
		add_child(fighter)
		fighter.setup(info)
		fighter.add_to_group("fighters")
		fighters[info.player_id] = fighter
	var hud := HUD.new()
	hud.same_screen = _local_players == 2
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Gateway.framed.connect(_on_frame)


func _physics_process(_delta: float) -> void:
	if not playing:
		return
	_sequence += 1
	_send_input("p1_", 0)
	if _local_players == 2:
		_send_input("p2_", Gateway.SECOND_LOCAL_SEAT)


func _send_input(prefix: String, seat_flag: int) -> void:
	var axis := Input.get_axis(prefix + "left", prefix + "right")
	var held := seat_flag | int(Input.is_action_pressed(prefix + "attack"))
	held |= int(Input.is_action_pressed(prefix + "block")) << 1
	var pressed := 0
	for i in ACTIONS.size():
		var action: String = ACTIONS[i] if i == 4 else prefix + ACTIONS[i]
		if Input.is_action_just_pressed(action):
			pressed |= 1 << i
	if pressed:
		Gateway.buttons.rpc_id(Gateway.AUTHORITY, match_id, _sequence, axis, held, pressed)
	else:
		Gateway.motion.rpc_id(Gateway.AUTHORITY, match_id, _sequence, axis, held)


func _on_frame(id: int, tick: int, states: Array, entities: Array, active_ids: PackedInt64Array) -> void:
	if id != match_id or not playing or tick < _tick:
		return
	_tick = tick
	for entry: Array in entities:
		var entity_id: int = entry[0]
		var view := _entities.get(entity_id) as Node2D
		if not view:
			var script: Script = ENTITY_SCRIPTS.get(entry[1])
			if not script:
				continue
			view = script.new()
			_entities[entity_id] = view
		view.apply_view(entry[3])
		if not view.is_inside_tree():
			add_child(view)
		view.position = entry[2]
		view.queue_redraw()
	if states.is_empty():
		return
	_apply_fighters(states, false)
	for entity_id: int in _entities.keys():
		if not active_ids.has(entity_id):
			_entities[entity_id].queue_free()
			_entities.erase(entity_id)


func _apply_fighters(states: Array, final: bool) -> void:
	for entry: Array in states:
		var fighter := fighters.get(int(entry[0])) as FighterReplica
		if fighter:
			fighter.apply_network_snapshot(entry[1], final, _tick)


func finish(states: Array) -> void:
	playing = false
	_apply_fighters(states, true)


func effect(event: String) -> void:
	if event == "emp":
		var layer := CanvasLayer.new()
		layer.layer = 2
		add_child(layer)
		layer.add_child(EmpOverlay.new())
	else:
		AudioManager.play(event)
