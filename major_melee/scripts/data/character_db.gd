class_name CharacterDB
extends RefCounted
## 七个专业的数值表。
##
## ★★★ 想调角色强弱，就改本文件 _build() 里每个 _make(...) 的数字。★★★
##
## _make() 的参数必须按下面顺序填写：
##   id, 显示名, 颜色, 武器名, 武器画法,
##   血量, 移速, 基础减伤, 普攻伤害, 普攻冷却,
##   [三个技能名], [三个技能冷却], [三个技能伤害],
##   普攻距离, 技能距离
##
## 武器画法可选：hammer(锤) / spear(矛) / trident(三叉戟) / sword(剑) /
##               scroll(卷轴) / sign(路牌) / code_sword(代码剑)
## 具体字段含义见 scripts/data/character_data.gd。
## 想新增专业：复制任意一条 _register(_make(...))，改 id 和数值即可。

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
# ★ 数值调参区：七个专业都在这一个函数里
# ============================================================================
static func _build() -> void:
	_cache.clear()
	_order.clear()

	# 土木：高血、高防、慢速，普攻最重
	_register(_make(
		&"civil", "土木工程", Color("#d08a3e"), "大铁锤", "hammer",
		130.0,   # 血量
		235.0,   # 移速
		0.20,    # 基础减伤
		12.0,    # 普攻伤害
		0.55,    # 普攻冷却
		["钻头冲击", "炸药包", "塔吊"],
		[7.0, 10.0, 13.0],   # 三个技能的冷却（秒）
		[0.0, 0.0, 0.0],     # 伤害由 fighter.gd 的土木技能代码处理（撞人 / 爆炸衰减）
		52.0,    # 普攻距离
		130.0    # 技能距离
	))
	# 海洋与水利：均衡；普攻是受重力的水球，技能是海浪/鲸鱼/海之眷顾
	_register(_make(
		&"hydro", "海洋与水利", Color("#3fa9f5"), "浪潮法杖", "staff",
		105.0,   # 血量
		262.0,   # 移速
		0.08,    # 基础减伤
		8.0,     # 普攻伤害（水球，实际伤害由 fighter.gd 处理）
		0.70,    # 普攻冷却
		["海浪", "鲸鱼", "海之眷顾"],
		[8.0, 14.0, 18.0],
		[0.0, 0.0, 0.0],   # 伤害由 fighter.gd 的海洋技能代码处理
		56.0,
		120.0
	))
	# 软件：高机动、低血量、低防御；武器是代码剑，技能见 fighter.gd
	_register(_make(
		&"software", "软件工程", Color("#5ee08a"), "ciallo~world~", "code_sword",
		90.0,    # 血量
		300.0,   # 移速（目前最快）
		0.05,    # 基础减伤
		7.0,     # 普攻伤害
		0.32,    # 普攻冷却（目前最短）
		["bug", "ctrl+z", "代码雨"],
		[8.0, 18.0, 20.0],   # 冷却：bug 8s / ctrl+z 18s / 代码雨 20s
		[0.0, 0.0, 0.0],     # 伤害由技能代码自己处理
		85.0,    # 普攻距离：与代码剑刃长度一致
		120.0
	))
	# 电子信息：攻击距离略长，三技能冷却差异大
	_register(_make(
		&"electronic", "电子信息", Color("#c58af9"), "宙斯之矛", "spear",
		100.0,   # 血量
		265.0,   # 移速
		0.10,    # 基础减伤
		5.0,     # 普攻伤害：双手长矛突刺 5HP
		0.45,    # 普攻冷却
		["电磁脉冲", "电击枪", "干扰器"],
		[10.0, 8.0, 20.0],
		[0.0, 0.0, 0.0],  # 伤害由 fighter.gd 的电子信息技能代码自己处理
		100.0,   # 普攻距离（电击枪用；长矛突刺的实际判定见 Fighter.SPEAR_REACH）
		120.0
	))
	# 工业工程与工程管理：白大褂 + 卷尺；技能围绕「概率压制」与「工期管理」
	_register(_make(
		&"management", "工业工程与工程管理", Color("#e0c060"), "卷尺", "tape",
		110.0,   # 血量
		255.0,   # 移速
		0.15,    # 基础减伤
		9.0,     # 普攻伤害（卷尺抽打）
		0.50,    # 普攻冷却
		["σ", "秒表", "工人"],
		[7.0, 16.0, 20.0],
		[0.0, 0.0, 0.0],   # 伤害由 fighter.gd 的工程管理技能代码处理
		72.0,    # 普攻距离（卷尺抽打）
		120.0
	))
	# 交通：红绿灯武器，技能是红灯罚单 / 绿灯虚化 / 大货车
	_register(_make(
		&"traffic", "交通", Color("#f05a5a"), "红绿灯", "sign",
		105.0,   # 血量
		275.0,   # 移速
		0.08,    # 基础减伤
		8.0,     # 普攻伤害（挥砍红绿灯）
		0.42,    # 普攻冷却
		["红灯罚单", "绿灯虚化", "大货车"],
		[10.0, 14.0, 16.0],   # 冷却
		[0.0, 0.0, 0.0],      # 伤害由 fighter.gd 的交通技能代码处理
		80.0,    # 普攻距离（红绿灯挥砍）
		120.0
	))
	# 交叉工程：新学科，数值暂时按均衡型占位，外观为普通火柴人
	_register(_make(
		&"interdisciplinary", "交叉工程", Color("#4fd1c5"), "交叉棱镜", "sword",
		100.0,   # 血量
		270.0,   # 移速
		0.10,    # 基础减伤
		9.0,     # 普攻伤害
		0.42,    # 普攻冷却
		["范式融合", "协同攻关", "跨界突破"],
		[9.0, 11.0, 13.0],
		[12.0, 0.0, 16.0],
		58.0,
		125.0
	))


## 组装一条 CharacterData。参数顺序见文件顶部说明。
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



