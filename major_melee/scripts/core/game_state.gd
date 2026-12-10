extends RefCounted
## 跨场景保存本局双方的选人结果与对战模式。
##
## 用静态变量而不是 autoload：切换场景时静态变量会保留，
## 并且在脚本里 preload 后直接读写即可，不需要改 project.godot。
##
## 空字符串表示「还没选」，对战场景会回退到默认组合（土木工程 vs 软件工程）。

static var p1_character: StringName = &""
static var p2_character: StringName = &""

## 交叉工程的技能选择：每项是「原角色id_槽位」键（如 &"civil_0"），
## 三个元素依次对应 J / K / L 槽位。空数组 = 没选交叉工程或还没选技能。
## p1 = 房主视角的 1 号位（联机时房主写 p1、房客写 p2）。
static var p1_extra_skills: Array[StringName] = []
static var p2_extra_skills: Array[StringName] = []

## 选技能界面正在为哪一号位选技能（1 = P1/房主，2 = P2/房客）。
static var skill_pick_player: int = 1

## 光束选人界面的当前轮次（同屏模式：1 = P1 先选，2 = P2 后选）。
static var select_turn: int = 1

## 选专业界面的临时选择（还没点开始对战）。进入战斗时转正到 p1/p2_character。
## 联机时同样按房主=p1、房客=p2 存放，两端通过 RPC 同步。
static var p1_pick: StringName = &""
static var p2_pick: StringName = &""

## true = 局域网联机模式：选专业界面按「各自选一个并同步」的规则走；
## false = 同屏联机：本地双栏各自选。
static var networked: bool = false


static func reset() -> void:
	p1_character = &""
	p2_character = &""
	p1_pick = &""
	p2_pick = &""
	p1_extra_skills = []
	p2_extra_skills = []
	select_turn = 1


static func reset_all() -> void:
	reset()
	networked = false


static func has_selection() -> bool:
	return p1_character != &"" and p2_character != &""


## 读写某号位的交叉工程技能选择（player = 1 / 2）。
static func set_extra_skills(player: int, skills: Array[StringName]) -> void:
	if player == 1:
		p1_extra_skills = skills
	else:
		p2_extra_skills = skills


static func get_extra_skills(player: int) -> Array[StringName]:
	if player == 1:
		return p1_extra_skills
	return p2_extra_skills


## 某号位选了交叉工程时，技能是否已经选好（三个槽位非空）。
static func extra_skills_ready(player: int) -> bool:
	var skills := get_extra_skills(player)
	return skills.size() == 3 and skills[0] != &"" and skills[1] != &"" and skills[2] != &""
