class_name MatchSync
extends Node
## 联机对局同步器：服务器广播快照（角色状态 + 实体列表），客户端应用快照并复制实体为远程视图。
## 作为 main.tscn 的子节点存在，集中所有联机同步逻辑；main.gd 只需调用 setup()。

const GameState = preload("res://scripts/core/game_state.gd")

# 联机实体：类型名 → 脚本（服务器生成实体后，客户端用它实例化「远程视图」）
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
	"EmpOverlay": preload("res://scripts/skills/electronic/emp_overlay.gd"),
}

var _fighters: Array[Fighter] = []
var _is_networked := false
var _is_server := false
var _snapshot_hz := 30.0
var _snapshot_accum := 0.0
var _snapshot_logged := false
var _snapshot_received := false
var _remote_entities: Dictionary = {}


## 由 main.gd 在对局开始前调用（deferred，兼容命令行 --server 直连场景）。
func setup(fighters: Array[Fighter]) -> void:
	_fighters = fighters
	_is_networked = NetworkManager.is_online()
	if not _is_networked:
		return
	_is_server = NetworkManager.is_server()
	_snapshot_hz = _cfg_number("gameplay", "snapshot_hz", 30.0)
	if not _is_server:
		# 客户端：两个 Fighter 都是远端视图，由服务器快照驱动
		for fighter in _fighters:
			fighter.is_network_remote = true


func _physics_process(delta: float) -> void:
	# 服务器：按固定频率广播快照
	if not _is_networked or not _is_server:
		return
	_snapshot_accum += delta
	if _snapshot_accum >= 1.0 / _snapshot_hz:
		_snapshot_accum = 0.0
		_broadcast_snapshot()


func _broadcast_snapshot() -> void:
	if not _snapshot_logged:
		_snapshot_logged = true
		print("[NET] SERVER_SNAPSHOTS_STARTED")
	var snap: Array = []
	for fighter in _fighters:
		snap.append(fighter.get_network_snapshot())
	# 实体：扫描 main 的直接子节点，按脚本身份识别类型
	var entities: Array = []
	for child in get_parent().get_children():
		var type := _entity_type(child)
		if type == "":
			continue
		entities.append({
			"id": child.get_instance_id(),
			"type": type,
			"px": child.global_position.x, "py": child.global_position.y,
			"dir": _entity_dir(child),
		})
	_net_snapshot.rpc(snap, entities)


@rpc("authority", "call_remote", "unreliable_ordered")
func _net_snapshot(snapshot: Array, entities: Array) -> void:
	if _is_server:
		return
	if not _snapshot_received:
		_snapshot_received = true
		print("[NET] CLIENT_SNAPSHOTS_RECEIVED")
	for i in mini(snapshot.size(), _fighters.size()):
		_fighters[i].apply_network_snapshot(snapshot[i])
	_sync_entities(entities)


## 客户端：根据快照里的实体列表，生成/更新/释放远程视图。
func _sync_entities(entities: Array) -> void:
	var seen: Dictionary = {}
	for entry in entities:
		var id := int(entry.get("id", 0))
		seen[id] = true
		var e = _remote_entities.get(id)
		if e == null or not is_instance_valid(e):
			e = _spawn_remote_entity(
				String(entry.get("type", "")),
				Vector2(float(entry.get("px", 0.0)), float(entry.get("py", 0.0))),
				int(entry.get("dir", 1))
			)
			if e != null:
				add_child(e)
				_remote_entities[id] = e
		else:
			e.global_position = Vector2(float(entry.get("px", 0.0)), float(entry.get("py", 0.0)))
	var to_free: Array = []
	for id in _remote_entities.keys():
		if not seen.has(id):
			to_free.append(id)
	for id in to_free:
		var e = _remote_entities[id]
		if is_instance_valid(e):
			e.queue_free()
		_remote_entities.erase(id)


## 客户端：按类型实例化一个「远程视图」实体（只渲染、不模拟）。
func _spawn_remote_entity(type: String, pos: Vector2, dir: int) -> Node:
	var script = ENTITY_SCRIPTS.get(type)
	if script == null:
		return null
	var e = script.new()
	e.process_mode = Node.PROCESS_MODE_DISABLED  # 不模拟（不移动/不碰撞），只渲染 + 同步位置
	if e.get("direction") != null:
		e.set("direction", dir)
	if e.get("facing") != null:
		e.set("facing", dir)
	e.global_position = pos
	return e


## 服务器：读实体朝向（direction 或 facing，都没有则 1）。
func _entity_dir(e: Node) -> int:
	var d = e.get("direction")
	if d is int:
		return int(d)
	var f = e.get("facing")
	if f is int:
		return int(f)
	return 1


## 服务器：判断节点是否是可同步实体，返回其类型名（不是则空串）。
func _entity_type(child: Node) -> String:
	var script = child.get_script()
	if script == null:
		return ""
	for type in ENTITY_SCRIPTS:
		if ENTITY_SCRIPTS[type] == script:
			return type
	return ""


func _cfg_number(section: String, key: String, fallback: float) -> float:
	var config := get_node_or_null("/root/LanConfig")
	if config == null:
		return fallback
	return config.get_number(section, key, fallback)


# ============================================================================
# 重新开始 / 返回标题（联机同步，仅房主可发起）
# ============================================================================

func is_networked() -> bool:
	return _is_networked


func is_server() -> bool:
	return _is_server


## 房主点击「直接重新开始」：广播重启，两端一起重载对战场景。
func request_restart() -> void:
	if _is_server:
		_restart.rpc()


## 房主点击「返回标题界面」：广播回标题，两端一起断开并回标题。
func request_return_to_title() -> void:
	if _is_server:
		_return_to_title.rpc()


@rpc("authority", "call_local", "reliable")
func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


@rpc("authority", "call_local", "reliable")
func _return_to_title() -> void:
	NetworkManager.disconnect_peer()
	get_tree().paused = false
	GameState.reset()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


## 房主点击战斗中的「退出对局」：两端一起回选专业界面（保持连接）。
func request_back_to_select() -> void:
	if _is_server:
		_back_to_select.rpc()


@rpc("authority", "call_local", "reliable")
func _back_to_select() -> void:
	get_tree().paused = false
	# 不断开连接：回到选专业界面后可重新选专业再开一局
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")
