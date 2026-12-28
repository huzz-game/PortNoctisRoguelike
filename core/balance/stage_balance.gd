class_name StageBalance
extends RefCounted
## 战斗场地空间体量、流场寻路、区域落点避墙、可破坏高墙与 3 座固定 CD 战术机关单一真相源数值表。
## 集中维护场地与机关常数，避免在业务脚本中散落硬编码。

# === 1. 场地网格、景深外框与通行净宽红线 (Overhaul V2.1: 3200x2176 = 100x68 瓦片) ===
const TILE_SIZE_PX: int = 32
const MAP_COLS: int = 100
const MAP_ROWS: int = 68
const CAMERA_BOUNDS_W: float = 3200.0 # 100 * 32
const CAMERA_BOUNDS_H: float = 2176.0 # 68 * 32
const BORDER_DEPTH_TILES: int = 5 # 四边保留 5 格 (160px) 自然景深缓冲
const BORDER_DEPTH_PX: float = 160.0
const WALKABLE_EQUIV_W: float = 2880.0
const WALKABLE_EQUIV_H: float = 1856.0
const MIN_CORRIDOR_CLEARANCE_PX: float = 192.0 # 任意两碰撞体及固定机关周边最小通行净宽 (6 格)
const OBSTACLE_SHORE_MARGIN_PX: float = 96.0 # 随机障碍物距不可走海岸/崖壁最小净距

# === 2. 固定战略骨架保护圈与彩蛋锚点 ===
const SPAWN_SAFE_RADIUS_PX: float = 220.0
const CLIFF_SAFE_RADIUS_PX: float = 160.0
const SHRINE_SAFE_RADIUS_PX: float = 180.0
const MAIN_ROAD_SAFE_HALF_WIDTH_PX: float = 104.0
const COVER_CLIFF_RADIUS_PX: float = 110.0
const COVER_CLIFF_WAIT_SEC: float = 5.0

# === 3. 物理层掩码常量 (对应 project.godot) ===
const LAYER_WORLD: int = 1 # Layer 1: 外围有机海岸/崖壁 + 高大硬障
const LAYER_PLAYER_MOVER: int = 2
const LAYER_ENEMY_MOVER: int = 4
const LAYER_WORLD_LOW: int = 256 # Layer 9: 低矮掩体（挡陆地脚步，双方弹道与飞行怪越过，星跃穿越）
const LAYER_STAIR_RAILS: int = 512 # Layer 10: 仅踏上斜向楼梯时启用的高架护栏碰撞（允许底层从楼梯背后穿过）
const LAYER_STAIR_BACK_SEAL: int = 1024 # Layer 11: 仅未在楼梯上时启用的单向后封墙（防从楼梯背后穿入高层）
const MASK_GROUND_WALKER: int = 257 # LAYER_WORLD | LAYER_WORLD_LOW
const LAYER_SAP_L1: int = 4096 # Layer 13: 2.5D 高台 L1 独立碰撞层（与 L0/1024 严格互斥）
const LAYER_SAP_L2: int = 8192 # Layer 14: 2.5D 高台 L2 独立碰撞层
const LAYER_SAP_L3: int = 16384 # Layer 15: 2.5D 高台 L3 独立碰撞层

# === 4. 可破坏高墙、遮挡半透与掉落物投影 ===
const WALL_CRACK_HITS: int = 2 # 累计 2 次首领/精英重击进入裂纹态
const WALL_COLLAPSE_HITS: int = 4 # 累计 4 次重击崩塌为 world_low 碎石堆
const WALL_COLLAPSE_ANIM_SEC: float = 0.30
const OCCLUDE_BEHIND_ALPHA: float = 0.55 # 玩家/首领进入高树冠或石墙背后时前景精灵淡出透明度
const AOE_DEFAULT_CORE_RADIUS_PX: float = 28.0 # 插地立柱硬底座最小净空半径
const AOE_PULLBACK_MAX_RATIO: float = 0.45 # 持续区贴墙回拉上限比例
const GROUND_ELLIPSE_SY: float = 0.62 # 3/4 视角地面圆环/圣域椭圆纵轴压缩比
const PICKUP_MIN_CLEARANCE_PX: float = 12.0 # 掉落物落点最小离障净空

# === 5. 流场寻路、切向绕障、视线索敌与星跃落点 ===
const FLOW_REFRESH_INTERVAL_SEC: float = 0.22 # ~4.5 Hz 增量刷新全局流场
const FLOW_DIRECT_CHASE_DIST_PX: float = 96.0 # <= 3 格且无遮挡时切回直线追击
const LARGE_BODY_RADIUS_THRESHOLD_PX: float = 32.0 # 脚底直径 >= 64px 走大体型独立流场
const STEER_SIDE_LOCK_SEC: float = 0.60 # 局部切向绕障侧向锁定秒数
const RANGED_NO_LOS_REPOSITION_SEC: float = 2.0 # 远程精英丢失视线超 2.0s 主动沿流场换位
const STAR_LEAP_DISSOLVE_SEC: float = 0.04
const STAR_LEAP_TRAIL_FADE_SEC: float = 0.25
const STAR_LEAP_LOW_COVER_EXTEND_MAX_PX: float = 48.0

# === 6. 局内种子随机障碍池配额（Q-01 保证直线武器 P90 挡墙损失 <= 12%） ===
const RANDOM_OBSTACLE_TARGET_MIN: int = 10
const RANDOM_OBSTACLE_TARGET_MAX: int = 14
const RANDOM_HIGH_WALL_MAX: int = 6
const RANDOM_DECOR_COUNT: int = 18

# === 7. 三座固定 CD 战斗机关数值 (M-01 / M-02 / M-03) ===
const SHRINE_FOOTPRINT_RADIUS_PX: float = 24.0
const SHRINE_INTERACT_RADIUS_PX: float = 72.0

# M-01 · 旧港共鸣星钟台（西侧断桥口 · 解围控场 · 清轻弹）
const M01_BELL_HOLD_SEC: float = 0.50
const M01_BELL_CD_SEC: float = 45.0
const M01_BELL_RADIUS_PX: float = 300.0
const M01_BELL_WAVE_DUR_SEC: float = 0.52
const M01_BELL_DMG_ATK_MULT: float = 1.20
const M01_BELL_KB_NORMAL_PX: float = 220.0
const M01_BELL_STUN_NORMAL_SEC: float = 2.20
const M01_BELL_KB_ELITE_PX: float = 80.0
const M01_BELL_STUN_ELITE_SEC: float = 0.80
const M01_BELL_BOSS_SLOW_PCT: float = 0.20
const M01_BELL_BOSS_SLOW_SEC: float = 1.20

# M-02 · 星油聚焰炉（东南古道旁 · 聚怪清潮 · 灼烧火环）
const M02_BRAZIER_HOLD_SEC: float = 0.50
const M02_BRAZIER_CD_SEC: float = 50.0
const M02_BRAZIER_RADIUS_PX: float = 240.0
const M02_BRAZIER_DURATION_SEC: float = 4.50
const M02_BRAZIER_TICK_SEC: float = 0.50
const M02_BRAZIER_SLOW_PCT: float = 0.15
const M02_BRAZIER_ATK_MULT: float = 1.15
const M02_BRAZIER_NORMAL_HP_RATIO: float = 0.10
const M02_BRAZIER_ELITE_MAXHP_CAP: float = 0.035
const M02_BRAZIER_BOSS_MAXHP_CAP: float = 0.010

# M-03 · 古港稳光石（中北残柱台 · 安全光岛 · 续航充能）
const M03_MONOLITH_HOLD_SEC: float = 1.50
const M03_MONOLITH_INTERACT_RADIUS_PX: float = 84.0
const M03_MONOLITH_CD_SEC: float = 65.0
const M03_MONOLITH_RADIUS_PX: float = 340.0
const M03_MONOLITH_DURATION_SEC: float = 8.00
const M03_MONOLITH_HEAL_PCT_PER_SEC: float = 0.03
const M03_MONOLITH_SHIELD_REGEN_MULT: float = 2.0
const M03_MONOLITH_ENERGY_PER_SEC: float = 0.18
