class_name PocketTrialHost
extends Node2D
## Isolated Pocket-Realm Trial host inside WorldSubViewport (never changes scene tree).
## Hosts two contrasting signature Marrow trials:
## 1. 《落雷断崖》 (THUNDER_CLIFF, Combat): Hunt fleeing 挟雷星灵 within 16s amidst sky-lightning strikes.
## 2. 《凝时镜室》 (MIRROR_VAULT, Non-Combat): Weapons disabled, 3 poise pips (zero real HP lost),
##    use Space dash & 3 destructible 寒珀冰柱 covers to survive 12s of 4-corner Prism Turret volleys.

signal trial_finished(won: bool, marrow: MarrowData, summary_text: String)
signal vault_finished(
	won: bool,
	marrow: MarrowData,
	purity: int,
	resolution: StringName,
	bonus_reliquary: bool,
	archive_id: StringName,
	summary_text: String
)
signal trial_orb_requested(origin: Vector2, direction: Vector2, speed: float, damage: float)
signal trial_lightning_hit_player(world_pos: Vector2)
signal trial_pillar_hit(world_pos: Vector2, shattered: bool)

enum Mode {
	NONE = 0,
	THUNDER_CLIFF = 1,
	MIRROR_VAULT = 2,
	VAULT_V5_CORE_SHAFT = 3,
}

enum VaultPhase {
	OUTER_CHAMBER = 0,
	FLOOD_CORE = 1,
	EXTRACTION_RUN = 2,
}

const THUNDER_SPIRIT_DATA: EnemyData = preload("res://stages/trials/thunder_spirit_data.tres")
const MAT_PIXEL_DISSOLVE: ShaderMaterial = preload("res://assets/shaders/mat_pixel_dissolve.tres")
const STRIKE_RADIUS_PX: float = 44.0
const STRIKE_TELEGRAPH_SEC: float = 0.78
const VAULT_CHARGE_ICD_SEC: float = 0.18
const VAULT_FLOOD_SEC_BY_DIFF: Dictionary = {
	&"glimmer": 40.0,
	&"tide": 35.0,
	&"eternal": 30.0,
}
const VAULT_BACKDROP_PATHS: Dictionary = {
	&"v1_tidal_calibrator": "res://stages/trials/assets/bg_vault_v1_1120x624.png",
	&"v2_bell_well": "res://stages/trials/assets/bg_vault_v2_1120x624.png",
	&"v3_oil_atelier": "res://stages/trials/assets/bg_vault_v3_1120x624.png",
	&"v4_armillary_dome": "res://stages/trials/assets/bg_vault_v4_1120x624.png",
	&"v5_core_shaft": "res://stages/trials/assets/bg_vault_v5_1120x624.png",
}

const VAULT_SPECS: Dictionary = {
	&"v1_tidal_calibrator": {
		"title": "V1 · 停摆潮汐校准室",
		"archive_id": &"archive_v1_clock_log",
		"synergy_chars": [&"klo"],
		"use_mirror_room": true,
		"honor_label": "推回 3 枚黄铜游丝至 23:59 卡槽",
	},
	&"v2_bell_well": {
		"title": "V2 · 水下镇海钟井",
		"archive_id": &"archive_v2_bell_rubbing",
		"synergy_chars": [&"wuzhong"],
		"use_mirror_room": false,
		"honor_label": "按 D4→A4→D5 顺序敲响三座共鸣副钟",
	},
	&"v3_oil_atelier": {
		"title": "V3 · 沉没秘油密坊",
		"archive_id": &"archive_v3_flagship_log",
		"synergy_chars": [&"beryl", &"aland"],
		"use_mirror_room": false,
		"honor_label": "堵住渗油裂口并引燃外围净化火墙",
	},
	&"v4_armillary_dome": {
		"title": "V4 · 坍塌浑天镜穹",
		"archive_id": &"archive_v4_star_tablet",
		"synergy_chars": [&"shuoxing"],
		"use_mirror_room": true,
		"honor_label": "校准 3 面偏移浑天镜柱照亮穹顶星图",
	},
	&"v5_core_shaft": {
		"title": "V5 · 废弃掘核暗井",
		"archive_id": &"archive_v5_ledger",
		"synergy_chars": [&"yao"],
		"use_mirror_room": false,
		"honor_label": "顺着 #0 断阵痕迹切断 3 根议会导流桩",
	},
}

var mode: int = Mode.NONE
var active_marrow: MarrowData = null
var target_player: PlayerController = null
var time_remaining: float = 0.0
var poise_left: int = TimelineBalance.TRIAL_MIRROR_MAX_POISE

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _settled: bool = false
var _pulse_time: float = 0.0

# Thunder Cliff state
var _strike_spawn_timer: float = 0.75
var _strike_states: Array[Dictionary] = []

# Mirror Vault state
var _volley_timer: float = 0.65
var _volley_step: int = 0
var _pillar_hp: Array[int] = [8, 8, 8]
var _pillar_flash: Array[float] = [0.0, 0.0, 0.0]

# Sunken Vault A+B (V5 Abandoned Core Shaft) state
var vault_id: StringName = &""
var vault_phase: int = VaultPhase.OUTER_CHAMBER
var vault_outer_secured: bool = false
var vault_core_secured: bool = false
var vault_resolution: StringName = &""
var vault_flood_rate: float = 1.0
var vault_bonus_reliquary: bool = false
var vault_archive_id: StringName = &""
var vault_pylon_charges: Array[int] = [0, 0, 0]
var vault_stakes_severed: Array[bool] = [false, false, false]
var _vault_flood_total_sec: float = 35.0
var _vault_pylon_last_hit_sec: Array[float] = [-1.0, -1.0, -1.0]
@onready var _vault_backdrop: Sprite2D = get_node_or_null("VaultBackdropSprite") as Sprite2D

@onready var _thunder_room: Node2D = $ThunderCliffRoom
@onready var _thunder_walls: Array[CollisionShape2D] = [
	$ThunderCliffRoom/BoundaryBody/WallTop as CollisionShape2D,
	$ThunderCliffRoom/BoundaryBody/WallBottom as CollisionShape2D,
	$ThunderCliffRoom/BoundaryBody/WallLeft as CollisionShape2D,
	$ThunderCliffRoom/BoundaryBody/WallRight as CollisionShape2D,
]
@onready var _thunder_spirit: EnemyBase = $ThunderCliffRoom/ThunderSpirit
@onready var _strike_nodes: Array[Node2D] = [
	$ThunderCliffRoom/LightningZones/Strike0 as Node2D,
	$ThunderCliffRoom/LightningZones/Strike1 as Node2D,
	$ThunderCliffRoom/LightningZones/Strike2 as Node2D,
	$ThunderCliffRoom/LightningZones/Strike3 as Node2D,
	$ThunderCliffRoom/LightningZones/Strike4 as Node2D,
	$ThunderCliffRoom/LightningZones/Strike5 as Node2D,
]

@onready var _mirror_room: Node2D = $MirrorVaultRoom
@onready var _mirror_walls: Array[CollisionShape2D] = [
	$MirrorVaultRoom/BoundaryBody/WallTop as CollisionShape2D,
	$MirrorVaultRoom/BoundaryBody/WallBottom as CollisionShape2D,
	$MirrorVaultRoom/BoundaryBody/WallLeft as CollisionShape2D,
	$MirrorVaultRoom/BoundaryBody/WallRight as CollisionShape2D,
]
@onready var _turrets: Array[AnimatedSprite2D] = [
	$MirrorVaultRoom/Turrets/TurretNW as AnimatedSprite2D,
	$MirrorVaultRoom/Turrets/TurretNE as AnimatedSprite2D,
	$MirrorVaultRoom/Turrets/TurretSW as AnimatedSprite2D,
	$MirrorVaultRoom/Turrets/TurretSE as AnimatedSprite2D,
]
@onready var _pillar_roots: Array[Node2D] = [
	$MirrorVaultRoom/IcePillars/Pillar0 as Node2D,
	$MirrorVaultRoom/IcePillars/Pillar1 as Node2D,
	$MirrorVaultRoom/IcePillars/Pillar2 as Node2D,
]
@onready var _pillar_sprites: Array[Sprite2D] = [
	$MirrorVaultRoom/IcePillars/Pillar0/Sprite as Sprite2D,
	$MirrorVaultRoom/IcePillars/Pillar1/Sprite as Sprite2D,
	$MirrorVaultRoom/IcePillars/Pillar2/Sprite as Sprite2D,
]
@onready var _pillar_blockers: Array[CollisionShape2D] = [
	$MirrorVaultRoom/IcePillars/Pillar0/BlockerBody/CollisionShape2D as CollisionShape2D,
	$MirrorVaultRoom/IcePillars/Pillar1/BlockerBody/CollisionShape2D as CollisionShape2D,
	$MirrorVaultRoom/IcePillars/Pillar2/BlockerBody/CollisionShape2D as CollisionShape2D,
]
@onready var _pillar_hurtboxes: Array[HurtboxComponent] = [
	$MirrorVaultRoom/IcePillars/Pillar0/CoverHurtbox as HurtboxComponent,
	$MirrorVaultRoom/IcePillars/Pillar1/CoverHurtbox as HurtboxComponent,
	$MirrorVaultRoom/IcePillars/Pillar2/CoverHurtbox as HurtboxComponent,
]
@onready var _pillar_hurtbox_shapes: Array[CollisionShape2D] = [
	$MirrorVaultRoom/IcePillars/Pillar0/CoverHurtbox/CollisionShape2D as CollisionShape2D,
	$MirrorVaultRoom/IcePillars/Pillar1/CoverHurtbox/CollisionShape2D as CollisionShape2D,
	$MirrorVaultRoom/IcePillars/Pillar2/CoverHurtbox/CollisionShape2D as CollisionShape2D,
]

@onready var _vault_objects: Node2D = $VaultObjects
@onready var _vault_gate_root: Node2D = $VaultObjects/WatertightGate
@onready var _vault_gate_ring: AnimatedSprite2D = $VaultObjects/WatertightGate/RuneRing
@onready var _vault_gate_sprite: Sprite2D = $VaultObjects/WatertightGate/Sprite
@onready var _vault_gate_zone: InteractableZone = $VaultObjects/WatertightGate/InteractZone
@onready var _vault_outer_pylons_root: Node2D = $VaultObjects/OuterPylons
@onready var _vault_pylon_nodes: Array[Node2D] = [
	$VaultObjects/OuterPylons/VaultPylon0 as Node2D,
	$VaultObjects/OuterPylons/VaultPylon1 as Node2D,
	$VaultObjects/OuterPylons/VaultPylon2 as Node2D,
]
@onready var _vault_pylon_zones: Array[InteractableZone] = [
	$VaultObjects/OuterPylons/VaultPylon0/InteractZone as InteractableZone,
	$VaultObjects/OuterPylons/VaultPylon1/InteractZone as InteractableZone,
	$VaultObjects/OuterPylons/VaultPylon2/InteractZone as InteractableZone,
]
@onready var _vault_red_bulkhead_root: Node2D = $VaultObjects/RedBulkhead
@onready var _vault_red_bulkhead_ring: AnimatedSprite2D = $VaultObjects/RedBulkhead/RuneRing
@onready var _vault_red_bulkhead_zone: InteractableZone = $VaultObjects/RedBulkhead/InteractZone
@onready var _vault_core_objects_root: Node2D = $VaultObjects/CoreObjects
@onready var _vault_force_strip_root: Node2D = $VaultObjects/CoreObjects/ForceStripCore
@onready var _vault_force_strip_ring: AnimatedSprite2D = $VaultObjects/CoreObjects/ForceStripCore/RuneRing
@onready var _vault_force_strip_zone: InteractableZone = $VaultObjects/CoreObjects/ForceStripCore/InteractZone
@onready var _vault_stake_nodes: Array[Node2D] = [
	$VaultObjects/CoreObjects/SiphonStake0 as Node2D,
	$VaultObjects/CoreObjects/SiphonStake1 as Node2D,
	$VaultObjects/CoreObjects/SiphonStake2 as Node2D,
]
@onready var _vault_stake_zones: Array[InteractableZone] = [
	$VaultObjects/CoreObjects/SiphonStake0/InteractZone as InteractableZone,
	$VaultObjects/CoreObjects/SiphonStake1/InteractZone as InteractableZone,
	$VaultObjects/CoreObjects/SiphonStake2/InteractZone as InteractableZone,
]


func _ready() -> void:
	_strike_states.clear()
	for i: int in range(_strike_nodes.size()):
		_strike_states.append({"phase": 0, "timer": 0.0, "pos": Vector2.ZERO})
	if (
		_thunder_spirit != null
		and not _thunder_spirit.died_with_data.is_connected(_on_thunder_spirit_died)
	):
		_thunder_spirit.died_with_data.connect(_on_thunder_spirit_died)
	_wire_vault_interactables()
	end_trial()


func _wire_vault_interactables() -> void:
	if _vault_gate_zone != null and not _vault_gate_zone.interacted.is_connected(_on_vault_gate_interacted):
		_vault_gate_zone.interacted.connect(_on_vault_gate_interacted)
	if (
		_vault_red_bulkhead_zone != null
		and not _vault_red_bulkhead_zone.interacted.is_connected(_on_vault_red_bulkhead_interacted)
	):
		_vault_red_bulkhead_zone.interacted.connect(_on_vault_red_bulkhead_interacted)
	if (
		_vault_force_strip_zone != null
		and not _vault_force_strip_zone.interacted.is_connected(_on_vault_force_strip_interacted)
	):
		_vault_force_strip_zone.interacted.connect(_on_vault_force_strip_interacted)
	for i: int in range(_vault_pylon_zones.size()):
		var pz: InteractableZone = _vault_pylon_zones[i]
		if pz != null:
			var idx: int = i
			pz.interacted.connect(func(_zid: StringName, _actor: Node) -> void: _on_vault_pylon_interacted(idx))
	for i: int in range(_vault_stake_zones.size()):
		var sz: InteractableZone = _vault_stake_zones[i]
		if sz != null:
			var idx: int = i
			sz.interacted.connect(func(_zid: StringName, _actor: Node) -> void: _on_vault_stake_interacted(idx))


func is_active() -> bool:
	return mode != Mode.NONE and not _settled


func is_non_combat_trial() -> bool:
	return mode == Mode.MIRROR_VAULT


func get_active_marrow() -> MarrowData:
	return active_marrow


func get_thunder_spirit() -> EnemyBase:
	return _thunder_spirit


func check_orb_pillar_hurtbox(p0: Vector2, p1: Vector2, orb_radius: float) -> HurtboxComponent:
	if mode != Mode.MIRROR_VAULT or _settled:
		return null
	for i: int in range(_pillar_roots.size()):
		if _pillar_hp[i] <= 0 or not _pillar_roots[i].visible:
			continue
		var hb: HurtboxComponent = _pillar_hurtboxes[i]
		var sh_node: CollisionShape2D = _pillar_hurtbox_shapes[i]
		if hb == null or sh_node == null or sh_node.disabled:
			continue
		var p_rad: float = 22.0
		if sh_node.shape is CircleShape2D:
			p_rad = (sh_node.shape as CircleShape2D).radius
		elif sh_node.shape is CapsuleShape2D:
			p_rad = (sh_node.shape as CapsuleShape2D).radius
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(sh_node.global_position, p0, p1)
		if closest.distance_squared_to(sh_node.global_position) <= pow(p_rad + orb_radius, 2.0):
			return hb
	return null


func get_active_arena_bounds() -> Rect2:
	if mode == Mode.MIRROR_VAULT:
		return Rect2(global_position + Vector2(-316.0, -188.0), Vector2(632.0, 376.0))
	return Rect2(global_position + Vector2(-344.0, -188.0), Vector2(688.0, 376.0))


func get_camera_limits_rect() -> Rect2:
	return Rect2(global_position - Vector2(640.0, 360.0), Vector2(1280.0, 720.0))


func get_player_spawn_global() -> Vector2:
	if mode == Mode.VAULT_V5_CORE_SHAFT:
		return global_position + Vector2(-184.0, 0.0)
	if mode == Mode.MIRROR_VAULT:
		return global_position + Vector2(0.0, 12.0)
	return global_position + Vector2(-196.0, 44.0)


func get_ambient_color() -> Color:
	if mode == Mode.MIRROR_VAULT:
		return Color(0.075, 0.115, 0.235, 0.34)
	return Color(0.082, 0.086, 0.195, 0.36)


func start_trial(marrow: MarrowData, player: PlayerController, rng: RandomNumberGenerator) -> void:
	active_marrow = marrow
	target_player = player
	_rng = rng if rng != null else RandomNumberGenerator.new()
	_settled = false
	_pulse_time = 0.0
	visible = true

	var use_mirror: bool = (
		marrow != null
		and (
			marrow.status_kind == MarrowData.StatusKind.FREEZE
			or marrow.status_kind == MarrowData.StatusKind.SLOW
		)
	)
	var bonus_sec: float = (
		player.stats.get_custom_stat(&"trial_bonus_sec")
		if (player != null and player.stats != null)
		else 0.0
	)
	if use_mirror:
		mode = Mode.MIRROR_VAULT
		time_remaining = TimelineBalance.TRIAL_MIRROR_DURATION_SEC + bonus_sec
		poise_left = TimelineBalance.TRIAL_MIRROR_MAX_POISE
		_setup_mirror_vault()
	else:
		mode = Mode.THUNDER_CLIFF
		time_remaining = TimelineBalance.TRIAL_THUNDER_DURATION_SEC + bonus_sec
		_setup_thunder_cliff()


func end_trial() -> void:
	mode = Mode.NONE
	_settled = true
	visible = false
	_thunder_room.visible = false
	_mirror_room.visible = false
	_disable_all_vault_objects()
	for sh: CollisionShape2D in _thunder_walls:
		if sh != null:
			sh.set_deferred("disabled", true)
	for sh2: CollisionShape2D in _mirror_walls:
		if sh2 != null:
			sh2.set_deferred("disabled", true)
	for i: int in range(_pillar_roots.size()):
		_set_pillar_collision_enabled(i, false)
	for sn: Node2D in _strike_nodes:
		if sn != null:
			sn.visible = false
	if _thunder_spirit != null:
		_thunder_spirit.visible = false
		_thunder_spirit.process_mode = Node.PROCESS_MODE_DISABLED
		var ts_hb: HurtboxComponent = _thunder_spirit.get_node_or_null("Hurtbox") as HurtboxComponent
		if ts_hb != null:
			ts_hb.set_deferred("monitorable", false)
		var ts_wm: CollisionShape2D = _thunder_spirit.get_node_or_null("WorldMover") as CollisionShape2D
		if ts_wm != null:
			ts_wm.set_deferred("disabled", true)


func on_player_trial_poise_hit() -> void:
	if _settled:
		return
	if mode != Mode.MIRROR_VAULT and mode != Mode.VAULT_V5_CORE_SHAFT:
		return
	poise_left = maxi(0, poise_left - 1)
	if poise_left <= 0:
		if mode == Mode.VAULT_V5_CORE_SHAFT:
			_finish_sunken_vault(false, 0, &"poise_broken", "定力溃散 · 星印强震弹出暗井（0 生命损耗）")
		else:
			_finish_trial(false, "定力溃散 · 寒珀镜室试炼失败")


func start_sunken_vault(
	target_vault_id: StringName,
	marrow: MarrowData,
	player: PlayerController,
	rng: RandomNumberGenerator,
	difficulty_id: StringName = &"tide",
	calm_dew_armed: bool = false
) -> void:
	active_marrow = marrow
	target_player = player
	_rng = rng if rng != null else RandomNumberGenerator.new()
	_settled = false
	_pulse_time = 0.0
	visible = true
	mode = Mode.VAULT_V5_CORE_SHAFT
	vault_id = target_vault_id if VAULT_SPECS.has(target_vault_id) else &"v5_core_shaft"
	if _vault_backdrop != null:
		var bp: String = str(VAULT_BACKDROP_PATHS.get(vault_id, VAULT_BACKDROP_PATHS[&"v1_tidal_calibrator"]))
		if ResourceLoader.exists(bp):
			_vault_backdrop.texture = load(bp) as Texture2D
	var vspec: Dictionary = VAULT_SPECS[vault_id] as Dictionary
	vault_phase = VaultPhase.OUTER_CHAMBER
	vault_outer_secured = false
	vault_core_secured = false
	vault_resolution = &""
	vault_flood_rate = 0.80 if calm_dew_armed else 1.0
	if player != null:
		var syn_chars: Array = vspec.get("synergy_chars", []) as Array
		if syn_chars.has(player.get_character_id()):
			vault_flood_rate *= 0.85
	vault_bonus_reliquary = false
	vault_archive_id = &""
	vault_pylon_charges = [0, 0, 0]
	vault_stakes_severed = [false, false, false]
	_vault_pylon_last_hit_sec = [-1.0, -1.0, -1.0]
	poise_left = TimelineBalance.TRIAL_MIRROR_MAX_POISE + (1 if calm_dew_armed else 0)
	var bonus_sec: float = (
		player.stats.get_custom_stat(&"trial_bonus_sec")
		if (player != null and player.stats != null)
		else 0.0
	)
	_vault_flood_total_sec = float(
		VAULT_FLOOD_SEC_BY_DIFF.get(difficulty_id, 35.0)
	) + bonus_sec
	time_remaining = _vault_flood_total_sec
	if bool(vspec.get("use_mirror_room", false)):
		_setup_mirror_vault()
	else:
		_setup_thunder_cliff()
	# All 5 Sunken Vaults decouple from get_attack() & keep all player weapons active
	if _thunder_spirit != null:
		_thunder_spirit.visible = false
		_thunder_spirit.process_mode = Node.PROCESS_MODE_DISABLED
	if _vault_objects != null:
		_vault_objects.visible = true
	_apply_vault_theme_layout(vault_id)
	_sync_vault_objects_visuals()


func _apply_vault_theme_layout(vid: StringName) -> void:
	# Differentiate V1 (Tidal Calibrator) vs V4 (Collapsed Armillary Dome) spatial & color rhythm
	if vid == &"v4_armillary_dome":
		if _pillar_roots.size() >= 3:
			_pillar_roots[0].position = Vector2(-156.0, 68.0)
			_pillar_roots[1].position = Vector2(156.0, -48.0)
			_pillar_roots[2].position = Vector2(0.0, -86.0)
		for ps: Sprite2D in _pillar_sprites:
			if ps != null:
				ps.modulate = Color(1.08, 0.94, 0.72, 1.0)
		for t: AnimatedSprite2D in _turrets:
			if t != null:
				t.modulate = Color(1.08, 0.92, 0.70, 1.0)
	else:
		if _pillar_roots.size() >= 3:
			_pillar_roots[0].position = Vector2(-146.0, -24.0)
			_pillar_roots[1].position = Vector2(146.0, -24.0)
			_pillar_roots[2].position = Vector2(0.0, 108.0)
		for ps: Sprite2D in _pillar_sprites:
			if ps != null:
				ps.modulate = Color(0.88, 0.96, 1.04, 1.0)
		for t: AnimatedSprite2D in _turrets:
			if t != null:
				t.modulate = Color(0.90, 0.98, 1.04, 1.0)
	# Per-vault architectural pad & dry-floor grounding alignment (prevents V2 moat/step straddling)
	if vid == &"v2_bell_well":
		if _vault_pylon_nodes.size() >= 3:
			_vault_pylon_nodes[0].position = Vector2(-72.0, -32.0)
			_vault_pylon_nodes[1].position = Vector2(88.0, 22.0)
			_vault_pylon_nodes[2].position = Vector2(-72.0, 96.0)
		if _vault_gate_root != null:
			_vault_gate_root.position = Vector2(-232.0, 24.0)
		if _vault_red_bulkhead_root != null:
			_vault_red_bulkhead_root.position = Vector2(228.0, 24.0)
	else:
		if _vault_pylon_nodes.size() >= 3:
			_vault_pylon_nodes[0].position = Vector2(-76.0, -82.0)
			_vault_pylon_nodes[1].position = Vector2(72.0, 16.0)
			_vault_pylon_nodes[2].position = Vector2(-76.0, 108.0)
		if _vault_gate_root != null:
			_vault_gate_root.position = Vector2(-292.0, 16.0)
		if _vault_red_bulkhead_root != null:
			_vault_red_bulkhead_root.position = Vector2(284.0, 16.0)
	var pool_gate: Sprite2D = get_node_or_null("VaultWarmPools/PoolGate") as Sprite2D
	if pool_gate != null and _vault_gate_root != null:
		pool_gate.position = _vault_gate_root.position
	var pool_altar: Sprite2D = get_node_or_null("VaultWarmPools/PoolAltar") as Sprite2D
	if pool_altar != null and _vault_red_bulkhead_root != null:
		pool_altar.position = _vault_red_bulkhead_root.position
	var pool_center: Sprite2D = get_node_or_null("VaultWarmPools/PoolCenter") as Sprite2D
	if pool_center != null:
		match vid:
			&"v2_bell_well":
				pool_center.modulate = Color(0.52, 0.88, 0.96, 0.12)
			&"v3_oil_atelier":
				pool_center.modulate = Color(1.0, 0.76, 0.42, 0.10)
			&"v4_armillary_dome":
				pool_center.modulate = Color(1.0, 0.88, 0.56, 0.0)
			&"v5_core_shaft":
				pool_center.modulate = Color(1.0, 0.72, 0.36, 0.14)
			_:
				pool_center.modulate = Color(0.76, 0.92, 1.0, 0.10)


func _disable_all_vault_objects() -> void:
	if _vault_objects != null:
		_vault_objects.visible = false
	if _vault_gate_zone != null:
		_vault_gate_zone.set_zone_enabled(false)
		_vault_gate_zone.set_quest_highlight(false)
	if _vault_red_bulkhead_zone != null:
		_vault_red_bulkhead_zone.set_zone_enabled(false)
		_vault_red_bulkhead_zone.set_quest_highlight(false)
	if _vault_force_strip_zone != null:
		_vault_force_strip_zone.set_zone_enabled(false)
		_vault_force_strip_zone.set_quest_highlight(false)
	for pz: InteractableZone in _vault_pylon_zones:
		if pz != null:
			pz.set_zone_enabled(false)
			pz.set_quest_highlight(false)
	for sz: InteractableZone in _vault_stake_zones:
		if sz != null:
			sz.set_zone_enabled(false)
			sz.set_quest_highlight(false)


func _sync_vault_objects_visuals() -> void:
	if _vault_objects == null or mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return
	var in_outer: bool = vault_phase == VaultPhase.OUTER_CHAMBER
	var in_core: bool = vault_phase == VaultPhase.FLOOD_CORE
	var in_extract: bool = vault_phase == VaultPhase.EXTRACTION_RUN

	if _vault_outer_pylons_root != null:
		_vault_outer_pylons_root.visible = in_outer
	for i: int in range(_vault_pylon_nodes.size()):
		var pnode: Node2D = _vault_pylon_nodes[i]
		var pzone: InteractableZone = _vault_pylon_zones[i]
		var chg: int = vault_pylon_charges[i]
		if pnode != null:
			var pspr: Sprite2D = pnode.get_node_or_null("Sprite") as Sprite2D
			var pring: AnimatedSprite2D = pnode.get_node_or_null("RuneRing") as AnimatedSprite2D
			if pspr != null:
				if chg >= 1:
					pspr.modulate = Color(1.0, 0.92, 0.56, 1.0)
				else:
					pspr.modulate = Color(0.68, 0.88, 1.0, 0.95)
			if pring != null:
				pring.play(&"gold" if chg >= 1 else &"cyan")
				pring.modulate = Color(1.0, 0.90, 0.45, 0.95) if chg >= 1 else Color(0.55, 0.92, 1.0, 0.72)
		if pzone != null:
			pzone.set_zone_enabled(in_outer and not vault_outer_secured)
			pzone.set_quest_highlight(in_outer and not vault_outer_secured and chg == 0, "◆")
			pzone.set_prompt_text("[E] 充能导雷柱 (%d/3)" % mini(3, _get_total_pylon_charges()))

	if _vault_red_bulkhead_root != null:
		_vault_red_bulkhead_root.visible = in_outer
	if _vault_red_bulkhead_ring != null:
		_vault_red_bulkhead_ring.play(&"gold")
	if _vault_red_bulkhead_zone != null:
		_vault_red_bulkhead_zone.set_zone_enabled(in_outer)
		_vault_red_bulkhead_zone.set_quest_highlight(in_outer and vault_outer_secured, "!")
		_vault_red_bulkhead_zone.set_prompt_text(
			"[E] 拉红闸深潜（%ds 倒灌）" % int(round(_vault_flood_total_sec))
		)

	if _vault_core_objects_root != null:
		_vault_core_objects_root.visible = in_core
	if _vault_force_strip_ring != null:
		_vault_force_strip_ring.play(&"gold")
	if _vault_force_strip_zone != null:
		_vault_force_strip_zone.set_zone_enabled(in_core)
		_vault_force_strip_zone.set_quest_highlight(false)
		_vault_force_strip_zone.set_prompt_text("[E] 强行剥核 (-5s)")

	for i: int in range(_vault_stake_nodes.size()):
		var snode: Node2D = _vault_stake_nodes[i]
		var szone: InteractableZone = _vault_stake_zones[i]
		var severed: bool = vault_stakes_severed[i]
		if snode != null:
			var sspr: Sprite2D = snode.get_node_or_null("Sprite") as Sprite2D
			var sring: AnimatedSprite2D = snode.get_node_or_null("RuneRing") as AnimatedSprite2D
			if sspr != null:
				sspr.modulate = Color(0.42, 0.46, 0.56, 0.55) if severed else Color(0.70, 0.96, 1.0, 1.0)
			if sring != null:
				sring.visible = not severed
				if not severed:
					sring.play(&"cyan")
		if szone != null:
			szone.set_zone_enabled(in_core and not severed)
			szone.set_quest_highlight(in_core and not severed, "◆")
			szone.set_prompt_text("[E] 切断导流桩 (%d/3)" % _get_severed_stake_count())

	if _vault_gate_root != null:
		_vault_gate_root.visible = true
	if _vault_gate_ring != null:
		_vault_gate_ring.play(&"gold" if (vault_outer_secured or in_extract) else &"cyan")
		if in_extract:
			_vault_gate_ring.modulate = Color(1.0, 0.92, 0.42, 1.0)
		elif vault_outer_secured and in_outer:
			_vault_gate_ring.modulate = Color(1.0, 0.88, 0.48, 0.92)
		else:
			_vault_gate_ring.modulate = Color(0.58, 0.84, 0.98, 0.72)
	if _vault_gate_sprite != null:
		_vault_gate_sprite.modulate = (
			Color(1.12, 1.06, 0.90, 1.0) if (in_extract or (in_outer and vault_outer_secured)) else Color(0.86, 0.92, 1.0, 0.96)
		)
	if _vault_gate_zone != null:
		_vault_gate_zone.set_zone_enabled(true)
		if in_extract:
			_vault_gate_zone.set_prompt_text("[E] 携无瑕 II 撤离！")
			_vault_gate_zone.set_quest_highlight(true, "★")
		elif in_outer and vault_outer_secured:
			_vault_gate_zone.set_prompt_text("[E] 携纯度 I 撤离")
			_vault_gate_zone.set_quest_highlight(true, "▼")
		elif in_core:
			_vault_gate_zone.set_prompt_text("[E] 紧急撤离（放弃星髓）")
			_vault_gate_zone.set_quest_highlight(false)
		else:
			_vault_gate_zone.set_prompt_text("[E] 退出密室")
			_vault_gate_zone.set_quest_highlight(false)


func _get_total_pylon_charges() -> int:
	return vault_pylon_charges[0] + vault_pylon_charges[1] + vault_pylon_charges[2]


func _get_severed_stake_count() -> int:
	var c: int = 0
	for v: bool in vault_stakes_severed:
		if v:
			c += 1
	return c


func _is_player_overload_active() -> bool:
	if target_player == null or not is_instance_valid(target_player):
		return false
	if target_player.has_method("is_overload_active"):
		return bool(target_player.call("is_overload_active"))
	return false


func _on_vault_pylon_interacted(idx: int) -> void:
	if hit_vault_pylon(idx, _is_player_overload_active()):
		AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.05, -2.5)


func _on_vault_red_bulkhead_interacted(_zone_id: StringName, _actor: Node) -> void:
	if pull_red_bulkhead():
		AudioManager.play_sfx_named("beacon_bell", "SFX_UI", 0.02, -1.5)


func _on_vault_force_strip_interacted(_zone_id: StringName, _actor: Node) -> void:
	if complete_vault_force_strip():
		AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Impact", 0.05, -2.0)


func _on_vault_stake_interacted(idx: int) -> void:
	if sever_vault_siphon_stake(idx):
		AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -1.5)


func _on_vault_gate_interacted(_zone_id: StringName, _actor: Node) -> void:
	if extract_at_watertight_gate():
		return
	retreat_at_watertight_gate()


func check_player_proj_vault_hit(p0: Vector2, p1: Vector2, proj_radius: float) -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return false
	if vault_phase == VaultPhase.OUTER_CHAMBER and not vault_outer_secured:
		var hit_r: float = 28.0 + proj_radius
		var hit_r_sq: float = hit_r * hit_r
		for i: int in range(_vault_pylon_nodes.size()):
			var pnode: Node2D = _vault_pylon_nodes[i]
			if pnode == null or not pnode.visible:
				continue
			var center: Vector2 = pnode.global_position + Vector2(0.0, -16.0)
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(center, p0, p1)
			if cp.distance_squared_to(center) <= hit_r_sq:
				if hit_vault_pylon(i, _is_player_overload_active()):
					AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.06, -4.5)
				return true
	elif vault_phase == VaultPhase.FLOOD_CORE:
		var s_hit_r: float = 26.0 + proj_radius
		var s_hit_r_sq: float = s_hit_r * s_hit_r
		for i: int in range(_vault_stake_nodes.size()):
			if vault_stakes_severed[i]:
				continue
			var snode: Node2D = _vault_stake_nodes[i]
			if snode == null or not snode.visible:
				continue
			var center: Vector2 = snode.global_position + Vector2(0.0, -16.0)
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(center, p0, p1)
			if cp.distance_squared_to(center) <= s_hit_r_sq:
				if sever_vault_siphon_stake(i):
					AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -2.5)
				return true
	return false


func retreat_at_watertight_gate() -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return false
	_finish_sunken_vault(false, 0, &"voluntary_retreat", "从水密闸安全退回夜域（0 生命损耗）")
	return true


func hit_vault_pylon(pylon_idx: int, overload_active: bool = false) -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return false
	if pylon_idx < 0 or pylon_idx >= vault_pylon_charges.size():
		return false
	var last_t: float = _vault_pylon_last_hit_sec[pylon_idx]
	if last_t >= 0.0 and (_pulse_time - last_t) < VAULT_CHARGE_ICD_SEC:
		return false
	_vault_pylon_last_hit_sec[pylon_idx] = _pulse_time
	vault_pylon_charges[pylon_idx] += 2 if overload_active else 1
	var total: int = vault_pylon_charges[0] + vault_pylon_charges[1] + vault_pylon_charges[2]
	if total >= 3:
		vault_outer_secured = true
	_sync_vault_objects_visuals()
	return true


func pull_red_bulkhead() -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled or vault_phase != VaultPhase.OUTER_CHAMBER:
		return false
	vault_phase = VaultPhase.FLOOD_CORE
	time_remaining = _vault_flood_total_sec
	vault_flood_rate = 1.0
	_sync_vault_objects_visuals()
	return true


func complete_vault_force_strip() -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled or vault_phase != VaultPhase.FLOOD_CORE:
		return false
	time_remaining = maxf(0.5, time_remaining - 5.0)
	vault_core_secured = true
	vault_resolution = &"force_strip"
	vault_phase = VaultPhase.EXTRACTION_RUN
	_sync_vault_objects_visuals()
	return true


func sever_vault_siphon_stake(stake_idx: int) -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled or vault_phase != VaultPhase.FLOOD_CORE:
		return false
	if stake_idx < 0 or stake_idx >= vault_stakes_severed.size():
		return false
	if vault_stakes_severed[stake_idx]:
		return false
	vault_stakes_severed[stake_idx] = true
	if vault_stakes_severed[0] and vault_stakes_severed[1] and vault_stakes_severed[2]:
		var vspec: Dictionary = VAULT_SPECS.get(vault_id, {}) as Dictionary
		vault_core_secured = true
		vault_resolution = &"honor_obsession"
		vault_flood_rate *= 0.5
		vault_bonus_reliquary = true
		vault_archive_id = vspec.get("archive_id", &"archive_v5_ledger") as StringName
		vault_phase = VaultPhase.EXTRACTION_RUN
	_sync_vault_objects_visuals()
	return true


func extract_at_watertight_gate() -> bool:
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return false
	if vault_phase == VaultPhase.OUTER_CHAMBER and vault_outer_secured:
		_finish_sunken_vault(
			true, 1, &"outer_safe", "外舱保底撤离 · 获标准纯度 I「%s」！" % _marrow_label()
		)
		return true
	if vault_phase == VaultPhase.EXTRACTION_RUN and vault_core_secured:
		var res_label: String = (
			"顺应执念圆满撤离（+星核锁匣 & 账簿档案）"
			if vault_resolution == &"honor_obsession"
			else "强行剥核极限逃生"
		)
		_finish_sunken_vault(
			true,
			2,
			vault_resolution,
			"%s · 获无瑕纯度 II「%s·无瑕」！" % [res_label, _marrow_label()]
		)
		return true
	return false


func _finish_sunken_vault(
	won: bool, purity: int, resolution: StringName, summary_text: String
) -> void:
	if _settled:
		return
	_settled = true
	var out_marrow: MarrowData = active_marrow
	if won and purity >= 2 and active_marrow != null:
		out_marrow = active_marrow.create_flawless_copy()
	var bonus_rel: bool = won and vault_bonus_reliquary
	var arch_id: StringName = vault_archive_id if won else &""
	if won and arch_id != &"":
		var arch_raw: Variant = GameState.meta.get("vault_archives", [])
		var arch_arr: Array = (arch_raw as Array).duplicate() if typeof(arch_raw) == TYPE_ARRAY else []
		if not arch_arr.has(String(arch_id)):
			arch_arr.append(String(arch_id))
			GameState.meta["vault_archives"] = arch_arr
	vault_finished.emit(won, out_marrow, purity, resolution, bonus_rel, arch_id, summary_text)


func get_hud_status() -> Dictionary:
	if mode == Mode.NONE or _settled:
		return {"active": false}
	var m_name: String = active_marrow.display_name if active_marrow != null else "淬火星髓"
	var accent: Color = (
		active_marrow.accent_color if active_marrow != null else Color(0.68, 0.94, 1.0, 1.0)
	)
	if mode == Mode.VAULT_V5_CORE_SHAFT:
		var vspec: Dictionary = VAULT_SPECS.get(vault_id, {}) as Dictionary
		var v_title: String = str(vspec.get("title", "V5 · 废弃掘核暗井"))
		var pips_v: String = ""
		var max_pips: int = maxi(TimelineBalance.TRIAL_MIRROR_MAX_POISE, poise_left)
		for i: int in range(max_pips):
			pips_v += "◆" if i < poise_left else "◇"
		var timer_live: bool = vault_phase != VaultPhase.OUTER_CHAMBER
		var phase_txt: String = ""
		if vault_phase == VaultPhase.OUTER_CHAMBER:
			if vault_outer_secured:
				phase_txt = "✓ 纯度 I 已就绪 · 左闸撤离 / 右红闸深潜 · 定力 %s" % pips_v
			else:
				phase_txt = "外舱充能 %d/3 · 攻击或 [E] 导雷柱 · 定力 %s" % [mini(3, _get_total_pylon_charges()), pips_v]
		elif vault_phase == VaultPhase.FLOOD_CORE:
			phase_txt = "倒灌中 · 切断导流桩 %d/3 或中心强剥(-5s) · 定力 %s" % [_get_severed_stake_count(), pips_v]
		else:
			phase_txt = "★ 无瑕 II 已夺 · 冲向左闸 [E] 撤离 · 定力 %s" % pips_v
		return {
			"active": true,
			"title": "%s（%s）" % [v_title, m_name],
			"timer_active": timer_live,
			"time_left": time_remaining,
			"objective": phase_txt,
			"accent": Color(1.0, 0.88, 0.44, 1.0) if (vault_phase == VaultPhase.EXTRACTION_RUN or vault_outer_secured) else accent,
		}
	if mode == Mode.MIRROR_VAULT:
		var pips: String = ""
		for i: int in range(TimelineBalance.TRIAL_MIRROR_MAX_POISE):
			pips += "◆" if i < poise_left else "◇"
		return {
			"active": true,
			"title": "星忆试炼·凝时镜室（%s）" % m_name,
			"time_left": time_remaining,
			"objective": "借冰柱掩护与 [Space] 闪避坚守 · 定力 %s（不扣生命）" % pips,
			"accent": accent,
		}
	var hp_pct: int = 100
	if _thunder_spirit != null:
		var hc: HealthComponent = _thunder_spirit.get_node_or_null("Health") as HealthComponent
		if hc != null and hc.max_hp > 0.0:
			hp_pct = clampi(int(round((hc.current_hp / hc.max_hp) * 100.0)), 0, 100)
	return {
		"active": true,
		"title": "星忆试炼·落雷断崖（%s）" % m_name,
		"time_left": time_remaining,
		"objective": "避开落雷麻痹 · 限时猎杀挟雷星灵（剩余 %d%%）" % hp_pct,
		"accent": accent,
	}


func get_offscreen_pointer_entries(
	xform: Transform2D, vis_vp: Rect2, player_sp: Vector2, vp_size: Vector2
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mode != Mode.VAULT_V5_CORE_SHAFT or _settled:
		return out
	var candidates: Array[Dictionary] = []
	if vault_phase == VaultPhase.EXTRACTION_RUN:
		if _vault_gate_root != null:
			candidates.append({"pos": _vault_gate_root.global_position + Vector2(0.0, -20.0), "kind": &"beacon"})
	elif vault_phase == VaultPhase.OUTER_CHAMBER:
		if vault_outer_secured:
			if _vault_gate_root != null:
				candidates.append({"pos": _vault_gate_root.global_position + Vector2(0.0, -20.0), "kind": &"beacon"})
			if _vault_red_bulkhead_root != null:
				candidates.append({"pos": _vault_red_bulkhead_root.global_position + Vector2(0.0, -20.0), "kind": &"boss"})
		else:
			for i: int in range(_vault_pylon_nodes.size()):
				if vault_pylon_charges[i] == 0 and _vault_pylon_nodes[i] != null:
					candidates.append({"pos": _vault_pylon_nodes[i].global_position + Vector2(0.0, -18.0), "kind": &"rift"})
	elif vault_phase == VaultPhase.FLOOD_CORE:
		for i: int in range(_vault_stake_nodes.size()):
			if not vault_stakes_severed[i] and _vault_stake_nodes[i] != null:
				candidates.append({"pos": _vault_stake_nodes[i].global_position + Vector2(0.0, -18.0), "kind": &"rift"})
	for c: Dictionary in candidates:
		var wp: Vector2 = c["pos"] as Vector2
		var sp: Vector2 = xform * wp
		if vis_vp.has_point(sp):
			continue
		out.append({
			"kind": c["kind"] as StringName,
			"screen_pos": sp,
			"origin_screen_pos": player_sp,
			"viewport_size": vp_size,
			"dist_px": sp.distance_to(player_sp),
		})
	return out


func get_dynamic_lights() -> Array[Dictionary]:
	var lights: Array[Dictionary] = []
	if mode == Mode.THUNDER_CLIFF:
		lights.append({
			"position": global_position + Vector2(-310.0, -160.0),
			"radius": 185.0,
			"strength": 0.85,
		})
		lights.append({
			"position": global_position + Vector2(310.0, -160.0),
			"radius": 185.0,
			"strength": 0.85,
		})
		if _thunder_spirit != null and _thunder_spirit.visible:
			lights.append({
				"position": _thunder_spirit.get_torso_global_position(),
				"radius": 155.0,
				"strength": 0.92,
			})
	elif mode == Mode.VAULT_V5_CORE_SHAFT:
		if _vault_gate_root != null and _vault_gate_root.visible:
			lights.append({
				"position": _vault_gate_root.global_position + Vector2(0.0, -18.0),
				"radius": 210.0 if (vault_phase == VaultPhase.EXTRACTION_RUN or vault_outer_secured) else 160.0,
				"strength": 0.96 if vault_phase == VaultPhase.EXTRACTION_RUN else 0.80,
			})
		if vault_phase == VaultPhase.OUTER_CHAMBER:
			for i: int in range(_vault_pylon_nodes.size()):
				var pnode: Node2D = _vault_pylon_nodes[i]
				if pnode != null and pnode.visible:
					lights.append({
						"position": pnode.global_position + Vector2(0.0, -16.0),
						"radius": 145.0 if vault_pylon_charges[i] > 0 else 115.0,
						"strength": 0.88 if vault_pylon_charges[i] > 0 else 0.65,
					})
			if _vault_red_bulkhead_root != null and _vault_red_bulkhead_root.visible:
				lights.append({
					"position": _vault_red_bulkhead_root.global_position + Vector2(0.0, -18.0),
					"radius": 155.0,
					"strength": 0.84,
				})
		elif vault_phase == VaultPhase.FLOOD_CORE:
			if _vault_force_strip_root != null and _vault_force_strip_root.visible:
				lights.append({
					"position": _vault_force_strip_root.global_position + Vector2(0.0, -18.0),
					"radius": 170.0,
					"strength": 0.88,
				})
			for i: int in range(_vault_stake_nodes.size()):
				var snode: Node2D = _vault_stake_nodes[i]
				if snode != null and snode.visible and not vault_stakes_severed[i]:
					lights.append({
						"position": snode.global_position + Vector2(0.0, -16.0),
						"radius": 135.0,
						"strength": 0.78,
					})
	elif mode == Mode.MIRROR_VAULT:
		lights.append({
			"position": global_position,
			"radius": 240.0,
			"strength": 0.72,
		})
		for i: int in range(_pillar_roots.size()):
			if _pillar_hp[i] > 0 and _pillar_roots[i].visible:
				lights.append({
					"position": _pillar_roots[i].global_position + Vector2(0.0, -24.0),
					"radius": 135.0,
					"strength": 0.82,
				})
	return lights


func _physics_process(delta: float) -> void:
	if mode == Mode.NONE or _settled:
		return
	_pulse_time += delta
	if mode == Mode.VAULT_V5_CORE_SHAFT:
		_tick_thunder_cliff(delta)
		if vault_phase != VaultPhase.OUTER_CHAMBER:
			time_remaining = maxf(0.0, time_remaining - delta * vault_flood_rate)
			if not _settled and time_remaining <= 0.0:
				_finish_sunken_vault(
					false, 0, &"flood_timeout", "海水淹没水密闸 · 星印强震弹出暗井（星髓沉没）"
				)
		return
	time_remaining = maxf(0.0, time_remaining - delta)

	if mode == Mode.THUNDER_CLIFF:
		_tick_thunder_cliff(delta)
		if not _settled and time_remaining <= 0.0:
			_finish_trial(false, "挟雷星灵遁入雷云 · 错失%s" % _marrow_label())
	elif mode == Mode.MIRROR_VAULT:
		_tick_mirror_vault(delta)
		if not _settled and time_remaining <= 0.0 and poise_left > 0:
			_finish_trial(true, "凝时守心圆满 · 获授「%s」！" % _marrow_label())


func _setup_thunder_cliff() -> void:
	_thunder_room.visible = true
	_mirror_room.visible = false
	for sh: CollisionShape2D in _thunder_walls:
		sh.set_deferred("disabled", false)
	for sh2: CollisionShape2D in _mirror_walls:
		sh2.set_deferred("disabled", true)
	for i: int in range(_pillar_roots.size()):
		_set_pillar_collision_enabled(i, false)

	_strike_spawn_timer = 0.65
	for i: int in range(_strike_nodes.size()):
		_strike_nodes[i].visible = false
		_strike_states[i] = {"phase": 0, "timer": 0.0, "pos": Vector2.ZERO}

	if _thunder_spirit != null:
		_thunder_spirit.visible = true
		_thunder_spirit.process_mode = Node.PROCESS_MODE_INHERIT
		var ts_hb: HurtboxComponent = _thunder_spirit.get_node_or_null("Hurtbox") as HurtboxComponent
		if ts_hb != null:
			ts_hb.set_deferred("monitorable", true)
		var ts_wm: CollisionShape2D = _thunder_spirit.get_node_or_null("WorldMover") as CollisionShape2D
		if ts_wm != null:
			ts_wm.set_deferred("disabled", false)
		var atk_val: float = target_player.stats.get_attack() if target_player != null else 18.0
		var target_hp: float = maxf(135.0, 75.0 + atk_val * 5.2)
		var hp_scale: float = target_hp / maxf(THUNDER_SPIRIT_DATA.max_hp, 1.0)
		_thunder_spirit.setup(
			THUNDER_SPIRIT_DATA,
			global_position + Vector2(184.0, -36.0),
			target_player,
			hp_scale,
			false,
			1.0,
			1.0,
			0.0
		)
		_thunder_spirit.trial_evade_bounds = get_active_arena_bounds()


func _setup_mirror_vault() -> void:
	_thunder_room.visible = false
	_mirror_room.visible = true
	for sh: CollisionShape2D in _thunder_walls:
		sh.set_deferred("disabled", true)
	for sh2: CollisionShape2D in _mirror_walls:
		sh2.set_deferred("disabled", false)

	if _thunder_spirit != null:
		_thunder_spirit.visible = false
		_thunder_spirit.process_mode = Node.PROCESS_MODE_DISABLED
		var ts_hb: HurtboxComponent = _thunder_spirit.get_node_or_null("Hurtbox") as HurtboxComponent
		if ts_hb != null:
			ts_hb.set_deferred("monitorable", false)

	_volley_timer = 0.65
	_volley_step = 0
	for turret: AnimatedSprite2D in _turrets:
		if turret != null:
			turret.play(&"idle")
	for i: int in range(_pillar_roots.size()):
		_pillar_hp[i] = TimelineBalance.TRIAL_MIRROR_PILLAR_HP
		_pillar_flash[i] = 0.0
		_pillar_roots[i].visible = true
		if _pillar_sprites[i].material != MAT_PIXEL_DISSOLVE:
			_pillar_sprites[i].material = MAT_PIXEL_DISSOLVE
		_pillar_sprites[i].modulate = Color.WHITE
		_pillar_sprites[i].set_instance_shader_parameter(&"dissolve_progress", 0.0)
		_pillar_sprites[i].set_instance_shader_parameter(&"flash_amount", 0.0)
		_set_pillar_collision_enabled(i, true)


func _set_pillar_collision_enabled(idx: int, enabled: bool) -> void:
	if idx < 0 or idx >= _pillar_roots.size():
		return
	if _pillar_blockers[idx] != null:
		_pillar_blockers[idx].set_deferred("disabled", not enabled)
	if _pillar_hurtboxes[idx] != null:
		_pillar_hurtboxes[idx].set_deferred("monitorable", enabled)
	if _pillar_hurtbox_shapes[idx] != null:
		_pillar_hurtbox_shapes[idx].set_deferred("disabled", not enabled)


func _tick_thunder_cliff(delta: float) -> void:
	_strike_spawn_timer -= delta
	if _strike_spawn_timer <= 0.0:
		_strike_spawn_timer = 0.92
		_spawn_lightning_telegraph()

	for i: int in range(_strike_nodes.size()):
		var st: Dictionary = _strike_states[i]
		var phase: int = int(st["phase"])
		if phase == 0:
			continue
		var sn: Node2D = _strike_nodes[i]
		var ring: AnimatedSprite2D = sn.get_node("TelegraphRing") as AnimatedSprite2D
		var bolt: AnimatedSprite2D = sn.get_node("BoltAnim") as AnimatedSprite2D
		var t: float = float(st["timer"]) + delta
		st["timer"] = t
		if phase == 1:
			var p: float = clampf(t / STRIKE_TELEGRAPH_SEC, 0.0, 1.0)
			var rs: float = lerpf(0.45, 0.98, p)
			ring.scale = Vector2(rs, rs * 0.62)
			ring.modulate = Color(0.62, 0.96, 1.0, lerpf(0.35, 0.96, p))
			if t >= STRIKE_TELEGRAPH_SEC:
				st["phase"] = 2
				st["timer"] = 0.0
				ring.visible = false
				bolt.visible = true
				bolt.frame = 0
				bolt.play(&"strike")
				AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Impact", 0.06, -4.5)
				var strike_pos: Vector2 = st["pos"] as Vector2
				if mode == Mode.VAULT_V5_CORE_SHAFT and vault_phase == VaultPhase.FLOOD_CORE:
					for s_idx: int in range(_vault_stake_nodes.size()):
						if not vault_stakes_severed[s_idx] and _vault_stake_nodes[s_idx] != null:
							if _vault_stake_nodes[s_idx].global_position.distance_to(strike_pos) <= 76.0:
								sever_vault_siphon_stake(s_idx)
				if target_player != null and is_instance_valid(target_player):
					var hb: HurtboxComponent = target_player.get_node_or_null("Hurtbox") as HurtboxComponent
					var invuln: bool = hb != null and hb.is_invulnerable()
					if not invuln and target_player.global_position.distance_to(strike_pos) <= STRIKE_RADIUS_PX:
						target_player.apply_trial_stun(0.45 if mode == Mode.VAULT_V5_CORE_SHAFT else 0.55)
						trial_lightning_hit_player.emit(target_player.get_body_center_global())
						if mode == Mode.VAULT_V5_CORE_SHAFT:
							on_player_trial_poise_hit()
		elif phase == 2:
			if t >= 0.42:
				st["phase"] = 0
				sn.visible = false
				bolt.visible = false


func _spawn_lightning_telegraph() -> void:
	var free_idx: int = -1
	for i: int in range(_strike_states.size()):
		if int(_strike_states[i]["phase"]) == 0:
			free_idx = i
			break
	if free_idx == -1 or target_player == null:
		return
	var bounds: Rect2 = get_active_arena_bounds().grow(-28.0)
	var lead: Vector2 = target_player.velocity * 0.34
	var jitter := Vector2(_rng.randf_range(-68.0, 68.0), _rng.randf_range(-48.0, 48.0))
	var raw_pos: Vector2 = target_player.global_position + lead + jitter
	var strike_pos := Vector2(
		clampf(raw_pos.x, bounds.position.x, bounds.end.x),
		clampf(raw_pos.y, bounds.position.y, bounds.end.y)
	)
	var sn: Node2D = _strike_nodes[free_idx]
	var ring: AnimatedSprite2D = sn.get_node("TelegraphRing") as AnimatedSprite2D
	var bolt: AnimatedSprite2D = sn.get_node("BoltAnim") as AnimatedSprite2D
	sn.global_position = strike_pos
	sn.visible = true
	ring.visible = true
	ring.play(&"cyan")
	ring.scale = Vector2(0.45, 0.28)
	bolt.visible = false
	_strike_states[free_idx] = {"phase": 1, "timer": 0.0, "pos": strike_pos}


func _tick_mirror_vault(delta: float) -> void:
	for i: int in range(_pillar_roots.size()):
		if _pillar_flash[i] > 0.0:
			_pillar_flash[i] = maxf(0.0, _pillar_flash[i] - delta * 6.0)
			_pillar_sprites[i].set_instance_shader_parameter(&"flash_amount", _pillar_flash[i])

	_volley_timer -= delta
	if _volley_timer <= 0.0:
		_volley_timer = 0.96
		_fire_mirror_volley()


func _fire_mirror_volley() -> void:
	if target_player == null or not is_instance_valid(target_player):
		return
	var player_pos: Vector2 = target_player.get_body_center_global()
	var pair_offset: int = _volley_step % 2
	_volley_step += 1
	AudioManager.play_sfx_named("fire_bolt", "SFX_Impact", 0.05, -6.5)
	for i: int in range(_turrets.size()):
		var turret: AnimatedSprite2D = _turrets[i]
		if turret == null:
			continue
		var origin: Vector2 = turret.global_position + Vector2(0.0, -14.0)
		var to_p: Vector2 = (player_pos - origin).normalized()
		turret.flip_h = to_p.x < 0.0
		if (i % 2) == pair_offset:
			turret.frame = 0
			turret.play(&"cast")
			for k: int in range(3):
				var spread: float = float(k - 1) * 0.24
				trial_orb_requested.emit(origin, to_p.rotated(spread), 235.0, 12.0)
		else:
			trial_orb_requested.emit(origin, to_p, 210.0, 12.0)


func _on_thunder_spirit_died(_enemy: EnemyBase, _data: EnemyData, _world_pos: Vector2) -> void:
	if mode != Mode.THUNDER_CLIFF or _settled:
		return
	_finish_trial(true, "截杀挟雷星灵 · 获授「%s」！" % _marrow_label())


func _on_pillar_0_hit(_dmg: float, _kb: Vector2, _src: Node) -> void:
	_damage_ice_pillar(0)


func _on_pillar_1_hit(_dmg: float, _kb: Vector2, _src: Node) -> void:
	_damage_ice_pillar(1)


func _on_pillar_2_hit(_dmg: float, _kb: Vector2, _src: Node) -> void:
	_damage_ice_pillar(2)


func _damage_ice_pillar(idx: int) -> void:
	if mode != Mode.MIRROR_VAULT or _settled or idx < 0 or idx >= _pillar_hp.size():
		return
	if _pillar_hp[idx] <= 0:
		return
	_pillar_hp[idx] -= 1
	_pillar_flash[idx] = 0.85
	_pillar_sprites[idx].set_instance_shader_parameter(&"flash_amount", 0.85)
	var ratio: float = float(_pillar_hp[idx]) / float(maxi(1, TimelineBalance.TRIAL_MIRROR_PILLAR_HP))
	_pillar_sprites[idx].modulate = Color(1.0, 1.0, 1.0, lerpf(0.48, 1.0, ratio))
	var shattered: bool = _pillar_hp[idx] <= 0
	if shattered:
		_pillar_roots[idx].visible = false
		_set_pillar_collision_enabled(idx, false)
	trial_pillar_hit.emit(_pillar_roots[idx].global_position + Vector2(0.0, -28.0), shattered)


func _marrow_label() -> String:
	return active_marrow.display_name if active_marrow != null else "淬火星髓"


func _finish_trial(won: bool, summary_text: String) -> void:
	if _settled:
		return
	_settled = true
	var rewarded: MarrowData = active_marrow
	trial_finished.emit(won, rewarded, summary_text)
