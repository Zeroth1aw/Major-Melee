class_name CodeRain
extends ArenaEntity
##

const WORLD_SIZE := Vector2(1280.0, 720.0)
const DEFAULT_DURATION := 7.0
const DAMAGE := 10.0
const MAX_TOTAL_DAMAGE := 30.0
const FONT_SIZE := 20
const GLYPH_ADVANCE := 12.0
const LINE_HEIGHT := 31.0
const SCROLL_SPEED := 52.0
const TEXT_X := 44.0
const START_Y := 145.0
const INITIAL_LINES := 18
const SPAWN_INTERVAL := LINE_HEIGHT / SCROLL_SPEED

const BSOD_LINES := [
	"A process or thread crucial to system operation has unexpectedly exited or been terminated.",
	"",
	"If this is the first time you've seen this stop error screen, restart your computer.",
	"If this screen appears again, follow these steps:",
	"",
	"Check to make sure any new hardware or software is properly installed. If this is a new installation,",
	"ask your hardware or software manufacturer for any windows updates you might need.",
	"",
	"If problems continue, disable or remove any newly installed hardware or software. Disable BIOS memory options",
	"such as caching or shadowing. If you need to use Safe Mode to remove or disable components, restart",
	"your computer, press F8 to select Advanced Startup Options, and then select Safe Mode.",
	"",
	"Technical information:",
	"",
	"*** STOP: 0x000000F4 (0x00000003, 0x82702020, 0x82702194, 0x81123160)",
	"",
	"Beginning dump of physical memory",
	"Physical memory dump complete.",
]

var caster: Fighter
var duration := DEFAULT_DURATION

var _elapsed := 0.0
var _spawn_timer := 0.0
var _lines: Array[Dictionary] = []
var _next_text := 0
var _damage_dealt := 0.0


func setup(fighter: Fighter, seconds := DEFAULT_DURATION) -> void:
	caster = fighter
	duration = seconds


func _prefill_lines() -> void:
	_lines.clear()
	for i in INITIAL_LINES:
		_lines.append({
			"text": BSOD_LINES[i % BSOD_LINES.size()],
			"y": START_Y + float(i) * LINE_HEIGHT,
		})
	_next_text = INITIAL_LINES % BSOD_LINES.size()


func _physics_process(delta: float) -> void:
	_elapsed += delta

	for i in range(_lines.size() - 1, -1, -1):
		var line: Dictionary = _lines[i]
		line["y"] = float(line["y"]) + SCROLL_SPEED * delta

		if float(line["y"]) > WORLD_SIZE.y + LINE_HEIGHT:
			_lines.remove_at(i)
			continue

		if _try_hit_line(line):
			_lines.remove_at(i)

	_spawn_timer += delta
	while _spawn_timer >= SPAWN_INTERVAL:
		_spawn_timer -= SPAWN_INTERVAL
		_lines.append({
			"text": BSOD_LINES[_next_text % BSOD_LINES.size()],
			"y": -LINE_HEIGHT,
		})
		_next_text += 1

	if _elapsed >= duration:
		queue_free()
		return


func _try_hit_line(line: Dictionary) -> bool:
	var text := str(line["text"])
	if text.is_empty():
		return false
	if _damage_dealt >= MAX_TOTAL_DAMAGE:
		return false
	if caster == null or not is_instance_valid(caster):
		return false

	var text_width := float(text.length()) * GLYPH_ADVANCE
	var line_rect := Rect2(
		TEXT_X,
		float(line["y"]) - float(FONT_SIZE),
		text_width,
		float(FONT_SIZE) + 6.0
	)

	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var target_pos := target.global_position
		var hit_box := Rect2(target_pos.x - 20.0, target_pos.y - 74.0, 40.0, 74.0)
		if line_rect.intersects(hit_box):
			target.take_true_damage(DAMAGE, caster)
			_damage_dealt += DAMAGE
			if _damage_dealt >= MAX_TOTAL_DAMAGE:
				duration = minf(duration, _elapsed + 0.25)
			return true
	return false


func capture_view() -> Array:
	var lines := PackedVector2Array()
	for line in _lines:
		lines.append(Vector2(BSOD_LINES.find(line.text), line.y))
	return [_elapsed, duration, lines]


func _ready() -> void:
	_prefill_lines()
