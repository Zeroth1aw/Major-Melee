class_name RewindHistory
extends RefCounted
## Sample simulation time so loading and result screens never age a rewind.

const INTERVAL := 0.1
const DISTANCE := 1.5
var _time := 0.0
var _next := 0.0
var _samples: Array[Dictionary] = []


func due(delta: float) -> bool:
	_time += delta
	return _time >= _next


func record(sample: Dictionary) -> void:
	_next += INTERVAL
	sample.time = _time
	_samples.append(sample)
	while _samples.size() > 1 and _samples[1].time <= _time - DISTANCE:
		_samples.pop_front()


func consume() -> Dictionary:
	var sample := {} if _samples.is_empty() else _samples[0]
	_samples.clear()
	_next = _time
	return sample
