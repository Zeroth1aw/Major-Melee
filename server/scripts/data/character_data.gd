class_name CharacterData
extends Resource
##
##


@export var id: StringName = &""
@export var display_name: String = ""
@export var color: Color = Color.WHITE
@export var weapon_name: String = ""
@export var weapon_style: String = "sword"


@export_group("Stats")
@export var max_health := 100.0
@export var move_speed := 260.0
@export var jump_velocity := 640.0
@export var max_jumps := 2
@export var defense := 0.0


@export_group("Basic attack")
@export var attack_damage := 8.0
@export var attack_cooldown := 0.45
@export var attack_reach := 54.0
@export var attack_height := 80.0
@export var attack_windup := 0.08
@export var attack_active := 0.10
@export var attack_recovery := 0.16
@export var attack_knockback := 240.0


@export_group("Skills")
@export var skill_names: PackedStringArray = PackedStringArray()
@export var skill_cooldowns: PackedFloat32Array = PackedFloat32Array()
@export var skill_damages: PackedFloat32Array = PackedFloat32Array()
@export var skill_reach := 120.0
@export var skill_cast_time := 0.45
@export var skill_cast_point := 0.18


@export_group("Defense")
@export var block_reduction := 0.5
