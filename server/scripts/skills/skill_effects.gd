class_name SkillEffects
extends RefCounted
## Stateless skill effects. Persistent actions are owned by the fighter or
## by the arena entity that advances them on physics ticks.

const EMP_RADIUS := 320.0
const EMP_DAMAGE := 12.0
const EMP_DISCONNECT := 3.0
const JAMMER_DISCONNECT := 5.0
const WHALE_DURATION := 4.0
const BLESSING_DURATION := 6.0
const BLESSING_SPEED := 1.35
const BLESSING_DAMAGE := 1.20
const WET_RADIUS := 240.0
const STOPWATCH_ENEMY_MULT := 1.5
const STOPWATCH_SELF_MULT := 2.0 / 3.0
const WORKER_COUNT := 3
const WORKER_LIFETIME := 6.0
const DYNAMITE_DAMAGE := 12.0


static func cast(caster: Fighter, key: StringName) -> void:
	match key:
		"electronic_0":
			_emp_blast(caster)
		"electronic_1":
			caster.draw_stun_gun()
		"electronic_2":
			_place_jammer(caster)
		"civil_0":
			caster.start_drill_dash()
		"civil_1":
			_throw_dynamite(caster)
		"civil_2":
			caster.build_tower_crane()
		"hydro_0":
			_cast_wave(caster)
		"hydro_1":
			_summon_whales(caster)
		"hydro_2":
			_cast_sea_blessing(caster)
		"management_0":
			_throw_sigma(caster)
		"management_1":
			_press_stopwatch(caster)
		"management_2":
			_summon_workers(caster)
		"software_0":
			_throw_bug(caster)
		"software_1":
			caster.start_rewind_sequence()
		"software_2":
			caster.spawn_code_rain()
		"traffic_0":
			caster.raise_red_light()
		"traffic_1":
			caster.enter_phantom()
		"traffic_2":
			_summon_truck(caster)
		_:
			push_error("Unknown skill: %s" % key)


static func _throw_dynamite(caster: Fighter) -> void:
	var target := caster.nearest_opponent()
	var target_pos := caster.global_position + Vector2(float(caster.facing) * 260.0, -36.0)
	if target != null:
		target_pos = target.global_position + Vector2(0.0, -36.0)
	var dynamite := DynamiteProjectile.new()
	dynamite.setup(caster, DYNAMITE_DAMAGE)
	caster.get_parent().add_child(dynamite)
	dynamite.launch(caster.global_position + Vector2(float(caster.facing) * 26.0, -52.0), target_pos)


static func _throw_bug(caster: Fighter) -> void:
	var bug := BugProjectile.new()
	bug.setup(caster, caster.facing)
	caster.get_parent().add_child(bug)
	bug.global_position = caster.global_position + Vector2(caster.facing * 22.0, -42.0)


static func _summon_truck(caster: Fighter) -> void:
	var truck := Truck.new()
	truck.setup(caster, caster.facing)
	caster.get_parent().add_child(truck)
	truck.global_position = caster.global_position + Vector2(float(caster.facing) * 40.0, 0.0)


static func _emp_blast(caster: Fighter) -> void:
	for node in caster.arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		if caster.global_position.distance_to(other.global_position) > EMP_RADIUS:
			continue
		var dir := signf(other.global_position.x - caster.global_position.x)
		# EMP blocks ultimate charge immediately when the jammer is equipped.
		if caster.skills.key(2) == &"electronic_2":
			caster.lock_l_charge(EMP_DISCONNECT)
		other.take_damage(EMP_DAMAGE, caster, Vector2(dir * 140.0, -100.0), false)
		other.apply_disconnect(EMP_DISCONNECT)


static func _place_jammer(caster: Fighter) -> void:
	var jammer := Jammer.new()
	jammer.setup(caster)
	caster.get_parent().add_child(jammer)
	jammer.global_position = caster.global_position + Vector2(float(caster.facing) * 18.0, 0.0)
	# Block ultimate charge while a jammer is active to prevent repeated casts.
	caster.block_l_charge(JAMMER_DISCONNECT)

	for node in caster.arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var other := node as Fighter
		if not other.is_dead:
			other.apply_disconnect(JAMMER_DISCONNECT)

	caster.effect_requested.emit("emp")


static func _cast_wave(caster: Fighter) -> void:
	var wave := TsunamiWave.new()
	wave.setup(caster, caster.facing)
	caster.get_parent().add_child(wave)
	wave.global_position = caster.global_position + Vector2(float(caster.facing) * 40.0, 0.0)


static func _summon_whales(caster: Fighter) -> void:
	var orbit := WhaleOrbit.new()
	orbit.setup(caster, WHALE_DURATION)
	caster.get_parent().add_child(orbit)
	orbit.global_position = caster.global_position


static func _cast_sea_blessing(caster: Fighter) -> void:
	caster.buffs.add(FighterBuffs.SEA_BLESSING, BLESSING_DURATION, 0.0, BLESSING_SPEED, BLESSING_DAMAGE)
	for node in caster.arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead or other.is_crane_mounted():
			continue
		if caster.global_position.distance_to(other.global_position) <= WET_RADIUS:
			other.apply_wet()


static func _throw_sigma(caster: Fighter) -> void:
	var target := caster.nearest_opponent()
	var aim := caster.global_position + Vector2(float(caster.facing) * 320.0, -60.0)
	if target != null:
		aim = target.global_position + Vector2(0.0, -50.0)
	var sigma := SigmaProjectile.new()
	sigma.setup(caster)
	caster.get_parent().add_child(sigma)
	sigma.global_position = caster.global_position + Vector2(float(caster.facing) * 26.0, -70.0)
	sigma.launch(aim)


static func _press_stopwatch(caster: Fighter) -> void:
	for node in caster.arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		other.stretch_skill_cooldowns(STOPWATCH_ENEMY_MULT, true)
	caster.stretch_skill_cooldowns(STOPWATCH_SELF_MULT)


static func _summon_workers(caster: Fighter) -> void:
	for i in WORKER_COUNT:
		var worker := ConstructionWorker.new()
		worker.setup(caster, WORKER_LIFETIME)
		caster.get_parent().add_child(worker)
		var offset := Vector2(float(caster.facing) * (40.0 + 26.0 * float(i)), -10.0)
		worker.global_position = caster.global_position + offset
