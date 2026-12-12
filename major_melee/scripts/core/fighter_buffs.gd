class_name FighterBuffs
extends RefCounted

signal changed

const SEA_BLESSING := "sea_blessing"

var items: Array[Dictionary] = []


func add(
		id: String, duration: float, defense_bonus := 0.0,
		speed_mult := 1.0, damage_mult := 1.0
) -> void:
	for buff in items:
		if String(buff.get("id", "")) == id:
			buff["remaining"] = maxf(float(buff["remaining"]), duration)
			buff["defense_bonus"] = defense_bonus
			buff["speed_mult"] = speed_mult
			buff["damage_mult"] = damage_mult
			changed.emit()
			return
	items.append({
		"id": id,
		"remaining": duration,
		"defense_bonus": defense_bonus,
		"speed_mult": speed_mult,
		"damage_mult": damage_mult,
	})
	changed.emit()


func tick(delta: float) -> void:
	if items.is_empty():
		return
	var expired := false
	for i in range(items.size() - 1, -1, -1):
		items[i]["remaining"] = float(items[i]["remaining"]) - delta
		if float(items[i]["remaining"]) <= 0.0:
			items.remove_at(i)
			expired = true
	if expired:
		changed.emit()


func multiplier(field: String) -> float:
	var result := 1.0
	for buff in items:
		result *= float(buff.get(field, 1.0))
	return result
