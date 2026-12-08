extends RefCounted
## 跨场景保存本局双方的选人结果与对战模式。
##
## 用静态变量而不是 autoload：切换场景时静态变量会保留，
## 并且在脚本里 preload 后直接读写即可，不需要改 project.godot。
##
## 空字符串表示「还没选」，对战场景会回退到默认组合（土木工程 vs 软件工程）。

static var p1_character: StringName = &""
static var p2_character: StringName = &""

## true = 局域网联机模式：选专业界面按「各自选一个并同步」的规则走；
## false = 同屏联机：本地双栏各自选。
static var networked: bool = false


static func reset() -> void:
	p1_character = &""
	p2_character = &""


static func reset_all() -> void:
	reset()
	networked = false


static func has_selection() -> bool:
	return p1_character != &"" and p2_character != &""
