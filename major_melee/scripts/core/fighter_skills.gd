class_name FighterSkills
extends RefCounted
## Resolve the equipped skill once. Native and borrowed skills share the same
## identity, cooldown policy and effect implementation.

var keys: Array[StringName] = []
var cooldowns: Array[float] = [0.0, 0.0, 0.0]


func equip(base: CharacterData, selected: Array[StringName]) -> CharacterData:
	keys.clear()
	cooldowns.fill(0.0)
	if base.id != SkillCatalog.INTERDISCIPLINARY_ID:
		for slot in 3:
			keys.append(StringName("%s_%d" % [base.id, slot]))
		return base
	if selected.size() != 3 or not SkillCatalog.valid_pick(base.id, selected):
		push_error("Incomplete interdisciplinary loadout")
		return base
	keys = selected.duplicate()
	var result: CharacterData = base.duplicate(true)
	for slot in 3:
		var source := CharacterDB.get_data(SkillCatalog.get_entry(keys[slot]).char_id)
		result.skill_names[slot] = source.skill_names[slot]
		result.skill_cooldowns[slot] = source.skill_cooldowns[slot]
		result.skill_damages[slot] = source.skill_damages[slot]
		result.skill_reach = maxf(result.skill_reach, source.skill_reach)
	return result


func key(slot: int) -> StringName:
	return keys[slot] if slot >= 0 and slot < keys.size() else &""


func delays_cooldown(slot: int) -> bool:
	return key(slot) in [&"civil_0", &"civil_2", &"electronic_1", &"traffic_1"]
