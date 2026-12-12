extends RefCounted
## Shared selection model. Online clients replace it from authority messages.
static var p1_pick: StringName
static var p2_pick: StringName
static var p1_extra_skills: Array[StringName] = []
static var p2_extra_skills: Array[StringName] = []
static var skill_pick_player := 1
static var select_turn := 1


static func reset() -> void:
	set_pick(1, &"", [])
	set_pick(2, &"", [])
	select_turn = 1
	skill_pick_player = 1


static func set_pick(side: int, character: StringName, skills: Array[StringName]) -> void:
	if side == 1:
		p1_pick = character
		p1_extra_skills = skills.duplicate()
	else:
		p2_pick = character
		p2_extra_skills = skills.duplicate()


static func get_extra_skills(side: int) -> Array[StringName]:
	return p1_extra_skills if side == 1 else p2_extra_skills


static func extra_skills_ready(side: int) -> bool:
	return get_extra_skills(side).size() == 3


static func ready_to_play() -> bool:
	for side in [1, 2]:
		var character := p1_pick if side == 1 else p2_pick
		if character == &"" or (character == SkillCatalog.INTERDISCIPLINARY_ID and not extra_skills_ready(side)):
			return false
	return true


static func picks() -> Array:
	return [p1_pick, PackedStringArray(p1_extra_skills), p2_pick, PackedStringArray(p2_extra_skills)]


static func apply_picks(values: Array) -> void:
	p1_pick = values[0]
	p1_extra_skills.assign(values[1])
	p2_pick = values[2]
	p2_extra_skills.assign(values[3])
