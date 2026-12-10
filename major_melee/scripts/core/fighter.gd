class_name Fighter
extends CharacterBody2D
## 通用火柴人战斗模板（七个专业共用）。
##
## ★ 数值在哪调：
##   - 单个专业的血量/速度/伤害/冷却等 → res://scripts/data/character_db.gd 的 _build()
##   - 每个字段的含义与单位            → res://scripts/data/character_data.gd
##   - 通用物理手感（重力/加速度/跳跃缓冲/硬直）→ 本文件下面的常量区
##
## ★ 动画在哪看：
##   - 各动作的姿势画法 → res://scripts/stickman_visual.gd 的 _draw_stickman()
##   - 状态 → 动画名的对应关系 → 本文件底部的 _anim_for_state()
##
## 设计约定：
##   - 输入由子节点 FighterInput 提供，本脚本不直接读键盘；
##     以后接 AI / 联机，只要调用 set_move_axis / set_blocking / request_* 即可。
##   - 渲染通过 Visual 节点的 bind_fighter / play_anim / set_facing 三个方法驱动，
##     换成 AnimatedSprite2D 包装脚本时战斗逻辑不用改。
##   - 所有数值都来自 data（CharacterData），本脚本只负责行为。

# --- 对外信号（HUD、音效、特效、成就系统都可以连） -------------------------
signal health_changed(current: float, maximum: float)   # 血量变化
signal state_changed(current: String, previous: String) # 状态切换
signal cooldown_changed(slot: int, remaining: float, total: float) # 技能冷却变化
signal damaged(amount: float, attacker: Fighter)        # 受到伤害
signal died(fighter: Fighter)                           # 死亡
signal animation_changed(anim: String)                  # 请求播放的动画名
signal skill_activated(slot: int, skill_name: String)   # 技能释放
signal buffs_changed()                                  # 增益列表变化
signal bug_status_changed(active: bool, remaining: float) # BUG 状态变化（按键互换）
signal code_blade_toggled(active: bool)                 # 代码剑刃亮起 / 熄灭
signal skill_failed(slot: int, sigma_stacks: int)       # 技能因 σ 判定失败

## 角色状态机。每个状态通常对应一个动画（见 _anim_for_state）。
enum State { IDLE, RUN, JUMP, FALL, ATTACK, SKILL, BLOCK, HIT, DEAD, OPERATE }

# --- 通用物理手感（所有专业共用，想统一调手感就改这里） ---------------------
const GRAVITY := 1900.0            # 重力加速度，越大下落越快
const MAX_FALL_SPEED := 950.0      # 最大下落速度，避免越掉越快
const GROUND_ACCEL := 2600.0       # 地面水平加速度
const AIR_ACCEL := 1700.0          # 空中水平加速度
const GROUND_FRICTION := 2800.0    # 地面摩擦（松手后的减速）
const AIR_FRICTION := 500.0        # 空中摩擦
const JUMP_BUFFER_TIME := 0.12     # 跳跃预输入时间（提前按也生效）
const COYOTE_TIME := 0.10          # 走出平台后仍可起跳的宽限时间
const HITSTUN_TIME := 0.20         # 受击硬直时间
const MAX_DAMAGE_REDUCTION := 0.9  # 减伤率上限（最多减 90%）

# --- 软件工程专属参数（其他专业用不到） -------------------------------------
const REWIND_SECONDS := 1.5        # ctrl+z 回滚到多少秒前
const REWIND_ANIM_DURATION := 0.7  # 头顶 ctrl+z 键帽动画时长
const REWIND_APPLY_DELAY := 0.16   # 键帽按下后延迟多久真正回滚
const SNAPSHOT_INTERVAL := 0.1     # 历史快照采样间隔（秒），越小越精确
const HISTORY_KEEP := 2.0          # 快照保留时长（秒）

# --- 电子信息专属参数 -------------------------------------------------------
const EMP_RADIUS := 320.0          # 电磁脉冲作用半径（加大后的圆形范围）
const EMP_DAMAGE := 12.0           # 电磁脉冲伤害
const EMP_DISCONNECT := 3.0        # 电磁脉冲造成的断网时长
const STUN_DAMAGE := 5.0           # 电击枪伤害（范围与普攻相同）
const JAMMER_DISCONNECT := 5.0     # 干扰器造成的断网时长
# 长矛突刺的实际判定距离：握柄到矛尖 131.2px + 突刺锚点前移 30px ≈ 161px，
# 取 160 让判定和矛的视觉长度一致（data.attack_reach 保留给电击枪用）。
const SPEAR_REACH := 160.0

# --- 海洋与水利专属参数 -----------------------------------------------------
const WATERBALL_DAMAGE := 8.0      # 水球命中伤害
const WAVE_DAMAGE := 10.0          # 海浪命中伤害
const WHALE_DURATION := 4.0        # 鲸鱼围着自己转圈的持续时间
const BLESSING_DURATION := 6.0     # 海之眷顾持续时间
const BLESSING_SPEED := 1.35       # 海之眷顾移速倍率
const BLESSING_DAMAGE := 1.20      # 海之眷顾伤害倍率（+20%）
const WET_DURATION := 4.0          # 潮湿持续时间
const WET_SPEED_MULT := 0.65       # 潮湿时的移速倍率
const WET_RADIUS := 240.0          # 海之眷顾把周围敌人打湿的半径
const STUN_DURATION := 0.7         # 鲸鱼撞击造成的眩晕时长

# --- 工业工程与工程管理专属参数 ---------------------------------------------
const SIGMA_CHANCE := [1.0, 0.8, 0.5]   # 身上有 0/1/2 个 σ 时的技能释放概率（3 个及以上为 0）
const SIGMA_MAX := 9                     # σ 最多显示到 9 个
const STOPWATCH_ENEMY_MULT := 1.5        # 秒表：对方剩余冷却 ×1.5（不超过总冷却）
const STOPWATCH_SELF_MULT := 2.0 / 3.0   # 秒表：自己剩余冷却 ×2/3
const WORKER_COUNT := 3                  # L 召唤的工人数量
const WORKER_LIFETIME := 6.0             # 工人存在时间

# --- 土木工程专属参数 -------------------------------------------------------
const DRILL_SPEED := 900.0         # 钻头冲击的冲刺速度（像素/秒）
const DRILL_MAX_TIME := 2.0        # 冲刺最长持续时间（秒，正常情况下会先撞到边界）
const DRILL_HIT_RANGE := 58.0      # 冲刺命中距离
const DRILL_DAMAGE := 16.0         # 钻头冲击命中伤害
const DRILL_KNOCKBACK := 330.0     # 钻头冲击击退力度
const DYNAMITE_DAMAGE := 12.0      # 炸药包中心爆炸伤害（边缘按距离衰减）
const CRANE_FALL_DAMAGE := 20.0    # 塔吊倒塌后角色摔落伤害

# --- 交通工程专属参数 -------------------------------------------------------
const TICKET_DAMAGE := 10.0        # 红灯罚单单次伤害
const TICKET_MAX := 2              # 红灯最多扣血次数
const TICKET_CD := 0.6             # 罚单扣血间隔（秒）
const TICKET_RANGE := 320.0        # 红灯作用半径（敌人在范围内朝我方移动才吃罚单）
const RED_LIGHT_DURATION := 3.5    # 红灯立起持续时间
const PHANTOM_DURATION := 3.0      # 绿灯虚化持续时间
const TRUCK_DAMAGE := 20.0         # 大货车撞击伤害
const TRUCK_KNOCKBACK := 480.0     # 大货车击飞水平力度
const TRUCK_STUN := 2.0            # 大货车撞晕（倒地昏迷）时长

# --- 角色专属视觉层 ---------------------------------------------------------
# 有正式美术的专业在这里登记；没登记的专业继续使用 Visual 里的占位火柴人。
# 软件工程：像素风程序员少女 + 代码剑（scripts/software_visual.gd）
# 电子信息：示波器护目镜 + 宙斯之矛 + 电击枪（scripts/electronic_visual.gd）
const CHARACTER_VISUAL_SCENES := {
	&"software": preload("res://scenes/characters/software_visual.tscn"),
	&"electronic": preload("res://scenes/characters/electronic_visual.tscn"),
	&"civil": preload("res://scenes/characters/civil_visual.tscn"),
	&"hydro": preload("res://scenes/characters/hydro_visual.tscn"),
	&"management": preload("res://scenes/characters/management_visual.tscn"),
	&"traffic": preload("res://scenes/characters/traffic_visual.tscn"),
}

const GameState = preload("res://scripts/core/game_state.gd")
const INTERDISCIPLINARY_ID := &"interdisciplinary"

# --- 可调导出项（在场景检查器里也能改） -------------------------------------
@export var player_index := 1                  # 1 = P1，2 = P2（决定读哪套输入）
@export var character_id: StringName = &"civil" # 专业 id，对应 CharacterDB 里的条目

# --- 运行时数据 -------------------------------------------------------------
var data: CharacterData     # 当前专业的数值表
var health := 0.0           # 当前血量
var facing := 1             # 朝向：1 右，-1 左
var state: State = State.IDLE
var state_time := 0.0       # 当前状态已持续时间
var is_dead := false

var input_axis := 0.0       # -1~1，由 FighterInput 每帧写入
var _block_held := false    # 是否按住格挡

var _spawn_position := Vector2.ZERO  # 出生点，用于回合重置
var _visual: Node = null             # Visual 节点（火柴人或未来的 AnimatedSprite2D）
var _character_visual: Node = null   # 当前专业的专属视觉层（如电子信息的精灵图）
var _current_anim := ""              # 当前动画名，避免重复播放

var _jumps_used := 0        # 本次腾空已用跳跃次数
var _coyote_timer := 0.0
var _jump_buffer := 0.0
var _attack_buffer := 0.0
var _attack_timer := 0.0    # 本次普攻已进行时间
var _attack_hit := false    # 本次普攻是否已命中（防止一次攻击多段伤害）
var _attack_cd := 0.0       # 普攻剩余冷却
var _pending_skill := -1    # 等待执行的技能槽（-1 表示无）
var _skill_cast_slot := -1
var _skill_cast_timer := 0.0
var _skill_hit := false
var _skill_cooldowns: Array[float] = [0.0, 0.0, 0.0]  # 三个技能各自的剩余冷却
# --- L 技能充能制 ---
# L 不再走冷却：普攻/技能命中充能，充满才能释放，施放后清零。
const L_CHARGE_MAX := 100.0
const L_CHARGE_PER_HIT := 10.0    # 每次命中充能（方案 A：统一命中充能）
const L_CHARGE_START := 30.0      # 开局自带充能
var _l_charge := L_CHARGE_START
var _l_hint_time := 0.0           # 「充能不足」头顶提示剩余时间
var _was_on_floor := true         # 上一帧是否在地面（落地音效用）
var _death_visual: Node = null    # 死亡时被放倒的视觉层（重置时恢复）
var _death_rotation := 0.0        # 放倒前的原始旋转
var _extra_skill_keys: Array[StringName] = []  # 交叉工程的技能选择（原角色id_槽位），空 = 非交叉工程或未选
var _skill_ghost: SkillGhost = null            # 交叉工程施法时的原角色幽灵视觉层
var _hitstun := 0.0
var _buffs: Array[Dictionary] = []  # 增益列表：{id, remaining, defense_bonus, speed_mult}

# --- 软件工程专属运行时状态 -------------------------------------------------
var code_blade_active := false        # Tab 切换：代码剑刃是否亮起（灰 -> 白）
var _bug_time := 0.0                  # 剩余 BUG 状态时间（左右/攻击格挡互换）
var _rewind_anim_time := 0.0          # 头顶 ctrl+z 键帽动画剩余时间
var _rewind_delay := -1.0             # 延迟回滚计时（<0 表示没有待执行的回滚）
var _snapshot_timer := 0.0            # 快照采样计时
var _history: Array[Dictionary] = []  # ctrl+z 用的历史快照
var _software_operating := false      # 蓝屏期间原地操作电脑（锁定输入）
var _code_rain: CodeRain = null       # 当前蓝屏节点，节点释放时解除操作

# --- 电子信息专属运行时状态 -------------------------------------------------
var _stun_gun_out := false            # K 掏出电击枪后为 true；E 发射或再按 K 收起
var _stun_shot := false               # 本次普攻是否使用电击枪
var _pending_stun_shot := false       # E 的电击请求
var _disconnect_time := 0.0           # 断网剩余时间（>0 时不能进行任何操作）
var _wet_time := 0.0                  # 潮湿剩余时间（移速降低）
var _stun_time := 0.0                 # 眩晕剩余时间（不能操作）
var _sigma_stacks := 0                # 身上累积的 σ 数量（影响技能释放概率）
var _sigma_fail_time := 0.0           # 技能释放失败后的提示时间

# --- 土木工程专属运行时状态 -------------------------------------------------
var _dash_active := false          # 是否正在钻头冲刺
var _dash_timer := 0.0
var _dash_hit_done := false
var _crane: TowerCrane = null      # 自己操作的塔吊
var _crane_mounted := false        # 是否正坐在塔吊顶上
var _pending_fall_damage := 0.0    # 塔吊倒塌后待结算的摔落伤害

# --- 交通工程专属运行时状态 -------------------------------------------------
var _phantom := false              # K 绿灯虚化状态（免疫伤害、透明）
var _phantom_time := 0.0           # 虚化剩余时间
var _red_light_time := 0.0         # J 红灯剩余时间（>0 时红灯生效）
var _ticket_hits := 0              # 本次红灯已造成的罚单次数
var _ticket_cd := 0.0              # 罚单扣血间隔

# --- 联机支持（局域网对战） -------------------------------------------------
var is_network_remote := false     # 客户端上的远端视图：不模拟，只插值服务器快照
var _snap_position := Vector2.ZERO # 服务器快照位置（插值目标）
var _snap_velocity := Vector2.ZERO
var _snap_facing := 1
var _snap_health := 0.0
var _snap_state := State.IDLE
var _snap_is_dead := false
var _remote_interp_speed := 18.0   # 远端位置插值速度（越大越跟手、越易抖）


func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 2   # 角色在 2 层
	collision_mask = 1    # 只和地形（1 层）碰撞，角色之间可互相穿过
	_visual = get_node_or_null("Visual")
	_spawn_position = global_position
	setup_character(character_id)


## 冷却、增益、BUG 倒计时、回滚快照。
## 这些计时影响战斗结果，统一由物理帧推进，避免渲染帧率改变手感。
func _tick_combat_timers(delta: float) -> void:
	if data == null:
		return
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	for slot in _skill_cooldowns.size():
		if _skill_cooldowns[slot] > 0.0:
			_skill_cooldowns[slot] = maxf(_skill_cooldowns[slot] - delta, 0.0)
			if _skill_cooldowns[slot] <= 0.0:
				cooldown_changed.emit(slot, 0.0, _skill_total(slot))
	_tick_buffs(delta)
	_tick_software_status(delta)
	_record_snapshot(delta)
	# 断网倒计时：到 0 时恢复可控
	if _disconnect_time > 0.0:
		_disconnect_time = maxf(_disconnect_time - delta, 0.0)
		if _disconnect_time <= 0.0 and state != State.OPERATE and state != State.DEAD:
			_set_state(State.IDLE, true)
	if _wet_time > 0.0:
		_wet_time = maxf(_wet_time - delta, 0.0)
	if _stun_time > 0.0:
		_stun_time = maxf(_stun_time - delta, 0.0)
	if _sigma_fail_time > 0.0:
		_sigma_fail_time = maxf(_sigma_fail_time - delta, 0.0)
	if _l_hint_time > 0.0:
		_l_hint_time = maxf(_l_hint_time - delta, 0.0)
	if _phantom:
		_phantom_time = maxf(_phantom_time - delta, 0.0)
		if _phantom_time <= 0.0:
			_exit_phantom()
	if _red_light_time > 0.0:
		_red_light_time = maxf(_red_light_time - delta, 0.0)


## 每物理帧的执行顺序：处理硬直/死亡 -> 重力 -> 格挡/移动/跳跃 -> 攻击技能 -> 位移 -> 更新状态
func _physics_process(delta: float) -> void:
	if data == null:
		return
	# 联机：远端视图不模拟，只平滑插值到服务器快照位置
	if is_network_remote:
		position = position.lerp(_snap_position, clampf(delta * _remote_interp_speed, 0.0, 1.0))
		return
	_tick_combat_timers(delta)

	# 交通工程 J：红灯立起期间，持续检测朝我方移动的敌人（吃罚单）
	if _red_light_time > 0.0:
		_update_red_light(delta)

	# 坐在塔吊顶上操作：锁定位置，A/D 转发为控制大臂摆动
	if _crane_mounted:
		if _crane != null and is_instance_valid(_crane):
			global_position = _crane.top_position()
			_crane.set_aim_axis(input_axis)
		velocity = Vector2.ZERO
		return

	# 断网：优先于“操作电脑”等持续性动作，不能进行任何操作但仍受重力/可被攻击
	if _disconnect_time > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		_apply_gravity(delta)
		move_and_slide()
		return

	# 眩晕：短暂失去控制（鲸鱼撞击），同样只受重力
	if _stun_time > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		_apply_gravity(delta)
		move_and_slide()
		return

	# 软件工程 L：蓝屏持续期间原地操作电脑，不响应任何输入
	if _software_operating:
		if is_dead:
			_software_operating = false
			_code_rain = null
			return
		state_time += delta
		if state != State.OPERATE:
			_set_state(State.OPERATE)
		velocity.x = 0.0
		_apply_gravity(delta)
		move_and_slide()
		if _code_rain == null or not is_instance_valid(_code_rain):
			_software_operating = false
			_code_rain = null
			_set_state(State.IDLE)
		return

	state_time += delta
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)

	if state == State.DEAD:
		_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		move_and_slide()
		return

	if state == State.HIT:
		_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, AIR_FRICTION * delta)
		_hitstun -= delta
		move_and_slide()
		if _hitstun <= 0.0:
			_set_state(State.FALL)
			_refresh_locomotion()
		return

	# 土木工程：钻头冲刺期间接管移动
	if _dash_active:
		_update_drill_dash(delta)
		move_and_slide()
		if is_on_wall() or global_position.x <= 42.0 or global_position.x >= 1238.0:
			_end_drill_dash()
		if is_on_floor():
			_jumps_used = 0
		_apply_facing()
		return

	_apply_gravity(delta)

	# 攻击/技能期间有硬直，不响应移动、跳跃、格挡
	var acting := state == State.ATTACK or state == State.SKILL
	if not acting:
		_update_block(delta)
		if state != State.BLOCK:
			_update_movement(delta)
			_try_jump()
		_handle_actions()

	_update_action_timers(delta)
	move_and_slide()

	if is_on_floor():
		_jumps_used = 0
		_coyote_timer = COYOTE_TIME
		if not _was_on_floor and velocity.y >= 0.0:
			AudioManager.play("land")
		_was_on_floor = true
		if _pending_fall_damage > 0.0:
			var fall_damage := _pending_fall_damage
			_pending_fall_damage = 0.0
			take_true_damage(fall_damage)
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		_was_on_floor = false

	_refresh_locomotion()
	_apply_facing()


# ============================================================================
# 联机：快照读/写
# ============================================================================

## 服务器用：把当前状态打包成可网络传输的快照。
func get_network_snapshot() -> Dictionary:
	return {
		"px": position.x, "py": position.y,
		"vx": velocity.x, "vy": velocity.y,
		"f": facing,
		"h": health,
		"s": int(state),
		"d": is_dead,
		"cd": [_skill_cooldowns[0], _skill_cooldowns[1], _skill_cooldowns[2]],
		"lc": _l_charge,
		"acd": _attack_cd,
		"buffs": _buffs,
		"bug": _bug_time,
		"disc": _disconnect_time,
		"wet": _wet_time,
		"stun": _stun_time,
		"sigma": _sigma_stacks,
		"sfail": _sigma_fail_time,
		"blade": code_blade_active,
		"gun": _stun_gun_out,
		"phantom": _phantom,
		"red": _red_light_time,
	}


## 客户端用：应用服务器快照（远端视图会在 _physics_process 里插值到目标位置）。
func apply_network_snapshot(snap: Dictionary) -> void:
	_snap_position = Vector2(float(snap.get("px", position.x)), float(snap.get("py", position.y)))
	_snap_velocity = Vector2(float(snap.get("vx", 0.0)), float(snap.get("vy", 0.0)))
	var f := int(snap.get("f", facing))
	if f != facing:
		facing = f
		_apply_facing()
	var h := float(snap.get("h", health))
	if not is_equal_approx(h, health):
		health = h
		health_changed.emit(health, data.max_health if data != null else 100.0)
	var s := int(snap.get("s", int(state)))
	if s != int(state):
		var new_state: State = s as State
		_set_state(new_state, true)
	var d := bool(snap.get("d", is_dead))
	if d != is_dead:
		is_dead = d
		if d:
			died.emit(self)

	# --- 阶段 2：技能冷却 / 增益 / 状态（HUD 与状态图标每帧轮询，设好字段即可） ---
	_attack_cd = float(snap.get("acd", _attack_cd))
	var cd: Array = snap.get("cd", [])
	for i in mini(3, cd.size()):
		_skill_cooldowns[i] = float(cd[i])
	_l_charge = float(snap.get("lc", _l_charge))
	var buffs: Array = snap.get("buffs", [])
	_buffs.clear()
	for b in buffs:
		if b is Dictionary:
			_buffs.append(b)
	_bug_time = float(snap.get("bug", _bug_time))
	_disconnect_time = float(snap.get("disc", _disconnect_time))
	_wet_time = float(snap.get("wet", _wet_time))
	_stun_time = float(snap.get("stun", _stun_time))
	_sigma_stacks = int(snap.get("sigma", _sigma_stacks))
	_sigma_fail_time = float(snap.get("sfail", _sigma_fail_time))
	code_blade_active = bool(snap.get("blade", code_blade_active))
	_stun_gun_out = bool(snap.get("gun", _stun_gun_out))
	_phantom = bool(snap.get("phantom", _phantom))
	_red_light_time = float(snap.get("red", _red_light_time))


# ============================================================================
# 初始化
# ============================================================================

## 读取指定专业的数值并重置状态。切换角色时调用 setup_character(&"electronic")。
func setup_character(id: StringName, keep_health := false) -> void:
	var new_data := CharacterDB.get_data(id)
	if new_data == null:
		push_error("Fighter: unknown character id '%s'" % id)
		return
	character_id = id
	data = new_data
	_extra_skill_keys = []
	if id == INTERDISCIPLINARY_ID:
		_apply_interdisciplinary_skills()
	if not keep_health or health <= 0.0:
		health = data.max_health
	_attack_cd = 0.0
	_l_charge = L_CHARGE_START
	_l_hint_time = 0.0
	_skill_cooldowns = [0.0, 0.0, 0.0]
	_buffs.clear()
	_jumps_used = 0
	is_dead = false
	collision_layer = 2
	_bind_visual()
	_set_state(State.IDLE, true)
	health_changed.emit(health, data.max_health)
	buffs_changed.emit()
	# 幽灵层放在本体视觉之后创建，保证画在火柴人上面
	if id == INTERDISCIPLINARY_ID and _extra_skill_keys.size() == 3:
		_skill_ghost = SkillGhost.new()
		_skill_ghost.setup(self, _extra_skill_keys)
		add_child(_skill_ghost)


## 交叉工程：按玩家在选技能界面的选择，借用原角色的技能数值，
## 并创建原角色视觉层的「半透明幽灵」用于施法动画。
func _apply_interdisciplinary_skills() -> void:
	# 清掉旧幽灵（setup_character 可能被多次调用）
	if _skill_ghost != null:
		remove_child(_skill_ghost)
		_skill_ghost.queue_free()
		_skill_ghost = null
	var skills := GameState.get_extra_skills(player_index)
	if skills.size() != 3:
		return
	_extra_skill_keys = skills.duplicate()
	# 复制一份自己的数值表，把三个技能槽的字段换成原角色的
	var override: CharacterData = data.duplicate()
	var max_reach := data.skill_reach
	for slot in 3:
		var entry := SkillCatalog.get_entry(skills[slot])
		if entry.is_empty():
			push_error("Fighter: unknown extra skill '%s'" % skills[slot])
			return
		var origin := CharacterDB.get_data(entry["char_id"])
		override.skill_names[slot] = origin.skill_names[slot]
		override.skill_cooldowns[slot] = origin.skill_cooldowns[slot]
		override.skill_damages[slot] = origin.skill_damages[slot]
		max_reach = maxf(max_reach, origin.skill_reach)
	override.skill_reach = max_reach
	data = override


## 把本角色交给 Visual 节点（火柴人或角色专属视觉层）
func _bind_visual() -> void:
	if _character_visual != null:
		# 先移除再延迟释放，避免同名新实例被 Godot 改名成 @Node2D@n
		remove_child(_character_visual)
		_character_visual.queue_free()
		_character_visual = null
	var scene: PackedScene = CHARACTER_VISUAL_SCENES.get(character_id)
	if _visual != null:
		_visual.visible = scene == null
	var target: Node = _visual
	if scene != null:
		_character_visual = scene.instantiate()
		add_child(_character_visual)
		target = _character_visual
	if target == null:
		return
	if target.has_method("bind_fighter"):
		target.bind_fighter(self)
	elif target is AnimatedSprite2D:
		# 兼容：如果直接放了 AnimatedSprite2D，就尝试播放 idle
		var sprite := target as AnimatedSprite2D
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")


## 当前生效的视觉层：专属视觉优先，否则用场景里的占位 Visual
func _active_visual() -> Node:
	return _character_visual if _character_visual != null else _visual


# ============================================================================
# 输入接口（由 FighterInput / AI / 联机调用）
# ============================================================================

func set_move_axis(value: float) -> void:
	input_axis = clampf(value, -1.0, 1.0)


func set_blocking(value: bool) -> void:
	_block_held = value


func request_jump() -> void:
	if _can_act():
		_jump_buffer = JUMP_BUFFER_TIME


func request_attack() -> void:
	# 坐在塔吊上：普攻键 = 发射抓钩（黄金矿工式）
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		_crane.try_launch_hook()
		return
	if _can_act():
		if _phantom:
			_exit_phantom()
		_attack_buffer = JUMP_BUFFER_TIME


## 电子信息：电击枪的射击键（E）
func request_stun_shot() -> void:
	if _can_act() and _stun_gun_out:
		_pending_stun_shot = true


func request_skill(slot: int) -> void:
	if slot < 0 or slot >= _skill_cooldowns.size():
		return
	# 电子信息：电击枪已经掏出时，再按 K 直接收起
	if character_id == &"electronic" and slot == 1 and _stun_gun_out:
		_stun_gun_out = false
		return
	# L 充能制：充满才能释放，不足时头顶闪提示
	if slot == 2 and _l_charge < L_CHARGE_MAX:
		_l_hint_time = 1.2
		AudioManager.play("l_deny")
		return
	if not (_can_act() and _skill_cooldowns[slot] <= 0.0):
		return
	# 交通工程 K 虚化：使用任何技能都会退出虚化并开始该技能冷却
	if _phantom:
		_exit_phantom()
	# σ 机制：身上有 σ 时，释放技能要先过概率判定；无论成功失败，σ 都清零
	if _sigma_stacks > 0:
		var chance := get_skill_chance()
		var stacks_before := _sigma_stacks
		_sigma_stacks = 0
		if randf() > chance:
			# 释放失败：技能不生效，但仍然消耗这次冷却
			_skill_cooldowns[slot] = _skill_total(slot)
			cooldown_changed.emit(slot, _skill_cooldowns[slot], _skill_total(slot))
			_sigma_fail_time = 0.8
			skill_failed.emit(slot, stacks_before)
			return
	_pending_skill = slot
	if slot == 2:
		_l_charge = 0.0  # 施法成功，消耗全部充能


# --- L 充能 ------------------------------------------------------------------

func _add_l_charge(amount: float) -> void:
	var before := _l_charge
	_l_charge = minf(_l_charge + amount, L_CHARGE_MAX)
	if before < L_CHARGE_MAX and _l_charge >= L_CHARGE_MAX:
		AudioManager.play("l_ready")


## 主动充能入口（给 σ / bug 这类 0 伤害命中的技能手动调用）。
func add_l_charge(amount: float) -> void:
	_add_l_charge(amount)


func get_l_charge() -> float:
	return _l_charge


func is_l_ready() -> bool:
	return _l_charge >= L_CHARGE_MAX


func get_l_charge_hint() -> float:
	return _l_hint_time


## 当前是否可以发起新动作（受击/死亡/格挡/操作塔吊/断网/操作电脑中不行）
func _can_act() -> bool:
	return not is_dead and not _crane_mounted and not _software_operating \
			and _disconnect_time <= 0.0 and _stun_time <= 0.0 \
			and state != State.HIT and state != State.DEAD \
			and state != State.BLOCK and state != State.OPERATE


# ============================================================================
# 土木工程专属：钻头冲刺 / 炸药包 / 脚手架
# ============================================================================

## 是否正在钻头冲刺（视觉层据此绘制钻头）
func is_drilling() -> bool:
	return _dash_active


## 是否坐在塔吊上操作
func is_crane_mounted() -> bool:
	return _crane_mounted


func _nearest_opponent() -> Fighter:
	var nearest: Fighter = null
	var best := INF
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var distance := global_position.distance_squared_to(other.global_position)
		if distance < best:
			best = distance
			nearest = other
	return nearest


## J：朝敌人方向持续冲刺，命中敌人造成一次伤害，直到撞墙/到达地图边缘
func _start_drill_dash() -> void:
	var target := _nearest_opponent()
	if target != null:
		facing = 1 if target.global_position.x >= global_position.x else -1
	_dash_active = true
	_dash_timer = 0.0
	_dash_hit_done = false
	velocity = Vector2(float(facing) * DRILL_SPEED, 0.0)
	_set_state(State.SKILL)


func _update_drill_dash(delta: float) -> void:
	_dash_timer += delta
	velocity.x = float(facing) * DRILL_SPEED
	_apply_gravity(delta)
	# 冲刺可能比技能施法时长更久：保持 SKILL 状态，避免视觉层切回待机
	if state != State.SKILL:
		_set_state(State.SKILL)

	if not _dash_hit_done:
		for node in get_tree().get_nodes_in_group("fighters"):
			if node == self or not node is Fighter:
				continue
			var other := node as Fighter
			if other.is_dead:
				continue
			var offset := other.global_position - global_position
			if absf(offset.y) > 70.0 or absf(offset.x) > DRILL_HIT_RANGE:
				continue
			if signf(offset.x) != float(facing) and absf(offset.x) > 10.0:
				continue
			other.take_damage(
				DRILL_DAMAGE, self, Vector2(float(facing) * DRILL_KNOCKBACK, -140.0)
			)
			_dash_hit_done = true
			break

	if _dash_timer >= DRILL_MAX_TIME:
		_end_drill_dash()


func _end_drill_dash() -> void:
	if not _dash_active:
		return
	_dash_active = false
	velocity.x = 0.0
	# 技能结束（撞到边界/墙）后才进入冷却
	_skill_cooldowns[0] = _skill_total(0)
	cooldown_changed.emit(0, _skill_cooldowns[0], _skill_total(0))
	_skill_cast_slot = -1
	_set_state(State.FALL if not is_on_floor() else State.IDLE)
	_refresh_locomotion()


## K：向敌人方向抛掷炸药包（伤害随距离衰减，不伤自己）
func _throw_dynamite() -> void:
	var target := _nearest_opponent()
	var target_pos := global_position + Vector2(float(facing) * 260.0, -36.0)
	if target != null:
		target_pos = target.global_position + Vector2(0.0, -36.0)
	var dynamite := DynamiteProjectile.new()
	dynamite.setup(self, DYNAMITE_DAMAGE)
	get_tree().current_scene.add_child(dynamite)
	dynamite.launch(global_position + Vector2(float(facing) * 26.0, -52.0), target_pos)


## L：原地变成塔吊，角色坐到顶部操作（塔吊被摧毁前无法行动）
func _build_tower_crane() -> void:
	if _crane != null and is_instance_valid(_crane):
		return
	var crane := TowerCrane.new()
	crane.setup(self)
	get_tree().current_scene.add_child(crane)
	crane.global_position = Vector2(clampf(global_position.x, 60.0, 1220.0), 640.0)
	_crane = crane
	_crane_mounted = true
	_block_held = false
	velocity = Vector2.ZERO
	collision_layer = 0            # 塔吊上的角色不参与碰撞/被击
	global_position = crane.top_position()
	_set_state(State.OPERATE)


## 塔吊被摧毁或寿命到期时由 TowerCrane 调用：角色从顶部跌落并恢复普通形态
## timed = true 表示 20 秒寿命到期（不扣摔落伤害）
func on_crane_collapsing(crane: TowerCrane, timed := false) -> void:
	if _crane != crane:
		return
	_crane = null
	_crane_mounted = false
	collision_layer = 2
	velocity = Vector2.ZERO
	_pending_fall_damage = 0.0 if timed else CRANE_FALL_DAMAGE
	# 塔吊技能的冷却从塔吊消失（开始倒塌）时才开始计算
	_skill_cooldowns[2] = _skill_total(2)
	cooldown_changed.emit(2, _skill_cooldowns[2], _skill_total(2))
	_set_state(State.FALL)


## 抓钩/塔吊把角色从高处放下时挂起摔落伤害，落地时结算（take_true_damage）
func queue_fall_damage(amount: float) -> void:
	_pending_fall_damage = amount


## 提前解除眩晕（抓钩放下敌人时调用）
func clear_stun() -> void:
	_stun_time = 0.0


## 死亡姿势：把视觉层放倒在地（待机动画趴在地上）。
## 视觉层声明了 handles_death_pose = true 的（工程管理自带倒地旋转）跳过。
func _apply_death_pose() -> void:
	var v := _active_visual()
	if v == null or v.get("handles_death_pose") == true:
		return
	_death_visual = v
	_death_rotation = v.rotation
	v.rotation = -PI / 2.0 * facing   # 头朝背后方向倒下


func _clear_death_pose() -> void:
	if _death_visual != null and is_instance_valid(_death_visual):
		_death_visual.rotation = _death_rotation
	_death_visual = null
	_death_rotation = 0.0


# ============================================================================
# 软件工程专属：代码剑刃 / BUG 状态 / ctrl+z 回滚
# ============================================================================

## 是否是代码剑角色（数据里 weapon_style = "code_sword"）
func uses_code_blade() -> bool:
	return data != null and data.weapon_style == "code_sword"


## 普攻伤害（代码剑也一样吃伤害；Tab 只切换剑刃外观，不再影响判定）
func _effective_attack_damage() -> float:
	if data == null:
		return 0.0
	return data.attack_damage * get_damage_multiplier()


## Tab：在灰色代码与白色代码之间切换（只对代码剑角色有效）
func toggle_code_blade() -> void:
	if not uses_code_blade():
		return
	code_blade_active = not code_blade_active
	code_blade_toggled.emit(code_blade_active)


## 被 bug 命中后调用：duration 秒内左右移动、攻击/格挡按键互换
func apply_bug_status(duration := 10.0) -> void:
	_bug_time = maxf(_bug_time, duration)
	bug_status_changed.emit(true, _bug_time)


func is_bugged() -> bool:
	return _bug_time > 0.0


func get_bug_remaining() -> float:
	return _bug_time


## 头顶 ctrl+z 键帽动画进度（0~1）
func get_rewind_anim_progress() -> float:
	if _rewind_anim_time <= 0.0:
		return 0.0
	return clampf(1.0 - _rewind_anim_time / REWIND_ANIM_DURATION, 0.0, 1.0)


func is_rewind_animating() -> bool:
	return _rewind_anim_time > 0.0


## 每帧推进 BUG 倒计时、键帽动画与延迟回滚
func _tick_software_status(delta: float) -> void:
	if _bug_time > 0.0:
		_bug_time = maxf(_bug_time - delta, 0.0)
		if _bug_time <= 0.0:
			bug_status_changed.emit(false, 0.0)
	if _rewind_anim_time > 0.0:
		_rewind_anim_time = maxf(_rewind_anim_time - delta, 0.0)
	if _rewind_delay >= 0.0:
		_rewind_delay -= delta
		if _rewind_delay <= 0.0:
			_execute_rewind()


## 每 0.1 秒记录一次状态，供 ctrl+z 回滚
func _record_snapshot(delta: float) -> void:
	# Only the software character can rewind; avoid allocating snapshots for every fighter.
	if character_id != &"software" or is_dead or data == null:
		return
	_snapshot_timer += delta
	if _snapshot_timer < SNAPSHOT_INTERVAL:
		return
	_snapshot_timer = 0.0
	var now := Time.get_ticks_msec() / 1000.0
	_history.append({
		"t": now,
		"health": health,
		"position": global_position,
		"velocity": velocity,
		"facing": facing,
		"buffs": _buffs.duplicate(true),
		"bug": _bug_time,
		"attack_cd": _attack_cd,
		"skill_cds": _skill_cooldowns.duplicate(),
	})
	while not _history.is_empty() and now - float(_history[0]["t"]) > HISTORY_KEEP:
		_history.remove_at(0)


## K：先播放头顶键帽动画，稍后才真正回滚
func _start_rewind_sequence() -> void:
	_rewind_anim_time = REWIND_ANIM_DURATION
	_rewind_delay = REWIND_APPLY_DELAY


## 从 1.5 秒前的快照恢复血量、位置、增益、BUG 与冷却
## （ctrl+z 自己的冷却不回滚，防止无限回滚）
func _execute_rewind() -> void:
	_rewind_delay = -1.0
	if data == null or is_dead:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var target_time := now - REWIND_SECONDS
	var snapshot: Dictionary = {}
	for entry in _history:
		if float(entry["t"]) <= target_time:
			snapshot = entry
		else:
			break
	if snapshot.is_empty():
		if _history.is_empty():
			return
		snapshot = _history[0]

	health = clampf(float(snapshot["health"]), 0.0, data.max_health)
	global_position = snapshot["position"]
	velocity = snapshot["velocity"]
	facing = snapshot["facing"]
	_buffs.clear()
	var restored_buffs: Array = snapshot["buffs"]
	for buff in restored_buffs:
		_buffs.append(buff)
	_bug_time = float(snapshot["bug"])
	_attack_cd = float(snapshot["attack_cd"])
	var restored_cds: Array = snapshot["skill_cds"]
	for i in _skill_cooldowns.size():
		if i == 1:  # 槽位 1 就是 ctrl+z 自己，保留当前冷却
			continue
		_skill_cooldowns[i] = float(restored_cds[i])

	_hitstun = 0.0
	_pending_skill = -1
	_skill_cast_slot = -1
	_history.clear()
	_snapshot_timer = 0.0
	is_dead = false
	collision_layer = 2
	_set_state(State.IDLE, true)
	health_changed.emit(health, data.max_health)
	buffs_changed.emit()
	bug_status_changed.emit(_bug_time > 0.0, _bug_time)


# ============================================================================
# 移动 / 跳跃 / 格挡
# ============================================================================

func _apply_gravity(delta: float) -> void:
	if is_on_floor() and velocity.y >= 0.0:
		velocity.y = 0.0
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)


## 水平移动：目标速度 = 输入 × 专业移速 × 增益倍率
func _update_movement(delta: float) -> void:
	if absf(input_axis) > 0.01:
		var target := input_axis * data.move_speed * _speed_multiplier()
		var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
		velocity.x = move_toward(velocity.x, target, accel * delta)
		facing = 1 if input_axis > 0.0 else -1
	else:
		var friction := GROUND_FRICTION if is_on_floor() else AIR_FRICTION
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)


## 跳跃：支持预输入、土狼时间与二段跳（max_jumps 来自专业数据）
func _try_jump() -> void:
	if _jump_buffer <= 0.0 or _block_held:
		return
	var grounded := is_on_floor() or _coyote_timer > 0.0
	if grounded and _jumps_used == 0:
		_do_jump(0)
	elif not is_on_floor() and _jumps_used < data.max_jumps:
		_do_jump(_jumps_used)


func _do_jump(which: int) -> void:
	velocity.y = -data.jump_velocity
	AudioManager.play("jump")
	_jumps_used = which + 1
	_jump_buffer = 0.0
	_coyote_timer = 0.0
	_set_state(State.JUMP)


## 格挡：仅地面有效，期间不能移动/跳跃/攻击
func _update_block(delta: float) -> void:
	if _block_held and is_on_floor():
		if state != State.BLOCK:
			_set_state(State.BLOCK)
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
	elif state == State.BLOCK:
		_set_state(State.IDLE)


## 根据是否离地/是否有速度，更新 IDLE / RUN / JUMP / FALL
func _refresh_locomotion() -> void:
	if state == State.ATTACK or state == State.SKILL or state == State.BLOCK \
			or state == State.HIT or state == State.DEAD or state == State.OPERATE:
		return
	if not is_on_floor():
		_set_state(State.JUMP if velocity.y < 0.0 else State.FALL)
	elif absf(velocity.x) > 12.0:
		_set_state(State.RUN)
	else:
		_set_state(State.IDLE)


func _apply_facing() -> void:
	var visual := _active_visual()
	if visual != null and visual.has_method("set_facing"):
		visual.set_facing(facing)


# ============================================================================
# 普攻 / 技能
# ============================================================================

## 有技能请求时优先放技能，否则处理普攻（都受冷却限制）
func _handle_actions() -> void:
	if _block_held:
		return
	if _pending_stun_shot:
		_pending_stun_shot = false
		if _attack_cd <= 0.0:
			_start_attack(true)
			return
	if _pending_skill >= 0:
		var slot := _pending_skill
		_pending_skill = -1
		if _skill_cooldowns[slot] <= 0.0:
			_start_skill(slot)
			return
	if _attack_buffer > 0.0 and _attack_cd <= 0.0:
		# 电击枪掏出时，普攻键也发射电击枪
		_start_attack(_stun_gun_out)


func _start_attack(stun := false) -> void:
	_attack_buffer = 0.0
	_attack_cd = data.attack_cooldown
	_attack_timer = 0.0
	_attack_hit = false
	_stun_shot = stun
	_set_state(State.ATTACK)
	AudioManager.play("swing")


## 电击枪开枪结束（命中与否都算）：收起枪并开始技能冷却
func _finish_stun_shot() -> void:
	_stun_shot = false
	_stun_gun_out = false
	_skill_cooldowns[1] = _skill_total(1)
	cooldown_changed.emit(1, _skill_cooldowns[1], _skill_total(1))


func _start_skill(slot: int) -> void:
	_pending_skill = -1
	_attack_buffer = 0.0
	_skill_cast_slot = slot
	_skill_cast_timer = 0.0
	_skill_hit = false
	# 塔吊（土木技能 3）从塔吊消失时开始冷却；
	# 钻头冲击（土木技能 1）从冲撞结束（撞到边界）时开始冷却；
	# 电击枪（电子信息技能 2）从“开枪结束”时开始冷却
	var skip_cd := (String(character_id) == "civil" and (slot == 2 or slot == 0)) \
			or (String(character_id) == "electronic" and slot == 1) \
			or (String(character_id) == "traffic" and slot == 1)
	if not skip_cd:
		_skill_cooldowns[slot] = _skill_total(slot)
		cooldown_changed.emit(slot, _skill_cooldowns[slot], _skill_total(slot))
	_set_state(State.SKILL)
	AudioManager.play("skill_cast")
	skill_activated.emit(slot, _skill_name(slot))


## 推进攻击/技能的时间轴：前摇 -> 判定 -> 后摇
func _update_action_timers(delta: float) -> void:
	if state == State.ATTACK:
		_attack_timer += delta
		var active_start := data.attack_windup
		var active_end := data.attack_windup + data.attack_active
		if not _attack_hit and _attack_timer >= active_start and _attack_timer <= active_end:
			if character_id == &"hydro":
				# 海洋与水利的普攻是发射水球，不是近战
				_attack_hit = true
				_launch_water_ball()
			else:
				var dmg := STUN_DAMAGE if _stun_shot else _effective_attack_damage()
				# 长矛用「跟武器一样长」的判定；电击枪仍是 data.attack_reach
				var reach := data.attack_reach
				if character_id == &"electronic" and not _stun_shot:
					reach = SPEAR_REACH
				_attack_hit = _perform_melee(
					dmg, reach, data.attack_height, data.attack_knockback
				)
		if _attack_timer >= active_end + data.attack_recovery:
			if _stun_shot:
				_finish_stun_shot()
			_set_state(State.IDLE)
	elif state == State.SKILL:
		_skill_cast_timer += delta
		if not _skill_hit and _skill_cast_timer >= data.skill_cast_point:
			_skill_hit = true
			_resolve_skill(_skill_cast_slot)
		# 钻头冲刺期间不能把状态切回 IDLE（否则视觉会变回待机），交给 _end_drill_dash
		if _skill_cast_timer >= data.skill_cast_time and not _dash_active:
			_skill_cast_slot = -1
			_set_state(State.IDLE)


## ★ 各专业技能效果写在这里 ★
## 用 "<角色id>_<槽位>" 判断，例如 software_0 = 软件工程 技能 1（J）。
## 交叉工程：槽位键换成玩家选中的原版技能键（如 civil_0），直接复用原实现；
## 技能数值（冷却/伤害/技能名）已在 setup_character 里覆盖成本角色数据。
func _resolve_skill(slot: int) -> void:
	var theme_id := String(character_id) + "_" + str(slot)
	if character_id == INTERDISCIPLINARY_ID and _extra_skill_keys.size() == 3:
		theme_id = String(_extra_skill_keys[slot])
	match theme_id:
		"electronic_0":  # J 电磁脉冲：范围伤害 + 断网
			_emp_blast()
		"electronic_1":  # K 掏出电击枪
			_stun_gun_out = true
		"electronic_2":  # L 干扰器：全屏 EMP + 对手断网 5 秒
			_place_jammer()
		"civil_0":       # J 钻头冲击
			_start_drill_dash()
		"civil_1":       # K 炸药包
			_throw_dynamite()
		"civil_2":       # L 原地变成塔吊并坐上去操作
			_build_tower_crane()
		"hydro_0":       # J 海浪：向前推出海浪把敌人冲到地图边缘
			_cast_wave()
		"hydro_1":       # K 召唤鲸鱼围着自己转圈
			_summon_whales()
		"hydro_2":       # L 海之眷顾：移速 + 伤害提升，身边出现海豚
			_cast_sea_blessing()
		"management_0":  # J 投掷 σ
			_throw_sigma()
		"management_1":  # K 秒表：对方冷却 ×1.5，自己 ×2/3
			_press_stopwatch()
		"management_2":  # L 召唤 3 名工人
			_summon_workers()
		"software_0":    # J bug：水平投掷瓢虫，命中后对方 BUG 10 秒
			_throw_bug()
		"software_1":    # K ctrl+z：键帽动画后回滚 1.5 秒
			_start_rewind_sequence()
		"software_2":    # L 代码雨 + 蓝屏：持续 7 秒
			_spawn_code_rain()
		"traffic_0":     # J 红灯：立起红灯，朝我方移动的敌人吃罚单
			_raise_red_light()
		"traffic_1":     # K 绿灯：进入虚化状态（免疫伤害、透明）
			_enter_phantom()
		"traffic_2":     # L 大货车：召唤货车直线撞击
			_summon_truck()
	var damage := _skill_damage(slot)
	if damage > 0.0:
		_perform_melee(
			damage, data.skill_reach, data.attack_height, data.attack_knockback * 1.4
		)


## J：朝面朝方向水平投掷一只 bug 瓢虫
func _throw_bug() -> void:
	var bug := BugProjectile.new()
	bug.setup(self, facing)
	get_tree().current_scene.add_child(bug)
	bug.global_position = global_position + Vector2(facing * 22.0, -42.0)


## L：整个屏幕蓝屏 + 代码雨，持续 7 秒
## CodeRain 自身 z_index = -5：盖住舞台、但位于角色图层之下，
## 所以角色会完整显示在蓝屏上方，不需要高亮。
func _spawn_code_rain() -> void:
	var rain := CodeRain.new()
	rain.setup(self, 7.0)
	get_tree().current_scene.add_child(rain)
	_code_rain = rain
	_software_operating = true


# ============================================================================
# 交通工程专属：红灯罚单 / 绿灯虚化 / 大货车
# ============================================================================

## J：立起红灯，持续 RED_LIGHT_DURATION 秒；期间朝我方移动的敌人吃罚单
func _raise_red_light() -> void:
	_red_light_time = RED_LIGHT_DURATION
	_ticket_hits = 0
	_ticket_cd = 0.0


## K：进入虚化状态（免疫伤害、透明）；虚化结束（超时或出手）才开始 K 冷却
func _enter_phantom() -> void:
	_phantom = true
	_phantom_time = PHANTOM_DURATION


## 退出虚化，并开始 K 技能冷却
func _exit_phantom() -> void:
	if not _phantom:
		return
	_phantom = false
	_phantom_time = 0.0
	_skill_cooldowns[1] = _skill_total(1)
	cooldown_changed.emit(1, _skill_cooldowns[1], _skill_total(1))


## 红灯生效期间，检测朝我方移动的敌人并吃罚单（最多 2 次，有 CD）
func _update_red_light(delta: float) -> void:
	_ticket_cd = maxf(_ticket_cd - delta, 0.0)
	if _ticket_hits >= TICKET_MAX or _ticket_cd > 0.0:
		return
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		if global_position.distance_to(other.global_position) > TICKET_RANGE:
			continue
		var toward := signf(global_position.x - other.global_position.x)
		if absf(other.velocity.x) < 10.0 or signf(other.velocity.x) != toward:
			continue
		_ticket_hits += 1
		_ticket_cd = TICKET_CD
		other.take_damage(TICKET_DAMAGE, self, Vector2(toward * 90.0, -40.0))


## L：召唤大货车朝面朝方向直线撞击
func _summon_truck() -> void:
	var truck := Truck.new()
	truck.setup(self, facing)
	get_tree().current_scene.add_child(truck)
	truck.global_position = global_position + Vector2(float(facing) * 40.0, 0.0)


## 是否处于虚化状态（视觉层据此加透明度）
func is_phantom() -> bool:
	return _phantom


# ============================================================================
# 电子信息专属：电磁脉冲 / 干扰器 / 断网
# ============================================================================

## J：以自身为中心的范围伤害，命中者断网
func _emp_blast() -> void:
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		if global_position.distance_to(other.global_position) > EMP_RADIUS:
			continue
		var dir := signf(other.global_position.x - global_position.x)
		other.take_damage(EMP_DAMAGE, self, Vector2(dir * 140.0, -100.0))
		other.apply_disconnect(EMP_DISCONNECT)


## L：在脚边插下干扰器，全屏 EMP 干扰，所有对手断网 5 秒
func _place_jammer() -> void:
	var jammer := Jammer.new()
	jammer.setup(self)
	get_tree().current_scene.add_child(jammer)
	jammer.global_position = global_position + Vector2(float(facing) * 18.0, 0.0)

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if not other.is_dead:
			other.apply_disconnect(JAMMER_DISCONNECT)

	var layer := CanvasLayer.new()
	layer.layer = 2
	var overlay := EmpOverlay.new()
	layer.add_child(overlay)
	get_tree().current_scene.add_child(layer)


## 断网：duration 秒内不能进行任何操作
func apply_disconnect(duration: float) -> void:
	if is_dead:
		return
	_disconnect_time = maxf(_disconnect_time, duration)
	_pending_skill = -1
	_pending_stun_shot = false
	_attack_buffer = 0.0
	_jump_buffer = 0.0
	_block_held = false
	if _stun_shot:
		_finish_stun_shot()
	if state != State.DEAD and state != State.OPERATE:
		_set_state(State.IDLE, true)


func is_disconnected() -> bool:
	return _disconnect_time > 0.0


func get_disconnect_remaining() -> float:
	return _disconnect_time


# ============================================================================
# 海洋与水利专属：水球 / 海浪 / 鲸鱼 / 海之眷顾
# ============================================================================

## 当前输出伤害倍率（海之眷顾 +20%）
func get_damage_multiplier() -> float:
	var mult := 1.0
	for buff in _buffs:
		mult *= float(buff.get("damage_mult", 1.0))
	return mult


## 身上是否有某个增益（视觉层用来画海豚）
func has_buff(id: String) -> bool:
	for buff in _buffs:
		if String(buff.get("id", "")) == id:
			return true
	return false


## 潮湿：被海浪/水球命中或海之眷顾溅到，移速降低
func apply_wet(duration := WET_DURATION) -> void:
	if is_dead:
		return
	_wet_time = maxf(_wet_time, duration)


func is_wet() -> bool:
	return _wet_time > 0.0


func get_wet_remaining() -> float:
	return _wet_time


## 眩晕：短暂失去控制（鲸鱼撞到人后触发）
func apply_stun(duration := STUN_DURATION) -> void:
	if is_dead:
		return
	_stun_time = maxf(_stun_time, duration)
	_pending_skill = -1
	_attack_buffer = 0.0
	_jump_buffer = 0.0
	_block_held = false
	if state != State.DEAD and state != State.OPERATE:
		_set_state(State.IDLE, true)


func is_stunned() -> bool:
	return _stun_time > 0.0


## U 普攻：向前抛出受重力影响的水球
func _launch_water_ball() -> void:
	var ball := WaterBall.new()
	ball.setup(self, facing, WATERBALL_DAMAGE * get_damage_multiplier())
	get_tree().current_scene.add_child(ball)
	ball.global_position = global_position + Vector2(float(facing) * 30.0, -62.0)


## J 海浪：向前推出一道浪，把敌人冲到地图边缘
func _cast_wave() -> void:
	var wave := TsunamiWave.new()
	wave.setup(self, facing)
	get_tree().current_scene.add_child(wave)
	wave.global_position = global_position + Vector2(float(facing) * 40.0, 0.0)


## K 鲸鱼：召唤鲸鱼绕着自己转圈
func _summon_whales() -> void:
	var orbit := WhaleOrbit.new()
	orbit.setup(self, WHALE_DURATION)
	get_tree().current_scene.add_child(orbit)
	orbit.global_position = global_position


## L 海之眷顾：移速提升 + 伤害提升，持续若干秒；周围敌人被溅湿
func _cast_sea_blessing() -> void:
	add_buff("海之眷顾", BLESSING_DURATION, 0.0, BLESSING_SPEED, BLESSING_DAMAGE)
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead or other.is_crane_mounted():
			continue
		if global_position.distance_to(other.global_position) <= WET_RADIUS:
			other.apply_wet()


# ============================================================================
# 工业工程与工程管理专属：σ / 秒表 / 工人
# ============================================================================

## 被 σ 命中：累积一层（最多显示 SIGMA_MAX）
func apply_sigma() -> void:
	if is_dead:
		return
	_sigma_stacks = mini(_sigma_stacks + 1, SIGMA_MAX)


func get_sigma_stacks() -> int:
	return _sigma_stacks


## 当前技能释放成功率：0 个 σ = 100%，1 个 80%，2 个 50%，3 个及以上 0%
func get_skill_chance() -> float:
	if _sigma_stacks <= 0:
		return 1.0
	var index := mini(_sigma_stacks, SIGMA_CHANCE.size() - 1)
	if _sigma_stacks >= 3:
		return 0.0
	return float(SIGMA_CHANCE[index])


## 技能因 σ 判定失败后的一小段提示时间
func is_skill_fail_flashing() -> bool:
	return _sigma_fail_time > 0.0


## J：从口袋里掏出 σ 扔向敌人
func _throw_sigma() -> void:
	var target := _nearest_opponent()
	var aim := global_position + Vector2(float(facing) * 320.0, -60.0)
	if target != null:
		aim = target.global_position + Vector2(0.0, -50.0)
	var sigma := SigmaProjectile.new()
	sigma.setup(self)
	get_tree().current_scene.add_child(sigma)
	sigma.global_position = global_position + Vector2(float(facing) * 26.0, -70.0)
	sigma.launch(aim)


## K：按下秒表 —— 对方剩余冷却 ×1.5（不超过总冷却），自己剩余冷却 ×2/3
func _press_stopwatch() -> void:
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		other.stretch_skill_cooldowns(STOPWATCH_ENEMY_MULT, true)
	compress_own_cooldowns(STOPWATCH_SELF_MULT)


## 供秒表调用：把自己的剩余冷却按倍率放大（cap_at_total = 不超过技能总冷却）
func stretch_skill_cooldowns(mult: float, cap_at_total := false) -> void:
	for slot in _skill_cooldowns.size():
		if _skill_cooldowns[slot] <= 0.0:
			continue
		var total := _skill_total(slot)
		var value := _skill_cooldowns[slot] * mult
		if cap_at_total:
			value = minf(value, total)
		_skill_cooldowns[slot] = value
		cooldown_changed.emit(slot, _skill_cooldowns[slot], total)


## 供秒表调用：缩减自己的冷却
func compress_own_cooldowns(mult: float) -> void:
	for slot in _skill_cooldowns.size():
		if _skill_cooldowns[slot] <= 0.0:
			continue
		var total := _skill_total(slot)
		_skill_cooldowns[slot] = maxf(_skill_cooldowns[slot] * mult, 0.0)
		cooldown_changed.emit(slot, _skill_cooldowns[slot], total)


## L：召唤 3 名工人
func _summon_workers() -> void:
	for i in WORKER_COUNT:
		var worker := ConstructionWorker.new()
		worker.setup(self, WORKER_LIFETIME)
		get_tree().current_scene.add_child(worker)
		var offset := Vector2(float(facing) * (40.0 + 26.0 * float(i)), -10.0)
		worker.global_position = global_position + offset


## 通用近战判定：以自身为原点，检查面朝方向的一个矩形范围
func _perform_melee(amount: float, reach: float, height: float, knockback_force: float) -> bool:
	amount *= get_damage_multiplier()
	var hit := false
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var offset := other.global_position - global_position
		if absf(offset.y) > height:   # 纵向超出范围
			continue
		if absf(offset.x) > reach:    # 横向超出范围
			continue
		if not is_zero_approx(offset.x) and signf(offset.x) != float(facing):
			continue                  # 目标在背后
		other.take_damage(amount, self, Vector2(facing * knockback_force, -knockback_force * 0.3))
		hit = true

	# 近战也能攻击对手的塔吊（塔吊很高，只看水平距离）
	for node in get_tree().get_nodes_in_group("tower_cranes"):
		var crane := node as TowerCrane
		if crane == null or crane.owner_fighter == self:
			continue
		if crane.is_queued_for_deletion():
			continue
		var crane_offset := crane.global_position - global_position
		if absf(crane_offset.x) > reach + 30.0:
			continue
		if signf(crane_offset.x) != float(facing) and absf(crane_offset.x) > 30.0:
			continue
		crane.take_damage(amount, self)
		hit = true

	# 也能打到召唤物（工程管理的工人）
	for node in get_tree().get_nodes_in_group("summons"):
		var worker := node as ConstructionWorker
		if worker == null or worker.owner_fighter == self:
			continue
		if worker.is_queued_for_deletion():
			continue
		var w_offset := worker.global_position - global_position
		if absf(w_offset.y) > height or absf(w_offset.x) > reach:
			continue
		if signf(w_offset.x) != float(facing) and absf(w_offset.x) > 20.0:
			continue
		worker.take_damage(amount)
		hit = true

	return hit


# ============================================================================
# 伤害 / 血量 / 增益
# ============================================================================

## 减伤率 = 专业基础防御 + 格挡减伤 + 所有增益的防御加成，上限 90%
func get_damage_reduction() -> float:
	if data == null:
		return 0.0
	var total := data.defense
	if state == State.BLOCK:
		total += data.block_reduction
	for buff in _buffs:
		total += float(buff.get("defense_bonus", 0.0))
	return clampf(total, 0.0, MAX_DAMAGE_REDUCTION)


## 受到伤害。最终伤害 = 原始伤害 × (1 - 减伤率)，并附加击退与受击硬直。
## 调用方若在打之前 set_meta("no_hitstun_damage", true)，则只掉血 + 轻微位移、
## 不进入 HIT 状态（召唤物的小额攻击用这个，否则几个工人围着会把角色硬直钉死）。
func take_damage(amount: float, attacker: Fighter = null, knockback := Vector2.ZERO, charge := true) -> void:
	if is_dead or data == null or amount <= 0.0:
		return
	# 交通工程 K 虚化：免疫一切伤害
	if _phantom:
		return
	# 坐在塔吊上时，所有伤害都转给塔吊
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		_crane.take_damage(amount, attacker)
		return
	var chip := has_meta("no_hitstun_damage")
	var final_amount := amount * (1.0 - get_damage_reduction())
	health = maxf(health - final_amount, 0.0)
	damaged.emit(final_amount, attacker)
	health_changed.emit(health, data.max_health)
	velocity += knockback
	# L 充能制：有效命中给攻击方充能（L 技能产物通过 charge=false 豁免，避免 L 养 L）
	if charge and attacker != null and attacker != self:
		attacker._add_l_charge(L_CHARGE_PER_HIT)
	# 受击音效：格挡成功是金属声，否则受伤
	AudioManager.play("block" if _block_held else "hurt")
	if health <= 0.0:
		_die()
		return
	if chip:
		return
	_hitstun = HITSTUN_TIME
	_pending_skill = -1
	if _stun_shot:
		_finish_stun_shot()
	_set_state(State.HIT)


func heal(amount: float) -> void:
	if data == null:
		return
	health = clampf(health + amount, 0.0, data.max_health)
	health_changed.emit(health, data.max_health)


## 真实伤害：无视防御/格挡，直接扣血（代码雨等环境伤害用）
func take_true_damage(amount: float, attacker: Fighter = null) -> void:
	if is_dead or data == null or amount <= 0.0:
		return
	if _phantom:
		return
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		_crane.take_damage(amount, attacker)
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, attacker)
	health_changed.emit(health, data.max_health)
	if health <= 0.0:
		_die()


## 添加/刷新一个增益。
## defense_bonus：额外减伤（0.3 = 多减 30%）；speed_mult：移速倍率（1.2 = 加速 20%）
## damage_mult：输出伤害倍率（1.2 = 伤害 +20%）
func add_buff(
		id: String, duration: float, defense_bonus := 0.0,
		speed_mult := 1.0, damage_mult := 1.0
) -> void:
	for buff in _buffs:
		if String(buff.get("id", "")) == id:
			buff["remaining"] = maxf(float(buff["remaining"]), duration)
			buff["defense_bonus"] = defense_bonus
			buff["speed_mult"] = speed_mult
			buff["damage_mult"] = damage_mult
			buffs_changed.emit()
			return
	_buffs.append({
		"id": id,
		"remaining": duration,
		"defense_bonus": defense_bonus,
		"speed_mult": speed_mult,
		"damage_mult": damage_mult,
	})
	buffs_changed.emit()


func get_buffs() -> Array[Dictionary]:
	return _buffs.duplicate(true)


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var changed := false
	for i in range(_buffs.size() - 1, -1, -1):
		_buffs[i]["remaining"] = float(_buffs[i]["remaining"]) - delta
		if float(_buffs[i]["remaining"]) <= 0.0:
			_buffs.remove_at(i)
			changed = true
	if changed:
		buffs_changed.emit()


func _speed_multiplier() -> float:
	var multiplier := 1.0
	for buff in _buffs:
		multiplier *= float(buff.get("speed_mult", 1.0))
	if _wet_time > 0.0:
		multiplier *= WET_SPEED_MULT
	return multiplier


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	AudioManager.play("die")
	health = 0.0
	velocity = Vector2.ZERO
	_block_held = false
	collision_layer = 0
	_disconnect_time = 0.0
	_wet_time = 0.0
	_stun_time = 0.0
	_sigma_stacks = 0
	_sigma_fail_time = 0.0
	_stun_gun_out = false
	_stun_shot = false
	_set_state(State.DEAD)
	died.emit(self)
	_apply_death_pose()


## 回合重置：回到出生点、满血、清冷却、增益与 BUG
func reset_round() -> void:
	if data == null:
		return
	_clear_death_pose()
	is_dead = false
	global_position = _spawn_position
	velocity = Vector2.ZERO
	collision_layer = 2
	health = data.max_health
	_jumps_used = 0
	_coyote_timer = 0.0
	_jump_buffer = 0.0
	_attack_buffer = 0.0
	_attack_timer = 0.0
	_attack_hit = false
	_attack_cd = 0.0
	_pending_skill = -1
	_skill_cast_slot = -1
	_skill_cast_timer = 0.0
	_skill_hit = false
	_hitstun = 0.0
	_buffs.clear()
	_skill_cooldowns = [0.0, 0.0, 0.0]
	_l_charge = L_CHARGE_START
	_l_hint_time = 0.0
	_bug_time = 0.0
	if code_blade_active:
		code_blade_active = false
		code_blade_toggled.emit(false)
	_rewind_anim_time = 0.0
	_rewind_delay = -1.0
	_history.clear()
	_snapshot_timer = 0.0
	_dash_active = false
	_dash_timer = 0.0
	_dash_hit_done = false
	_software_operating = false
	_code_rain = null
	_stun_gun_out = false
	_stun_shot = false
	_pending_stun_shot = false
	_disconnect_time = 0.0
	_wet_time = 0.0
	_stun_time = 0.0
	_sigma_stacks = 0
	_sigma_fail_time = 0.0
	_phantom = false
	_phantom_time = 0.0
	_red_light_time = 0.0
	_ticket_hits = 0
	_ticket_cd = 0.0
	if _crane != null:
		if is_instance_valid(_crane):
			_crane.queue_free()
		_crane = null
	_crane_mounted = false
	_pending_fall_damage = 0.0
	_block_held = false
	input_axis = 0.0
	facing = 1
	_set_state(State.IDLE, true)
	health_changed.emit(health, data.max_health)
	buffs_changed.emit()


# ============================================================================
# 状态与动画
# ============================================================================

func _set_state(new_state: State, force := false) -> void:
	if state == new_state and not force:
		return
	var previous := state
	state = new_state
	state_time = 0.0
	play_anim(_anim_for_state(new_state))
	state_changed.emit(_state_name(new_state), _state_name(previous))


## 请求播放动画：更新当前动画并通知 Visual（同一个动画不会重复触发）
func play_anim(anim: String) -> void:
	if anim == _current_anim:
		return
	_current_anim = anim
	animation_changed.emit(anim)
	var visual := _active_visual()
	if visual != null and visual.has_method("play_anim"):
		visual.play_anim(anim)


## ★ 状态 → 动画名映射（改这里就能改某状态播放哪个动画）★
## 动画本体在 res://scripts/stickman_visual.gd 的 _draw_stickman()。
func _anim_for_state(value: State) -> String:
	match value:
		State.IDLE: return "idle"     # 待机
		State.RUN: return "run"       # 跑步
		State.JUMP: return "jump"     # 上升
		State.FALL: return "fall"     # 下落
		State.ATTACK: return "attack" # 普攻
		State.SKILL: return "skill"   # 技能
		State.BLOCK: return "block"   # 格挡
		State.HIT: return "hit"       # 受击
		State.DEAD: return "dead"     # 死亡
		State.OPERATE: return "sit"   # 坐在塔吊上操作
		_: return "idle"


func get_state_name() -> String:
	return _state_name(state)


## ���������Ӿ��㡢HUD ������������ȡ�Ĺ���״̬�ӿڡ�
func get_current_state() -> State:
	return state


func get_current_facing() -> int:
	return facing


func get_skill_cast_slot() -> int:
	return _skill_cast_slot


func is_red_light_active() -> bool:
	return _red_light_time > 0.0


func _state_name(value: State) -> String:
	return String(State.keys()[int(value)])


# ============================================================================
# 给 HUD / 视觉层读取的查询接口
# ============================================================================

func get_attack_cooldown_remaining() -> float:
	return _attack_cd


func get_skill_cooldown(slot: int) -> float:
	if slot < 0 or slot >= _skill_cooldowns.size():
		return 0.0
	return _skill_cooldowns[slot]


func get_skill_cooldown_total(slot: int) -> float:
	return _skill_total(slot)


## 普攻进行到哪（0~1），火柴人用它来挥舞武器
func get_attack_progress() -> float:
	if state != State.ATTACK or data == null:
		return 0.0
	var total := data.attack_windup + data.attack_active + data.attack_recovery
	return clampf(_attack_timer / maxf(total, 0.001), 0.0, 1.0)


## 技能施法进度（0~1）
func get_skill_progress() -> float:
	if state != State.SKILL or data == null:
		return 0.0
	return clampf(_skill_cast_timer / maxf(data.skill_cast_time, 0.001), 0.0, 1.0)


func is_blocking() -> bool:
	return state == State.BLOCK


func _skill_total(slot: int) -> float:
	if slot == 2:
		return 0.0  # L 充能制：无冷却（原冷却数据保留但不再使用）
	if data == null or slot < 0 or slot >= data.skill_cooldowns.size():
		return 0.0
	return data.skill_cooldowns[slot]


func _skill_name(slot: int) -> String:
	if data != null and slot >= 0 and slot < data.skill_names.size():
		return data.skill_names[slot]
	return "技能 %d" % (slot + 1)


func _skill_damage(slot: int) -> float:
	if data == null or slot < 0 or slot >= data.skill_damages.size():
		return 0.0
	return data.skill_damages[slot]
