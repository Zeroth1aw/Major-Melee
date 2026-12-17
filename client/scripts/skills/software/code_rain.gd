class_name CodeRain
extends Node2D
##

const WORLD_SIZE := Vector2(1280.0, 720.0)
const DEFAULT_DURATION := 7.0
const DAMAGE := 10.0
const MAX_TOTAL_DAMAGE := 30.0
const FONT_SIZE := 20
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

var duration := DEFAULT_DURATION

var _elapsed := 0.0
var _spawn_timer := 0.0
var _lines: Array[Dictionary] = []
var _next_text := 0
var _damage_dealt := 0.0
var _font: Font


func _ready() -> void:
	z_index = -5

	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray([
		"Consolas", "Courier New", "Lucida Console", "monospace",
	])
	_font = system_font


func _draw() -> void:
	var alpha := 1.0
	alpha = minf(alpha, _elapsed / 0.15)
	alpha = minf(alpha, maxf((duration - _elapsed) / 0.4, 0.0))

	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.0, 0.0, 0.67, 1.0 * alpha), true)

	for line in _lines:
		var text := str(line["text"])
		if text.is_empty():
			continue
		var y := float(line["y"])
		if y < 140.0 or y > WORLD_SIZE.y + LINE_HEIGHT:
			continue
		draw_string(
			_font, Vector2(TEXT_X, y), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color(1.0, 1.0, 1.0, 0.95 * alpha)
		)

func apply_view(values: Array) -> void:
	_elapsed = values[0]
	duration = values[1]
	_lines.clear()
	for line in values[2]:
		_lines.append({"text": BSOD_LINES[int(line.x)], "y": line.y})
