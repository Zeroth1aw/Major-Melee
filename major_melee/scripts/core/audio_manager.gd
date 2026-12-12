extends Node
## 全局音效管理器（autoload：AudioManager）。
##
## - 所有音效预加载在 SFX 表里，play("hit") 播放；
## - 内部 10 个 AudioStreamPlayer 轮换池：同帧多次命中不会互相掐断；
## - 主音量设置存 user://audio_settings.cfg，主菜单滑条调用 set_master_volume。

const SETTINGS_PATH := "user://audio_settings.cfg"
const POOL_SIZE := 10

const SFX := {
	"swing": preload("res://audio/sfx/swing.wav"),
	"hit": preload("res://audio/sfx/hit.wav"),
	"block": preload("res://audio/sfx/block.wav"),
	"hurt": preload("res://audio/sfx/hurt.wav"),
	"die": preload("res://audio/sfx/die.wav"),
	"jump": preload("res://audio/sfx/jump.wav"),
	"land": preload("res://audio/sfx/land.wav"),
	"skill_cast": preload("res://audio/sfx/skill_cast.wav"),
	"l_ready": preload("res://audio/sfx/l_ready.wav"),
	"l_deny": preload("res://audio/sfx/l_deny.wav"),
	"hover": preload("res://audio/sfx/hover.wav"),
	"ui_click": preload("res://audio/sfx/ui_click.wav"),
	"ui_confirm": preload("res://audio/sfx/ui_confirm.wav"),
	"ui_back": preload("res://audio/sfx/ui_back.wav"),
	"win": preload("res://audio/sfx/win.wav"),
	"lose": preload("res://audio/sfx/lose.wav"),
}

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _master_volume := 0.8   # 0~1


func _ready() -> void:
	if NetworkManager.dedicated or DisplayServer.get_name() == "headless":
		return
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_load_settings()
	_apply_volume()


## 播放一个音效（名字见 SFX 表）。volume_db 可选衰减/增益。
func play(sfx_name: String, volume_db: float = 0.0) -> void:
	if _players.is_empty():
		return
	var stream: AudioStream = SFX.get(sfx_name)
	if stream == null:
		push_warning("AudioManager: unknown sfx '%s'" % sfx_name)
		return
	var player := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.play()


# --- 音量设置 ---------------------------------------------------------------

## 设置主音量（0~1），会持久化到配置文件。
func set_master_volume(value: float) -> void:
	_master_volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", _master_volume)
	cfg.save(SETTINGS_PATH)


func get_master_volume() -> float:
	return _master_volume


func _apply_volume() -> void:
	if _master_volume <= 0.001:
		AudioServer.set_bus_mute(0, true)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(_master_volume))


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.8)), 0.0, 1.0)
