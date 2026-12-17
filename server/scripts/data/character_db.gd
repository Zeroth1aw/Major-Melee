class_name CharacterDB
extends RefCounted
##
##
##

static var _cache: Dictionary = {}
static var _order: Array[StringName] = []


static func get_data(id: StringName) -> CharacterData:
	_ensure_ready()
	if _cache.has(id):
		return _cache[id]
	if _order.is_empty():
		push_error("CharacterDB: no character data registered")
		return null
	push_error("CharacterDB: unknown character id '%s'" % id)
	return null


static func get_all() -> Array[CharacterData]:
	_ensure_ready()
	var result: Array[CharacterData] = []
	for id in _order:
		result.append(_cache[id])
	return result


static func get_ids() -> Array[StringName]:
	_ensure_ready()
	return _order.duplicate()


static func _ensure_ready() -> void:
	if _cache.is_empty():
		_build()


# ============================================================================
# ============================================================================
static func _build() -> void:
	_cache.clear()
	_order.clear()

	_register(_make(
		&"civil", "土木工程", Color("#d08a3e"), "大铁锤", "hammer",
		130.0,
		235.0,
		0.20,
		12.0,
		0.55,
		["钻头冲击", "炸药包", "塔吊"],
		[7.0, 10.0, 13.0],
		[0.0, 0.0, 0.0],
		52.0,
		130.0
	))
	_register(_make(
		&"hydro", "海洋与水利", Color("#3fa9f5"), "浪潮法杖", "staff",
		105.0,
		262.0,
		0.08,
		8.0,
		0.70,
		["海浪", "鲸鱼", "海之眷顾"],
		[8.0, 14.0, 18.0],
		[0.0, 0.0, 0.0],
		56.0,
		120.0
	))
	_register(_make(
		&"software", "软件工程", Color("#5ee08a"), "ciallo~world~", "code_sword",
		90.0,
		300.0,
		0.05,
		7.0,
		0.32,
		["bug", "ctrl+z", "代码雨"],
		[8.0, 18.0, 20.0],
		[0.0, 0.0, 0.0],
		85.0,
		120.0
	))
	_register(_make(
		&"electronic", "电子信息", Color("#c58af9"), "宙斯之矛", "spear",
		100.0,
		265.0,
		0.10,
		5.0,
		0.45,
		["电磁脉冲", "电击枪", "干扰器"],
		[10.0, 8.0, 20.0],
		[0.0, 0.0, 0.0],
		100.0,
		120.0
	))
	_register(_make(
		&"management", "工业工程与工程管理", Color("#e0c060"), "卷尺", "tape",
		110.0,
		255.0,
		0.15,
		9.0,
		0.50,
		["σ", "秒表", "工人"],
		[7.0, 16.0, 20.0],
		[0.0, 0.0, 0.0],
		72.0,
		120.0
	))
	_register(_make(
		&"traffic", "交通", Color("#f05a5a"), "红绿灯", "sign",
		105.0,
		275.0,
		0.08,
		8.0,
		0.42,
		["红灯罚单", "绿灯虚化", "大货车"],
		[10.0, 14.0, 16.0],
		[0.0, 0.0, 0.0],
		80.0,
		120.0
	))
	_register(_make(
		&"interdisciplinary", "交叉工程", Color("#4fd1c5"), "交叉棱镜", "sword",
		100.0,
		270.0,
		0.10,
		9.0,
		0.42,
		["范式融合", "协同攻关", "跨界突破"],
		[9.0, 11.0, 13.0],
		[12.0, 0.0, 16.0],
		58.0,
		125.0
	))


static func _make(
		id: StringName,
		display_name: String,
		color: Color,
		weapon_name: String,
		weapon_style: String,
		hp: float,
		speed: float,
		defense_value: float,
		attack_damage: float,
		attack_cooldown: float,
		skill_names: Array,
		skill_cooldowns: Array,
		skill_damages: Array,
		attack_reach: float,
		skill_reach: float
) -> CharacterData:
	var data := CharacterData.new()
	data.id = id
	data.display_name = display_name
	data.color = color
	data.weapon_name = weapon_name
	data.weapon_style = weapon_style
	data.max_health = hp
	data.move_speed = speed
	data.defense = defense_value
	data.attack_damage = attack_damage
	data.attack_cooldown = attack_cooldown
	data.attack_reach = attack_reach
	data.skill_names = PackedStringArray(skill_names)
	data.skill_cooldowns = PackedFloat32Array(skill_cooldowns)
	data.skill_damages = PackedFloat32Array(skill_damages)
	data.skill_reach = skill_reach
	return data


static func _register(data: CharacterData) -> void:
	_cache[data.id] = data
	_order.append(data.id)
