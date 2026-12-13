class_name MatchArena
extends Node2D

signal resolved(winner: int, states: Array)
signal snapshot(tick: int, fighters: Array, entities: Array, ids: PackedInt64Array)
signal presentation_event(player_id: int, event: String)

const FIGHTER := preload("res://scenes/fighter.tscn")
const WIDTH := 1280.0
const FLOOR := 640.0
const INTERDISCIPLINARY_COLORS: Array[Color] = [
	Color("#4fd1c5"), Color("#ef75c4"), Color("#9caaff"), Color("#e8eaf0"), Color("#ff957b"),
]

var fighters: Dictionary[int, Fighter] = {}
var _resolved := false


func populate(roster: Dictionary) -> Array:
	process_mode = PROCESS_MODE_DISABLED
	process_physics_priority = 100
	var index := 0
	var views := []
	var colors := INTERDISCIPLINARY_COLORS.duplicate()
	colors.shuffle()
	for id: int in roster:
		var member: Dictionary = roster[id]
		var fighter := FIGHTER.instantiate() as Fighter
		fighter.player_index = id
		var spawn := _spawn_x(index, roster.size())
		fighter.position = Vector2(spawn, FLOOR)
		add_child(fighter)
		var skills: Array[StringName] = []
		skills.assign(member.skills)
		fighter.setup_character(member.character, skills)
		fighter.died.connect(_on_death)
		fighter.effect_requested.connect(func(event: String) -> void: presentation_event.emit(id, event))
		fighter.skill_activated.connect(func(_slot: int, _name: String) -> void: presentation_event.emit(id, "skill_cast"))
		fighters[id] = fighter
		var display := fighter.presentation()
		if member.character == SkillCatalog.INTERDISCIPLINARY_ID:
			display.color = colors.pop_back()
		views.append({"player_id": id, "character": member.character, "skills": member.skills,
			"position": fighter.position, "display": display})
		index += 1
	return views


func input_for(id: int, sequence: int, axis: float, held: int, pressed: int) -> void:
	var fighter := fighters.get(id) as Fighter
	if fighter and not fighter.is_dead:
		var input: NetworkInput = fighter.get_node("NetworkInput")
		input.receive(sequence, axis, held, pressed)


func forfeit(id: int) -> void:
	var fighter := fighters.get(id) as Fighter
	if fighter and not fighter.is_dead:
		fighter._die()


func _on_death(_fighter: Fighter) -> void:
	_resolve_after_tick.call_deferred()


func _resolve_after_tick() -> void:
	if _resolved or not is_inside_tree():
		return
	var survivors: Array[int] = []
	for id: int in fighters:
		if not fighters[id].is_dead:
			survivors.append(id)
	if survivors.size() > 1:
		return
	_resolved = true
	process_mode = PROCESS_MODE_DISABLED
	resolved.emit(survivors[0] if not survivors.is_empty() else 0, capture_fighters())


func capture_fighters() -> Array:
	var states := []
	for id: int in fighters:
		states.append([id, fighters[id].get_network_snapshot()])
	return states


func _physics_process(_delta: float) -> void:
	var tick := Engine.get_physics_frames()
	if tick % 2 != 0:
		return
	var entities := []
	var ids := PackedInt64Array()
	for child in get_children():
		var entity := child as ArenaEntity
		if entity == null or entity.is_queued_for_deletion():
			continue
		var id := entity.get_instance_id()
		ids.append(id)
		entities.append([id, entity.get_script().get_global_name(), entity.global_position, entity.capture_view()])
	snapshot.emit(tick, capture_fighters(), entities, ids)


func _spawn_x(index: int, roster_size: int) -> float:
	if roster_size == 2:
		return 400.0 if index == 0 else 880.0
	return WIDTH * (index + 1) / (roster_size + 1)
