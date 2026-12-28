class_name PlayerBalance
extends RefCounted
## 人物数值总表（单一真相源）：角色基础、18 项属性上限、每级成长、经验曲线、机动冲刺、蓄能超载与护盾续航。
## 仅包含纯常量配置，由 StatBlock / PlayerController / BalanceSync 与 Python 数值仿真器共同读取。

# === 1. 18 项战斗属性硬上限与基础系数 ===
const BASE_CRIT_CHANCE: float = 0.05 # 裸装初始暴击率 (5%)
const BASE_CRIT_DAMAGE: float = 1.50 # 裸装初始暴击伤害 (150%)
const CRIT_CAP: float = 0.85 # 暴击率硬上限 (85%)
const CRIT_OVERFLOW_MULT: float = 1.5 # 溢出暴击率转暴击伤害倍率 (1 : 1.5)
const DODGE_CAP: float = 0.50 # 闪避率硬上限 (50%)
const CDR_CAP: float = 0.45 # 冷却缩减硬上限 (45%)
const ATTACK_SPEED_CAP: float = 3.5 # 攻击速度倍率硬上限 (350%)
const SKILL_AREA_CAP: float = 2.5 # 技能范围倍率硬上限 (250%)
const DURATION_MULT_CAP: float = 2.0 # 技能持续时间倍率硬上限 (200%)
const MOVE_SPEED_BONUS_CAP: float = 0.80 # 移速加成上限 (+80%)
const LIGHT_RADIUS_MULT_CAP: float = 2.2 # 光域半径倍率上限 (220%)
const PICKUP_RADIUS_MULT_CAP: float = 3.0 # 拾取磁吸半径倍率上限 (300%)
const EXTRA_PROJECTILES_CAP: int = 6 # 全局额外弹道上限 (+6)
const ARMOR_CURVE_CONSTANT: float = 100.0 # 护甲减伤公式常数：100 / (100 + armor)

# === 2. 默认兜底与每级基础成长 ===
const DEFAULT_BASE_MAX_HP: float = 100.0
const DEFAULT_BASE_ATTACK: float = 20.0 # 角色攻击力保底下限
const DEFAULT_BASE_ARMOR: float = 5.0
const DEFAULT_BASE_MOVE_SPEED: float = 144.0 # 基准移速 (px/s, 约 4.5 瓦片/秒)
const DEFAULT_BASE_LIGHT_RADIUS: float = 240.0
const DEFAULT_BASE_PICKUP_RADIUS: float = 96.0
const HUB_MOVE_SPEED_MULT: float = 1.50 # 港湾与酒馆移动速度倍率 (V2.1: ~216-240 px/s, 酒馆->北门<=6s)

const HP_PER_LEVEL: float = 12.0 # 每升 1 级增加最大生命（同步等额回血）
const ATTACK_PER_LEVEL: float = 1.85 # 每升 1 级增加基础攻击力
const ARMOR_PER_LEVEL: float = 1.5 # 每升 1 级增加护甲

# === 3. 升级经验曲线：round(XP_BASE + (L-1)*XP_LINEAR + (L-1)^2*XP_QUAD) ===
const XP_BASE: float = 9.5
const XP_LINEAR: float = 8.2
const XP_QUAD: float = 2.35

# === 4. 三格聚星环蓄能、Space 星跃冲刺、Q 燃夜超载 ===
const MAX_ENERGY_BARS: float = 3.0 # 蓄能槽上限（3 格）
const INITIAL_ENERGY_BARS: float = 1.0 # 开局自带蓄能（1 格，进场即可星跃）
const STARDUST_TO_ENERGY_BASE: float = 0.025 # 每点星屑基础充能（随 +64% 潮海密度反比退火）
const YAO_CHARGE_PASSIVE_MULT: float = 1.2 # 阿曜被动「余晖共鸣」额外充能倍率 (+20%)
const DASH_ENERGY_COST: float = 1.0 # Space 星跃消耗能量
const DASH_COOLDOWN_SEC: float = 0.45 # Space 星跃冷却时间 (秒)
const OVERLOAD_DURATION_SEC: float = 6.0 # Q 燃夜超载持续时间 (秒)
const OVERLOAD_ATTACK_SPEED_MULT: float = 1.8 # Q 超载攻速倍率
const OVERLOAD_LIGHT_RADIUS_MULT: float = 1.45 # Q 超载光域半径倍率
const OVERLOAD_SHATTER_RADIUS_PX: float = 240.0 # Q 超载启动瞬间清碎周围敌方轻弹半径 (px)

# === 5. 护盾再生与受击无敌保护 ===
const SHIELD_REGEN_DELAY_SEC: float = 5.0 # 脱战多久后开始回盾 (秒)
const SHIELD_REGEN_MIN_PER_SEC: float = 1.0 # 回盾保底速率 (点/秒，避免微小基础护盾回充过快)
const SHIELD_REGEN_PCT_PER_SEC: float = 0.20 # 回盾百分比速率 (20% 最大护盾/秒)
const LEVEL_UP_BRIEF_INVULN_SEC: float = 0.75 # 升级瞬间短暂无敌保护 (秒)

# === 6. 角色基础数值配置表（同步覆盖对应 CharacterData .tres） ===
const CHARACTERS: Dictionary = {
	"yao": {
		"base_max_hp": 100.0,
		"base_attack": 20.0,
		"base_armor": 4.0,
		"base_move_speed": 144.0,
		"base_light_radius": 250.0,
		"dash_distance": 144.0,
		"dash_duration": 0.18,
	},
	"wuzhong": {
		"base_max_hp": 115.0,
		"base_attack": 18.0,
		"base_armor": 7.0,
		"base_move_speed": 138.0,
		"base_light_radius": 255.0,
		"dash_distance": 136.0,
		"dash_duration": 0.18,
	},
	"shuoxing": {
		"base_max_hp": 85.0,
		"base_attack": 23.0,
		"base_armor": 2.0,
		"base_move_speed": 150.0,
		"base_light_radius": 265.0,
		"dash_distance": 152.0,
		"dash_duration": 0.17,
	},
	"aland": {
		"base_max_hp": 128.0,
		"base_attack": 22.0,
		"base_armor": 8.0,
		"base_move_speed": 140.0,
		"base_light_radius": 245.0,
		"dash_distance": 142.0,
		"dash_duration": 0.19,
	},
	"klo": {
		"base_max_hp": 96.0,
		"base_attack": 19.0,
		"base_armor": 4.0,
		"base_move_speed": 148.0,
		"base_light_radius": 250.0,
		"dash_distance": 148.0,
		"dash_duration": 0.17,
	},
	"beryl": {
		"base_max_hp": 94.0,
		"base_attack": 21.0,
		"base_armor": 3.0,
		"base_move_speed": 146.0,
		"base_light_radius": 260.0,
		"dash_distance": 144.0,
		"dash_duration": 0.18,
	},
}
