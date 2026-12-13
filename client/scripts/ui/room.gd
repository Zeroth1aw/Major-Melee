extends Control
## Official-server lobby. The endpoint is configured by the release.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const MESSAGES := {
	"version": "客户端和服务端版本不兼容",
	"invalid_code": "房间码无效或房间已关闭",
	"full": "房间已满",
	"in_progress": "比赛进行中，结算后可加入",
	"room_limit": "当前房间已满，请稍后重试",
	"invalid_pick": "请选好角色和技能",
}
const LAYOUT_WIDTH := 460.0

var room: Dictionary = {}
var arena: ArenaView
var _network_ready := false
var _changing_room := false
var _pending: Dictionary = {}
var _characters: Array = []
var _skills: Array = []
var _panel: PanelContainer
var _top: VBoxContainer
var _entrance: VBoxContainer
var _selection: VBoxContainer
var _status: Label
var _room_code: Label
var _roster: Label
var _join_code: LineEdit
var _capacity: OptionButton
var _character: OptionButton
var _skill_slots: Array[OptionButton] = []
var _ready_button: Button
var _arena_result := ""


func _ready() -> void:
	theme = UIStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Gateway.updated.connect(_event)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_connection_failed)
	_build()
	_show_room()


func _build() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = LAYOUT_WIDTH
	_panel.add_theme_stylebox_override("panel", UIStyle.panel_style(UIStyle.PANEL_BG, UIStyle.GOLD, 1, 12, 24.0))
	center.add_child(_panel)
	_top = VBoxContainer.new()
	_top.add_theme_constant_override("separation", 10)
	_panel.add_child(_top)
	var title := Label.new()
	title.text = "Major Melee · 校园联机"
	title.add_theme_font_size_override("font_size", 29)
	_top.add_child(title)
	_status = Label.new()
	_top.add_child(_status)
	_entrance = VBoxContainer.new()
	_top.add_child(_entrance)
	_capacity = OptionButton.new()
	_capacity.add_item("双人对战", 2)
	_capacity.add_item("三人混战", 3)
	_entrance.add_child(_capacity)
	_button(_entrance, "创建房间", func() -> void: _create())
	_join_code = LineEdit.new()
	_join_code.placeholder_text = "输入六位房间码"
	_join_code.max_length = 6
	_join_code.text_submitted.connect(func(_submitted: String) -> void: _join())
	_entrance.add_child(_join_code)
	_button(_entrance, "加入房间", func() -> void: _join())
	_button(_entrance, "返回主菜单", _back)
	_selection = VBoxContainer.new()
	_selection.add_theme_constant_override("separation", 8)
	_top.add_child(_selection)
	_room_code = Label.new()
	_selection.add_child(_room_code)
	_button(_selection, "复制房间码", func() -> void: DisplayServer.clipboard_set(String(room.code)))
	_roster = Label.new()
	_selection.add_child(_roster)
	_character = OptionButton.new()
	_character.item_selected.connect(_character_selected)
	_selection.add_child(_character)
	for i in 3:
		var skill := OptionButton.new()
		skill.item_selected.connect(func(_index: int) -> void: _send_pick())
		_skill_slots.append(skill)
		_selection.add_child(skill)
	_ready_button = _button(_selection, "准备", func() -> void: _request("ready"))
	_button(_selection, "重新创建房间", func() -> void: _create())
	_button(_selection, "退出房间", func() -> void: _request("leave"))


func _button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _create() -> void:
	var capacity := int(room.get("capacity", _capacity.get_selected_id()))
	_send_or_connect("create", {"capacity": capacity})


func _join() -> void:
	var code := _join_code.text.strip_edges()
	if code.length() != 6 or not code.is_valid_int() or code.begins_with("+") or code.begins_with("-"):
		_status.text = "请输入六位数字"
		return
	_send_or_connect("join", {"code": code})


func _send_or_connect(operation: String, data: Dictionary) -> void:
	if _changing_room:
		return
	if _network_ready:
		_changing_room = true
		Gateway.request.rpc_id(Gateway.AUTHORITY, operation, data)
		return
	if not _pending.is_empty():
		return
	var host: String = ProjectSettings.get_setting("network/major_melee/server_host", "127.0.0.1")
	var port := int(ProjectSettings.get_setting("network/major_melee/server_port", Gateway.PORT))
	var args := OS.get_cmdline_user_args()
	var index := args.find("--host")
	if index >= 0 and index + 1 < args.size():
		host = args[index + 1]
	index = args.find("--port")
	if index >= 0 and index + 1 < args.size():
		port = args[index + 1].to_int()
	if port < 1 or port > 65535:
		_status.text = "服务端端口配置无效"
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(host, port) != OK:
		_status.text = "无法连接服务端"
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_status.text = "正在连接服务端…"
	_pending = {"operation": operation, "data": data}
	_changing_room = true
	multiplayer.multiplayer_peer = peer


func _connected() -> void:
	Gateway.request.rpc_id(Gateway.AUTHORITY, "hello", {"version": Gateway.VERSION})


func _connection_failed() -> void:
	_changing_room = false
	_network_ready = false
	_pending.clear()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_exit_room("已与服务端断开连接")


func _request(operation: String, extra: Dictionary = {}) -> void:
	if not room.is_empty() and _network_ready:
		var fields := {"room_id": room.room_id}
		fields.merge(extra)
		Gateway.request.rpc_id(Gateway.AUTHORITY, operation, fields)


func _event(event: String, data: Dictionary) -> void:
	match event:
		"welcome":
			_network_ready = true
			_characters = data.characters
			_skills = data.skills
			_populate_options()
			_status.text = ""
			if not _pending.is_empty():
				Gateway.request.rpc_id(Gateway.AUTHORITY, _pending.operation, _pending.data)
				_pending.clear()
		"error":
			_changing_room = false
			if data.reason == "version":
				_connection_failed()
			_status.text = MESSAGES.get(data.reason, "操作失败")
		"room":
			_changing_room = false
			room = data
			_show_room()
		"left", "closed":
			if room.get("room_id") == data.room_id:
				_exit_room("房间已关闭" if event == "closed" else "")
		"load":
			if room.get("room_id") == data.room_id:
				_load_match(data)
		"play":
			if arena and arena.match_id == data.match_id:
				arena.playing = true
		"effect":
			if arena and arena.match_id == data.match_id:
				arena.effect(data.event)
		"result":
			if arena and arena.match_id == data.match_id:
				arena.finish(data.states)
				_arena_result = "平局" if data.winner == 0 else ("你获胜了" if data.winner == room.you else "比赛结束，你输了")
				AudioManager.play("win" if data.winner == room.you else "lose")
		"cancelled":
			_clear_arena()
			_status.text = "加载未完成，已返回房间"
			_show_room()


func _populate_options() -> void:
	_character.clear()
	for entry: Dictionary in _characters:
		_character.add_item(entry.label)
		_character.set_item_metadata(_character.item_count - 1, entry.id)
	for i in 3:
		var button := _skill_slots[i]
		button.clear()
		for skill: Dictionary in _skills:
			if skill.slot == i:
				button.add_item(skill.char_name + " · " + skill.name)
				button.set_item_metadata(button.item_count - 1, skill.key)


func _character_selected(_index: int) -> void:
	var interdisciplinary: bool = _character.get_selected_metadata() == &"interdisciplinary"
	for skill in _skill_slots:
		skill.visible = interdisciplinary
	_send_pick()


func _send_pick() -> void:
	var choice: StringName = _character.get_selected_metadata()
	var keys := PackedStringArray()
	if choice == &"interdisciplinary":
		for skill in _skill_slots:
			keys.append(skill.get_selected_metadata())
	_request("choose", {"character": choice, "skills": keys})


func _show_room() -> void:
	var inside := not room.is_empty()
	_panel.visible = not arena or not _arena_result.is_empty()
	_entrance.visible = not inside
	_selection.visible = inside
	if not inside:
		return
	_status.text = _arena_result
	_room_code.text = "房间码  %s     %d / %d" % [room.code, room.members.size(), room.capacity]
	var lines := PackedStringArray()
	var count := 0
	for id: int in room.members:
		count += 1
		var player: Dictionary = room.members[id]
		var label := String(player.character)
		for entry: Dictionary in _characters:
			if entry.id == player.character:
				label = entry.label
				break
		var suffix := "（你）" if id == room.you else ""
		lines.append("%d    %s%s    %s" % [count, label, suffix, "已准备" if player.ready else "等待准备"])
	_roster.text = "\n".join(lines)
	var me: Dictionary = room.members[room.you]
	_ready_button.text = "取消准备" if me.ready else ("准备再战" if not _arena_result.is_empty() else "准备")
	_select_metadata(_character, me.character)
	for i in 3:
		_skill_slots[i].visible = me.character == &"interdisciplinary"
		if me.skills.size() == 3:
			_select_metadata(_skill_slots[i], me.skills[i])


func _select_metadata(button: OptionButton, value: Variant) -> void:
	for i in button.item_count:
		if button.get_item_metadata(i) == value:
			button.select(i)
			return


func _load_match(data: Dictionary) -> void:
	_clear_arena()
	arena = ArenaView.new()
	add_child(arena)
	move_child(arena, 0)
	arena.setup(data.match_id, data.views)
	_panel.hide()
	_request("loaded", {"match_id": data.match_id})


func _clear_arena() -> void:
	if arena:
		arena.playing = false
		remove_child(arena)
		arena.queue_free()
		arena = null
	_arena_result = ""


func _exit_room(message: String) -> void:
	_clear_arena()
	room = {}
	_status.text = message
	_show_room()


func _back() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if room.is_empty():
			_back()
		else:
			_request("leave")
