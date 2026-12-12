extends RefCounted
class_name SkillCatalog
## 交叉工程可选技能目录：其他 6 个专业各自的 J / K / L 技能。
##
## key 规则与 fighter.gd 的 _resolve_skill 一致：「原角色id_槽位」（如 &"civil_0"）。
## 名称/冷却从 CharacterDB 读取，描述为手写简述（选技能界面展示用）。

const INTERDISCIPLINARY_ID := &"interdisciplinary"

const DESCRIPTIONS := {
	"electronic_0": "电磁脉冲：范围伤害 + 对手断网 3 秒",
	"electronic_1": "电击枪：掏枪后按普攻键/E 射击，命中 5 伤害",
	"electronic_2": "干扰器：全屏 EMP，对手断网 5 秒",
	"civil_0": "钻头冲击：向前冲刺撞人 16 伤害 + 击退",
	"civil_1": "炸药包：抛物线投掷，圆形冲击波按距离衰减 12 伤害",
	"civil_2": "塔吊：原地变成塔吊坐上去操作，被打塌后恢复",
	"hydro_0": "海浪：从脚下竖起水墙，命中 10 伤害 + 潮湿 + 推到边缘",
	"hydro_1": "鲸鱼：3 条鲸鱼绕圈，撞到敌人造成 0.7 秒眩晕",
	"hydro_2": "海之眷顾：6 秒移速 ×1.35、伤害 ×1.2，周围敌人变潮湿",
	"management_0": "σ 投掷：命中后压制对方技能成功率（3 个 = 0%）",
	"management_1": "秒表：对方技能冷却 ×1.5，自己 ×2/3",
	"management_2": "工人：召唤 3 名工人（各 30HP）自动攻击 6 秒",
	"software_0": "BUG 投掷：命中后对方按键互换 10 秒",
	"software_1": "Ctrl+Z：回滚自己 1.5 秒前的位置和血量",
	"software_2": "代码雨：全屏蓝屏 7 秒，期间自己锁定操作电脑",
	"traffic_0": "红灯罚单：3.5 秒内朝我方移动的敌人吃罚单，最多 2 次",
	"traffic_1": "绿灯虚化：3 秒免疫一切伤害并透明",
	"traffic_2": "大货车：召唤货车直线撞击，20 伤害 + 击飞 + 眩晕",
}


## 全部可选技能（6 个专业 × J/K/L），按槽位分组返回时用 slot 过滤。
static func get_all() -> Array:
	var result: Array = []
	for data in CharacterDB.get_all():
		if data.id == INTERDISCIPLINARY_ID:
			continue
		for slot in 3:
			var key := StringName(String(data.id) + "_" + str(slot))
			var name_text: String = data.skill_names[slot] if slot < data.skill_names.size() else "技能 %d" % (slot + 1)
			var cooldown: float = data.skill_cooldowns[slot] if slot < data.skill_cooldowns.size() else 0.0
			result.append({
				"key": key,
				"char_id": data.id,
				"char_name": data.display_name,
				"char_color": data.color,
				"slot": slot,
				"name": name_text,
				"desc": String(DESCRIPTIONS.get(String(key), "")),
				"cooldown": cooldown,
			})
	return result


## 某一个槽位（0=J, 1=K, 2=L）的可选技能列表。
static func get_by_slot(slot: int) -> Array:
	var result: Array = []
	for entry in get_all():
		if int(entry["slot"]) == slot:
			result.append(entry)
	return result


## 按 key 查一条；找不到返回空字典。
static func get_entry(key: StringName) -> Dictionary:
	for entry in get_all():
		if entry["key"] == key:
			return entry
	return {}


static func valid_pick(character: StringName, skills: Array[StringName]) -> bool:
	if character == &"":
		return skills.is_empty()
	if not CharacterDB.get_ids().has(character):
		return false
	if skills.is_empty():
		return true
	if character != INTERDISCIPLINARY_ID or skills.size() != 3:
		return false
	for slot in 3:
		var entry := get_entry(skills[slot])
		if entry.is_empty() or entry.slot != slot:
			return false
	return true
