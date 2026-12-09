extends Node2D
## 对战场景入口。
##
## 流程：
##   1. 从 GameState 读取双方选择的专业；直接运行本场景时回退到默认组合
##   2. 监听 KO，短暂延迟后弹出结算面板
##   3. 结算面板提供「直接重新开始」和「返回标题界面」

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const GameState = preload("res://scripts/core/game_state.gd")

const DEFAULT_P1 := &"civil"
const DEFAULT_P2 := &"software"
const RESULT_DELAY := 0.9   # KO 后延迟多久弹出结算面板（秒）

var _fighters: Array[Fighter] = []
var _round_over := false
var _result_timer := 0.0
var _winner: Fighter = null

var _result_layer: CanvasLayer
var _result_title: Label
var _result_sub: Label
var _restart_button: Button
var _title_button: Button
var _wait_hint: Label


## 结算音效：联机按本地玩家的号位判断胜负；同屏模式默认放胜利音
func _play_result_sound() -> void:
	if _winner == null:
		return
	if GameState.networked:
		var my_side := 1 if NetworkManager.is_server() else 2
		AudioManager.play("win" if _winner.player_index == my_side else "lose")
	else:
		AudioManager.play("win")

@onready var sync: MatchSync = $MatchSync


func _ready() -> void:
	get_tree().paused = false
	_collect_fighters()
	_apply_selection()
	for fighter in _fighters:
		fighter.died.connect(_on_fighter_died)
	_build_result_panel()
	sync.setup.call_deferred(_fighters)


func _collect_fighters() -> void:
	_fighters.clear()
	for node in get_tree().get_nodes_in_group("fighters"):
		if node is Fighter:
			_fighters.append(node)
	_fighters.sort_custom(
		func(a: Fighter, b: Fighter) -> bool: return a.player_index < b.player_index
	)


## 把选人结果写进两个 Fighter（为空时用默认组合）
func _apply_selection() -> void:
	if _fighters.size() < 2:
		push_warning("main.gd: 需要两个 Fighter 才能开始对战")
		return
	var p1_id := GameState.p1_character
	var p2_id := GameState.p2_character
	if p1_id == &"":
		p1_id = DEFAULT_P1
	if p2_id == &"":
		p2_id = DEFAULT_P2
	_fighters[0].player_index = 1
	_fighters[0].setup_character(p1_id)
	_fighters[1].player_index = 2
	_fighters[1].setup_character(p2_id)





func _process(delta: float) -> void:
	if not _round_over or _result_timer <= 0.0:
		return
	_result_timer -= delta
	if _result_timer <= 0.0:
		_show_result()


func _on_fighter_died(fighter: Fighter) -> void:
	if _round_over:
		return
	_round_over = true
	_winner = null
	for other in _fighters:
		if other != fighter and not other.is_dead:
			_winner = other
			break
	_result_timer = RESULT_DELAY


# ============================================================================
# 结算面板
# ============================================================================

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
	_play_result_sound()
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

	# 联机模式：只有房主能操作结算按钮，房客看到「等待房主操作」
	var host_controls: bool = not (sync != null and sync.is_networked()) or sync.is_server()
	_restart_button.disabled = not host_controls
	_title_button.disabled = not host_controls
	_wait_hint.visible = not host_controls

	_result_layer.visible = true
	get_tree().paused = true


func _on_restart_pressed() -> void:
	if sync != null and sync.is_networked():
		sync.request_restart()  # 房主广播重启，两端一起重载对战场景
		return
	get_tree().paused = false
	# 重载对战场景：双方专业从 GameState 重新读取，同时清掉场景里的投掷物/塔吊等残留
	get_tree().reload_current_scene()


func _on_return_to_title_pressed() -> void:
	if sync != null and sync.is_networked():
		sync.request_return_to_title()  # 房主广播回标题，两端一起断开并回标题
		return
	get_tree().paused = false
	GameState.reset()
	get_tree().change_scene_to_file("res://scenes/title.tscn")
