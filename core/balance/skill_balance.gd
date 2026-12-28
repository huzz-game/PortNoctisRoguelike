class_name SkillBalance
extends RefCounted
## 武装与技能数值总表（单一真相源）：槽位上限、觉醒统一乘区、7 把武装全量参数、星楔与钟波专属参数。
## 仅包含纯常量配置，由 WeaponManager / StarWedgeField / EchoBellField / BalanceSync 与仿真器共用。

# === 1. 槽位与通用缩放规则 ===
const MAX_EXTRA_WEAPON_SLOTS: int = 4 # 除角色本命武装外的自由武装槽数（1 本命 + 4 自由 = 5 槽）
const MAX_WEAPON_LEVEL: int = 5 # 武装最高普通等级（Lv.5 开星核锁匣直接觉醒；携淬火星髓可异变进化）
const LEVEL_BONUS_PROJ_THRESHOLD: int = 3 # 升至 Lv.3 时额外 +1 弹道
const MIN_BASE_COOLDOWN_SEC: float = 0.18 # 冷却缩减前的基础冷却下限 (秒)
const MIN_EFFECTIVE_COOLDOWN_SEC: float = 0.14 # 冷却缩减后的最终冷却下限 (秒)
const PROJECTILE_INFINITE_PIERCE_ICD_SEC: float = 0.28 # 永久穿透弹体（回旋等）单目标受击冷却 (秒)

# === 2. Lv.5 星核觉醒统一增益与淬火星髓状态校准值（v2.2 10,000 局全耦合定稿） ===
const AWAKENING_DMG_MULT: float = 1.26 # 觉醒伤害倍率 (×1.26)
const AWAKENING_CD_MULT: float = 0.84 # 觉醒冷却倍率 (-16%，回声钟波/落雷星针除外)
const AWAKENING_EXTRA_PROJ: int = 1 # 觉醒额外弹道 (+1)
const AWAKENING_EXTRA_PIERCE: int = 1 # 觉醒额外穿透 (+1)
const AWAKENING_AREA_MULT: float = 1.22 # 觉醒技能范围倍率 (×1.22)
const AWAKENING_CARD_DELTA_TEXT: String = "伤害 ×1.26 · 冷却 -16%\n额外弹道 +1 · 穿透 +1"

const MARROW_SLOW_ELITE_PCT: float = 0.25
const MARROW_SLOW_BOSS_PCT: float = 0.15
const MARROW_VULN_STACK2_BONUS: float = 0.36
const MARROW_BURN_TICK_SEC: float = 0.50
const MARROW_BURN_MAX_STACKS: int = 4
const MARROW_FREEZE_ELITE_DUR_SEC: float = 1.0
const MARROW_FREEZE_IMMUNE_ICD_SEC: float = 4.0
const MARROW_FREEZE_BOSS_CHILL_SEC: float = 2.0
const MARROW_FREEZE_BOSS_SLOW_PCT: float = 0.20
const MARROW_STUN_ELITE_DUR_SEC: float = 0.75
const MARROW_STUN_BOSS_DUR_SEC: float = 0.40
const MARROW_STUN_ICD_SEC: float = 5.0
const MARROW_STUN_BOSS_ICD_SEC: float = 8.0


static func get_marrow_proc_coeff(weapon_id: StringName) -> float:
	var w: WeaponData = ContentRegistry.get_weapon(weapon_id)
	if w != null:
		return w.proc_coeff
	var key: String = String(weapon_id)
	if WEAPONS.has(key):
		var cfg: Dictionary = WEAPONS[key] as Dictionary
		return float(cfg.get("proc_coeff", 0.75))
	return 0.75

# === 3. 各形态特殊机制参数 ===
const HOMING_MAX_VOLLEY: int = 5 # W01 齐射软上限（溢出转 +18% 伤，防高密弹幕糊屏）
const HOMING_OVERFLOW_DMG_BONUS: float = 0.18
const HOMING_AWAKENED_SPEED_MULT: float = 1.20
const HOMING_LIFETIME_SEC: float = 1.9
const SCATTER_MIN_PELLETS: int = 4
const SCATTER_EXTRA_PELLETS: int = 2
const SCATTER_ARC_NORMAL_RAD: float = 0.65
const SCATTER_ARC_AWAKENED_RAD: float = 0.95
const SCATTER_LIFETIME_SEC: float = 0.78
const ORBIT_SPIN_SPEED_NORMAL: float = 2.6 # 环火旋转角速度 (rad/s)
const ORBIT_SPIN_SPEED_AWAKENED: float = 3.8
const ORBIT_HIT_ICD_SEC: float = 0.28 # 环火单目标受击冷却 (秒)
const ORBIT_HIT_ICD_MIN_SEC: float = 0.14 # 环火受冷却缩减后的单目标最小受击间隔 (秒)
const ORBIT_AWAKENED_RANGE_MULT: float = 1.20
const ORBIT_AWAKENED_EXTRA_ORBS: int = 2
const ORBIT_MAX_ORBS: int = 8
const REFRACT_MAX_BEAMS: int = 4
const REFRACT_BASE_BOUNCES: int = 3
const REFRACT_AWAKENED_BONUS_BOUNCES: int = 3
const REFRACT_LIFETIME_SEC: float = 1.6
const BOOMERANG_MAX_BLADES: int = 4
const BOOMERANG_LIFETIME_SEC: float = 1.75
const SONIC_AWAKENED_MIN_CD_SEC: float = 2.85 # 永夜镇魂钟低频锁冷却 (匹配 3s 精英易伤)
const SONIC_AWAKENED_POST_CDR_MIN_CD_SEC: float = 1.80 # 永夜镇魂钟吃满冷却后保底下限（防 Q 超载顶掉 3 浪）

# === 4. W07 封域星楔专属参数 (StarWedgeField) ===
const WEDGE_MAX_HARD: int = 6
const WEDGE_BEAM_TICK_INTERVAL_SEC: float = 0.34
const WEDGE_DETONATION_HOLD_SEC: float = 0.85
const WEDGE_IDLE_LIFETIME_SEC: float = 28.0
const WEDGE_LEVEL_MAX_COUNT: Array[int] = [3, 3, 4, 4, 5]
const WEDGE_LEVEL_CIRCUIT_SEC: Array[float] = [2.40, 2.10, 1.80, 1.55, 1.30]
const WEDGE_LEVEL_BEAM_MULT: Array[float] = [0.65, 0.82, 1.00, 1.20, 1.45]
const WEDGE_LEVEL_BURST_MULT: Array[float] = [5.4, 6.8, 8.4, 10.2, 12.5]
const WEDGE_AWAKENED_MAX_COUNT: int = 6
const WEDGE_AWAKENED_CIRCUIT_SEC: float = 1.20
const WEDGE_AWAKENED_BEAM_MULT: float = 1.90
const WEDGE_AWAKENED_BURST_MULT: float = 18.0

# === 5. W15 回声钟波专属参数 (EchoBellField) ===
const BELL_ELITE_VULN_DURATION_SEC: float = 3.0 # 觉醒钟波精英震荡易伤时长 (秒)
const BELL_ELITE_VULN_BONUS_PCT: float = 0.25 # 精英易伤增伤幅度 (+25%)
const BELL_AWAKENED_DELAYS: Array[float] = [0.06, 0.28, 0.52]
const BELL_AWAKENED_RADII: Array[float] = [0.80, 1.08, 1.38]
const BELL_AWAKENED_DMG_MULTS: Array[float] = [0.60, 0.80, 1.15]
const BELL_AWAKENED_DURATIONS: Array[float] = [0.40, 0.46, 0.56]
const BELL_AWAKENED_KB_MULTS: Array[float] = [0.85, 1.05, 1.40]

# === 5b. W03 流星火雨专属参数 (MeteorRainField) ===
const METEOR_STRIKE_DELAY_SEC: float = 0.50 # 单颗星陨从裂空星隙划开到砸地总时长 (秒)
const METEOR_STAGGER_SEC: float = 0.13 # 同轮连发星陨错峰间隔 (秒)
const METEOR_MAX_VOLLEY: int = 5 # 单轮最大陨星颗数封顶（溢出转伤害，防糊屏）
const METEOR_OVERFLOW_DMG_BONUS: float = 0.18 # 超出 5 颗后每颗额外弹道转化的增伤 (+18%)
const METEOR_LV5_BONUS_COUNT: int = 1 # Lv.5 额外增加 1 颗陨星
const METEOR_CRATER_DURATION_SEC: float = 2.0 # 觉醒熔金星坑持续时长 (秒)
const METEOR_CRATER_TICK_SEC: float = 0.40 # 觉醒熔金星坑灼烧判定间隔 (秒)
const METEOR_CRATER_TICK_MULT: float = 0.42 # 觉醒熔金星坑每跳伤害相对主陨星比例 (0.42x)
const METEOR_AFTERSHOCK_MULT: float = 0.60 # 觉醒暴击伴落副星伤害比例 (0.60x，不可递归)
const METEOR_AFTERSHOCK_RADIUS_MULT: float = 0.78 # 觉醒伴落副星爆炸半径比例

# === 5c. W04 引魂星蝶专属参数 (SoulButterflyField) ===
const BUTTERFLY_MAX_ESCORT_LV1: int = 2 # Lv.1~2 无怪护主待机上限（防攒核弹与遮挡主角）
const BUTTERFLY_MAX_ESCORT_LV3: int = 3 # Lv.3~4 无怪护主待机上限
const BUTTERFLY_MAX_ESCORT_LV5: int = 4 # Lv.5 / 觉醒无怪护主待机上限
const BUTTERFLY_MIN_ESCORT_SEC: float = 0.36 # 星蝶出灯后最短护主巡游时长 (秒)
const BUTTERFLY_LATCH_DURATION_SEC: float = 0.64 # 扑中目标后附着扇翅灼蚀总时长 (秒)
const BUTTERFLY_LATCH_TICK_SEC: float = 0.32 # 附着鳞粉跳伤间隔 (共 2 跳)
const BUTTERFLY_LATCH_TICK_MULT: float = 0.20 # 每跳鳞粉伤相对主爆伤比例 (2 * 0.20 = 0.40x)
const BUTTERFLY_MAX_VOLLEY: int = 4 # 单次施法生成星蝶上限（溢出转增伤）
const BUTTERFLY_OVERFLOW_DMG_BONUS: float = 0.18 # 超出上限每额外弹道转增伤 (+18%)
const BUTTERFLY_SPLIT_COUNT: int = 2 # 觉醒主蝶引爆分裂子蝶数量 (不可递归)
const BUTTERFLY_SPLIT_DMG_MULT: float = 0.35 # 觉醒分裂子蝶引爆伤害比例 (0.35x，总增幅约 +70%)
const BUTTERFLY_SOUL_POP_THRESHOLD: int = 6 # 无击杀时每累计引爆 6 只主蝶保底飞回 1 缕归魂微光（单 Boss 续航保底）
const BUTTERFLY_SOUL_HEAL_NORMAL: float = 1.5 # 普通态归魂微光回复生命值
const BUTTERFLY_SOUL_HEAL_AWAKENED: float = 2.0 # 觉醒态归魂微光回复生命值
const BUTTERFLY_SOUL_HEAL_ICD_SEC: float = 2.50 # 归魂回血内置最小间隔 (秒，封顶每分钟 ~36~48 HP)

# === 5d. W05 落雷星针专属参数 (ThunderSpireField — 持续/CD 自然控场 3~6 域 + 存活雷域避让 + 单怪独立麻痹CD) ===
const THUNDER_MAX_VOLLEY: int = 5 # 单轮落雷星针数上限（溢出转增伤）
const THUNDER_OVERFLOW_DMG_BONUS: float = 0.18 # 超出上限每额外弹道转增伤 (+18%)
const THUNDER_STAGGER_SEC: float = 0.12 # 同轮多根星针错峰劈落间隔 (秒)
const THUNDER_LV5_BONUS_COUNT: int = 0 # Lv.5 不额外加针，靠扩域+延持续质变 (Lv.1=1, Lv.3=2, Lv.5=2, 觉醒=3)
const THUNDER_RADIUS_PER_LEVEL: float = 9.0 # 升级每级直接扩大雷域半径 (+9px: 78 -> 114px)
const THUNDER_BASE_DURATION_SEC: float = 2.60 # Lv.1 雷域持续时长 (长持续控场)
const THUNDER_DURATION_PER_LEVEL: float = 0.30 # 升级每级延长雷域持续 (+0.30s: 2.6s -> 3.8s)
const THUNDER_AWAKENED_DMG_MULT: float = 1.35 # 觉醒专属重型增伤倍率 (×1.35，配合3针+终爆实现稳健质变)
const THUNDER_AWAKENED_AREA_MULT: float = 1.38 # 觉醒专属扩域倍率 (×1.38: 114 -> ~157px，控噪防全屏盖底)
const THUNDER_AWAKENED_RADIUS_CAP: float = 245.0 # 觉醒态雷域最大视觉与判定半径软上限 (px，防全屏过曝)
const THUNDER_AWAKENED_DURATION_SEC: float = 4.80 # 觉醒态长持续雷狱时长 (秒；无被动 3×4.8/5.0≈3 域)
const THUNDER_AWAKENED_BASE_CD_SEC: float = 5.00 # 觉醒态控冷却基线 (秒；仍完整吃减CD被动)
const THUNDER_AWAKENED_POST_CDR_MIN_CD_SEC: float = 4.00 # 觉醒态减CD保底下限 (秒；满被动自然控在 ≤6 域)
const THUNDER_TICK_SEC_NORMAL: float = 0.42 # 普通态圆域内跳电间隔 (秒)
const THUNDER_TICK_SEC_AWAKENED: float = 0.36 # 觉醒态跳电间隔 (秒)
const THUNDER_TICK_DMG_MULT_NORMAL: float = 0.22 # 普通态每跳电弧伤害相对落雷倍率 (克制单跳伤)
const THUNDER_TICK_DMG_MULT_AWAKENED: float = 0.34 # 觉醒态每跳电弧伤害相对落雷倍率
const THUNDER_AWAKENED_FINALE_MULT: float = 1.25 # 觉醒雷域消散过载终结爆倍率 (1.25x)
const THUNDER_ENEMY_TICK_ICD_SEC: float = 0.34 # 重叠雷域单怪跳电防叠最小间隔 (秒)
# 相邻雷域最小圆心距倍率（按直径 D=2R 计：1.0D=边缘贴紧，1.5D=3.0R 留足半直径呼吸感）
const THUNDER_MIN_SEP_DIAMETER_MULT: float = 1.50
const THUNDER_MAX_SEP_DIAMETER_MULT: float = 3.00 # 相邻雷域理想最大圆心距倍率（按直径 D=2R 计：3.0D=6.0R）
const THUNDER_MIN_SEP_RADIUS_MULT: float = THUNDER_MIN_SEP_DIAMETER_MULT * 2.0 # = 3.0R (1.5× 直径)
const THUNDER_IDEAL_SEP_RADIUS_MULT: float = 4.20 # = 2.1× 直径（处于 1.5D~3.0D 黄金分布中段）
const THUNDER_MAX_SEP_RADIUS_MULT: float = THUNDER_MAX_SEP_DIAMETER_MULT * 2.0 # = 6.0R (3.0× 直径)
# 跨轮避让场上存活雷域同享 1.5× 直径（3.0R）硬间距
const THUNDER_ACTIVE_ZONE_SEP_MULT: float = THUNDER_MIN_SEP_RADIUS_MULT
const THUNDER_PARA_DUR_NORMAL: float = 0.35 # 普通怪轻微麻痹定身时长 (秒)
const THUNDER_PARA_DUR_ELITE: float = 0.20 # 精英怪轻微麻痹打断时长 (不破铁壁盾)
const THUNDER_PARA_BOSS_SLOW_SEC: float = 0.40 # 首领免定身转为触电顿挫减速时长 (秒)
const THUNDER_PARA_BOSS_SLOW_PCT: float = 0.18 # 首领触电顿挫减速比例 (-18%)
const THUNDER_PARA_ICD_NORMAL: float = 3.20 # 普通怪单怪独立麻痹免疫 CD (秒)
const THUNDER_PARA_ICD_ELITE: float = 5.00 # 精英怪单怪独立麻痹免疫 CD (秒)
const THUNDER_PARA_ICD_BOSS: float = 6.00 # 首领单怪独立麻痹免疫 CD (秒)
const THUNDER_AWAKENED_PULL_LEAD_SEC: float = 0.55 # 觉醒雷狱到期前收网内吸时长 (秒)
const THUNDER_AWAKENED_PULL_SPEED_NORMAL: float = 135.0 # 觉醒收网普通怪向心内吸速度 (px/s)
const THUNDER_AWAKENED_PULL_SPEED_ELITE: float = 52.0 # 觉醒收网精英怪轻微牵引速度 (px/s)
const THUNDER_AWAKENED_PULL_MIN_RADIUS_PX: float = 26.0 # 内吸安全停步半径 (px，防叠穿星针)
const THUNDER_AWAKENED_PULL_BOSS_SLOW_SEC: float = 0.35 # 首领免疫位移转为收网期短暂触电减速 (秒)
const THUNDER_AWAKENED_PULL_BOSS_SLOW_PCT: float = 0.16 # 首领收网期触电减速比例 (-16%)
const THUNDER_AWAKENED_FINALE_KNOCKBACK: float = 165.0 # 觉醒3D半球过载终爆统一外推震飞力度

# === 5e. W08 炼金火瓶专属参数 (OilFlaskField — 中程高抛持续火油封域 + 觉醒溅池减速续燃) ===
const FLASK_FLIGHT_SEC: float = 0.50 # 抛物线高抛飞行时长 (秒)
const FLASK_STAGGER_SEC: float = 0.11 # 同轮多瓶错峰抛掷间隔 (秒)
const FLASK_MAX_VOLLEY: int = 4 # 单轮火瓶数上限（溢出转增伤，防副池乘法爆炸）
const FLASK_OVERFLOW_DMG_BONUS: float = 0.18 # 超出上限每额外数量转增伤 (+18%)
const FLASK_RADIUS_PER_LEVEL: float = 5.0 # 升级每级扩大油池半径 (+5px: 62 -> 82px)
const FLASK_BASE_DURATION_SEC: float = 3.40 # Lv.1 焰油池基础持续时长 (秒)
const FLASK_DURATION_PER_LEVEL: float = 0.35 # 升级每级延长持续 (+0.35s: 3.40 -> 4.80s)
const FLASK_AWAKENED_DURATION_SEC: float = 5.20 # 觉醒态基础持续时长 (秒)
const FLASK_TICK_SEC: float = 0.45 # 油池灼烧跳伤间隔 (秒)
const FLASK_ENEMY_TICK_ICD_SEC: float = 0.36 # 重叠油池单怪灼烧防叠最小间隔 (秒)
const FLASK_TICK_DMG_MULT_NORMAL: float = 0.48 # 普通态每跳相对碎瓶伤比例
const FLASK_TICK_DMG_MULT_AWAKENED: float = 0.52 # 觉醒态每跳相对碎瓶伤比例
const FLASK_MIN_SEP_RADIUS_MULT: float = 2.10 # 多瓶分散最小椭圆间距倍率 (1.05D 避免火海重叠堆叠)
const FLASK_SUBPOOL_COUNT: int = 2 # 觉醒碎瓶溅射副油池数量（不可递归）
const FLASK_SUBPOOL_RADIUS_MULT: float = 0.68 # 觉醒副油池半径倍率
const FLASK_SUBPOOL_SPLASH_DIST_MULT: float = 1.48 # 觉醒副油池外溅距离倍率（避免盖在主池中心）
const FLASK_SUBPOOL_DURATION_MULT: float = 0.72 # 觉醒副油池持续时长倍率
const FLASK_SUBPOOL_TICK_DMG_RATIO: float = 0.75 # 觉醒副油池灼烧伤害比例
const FLASK_MAX_ACTIVE_POOLS_NORMAL: int = 5 # 普通态同屏油池软上限
const FLASK_MAX_ACTIVE_POOLS_AWAKENED: int = 6 # 觉醒态同屏油池软上限（严控地面遮挡防糊屏）
const FLASK_MERGE_OVERLAP_RATIO: float = 0.50 # 新落油池距已有活池严重重叠时直接融合续燃而非双层叠加
const FLASK_AWAKENED_SLOW_NORMAL: float = 0.25 # 觉醒热油粘滞减速 -25%（普怪）
const FLASK_AWAKENED_SLOW_ELITE: float = 0.18 # 觉醒热油粘滞减速 -18%（精英）
const FLASK_AWAKENED_SLOW_BOSS: float = 0.12 # 觉醒热油粘滞减速 -12%（首领）
const FLASK_AWAKENED_SLOW_DURATION_SEC: float = 0.70 # 单次刷新油池减速持续时长（离池自动消散）
const FLASK_KILL_REFRESH_SEC: float = 1.20 # 觉醒池内击杀延长该池燃烧时长 (+1.2s)
const FLASK_KILL_REFRESH_CAP_MULT: float = 1.80 # 单池续燃时长上限倍率 (1.80x 初始时长，防永动占槽)

# === 5f. W09 暖炉脉冲专属参数 (HearthPulseField — 120° 焦裂熔扇 + 怪密蓄压 + 觉醒三拍耀斑回盾) ===
const HEARTH_SECTOR_HALF_COS: float = 0.50 # 120° 扇面半角 cos(60°)
const HEARTH_PRESSURE_PER_ENEMY: float = 0.05 # 光域内每名敌人加速冷却恢复 +5%
const HEARTH_PRESSURE_BONUS_CAP: float = 0.50 # 怪密蓄压最高提速 +50%
const HEARTH_FLARE_EVERY_N: int = 3 # 觉醒每第 3 次脉冲迸发港心耀斑
const HEARTH_FLARE_DMG_MULT: float = 1.55 # 港心耀斑伤害倍率
const HEARTH_FLARE_RADIUS_MULT: float = 1.25 # 港心耀斑范围倍率
const HEARTH_FLARE_SHIELD_GAIN: float = 12.0 # 耀斑回复封顶护盾（无盾转临时护盾上限 24）
const HEARTH_FLARE_TEMP_SHIELD_CAP: float = 24.0
const HEARTH_FLARE_SHIELD_ICD_SEC: float = 4.0 # 耀斑回盾内置冷却 (秒，防 A05 刷盾)

# === 5g. W10 熔金星雷专属参数 (MoltenMineField — 贴地感应雷 + 链式火引单目标递减 + 熔斑) ===
const MINE_MAX_VOLLEY: int = 3 # 单轮布雷上限（溢出转 +18% 伤）
const MINE_OVERFLOW_DMG_BONUS: float = 0.18
const MINE_MAX_ACTIVE_NORMAL: int = 8 # 普通态场上星雷硬上限
const MINE_MAX_ACTIVE_AWAKENED: int = 10 # 觉醒态场上星雷硬上限
const MINE_BASE_DURATION_SEC: float = 7.5 # 单雷存在时长 (秒)
const MINE_ARM_DELAY_SEC: float = 0.30 # 落雷布防时间 (秒)
const MINE_TRIGGER_RADIUS_PX: float = 52.0 # 触敌感应与吸附半径 (px)
const MINE_CHAIN_LINK_DIST_PX: float = 155.0 # 觉醒链式火引最大间距 (px)
const MINE_CHAIN_MAX_LINKS: int = 5 # 单次连锁引爆最多波及 5 颗
const MINE_CHAIN_STEP_DELAY_SEC: float = 0.08 # 连锁递推错拍间隔 (秒)
const MINE_MULTI_HIT_CAP_MULT: float = 2.0 # 单目标同轮连爆总伤封顶 2.0x 单雷伤
const MINE_SCORCH_DURATION_SEC: float = 2.4 # 觉醒熔斑持续时长 (秒)
const MINE_SCORCH_TICK_SEC: float = 0.45 # 觉醒熔斑跳伤间隔 (秒)
const MINE_SCORCH_TICK_MULT: float = 0.34 # 觉醒熔斑每跳相对单雷伤比例
const MINE_ENEMY_TICK_ICD_SEC: float = 0.36 # 熔斑单目标防叠 ICD (秒)

# === 5h. W13 时砂锯轮专属参数 (CombatProjectile MotionType.RICOCHET — 0 新 Field) ===
const SAW_MAX_VOLLEY: int = 4 # 单轮发射锯轮上限（溢出转 +18% 伤）
const SAW_OVERFLOW_DMG_BONUS: float = 0.18
const SAW_MAX_ACTIVE_NORMAL: int = 6 # 普通态同屏锯轮硬上限
const SAW_MAX_ACTIVE_AWAKENED: int = 8 # 觉醒态同屏锯轮硬上限
const SAW_BASE_LIFETIME_SEC: float = 3.20 # 基础存在时长 (吃持续加成)
const SAW_VIRTUAL_RING_RADIUS_PX: float = 420.0 # 世界坐标玩家中心弹性表盘环半径 (px)
const SAW_BOUNCE_ICD_SEC: float = 0.14 # 防墙角 60Hz 鬼畜连弹最小间隔 (秒)
const SAW_AWAKENED_MAX_STACKS: int = 5 # 觉醒反弹线性叠层硬上限 (5 层)
const SAW_AWAKENED_DMG_PER_BOUNCE: float = 0.08 # 每层 +8% 伤 (封顶 +40%)
const SAW_AWAKENED_SPEED_PER_BOUNCE: float = 0.04 # 每层 +4% 速
const SAW_AWAKENED_RADIUS_PER_BOUNCE: float = 0.05 # 每层 +5% 径
const SAW_REWIND_SLASH_MULT: float = 1.25 # 满 5 弹触发 1 次星青十字时砂回溯斩倍率
const SAW_REWIND_SLASH_RADIUS_PX: float = 72.0 # 时砂回溯斩半径硬限 (px)

# === 5i. W14 星轨剑阵专属参数 (OrbitLayer 静态扇拱 + CombatProjectile 穿透齐射) ===
const SWORD_MAX_VOLLEY: int = 5 # 单轮星剑数量硬上限（溢出转 +15% 伤，防高密糊屏）
const SWORD_OVERFLOW_DMG_BONUS: float = 0.15
const SWORD_STAGGER_SEC: float = 0.06 # 齐射错峰间隔 (秒，不拖冷却)
const SWORD_LIFETIME_SEC: float = 1.15
const SWORD_AWAKENED_FINALE_MULT: float = 2.10 # 觉醒末柄巨剑十字裁决斩伤害倍率（免疫 A01 分裂）
const SWORD_AWAKENED_CROSS_RADIUS_PX: float = 84.0 # 十字晶格裁决斩基础半径 (px)

# === 5j. W16 碎潮圣戟专属参数 (TideHalberdField — 奇偶横扫/破盾重刺交替 + 觉醒切弹金浪) ===
const HALBERD_SWEEP_DMG_RATIO: float = 0.90 # 奇数次宽扇横扫伤害比例
const HALBERD_THRUST_DMG_RATIO: float = 1.60 # 偶数次破盾重刺伤害比例
const HALBERD_SWEEP_HALF_COS: float = 0.15 # ~162° 前方宽扇横扫
const HALBERD_THRUST_WIDTH_PX: float = 54.0 # 前刺枪道半宽×2
const HALBERD_BOSS_BONUS_MULT: float = 1.20 # 重刺对首领额外 +20% 破甲直伤（免硬直）
const HALBERD_SHIELD_OR_VULN_BOSS_MULT: float = 1.45 # 持盾或目标处于钟波震荡易伤时重刺对首领额外焦点联动倍率
const HALBERD_AWAKENED_BURST_MULT: float = 0.65 # 觉醒重刺焦点熔金爆破比例
const HALBERD_AWAKENED_BURST_RADIUS_PX: float = 76.0

# === 5k. W17 潮汐回力叉专属参数 (TidalHarpoonField — 钉锚逆向收束勒割 + 觉醒裂流带) ===
const HARPOON_MAX_VOLLEY: int = 3 # 单轮鱼叉数量上限（溢出转 +18% 伤）
const HARPOON_OVERFLOW_DMG_BONUS: float = 0.18
const HARPOON_OUTBOUND_DMG_RATIO: float = 0.45 # 去程穿刺伤害比例
const HARPOON_PULL_SLICE_DMG_RATIO: float = 0.75 # 钉锚逆向收束勒割伤害比例
const HARPOON_MAX_ACTIVE_STRIPS: int = 4 # 觉醒裂流带同屏硬上限
const HARPOON_RIFT_DURATION_SEC: float = 2.0 # 觉醒裂流带基础持续 (秒，吃 ★+持续)
const HARPOON_RIFT_TICK_SEC: float = 0.40 # 裂流带跳伤间隔 (秒)
const HARPOON_RIFT_TICK_MULT: float = 0.36 # 裂流带每跳相对单叉伤比例
const HARPOON_RIFT_ENEMY_ICD_SEC: float = 0.36 # 裂流带单目标防叠 ICD (秒)
const HARPOON_RIFT_SLOW_PCT: float = 0.24 # 裂流带减速 -24%

# === 5l. W18 航标浮游灯专属参数 (OrbitLayer 中环 4 铜灯 + CombatProjectile 贯通射线) ===
const BEACON_MAX_LANTERNS: int = 4 # 视觉与实体硬上限 4 盏铜灯（溢出转 +18% 伤）
const BEACON_OVERFLOW_DMG_BONUS: float = 0.18
const BEACON_ORBIT_RADIUS_PX: float = 52.0 # 中环椭圆半径（与 W06 外环/W14 背拱零重叠）
const BEACON_LIFETIME_SEC: float = 0.85
const BEACON_OVERLOAD_BEAM_ICD_SEC: float = 0.25 # 觉醒 Q 粗光柱单目标受击 ICD (替代常态点射)
const BEACON_OVERLOAD_BEAM_DMG_MULT: float = 0.90 # 觉醒 Q 粗光柱每跳伤害倍率
const BEACON_OVERLOAD_BEAM_WIDTH_PX: float = 18.0 # 粗光柱宽度硬限 <= 18px（禁 Additive，z=6）

# === 6. 全量附魔武装单卡数值表（同步覆盖 weapons/data/*.tres 数值与能力标签字段） ===
const T_AMOUNT: int = WeaponData.TAG_AMOUNT
const T_AREA: int = WeaponData.TAG_AREA
const T_DURATION: int = WeaponData.TAG_DURATION
const T_COOLDOWN: int = WeaponData.TAG_COOLDOWN
const T_PIERCE: int = WeaponData.TAG_PIERCE
const T_CRIT: int = WeaponData.TAG_CRIT

const WEAPONS: Dictionary = {
	"w01_firefly_bolt": {
		"chassis": "projectile",
		"delivery_style": "homing_volley",
		"view_binding": "firefly_bolt",
		"prefer_los_aim": true,
		"base_damage_mult": 1.0,
		"damage_mult_per_level": 0.24,
		"base_cooldown": 0.76,
		"cooldown_reduction_per_level": 0.05,
		"base_projectiles": 1,
		"projectile_speed": 440.0,
		"base_pierce": 0,
		"base_range": 560.0,
		"base_radius": 18.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.85,
		"open_tags": ["delivery.projectile", "element.star"],
		"count_unit": "飞弹",
		"max_volley": HOMING_MAX_VOLLEY,
		"overflow_dmg_bonus": HOMING_OVERFLOW_DMG_BONUS,
		"spread_rad_normal": 0.36,
		"base_duration_sec": HOMING_LIFETIME_SEC,
		"speed_mult_awakened": HOMING_AWAKENED_SPEED_MULT,
		"scale_normal": 1.0,
		"scale_awakened": 1.15,
		"tint": [1.0, 0.96, 0.72, 0.95],
		"sfx_key": "fire_bolt",
		"sfx_pitch_rand": 0.06,
		"sfx_volume_db": -5.0,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n额外弹道 +1 · 穿透 +1",
	},
	"w02_star_scatter": {
		"chassis": "projectile",
		"delivery_style": "cone_scatter",
		"view_binding": "star_scatter",
		"prefer_los_aim": true,
		"base_damage_mult": 0.64,
		"damage_mult_per_level": 0.21,
		"base_cooldown": 1.16,
		"cooldown_reduction_per_level": 0.06,
		"base_projectiles": 5,
		"projectile_speed": 480.0,
		"base_pierce": 0,
		"base_range": 320.0,
		"base_radius": 16.0,
		"knockback": 55.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.36,
		"open_tags": ["delivery.projectile", "element.flame"],
		"count_unit": "飞弹",
		"min_pellets": SCATTER_MIN_PELLETS,
		"extra_pellets": SCATTER_EXTRA_PELLETS,
		"spread_rad_normal": SCATTER_ARC_NORMAL_RAD,
		"spread_rad_awakened": SCATTER_ARC_AWAKENED_RAD,
		"base_duration_sec": SCATTER_LIFETIME_SEC,
		"awakened_bonus_pierce": 1,
		"scale_normal": 0.88,
		"scale_awakened": 0.88,
		"speed_decay_profile": true,
		"tint": [1.0, 0.85, 0.45, 0.92],
		"sfx_key": "fire_bolt",
		"sfx_pitch_rand": 0.08,
		"sfx_volume_db": -4.0,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n额外弹道 +1 · 穿透 +1",
	},
	"w03_meteor_rain": {
		"chassis": "strike",
		"delivery_style": "meteor_cluster",
		"base_damage_mult": 1.45,
		"damage_mult_per_level": 0.32,
		"base_cooldown": 2.65,
		"cooldown_reduction_per_level": 0.15,
		"base_projectiles": 2,
		"projectile_speed": 620.0,
		"base_pierce": 99,
		"base_range": 420.0,
		"base_radius": 68.0,
		"knockback": 105.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": T_DURATION,
		"proc_coeff": 0.90,
		"open_tags": ["delivery.strike", "element.flame"],
		"count_unit": "星陨",
		"lv5_bonus_count": METEOR_LV5_BONUS_COUNT,
		"max_volley": METEOR_MAX_VOLLEY,
		"overflow_dmg_bonus": METEOR_OVERFLOW_DMG_BONUS,
		"stagger_sec": METEOR_STAGGER_SEC,
		"flight_sec": METEOR_STRIKE_DELAY_SEC,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n星陨 +1 · 范围 ×1.22",
	},
	"w06_orbit_fire": {
		"chassis": "orbit",
		"delivery_style": "elliptical_orbit",
		"companion_visual": "orbit_orbs",
		"base_damage_mult": 0.94,
		"damage_mult_per_level": 0.25,
		"base_cooldown": 0.30,
		"cooldown_reduction_per_level": 0.02,
		"base_projectiles": 2,
		"projectile_speed": 220.0,
		"base_pierce": 99,
		"base_range": 108.0,
		"base_radius": 20.0,
		"knockback": 42.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.42,
		"open_tags": ["delivery.orbit", "element.flame"],
		"count_unit": "火球",
		"awakening_delta": "伤害 ×1.26 · 转速大幅提升\n火球 +2 · 环绕扩圈 ×1.20",
	},
	"w07_lamp_post": {
		"chassis": "deployable",
		"delivery_style": "polygon_circuit",
		"base_damage_mult": 0.96,
		"damage_mult_per_level": 0.26,
		"base_cooldown": 3.20,
		"cooldown_reduction_per_level": 0.30,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 320.0,
		"base_radius": 112.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": true,
		"scaling_tags": T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.65,
		"open_tags": ["delivery.deployable", "element.star", "mechanic.starlight_beacon"],
		"count_unit": "阵楔",
		"sfx_key": "lamp_lit",
		"sfx_pitch_rand": 0.06,
		"sfx_volume_db": -5.0,
		"burst_mult_table": [5.4, 6.8, 8.4, 10.2, 12.5],
		"deploy_count_table": [3, 3, 4, 4, 5],
		"awakening_delta": "爆破 18.0× · 六楔极速闭环\n范围 ×1.22 · 闭环蒸发敌弹",
	},
	"w11_star_prism": {
		"chassis": "beam",
		"delivery_style": "refract_bounce",
		"view_binding": "prism_beam",
		"prefer_los_aim": true,
		"base_damage_mult": 1.25,
		"damage_mult_per_level": 0.32,
		"base_cooldown": 1.38,
		"cooldown_reduction_per_level": 0.07,
		"base_projectiles": 1,
		"projectile_speed": 680.0,
		"base_pierce": 1,
		"base_range": 620.0,
		"base_radius": 16.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.72,
		"open_tags": ["delivery.beam", "element.star"],
		"count_unit": "光束",
		"max_volley": REFRACT_MAX_BEAMS,
		"overflow_dmg_bonus": 0.18,
		"spread_rad_normal": 0.14,
		"base_bounces": REFRACT_BASE_BOUNCES,
		"awakened_bonus_bounces": REFRACT_AWAKENED_BONUS_BOUNCES,
		"base_duration_sec": REFRACT_LIFETIME_SEC,
		"scale_normal": 1.05,
		"scale_awakened": 1.05,
		"tint": [0.75, 0.96, 1.0, 0.95],
		"sfx_key": "fire_bolt",
		"sfx_pitch_rand": 0.04,
		"sfx_volume_db": -4.0,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n额外弹道 +1 · 穿透 +1",
	},
	"w12_boomerang_star": {
		"chassis": "projectile",
		"delivery_style": "boomerang_chakram",
		"view_binding": "boomerang_star",
		"prefer_los_aim": true,
		"base_damage_mult": 1.05,
		"damage_mult_per_level": 0.25,
		"base_cooldown": 1.45,
		"cooldown_reduction_per_level": 0.08,
		"base_projectiles": 1,
		"projectile_speed": 460.0,
		"base_pierce": 99,
		"base_range": 380.0,
		"base_radius": 24.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.55,
		"open_tags": ["delivery.projectile", "element.star"],
		"count_unit": "飞轮",
		"max_volley": BOOMERANG_MAX_BLADES,
		"overflow_dmg_bonus": 0.18,
		"spread_rad_normal": 0.42,
		"base_duration_sec": BOOMERANG_LIFETIME_SEC,
		"scale_normal": 1.15,
		"scale_awakened": 1.35,
		"infinite_pierce": true,
		"tint": [1.0, 0.94, 0.62, 0.96],
		"sfx_key": "fire_bolt",
		"sfx_pitch_rand": 0.05,
		"sfx_volume_db": -4.0,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n飞轮 +1 · 刃径扩增",
	},
	"w15_echo_bell": {
		"chassis": "pulse",
		"delivery_style": "omni_triple_wave",
		"base_damage_mult": 1.04,
		"damage_mult_per_level": 0.27,
		"base_cooldown": 2.25,
		"cooldown_reduction_per_level": 0.15,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 165.0,
		"base_radius": 165.0,
		"knockback": 285.0,
		"cuts_enemy_light_orbs": true,
		"scaling_tags": T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 1.15,
		"open_tags": ["delivery.pulse", "element.tide", "mechanic.starlight_beacon"],
		"count_unit": "",
		"awakened_cd_mode": "min_lock",
		"awakened_cd_param": SONIC_AWAKENED_MIN_CD_SEC,
		"awakened_post_cdr_min_cd": SONIC_AWAKENED_POST_CDR_MIN_CD_SEC,
		"dash_cd_floor_sec": 0.81,
		"awakening_delta": "三连扩音巨波 · 范围 ×1.22\n精英附加 3s 震荡易伤",
	},
	"w04_soul_butterfly": {
		"chassis": "summon",
		"delivery_style": "escort_latch",
		"base_damage_mult": 1.22,
		"damage_mult_per_level": 0.30,
		"base_cooldown": 1.98,
		"cooldown_reduction_per_level": 0.11,
		"base_projectiles": 1,
		"projectile_speed": 310.0,
		"base_pierce": 0,
		"base_range": 380.0,
		"base_radius": 42.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.65,
		"open_tags": ["delivery.summon", "element.star"],
		"count_unit": "星蝶",
		"max_volley": BUTTERFLY_MAX_VOLLEY,
		"overflow_dmg_bonus": BUTTERFLY_OVERFLOW_DMG_BONUS,
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n星蝶 +1 · 引爆裂双蝶",
	},
	"w05_thunder_spire": {
		"chassis": "zone",
		"delivery_style": "dispersion_spire",
		"require_target_in_range": true,
		"empty_retry_sec": 0.14,
		"base_damage_mult": 1.35,
		"damage_mult_per_level": 0.30,
		"base_cooldown": 2.75,
		"cooldown_reduction_per_level": 0.18,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 420.0,
		"base_radius": 78.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_DURATION | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.70,
		"open_tags": ["delivery.zone", "element.thunder"],
		"count_unit": "雷针",
		"lv5_bonus_count": THUNDER_LV5_BONUS_COUNT,
		"max_volley": THUNDER_MAX_VOLLEY,
		"overflow_dmg_bonus": THUNDER_OVERFLOW_DMG_BONUS,
		"stagger_sec": THUNDER_STAGGER_SEC,
		"radius_per_level": THUNDER_RADIUS_PER_LEVEL,
		"base_duration_sec": THUNDER_BASE_DURATION_SEC,
		"duration_per_level": THUNDER_DURATION_PER_LEVEL,
		"awakened_duration_sec": THUNDER_AWAKENED_DURATION_SEC,
		"awakened_dmg_mult": THUNDER_AWAKENED_DMG_MULT,
		"awakened_area_mult_override": THUNDER_AWAKENED_AREA_MULT,
		"awakened_radius_cap": THUNDER_AWAKENED_RADIUS_CAP,
		"awakened_cd_mode": "fixed_base",
		"awakened_cd_param": THUNDER_AWAKENED_BASE_CD_SEC,
		"awakened_post_cdr_min_cd": THUNDER_AWAKENED_POST_CDR_MIN_CD_SEC,
		"dash_cd_floor_sec": 1.80,
		"awakening_delta": "伤害 ×1.35 · 范围 ×1.38\n雷针 +1 · 持续延长过载爆",
	},
	"w08_star_oil_flask": {
		"chassis": "zone",
		"delivery_style": "parabolic_pool",
		"require_target_in_range": false,
		"empty_retry_sec": 0.14,
		"base_damage_mult": 1.06,
		"damage_mult_per_level": 0.26,
		"base_cooldown": 2.52,
		"cooldown_reduction_per_level": 0.16,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 360.0,
		"base_radius": 62.0,
		"knockback": 0.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_DURATION | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.55,
		"open_tags": ["delivery.zone", "element.flame"],
		"count_unit": "火瓶",
		"max_volley": FLASK_MAX_VOLLEY,
		"overflow_dmg_bonus": FLASK_OVERFLOW_DMG_BONUS,
		"stagger_sec": FLASK_STAGGER_SEC,
		"flight_sec": FLASK_FLIGHT_SEC,
		"radius_per_level": FLASK_RADIUS_PER_LEVEL,
		"base_duration_sec": FLASK_BASE_DURATION_SEC,
		"duration_per_level": FLASK_DURATION_PER_LEVEL,
		"awakened_duration_sec": FLASK_AWAKENED_DURATION_SEC,
		"awakening_delta": "伤害 ×1.26 · 范围 ×1.22\n火瓶 +1 · 溅池减速续燃",
	},
	"w09_hearth_pulse": {
		"chassis": "pulse",
		"delivery_style": "directional_fissure",
		"density_accel_per_enemy": HEARTH_PRESSURE_PER_ENEMY,
		"density_accel_cap": HEARTH_PRESSURE_BONUS_CAP,
		"base_damage_mult": 1.12,
		"damage_mult_per_level": 0.29,
		"base_cooldown": 1.85,
		"cooldown_reduction_per_level": 0.12,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 195.0,
		"base_radius": 155.0,
		"knockback": 135.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.95,
		"open_tags": ["delivery.pulse", "element.flame"],
		"count_unit": "",
		"awakening_delta": "伤害 ×1.26 · 每三拍港心耀斑\n范围 ×1.22 · 耀斑回复封顶护盾",
	},
	"w10_molten_mine": {
		"chassis": "deployable",
		"delivery_style": "proximity_mine",
		"base_damage_mult": 1.54,
		"damage_mult_per_level": 0.36,
		"base_cooldown": 2.08,
		"cooldown_reduction_per_level": 0.12,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 240.0,
		"base_radius": 68.0,
		"knockback": 95.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_DURATION | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.72,
		"open_tags": ["delivery.deployable", "element.flame"],
		"count_unit": "星雷",
		"max_volley": MINE_MAX_VOLLEY,
		"overflow_dmg_bonus": MINE_OVERFLOW_DMG_BONUS,
		"spread_rad_normal": 0.85,
		"base_duration_sec": MINE_BASE_DURATION_SEC,
		"awakening_delta": "伤害 ×1.26 · 火引链式引爆\n星雷 +1 · 引爆留灼热熔斑",
	},
	"w13_timesand_saw": {
		"chassis": "projectile",
		"delivery_style": "ring_ricochet",
		"view_binding": "timesand_saw",
		"prefer_los_aim": true,
		"base_damage_mult": 1.12,
		"damage_mult_per_level": 0.28,
		"base_cooldown": 1.85,
		"cooldown_reduction_per_level": 0.09,
		"base_projectiles": 1,
		"projectile_speed": 430.0,
		"base_pierce": 99,
		"base_range": 420.0,
		"base_radius": 22.0,
		"knockback": 32.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_DURATION | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": T_AREA,
		"proc_coeff": 0.60,
		"open_tags": ["delivery.projectile", "element.star"],
		"count_unit": "锯轮",
		"max_volley": SAW_MAX_VOLLEY,
		"overflow_dmg_bonus": SAW_OVERFLOW_DMG_BONUS,
		"max_active_normal": SAW_MAX_ACTIVE_NORMAL,
		"max_active_awakened": SAW_MAX_ACTIVE_AWAKENED,
		"spread_rad_normal": 0.45,
		"base_duration_sec": SAW_BASE_LIFETIME_SEC,
		"scale_normal": 1.0,
		"scale_awakened": 1.18,
		"infinite_pierce": true,
		"tint": [0.95, 0.96, 1.0, 0.98],
		"sfx_key": "wall_star_ricochet",
		"sfx_pitch_rand": 0.06,
		"sfx_volume_db": -4.5,
		"awakening_delta": "伤害 ×1.26 · 弹跳叠层扩径\n锯轮 +1 · 满五弹时砂回溯斩",
	},
	"w14_star_swords": {
		"chassis": "projectile",
		"delivery_style": "staggered_arch_salvo",
		"view_binding": "star_swords",
		"companion_visual": "back_arch_swords",
		"prefer_los_aim": true,
		"base_damage_mult": 1.06,
		"damage_mult_per_level": 0.27,
		"base_cooldown": 1.68,
		"cooldown_reduction_per_level": 0.10,
		"base_projectiles": 2,
		"projectile_speed": 640.0,
		"base_pierce": 2,
		"base_range": 560.0,
		"base_radius": 16.0,
		"knockback": 40.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": T_AREA,
		"proc_coeff": 0.52,
		"open_tags": ["delivery.projectile", "element.star"],
		"count_unit": "星剑",
		"max_volley": SWORD_MAX_VOLLEY,
		"overflow_dmg_bonus": SWORD_OVERFLOW_DMG_BONUS,
		"stagger_sec": SWORD_STAGGER_SEC,
		"base_duration_sec": SWORD_LIFETIME_SEC,
		"scale_normal": 1.0,
		"scale_awakened": 1.45,
		"tint": [0.92, 0.98, 1.0, 0.98],
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n星剑 +1 · 末柄十字裁决斩",
	},
	"w16_tidebreaker_halberd": {
		"chassis": "melee",
		"delivery_style": "alternating_sweep_thrust",
		"base_damage_mult": 1.20,
		"damage_mult_per_level": 0.33,
		"base_cooldown": 1.40,
		"cooldown_reduction_per_level": 0.08,
		"base_projectiles": 1,
		"projectile_speed": 0.0,
		"base_pierce": 99,
		"base_range": 175.0,
		"base_radius": 135.0,
		"knockback": 120.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AREA | T_COOLDOWN | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.95,
		"open_tags": ["delivery.melee", "element.tide"],
		"awakened_open_tags": ["mechanic.cuts_orbs"],
		"count_unit": "",
		"awakening_delta": "伤害 ×1.26 · 冷却 -16%\n横扫金浪切敌弹 · 重刺熔金爆",
	},
	"w17_tidal_harpoon": {
		"chassis": "ground_runner",
		"delivery_style": "anchor_harpoon",
		"base_damage_mult": 1.24,
		"damage_mult_per_level": 0.31,
		"base_cooldown": 1.88,
		"cooldown_reduction_per_level": 0.10,
		"base_projectiles": 1,
		"projectile_speed": 620.0,
		"base_pierce": 99,
		"base_range": 340.0,
		"base_radius": 48.0,
		"knockback": 45.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_AREA | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": T_DURATION,
		"proc_coeff": 0.75,
		"open_tags": ["delivery.projectile", "element.tide"],
		"count_unit": "鱼叉",
		"max_volley": HARPOON_MAX_VOLLEY,
		"overflow_dmg_bonus": HARPOON_OVERFLOW_DMG_BONUS,
		"spread_rad_normal": 0.42,
		"base_duration_sec": HARPOON_RIFT_DURATION_SEC,
		"awakening_delta": "伤害 ×1.26 · 锚线撕开裂流带\n鱼叉 +1 · 持续减速割伤",
	},
	"w18_beacon_drone": {
		"chassis": "beam",
		"delivery_style": "lantern_pierce_ray",
		"view_binding": "beacon_ray",
		"companion_visual": "mid_ring_lanterns",
		"prefer_los_aim": true,
		"pause_fire_during_overload_awakened": true,
		"base_damage_mult": 0.88,
		"damage_mult_per_level": 0.24,
		"base_cooldown": 1.02,
		"cooldown_reduction_per_level": 0.06,
		"base_projectiles": 2,
		"projectile_speed": 760.0,
		"base_pierce": 1,
		"base_range": 520.0,
		"base_radius": 16.0,
		"knockback": 20.0,
		"cuts_enemy_light_orbs": false,
		"scaling_tags": T_AMOUNT | T_COOLDOWN | T_PIERCE | T_CRIT,
		"awakened_scaling_tags": 0,
		"proc_coeff": 0.48,
		"open_tags": ["delivery.beam", "element.star", "mechanic.starlight_beacon"],
		"count_unit": "浮灯",
		"max_volley": BEACON_MAX_LANTERNS,
		"overflow_dmg_bonus": BEACON_OVERFLOW_DMG_BONUS,
		"base_duration_sec": BEACON_LIFETIME_SEC,
		"awakened_bonus_pierce": 1,
		"scale_normal": 1.0,
		"scale_awakened": 1.1,
		"tint": [0.86, 0.98, 1.0, 0.96],
		"sfx_key": "fire_bolt",
		"sfx_pitch_rand": 0.04,
		"sfx_volume_db": -5.5,
		"sfx_base_pitch": 1.22,
		"awakening_delta": "伤害 ×1.26 · 四灯强贯通\n超载期间切换黄金粗光柱齐射",
	},
}
