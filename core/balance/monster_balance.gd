class_name MonsterBalance
extends RefCounted
## 怪物数值总表（单一真相源）：7 种敌人的底血/移速/接触伤/击退抗性/掉落/施法/磷爆、午夜狂暴、Boss 三阶段锁血与弹幕。
## 严格遵守与玩家成长解耦原则：所有怪物数值仅由自身底表与全局时间线驱动，绝不读取玩家等级或攻击力。

# === 1. 通用战斗、午夜阶梯潮压与小队群聚 (Boids) 参数 ===
const PRE_MIDNIGHT_END_DMG_BONUS: float = 0.30 # 0:00->15:00 随时间线渐增的基础伤加成 (+30%)
const MIDNIGHT_ENRAGED_HP_MULT: float = 1.68 # 00:00 午夜狂暴起跳血量倍率
const MIDNIGHT_ENRAGED_SPEED_MULT: float = 1.30 # 00:00 午夜狂暴起跳移速倍率
const MIDNIGHT_ENRAGED_DMG_MULT: float = 1.90 # 00:00 午夜狂暴起跳全来源伤害倍率
const MIDNIGHT_ENRAGED_CAST_CD_MULT: float = 0.72 # 00:00 午夜狂暴施法冷却缩放
const MIDNIGHT_CYCLE_KB_RESIST_ADD: float = 0.14 # 午夜每轮新增普通怪击退抗性（防无限推怪锁死）
const MIDNIGHT_NORMAL_KB_RESIST_CAP: float = 0.76 # 普通怪午夜击退抗性封顶上限
const PHOTOTAXIS_LIGHT_SPEED_MULT: float = 1.25 # [趋光] 踏入暖光域移速加速 (+25%)
const CONTACT_DAMAGE_COOLDOWN_SEC: float = 0.55 # 怪物近身接触伤害间隔 (秒)
const PLAYER_ENERGY_SAP_GLOBAL_ICD_SEC: float = 1.80 # 玩家受敌方吸能（油蟑/寄生体）全局保护间隔 (秒，防虫潮锁死聚星环)
const PLAYER_ENERGY_SAP_AMOUNT: float = 0.25 # 单次吸取聚星环能量格数
const CONTACT_PASSIVE_KNOCKBACK: float = 42.0 # 被动贴身接触微推力（禁大推力推走玩家，重击退只由显式招式触发）
const MIN_BODY_SEPARATION_PAD_PX: float = 14.0 # 全怪物最小防重叠站位间距（禁走到 dist=0 吞没主角）
const BOSS_MIN_STANDOFF_PX: float = 128.0 # 镇域首领全局最小交战保持距离 (px)
const FRONT_BLOCK_DOT_THRESHOLD: float = 0.25 # [铁壁] 正面塔盾格挡点积阈值 (约 150 度扇面)
const RANGED_STOP_DISTANCE_PX: float = 210.0 # 非 Boss 远程怪停步施法距离 (px)
const TREASURE_RAT_FLEE_SEC: float = 15.0 # 窃星潮鼠遁地逃跑倒计时 (秒)
const PHOSPHOR_CHAIN_PLAYER_DMG_MULT: float = 0.55 # 磷爆潮蛾自爆对玩家伤害系数
const BOIDS_NEIGHBOR_RADIUS_PX: float = 56.0 # 小队 Boids 邻域感知半径 (px)
const BOIDS_SEPARATION_RADIUS_PX: float = 32.0 # 体积防挤分离半径 (px)
const BOIDS_SEPARATION_WEIGHT: float = 0.72 # Boids 分离权重
const BOIDS_ALIGNMENT_WEIGHT: float = 0.24 # Boids 同小队速度对齐权重
const BOIDS_COHESION_WEIGHT: float = 0.30 # Boids 向小队阵型锚点凝聚权重
const SQUAD_SLOT_FADE_NEAR_PLAYER_PX: float = 165.0 # 逼近玩家内圈后从阵型平滑收束为围杀的距离 (px)

# === 2. 精英/远程施法与法阵参数 ===
const ELITE_ORB_COUNT: int = 3
const ELITE_ORB_SPREAD_RAD: float = 0.32
const ELITE_ORB_SPEED: float = 210.0
const SIGIL_RADIUS_PX: float = 68.0
const SIGIL_DMG_MULT: float = 1.25
const SIGIL_TELEGRAPH_SEC: float = 1.15
const ENEMY_ORB_LIFETIME_SEC: float = 4.2

# === 2b. #13 锈甲潮卫（近战重装塔盾精英）专属搏杀参数 ===
const RUST_GUARD_TURN_INERTIA_SEC: float = 0.42 # 常态转身惯性延迟（给绕背切角留窗口）
const RUST_GUARD_BLOCK_RAGE_STACKS: int = 3 # 正面格挡攒满怒意层数触发提前盾撞
const RUST_GUARD_BLOCK_RAGE_ICD_SEC: float = 0.18 # 单次格挡怒意计层节流
const RUST_GUARD_CHARGE_MIN_DIST_PX: float = 110.0 # 盾撞触发最小距离 (px)
const RUST_GUARD_CHARGE_MAX_DIST_PX: float = 350.0 # 盾撞触发最大距离 (px)
const RUST_GUARD_CHARGE_CD_SEC: float = 4.6 # 盾撞常规冷却 (秒)
const RUST_GUARD_CHARGE_RAGE_CD_SEC: float = 0.55 # 格挡满怒压低的盾撞冷却 (秒)
const RUST_GUARD_CHARGE_WINDUP_SEC: float = 0.62 # 沉腰举盾蓄力前摇 (秒)
const RUST_GUARD_CHARGE_TRACK_SEC: float = 0.20 # 前摇初段微调瞄准时间，此后锁死冲锋方向
const RUST_GUARD_CHARGE_RUSH_SEC: float = 0.66 # 霸体盾撞冲刺持续时间 (秒)
const RUST_GUARD_CHARGE_SPEED_START: float = 460.0 # 盾撞起速 (px/s, ~3.2x 玩家基速)
const RUST_GUARD_CHARGE_SPEED_END: float = 310.0 # 盾撞末速 (px/s)
const RUST_GUARD_CHARGE_LANE_LEN_PX: float = 295.0 # 地面红危冲道预警长度 (px)
const RUST_GUARD_CHARGE_LANE_WIDTH_PX: float = 58.0 # 地面红危冲道预警宽度 (px)
const RUST_GUARD_CHARGE_HIT_RADIUS_PX: float = 54.0 # 冲锋盾面撞击判定半径 (px)
const RUST_GUARD_CHARGE_DMG_MULT: float = 1.35 # 盾撞伤害倍率
const RUST_GUARD_CHARGE_KNOCKBACK: float = 240.0 # 盾撞击飞力度
const RUST_GUARD_CHARGE_RECOVER_SEC: float = 1.05 # 冲过头惯性刹车不转身露背窗口 (秒)
const RUST_GUARD_WINDUP_INTERRUPT_HP_RATIO: float = 0.06 # 蓄力期间吃背刺伤害打断阈值
const RUST_GUARD_ENGAGE_STOP_PX: float = 72.0 # 近战立盾保持距离 (3/4 地面椭圆空间，横 72px / 纵 44.6px，深入扇区内部且不贴身推人)
const RUST_GUARD_INITIAL_SLAM_CD_SEC: float = 0.35 # 出场后贴身首记重盾震击准备时间 (秒)
# 重盾震击触发距离 (3/4 椭圆空间，横 86 / 纵 53，留足 42px/26px 扇区余量绝不挥空!)
const RUST_GUARD_SLAM_RANGE_PX: float = 86.0
const RUST_GUARD_SLAM_RADIUS_PX: float = 128.0 # 重盾震击扇形半径 (px, 横 128 / 纵 79.4)
const RUST_GUARD_SLAM_POINT_BLANK_PX: float = 56.0 # 贴身脚底防无脑卡背兜底半径 (px)
const RUST_GUARD_SLAM_HALF_ANGLE_COS: float = -0.09 # 约 190 度前方重盾扇面 (cos(95 deg))
const RUST_GUARD_SLAM_CD_SEC: float = 2.6 # 重盾震击常规冷却 (秒)
const RUST_GUARD_SLAM_WINDUP_SEC: float = 0.50 # 重盾蓄震前摇 (秒)
const RUST_GUARD_SLAM_IMPACT_SEC: float = 0.38 # 重盾轰击+收盾动画时长 (秒)
const RUST_GUARD_SLAM_DMG_MULT: float = 1.20 # 重盾震击伤害倍率
const RUST_GUARD_SLAM_KNOCKBACK: float = 210.0 # 重盾震击击退力度
const RUST_GUARD_PRESSURE_WAIT_SEC: float = 0.55 # 近身喘息后立刻进入盾威蓄力的等待时间 (秒，消灭冷期发呆!)
const RUST_GUARD_PRESSURE_RANGE_PX: float = 118.0 # 触发近身蓄力重盾推击距离 (3/4 椭圆空间)
const RUST_GUARD_PRESSURE_DUR_SEC: float = 1.75 # 蓄力重盾推击时长 (1.5~2.0s 强预警，逼迫玩家走位!)
const RUST_GUARD_PRESSURE_TRACK_SEC: float = 0.58 # 蓄力初段微调朝向，后 1.17s 锁向给横向躲避与绕背窗
const RUST_GUARD_PRESSURE_CHASE_DIST_PX: float = 185.0 # 蓄力中途玩家跑远超此距离则直接转霸体盾撞追杀
const RUST_GUARD_PRESSURE_MIN_CHASE_SEC: float = 0.72 # 蓄力至少蓄足此时长后才允许转盾撞追杀
const RUST_GUARD_SHOVE_LEN_PX: float = 168.0 # 满蓄重盾前推预警道/判定长度 (px)
const RUST_GUARD_SHOVE_WIDTH_PX: float = 96.0 # 满蓄重盾前推宽幅预警道宽度 (px)
const RUST_GUARD_SHOVE_HALF_WIDTH_PX: float = 52.0 # 满蓄重盾前推横向半宽判定 (px)
const RUST_GUARD_SHOVE_DUR_SEC: float = 0.44 # 重盾猛推突进 + 收盾时长 (秒)
const RUST_GUARD_SHOVE_LUNGE_SPEED: float = 285.0 # 重盾前推自身短距前压速度 (px/s)
const RUST_GUARD_SHOVE_DMG_MULT: float = 1.90 # 满蓄重盾推击高额伤害倍率 (~48 基伤)
const RUST_GUARD_SHOVE_KNOCKBACK: float = 600.0 # 满蓄重盾推击超远击飞力度 (~240px / 7.5 格!)
const RUST_GUARD_SHOVE_RECOVER_SEC: float = 0.60 # 推击完收盾喘息露背窗 (秒)
const RUST_GUARD_BREAK_DUR_SEC: float = 2.20 # 破盾失衡持续时长 (秒)
const RUST_GUARD_BREAK_VULN_BONUS: float = 0.25 # 破盾失衡期间额外易伤 (+25%)

# === 3. 域主·海市三阶段锁血与弹幕表 ===
const BOSS_PHASE2_HP_RATIO: float = 0.60 # P2 锁血阈值 (60%)
const BOSS_PHASE3_HP_RATIO: float = 0.30 # P3 锁血阈值 (30%)
const BOSS_PHASE_LOCK_INVULN_SEC: float = 0.75 # 阶段切换无敌锁血时长 (秒)
const BOSS_P1_CAST_CD_SEC: float = 2.6
const BOSS_P1_ORB_COUNT: int = 5
const BOSS_P1_ORB_SPEED: float = 225.0
const BOSS_P2_CAST_CD_SEC: float = 2.2
const BOSS_P2_SIGIL_COUNT: int = 3
const BOSS_P2_SIGIL_RADIUS_PX: float = 72.0
const BOSS_P2_SIGIL_DMG_MULT: float = 1.30
const BOSS_P2_ORB_COUNT: int = 4
const BOSS_P2_ORB_SPEED: float = 240.0
const BOSS_P3_CAST_CD_SEC: float = 1.65
const BOSS_P3_ORB_COUNT: int = 8
const BOSS_P3_ORB_SPEED: float = 245.0
const BOSS_P3_ORB_DMG_MULT: float = 1.10
const BOSS_P3_SIGIL_RADIUS_PX: float = 76.0
const BOSS_P3_SIGIL_DMG_MULT: float = 1.35

# === 4. 全量怪物底表（同步覆盖 entities/enemies/data/*.tres 数值字段） ===
const ENEMIES: Dictionary = {
	"hydra_polyp": {
		"max_hp": 38.0,
		"move_speed": 68.0,
		"contact_damage": 8.0,
		"knockback_resist": 0.0,
		"xp_drops": 2,
		"star_core_drops": 1,
	},
	"phosphor_moth": {
		"max_hp": 32.0,
		"move_speed": 86.0,
		"contact_damage": 10.0,
		"knockback_resist": 0.0,
		"xp_drops": 2,
		"star_core_drops": 1,
		"explosion_radius": 96.0,
		"explosion_damage": 24.0,
	},
	"bell_ringer": {
		"max_hp": 900.0,
		"move_speed": 58.0,
		"contact_damage": 22.0,
		"knockback_resist": 0.78,
		"xp_drops": 18,
		"star_core_drops": 6,
		"cast_interval": 3.4,
	},
	"rust_guard": {
		"max_hp": 1100.0,
		"move_speed": 74.0,
		"contact_damage": 25.0,
		"knockback_resist": 0.86,
		"preferred_stop_distance": 72.0,
		"xp_drops": 18,
		"star_core_drops": 7,
	},
	"pearl_clam": {
		"max_hp": 6000.0,
		"move_speed": 46.0,
		"contact_damage": 28.0,
		"knockback_resist": 0.92,
		"xp_drops": 32,
		"star_core_drops": 18,
		"cast_interval": 2.6,
	},
	"haishi_boss": {
		"max_hp": 12500.0,
		"move_speed": 52.0,
		"contact_damage": 22.0,
		"knockback_resist": 0.98,
		"xp_drops": 30,
		"star_core_drops": 24,
		"cast_interval": 2.6,
	},
	"star_rat": {
		"max_hp": 120.0,
		"move_speed": 96.0,
		"contact_damage": 0.0,
		"knockback_resist": 0.20,
		"xp_drops": 10,
		"star_core_drops": 8,
	},
	# === Region 1: Wisteria Shallows (12 unwired + mini_conch · normal mobs normalized to 2 XP) ===
	"hermit_crab": {
		"max_hp": 58.0, "move_speed": 54.0, "contact_damage": 10.0, "knockback_resist": 0.30,
		"xp_drops": 2, "star_core_drops": 1, "is_heavy_shield_roster": true
	},
	"wisteria_vineworm": {
		"max_hp": 44.0, "move_speed": 64.0, "contact_damage": 9.0, "knockback_resist": 0.10,
		"xp_drops": 2, "star_core_drops": 1
	},
	"shadow_mudskipper": {
		"max_hp": 42.0, "move_speed": 72.0, "contact_damage": 10.0, "knockback_resist": 0.05,
		"xp_drops": 2, "star_core_drops": 1
	},
	"shard_jelly": {
		"max_hp": 40.0, "move_speed": 56.0, "contact_damage": 9.0, "knockback_resist": 0.10,
		"xp_drops": 2, "star_core_drops": 1, "cast_interval": 4.0
	},
	"oil_roach": {
		"max_hp": 34.0, "move_speed": 86.0, "contact_damage": 8.0, "knockback_resist": 0.0, "xp_drops": 2,
		"star_core_drops": 1
	},
	"twin_conch": {
		"max_hp": 52.0, "move_speed": 60.0, "contact_damage": 9.0, "knockback_resist": 0.15,
		"xp_drops": 2, "star_core_drops": 1
	},
	"mini_conch": {
		"max_hp": 14.0, "move_speed": 84.0, "contact_damage": 6.0, "knockback_resist": 0.0, "xp_drops": 0,
		"star_core_drops": 0
	},
	"frost_bat": {
		"max_hp": 26.0, "move_speed": 86.0, "contact_damage": 9.0, "knockback_resist": 0.0, "xp_drops": 2,
		"star_core_drops": 1
	},
	"stone_turtle": {
		"max_hp": 118.0, "move_speed": 42.0, "contact_damage": 12.0, "knockback_resist": 0.65,
		"xp_drops": 2, "star_core_drops": 1, "is_heavy_shield_roster": true
	},
	"maelstrom_wisp": {
		"max_hp": 860.0, "move_speed": 68.0, "contact_damage": 20.0, "knockback_resist": 0.72,
		"xp_drops": 18, "star_core_drops": 6, "cast_interval": 4.6
	},
	"wisteria_weaver": {
		"max_hp": 960.0, "move_speed": 64.0, "contact_damage": 22.0, "knockback_resist": 0.76,
		"xp_drops": 18, "star_core_drops": 6, "cast_interval": 6.4
	},
	"pyro_moth_matron": {
		"max_hp": 820.0, "move_speed": 76.0, "contact_damage": 22.0, "knockback_resist": 0.70,
		"xp_drops": 18, "star_core_drops": 6, "cast_interval": 4.5
	},
	"tide_eye_scout": {
		"max_hp": 780.0, "move_speed": 62.0, "contact_damage": 24.0, "knockback_resist": 0.72,
		"xp_drops": 18, "star_core_drops": 6, "cast_interval": 4.2
	},
	# === Region 2: Wreckmist Bay (17 enemies · R2 ~1.24x base stats, normal XP unified to 2) ===
	"drown_jelly": {
		"max_hp": 54.0, "move_speed": 56.0, "contact_damage": 12.0, "knockback_resist": 0.08,
		"xp_drops": 2, "star_core_drops": 1
	},
	"ink_raven": {
		"max_hp": 46.0, "move_speed": 85.0, "contact_damage": 11.0, "knockback_resist": 0.05,
		"xp_drops": 2, "star_core_drops": 1, "cast_interval": 3.8
	},
	"anchor_drowned": {
		"max_hp": 76.0, "move_speed": 52.0, "contact_damage": 13.0, "knockback_resist": 0.35,
		"xp_drops": 2, "star_core_drops": 1, "is_heavy_shield_roster": true
	},
	"shipworm_swarm": {
		"max_hp": 28.0, "move_speed": 84.0, "contact_damage": 8.0, "knockback_resist": 0.0, "xp_drops": 2,
		"star_core_drops": 1
	},
	"oil_dolphin": {
		"max_hp": 62.0, "move_speed": 78.0, "contact_damage": 12.0, "knockback_resist": 0.12,
		"xp_drops": 2, "star_core_drops": 1, "explosion_radius": 96.0, "explosion_damage": 26.0
	},
	"mast_puppet": {
		"max_hp": 68.0, "move_speed": 64.0, "contact_damage": 12.0, "knockback_resist": 0.25,
		"xp_drops": 2, "star_core_drops": 1
	},
	"foghorn_conch": {
		"max_hp": 58.0, "move_speed": 58.0, "contact_damage": 10.0, "knockback_resist": 0.20,
		"xp_drops": 2, "star_core_drops": 1
	},
	"current_eel": {
		"max_hp": 52.0, "move_speed": 84.0, "contact_damage": 12.0, "knockback_resist": 0.08,
		"xp_drops": 2, "star_core_drops": 1
	},
	"greed_barnacle": {
		"max_hp": 84.0, "move_speed": 54.0, "contact_damage": 13.0, "knockback_resist": 0.45,
		"xp_drops": 2, "star_core_drops": 2, "is_heavy_shield_roster": true
	},
	"oar_wraith": {
		"max_hp": 56.0, "move_speed": 64.0, "contact_damage": 12.0, "knockback_resist": 0.15,
		"xp_drops": 2, "star_core_drops": 1, "cast_interval": 3.5
	},
	"ferryman_ghost": {
		"max_hp": 1150.0, "move_speed": 64.0, "contact_damage": 24.0, "knockback_resist": 0.78,
		"xp_drops": 20, "star_core_drops": 8, "cast_interval": 4.8
	},
	"cannon_crab": {
		"max_hp": 1320.0, "move_speed": 56.0, "contact_damage": 26.0, "knockback_resist": 0.84,
		"xp_drops": 20, "star_core_drops": 8, "cast_interval": 4.6
	},
	"winch_guard": {
		"max_hp": 1280.0, "move_speed": 66.0, "contact_damage": 25.0, "knockback_resist": 0.85,
		"xp_drops": 20, "star_core_drops": 8, "cast_interval": 5.0
	},
	"lantern_wisp_spirit": {
		"max_hp": 1080.0, "move_speed": 68.0, "contact_damage": 24.0, "knockback_resist": 0.74,
		"xp_drops": 20, "star_core_drops": 8, "cast_interval": 4.4
	},
	"oil_devourer": {
		"max_hp": 1400.0, "move_speed": 54.0, "contact_damage": 26.0, "knockback_resist": 0.86,
		"xp_drops": 20, "star_core_drops": 9, "cast_interval": 4.8
	},
	"siren_bone": {
		"max_hp": 7400.0, "move_speed": 54.0, "contact_damage": 30.0, "knockback_resist": 0.92,
		"xp_drops": 38, "star_core_drops": 22, "cast_interval": 2.5
	},
	"greed_galleon": {
		"max_hp": 15200.0, "move_speed": 50.0, "contact_damage": 28.0, "knockback_resist": 0.98,
		"xp_drops": 42, "star_core_drops": 30, "cast_interval": 2.6
	},
	# === Region 3: The Sol-Crater (17 enemies · R3 ~1.48x base stats, normal XP unified to 2) & Final
	# Boss #54 ===
	"chrono_beetle": {
		"max_hp": 72.0, "move_speed": 76.0, "contact_damage": 14.0, "knockback_resist": 0.25,
		"xp_drops": 2, "star_core_drops": 1
	},
	"etch_ant": {
		"max_hp": 42.0, "move_speed": 86.0, "contact_damage": 11.0, "knockback_resist": 0.0,
		"xp_drops": 2, "star_core_drops": 1
	},
	"rewind_raven": {
		"max_hp": 60.0, "move_speed": 85.0, "contact_damage": 14.0, "knockback_resist": 0.10,
		"xp_drops": 2, "star_core_drops": 1, "cast_interval": 3.4
	},
	"mirror_sprite": {
		"max_hp": 64.0, "move_speed": 68.0, "contact_damage": 13.0, "knockback_resist": 0.18,
		"xp_drops": 2, "star_core_drops": 1, "is_heavy_shield_roster": true
	},
	"ember_hound": {
		"max_hp": 66.0, "move_speed": 86.0, "contact_damage": 15.0, "knockback_resist": 0.12,
		"xp_drops": 2, "star_core_drops": 1
	},
	"chain_wyrm": {
		"max_hp": 78.0, "move_speed": 74.0, "contact_damage": 14.0, "knockback_resist": 0.22,
		"xp_drops": 2, "star_core_drops": 1
	},
	"faceless_thrall": {
		"max_hp": 74.0, "move_speed": 68.0, "contact_damage": 14.0, "knockback_resist": 0.20,
		"xp_drops": 2, "star_core_drops": 1
	},
	"star_parasite": {
		"max_hp": 54.0, "move_speed": 85.0, "contact_damage": 13.0, "knockback_resist": 0.05,
		"xp_drops": 2, "star_core_drops": 2
	},
	"obsidian_roller": {
		"max_hp": 148.0, "move_speed": 78.0, "contact_damage": 16.0, "knockback_resist": 0.80,
		"xp_drops": 2, "star_core_drops": 2, "is_heavy_shield_roster": true
	},
	"hollow_sentinel": {
		"max_hp": 86.0, "move_speed": 56.0, "contact_damage": 15.0, "knockback_resist": 0.35,
		"xp_drops": 2, "star_core_drops": 1, "cast_interval": 3.8
	},
	"shadow_tailor": {
		"max_hp": 1450.0, "move_speed": 72.0, "contact_damage": 28.0, "knockback_resist": 0.80,
		"xp_drops": 22, "star_core_drops": 10, "cast_interval": 5.4
	},
	"prism_warden": {
		"max_hp": 1580.0, "move_speed": 58.0, "contact_damage": 28.0, "knockback_resist": 0.86,
		"xp_drops": 22, "star_core_drops": 10, "cast_interval": 5.2
	},
	"chained_cerberus": {
		"max_hp": 1620.0, "move_speed": 82.0, "contact_damage": 30.0, "knockback_resist": 0.85,
		"xp_drops": 22, "star_core_drops": 10, "cast_interval": 3.8
	},
	"hourglass_mage": {
		"max_hp": 1350.0, "move_speed": 64.0, "contact_damage": 26.0, "knockback_resist": 0.78,
		"xp_drops": 22, "star_core_drops": 11, "cast_interval": 6.2
	},
	"chain_colossus": {
		"max_hp": 1850.0, "move_speed": 52.0, "contact_damage": 32.0, "knockback_resist": 0.90,
		"xp_drops": 22, "star_core_drops": 11, "cast_interval": 5.0
	},
	"thirteenth_ringer": {
		"max_hp": 8800.0, "move_speed": 52.0, "contact_damage": 34.0, "knockback_resist": 0.94,
		"xp_drops": 44, "star_core_drops": 26, "cast_interval": 3.1
	},
	"dying_sun_jailer": {
		"max_hp": 17800.0, "move_speed": 62.0, "contact_damage": 34.0, "knockback_resist": 0.98,
		"xp_drops": 50, "star_core_drops": 36, "cast_interval": 2.4
	},
	"noctos_leviathan": {
		"max_hp": 13500.0, "move_speed": 46.0, "contact_damage": 36.0, "knockback_resist": 1.00,
		"xp_drops": 60, "star_core_drops": 48, "cast_interval": 2.4, "fixed_ttk_hp": true
	},
}
