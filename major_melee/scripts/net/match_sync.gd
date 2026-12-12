extends Node

const ENTITY_BATCH_BYTES := 1100
var _snapshot_hz := clampf(float(ProjectSettings.get_setting("network/major_melee/snapshot_hz", 30.0)), 1.0, 60.0)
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

var _fighters: Array[Fighter]
var _views: Dictionary[int, ArenaEntity] = {}
var _elapsed := 0.0


func setup(fighters: Array[Fighter]) -> void:
	_fighters = fighters
	get_tree().current_scene.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)
	process_physics_priority = 100
	for fighter in fighters:
		fighter.is_network_remote = NetworkManager.is_online() and not NetworkManager.is_server()
		if not fighter.is_network_remote:
			fighter.effect_requested.connect(effect)
			fighter.skill_activated.connect(_on_cast.bind(fighter.player_index))


func _clear() -> void:
	_fighters = []
	_views.clear()
	_elapsed = 0.0


func _playing(epoch: int) -> bool:
	return epoch == MatchSession.round_id and MatchSession.phase == MatchSession.Phase.PLAYING and _fighters.size() == 2


@rpc("any_peer", "unreliable_ordered")
func motion(epoch: int, sequence: int, axis: float, held: int) -> void:
	_receive(epoch, sequence, axis, held, 0)


@rpc("any_peer", "reliable")
func buttons(epoch: int, sequence: int, axis: float, held: int, pressed: int) -> void:
	_receive(epoch, sequence, axis, held, pressed)


func _receive(epoch: int, sequence: int, axis: float, held: int, pressed: int) -> void:
	if not NetworkManager.is_server() or not _playing(epoch):
		return
	var side := NetworkManager.side_for(multiplayer.get_remote_sender_id())
	if side == 0:
		return
	var input: NetworkInput = _fighters[side - 1].get_node("NetworkInput")
	input.receive(sequence, axis, held, pressed)


func _on_cast(slot: int, _name: String, side: int) -> void:
	AudioManager.play("skill_cast")
	if NetworkManager.is_server():
		_cast.rpc(MatchSession.round_id, side, slot)


@rpc("authority", "reliable")
func _cast(epoch: int, side: int, slot: int) -> void:
	if not _playing(epoch):
		return
	var fighter := _fighters[side - 1]
	fighter.skill_activated.emit(slot, fighter.skill_name(slot))
	AudioManager.play("skill_cast")


func effect(event: String) -> void:
	if NetworkManager.is_server():
		_present.rpc(MatchSession.round_id, event)
	else:
		_present(MatchSession.round_id, event)


@rpc("authority", "call_local", "reliable")
func _present(epoch: int, event: String) -> void:
	if NetworkManager.dedicated or epoch != MatchSession.round_id or _fighters.is_empty():
		return
	if event == "emp":
		var layer := CanvasLayer.new()
		layer.layer = 2
		layer.add_child(EmpOverlay.new())
		get_tree().current_scene.add_child(layer)
	else:
		AudioManager.play(event)


func capture_fighters() -> Array:
	return [_fighters[0].get_network_snapshot(), _fighters[1].get_network_snapshot()]


func apply_fighters(states: Array, final := false) -> void:
	for i in _fighters.size():
		_fighters[i].apply_network_snapshot(states[i], final)


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_server() or not _playing(MatchSession.round_id):
		return
	_elapsed += delta
	if _elapsed < 1.0 / _snapshot_hz:
		return
	_elapsed = fmod(_elapsed, 1.0 / _snapshot_hz)
	var ids := PackedInt64Array()
	var batch := []
	var size := 0
	for entity: ArenaEntity in get_tree().get_nodes_in_group("replicated_entities"):
		if entity.is_queued_for_deletion():
			continue
		var id := entity.get_instance_id()
		ids.append(id)
		var entry := [id, entity.get_script().get_global_name(), entity.global_position, entity.capture_view()]
		var bytes := var_to_bytes(entry).size()
		if size + bytes > ENTITY_BATCH_BYTES and not batch.is_empty():
			_entities.rpc(MatchSession.round_id, batch)
			batch = []
			size = 0
		batch.append(entry)
		size += bytes
	if not batch.is_empty():
		_entities.rpc(MatchSession.round_id, batch)
	_snapshot.rpc(MatchSession.round_id, capture_fighters(), ids)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(epoch: int, fighters: Array, ids: PackedInt64Array) -> void:
	if not _playing(epoch):
		return
	apply_fighters(fighters)
	for id in _views.keys():
		if not ids.has(id):
			_views[id].queue_free()
			_views.erase(id)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _entities(epoch: int, entities: Array) -> void:
	if not _playing(epoch):
		return
	for entry in entities:
		var id: int = entry[0]
		var view: ArenaEntity = _views.get(id)
		if view == null:
			var script: Script = ENTITY_SCRIPTS.get(entry[1])
			if script == null:
				continue
			view = script.new()
			_views[id] = view
		# Apply direction before sprite setup in _ready.
		view.apply_view(entry[3])
		if not view.is_inside_tree():
			get_tree().current_scene.add_child(view)
			view.set_physics_process(false)
		view.global_position = entry[2]
		view.queue_redraw()
