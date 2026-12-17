class_name TitleRunners
extends Node2D
## Six characters run and jump across the title screen.

const SCENES := {
	&"civil": preload("res://scenes/characters/civil_visual.tscn"),
	&"hydro": preload("res://scenes/characters/hydro_visual.tscn"),
	&"software": preload("res://scenes/characters/software_visual.tscn"),
	&"electronic": preload("res://scenes/characters/electronic_visual.tscn"),
	&"management": preload("res://scenes/characters/management_visual.tscn"),
	&"traffic": preload("res://scenes/characters/traffic_visual.tscn"),
}

const SPEED_MIN := 180.0
const SPEED_MAX := 250.0
const SCALE := 0.55
const FEET_OFFSET := 70.0            # Character scenes are centered above the feet.
const GROUND_Y := 566.0              # Foot height at the waterline.
const EXIT_X := 1380.0
const JUMP_VELOCITY := -540.0
const GRAVITY := 1500.0
const SPAWN_MIN := 4.0
const SPAWN_MAX := 6.5

var _bag: Array[StringName] = []
var _spawn_in := 1.6
var _runners: Array[Dictionary] = []


func _ready() -> void:
	_refill_bag()


func _refill_bag() -> void:
	_bag.clear()
	var ids: Array = SCENES.keys()
	ids.shuffle()
	_bag.append_array(ids)


func _process(delta: float) -> void:
	_spawn_in -= delta
	if _spawn_in <= 0.0:
		_spawn_runner()
		_spawn_in = randf_range(SPAWN_MIN, SPAWN_MAX)

	var finished: Array[int] = []
	for i in _runners.size():
		var r: Dictionary = _runners[i]
		r["x"] = float(r["x"]) + float(r["speed"]) * delta
		if bool(r["jumping"]):
			r["vy"] = float(r["vy"]) + GRAVITY * delta
			r["jy"] = float(r["jy"]) + float(r["vy"]) * delta
			if float(r["jy"]) >= 0.0:
				r["jumping"] = false
				r["jy"] = 0.0
				r["visual"].play_anim("run")
				r["jumps_left"] = int(r["jumps_left"]) - 1
				r["next_jump"] = randf_range(0.6, 1.3)
		elif int(r["jumps_left"]) > 0:
			r["next_jump"] = float(r["next_jump"]) - delta
			if float(r["next_jump"]) <= 0.0:
				r["jumping"] = true
				r["vy"] = JUMP_VELOCITY
				r["visual"].play_anim("jump")
		var visual: Node2D = r["visual"]
		visual.position = Vector2(float(r["x"]), GROUND_Y + float(r["jy"]))
		if float(r["x"]) > EXIT_X:
			finished.append(i)
	for i in finished:
		_runners[i]["visual"].queue_free()
		_runners.remove_at(i)


func _spawn_runner() -> void:
	if _bag.is_empty():
		_refill_bag()
	var id: StringName = _bag.pop_front()
	var visual: Node2D = SCENES[id].instantiate()
	visual.scale = Vector2(SCALE, SCALE)
	add_child(visual)
	visual.set_facing(1)
	visual.play_anim("run")
	var runner := {
		"visual": visual,
		"x": -120.0,
		"speed": randf_range(SPEED_MIN, SPEED_MAX),
		"jumps_left": randi_range(1, 3),
		"next_jump": randf_range(0.7, 1.5),
		"jumping": false,
		"vy": 0.0,
		"jy": 0.0,
	}
	visual.position = Vector2(float(runner["x"]), GROUND_Y)
	_runners.append(runner)
