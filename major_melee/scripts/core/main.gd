extends Node2D

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

const DEFAULT_P1 := &"civil"
const DEFAULT_P2 := &"software"
const RESULT_DELAY := 0.9   # KO 后延迟多久弹出结算面板（秒）

@onready var _fighters: Array[Fighter] = [$Fighter1, $Fighter2]
# Older Godot class caches may still register MatchSync as a script class.
@onready var _match_sync: Node = get_node("/root/MatchSync")
var _round_over := false
var _winner: Fighter

var _result_layer: CanvasLayer
var _result_title: Label
var _result_sub: Label
var _restart_button: Button
var _title_button: Button
var _wait_hint: Label


func _ready() -> void:
	if NetworkManager.dedicated:
		$HUD.queue_free()
		$Stage.queue_free()
		$Camera.queue_free()
	else:
		_build_result_panel()
	_fighters[0].setup_character(GameState.p1_pick if GameState.p1_pick != &"" else DEFAULT_P1)
	_fighters[1].setup_character(GameState.p2_pick if GameState.p2_pick != &"" else DEFAULT_P2)
	_match_sync.call(&"setup", _fighters)
	if not NetworkManager.is_online() or NetworkManager.is_server():
		for fighter in _fighters:
			fighter.died.connect(_on_fighter_died)
	if NetworkManager.is_online():
		process_mode = PROCESS_MODE_DISABLED
		MatchSession.started.connect(_start_round)
		MatchSession.finished.connect(_finish_round)
		MatchSession.votes_changed.connect(_update_votes)
		MatchSession.arena_loaded.call_deferred()


func _start_round() -> void:
	process_mode = PROCESS_MODE_INHERIT


func _on_fighter_died(_fighter: Fighter) -> void:
	if not _round_over:
		_round_over = true
		_resolve_round.call_deferred()


func _resolve_round() -> void:
	# Resolve after all hits in this tick, including a simultaneous knockout.
	var winner := 0
	for fighter in _fighters:
		if not fighter.is_dead:
			winner = fighter.player_index
	if NetworkManager.is_online():
		MatchSession.finish(winner, _match_sync.call(&"capture_fighters"))
	else:
		_finish_round(winner)


func _finish_round(winner: int) -> void:
	process_mode = PROCESS_MODE_DISABLED
	_winner = _fighters[winner - 1] if winner else null
	if NetworkManager.dedicated:
		return
	await get_tree().create_timer(RESULT_DELAY).timeout
	if is_inside_tree():
		_show_result()


func _build_result_panel() -> void:
	_result_layer = CanvasLayer.new()
	_result_layer.layer = 20
	_result_layer.process_mode = Node.PROCESS_MODE_ALWAYS  # 暂停时按钮仍可点击
	_result_layer.visible = false
	add_child(_result_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.68)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_layer.add_child(dim)
	UIStyle.full_rect(dim)

	var center := CenterContainer.new()
	_result_layer.add_child(center)
	UIStyle.full_rect(center)

	var panel := PanelContainer.new()
	panel.theme = UIStyle.theme()
	panel.add_theme_stylebox_override("panel", UIStyle.panel_style(
		Color(0.06, 0.075, 0.11, 0.98), Color(1.0, 0.85, 0.45, 0.55), 18, 2, 36.0
	))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	column.custom_minimum_size = Vector2(520.0, 0.0)
	panel.add_child(column)

	_result_title = Label.new()
	_result_title.text = "P1 胜利！"
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 52)
	column.add_child(_result_title)

	_result_sub = Label.new()
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.add_theme_font_size_override("font_size", 18)
	_result_sub.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	column.add_child(_result_sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 10.0)
	column.add_child(spacer)

	var restart := Button.new()
	restart.text = "直接重新开始"
	restart.focus_mode = Control.FOCUS_NONE
	restart.pressed.connect(_on_restart_pressed)
	UIStyle.style_action_button(restart, UIStyle.GOLD, 22, 54.0)
	column.add_child(restart)
	_restart_button = restart

	var title_button := Button.new()
	title_button.text = "返回标题界面"
	title_button.focus_mode = Control.FOCUS_NONE
	title_button.custom_minimum_size = Vector2(0.0, 48.0)
	title_button.pressed.connect(_on_return_to_title_pressed)
	UIStyle.style_ghost_button(title_button, 19)
	column.add_child(title_button)
	_title_button = title_button

	_wait_hint = Label.new()
	_wait_hint.text = "等待房主操作…"
	_wait_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait_hint.add_theme_font_size_override("font_size", 15)
	_wait_hint.add_theme_color_override("font_color", UIStyle.MUTED_COLOR)
	_wait_hint.visible = false
	column.add_child(_wait_hint)


func _show_result() -> void:
	if _result_layer == null:
		return
	if _winner != null:
		AudioManager.play("win" if not NetworkManager.is_online() or _winner.player_index == NetworkManager.local_side else "lose")
	var p1 := _fighters[0] if _fighters.size() > 0 else null
	var p2 := _fighters[1] if _fighters.size() > 1 else null

	if _winner == null:
		_result_title.text = "平局"
		_result_title.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0))
	else:
		_result_title.text = "P%d 胜利！" % _winner.player_index
		var color := UIStyle.GOLD
		if _winner.data != null:
			color = _winner.data.color
		_result_title.add_theme_color_override("font_color", color)

	var p1_name := "—"
	var p2_name := "—"
	if p1 != null and p1.data != null:
		p1_name = p1.data.display_name
	if p2 != null and p2.data != null:
		p2_name = p2.data.display_name
	_result_sub.text = "%s　VS　%s" % [p1_name, p2_name]

	_update_votes()
	_result_layer.visible = true


func _update_votes() -> void:
	if NetworkManager.dedicated:
		return
	_restart_button.disabled = NetworkManager.is_online() and MatchSession.voted()
	_wait_hint.visible = _restart_button.disabled
	_wait_hint.text = "Waiting for opponent"


func _on_restart_pressed() -> void:
	if NetworkManager.is_online():
		MatchSession.confirm()
	else:
		get_tree().reload_current_scene()


func _on_return_to_title_pressed() -> void:
	MatchSession.leave()
