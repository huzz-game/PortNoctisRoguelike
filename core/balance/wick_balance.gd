class_name WickBalance
extends RefCounted
## 固定通用被动池数值总表（单一真相源 · 11 张正交通用卡，彻底脱离 1:1 武装配对绑定）。
## 由 BalanceSync 同步覆盖 upgrades/data/*.tres，并供 Python 数值仿真器直接读取。

const T_AMOUNT: int = WeaponData.TAG_AMOUNT
const T_AREA: int = WeaponData.TAG_AREA
const T_DURATION: int = WeaponData.TAG_DURATION
const T_COOLDOWN: int = WeaponData.TAG_COOLDOWN
const T_PIERCE: int = WeaponData.TAG_PIERCE
const T_CRIT: int = WeaponData.TAG_CRIT

const WICKS: Dictionary = {
	"p01_stardust_needle": {
		"display_name": "寻隙罗针",
		"max_level": 5,
		"short_desc": "提高暴击率与暴击伤害",
		"crit_chance_per_lvl": 0.08,
		"crit_damage_per_lvl": 0.16,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": T_CRIT,
	},
	"p02_wide_hood": {
		"display_name": "散辉灯穹",
		"max_level": 3,
		"short_desc": "扩大技能范围",
		"skill_area_per_lvl": 0.16,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": T_AREA,
	},
	"p03_focus_lens": {
		"display_name": "灼光晶镜",
		"max_level": 5,
		"short_desc": "提高攻击力",
		"attack_pct_per_lvl": 0.15,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": 0,
	},
	"p04_ember_sachet": {
		"display_name": "余烬香囊",
		"max_level": 5,
		"short_desc": "增加生命回复与最大生命",
		"max_hp_per_lvl": 16.0,
		"hp_regen_per_lvl": 0.65,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": 0,
	},
	"p05_gold_filament": {
		"display_name": "灵导金丝",
		"max_level": 3,
		"short_desc": "缩短技能冷却时间",
		"cdr_per_lvl": 0.11,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": T_COOLDOWN,
	},
	"p07_moon_veil": {
		"display_name": "弦月纹盾",
		"max_level": 5,
		"short_desc": "提高护盾上限与护甲",
		"max_shield_per_lvl": 24.0,
		"armor_per_lvl": 8.0,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": 0,
	},
	"p08_longlight_resin": {
		"display_name": "长明松脂",
		"max_level": 3,
		"short_desc": "延长技能持续时间",
		"duration_pct_per_lvl": 0.18,
		"required_scaling_tag": T_DURATION,
		"affinity_scaling_tags": T_DURATION,
	},
	"p11_dawn_shard": {
		"display_name": "贯甲金镞",
		"max_level": 2,
		"short_desc": "增加弹道穿透次数",
		"pierce_per_lvl": 1,
		"required_scaling_tag": T_PIERCE,
		"affinity_scaling_tags": T_PIERCE,
	},
	"p12_gale_feather": {
		"display_name": "疾风羽",
		"max_level": 5,
		"short_desc": "提高移动速度与闪避几率",
		"move_speed_pct_per_lvl": 0.07,
		"dodge_per_lvl": 0.07,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": 0,
	},
	"p18_echo_ring": {
		"display_name": "复影金环",
		"max_level": 2,
		"short_desc": "增加飞弹与造物数量",
		"extra_proj_per_lvl": 1,
		"required_scaling_tag": T_AMOUNT,
		"affinity_scaling_tags": T_AMOUNT,
	},
	"p20_greed_scale": {
		"display_name": "贪婪金秤",
		"max_level": 5,
		"short_desc": "提高经验星核收益与拾取范围",
		"shard_xp_mult_per_lvl": 0.15,
		"pickup_radius_pct_per_lvl": 0.15,
		"required_scaling_tag": 0,
		"affinity_scaling_tags": 0,
	},
}

# === 2. T3 亲授王牌秘印 (A01~A08) 权威数值常数（07:30 小首领圣坛专属，单局限 1 张） ===
const GLOBAL_VULN_CAP: float = 0.65

const ACE_A01_CRIT_CHANCE_BONUS: float = 0.16
const ACE_A01_CRIT_OVERFLOW_MULT: float = 2.40
const ACE_A01_SPLIT_COUNT: int = 2
const ACE_A01_SPLIT_DMG_RATIO: float = 0.45
const ACE_A01_SPLIT_ICD_SEC: float = 0.20

const ACE_A02_MAX_SHIELD_BONUS: float = 26.0
const ACE_A02_CUT_SHIELD_GAIN: float = 3.0
const ACE_A02_SONIC_BLADE_ATK_MULT: float = 0.65
const ACE_A02_SONIC_BLADE_ICD_SEC: float = 0.15
const ACE_A02_SHIELD_ATK_SPD_BONUS: float = 0.20

const ACE_A03_BURN_DURATION_SEC: float = 3.0
const ACE_A03_BURN_TICK_SEC: float = 0.50
const ACE_A03_BURN_ATK_MULT: float = 0.18
const ACE_A03_VULN_BONUS_PCT: float = 0.20
const ACE_A03_DURATION_BONUS: float = 0.40
const ACE_A03_DURATION_CAP: float = 2.35

const ACE_A04_ELITE_BOSS_DMG_BONUS: float = 0.20
const ACE_A04_KILLS_PER_STACK: int = 2
const ACE_A04_MAX_STACKS: int = 2
const ACE_A04_AREA_ATK_PER_STACK: float = 0.07

const ACE_A05_CDR_CAP: float = 0.50
const ACE_A05_CDR_BONUS: float = 0.12
const ACE_A05_DASH_CD_REDUCE_SEC: float = 1.0
const ACE_A05_DASH_ICD_SEC: float = 2.0

const ACE_A06_OVERLOAD_REFUND_BARS: float = 0.85
const ACE_A06_OVERLOAD_RETRIGGER_CD_SEC: float = 4.0

const ACE_A07_AWAKEN_MIN_LEVEL: int = 4
const ACE_A07_TRIAL_BONUS_SEC: float = 4.0
const ACE_A07_BONUS_REROLLS: int = 1
const ACE_A07_BONUS_ATK_PCT: float = 0.10

const ACE_A08_CORES_PER_STACK: int = 55
const ACE_A08_MAX_STACKS: int = 8
const ACE_A08_DMG_PER_STACK: float = 0.05
const ACE_A08_SPEED_PER_STACK: float = 0.02
const ACE_A08_MIDNIGHT_DMG_PER_STACK: float = 0.09
const ACE_A08_MIDNIGHT_SPEED_PER_STACK: float = 0.03

const ACES: Dictionary = {
	"a01_refract_mirror": {
		"display_name": "折跃星镜",
		"min_level": 6,
		"short_desc": "暴击率+16% · 溢出转爆伤升至1:2.4 · 弹道首暴分裂2道45%碎芒",
		"delta_summary": "暴击+16% · 溢出1:2.4\n首暴分裂×2 (0.20s ICD)",
		"required_any_open_tags": ["crit"],
		"affinity_open_tags": ["crit", "pierce"],
		"influenced_stat_ids": ["crit_chance", "crit_damage"],
		"stat_modifiers": [
			{"stat_id": "crit_chance", "op": "flat", "value": ACE_A01_CRIT_CHANCE_BONUS},
			{"stat_id": "crit_overflow_mult", "op": "cap_add", "value": 0.90},
		],
		"action_graph": {
			"on_crit": [
				{
					"op": "spawn_split_projectiles",
					"icd": ACE_A01_SPLIT_ICD_SEC,
					"count": ACE_A01_SPLIT_COUNT,
					"dmg_ratio": ACE_A01_SPLIT_DMG_RATIO,
					"spread_rad": 0.42,
					"lifetime": 0.90,
					"scale": 0.78,
					"require_split_flag": true,
					"tint": [1.0, 0.92, 0.56, 0.95],
				}
			],
		},
	},
	"a02_harbor_bell_heart": {
		"display_name": "镇港古钟心",
		"min_level": 6,
		"short_desc": "护盾+26 · 星跃可切轻弹 · 切弹回盾+3并反追踪音刃 · 持盾攻速+20%",
		"delta_summary": "护盾上限+26 · 持盾攻速+20%\n切弹回盾+3 + 0.65×追踪音刃",
		"affinity_open_tags": ["cooldown"],
		"affinity_when_shielded": true,
		"influenced_stat_ids": ["max_shield", "attack_speed"],
		"granted_flags": ["dash_cuts_orbs"],
		"stat_modifiers": [
			{"stat_id": "max_shield", "op": "flat", "value": ACE_A02_MAX_SHIELD_BONUS},
			{
				"stat_id": "attack_speed", "op": "add_pct", "value": ACE_A02_SHIELD_ATK_SPD_BONUS,
				"condition_id": "while_shielded"
			},
		],
		"action_graph": {
			"on_acquire": [
				{"op": "grant_shield", "amount": ACE_A02_MAX_SHIELD_BONUS},
			],
			"on_orb_cut": [
				{"op": "grant_shield", "amount": ACE_A02_CUT_SHIELD_GAIN, "scale_midnight": true},
				{
					"op": "spawn_counter_projectile",
					"icd": ACE_A02_SONIC_BLADE_ICD_SEC,
					"atk_mult": ACE_A02_SONIC_BLADE_ATK_MULT,
					"speed": 560.0,
					"lifetime": 1.40,
					"scale": 0.90,
					"motion": "homing",
					"tint": [0.68, 0.96, 1.0, 0.96],
				},
			],
		},
	},
	"a03_eternal_oil": {
		"display_name": "永昼星油",
		"min_level": 6,
		"short_desc": "直伤挂轻灼烧 · 灼烧/域内目标易伤+20% · 持续+40%(上限235%)",
		"delta_summary": "持续+40% (上限235%)\n灼烧与友域易伤 +20%",
		"affinity_open_tags": ["duration"],
		"influenced_stat_ids": ["duration_mult", "vuln"],
		"granted_flags": ["zone_burn_vuln"],
		"stat_modifiers": [
			{"stat_id": "duration_mult", "op": "add_pct", "value": ACE_A03_DURATION_BONUS},
			{"stat_id": "duration_mult", "op": "cap_add", "value": 0.35},
		],
		"action_graph": {
			"on_hit": [
				{
					"op": "apply_status",
					"status_id": "ace_burn",
					"exclude_self_owner": true,
				}
			],
		},
	},
	"a04_expedition_oath": {
		"display_name": "远征斩潮誓",
		"min_level": 6,
		"short_desc": "对精英/首领易伤+20% · 每斩2精英永久弹道+1(上限+2)且范围/攻+7%",
		"delta_summary": "精英/首领易伤 +20%\n斩精英叠弹道+2 · 范围/攻+14%",
		"affinity_open_tags": ["amount", "area"],
		"influenced_stat_ids": ["vuln", "extra_projectiles", "skill_area", "attack"],
		"stat_modifiers": [
			{"stat_id": "elite_boss_vuln", "op": "flat", "value": ACE_A04_ELITE_BOSS_DMG_BONUS},
		],
		"action_graph": {
			"on_elite_kill": [
				{
					"op": "stack_on_counter",
					"counter": "elite_kills",
					"step": ACE_A04_KILLS_PER_STACK,
					"max_stacks": ACE_A04_MAX_STACKS,
					"grants": [
						{"stat_id": "extra_projectiles", "op": "flat", "value": 1.0},
						{"stat_id": "skill_area", "op": "add_pct", "value": ACE_A04_AREA_ATK_PER_STACK},
						{"stat_id": "attack", "op": "add_pct", "value": ACE_A04_AREA_ATK_PER_STACK},
					],
				}
			],
		},
	},
	"a05_twin_hairspring": {
		"display_name": "停摆双游丝",
		"min_level": 6,
		"short_desc": "冷却上限升至50%(立获+12%) · 星跃令全武装剩余冷却-1.0s",
		"delta_summary": "冷却+12% (上限50%)\n星跃全冷却 -1.0s (2.0s ICD)",
		"affinity_open_tags": ["cooldown"],
		"influenced_stat_ids": ["cdr"],
		"stat_modifiers": [
			{"stat_id": "cdr", "op": "flat", "value": ACE_A05_CDR_BONUS},
			{"stat_id": "cdr", "op": "cap_add", "value": 0.05},
		],
		"action_graph": {
			"on_dash": [
				{
					"op": "reduce_weapon_cooldowns",
					"icd": ACE_A05_DASH_ICD_SEC,
					"amount": ACE_A05_DASH_CD_REDUCE_SEC,
				}
			],
		},
	},
	"a06_zero_star_seal": {
		"display_name": "零号寻星印",
		"min_level": 6,
		"short_desc": "燃夜超载期间必定暴击且直飞弹微追踪 · 超载结束返还0.85格蓄能",
		"delta_summary": "超载全武装必暴 + 微追踪\n超载结束返还 0.85 格能量",
		"required_any_open_tags": ["crit"],
		"affinity_open_tags": ["crit", "cooldown"],
		"influenced_stat_ids": ["crit_chance", "charge_rate"],
		"granted_flags": ["overload_guaranteed_crit", "overload_homing_bolts"],
		"action_graph": {
			"on_overload_end": [
				{
					"op": "refund_energy",
					"amount": ACE_A06_OVERLOAD_REFUND_BARS,
					"floating_text": "余能返还 +0.85",
				}
			],
		},
	},
	"a07_alchemy_resonator": {
		"display_name": "炼金谐振匣",
		"min_level": 9,
		"short_desc": "全武装Lv.4即可在锁匣提前觉醒(可续升Lv.5) · 攻+10% · 重随+1",
		"delta_summary": "武装 Lv.4 提前觉醒 · 攻+10%\n重随+1 · 密室总时+4.0s",
		"influenced_stat_ids": ["attack"],
		"stat_modifiers": [
			{"stat_id": "attack", "op": "add_pct", "value": ACE_A07_BONUS_ATK_PCT},
			{"stat_id": "awaken_min_level_delta", "op": "flat", "value": -1.0},
			{"stat_id": "trial_bonus_sec", "op": "flat", "value": ACE_A07_TRIAL_BONUS_SEC},
		],
		"action_graph": {
			"on_acquire": [
				{"op": "grant_rerolls", "amount": ACE_A07_BONUS_REROLLS},
			],
		},
	},
	"a08_midnight_pact": {
		"display_name": "零点星契",
		"min_level": 6,
		"short_desc": "每累计55星核全伤+5%/移速+2%(8层) · 午夜后升至+9%/+3%",
		"delta_summary": "每55星核 +5%伤/+2%速 (8层)\n00:00后升至 +9%伤/+3%速",
		"influenced_stat_ids": ["attack", "move_speed"],
		"action_graph": {
			"on_counter_sync": [
				{
					"op": "stack_on_counter",
					"counter": "star_cores_earned",
					"step": ACE_A08_CORES_PER_STACK,
					"max_stacks": ACE_A08_MAX_STACKS,
					"grants_normal": [
						{"stat_id": "attack", "op": "add_pct", "value": ACE_A08_DMG_PER_STACK},
						{"stat_id": "move_speed", "op": "add_pct", "value": ACE_A08_SPEED_PER_STACK},
					],
					"grants_midnight": [
						{"stat_id": "attack", "op": "add_pct", "value": ACE_A08_MIDNIGHT_DMG_PER_STACK},
						{"stat_id": "move_speed", "op": "add_pct", "value": ACE_A08_MIDNIGHT_SPEED_PER_STACK},
					],
				}
			],
		},
	},
}
