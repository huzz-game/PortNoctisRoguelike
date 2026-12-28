class_name DraftEconomyBalance
extends RefCounted
## 抽卡权重、掉落经济与局外附魔总表（单一真相源）：升级三选一权重、击杀能量/星核掉落、酒馆附魔树与午夜结算比例。

# === 1. 升级三选一抽卡权重 (UpgradeDirector · 方案 3+5：零持有加权 + 主动投资聚焦 + 锁匣 1 槽保底) ===
const DRAFT_CHOICE_COUNT: int = 3
const AWAKENING_WEIGHT: float = 5.5 # Lv.5 开启星核锁匣时的星核觉醒权重
const EARLY_LEVEL_THRESHOLD: int = 7 # 前期/中后期权重切换等级
const WEAPON_WEIGHT_EARLY: float = 2.2
const WEAPON_WEIGHT_LATE: float = 1.5
const OWNED_WEAPON_WEIGHT_MULT: float = 1.00 # Lv.1 已持有但未主动投资时与未持有武装同权 (1.00x)
const INVESTED_LEVEL_WEIGHT_SLOPE: float = 0.55 # 玩家主动升至 Lv.2~4 后的聚焦斜率：1.00 + 0.55*(L-1)
const WICK_WEIGHT_EARLY: float = 1.2
const WICK_WEIGHT_LATE: float = 1.8
const TAG_AFFINITY_WEIGHT_PER_WEAPON: float = 0.175 # 每持有 1 把匹配能力标签的武装，软提权 +17.5%
const TAG_AFFINITY_WEIGHT_CAP: float = 0.35 # 标签亲和提权封顶 (+35% -> 最高 1.35x，防淹没生存/经济卡)
const ACE_WEIGHT: float = 0.0 # T3 王牌秘印彻底移出常规升级池，仅由 07:30 小首领圣坛产出
const ACE_SOFT_CAP_PER_RUN: int = 1 # 单局最多可获取 1 张里程碑王牌秘印
const ACE_SHRINE_OFFSET_PX: float = 120.0 # 07:30 小首领击败后王牌圣坛相对锁匣偏移距离 (px)
const ACE_SHRINE_HOLD_SEC: float = 1.5 # 踏入王牌秘印圣坛引导时长 (秒)
const ACE_AFFINITY_WEIGHT_MULT: float = 1.45 # 王牌圣坛三选一匹配当前构筑流派时的软亲和权重
const FALLBACK_HEAL_PCT: float = 0.25 # 满级兜底卡「星辉余烬」回血比例
const FALLBACK_BONUS_CORES: int = 6 # 满级兜底卡「星辉余烬」星核奖励

# === 2. 重随次数与初始资源 (GameState) ===
const STARTING_META_STAR_CORES: int = 60
const REROLLS_DEFAULT: int = 0
const REROLLS_RANK9_OR_BETTER: int = 1
const IMITATION_SEAL_COST: int = 80 # 一次性「仿刻星印」价格 (星核)
const MIDNIGHT_DEFEAT_KEEP_CORES_RATIO: float = 0.40 # 午夜战死（无仿印）星核保留率
const MIDNIGHT_DEFEAT_SEAL_KEEP_CORES_RATIO: float = 0.50 # 午夜战死（带仿印）星核保留率
const LETHAL_GUARD_HEAL_RATIO: float = 0.15 # 断楔余辉濒死回复最大生命比例 (温和防影响终局)

# === 3. 局内击杀充能、掉落与奖励概率 (Run · 匹配 +64% 潮海增密反比退火) ===
const KILL_ENERGY_NORMAL: float = 0.035
const KILL_ENERGY_ELITE_OR_BOSS: float = 0.45
const CORE_DROP_CHANCE_NORMAL: float = 0.014 # 普通潮兽基础星核掉率（受星核倍率放大，锚定单局 ~430◆）
const CORE_DROP_CHANCE_HIGH_TIER: float = 1.0
const TREASURE_RAT_CORE_DROPS_COUNT: int = 5 # 窃星潮鼠爆出星核堆数
const TREASURE_RAT_CORE_VALUE_EACH: int = 2
const TREASURE_RAT_XP_DROPS_COUNT: int = 4 # 窃星潮鼠爆出星屑堆数
const TREASURE_RAT_XP_VALUE_EACH: int = 15
const MINIBOSS_DOUBLE_CHEST_BASE_CHANCE: float = 0.0 # 07:30 小首领固定为 1 锁匣 + 1 偏移王牌秘印圣坛
const MINIBOSS_DOUBLE_CHEST_LUCK_SCALE: float = 0.0
const MINIBOSS_DOUBLE_CHEST_LUCK_CAP: float = 0.0
const BOSS_CORE_FOUNTAIN_COUNT: int = 12 # 击杀镇域首领星核喷泉份数
const BOSS_CORE_FOUNTAIN_VALUE_EACH: int = 3
const RELIQUARY_CORE_DROPS_COUNT: int = 3 # 星核锁匣爆出星核份数
const RELIQUARY_CORE_VALUE_EACH: int = 2
const BRAZIER_CORE_TOTAL: int = 6 # 重燃旧港星火台 6 缕星魂总计星核
const RELIQUARY_HEAL_PCT: float = 0.12 # 启封星核锁匣即时回复最大生命比例
const BRAZIER_HEAL_PCT: float = 0.15 # 重燃旧港星火台即时回复最大生命比例
const SWARM_TICK_ENERGY_GAIN: float = 0.12 # 星萤洄游每次脉冲回能

# === 4. 落星酒馆局外附魔树（纯 StatBlock 外层固定常数 · 仅托底前 1~3 分钟，中后期自然稀释至 ~3%~7%） ===
const TIER_A_COSTS_20: Array[int] = [
	15, 18, 21, 24, 28, 32, 37, 42, 47, 53,
	59, 66, 73, 81, 89, 98, 108, 118, 128, 138,
] # 共 1,275 星核
const TIER_B_COSTS_20: Array[int] = [
	20, 23, 27, 31, 36, 41, 47, 53, 60, 67,
	75, 83, 92, 101, 111, 122, 134, 147, 165, 180,
] # 共 1,615 星核

const META_ENCHANTS: Dictionary = {
	# 第 1 行：10 阶开放（基础护身与步伐 · 20 级外层固定常数，满级 +22 HP / +8 盾 / +2% 移速 / +0.36/s 回复）
	"star_hp": {
		"per_lvl": 1.10,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 10, "system_ready": true
	},
	"star_shield": {
		"per_lvl": 0.40,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 10, "system_ready": true
	},
	"star_speed": {
		"per_lvl": 0.001,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 10, "system_ready": true
	},
	"star_regen": {
		"per_lvl": 0.018,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 10, "system_ready": true
	},
	# 第 2 行：9 阶开放（火力基础魔纹 · 满级 +4.0 外层固攻 [0m:+20% -> 13m:+3%] / +2% 攻速 / +2% 暴击 / +3% 范围）
	"star_attack": {
		"per_lvl": 0.20,
		"costs": [20, 23, 27, 31, 36, 41, 47, 53, 60, 67, 75, 83, 92, 101, 111, 122, 134, 147, 165, 180],
		"max_lvl": 20, "unlock_rank": 9, "system_ready": true
	},
	"star_atk_spd": {
		"per_lvl": 0.001,
		"costs": [20, 23, 27, 31, 36, 41, 47, 53, 60, 67, 75, 83, 92, 101, 111, 122, 134, 147, 165, 180],
		"max_lvl": 20, "unlock_rank": 9, "system_ready": true
	},
	"star_crit": {
		"per_lvl": 0.001,
		"costs": [20, 23, 27, 31, 36, 41, 47, 53, 60, 67, 75, 83, 92, 101, 111, 122, 134, 147, 165, 180],
		"max_lvl": 20, "unlock_rank": 9, "system_ready": true
	},
	"star_area": {
		"per_lvl": 0.0015,
		"costs": [20, 23, 27, 31, 36, 41, 47, 53, 60, 67, 75, 83, 92, 101, 111, 122, 134, 147, 165, 180],
		"max_lvl": 20, "unlock_rank": 9, "system_ready": true
	},
	# 第 3 行：6 阶开放（回路与精修 · 满级 +4% 蓄能 / +8% 磁吸 / +3.0 外层护甲 / +4% 暴伤）
	"star_charge": {
		"per_lvl": 0.002,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 6, "system_ready": true
	},
	"star_pickup": {
		"per_lvl": 0.004,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 6, "system_ready": true
	},
	"star_def": {
		"per_lvl": 0.15,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 6, "system_ready": true
	},
	"star_crit_dmg": {
		"per_lvl": 0.002,
		"costs": [15, 18, 21, 24, 28, 32, 37, 42, 47, 53, 59, 66, 73, 81, 89, 98, 108, 118, 128, 138],
		"max_lvl": 20, "unlock_rank": 6, "system_ready": true
	},
	# 第 4 行：4 阶开放（秘仪与断楔保底 · 1~5 级制，采用罗马数字角标 I..V）
	"star_reroll": (
		{"per_lvl": 1.0, "costs": [240, 520], "max_lvl": 2, "unlock_rank": 4, "system_ready": true}
	),
	"star_ban": (
		{"per_lvl": 1.0, "costs": [200, 420, 740], "max_lvl": 3, "unlock_rank": 4, "system_ready": true}
	),
	"star_xp": {
		"per_lvl": 0.004, "costs": [80, 165, 280, 440, 650], "max_lvl": 5, "unlock_rank": 4,
		"system_ready": true
	},
	"star_revive": (
		{"per_lvl": 1.0, "costs": [880], "max_lvl": 1, "unlock_rank": 4, "system_ready": true}
	),
}


static func is_enchant_unlocked(node_id: String, bounty_rank: int) -> bool:
	if not META_ENCHANTS.has(node_id):
		return false
	var cfg: Dictionary = META_ENCHANTS[node_id] as Dictionary
	var unlock_rank: int = int(cfg.get("unlock_rank", 10))
	var system_ready: bool = bool(cfg.get("system_ready", true))
	return bounty_rank <= unlock_rank and system_ready


static func get_enchant_cost(node_id: String, current_level: int) -> int:
	if not META_ENCHANTS.has(node_id):
		return 0
	var cfg: Dictionary = META_ENCHANTS[node_id] as Dictionary
	var max_lvl: int = int(cfg.get("max_lvl", 0))
	if current_level < 0 or current_level >= max_lvl:
		return 0
	if cfg.has("costs"):
		var costs: Array = cfg["costs"] as Array
		if current_level < costs.size():
			return int(costs[current_level])
		if not costs.is_empty():
			return int(costs[costs.size() - 1])
	return int(cfg.get("cost", 0))


static func get_enchant_spent_total(node_id: String, current_level: int) -> int:
	if node_id == "imitation_seal" or not META_ENCHANTS.has(node_id):
		return 0
	var cfg: Dictionary = META_ENCHANTS[node_id] as Dictionary
	var clamped_lvl: int = clampi(current_level, 0, int(cfg.get("max_lvl", 0)))
	var total: int = 0
	for lvl_idx: int in range(clamped_lvl):
		total += get_enchant_cost(node_id, lvl_idx)
	return total


static func get_enchant_cost_ladder_text(node_id: String, current_level: int = 0) -> String:
	if not META_ENCHANTS.has(node_id):
		return ""
	var cfg: Dictionary = META_ENCHANTS[node_id] as Dictionary
	if cfg.has("costs"):
		var costs: Array = cfg["costs"] as Array
		if costs.size() > 5:
			var total_c: int = 0
			for raw_c: Variant in costs:
				total_c += int(raw_c)
			var start_idx: int = clampi(current_level, 0, maxi(0, costs.size() - 4))
			var window_parts: PackedStringArray = PackedStringArray()
			for idx: int in range(start_idx, mini(costs.size(), start_idx + 4)):
				window_parts.append("Lv.%d:%d" % [idx + 1, int(costs[idx])])
			var suffix: String = " … 满%d级共%d" % [costs.size(), total_c]
			return " → ".join(window_parts) + suffix
		var parts: PackedStringArray = PackedStringArray()
		for c: Variant in costs:
			parts.append(str(int(c)))
		return " → ".join(parts)
	return str(int(cfg.get("cost", 0)))
