extends Node
## Persistent authority for one two-player room. Scene changes never own RPCs
## for selecting, loading or finishing a round.

signal selection_changed
signal started
signal finished(winner: int)
signal votes_changed

const GameState = preload("res://scripts/core/game_state.gd")
const SELECT := "res://scenes/character_select.tscn"
const ARENA := "res://scenes/main.tscn"
const LOBBY := "res://scenes/lobby.tscn"
const SERVER_IDLE := "res://scenes/server.tscn"
const TITLE := "res://scenes/title.tscn"
const LOAD_TIMEOUT := 30.0
const REMATCH_TIMEOUT := 30.0

enum Phase { WAITING, SELECTING, LOADING, PLAYING, FINISHED }

var phase := Phase.WAITING
var round_id := 0
var votes := 0
var _loaded := {}
var _revision := 0
var notice := ""

@onready var _match_sync: Node = get_node("/root/MatchSync")


func _ready() -> void:
	NetworkManager.peer_joined.connect(_peer_joined)
	NetworkManager.peer_left.connect(_peer_left)
	NetworkManager.server_left.connect(_server_left)


func _peer_joined(_id: int) -> void:
	if NetworkManager.full() and (NetworkManager.dedicated or OS.get_cmdline_user_args().has("--auto-start")):
		begin_selection()


func _peer_left(_id: int) -> void:
	if not NetworkManager.is_server():
		return
	_wait.rpc(round_id + 1)


@rpc("authority", "call_local", "reliable")
func _wait(epoch: int) -> void:
	_reset(epoch)
	if NetworkManager.dedicated:
		print("[NET] Waiting for players")
		_go(SERVER_IDLE)
	else:
		_go(LOBBY)


func _reset(epoch: int) -> void:
	round_id = epoch
	phase = Phase.WAITING
	votes = 0
	_revision = 0
	_loaded.clear()
	GameState.reset()


func leave() -> void:
	NetworkManager.disconnect_peer()
	_reset(round_id + 1)
	_go(TITLE)


func _server_left() -> void:
	notice = "Connection lost"
	leave()


func _go(path: String) -> void:
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Cannot load %s: %s" % [path, error_string(err)])


func begin_selection() -> void:
	if NetworkManager.is_server() and NetworkManager.full() and phase == Phase.WAITING:
		_select.rpc(round_id + 1)


@rpc("authority", "call_local", "reliable")
func _select(epoch: int) -> void:
	_reset(epoch)
	phase = Phase.SELECTING
	_go(SERVER_IDLE if NetworkManager.dedicated else SELECT)


func choose(character: StringName, skills: Array[StringName] = []) -> void:
	if NetworkManager.is_server():
		_accept_pick(NetworkManager.local_side, character, skills)
	else:
		_pick.rpc_id(1, round_id, character, PackedStringArray(skills))


@rpc("any_peer", "reliable")
func _pick(epoch: int, character: String, skills: PackedStringArray) -> void:
	if not NetworkManager.is_server() or epoch != round_id or skills.size() > 3:
		return
	var keys: Array[StringName] = []
	keys.assign(skills)
	_accept_pick(NetworkManager.side_for(multiplayer.get_remote_sender_id()), character, keys)


func _accept_pick(side: int, character: StringName, skills: Array[StringName]) -> void:
	if phase != Phase.SELECTING or side == 0 or not SkillCatalog.valid_pick(character, skills):
		return
	GameState.set_pick(side, character, skills)
	votes = 0
	_revision += 1
	_choices.rpc(_revision, GameState.picks(), 0)


@rpc("authority", "call_local", "reliable")
func _choices(revision: int, picks: Array, ready_mask: int) -> void:
	if phase != Phase.SELECTING:
		return
	_revision = revision
	GameState.apply_picks(picks)
	votes = ready_mask
	selection_changed.emit()


func voted() -> bool:
	return (votes & NetworkManager.local_side) != 0


func confirm() -> void:
	if NetworkManager.is_server():
		_vote(NetworkManager.local_side, _revision)
	else:
		_request_vote.rpc_id(1, round_id, _revision)


@rpc("any_peer", "reliable")
func _request_vote(epoch: int, revision: int) -> void:
	if NetworkManager.is_server() and epoch == round_id:
		_vote(NetworkManager.side_for(multiplayer.get_remote_sender_id()), revision)


func _vote(side: int, revision: int) -> void:
	if side == 0 or revision != _revision or not NetworkManager.full():
		return
	if phase == Phase.SELECTING:
		if not GameState.ready_to_play():
			return
		votes |= side
		_choices.rpc(_revision, GameState.picks(), votes)
	elif phase == Phase.FINISHED:
		votes |= side
		_rematch_votes.rpc(votes)
	else:
		return
	if votes == 3:
		_load_round.rpc(round_id + 1, GameState.picks())


@rpc("authority", "call_local", "reliable")
func _rematch_votes(mask: int) -> void:
	votes = mask
	votes_changed.emit()


@rpc("authority", "call_local", "reliable")
func _load_round(epoch: int, picks: Array) -> void:
	round_id = epoch
	phase = Phase.LOADING
	_loaded.clear()
	votes = 0
	GameState.apply_picks(picks)
	_go(ARENA)
	if NetworkManager.is_server():
		_watch_loading(epoch)


func _watch_loading(epoch: int) -> void:
	await get_tree().create_timer(LOAD_TIMEOUT).timeout
	if NetworkManager.is_server() and phase == Phase.LOADING and round_id == epoch:
		push_warning("Round loading timed out")
		_select.rpc(epoch + 1)


func arena_loaded() -> void:
	if NetworkManager.is_server():
		_mark_loaded(1)
	else:
		_loaded_remote.rpc_id(1, round_id)


@rpc("any_peer", "reliable")
func _loaded_remote(epoch: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if NetworkManager.is_server() and epoch == round_id and NetworkManager.side_for(id) != 0:
		_mark_loaded(id)


func _mark_loaded(id: int) -> void:
	if phase != Phase.LOADING or not NetworkManager.full():
		return
	_loaded[id] = true
	var expected := 3 if NetworkManager.dedicated else 2
	if _loaded.size() == expected:
		_play.rpc(round_id)


@rpc("authority", "call_local", "reliable")
func _play(epoch: int) -> void:
	if epoch == round_id and phase == Phase.LOADING:
		phase = Phase.PLAYING
		print("[NET] Playing round=%d" % round_id)
		started.emit()


func finish(winner: int, final_state: Array) -> void:
	if NetworkManager.is_server() and phase == Phase.PLAYING:
		_result.rpc(round_id, winner, final_state)


@rpc("authority", "call_local", "reliable")
func _result(epoch: int, winner: int, final_state: Array) -> void:
	if epoch != round_id or phase != Phase.PLAYING:
		return
	phase = Phase.FINISHED
	if not NetworkManager.is_server():
		_match_sync.call(&"apply_fighters", final_state, true)
	print("[NET] Finished round=%d winner=%d" % [epoch, winner])
	finished.emit(winner)
	if NetworkManager.dedicated:
		await get_tree().create_timer(REMATCH_TIMEOUT).timeout
		if phase == Phase.FINISHED and round_id == epoch and NetworkManager.full():
			_select.rpc(epoch + 1)


func reselect() -> void:
	if NetworkManager.is_server():
		_return_to_selection()
	else:
		_request_selection.rpc_id(1, round_id)


@rpc("any_peer", "reliable")
func _request_selection(epoch: int) -> void:
	if NetworkManager.is_server() and epoch == round_id and NetworkManager.side_for(multiplayer.get_remote_sender_id()) != 0:
		_return_to_selection()


func _return_to_selection() -> void:
	if phase in [Phase.PLAYING, Phase.FINISHED] and NetworkManager.full():
		_select.rpc(round_id + 1)
