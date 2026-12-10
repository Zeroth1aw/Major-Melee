extends Node
## 选专业阶段的跨端同步 RPC（autoload SelectSync）。
##
## RPC 挂在 autoload 上而不是场景节点上：autoload 两端路径一致、生命周期
## 覆盖整个选人流程，实测场景根节点上的 RPC 在部分流程下会静默丢失。
##
## side 约定：1 = 房主，2 = 房客。

signal side_synced(side: int, char_id: StringName, skills: Array[StringName])
signal match_started(p1: StringName, p2: StringName)


## 把某号位的选择（专业 + 交叉工程技能）同步给对方。
func send_side_sync(side: int, char_id: StringName, skills: Array[StringName]) -> void:
	var payload := PackedStringArray()
	for s in skills:
		payload.append(String(s))
	print("[DBG] send_side_sync side=", side, " char=", char_id, " online=", NetworkManager.is_online(),
		" server=", NetworkManager.is_server(), " peers=", multiplayer.get_peers())
	if NetworkManager.is_server():
		_net_side.rpc(side, char_id, payload)
	else:
		_net_side.rpc_id(1, side, char_id, payload)


@rpc("any_peer", "call_remote", "reliable")
func _net_side(side: int, char_id: String, skills: PackedStringArray) -> void:
	var arr: Array[StringName] = []
	for s in skills:
		arr.append(StringName(s))
	side_synced.emit(side, StringName(char_id), arr)


## 房主广播「开始对战」：两端（含房主本地）各自转正选择并进入对战场景。
func send_start(p1: StringName, p2: StringName) -> void:
	_net_start.rpc(String(p1), String(p2))


@rpc("authority", "call_local", "reliable")
func _net_start(p1: String, p2: String) -> void:
	match_started.emit(StringName(p1), StringName(p2))
