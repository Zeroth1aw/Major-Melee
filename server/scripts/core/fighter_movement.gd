class_name FighterMovement
extends RefCounted

const GRAVITY := 1900.0
const MAX_FALL_SPEED := 950.0
const GROUND_ACCEL := 2600.0
const AIR_ACCEL := 1700.0
const GROUND_FRICTION := 2800.0
const AIR_FRICTION := 500.0
const COYOTE_TIME := 0.10
const BUFFER_TIME := 0.12

var jumps := 0
var grace := 0.0
var buffer := 0.0


func gravity(body: CharacterBody2D, delta: float) -> void:
	if body.is_on_floor() and body.velocity.y >= 0.0:
		body.velocity.y = 0.0
	else:
		body.velocity.y = minf(body.velocity.y + GRAVITY * delta, MAX_FALL_SPEED)


func steer(body: Fighter, speed: float, delta: float) -> void:
	var ground := body.is_on_floor()
	if absf(body.input_axis) > 0.01:
		var accel := GROUND_ACCEL if ground else AIR_ACCEL
		body.velocity.x = move_toward(body.velocity.x, body.input_axis * speed, accel * delta)
		body.facing = 1 if body.input_axis > 0.0 else -1
	else:
		var friction := GROUND_FRICTION if ground else AIR_FRICTION
		body.velocity.x = move_toward(body.velocity.x, 0.0, friction * delta)


func try_jump(body: Fighter) -> bool:
	if buffer <= 0.0:
		return false
	var ground := body.is_on_floor()
	if (ground or grace > 0.0) and jumps == 0:
		jumps = 1
	elif not ground and jumps < body.data.max_jumps:
		jumps += 1
	else:
		return false
	body.velocity.y = -body.data.jump_velocity
	buffer = 0.0
	grace = 0.0
	return true
