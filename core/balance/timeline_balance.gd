class_name TimelineBalance
extends RefCounted
## 全局时间线与刷怪节奏总表（单一真相源）：15 分钟倒计时、3 档难度倍率、波次刷新曲线、里程碑时刻表与时间血量缩放。
## 玩家与怪物各自锚定本文件定义的全局时间线 `progress = elapsed / RUN_BASE_DURATION_SEC`，严禁互读对方状态。

# === 1. 单局时长与里程碑时刻表 ===
const RUN_BASE_DURATION_SEC: float = 900.0 # 标准局倒计时 (15:00 -> 00:00)
const MINIBOSS_SPAWN_REMAINING_SEC: float = 450.0 # 剩余 07:30 (已战 7:30) 刷紫霜母蛤
const BOSS_SPAWN_REMAINING_SEC: float = 120.0 # 剩余 02:00 (已战 13:00) 刷域主·海市

# === 2. 三档难度全局倍率（微光 / 暗潮 / 永夜） ===
const DIFFICULTY_SCALES: Dictionary = {
	"glimmer": 1.0,
	"tide": 1.15,
	"eternal": 1.32,
}
const ETERNAL_META_HP_SCALE_PER_1K_CORES: float = 0.0 # 局外仅温和垫前期基础属性，永夜潮压锁回 1.0×
const ETERNAL_META_HP_SCALE_CAP: float = 1.0 # 永夜潮压倍率上限锁为 1.0×
const DIFFICULTY_RAMP_SEC: float = 90.0 # 开局前 90 秒难度倍率平滑渐入时长 (秒)

# === 3. 常规潮兽波次节奏与外围流水线刷怪（+64% 高密度潮海 · 严守 <140 PBD 红线） ===
const OPENING_CLUSTER_COUNT: int = 6 # 开场 0:00 外围预埋先遣小队总数
const FIRST_WAVE_DELAY_SEC: float = 0.5
const WAVE_INTERVAL_START_SEC: float = 2.75 # 开局波次间隔 (秒)
const WAVE_INTERVAL_END_SEC: float = 0.88 # 15:00 终局波次间隔 (秒)
const WAVE_PROGRESS_EXP: float = 0.78 # 波次频率凹函数提速指数
const WAVE_MIDNIGHT_INTERVAL_MULT: float = 0.78 # 午夜后基础波次间隔缩放
const CLUSTER_SIZE_START: float = 3.0 # 开局每簇小队人数
const CLUSTER_SIZE_END: float = 9.0 # 终局每簇小队人数
const CLUSTER_PROGRESS_EXP: float = 0.88
const CLUSTER_SIZE_MIN: int = 3
const CLUSTER_SIZE_MAX: int = 9
const ACTIVE_ENEMY_CAP_START: float = 24.0 # 开局近圈接战上限
const ACTIVE_ENEMY_CAP_END: float = 90.0 # 终局近圈接战上限（再乘难度系数）
const ACTIVE_ENEMY_CAP_HARD: int = 120 # 性能与 PBD <140 满血刚体绝对硬上限
const WAVE_SPAWN_MINION_RESERVE: int = 14 # 常规波次预留给分裂/召唤怪的空槽位
const MAX_ACTIVE_NORMAL_RANGED_CASTERS: int = 10 # 同屏普通远程施法怪上限（防弹幕糊屏）
const NORMAL_HYDRA_PROB: float = 0.54 # 普通潮兽中噬光水螅占比（其余为磷爆潮蛾）
const SPAWN_VIEWPORT_HALF_W: float = 640.0 # 逻辑视口半宽 (px)
const SPAWN_VIEWPORT_HALF_H: float = 360.0 # 逻辑视口半高 (px)
const SPAWN_OUTER_MARGIN_MIN_PX: float = 78.0 # 刷怪点距屏幕可视边缘最小外扩距离 (px)
const SPAWN_OUTER_MARGIN_MAX_PX: float = 164.0 # 刷怪点距屏幕可视边缘最大外扩距离 (px)
const SPAWN_ENGAGE_RADIUS_PX: float = 360.0 # 兼容标量半径
const SPAWN_ENGAGE_RADIUS_X_PX: float = 440.0 # 16:9 椭圆近战接敌圈横半轴 (px)
const SPAWN_ENGAGE_RADIUS_Y_PX: float = 275.0 # 16:9 椭圆近战接敌圈纵半轴 (px)
const SPAWN_PIPELINE_MAX_BUFFER: int = 22 # 外围在途接近梯队额外容量上限

# === 4. 三幕怪血曲线（0~5m 稳升防死锁 -> 5~7m 割草爽窗 -> 7m+ 二阶陡升倒逼联动） ===
const ACT1_END_PROGRESS: float = 0.333 # 5:00 首觉节点
const ACT2_END_PROGRESS: float = 0.467 # 7:00 二阶加压拐点
const SHIELD_HEAVY_ROSTER_START_PROGRESS: float = 0.42 # 6:18 起正面盾卫与石肤重甲怪批量入潮
const NORMAL_HP_ACT1_ADD: float = 2.6
const NORMAL_HP_ACT2_ADD: float = 1.3
const NORMAL_HP_ACT3_ADD: float = 36.6
const NORMAL_HP_ACT3_EXP: float = 1.34
const ELITE_HP_ACT1_ADD: float = 1.08
const ELITE_HP_ACT2_ADD: float = 0.58
const ELITE_HP_ACT3_ADD: float = 17.8
const ELITE_HP_ACT3_EXP: float = 1.34
# 兼容线性/二次拟合近似常数
const NORMAL_HP_LINEAR: float = 8.4
const NORMAL_HP_QUAD: float = 32.1
const ELITE_BOSS_HP_LINEAR: float = 3.6
const ELITE_BOSS_HP_QUAD: float = 15.8

# === 5. 两段式精英时刻表（5m 前 66s 保 4 锁匣冲首觉，5m 后 112s 锁终局 2~3 把觉醒） ===
const ELITE_FIRST_SPAWN_SEC: float = 68.0 # 首次精英降临 (1:08)
const ELITE_INTERVAL_SEC: float = 66.0 # 前 5 分钟精英间隔 (秒，稳出 4 枚锁匣)
const ELITE_LATE_SWITCH_SEC: float = 300.0 # 5:00 后切换中后期精英间隔
const ELITE_INTERVAL_LATE_SEC: float = 112.0 # 5:00 后精英间隔 (秒，防 4~5 把全满通胀)
const ELITE_INTERVAL_MIDNIGHT_SEC: float = 66.0 # 午夜首轮精英基础间隔 (秒)
const ELITE_RETRY_WHEN_CAPPED_SEC: float = 12.0 # 同屏精英达上限时的软重试间隔 (秒)
const MAX_ACTIVE_ELITES_NORMAL: int = 1
const MAX_ACTIVE_ELITES_MIDNIGHT: int = 2
const RAT_FIRST_SPAWN_SEC: float = 110.0 # 首次窃星潮鼠降临
const RAT_INTERVAL_SEC: float = 115.0
const FIELD_EVENT_FIRST_SEC: float = 36.0 # 首次野外奇遇（星火台 / 星萤洄游）
const FIELD_EVENT_INTERVAL_SEC: float = 52.0
const FIELD_EVENT_LAMP_PROB: float = 0.56 # 奇遇为熄灭星火台的概率
const ECHO_RIFT_SPAWN_REMAINING_SECS: Array[float] = [690.0, 330.0] # 剩余 11:30 与 05:30 降临星忆裂隙阵
const ECHO_RIFT_HOLD_SEC: float = 1.5 # 踏入星忆裂隙阵引导时长 (秒)
const TRIAL_THUNDER_DURATION_SEC: float = 16.0 # 《落雷断崖》限时追猎时长 (秒)
const TRIAL_MIRROR_DURATION_SEC: float = 12.0 # 《凝时镜室》限时禁武弹幕坚守时长 (秒)
const TRIAL_MIRROR_MAX_POISE: int = 3 # 《凝时镜室》试炼定力格数（不扣真实生命）
const TRIAL_MIRROR_PILLAR_HP: int = 8 # 每根寒珀冰柱可挡弹次数
const TRIAL_RETURN_INVULN_SEC: float = 1.5 # 试炼归返主战场无敌帧 (秒)
const TRIAL_RETURN_PUSH_RADIUS_PX: float = 156.0 # 试炼归返震退周身潮兽半径 (px)
const BEACON_FIRST_MIDNIGHT_SEC: float = 180.0 # 跨午夜后必须撑满 3 分钟才首次降临归港信标 (秒)
const BEACON_INTERVAL_SEC: float = 180.0 # 错过信标窗口后，再次等待的周期时长 (3 分钟)
const BEACON_ACTIVE_WINDOW_SEC: float = 30.0 # 归港信标开启的阵纹消退倒计时窗口期（圈内施法暂停计时）
const BEACON_HOLD_CAST_SEC: float = 10.0 # 归港信标圈内引导施法时长 (秒)

# === 6. 15:00 后每 3 分钟阶梯式潮压与正比星核收益曲线 ===
const MIDNIGHT_CYCLE_SEC: float = 180.0 # 每重午夜暗潮阶梯时长 (3 分钟)
const MIDNIGHT_INTRA_CYCLE_BLEND: float = 0.65 # 轮内平滑递进权重（配合每轮整数阶梯跃升）
const MIDNIGHT_CYCLE_HP_STEP: float = 1.60 # 每轮怪物血量阶梯乘数
const MIDNIGHT_CYCLE_DMG_STEP: float = 1.56 # 每轮怪物全来源伤害阶梯乘数
const MIDNIGHT_CYCLE_SPEED_ADD: float = 0.085 # 每轮怪物移速倍率阶梯增量
const MIDNIGHT_SPEED_MULT_CAP: float = 1.90 # 午夜怪物移速总倍率上限
const MIDNIGHT_CYCLE_SPAWN_RATE_ADD: float = 0.13 # 每轮刷怪速率阶梯增量
const MIDNIGHT_SPAWN_RATE_MULT_CAP: float = 1.75 # 午夜刷怪速率增量封顶
const MIDNIGHT_CYCLE_ELITE_INTERVAL_DROP: float = 9.0 # 每轮精英刷新间隔缩短秒数
const MIDNIGHT_ELITE_INTERVAL_MIN_SEC: float = 26.0 # 午夜精英最短刷新间隔下限
const MIDNIGHT_MAX_ACTIVE_ELITES_CAP: int = 5 # 午夜高轮次同屏精英上限
const MIDNIGHT_CYCLE_HEAL_DECAY: float = 0.75 # 每轮蚀夜医疗效率衰减乘数
const MIDNIGHT_HEAL_MULT_FLOOR: float = 0.20 # 蚀夜医疗衰减保底下限
const MIDNIGHT_CYCLE_XP_DECAY: float = 0.76 # 每轮午夜星屑经验析晶衰减乘数
const MIDNIGHT_XP_MULT_FLOOR: float = 0.22 # 午夜经验衰减保底下限
const MIDNIGHT_CYCLE_REWARD_BASE: float = 1.35 # 第 1 轮（15:00~18:00）星核收益倍率 (1.35x)
# 每多撑一轮星核收益阶梯乘数 (1.35 -> 1.84 -> 2.50 -> 3.40 -> 4.62...)
const MIDNIGHT_CYCLE_REWARD_STEP: float = 1.36


static func compute_normal_hp_scale(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	var act1: float = minf(p, ACT1_END_PROGRESS) / maxf(ACT1_END_PROGRESS, 0.001)
	var act2: float = maxf(
		0.0, minf(p, ACT2_END_PROGRESS) - ACT1_END_PROGRESS
	) / maxf(ACT2_END_PROGRESS - ACT1_END_PROGRESS, 0.001)
	var act3: float = maxf(0.0, p - ACT2_END_PROGRESS) / maxf(1.0 - ACT2_END_PROGRESS, 0.001)
	return 1.0 + act1 * NORMAL_HP_ACT1_ADD + act2 * NORMAL_HP_ACT2_ADD + pow(
		act3, NORMAL_HP_ACT3_EXP
	) * NORMAL_HP_ACT3_ADD


static func compute_elite_hp_scale(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	var act1: float = minf(p, ACT1_END_PROGRESS) / maxf(ACT1_END_PROGRESS, 0.001)
	var act2: float = maxf(
		0.0, minf(p, ACT2_END_PROGRESS) - ACT1_END_PROGRESS
	) / maxf(ACT2_END_PROGRESS - ACT1_END_PROGRESS, 0.001)
	var act3: float = maxf(0.0, p - ACT2_END_PROGRESS) / maxf(1.0 - ACT2_END_PROGRESS, 0.001)
	return 1.0 + act1 * ELITE_HP_ACT1_ADD + act2 * ELITE_HP_ACT2_ADD + pow(
		act3, ELITE_HP_ACT3_EXP
	) * ELITE_HP_ACT3_ADD
