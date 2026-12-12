class_name Melee
extends RefCounted


static func strike(attacker: Fighter, amount: float, reach: float, height: float, knockback_force: float) -> bool:
	amount *= attacker.get_damage_multiplier()
	var hit := false
	for node in attacker.get_tree().get_nodes_in_group("fighters"):
		if node == attacker or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var offset := other.global_position - attacker.global_position
		if absf(offset.y) > height:
			continue
		if absf(offset.x) > reach:
			continue
		if not is_zero_approx(offset.x) and signf(offset.x) != float(attacker.facing):
			continue
		other.take_damage(amount, attacker, Vector2(attacker.facing * knockback_force, -knockback_force * 0.3))
		hit = true

	for node in attacker.get_tree().get_nodes_in_group("tower_cranes"):
		var crane := node as TowerCrane
		if crane == null or crane.owner_fighter == attacker:
			continue
		if crane.is_queued_for_deletion():
			continue
		var crane_offset := crane.global_position - attacker.global_position
		if absf(crane_offset.x) > reach + 30.0:
			continue
		if signf(crane_offset.x) != float(attacker.facing) and absf(crane_offset.x) > 30.0:
			continue
		crane.take_damage(amount, attacker)
		hit = true

	for node in attacker.get_tree().get_nodes_in_group("summons"):
		var worker := node as ConstructionWorker
		if worker == null or worker.owner_fighter == attacker:
			continue
		if worker.is_queued_for_deletion():
			continue
		var w_offset := worker.global_position - attacker.global_position
		if absf(w_offset.y) > height or absf(w_offset.x) > reach:
			continue
		if signf(w_offset.x) != float(attacker.facing) and absf(w_offset.x) > 20.0:
			continue
		worker.take_damage(amount)
		hit = true

	return hit
