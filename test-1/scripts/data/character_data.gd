class_name CharacterData
extends Resource
## 单个专业的「数值字段定义」。
##
## ★ 想改六个专业的具体数值，请去 res://scripts/data/character_db.gd 的 _build()。
##   本文件只说明每个字段是什么、单位是什么，方便查字段含义。
##
## 字段分组：基础属性 / 普攻 / 技能 / 防御。

# --- 身份与外观 -------------------------------------------------------------

@export var id: StringName = &""              # 唯一 id（如 &"civil"），场景里用 character_id 指定
@export var display_name: String = ""         # HUD 显示的职业名
@export var color: Color = Color.WHITE        # 火柴人身体颜色，也用于血条
@export var weapon_name: String = ""          # 武器名（仅展示用）
## 武器画法：hammer(锤) / spear(矛) / trident(三叉戟) / sword(剑) / scroll(卷轴) / sign(路牌) / code_sword(代码剑)
@export var weapon_style: String = "sword"

# --- 基础属性 ---------------------------------------------------------------

@export_group("Stats")
@export var max_health := 100.0     # 最大血量
@export var move_speed := 260.0     # 水平移动最高速度（像素/秒）
@export var jump_velocity := 640.0  # 起跳初速度（像素/秒），越大跳得越高
@export var max_jumps := 2          # 最多跳跃次数，2 = 二段跳
@export var defense := 0.0          # 基础减伤率 0~1（例：0.2 = 受到的伤害少 20%）

# --- 普攻 -------------------------------------------------------------------
# 普攻时间轴：前摇 windup -> 判定窗口 active -> 后摇 recovery
# 一次普攻总时长 = attack_windup + attack_active + attack_recovery

@export_group("Basic attack")
@export var attack_damage := 8.0       # 单次普攻伤害（会被对方减伤削减）
@export var attack_cooldown := 0.45    # 普攻冷却（秒）
@export var attack_reach := 54.0       # 判定前方横向距离（像素）
@export var attack_height := 80.0      # 判定纵向范围（像素）
@export var attack_windup := 0.08      # 前摇时长（秒）
@export var attack_active := 0.10      # 伤害判定窗口（秒）
@export var attack_recovery := 0.16    # 后摇时长（秒，期间不能行动）
@export var attack_knockback := 240.0  # 命中击退力度

# --- 技能 -------------------------------------------------------------------
# 三个技能槽分别对应 J/K/L（P1）与 B/N/M（P2）
# 三个数组建议都填 3 个元素，按 槽位 0/1/2 一一对应

@export_group("Skills")
@export var skill_names: PackedStringArray = PackedStringArray()      # 技能名（HUD 显示）
@export var skill_cooldowns: PackedFloat32Array = PackedFloat32Array() # 各技能冷却（秒）
@export var skill_damages: PackedFloat32Array = PackedFloat32Array()   # 各技能伤害；0 = 不造成伤害/纯功能
@export var skill_reach := 120.0        # 技能命中距离（像素）
@export var skill_cast_time := 0.45     # 施法总时长（秒，期间有硬直）
@export var skill_cast_point := 0.18    # 施法到第几秒时触发技能效果

# --- 防御 -------------------------------------------------------------------

@export_group("Defense")
@export var block_reduction := 0.5  # 格挡时额外减伤（0.5 = 再减 50%）
