class_name TutorialData
extends RefCounted
## Skill guide data mirrors the server catalog.
## Update this guide when the server descriptions change.

const CHARGE_NOTE := "命中充能"

## Skill entries include a name, description, type, and cooldown or charge cost.
const CHARACTERS := [
	{
		"id": "civil", "label": "土木工程", "color": Color("#d08a3e"),
		"weapon": "大铁锤", "hp": 130, "speed": 235,
		"skills": [
			{"name": "钻头冲击", "tag": "位移/伤害", "cost": "7 秒", "desc": "向前冲刺撞人 16 伤害 + 击退"},
			{"name": "炸药包", "tag": "伤害", "cost": "10 秒", "desc": "抛物线投掷，圆形冲击波按距离衰减 12 伤害"},
			{"name": "塔吊", "tag": "召唤/位移", "cost": "13 秒", "desc": "原地变成塔吊坐上去操作：A/D 摆臂，普攻发射钩爪直线抓向敌人当前位置，抓住眩晕 4 秒并吊到塔顶放下（摔落 20 真伤）"},
		],
	},
	{
		"id": "hydro", "label": "海洋与水利", "color": Color("#3fa9f5"),
		"weapon": "浪潮法杖", "hp": 105, "speed": 262,
		"skills": [
			{"name": "海浪", "tag": "伤害/控制", "cost": "8 秒", "desc": "从脚下竖起水墙，命中 10 伤害 + 潮湿（4 秒移速 ×0.65）+ 推到边缘"},
			{"name": "鲸鱼", "tag": "召唤/控制", "cost": "14 秒", "desc": "3 条鲸鱼绕圈，撞到敌人造成 0.7 秒眩晕"},
			{"name": "海之眷顾", "tag": "增益", "cost": "18 秒", "desc": "6 秒移速 ×1.35、伤害 ×1.2，周围敌人变潮湿"},
		],
	},
	{
		"id": "software", "label": "软件工程", "color": Color("#5ee08a"),
		"weapon": "ciallo~world~", "hp": 90, "speed": 300,
		"skills": [
			{"name": "bug", "tag": "控制", "cost": "8 秒", "desc": "投掷 BUG，命中后对方按键互换 10 秒"},
			{"name": "ctrl+z", "tag": "脱困/位移", "cost": "18 秒", "desc": "回滚自己 1.5 秒前的位置和血量；被控制时可用它脱困（见特殊规则）"},
			{"name": "代码雨", "tag": "召唤/控制", "cost": "20 秒", "desc": "全屏蓝屏 7 秒，期间自己锁定操作电脑"},
		],
	},
	{
		"id": "electronic", "label": "电子信息", "color": Color("#c58af9"),
		"weapon": "宙斯之矛", "hp": 100, "speed": 265,
		"skills": [
			{"name": "电磁脉冲", "tag": "伤害/控制", "cost": "10 秒", "desc": "范围 12 伤害 + 对手断网 3 秒"},
			{"name": "电击枪", "tag": "伤害/控制", "cost": "8 秒", "desc": "掏枪后按普攻键/E 射击，命中 5 伤害并短暂眩晕"},
			{"name": "干扰器", "tag": "控制", "cost": CHARGE_NOTE, "desc": "全屏 EMP，对手断网 5 秒；生效期间 EMP 不充能、冷却冻结，自己的 L 也不充能"},
		],
	},
	{
		"id": "management", "label": "工业工程与工程管理", "color": Color("#e0c060"),
		"weapon": "卷尺", "hp": 110, "speed": 255,
		"skills": [
			{"name": "σ", "tag": "控制", "cost": "7 秒", "desc": "投掷命中后压制对方技能成功率，叠 3 层 = 必失败"},
			{"name": "秒表", "tag": "控制", "cost": "16 秒", "desc": "对方技能冷却 ×1.5，自己 ×2/3"},
			{"name": "工人", "tag": "召唤", "cost": CHARGE_NOTE, "desc": "召唤 3 名工人（各 30HP）自动攻击 6 秒；被控制时也能放出工人（不脱困）"},
		],
	},
	{
		"id": "traffic", "label": "交通", "color": Color("#f05a5a"),
		"weapon": "红绿灯", "hp": 105, "speed": 275,
		"skills": [
			{"name": "红灯罚单", "tag": "控制/伤害", "cost": "10 秒", "desc": "3.5 秒内朝我方移动的敌人吃罚单，最多 2 次"},
			{"name": "绿灯虚化", "tag": "脱困/增益", "cost": "14 秒", "desc": "6 秒免疫一切伤害并透明；被控制时可用它脱困（见特殊规则）"},
			{"name": "大货车", "tag": "召唤/伤害", "cost": "16 秒", "desc": "召唤货车直线撞击，20 伤害 + 击飞 + 眩晕"},
		],
	},
	{
		"id": "interdisciplinary", "label": "交叉工程", "color": Color("#4fd1c5"),
		"weapon": "交叉棱镜", "hp": 100, "speed": 270,
		"skills": [
			{"name": "J 槽位", "tag": "自选", "cost": "自选", "desc": "从其他 6 个专业的 J 槽技能中任选一个，效果完全相同"},
			{"name": "K 槽位", "tag": "自选", "cost": "自选", "desc": "从其他 6 个专业的 K 槽技能中任选一个（可选到绿灯虚化 / ctrl+z 等脱困技）"},
			{"name": "L 槽位", "tag": "自选", "cost": "命中充能", "desc": "从其他 6 个专业的 L 槽技能中任选一个；充能规则按槽位本身"},
		],
	},
]

## One control per line.
const BASIC_LINES := [
	"P1：A/D 移动　W 跳跃　S 格挡　U 普攻　J/K/L 技能",
	"P2（同屏）：←/→ 移动　↑ 跳跃　↓ 格挡　/ 普攻　B/N/M 技能",
	"格挡中受到的伤害大幅降低，但无法移动",
	"电子信息掏枪后：普攻键或 E 发射电击",
	"土木登上塔吊后：A/D 摆动大臂，普攻发射钩爪",
	"Esc：对局中退出；房间内退出房间",
]

## Each special rule has a title and description.
const RULES := [
	{"title": "L 技能命中充能", "text": "所有角色的 L 技能不用冷却：开局自带 30 充能，每次命中敌人 +10，攒满 100 才能释放，施放后清零。充能不满按 L 会头顶提示。"},
	{"title": "被控脱困", "text": "被眩晕、被钩爪吊起或被电磁脉冲/干扰器控制时：交通 K「绿灯虚化」和软件 K「Ctrl+Z」可以脱困（钩爪挣脱无摔落伤害）；管理 L「工人」被控时也能放出工人打击敌人（不脱困）；其他角色被控期间无法使用技能。脱困技能同样受冷却/充能限制。"},
	{"title": "电子信息双控制互斥", "text": "电磁脉冲（J）命中生效期间 3 秒内 L 不充能；干扰器（L）生效 5 秒内 L 不充能且电磁脉冲冷却冻结。两个控制技不能连锁衔接。"},
	{"title": "σ 压制", "text": "管理的 σ 每次命中叠一层：对方施放技能有概率失败，3 层 = 必失败。被压制的脱困技能也可能失败。"},
	{"title": "BUG 按键互换", "text": "软件的 BUG 命中后对方左右/攻击按键互换 10 秒，移动与操作方向相反。"},
	{"title": "秒表", "text": "管理的秒表使对方技能冷却 ×1.5，自己 ×2/3。"},
	{"title": "潮湿", "text": "被海浪命中或靠近海之眷顾的敌人变潮湿 4 秒：移速 ×0.65。"},
	{"title": "塔吊", "text": "土木变塔吊后血量独立（80），可被敌人打塌。抓住的敌人被钩到塔顶放下会吃 20 点真实摔落伤害；用脱困技能挣脱则不掉血。"},
]


static func characters() -> Array:
	return CHARACTERS


static func find_character(id: String) -> Dictionary:
	for entry: Dictionary in CHARACTERS:
		if entry["id"] == id:
			return entry
	return {}
