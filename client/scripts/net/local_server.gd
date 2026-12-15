class_name LocalServer
extends Node
## Starts the companion server for LAN and same-screen play.

const DEFAULT_PORT := 7777
const START_TIMEOUT_MS := 8000
const IMPORT_TIMEOUT_MS := 40000

var _pid := -1
var _ready_file := ""
var _lease_file := ""
var _lease_elapsed := 0.0
var port := 0


func start(same_screen: bool) -> Error:
	stop()
	_ready_file = ProjectSettings.globalize_path(
		"user://server-ready-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var executable := OS.get_executable_path().get_base_dir().path_join("server/major-melee-server.exe")
	var args := PackedStringArray(["--headless"])
	if OS.has_feature("editor"):
		executable = OS.get_executable_path()
		var client_path := ProjectSettings.globalize_path("res://").trim_suffix("/")
		var server_path := client_path.get_base_dir().path_join("server")
		if not FileAccess.file_exists(server_path.path_join("project.godot")):
			stop()
			return ERR_FILE_NOT_FOUND
		var class_cache := server_path.path_join(".godot/global_script_class_cache.cfg")
		if not FileAccess.file_exists(class_cache):
			var result := await _import_project(executable, server_path, class_cache)
			if result != OK:
				stop()
				return result
		args.append_array(["--path", server_path])
	elif not FileAccess.file_exists(executable):
		stop()
		return ERR_FILE_NOT_FOUND
	_lease_file = _ready_file + ".lease"
	if not _write_lease():
		stop()
		return ERR_CANT_CREATE
	# 固定 7777：防火墙规则（MajorMelee-7777）按端口放行，随机端口会被拦截
	args.append_array(["--log-file", ProjectSettings.globalize_path("user://local-server.log"),
		"--", "--port", str(DEFAULT_PORT), "--ready-file", _ready_file, "--lease-file", _lease_file])
	if same_screen:
		args.append("--same-screen")
	# 开发环境给本机服务端挂测试钩子（探针可写文件击杀角色触发结算）
	if OS.has_feature("editor"):
		var forfeit_path := ProjectSettings.globalize_path("user://test-forfeit.txt")
		# 清理上次测试残留，防止开局误杀
		if FileAccess.file_exists(forfeit_path):
			DirAccess.remove_absolute(forfeit_path)
		args.append("--test-forfeit-file")
		args.append(forfeit_path)
	_pid = OS.create_process(executable, args, false)
	if _pid <= 0:
		stop()
		return ERR_CANT_FORK
	var deadline := Time.get_ticks_msec() + START_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		if _pid <= 0 or not OS.is_process_running(_pid):
			stop()
			return ERR_CANT_CONNECT
		if FileAccess.file_exists(_ready_file):
			var text := FileAccess.get_file_as_string(_ready_file).strip_edges()
			var bound_port := text.to_int() if text.is_valid_int() else 0
			if bound_port > 0 and bound_port <= 65535:
				port = bound_port
				DirAccess.remove_absolute(_ready_file)
				_ready_file = ""
				return OK
		await get_tree().create_timer(0.05).timeout
	stop()
	return ERR_TIMEOUT


func _process(delta: float) -> void:
	if _lease_file.is_empty():
		return
	_lease_elapsed += delta
	if _lease_elapsed >= 1.0:
		_lease_elapsed = 0.0
		_write_lease()


func _write_lease() -> bool:
	var file := FileAccess.open(_lease_file, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(str(Time.get_ticks_usec()))
	file.close()
	return true


func _import_project(executable: String, path: String, cache: String) -> Error:
	_pid = OS.create_process(executable, ["--headless", "--path", path, "--import"], false)
	if _pid <= 0:
		return ERR_CANT_FORK
	var deadline := Time.get_ticks_msec() + IMPORT_TIMEOUT_MS
	while _pid > 0 and OS.is_process_running(_pid):
		if Time.get_ticks_msec() >= deadline:
			return ERR_TIMEOUT
		await get_tree().create_timer(0.1).timeout
	if _pid <= 0 or not FileAccess.file_exists(cache):
		return ERR_CANT_OPEN
	_pid = -1
	return OK


func stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	port = 0
	if not _ready_file.is_empty() and FileAccess.file_exists(_ready_file):
		DirAccess.remove_absolute(_ready_file)
	_ready_file = ""
	if not _lease_file.is_empty() and FileAccess.file_exists(_lease_file):
		DirAccess.remove_absolute(_lease_file)
	_lease_file = ""
	_lease_elapsed = 0.0


func _exit_tree() -> void:
	stop()
