extends Node
## Central runtime configuration for the LAN kit.
##
## Reads res://config/lan_config.json once at startup. Field names that start
## with "_" are human-readable comments and are ignored. If the file is missing
## or malformed, the built-in defaults below are used and a message is printed.

const CONFIG_PATH := "res://config/lan_config.json"

var data: Dictionary = {}
var last_error := ""


func _ready() -> void:
	reload()


func reload() -> void:
	data = _builtin_defaults()
	last_error = ""
	if not FileAccess.file_exists(CONFIG_PATH):
		last_error = "missing %s" % CONFIG_PATH
		push_warning("[CFG] %s - using built-in defaults" % last_error)
		return
	var text := FileAccess.get_file_as_string(CONFIG_PATH)
	if text.strip_edges().is_empty():
		last_error = "empty %s" % CONFIG_PATH
		push_warning("[CFG] %s - using built-in defaults" % last_error)
		return
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "invalid JSON in %s" % CONFIG_PATH
		push_error("[CFG] %s - using built-in defaults" % last_error)
		return
	_merge(data, parsed)
	print("[CFG] LOADED %s" % CONFIG_PATH)


func get_value(section: String, key: String, fallback: Variant = null) -> Variant:
	var section_data: Variant = data.get(section, null)
	if typeof(section_data) == TYPE_DICTIONARY and section_data.has(key):
		return section_data[key]
	return fallback


func get_number(section: String, key: String, fallback: float) -> float:
	var raw: Variant = get_value(section, key, null)
	if raw is float or raw is int:
		return float(raw)
	if raw is String and String(raw).is_valid_float():
		return float(raw)
	return fallback


func get_int(section: String, key: String, fallback: int) -> int:
	return int(get_number(section, key, float(fallback)))


func get_text(section: String, key: String, fallback: String) -> String:
	var raw: Variant = get_value(section, key, null)
	if raw is String:
		return raw
	return fallback


func get_color(section: String, key: String, fallback: Color) -> Color:
	var raw: Variant = get_value(section, key, null)
	if raw is String and not String(raw).is_empty():
		return Color.from_string(String(raw), fallback)
	if raw is Array and raw.size() >= 3:
		var alpha := float(raw[3]) if raw.size() > 3 else 1.0
		return Color(float(raw[0]), float(raw[1]), float(raw[2]), alpha)
	return fallback


func get_vec2(section: String, key: String, fallback: Vector2) -> Vector2:
	var raw: Variant = get_value(section, key, null)
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if typeof(raw) == TYPE_DICTIONARY and raw.has("x") and raw.has("y"):
		return Vector2(float(raw["x"]), float(raw["y"]))
	return fallback


func get_characters() -> Array:
	var section: Variant = data.get("characters", null)
	if typeof(section) == TYPE_DICTIONARY:
		var list: Variant = section.get("list", null)
		if list is Array and not list.is_empty():
			return list
	return _builtin_characters()


func get_character(index: int) -> Dictionary:
	var list: Array = get_characters()
	if list.is_empty():
		return {}
	var safe_index := clampi(index, 0, list.size() - 1)
	var entry: Variant = list[safe_index]
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {}


func get_character_count() -> int:
	return get_characters().size()


func get_default_character_index() -> int:
	var index := get_int("selection", "default_index", 0)
	return clampi(index, 0, maxi(0, get_character_count() - 1))


func _merge(base: Dictionary, override: Dictionary) -> void:
	for raw_key in override.keys():
		var key := String(raw_key)
		if key.begins_with("_"):
			continue
		var value: Variant = override[raw_key]
		var current: Variant = base.get(key, null)
		if typeof(current) == TYPE_DICTIONARY and typeof(value) == TYPE_DICTIONARY:
			_merge(current, value)
		else:
			base[key] = value


func _builtin_defaults() -> Dictionary:
	return {
		"network": {
			"default_port": 7777,
			"max_clients": 1,
			"auto_start_delay_sec": 0.6,
		},
		"gameplay": {
			"snapshot_hz": 30.0,
			"input_hz": 30.0,
			"attack_flash_sec": 0.15,
		},
		"characters": {
			"list": _builtin_characters(),
		},
		"selection": {
			"default_index": 0,
		},
		"player": {
			"size": 32.0,
			"wall_margin": 24.0,
			"arena": {"x": 0.0, "y": 0.0, "width": 960.0, "height": 540.0},
			"spawn_points": [[240.0, 270.0], [720.0, 270.0]],
			"remote_interp_speed": 18.0,
			"local_snap_threshold": 10.0,
			"local_correction_strength": 0.25,
		},
		"input": {
			"move_left": ["A", "LEFT"],
			"move_right": ["D", "RIGHT"],
			"move_up": ["W", "UP"],
			"move_down": ["S", "DOWN"],
			"attack": ["SPACE"],
			"skill": ["E"],
		},
		"visuals": {
			"host_color": "#408CFF",
			"client_color": "#FF5959",
			"attack_flash_brightness": 1.7,
			"background_color": "#0A0F17",
			"menu_overlay_color": "#05090F",
			"menu_overlay_alpha": 0.78,
		},
		"ui": {
			"title": "LAN Battle Kit",
			"hint": "Host: share your LAN IP, then press Start match. Client: enter the host IP and press Join.",
			"default_host_ip": "127.0.0.1",
			"port_min": 1024,
			"port_max": 65535,
			"title_font_size": 26,
			"hud_font_size": 15,
			"status_text_width": 460.0,
			"panel_padding_vertical": 22,
			"panel_padding_horizontal": 28,
			"row_separation": 9,
			"button_separation": 8,
			"hud_leave_position": [860.0, 12.0],
		},
	}


func _builtin_characters() -> Array:
	return [
		{
			"key": "vanguard", "name": "Vanguard", "speed": 220.0, "max_health": 140,
			"attack_interval_ms": 550, "attack_damage": 18, "attack_range": 85.0,
			"skill_cooldown_ms": 9000, "skill_damage": 30, "skill_range": 110.0,
			"color": "#4A90E2",
		},
		{
			"key": "blade", "name": "Blade", "speed": 270.0, "max_health": 100,
			"attack_interval_ms": 380, "attack_damage": 20, "attack_range": 90.0,
			"skill_cooldown_ms": 7000, "skill_damage": 35, "skill_range": 105.0,
			"color": "#E67E22",
		},
		{
			"key": "assassin", "name": "Assassin", "speed": 330.0, "max_health": 75,
			"attack_interval_ms": 260, "attack_damage": 14, "attack_range": 70.0,
			"skill_cooldown_ms": 6000, "skill_damage": 40, "skill_range": 90.0,
			"color": "#9B59B6",
		},
		{
			"key": "ranger", "name": "Ranger", "speed": 250.0, "max_health": 85,
			"attack_interval_ms": 420, "attack_damage": 16, "attack_range": 220.0,
			"skill_cooldown_ms": 8000, "skill_damage": 22, "skill_range": 260.0,
			"color": "#2ECC71",
		},
		{
			"key": "mage", "name": "Mage", "speed": 230.0, "max_health": 80,
			"attack_interval_ms": 600, "attack_damage": 22, "attack_range": 180.0,
			"skill_cooldown_ms": 7500, "skill_damage": 45, "skill_range": 200.0,
			"color": "#1ABC9C",
		},
		{
			"key": "guardian", "name": "Guardian", "speed": 200.0, "max_health": 180,
			"attack_interval_ms": 650, "attack_damage": 15, "attack_range": 80.0,
			"skill_cooldown_ms": 12000, "skill_damage": 25, "skill_range": 120.0,
			"color": "#95A5A6",
		},
		{
			"key": "brawler", "name": "Brawler", "speed": 285.0, "max_health": 110,
			"attack_interval_ms": 340, "attack_damage": 17, "attack_range": 75.0,
			"skill_cooldown_ms": 6500, "skill_damage": 28, "skill_range": 95.0,
			"color": "#E74C3C",
		},
	]
