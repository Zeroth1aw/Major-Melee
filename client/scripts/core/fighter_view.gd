class_name FighterView
extends RefCounted

const CHARACTER_VISUAL_SCENES := {
	&"software": preload("res://scenes/characters/software_visual.tscn"),
	&"electronic": preload("res://scenes/characters/electronic_visual.tscn"),
	&"civil": preload("res://scenes/characters/civil_visual.tscn"),
	&"hydro": preload("res://scenes/characters/hydro_visual.tscn"),
	&"management": preload("res://scenes/characters/management_visual.tscn"),
	&"traffic": preload("res://scenes/characters/traffic_visual.tscn"),
}

var _body: Node2D


func bind(fighter: FighterReplica) -> void:
	var scene: PackedScene = CHARACTER_VISUAL_SCENES.get(fighter.character_id)
	_body = fighter.get_node("Visual")
	_body.visible = scene == null
	if scene != null:
		_body = scene.instantiate()
		fighter.add_child(_body)
	_body.bind_fighter(fighter)
	fighter.animation_changed.connect(_body.play_anim)
	fighter.died.connect(_on_death)
	if fighter.character_id == &"interdisciplinary":
		var ghost := SkillGhost.new()
		ghost.setup(fighter, fighter.skills.keys)
		fighter.add_child(ghost)


func face(direction: int) -> void:
	if _body != null:
		_body.set_facing(direction)


func _on_death(fighter: FighterReplica) -> void:
	if _body.get("handles_death_pose") != true:
		_body.rotation = -PI / 2.0 * fighter.facing
