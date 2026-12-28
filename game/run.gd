class_name RunDirector
extends Control
## Main run director for Port Noctis (Wisteria Shallows vertical slice).
## Orchestrates the 15:00 -> 00:00 countdown, seeded Tidebeast waves, Region-1 Mini-Boss & Haishi
## Boss
## with 2.5s execution ritual, Beyond-Midnight Primal Altar & Zero's Recall Beacon, Cover-Cliff
## easter egg,
## pooled combat entities, dynamic lantern lighting, D-minor BGM/SFX, and commercial pure-pixel UI.

const TAVERN_SCENE: String = "res://stages/hub/starfall_tavern.tscn"
const WORLD_EVENT_SCENE: PackedScene = preload("res://stages/wisteria_shallows/world_event.tscn")
const STARTING_WEAPON: WeaponData = preload("res://weapons/data/w01_firefly_bolt.tres")
## Clears Player OverheadBarBg (offset_top = -56) from BodyCenter (y = -22): -22 + (-46) = -68
## (bottom -58 < -56).
const PLAYER_OVERHEAD_TEXT_OFFSET: Vector2 = Vector2(0.0, -58.0)

const ENEMY_HYDRA: EnemyData = preload("res://entities/enemies/data/hydra_polyp.tres")
const ENEMY_MOTH: EnemyData = preload("res://entities/enemies/data/phosphor_moth.tres")
const ENEMY_BELL: EnemyData = preload("res://entities/enemies/data/bell_ringer.tres")
const ENEMY_GUARD: EnemyData = preload("res://entities/enemies/data/rust_guard.tres")
const VFX_RUST_GUARD_FRAMES: SpriteFrames = preload(
	"res://entities/enemies/assets/rust_guard/vfx/rust_guard_vfx_frames.tres"
)
const VFX_REWIND_CROSS_FRAMES: SpriteFrames = preload(
	"res://assets/vfx/pixelfx/w13_rewind_cross_frames.tres"
)
const VFX_JUDGEMENT_CROSS_FRAMES: SpriteFrames = preload(
	"res://assets/vfx/pixelfx/w14_judgement_cross_frames.tres"
)
const ENEMY_CLAM: EnemyData = preload("res://entities/enemies/data/pearl_clam.tres")
const ENEMY_HAISHI: EnemyData = preload("res://entities/enemies/data/haishi_boss.tres")
const ENEMY_RAT: EnemyData = preload("res://entities/enemies/data/star_rat.tres")

const MARROW_FROST_DEW: MarrowData = preload("res://upgrades/marrows/m01_frost_dew.tres")
const MARROW_BELL_CRACK: MarrowData = preload("res://upgrades/marrows/m02_bell_crack.tres")
const MARROW_CRIMSON_RESIN: MarrowData = preload("res://upgrades/marrows/m03_crimson_resin.tres")
const MARROW_COLD_AMBER: MarrowData = preload("res://upgrades/marrows/m04_cold_amber.tres")
const MARROW_THUNDER_ARC: MarrowData = preload("res://upgrades/marrows/m05_thunder_arc.tres")
const ACTIVE_TRIAL_MARROWS: Array[MarrowData] = [
	MARROW_THUNDER_ARC,
	MARROW_COLD_AMBER,
]

const MAX_SHADER_LIGHTS: int = 12
const SHADER_PARAM_VIEWPORT_SIZE: StringName = &"viewport_size"
const SHADER_PARAM_LIGHT_COUNT: StringName = &"light_count"
const SHADER_PARAM_LIGHT_POSITIONS: StringName = &"light_positions"
const SHADER_PARAM_LIGHT_RADII: StringName = &"light_radii"
const SHADER_PARAM_LIGHT_STRENGTHS: StringName = &"light_strengths"
const COVER_CLIFF_RADIUS: float = StageBalance.COVER_CLIFF_RADIUS_PX
const COVER_CLIFF_WAIT_SEC: float = StageBalance.COVER_CLIFF_WAIT_SEC

var _remaining_sec: float = GameState.RUN_BASE_DURATION_SEC
var _beyond_midnight: bool = false
var _midnight_cycle: int = 0
var _run_finished: bool = false
var _spawn_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _draft_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _vfx_rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _wave_timer: float = TimelineBalance.FIRST_WAVE_DELAY_SEC
var _elite_timer: float = TimelineBalance.ELITE_FIRST_SPAWN_SEC
var _rat_timer: float = TimelineBalance.RAT_FIRST_SPAWN_SEC
var _event_timer: float = TimelineBalance.FIELD_EVENT_FIRST_SEC
var _beacon_timer: float = TimelineBalance.BEACON_FIRST_MIDNIGHT_SEC

var _miniboss_spawned: bool = false
var _boss_spawned: bool = false
var _boss_defeated: bool = false
var _active_boss: EnemyBase = null
var _primal_altar_spawned: bool = false
var _active_beacon: WorldEventNode = null
var _next_squad_id: int = 1
@warning_ignore("unused_private_class_variable")
var _next_spawn_sector: int = 0
var _next_enemy_serial_id: int = 0
var _next_proj_serial_id: int = 0
var _run_physics_step: int = 0
var _boids_squad_pos_sum: Dictionary = {}
var _boids_squad_vel_sum: Dictionary = {}
var _boids_squad_count: Dictionary = {}

var _pending_draft_queue: Array[StringName] = []
var _active_draft_source: StringName = &"level_up"
var _level_up_delay_active: bool = false
var _pending_boss_victory_choice: bool = false
var _rerolls_left: int = 1
var _cliff_stand_timer: float = 0.0
var _cliff_relic_claimed: bool = false
var _shake_trauma: float = 0.0
var _hitstop_timer: float = 0.0
var _is_extracting: bool = false
var _dying_sequence_active: bool = false
var _is_scene_exiting: bool = false
var _active_pact_mods: Dictionary = {}
var _active_forecast_mods: Dictionary = {}
var _active_outpost_bonuses: Dictionary = {}
var _outpost_support_timer: float = 0.0
var _outpost_midnight_granted: bool = false
var _encounter_ops: RunEncounterOps = RunEncounterOps.new()
var _branch_ops: RunBranchOps = RunBranchOps.new()
var _active_assist_fields: Array[Dictionary] = []
var _pending_martyr_explosions: Array[Dictionary] = []
var _salvage_bar_ref: Control = null
var _greed_incense_timer: float = 0.0
var _yao_q_barrage_timer: float = 0.0
var _calm_dew_armed: bool = false
var _ending_c_hold_sec: float = 0.0
var _ending_c_grace_used: bool = false
var _ending_c_prompted: bool = false
var _field_interact_cd: float = 0.0
var _ending_c_triggered: bool = false
var _ending_b_leviathan_spawned: bool = false

var telemetry_dir_override: String = ""

var _active_enemies: Array[EnemyBase] = []
var _active_projectiles: Array[CombatProjectile] = []
var _active_pickups: Array[PickupItem] = []
var _world_events: Array[WorldEventNode] = []
var _spatial_grid: SpatialGrid = SpatialGrid.new()
var _grid_query_scratch: Array[EnemyBase] = []
@warning_ignore("unused_private_class_variable")
var _proj_hit_scratch: Array[EnemyBase] = []
var _trial_enemy_scratch: Array[EnemyBase] = []
@warning_ignore("unused_private_class_variable")
var _ptr_targets_scratch: Array[Dictionary] = []
@warning_ignore("unused_private_class_variable")
var _ptr_elites_scratch: Array[Dictionary] = []
@warning_ignore("unused_private_class_variable")
var _light_positions_buf: PackedVector2Array = PackedVector2Array()
@warning_ignore("unused_private_class_variable")
var _light_radii_buf: PackedFloat32Array = PackedFloat32Array()
@warning_ignore("unused_private_class_variable")
var _light_strengths_buf: PackedFloat32Array = PackedFloat32Array()
var _enemy_dmg_text_map: Dictionary = {}
var _player_hurtbox_cached: HurtboxComponent = null
var _block_feedback_sec: Dictionary = {}
var _frozen_feedback_sec: Dictionary = {}
var _last_orb_cut_sfx_sec: float = -99.0
var _last_wall_hit_sfx_sec: float = -99.0
@warning_ignore("unused_private_class_variable")
var _last_hit_flesh_sfx_sec: float = -99.0
var _total_cores_earned_run: int = 0
var _enemy_proj_tempo_mult: float = 1.0
var _enemy_proj_tempo_timer: float = 0.0
var _last_boss_victory_name: String = "深潮拟态·海市"
@warning_ignore("unused_private_class_variable")
var _last_boss_victory_id: StringName = &"haishi_boss"
var _enemy_data_cache: Dictionary = {}
@warning_ignore("unused_private_class_variable")
var _hit_vfx_phys_frame: int = -1
@warning_ignore("unused_private_class_variable")
var _hit_vfx_count_in_frame: int = 0
var _death_vfx_phys_frame: int = -1
var _death_poof_count_in_frame: int = 0
var _phosphor_vfx_count_in_frame: int = 0
var _merge_pickup_cursor: int = 0
var _telemetry: RunTelemetry = null
var _balance_hud_refresh_accum: float = 0.0
var _marrow_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _in_pocket_trial: bool = false
var _trial_transitioning: bool = false
@warning_ignore("unused_private_class_variable")
var _saved_world_pos: Vector2 = Vector2.ZERO
@warning_ignore("unused_private_class_variable")
var _saved_firing_disabled: bool = false
var _rift_milestones_spawned: Array[bool] = [false, false]
var _warmup_frames_left: int = 3

@warning_ignore("unused_private_class_variable")
@onready var _world_viewport: SubViewport = $WorldViewportContainer/WorldSubViewport
@onready var _shader_warmup_layer: CanvasLayer = get_node_or_null(
	"WorldViewportContainer/WorldSubViewport/ShaderWarmupLayer"
) as CanvasLayer
@warning_ignore("unused_private_class_variable")
@onready var _world_root: Node2D = $WorldViewportContainer/WorldSubViewport/WorldRoot
@onready var _stage_host: Node2D = $WorldViewportContainer/WorldSubViewport/WorldRoot/StageHost
@onready var _stage: StageFieldBase = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/StageHost/WisteriaShallows
)
@onready var _player: PlayerController = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/Player
)
@onready var _orbit_layer: Node2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/OrbitLayer
)
@onready var _events_layer: Node2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer
)
@onready var _star_wedge_field: StarWedgeField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/StarWedgeField
)
@onready var _echo_bell_field: EchoBellField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EchoBellField
)
@onready var _meteor_rain_field: MeteorRainField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/MeteorRainField
)
@onready var _soul_butterfly_field: SoulButterflyField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/SoulButterflyField
)
@onready var _thunder_spire_field: ThunderSpireField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/ThunderSpireField
)
@onready var _oil_flask_field: OilFlaskField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/OilFlaskField
)
@onready var _hearth_pulse_field: HearthPulseField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/HearthPulseField
)
@onready var _molten_mine_field: MoltenMineField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/MoltenMineField
)
@onready var _tide_halberd_field: TideHalberdField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/TideHalberdField
)
@onready var _tidal_harpoon_field: TidalHarpoonField = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/TidalHarpoonField
)
@onready var _star_prism_beam_field: StarPrismBeamField = (
	get_node_or_null("WorldViewportContainer/WorldSubViewport/WorldRoot/StarPrismBeamField")
	as StarPrismBeamField
)
var _weapon_fields: Dictionary = {}
@onready var _enemy_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EnemyPool
)
@onready var _proj_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/ProjectilePool
)
@onready var _hazard_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/HazardPool
)
@onready var _pickup_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/PickupPool
)
@onready var _star_core_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/StarCorePool
)
@onready var _ftext_pool: ObjectPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/FloatingTextPool
)
@onready var _vfx_pool: PixelVfxPool = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/PixelVfxPool
)
@onready var _weapon_mgr: WeaponManager = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/WeaponManager
)
@onready var _pocket_trial_host: PocketTrialHost = (
	$WorldViewportContainer/WorldSubViewport/PocketTrialHost
)
@onready var _light_rect: ColorRect = (
	$WorldViewportContainer/WorldSubViewport/DynamicLightLayer/DynamicLightOverlay
)

@onready var _hud: BattleHud = $CrispUILayer/BattleHud
@onready var _tutorial_overlay: BattleTutorialOverlay = $CrispUILayer/BattleTutorialOverlay
@onready var _satchel_overlay: BeltSatchelOverlay = $CrispUILayer/BeltSatchelOverlay
@onready var _balance_panel: BalanceTelemetryPanel = $CrispUILayer/BalanceTelemetryPanel
@onready var _level_up_overlay: LevelUpOverlay = $CrispUILayer/LevelUpOverlay
@onready var _run_modal: RunModal = $CrispUILayer/RunModal
@onready var _world_map_overlay: WorldMapOverlay = $CrispUILayer/WorldMapOverlay
@onready var _story_overlay: StoryChronicleOverlay = $CrispUILayer/StoryChronicleOverlay
@onready var _transition_fade: ColorRect = $CrispUILayer/TransitionFade
var _map_footprints_uv: Array[Vector2] = []
var _run_materials_gained: Dictionary = {}
const COLD_OPEN_PHASE_MOVE: int = 0
const COLD_OPEN_PHASE_WAIT_DASH: int = 1
const COLD_OPEN_PHASE_DASH_PROMPT: int = 2
const COLD_OPEN_PHASE_LEVEL_UP: int = 3
const COLD_OPEN_PHASE_MINIBOSS_ENGAGE: int = 4
const COLD_OPEN_PHASE_WAIT_OVERLOAD: int = 5
const COLD_OPEN_PHASE_OVERLOAD_PROMPT: int = 6
const COLD_OPEN_PHASE_MINIBOSS_FINISH: int = 7
const COLD_OPEN_PHASE_RECALL_CLIMAX: int = 8

var _is_cold_open: bool = false
var _cold_open_elapsed: float = 0.0
var _cold_open_phase: int = 0
var _cold_open_phase_sec: float = 0.0
var _cold_open_start_pos: Vector2 = Vector2.ZERO
var _cold_open_dash_done: bool = false
var _cold_open_draft_done: bool = false
var _cold_open_q_fired: bool = false
var _cold_open_slowmo_active: bool = false
var _cold_open_slowmo_scale: float = 1.0
var _cold_open_slowmo_sec: float = 0.0
var _cold_open_dash_wave_spawned: bool = false
var _cold_open_xp_boosted: bool = false
var _cold_open_recall_beat_shown: bool = false
var _cold_open_miniboss: EnemyBase = null
var _cold_open_miniboss_defeated: bool = false
var _g1_prologue_miniboss_spawned: bool = false
var _ebb_flare_armed: bool = false
var _ebb_flare_triggered: bool = false
var _active_quadrant_pois: Dictionary = {}

@onready var _ebb_flare_node: Node2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer/EbbSignalFlare
)
@onready var _tut_stardust_beacon: Node2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer/TutorialStardustBeacon
)
@onready var _tut_stardust_halo: Sprite2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer/TutorialStardustBeacon/BeaconHalo
)
@onready var _tut_stardust_arrow: Sprite2D = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer/TutorialStardustBeacon/BeaconArrow
)
@onready var _ebb_flare_zone: InteractableZone = (
	$WorldViewportContainer/WorldSubViewport/WorldRoot/EventsLayer/EbbSignalFlare/FlareInteract
)

## Deterministic Quadrant PoI Event Variants (2 per quadrant across R1/R2/R3, rolled by run_seed)
const QUADRANT_POI_VARIANTS: Dictionary = {
	"NW": [
		{"id": &"nw_lantern_ambush", "label": "古灯伏潮", "bonus_cores": 30},
		{"id": &"nw_drifting_chest", "label": "漂流残匣", "bonus_cores": 35},
	],
	"NE": [
		{"id": &"ne_tidal_surge", "label": "暗渠涌潮", "bonus_cores": 35},
		{"id": &"ne_bell_echo", "label": "残钟回响", "bonus_cores": 30},
	],
	"SW": [
		{"id": &"sw_oil_seep", "label": "星油渗泉", "bonus_cores": 30},
		{"id": &"sw_sunken_beacon", "label": "旧港残桩", "bonus_cores": 35},
	],
	"SE": [
		{"id": &"se_star_swarm", "label": "星蛾聚群", "bonus_cores": 35},
		{"id": &"se_council_cache", "label": "议会遗箱", "bonus_cores": 40},
	],
}


func _ready() -> void:
	BalanceSync.ensure_core_synced()
	Engine.time_scale = 1.0
	get_tree().paused = false
	if OS.has_feature("movie"):
		OS.low_processor_usage_mode = false
		if OS.get_environment("PN_FOREGROUND_CAPTURE").strip_edges() == "1":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
			DisplayServer.window_move_to_foreground()

	if not bool(GameState.run.get("active", false)):
		GameState.start_new_run(
			GameState.get_selected_region_id(),
			GameState.get_selected_difficulty_id()
		)

	_ensure_active_region_stage()

	_remaining_sec = float(GameState.run.get("remaining_time", GameState.RUN_BASE_DURATION_SEC))
	_beyond_midnight = bool(GameState.run.get("beyond_midnight", false))
	_midnight_cycle = int(GameState.run.get("midnight_cycle", 1 if _beyond_midnight else 0))
	_beacon_timer = TimelineBalance.BEACON_FIRST_MIDNIGHT_SEC
	_rerolls_left = GameState.get_rerolls_per_run()
	_spawn_rng = GameState.create_sub_rng(&"waves")
	_draft_rng = GameState.create_sub_rng(&"draft")
	_vfx_rng = GameState.create_sub_rng(&"vfx")
	_marrow_rng = GameState.create_sub_rng(&"marrow")
	_next_enemy_serial_id = 0
	_next_proj_serial_id = 0
	_run_physics_step = 0
	_rift_milestones_spawned = [false, false]
	if _pocket_trial_host != null:
		if not _pocket_trial_host.vault_finished.is_connected(_on_sunken_vault_finished):
			_pocket_trial_host.vault_finished.connect(_on_sunken_vault_finished)
		var t_spirit: EnemyBase = _pocket_trial_host.get_thunder_spirit()
		if t_spirit != null and not t_spirit.damage_taken.is_connected(_on_enemy_damage_taken):
			t_spirit.damage_taken.connect(_on_enemy_damage_taken)
			t_spirit.blocked_hit.connect(_on_enemy_blocked_hit)
			t_spirit.frozen_hit_deflected.connect(_on_enemy_frozen_deflected)
			t_spirit.marrow_burn_ticked.connect(_on_enemy_marrow_burn_ticked)

	_cliff_relic_claimed = EndgameDirector.has_hidden_relic(&"relic_scratched_emblem")
	_ending_c_grace_used = false
	_ending_c_prompted = false
	_field_interact_cd = 0.0

	if _stage != null and _player != null:
		if _stage.auto_generate_seeded_props:
			_stage.generate_seeded_layout(GameState.create_sub_rng(&"stage_layout"))
		_bind_stage_shrines()
		_player.apply_hub_mode(false)
		var bounds: Rect2 = _stage.get_map_bounds()
		_player.set_camera_limits(
			int(bounds.position.x),
			int(bounds.position.y),
			int(bounds.end.x),
			int(bounds.end.y)
		)
		_player.teleport_to(_stage.get_spawn_position(), true)
		_stage.update_flow_fields(_player.global_position, true)
		if not _player.star_leap_wall_clipped.is_connected(_on_player_star_leap_wall_clipped):
			_player.star_leap_wall_clipped.connect(_on_player_star_leap_wall_clipped)
		if not _player.overload_ended.is_connected(_on_player_overload_ended):
			_player.overload_ended.connect(_on_player_overload_ended)
		if not _player.assist_triggered.is_connected(_on_player_assist_triggered):
			_player.assist_triggered.connect(_on_player_assist_triggered)
		if not _player.space_skill_activated.is_connected(_on_player_space_skill_activated):
			_player.space_skill_activated.connect(_on_player_space_skill_activated)
		if not _player.aland_parry_triggered.is_connected(_on_aland_parry_triggered):
			_player.aland_parry_triggered.connect(_on_aland_parry_triggered)
		_player.midnight_sustain_mult = _get_midnight_heal_mult()
		_player.midnight_xp_mult = _get_midnight_xp_mult()
		var active_rdef: RegionData = ContentRegistry.get_region(StringName(_get_active_region_key()))
		if active_rdef != null:
			_set_ambient_color(active_rdef.ambient_night_color)
		elif _stage.region_data != null:
			_set_ambient_color(_stage.region_data.ambient_night_color)

	var start_w: WeaponData = STARTING_WEAPON
	if _player != null:
		var sel_cid: StringName = StringName(str(GameState.run.get("character_id", "")))
		if sel_cid != &"":
			var reg_c: CharacterData = ContentRegistry.get_character(sel_cid)
			if reg_c != null and _player.character_data != reg_c:
				_player.character_data = reg_c
				_player.reload_meta_stats()
		if _player.character_data != null and _player.character_data.innate_weapon_id != &"":
			var cw: WeaponData = ContentRegistry.get_weapon(_player.character_data.innate_weapon_id)
			if cw != null:
				start_w = cw
		_apply_active_night_pacts()
		_apply_tonight_forecast_and_assist()
	_encounter_ops.reset(
		int(GameState.run.get("run_seed", 1)),
		StringName(_get_active_region_key())
	)
	_salvage_bar_ref = get_node_or_null("CrispUILayer/SalvageMinigameBar") as Control
	if _salvage_bar_ref is SalvageMinigameBar:
		var sbar: SalvageMinigameBar = _salvage_bar_ref as SalvageMinigameBar
		if not sbar.salvage_resolved.is_connected(_on_salvage_resolved):
			sbar.salvage_resolved.connect(_on_salvage_resolved)
	_weapon_mgr.initialize(
		_player, start_w, GameState.create_sub_rng(&"weapons"), _orbit_layer
	)
	if not _weapon_mgr.rerolls_granted.is_connected(_on_weapon_mgr_rerolls_granted):
		_weapon_mgr.rerolls_granted.connect(_on_weapon_mgr_rerolls_granted)
	if not _weapon_mgr.floating_text_requested.is_connected(_on_weapon_mgr_floating_text_requested):
		_weapon_mgr.floating_text_requested.connect(_on_weapon_mgr_floating_text_requested)
	if not _weapon_mgr.graph_vfx_requested.is_connected(_on_weapon_mgr_graph_vfx_requested):
		_weapon_mgr.graph_vfx_requested.connect(_on_weapon_mgr_graph_vfx_requested)
	if not _weapon_mgr.custom_vfx_requested.is_connected(_on_weapon_mgr_custom_vfx_requested):
		_weapon_mgr.custom_vfx_requested.connect(_on_weapon_mgr_custom_vfx_requested)
	if not _weapon_mgr.graph_shake_requested.is_connected(_on_weapon_mgr_graph_shake_requested):
		_weapon_mgr.graph_shake_requested.connect(_on_weapon_mgr_graph_shake_requested)
	if not _weapon_mgr.synergy_activated.is_connected(_on_weapon_synergy_activated):
		_weapon_mgr.synergy_activated.connect(_on_weapon_synergy_activated)
	if not _weapon_mgr.star_prism_beam_requested.is_connected(_on_star_prism_beam_requested):
		_weapon_mgr.star_prism_beam_requested.connect(_on_star_prism_beam_requested)
	if _ebb_flare_zone != null and not _ebb_flare_zone.interacted.is_connected(_on_ebb_signal_flare_interacted):
		_ebb_flare_zone.interacted.connect(_on_ebb_signal_flare_interacted)
	_roll_quadrant_poi_variants()
	_sync_bay_fog_overlay()
	_spatial_grid.bind_enemy_source(_active_enemies)
	_weapon_mgr.bind_projectiles_ref(_active_projectiles)
	_weapon_mgr.bind_spatial_grid(_spatial_grid)
	_weapon_mgr.bind_stage_ref(_stage)
	if _player != null:
		_player_hurtbox_cached = _player.get_node_or_null("Hurtbox") as HurtboxComponent
	if _thunder_spire_field != null:
		_weapon_mgr.bind_thunder_spire_field(_thunder_spire_field)
		_thunder_spire_field.bind_spatial_grid(_spatial_grid)
	if _star_wedge_field != null:
		_star_wedge_field.stage_ref = _stage
		_star_wedge_field.bind_spatial_grid(_spatial_grid)
		if _player != null:
			_star_wedge_field.bind_combat_context(_player.stats, _weapon_mgr.rng)
	if _oil_flask_field != null:
		_oil_flask_field.stage_ref = _stage
		_oil_flask_field.bind_spatial_grid(_spatial_grid)
		_weapon_mgr.bind_oil_flask_field(_oil_flask_field)
	if _meteor_rain_field != null:
		_meteor_rain_field.stage_ref = _stage
		_meteor_rain_field.bind_spatial_grid(_spatial_grid)
	if _echo_bell_field != null:
		_echo_bell_field.bind_projectiles_ref(_active_projectiles)
		_echo_bell_field.bind_spatial_grid(_spatial_grid)
	if _soul_butterfly_field != null:
		_soul_butterfly_field.bind_player(_player)
		_soul_butterfly_field.bind_spatial_grid(_spatial_grid)
	if _star_prism_beam_field != null:
		_star_prism_beam_field.bind_spatial_grid(_spatial_grid)
	_register_unified_weapon_fields()
	_hud.bind_run_context(_player, _weapon_mgr)
	if GameState.pending_cold_open_run:
		GameState.pending_cold_open_run = false
		_start_cold_open_skirmish()
	_hud.update_energy(_player.current_energy, PlayerController.MAX_ENERGY_BARS)
	_hud.update_xp(_player.current_xp, _player.xp_to_next_level, _player.level)
	_hud.update_clock(_remaining_sec, _beyond_midnight, 0, 0)
	var battle_goal: String = HubQuestDirector.get_battle_objective_text(_get_active_region_key())
	if not _is_cold_open and not battle_goal.is_empty():
		_hud.show_alert(&"gold", battle_goal, 5.2)

	EventBus.player_leveled_up.connect(_on_player_leveled_up)
	if (
		DisplayServer.get_name() != "headless"
		and not RenderingServer.frame_pre_draw.is_connected(_on_frame_pre_draw)
	):
		RenderingServer.frame_pre_draw.connect(_on_frame_pre_draw)
	var active_reg_str: String = String(_get_active_region_key())
	var initial_bgm: String = "midnight" if _beyond_midnight else "battle"
	if not _beyond_midnight:
		if active_reg_str.begins_with("r1b_") or active_reg_str.begins_with("r1c_"):
			initial_bgm = "branch_r1"
		elif active_reg_str.begins_with("r2b_") or active_reg_str.begins_with("r2c_"):
			initial_bgm = "branch_r2"
		elif active_reg_str.begins_with("r3b_") or active_reg_str.begins_with("r3c_"):
			initial_bgm = "branch_r3"
	var curtain_reveal: bool = GameState.consume_curtain_controls_reveal()
	var from_tavern_gate: bool = (
		GameState.consume_pending_gate_transition() or AudioManager.is_bgm_fading_out()
	)
	if from_tavern_gate:
		_weapon_mgr.transition_locked = true
		AudioManager.play_bgm_named(initial_bgm, -5.0, 1.35, 0.30)
		if _player != null:
			_player.prepare_for_arrival()
		if curtain_reveal:
			if _transition_fade != null:
				_transition_fade.visible = false
		else:
			_play_entrance_fade(true)
	else:
		AudioManager.play_bgm_named(initial_bgm, -5.0, 0.9, 0.0)
		if _transition_fade != null:
			_transition_fade.visible = false

	if OS.is_debug_build():
		_telemetry = RunTelemetry.new()
		_telemetry.start_session(GameState.run, GameState.meta)
		if _player != null:
			var hc: HealthComponent = _player.get_health_component()
			if hc != null:
				hc.damaged.connect(_on_telemetry_player_damaged)
				hc.healed.connect(_on_telemetry_player_healed)

	# Prewarm all active-region EnemyData & pack shared RGBA8 atlas before wave 1 (zero mid-run load()
	# freezes!)
	_prewarm_active_region_enemies()

	# Seed opening world landmark + outer-perimeter vanguard squads marching in cleanly
	_spawn_opening_landmarks()
	_spawn_opening_vanguard_squads()
	_spatial_grid.rebuild(_active_enemies)
	_update_dynamic_lights()
	if _telemetry != null:
		_telemetry.tick_periodic_sample(0.0, _active_enemies.size())
	if _balance_panel != null and OS.get_environment("DEVLOG_BALANCE_HUD").strip_edges() == "1":
		set_balance_panel_visible(true)


func _play_entrance_fade(trigger_player_arrival: bool = false) -> void:
	if _transition_fade == null:
		if trigger_player_arrival and _player != null:
			_player.play_arrive_warp_in(_on_player_arrival_finished, true)
		return
	_transition_fade.visible = true
	_transition_fade.modulate.a = 1.0
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("mode", GameState.transition_screen_mode)
		tmat.set_shader_parameter("invert_dir", 1.0)
		tmat.set_shader_parameter("progress", 1.0)
		tmat.set_shader_parameter("center_uv", Vector2(0.5, 0.5))
	_run_entrance_reveal_after_settle(trigger_player_arrival)


func _run_entrance_reveal_after_settle(trigger_player_arrival: bool) -> void:
	await GameState.await_frames_settled(2, 10, 0.035)
	if not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_method(
		_set_entrance_transition_progress, 1.0, 0.0, 0.44
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_hide_transition_fade).set_delay(0.44)
	if trigger_player_arrival and _player != null:
		# Start arrival warp-in after the diamond-grid curtain has cleared screen center
		tween.tween_callback(_start_player_arrival_warp_in).set_delay(0.22)


func _start_player_arrival_warp_in() -> void:
	if is_inside_tree() and _player != null:
		_player.play_arrive_warp_in(_on_player_arrival_finished, true)


func _set_entrance_transition_progress(val: float) -> void:
	if _transition_fade == null:
		return
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("progress", val)


func _hide_transition_fade() -> void:
	if _transition_fade != null:
		_transition_fade.visible = false


func _on_player_arrival_finished() -> void:
	if _weapon_mgr != null:
		_weapon_mgr.transition_locked = false
	if _vfx_pool != null and _player != null:
		_vfx_pool.emit_warm_burst(_player.get_body_center_global())


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	PickupItem.tutorial_stardust_highlight = false
	if RenderingServer.frame_pre_draw.is_connected(_on_frame_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_frame_pre_draw)
	if EventBus.player_leveled_up.is_connected(_on_player_leveled_up):
		EventBus.player_leveled_up.disconnect(_on_player_leveled_up)


func _on_frame_pre_draw() -> void:
	if is_inside_tree():
		_update_dynamic_lights()


func _input(event: InputEvent) -> void:
	if _run_finished or _is_extracting or _dying_sequence_active:
		return
	if event.is_action_pressed("toggle_world_map"):
		if _level_up_overlay.visible or _run_modal.visible:
			return
		get_viewport().set_input_as_handled()
		_toggle_world_map_overlay()
		return
	if event.is_action_pressed("toggle_balance_hud"):
		get_viewport().set_input_as_handled()
		set_balance_panel_visible(not is_balance_panel_visible())
		return
	if event.is_action_pressed("pause"):
		if _world_map_overlay != null and _world_map_overlay.visible:
			get_viewport().set_input_as_handled()
			_on_world_map_closed()
			return
		if _level_up_overlay.visible:
			return
		get_viewport().set_input_as_handled()
		_toggle_pause_modal()


func _toggle_world_map_overlay() -> void:
	if _world_map_overlay == null:
		return
	if _world_map_overlay.visible:
		_on_world_map_closed()
		return
	if _balance_panel != null:
		_balance_panel.visible = false
	var rid: StringName = StringName(_get_active_region_key())
	var bounds: Rect2 = _stage.get_map_bounds() if _stage != null else Rect2(0, 0, 2880, 2112)
	var p_pos: Vector2 = _player.global_position if _player != null else bounds.get_center()
	var p_uv: Vector2 = _world_map_overlay.compute_world_to_map_uv(p_pos, bounds)
	if _map_footprints_uv.is_empty() or _map_footprints_uv[-1].distance_to(p_uv) > 0.012:
		_map_footprints_uv.append(p_uv)
		if _map_footprints_uv.size() > 64:
			_map_footprints_uv.pop_front()
	get_tree().paused = true
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	var saved_fog: String = GameState.get_map_fog_b64("east_sea")
	if not saved_fog.is_empty():
		_world_map_overlay.import_fog_base64(saved_fog)
	_world_map_overlay.sync_mechanism_states(GameState.get_all_mechanism_states())
	_world_map_overlay.open_map(rid, p_uv, false, _map_footprints_uv)
	GameState.set_map_fog_b64(_world_map_overlay.export_fog_base64(), "east_sea")


func _on_world_map_closed() -> void:
	if _world_map_overlay == null or not _world_map_overlay.visible:
		return
	GameState.set_map_fog_b64(_world_map_overlay.export_fog_base64(), "east_sea")
	_world_map_overlay.visible = false
	AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
	if not _level_up_overlay.visible and not _run_modal.visible and not _run_finished:
		get_tree().paused = false


func set_balance_panel_visible(show_panel: bool) -> void:
	if _balance_panel == null:
		return
	_balance_panel.visible = show_panel
	if show_panel:
		_refresh_balance_panel()


func is_balance_panel_visible() -> bool:
	return _balance_panel != null and _balance_panel.visible


func get_balance_telemetry_snapshot() -> Dictionary:
	if _telemetry == null:
		return {}
	return _telemetry.get_live_snapshot(
		_get_total_elapsed_sec(),
		_active_enemies.size(),
		_get_current_active_enemy_cap()
	)


func _refresh_balance_panel() -> void:
	if _balance_panel == null or not _balance_panel.visible or _telemetry == null:
		return
	_balance_panel.update_snapshot(get_balance_telemetry_snapshot())


func _get_current_active_enemy_cap() -> int:
	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	var progress: float = clampf(elapsed / GameState.RUN_BASE_DURATION_SEC, 0.0, 1.0)
	var base_cap: float = lerpf(
		TimelineBalance.ACTIVE_ENEMY_CAP_START,
		TimelineBalance.ACTIVE_ENEMY_CAP_END,
		progress
	)
	var scaled: int = int(round(base_cap * _get_effective_difficulty_scale(elapsed)))
	return mini(TimelineBalance.ACTIVE_ENEMY_CAP_HARD, maxi(1, scaled))


func _process(delta: float) -> void:
	if _warmup_frames_left > 0:
		_warmup_frames_left -= 1
		if _warmup_frames_left <= 0 and _shader_warmup_layer != null:
			_shader_warmup_layer.visible = false
			_shader_warmup_layer.process_mode = Node.PROCESS_MODE_DISABLED

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta / maxf(Engine.time_scale, 0.05)
		if _hitstop_timer <= 0.0:
			Engine.time_scale = _cold_open_slowmo_scale if _cold_open_slowmo_active else 1.0

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.8)
		if Settings.screen_shake and _player != null:
			var mag: float = _shake_trauma * _shake_trauma * 9.0
			if mag >= 0.85:
				_player.set_camera_offset(Vector2(
					roundf(_vfx_rng.randf_range(-mag, mag)),
					roundf(_vfx_rng.randf_range(-mag, mag))
				))
			else:
				_player.set_camera_offset(Vector2.ZERO)
		elif _player != null:
			_player.set_camera_offset(Vector2.ZERO)
	elif _player != null:
		_player.set_camera_offset(Vector2.ZERO)

	if (
		not get_tree().paused
		and not _run_finished
		and not _is_extracting
		and not _dying_sequence_active
	):
		if _in_pocket_trial and _pocket_trial_host != null:
			_hud.update_trial_banner(_pocket_trial_host.get_hud_status())
			if _world_viewport != null and _player != null:
				var tf: Transform2D = _world_viewport.get_canvas_transform()
				var vp_sz: Vector2 = Vector2(_world_viewport.size)
				if vp_sz.x < 320.0 or vp_sz.y < 240.0:
					vp_sz = Vector2(1280.0, 720.0)
				var vis_r := Rect2(Vector2(24.0, 24.0), vp_sz - Vector2(48.0, 48.0))
				var p_sp: Vector2 = tf * _player.get_body_center_global()
				_hud.update_offscreen_pointers(
					_pocket_trial_host.get_offscreen_pointer_entries(tf, vis_r, p_sp, vp_sz)
				)
			else:
				_hud.update_offscreen_pointers([])
		else:
			_tick_run_clock(delta)
			_tick_cold_open_and_r1_prologue(delta)
			_tick_spawners(delta)
			_tick_cover_cliff_easter_egg(delta)
			_tick_field_story_interactables(delta)
			_update_boss_hud()
			_update_event_pointer()
			if _telemetry != null:
				_telemetry.tick_periodic_sample(_get_total_elapsed_sec(), _active_enemies.size())
				for evt: WorldEventNode in _world_events:
					if is_instance_valid(evt) and evt.progress_sec > 0.15:
						_telemetry.record_world_event_participated(evt.get_instance_id())
				if _balance_panel != null and _balance_panel.visible:
					_balance_hud_refresh_accum += delta
					if _balance_hud_refresh_accum >= 0.10:
						_balance_hud_refresh_accum = 0.0
						_refresh_balance_panel()
	if DisplayServer.get_name() == "headless":
		_update_dynamic_lights()


func _physics_process(delta: float) -> void:
	if get_tree().paused or _run_finished or _player == null:
		return
	_run_physics_step += 1
	if _weapon_mgr != null:
		_weapon_mgr.action_runner.advance_frame_if_needed(_run_physics_step)
	if _enemy_proj_tempo_timer > 0.0:
		_enemy_proj_tempo_timer = maxf(0.0, _enemy_proj_tempo_timer - delta)
		if _enemy_proj_tempo_timer <= 0.0:
			_enemy_proj_tempo_mult = 1.0
	if _in_pocket_trial:
		_trial_enemy_scratch.clear()
		if _pocket_trial_host != null:
			var t_sp: EnemyBase = _pocket_trial_host.get_thunder_spirit()
			if t_sp != null and is_instance_valid(t_sp) and t_sp.visible:
				_trial_enemy_scratch.append(t_sp)
		_spatial_grid.rebuild(_trial_enemy_scratch)
		_step_active_projectiles(delta)
		return

	var player_pos: Vector2 = _player.global_position
	var pf: int = _run_physics_step
	var use_lod: bool = _active_enemies.size() > 110
	if (pf % 6) == 0:
		var anim_rect: Rect2 = _get_camera_world_rect().grow(160.0)
		for enemy: EnemyBase in _active_enemies:
			if enemy != null and is_instance_valid(enemy) and enemy.visible:
				enemy.set_in_anim_view(anim_rect.has_point(enemy.global_position))
				enemy.set_horde_ai_lod(use_lod)

	_spatial_grid.rebuild(_active_enemies)
	var grid_cnt: int = _spatial_grid.get_count()
	if grid_cnt > 0:
		var boids_mod: int = 4 if grid_cnt > 140 else 2
		if (pf % boids_mod) == 0:
			_spatial_grid.compute_boids_and_squads(
				player_pos,
				_boids_squad_pos_sum,
				_boids_squad_vel_sum,
				_boids_squad_count
			)
		var pbd_passes: int = 1 if grid_cnt > 140 else 2
		_spatial_grid.resolve_pbd_separation(pbd_passes, _stage, player_pos, 18.0)
		_apply_lamp_safe_island_repulsion(delta)
	_step_active_projectiles(delta)
	_step_active_pickups(delta, player_pos, _player.stats.get_pickup_radius())
	_tick_character_abilities(delta)
	_tick_wave1_systems(delta, player_pos)


func _update_enemy_boids_steering(player_pos: Vector2) -> void:
	_spatial_grid.rebuild(_active_enemies)
	if _spatial_grid.get_count() == 0:
		return
	_spatial_grid.compute_boids_and_squads(
		player_pos,
		_boids_squad_pos_sum,
		_boids_squad_vel_sum,
		_boids_squad_count
	)
	_spatial_grid.resolve_pbd_separation(2, _stage, player_pos, 18.0)


func _step_active_pickups(delta: float, player_pos: Vector2, magnet_r: float) -> void:
	var pk_n: int = _active_pickups.size()
	if pk_n == 0:
		return
	var magnet_r_sq: float = magnet_r * magnet_r
	var pf_parity: int = _run_physics_step & 1
	var half_rate_idle: bool = pk_n > 120
	var idx: int = pk_n - 1
	while idx >= 0:
		var item: PickupItem = _active_pickups[idx]
		if item == null or not is_instance_valid(item) or not item.visible:
			idx -= 1
			continue
		if item.is_magnetized():
			item.step_pickup(delta)
		elif not half_rate_idle or ((idx & 1) == pf_parity):
			if item.global_position.distance_squared_to(player_pos) <= magnet_r_sq:
				item.start_magnet(_player)
				item.step_pickup(delta)
			else:
				item.step_pickup(delta * 2.0 if half_rate_idle else delta)
		idx -= 1


func _step_active_projectiles(delta: float) -> void:
	RunCombatOps._step_active_projectiles(self, delta)


func _get_active_trial_marrows() -> Array[MarrowData]:
	var pool: Array[MarrowData] = ACTIVE_TRIAL_MARROWS.duplicate()
	for m: MarrowData in ContentRegistry.get_all_marrows():
		if (
			m != null
			and ContentRegistry.get_provenance(&"marrow", m.marrow_id) != ContentRegistry.Provenance.VANILLA
		):
			if not pool.has(m):
				pool.append(m)
	return pool


func _tick_run_clock(delta: float) -> void:
	if not _beyond_midnight:
		_remaining_sec = maxf(0.0, _remaining_sec - delta)
		GameState.run["remaining_time"] = _remaining_sec
		for r_i: int in range(
			mini(_rift_milestones_spawned.size(), TimelineBalance.ECHO_RIFT_SPAWN_REMAINING_SECS.size())
		):
			if (
				not _rift_milestones_spawned[r_i]
				and _remaining_sec <= TimelineBalance.ECHO_RIFT_SPAWN_REMAINING_SECS[r_i]
			):
				_rift_milestones_spawned[r_i] = true
				var m_pool: Array[MarrowData] = _get_active_trial_marrows()
				var pick_m: MarrowData = m_pool[r_i % m_pool.size()]
				spawn_echo_rift(pick_m, _pick_ring_spawn_pos(240.0, 380.0))
		if not _miniboss_spawned and _remaining_sec <= TimelineBalance.MINIBOSS_SPAWN_REMAINING_SEC:
			_spawn_miniboss()
		if not _boss_spawned and _remaining_sec <= GameState.BOSS_SPAWN_REMAINING_SEC:
			_spawn_region_boss()
		if _remaining_sec <= 0.0:
			_enter_beyond_midnight()
	else:
		var m_elapsed: float = float(GameState.run.get("midnight_elapsed", 0.0)) + delta
		GameState.run["midnight_elapsed"] = m_elapsed
		if _player != null:
			_player.midnight_sustain_mult = _get_midnight_heal_mult()
			_player.midnight_xp_mult = _get_midnight_xp_mult()
		if _active_beacon == null or not is_instance_valid(_active_beacon):
			_active_beacon = null
			_beacon_timer -= delta
			if _beacon_timer <= 0.0:
				var prev_done: int = int(GameState.run.get("completed_midnight_cycles", 0))
				GameState.run["completed_midnight_cycles"] = maxi(prev_done, _midnight_cycle)
				_spawn_recall_beacon()

	_hud.update_clock(
		_remaining_sec,
		_beyond_midnight,
		int(GameState.run.get("kills", 0)),
		int(GameState.run.get("collected_star_cores", 0))
	)


func _enter_beyond_midnight() -> void:
	_beyond_midnight = true
	_midnight_cycle = 1
	GameState.run["beyond_midnight"] = true
	GameState.run["midnight_cycle"] = 1
	_beacon_timer = TimelineBalance.BEACON_FIRST_MIDNIGHT_SEC
	EventBus.midnight_crossed.emit()
	AudioManager.play_bgm_named("midnight", -4.2, 1.25)
	if _player != null:
		_player.midnight_sustain_mult = _get_midnight_heal_mult()
		_player.midnight_xp_mult = _get_midnight_xp_mult()
	if _weapon_mgr != null:
		_weapon_mgr.sync_a08_cores(_total_cores_earned_run, true)
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_MIDNIGHT, {"player": _player, "is_midnight": true}
		)
	var d_mult: float = _get_midnight_enemy_dmg_scale(1.0)
	var s_mult: float = _get_midnight_enemy_speed_scale()
	var kb_add: float = _get_midnight_bonus_kb_resist()
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible:
			enemy.apply_midnight_escalation(
				d_mult, s_mult, kb_add, MonsterBalance.MIDNIGHT_ENRAGED_HP_MULT
			)
	for evt: WorldEventNode in _world_events:
		if is_instance_valid(evt) and evt.kind == WorldEventNode.Kind.LAMP_POST:
			evt.allow_lamp_extraction = false
	_add_trauma(0.55)
	_hud.show_alert(
		&"danger",
		"00:00 跨过午夜！第 1 重暗潮降临（星核 ×%.2f · 03:00 后开启归港信标）"
		% _get_midnight_reward_mult(),
		4.8
	)
	if not _primal_altar_spawned and bool(GameState.meta.get("post_ending_a", false)):
		_primal_altar_spawned = true
		var pos: Vector2 = _clamp_to_stage(_player.global_position + Vector2(340.0, -200.0))
		_spawn_world_event(WorldEventNode.Kind.PRIMAL_ALTAR, pos)


func _on_beacon_expired(evt: WorldEventNode) -> void:
	if evt == _active_beacon:
		_active_beacon = null
	if _run_finished:
		return
	var prev_done: int = int(GameState.run.get("completed_midnight_cycles", 0))
	GameState.run["completed_midnight_cycles"] = maxi(prev_done, _midnight_cycle)
	_midnight_cycle = maxi(1, _midnight_cycle) + 1
	GameState.run["midnight_cycle"] = _midnight_cycle
	_beacon_timer = TimelineBalance.BEACON_INTERVAL_SEC
	if _player != null:
		_player.midnight_sustain_mult = _get_midnight_heal_mult()
		_player.midnight_xp_mult = _get_midnight_xp_mult()
	if _weapon_mgr != null:
		_weapon_mgr.sync_a08_cores(_total_cores_earned_run, true)
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_MIDNIGHT, {"player": _player, "is_midnight": true}
		)
	var d_mult: float = _get_midnight_enemy_dmg_scale(1.0)
	var s_mult: float = _get_midnight_enemy_speed_scale()
	var kb_add: float = _get_midnight_bonus_kb_resist()
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible:
			enemy.apply_midnight_escalation(
				d_mult, s_mult, kb_add, TimelineBalance.MIDNIGHT_CYCLE_HP_STEP
			)
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 0.5)
	_add_trauma(0.46)
	_hud.show_alert(
		&"danger",
		"归港信标闭合！第 %d 重暗潮来袭（星核 ×%.2f · 再守 03:00 开启信标）"
		% [_midnight_cycle, _get_midnight_reward_mult()],
		4.8
	)


func _tick_spawners(delta: float) -> void:
	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	var progress: float = clampf(elapsed / GameState.RUN_BASE_DURATION_SEC, 0.0, 1.0)
	var diff_mult: float = _get_effective_difficulty_scale(elapsed)
	var eff_c: float = _get_midnight_effective_cycle()

	var enrage_interval_mult: float = 1.0
	if _beyond_midnight:
		var spawn_boost: float = minf(
			TimelineBalance.MIDNIGHT_SPAWN_RATE_MULT_CAP,
			1.06 + TimelineBalance.MIDNIGHT_CYCLE_SPAWN_RATE_ADD * eff_c
		)
		enrage_interval_mult = TimelineBalance.WAVE_MIDNIGHT_INTERVAL_MULT / maxf(spawn_boost, 0.5)
	var f_start: float = 1.0 / maxf(TimelineBalance.WAVE_INTERVAL_START_SEC, 0.2)
	var f_end: float = 1.0 / maxf(TimelineBalance.WAVE_INTERVAL_END_SEC, 0.2)
	var base_freq: float = lerpf(f_start, f_end, pow(progress, TimelineBalance.WAVE_PROGRESS_EXP))
	var interval: float = (1.0 / maxf(base_freq, 0.1)) * enrage_interval_mult
	var base_cap: float = lerpf(
		TimelineBalance.ACTIVE_ENEMY_CAP_START, TimelineBalance.ACTIVE_ENEMY_CAP_END, progress
	) * diff_mult * (1.15 if _beyond_midnight else 1.0)
	var max_engaged: int = mini(TimelineBalance.ACTIVE_ENEMY_CAP_HARD, int(round(base_cap)))
	var cluster_count: int = mini(
		TimelineBalance.CLUSTER_SIZE_MAX,
		maxi(
			TimelineBalance.CLUSTER_SIZE_MIN,
			int(round(lerpf(
				TimelineBalance.CLUSTER_SIZE_START,
				TimelineBalance.CLUSTER_SIZE_END,
				pow(progress, TimelineBalance.CLUSTER_PROGRESS_EXP)
			)))
		)
	)

	var engaged_count: int = 0
	var approaching_count: int = 0
	var ex_inv: float = 1.0 / maxf(TimelineBalance.SPAWN_ENGAGE_RADIUS_X_PX, 1.0)
	var ey_inv: float = 1.0 / maxf(TimelineBalance.SPAWN_ENGAGE_RADIUS_Y_PX, 1.0)
	var p_pos: Vector2 = _player.global_position if _player != null else Vector2.ZERO
	for enemy: EnemyBase in _active_enemies:
		if not is_instance_valid(enemy) or not enemy.visible:
			continue
		var rel_e: Vector2 = enemy.global_position - p_pos
		var ex_n: float = rel_e.x * ex_inv
		var ey_n: float = rel_e.y * ey_inv
		if ex_n * ex_n + ey_n * ey_n <= 1.0:
			engaged_count += 1
		else:
			approaching_count += 1

	# Travel-time lead pipeline: dispatch outer-perimeter squads ahead of arrival so pressure never
	# gaps
	var avg_spd: float = 75.0 * _get_midnight_enemy_speed_scale()
	var travel_sec: float = 250.0 / maxf(avg_spd, 40.0)
	var pipeline_target: int = mini(
		TimelineBalance.SPAWN_PIPELINE_MAX_BUFFER,
		maxi(cluster_count, int(ceil((float(cluster_count) / maxf(interval, 0.35)) * travel_sec)))
	)
	var wave_hard_cap: int = maxi(
		16,
		TimelineBalance.ACTIVE_ENEMY_CAP_HARD - TimelineBalance.WAVE_SPAWN_MINION_RESERVE
	)
	var total_cap: int = mini(wave_hard_cap, max_engaged + pipeline_target)
	var wave_dt: float = delta
	if engaged_count < int(float(max_engaged) * 0.55) and approaching_count < pipeline_target:
		wave_dt = delta * 1.85

	_wave_timer -= wave_dt
	if _wave_timer <= 0.0:
		_wave_timer = interval
		if _active_enemies.size() < total_cap:
			_spawn_wave_cluster(cluster_count)

	_elite_timer -= delta
	if _elite_timer <= 0.0:
		var max_active_elites: int = TimelineBalance.MAX_ACTIVE_ELITES_NORMAL
		if _beyond_midnight:
			max_active_elites = mini(
				TimelineBalance.MIDNIGHT_MAX_ACTIVE_ELITES_CAP,
				TimelineBalance.MAX_ACTIVE_ELITES_MIDNIGHT
				+ int(floorf(float(maxi(1, _midnight_cycle) - 1) * 0.5))
			)
		var active_elites: int = _count_active_elites()
		if active_elites < max_active_elites:
			if _beyond_midnight:
				_elite_timer = maxf(
					TimelineBalance.MIDNIGHT_ELITE_INTERVAL_MIN_SEC,
					TimelineBalance.ELITE_INTERVAL_MIDNIGHT_SEC
					- TimelineBalance.MIDNIGHT_CYCLE_ELITE_INTERVAL_DROP * eff_c
				)
			elif elapsed >= TimelineBalance.ELITE_LATE_SWITCH_SEC:
				_elite_timer = TimelineBalance.ELITE_INTERVAL_LATE_SEC
			else:
				_elite_timer = TimelineBalance.ELITE_INTERVAL_SEC
			var elite_data: EnemyData = _pick_region_elite_data()
			_spawn_single_enemy(
				elite_data,
				_pick_outer_perimeter_spawn_pos(64.0, 128.0, elite_data.foot_radius)
			)
			_hud.show_alert(&"danger", "精英潮兽现身：%s" % elite_data.display_name, 3.2)
		else:
			_elite_timer = TimelineBalance.ELITE_RETRY_WHEN_CAPPED_SEC

	_rat_timer -= delta
	if _rat_timer <= 0.0:
		_rat_timer = TimelineBalance.RAT_INTERVAL_SEC
		_spawn_single_enemy(
			ENEMY_RAT,
			_pick_outer_perimeter_spawn_pos(36.0, 76.0, ENEMY_RAT.foot_radius)
		)
		_hud.show_alert(&"gold", "窃星潮鼠窜出！趁它遁地前截击", 3.2)

	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = TimelineBalance.FIELD_EVENT_INTERVAL_SEC
		_spawn_random_field_event()


func _spawn_opening_landmarks() -> void:
	var base: Vector2 = _player.global_position
	_spawn_world_event(WorldEventNode.Kind.LAMP_POST, _clamp_to_stage(base + Vector2(260.0, -210.0)))


func _spawn_opening_vanguard_squads() -> void:
	var half_a: int = maxi(2, int(floorf(float(TimelineBalance.OPENING_CLUSTER_COUNT) * 0.5)))
	var half_b: int = maxi(2, TimelineBalance.OPENING_CLUSTER_COUNT - half_a)
	_spawn_wave_cluster(half_a, 46.0, 82.0)
	_spawn_wave_cluster(half_b, 54.0, 92.0)


func _spawn_random_field_event() -> void:
	var roll: float = _spawn_rng.randf()
	var pos: Vector2 = _pick_ring_spawn_pos(280.0, 460.0)
	if roll < TimelineBalance.FIELD_EVENT_LAMP_PROB:
		_spawn_world_event(WorldEventNode.Kind.LAMP_POST, pos)
		_hud.show_alert(&"info", "附近发现熄灭的旧港星火台", 2.8)
	else:
		_spawn_world_event(
			WorldEventNode.Kind.STARFIRE_SWARM, pos, (_player.global_position - pos).normalized()
		)
		_hud.show_alert(&"info", "星萤洄游群正掠过浅滩", 2.8)


func _spawn_recall_beacon() -> void:
	var pos: Vector2 = _pick_ring_spawn_pos(240.0, 400.0)
	_active_beacon = _spawn_world_event(WorldEventNode.Kind.RECALL_BEACON, pos)
	AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.0, -4.5)
	EventBus.recall_beacon_spawned.emit(pos)
	_hud.show_alert(
		&"gold",
		"零号归港信标已降临，踏入星阵引导即可撤离归港！",
		4.2
	)


func spawn_echo_rift(
	marrow: MarrowData = null, custom_pos: Vector2 = Vector2(-99999.0, -99999.0)
) -> WorldEventNode:
	var chosen_marrow: MarrowData = marrow
	if chosen_marrow == null:
		var m_pool2: Array[MarrowData] = _get_active_trial_marrows()
		chosen_marrow = m_pool2[_spawn_rng.randi_range(0, m_pool2.size() - 1)]
	var pos: Vector2 = (
		_pick_ring_spawn_pos(220.0, 360.0)
		if custom_pos.x < -50000.0
		else _clamp_to_stage(custom_pos)
	)
	var evt: WorldEventNode = _spawn_world_event(WorldEventNode.Kind.ECHO_RIFT, pos)
	evt.set_rift_marrow(chosen_marrow)
	AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.04, -5.0)
	_hud.show_alert(
		&"gold",
		"星忆裂隙阵浮现！踏入试炼可夺「%s」（存在失败风险）" % chosen_marrow.display_name,
		4.0
	)
	return evt


func _spawn_world_event(
	kind: int, world_pos: Vector2, drift_dir: Vector2 = Vector2.ZERO
) -> WorldEventNode:
	var safe_pos: Vector2 = world_pos
	if not _in_pocket_trial and _stage != null:
		safe_pos = _stage.find_clear_point(world_pos, 84.0, true)
	var evt: WorldEventNode = WORLD_EVENT_SCENE.instantiate() as WorldEventNode
	_events_layer.add_child(evt)
	evt.setup(kind, safe_pos, _player, drift_dir)
	if kind == WorldEventNode.Kind.LAMP_POST:
		evt.allow_lamp_extraction = not _beyond_midnight
	evt.event_completed.connect(_on_world_event_completed)
	evt.lamp_extraction_completed.connect(_on_lamp_extraction_completed)
	evt.beacon_expired.connect(_on_beacon_expired)
	evt.brazier_wisp_absorbed.connect(_on_brazier_wisp_absorbed)
	evt.reliquary_burst_peak.connect(_on_reliquary_burst_peak)
	evt.reliquary_draft_ready.connect(_on_reliquary_draft_ready)
	evt.rift_triggered.connect(_on_rift_triggered)
	evt.swarm_tick.connect(_on_swarm_tick)
	evt.tree_exiting.connect(_on_world_event_exiting.bind(evt))
	_world_events.append(evt)
	if _telemetry != null:
		_telemetry.record_world_event_spawned(
			evt.get_instance_id(), _world_event_kind_name(kind), _get_total_elapsed_sec()
		)
	return evt


func _on_world_event_exiting(evt: WorldEventNode) -> void:
	if evt == _active_beacon:
		_active_beacon = null
	_world_events.erase(evt)


func _spawn_wave_cluster(
	count: int,
	min_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MIN_PX,
	max_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MAX_PX
) -> void:
	if count <= 0 or _player == null:
		return
	var view_rect: Rect2 = _get_camera_world_rect()
	var anchor: Vector2 = _pick_outer_perimeter_spawn_pos(min_margin, max_margin)
	var to_player: Vector2 = _player.global_position - anchor
	var inward_dir: Vector2 = (
		to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.LEFT
	)
	var perp_dir: Vector2 = Vector2(-inward_dir.y, inward_dir.x)
	var sid: int = _next_squad_id
	_next_squad_id += 1

	var raw_offsets: Array[Vector2] = []
	var sum_offset: Vector2 = Vector2.ZERO
	for i: int in range(count):
		var off: Vector2 = Vector2.ZERO
		if i > 0:
			var rank: int = int(floorf(float(i + 1) * 0.5))
			var side: float = -1.0 if (i % 2 == 1) else 1.0
			off = perp_dir * (36.0 * float(rank) * side) - inward_dir * (26.0 * float(rank))
		raw_offsets.append(off)
		sum_offset += off
	var mean_offset: Vector2 = sum_offset / float(count)

	for i: int in range(count):
		var centered_off: Vector2 = raw_offsets[i] - mean_offset
		var data: EnemyData = _pick_region_normal_data()
		var spawn_pos: Vector2 = _clamp_outside_view_in_stage(anchor + centered_off, view_rect, 28.0)
		if _stage != null and not _in_pocket_trial:
			spawn_pos = _stage.find_clear_point(spawn_pos, data.foot_radius + 22.0, true)
			if view_rect.grow(16.0).has_point(spawn_pos):
				spawn_pos = _stage.pick_valid_spawn_position(
					_player.global_position, view_rect, _spawn_rng, data.foot_radius, min_margin, max_margin
				)
		_spawn_single_enemy(data, spawn_pos, sid, centered_off)


func _get_active_region_key() -> String:
	var r: String = str(GameState.run.get("region_id", "wisteria_shallows"))
	return r if ContentRegistry.get_region(StringName(r)) != null else "wisteria_shallows"


func _ensure_active_region_stage() -> void:
	var active_rdef: RegionData = ContentRegistry.get_region(StringName(_get_active_region_key()))
	if active_rdef == null or active_rdef.stage_scene_path.is_empty():
		return
	if _stage != null and _stage.scene_file_path == active_rdef.stage_scene_path:
		return
	swap_stage_scene(active_rdef.stage_scene_path)


func swap_stage_scene(scene_path: String) -> StageFieldBase:
	if _stage_host == null or scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return _stage
	var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		return _stage
	var inst: Node = packed.instantiate()
	if not (inst is StageFieldBase):
		if inst != null:
			inst.queue_free()
		return _stage
	var new_stage: StageFieldBase = inst as StageFieldBase
	if _stage != null and is_instance_valid(_stage):
		if _stage.get_parent() == _stage_host:
			_stage_host.remove_child(_stage)
		_stage.queue_free()
	_stage_host.add_child(new_stage)
	_stage = new_stage
	if _weapon_mgr != null:
		_weapon_mgr.bind_stage_ref(_stage)
	if _star_wedge_field != null:
		_star_wedge_field.stage_ref = _stage
	if _oil_flask_field != null:
		_oil_flask_field.stage_ref = _stage
	if _meteor_rain_field != null:
		_meteor_rain_field.stage_ref = _stage
	return _stage


func _count_active_normal_ranged_casters() -> int:
	var cnt: int = 0
	for enemy: EnemyBase in _active_enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.enemy_data == null:
			continue
		if enemy.enemy_data.tier == EnemyData.Tier.NORMAL and enemy.enemy_data.trait_ranged_caster:
			cnt += 1
	return cnt


func _pick_region_normal_data() -> EnemyData:
	var rkey: String = _get_active_region_key()
	var rdef: RegionData = ContentRegistry.get_region(StringName(rkey))
	var pool: Array[StringName] = []
	if rdef != null:
		pool = rdef.normal_pool
	if pool.is_empty():
		return ENEMY_HYDRA if _spawn_rng.randf() <= TimelineBalance.NORMAL_HYDRA_PROB else ENEMY_MOTH
	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	var progress: float = clampf(elapsed / GameState.RUN_BASE_DURATION_SEC, 0.0, 1.0)
	var unlock_count: int = clampi(
		int(round(lerpf(3.0, float(pool.size()), progress))), 2, pool.size()
	)
	var allow_shield_heavy: bool = (
		_beyond_midnight
		or progress >= TimelineBalance.SHIELD_HEAVY_ROSTER_START_PROGRESS
	)
	var ranged_capped: bool = (
		_count_active_normal_ranged_casters() >= TimelineBalance.MAX_ACTIVE_NORMAL_RANGED_CASTERS
	)
	var candidates: Array[EnemyData] = []
	for i: int in range(unlock_count):
		var cid: StringName = pool[i]
		var cdata: EnemyData = load_enemy_data_by_id(cid)
		if cdata == null:
			continue
		if not allow_shield_heavy and cdata.is_heavy_shield_roster:
			continue
		if ranged_capped and cdata.trait_ranged_caster:
			continue
		candidates.append(cdata)
	if not candidates.is_empty():
		return candidates[_spawn_rng.randi_range(0, candidates.size() - 1)]
	var fallback_id: StringName = pool[0]
	var fb_data: EnemyData = load_enemy_data_by_id(fallback_id)
	if fb_data != null:
		return fb_data
	return ENEMY_HYDRA if _spawn_rng.randf() <= TimelineBalance.NORMAL_HYDRA_PROB else ENEMY_MOTH


func _pick_region_elite_data() -> EnemyData:
	var rkey: String = _get_active_region_key()
	var rdef: RegionData = ContentRegistry.get_region(StringName(rkey))
	if rdef != null and not rdef.elite_pool.is_empty():
		var pick_id: StringName = rdef.elite_pool[_spawn_rng.randi_range(0, rdef.elite_pool.size() - 1)]
		var edata: EnemyData = load_enemy_data_by_id(pick_id)
		if edata != null:
			return edata
	return ENEMY_BELL if _spawn_rng.randf() < 0.5 else ENEMY_GUARD


func _spawn_miniboss() -> void:
	_miniboss_spawned = true
	var rkey: String = _get_active_region_key()
	var rdef: RegionData = ContentRegistry.get_region(StringName(rkey))
	var mb_id: StringName = rdef.miniboss_id if (
		rdef != null
		and rdef.miniboss_id != &""
	) else &"pearl_clam"
	var mb_data: EnemyData = load_enemy_data_by_id(mb_id)
	if mb_data == null:
		mb_data = ENEMY_CLAM
	var boss: EnemyBase = _spawn_single_enemy(
		mb_data,
		_pick_outer_perimeter_spawn_pos(56.0, 108.0, mb_data.foot_radius)
	)
	if boss != null:
		_active_boss = boss
		EventBus.boss_spawned.emit(mb_data.enemy_id, mb_data.display_name)
		_hud.show_alert(&"danger", "强敌逼近：%s" % mb_data.display_name, 3.6)


func _spawn_region_boss() -> void:
	_boss_spawned = true
	var rkey: String = _get_active_region_key()
	var rdef: RegionData = ContentRegistry.get_region(StringName(rkey))
	var b_id: StringName = rdef.boss_id if (rdef != null and rdef.boss_id != &"") else &"haishi_boss"
	var b_data: EnemyData = load_enemy_data_by_id(b_id)
	if b_data == null:
		b_data = ENEMY_HAISHI
	var boss: EnemyBase = _spawn_single_enemy(
		b_data,
		_pick_outer_perimeter_spawn_pos(64.0, 118.0, b_data.foot_radius)
	)
	if boss != null:
		_active_boss = boss
		AudioManager.play_bgm_named("boss", -4.0)
		EventBus.boss_spawned.emit(b_data.enemy_id, b_data.display_name)
		_hud.show_alert(&"danger", "镇域首领降临：%s" % b_data.display_name, 4.2)
		_add_trauma(0.45)


func _spawn_single_enemy(
	data: EnemyData,
	world_pos: Vector2,
	p_squad_id: int = -1,
	p_squad_offset: Vector2 = Vector2.ZERO
) -> EnemyBase:
	BalanceSync.ensure_enemy_synced(data)
	var inst: Node = _enemy_pool.acquire()
	if inst == null or not (inst is EnemyBase):
		return null
	var enemy: EnemyBase = inst as EnemyBase
	if not enemy.died_with_data.is_connected(_on_enemy_died):
		enemy.died_with_data.connect(_on_enemy_died)
		enemy.blocked_hit.connect(_on_enemy_blocked_hit)
		enemy.frozen_hit_deflected.connect(_on_enemy_frozen_deflected)
		enemy.damage_taken.connect(_on_enemy_damage_taken)
		enemy.marrow_burn_ticked.connect(_on_enemy_marrow_burn_ticked)
		enemy.cast_orb_requested.connect(_on_enemy_cast_orb)
		enemy.cast_sigil_requested.connect(_on_enemy_cast_sigil)
		enemy.chain_explosion_requested.connect(_on_enemy_chain_explosion)
		enemy.boss_phase_changed.connect(_on_boss_phase_changed)
		enemy.melee_telegraph_started.connect(_on_enemy_melee_telegraph)
		enemy.melee_impact_triggered.connect(_on_enemy_melee_impact)
		enemy.guard_broken.connect(_on_enemy_guard_broken)
		enemy.enemy_hazard_requested.connect(_on_enemy_hazard_requested)
		enemy.minion_spawn_requested.connect(_on_enemy_minion_spawn_requested)
		enemy.enemy_sfx_requested.connect(_on_enemy_sfx_requested)
		enemy.enemy_tempo_requested.connect(_on_enemy_tempo_requested)
		enemy.enemy_reverse_orb_requested.connect(_on_enemy_reverse_orb_requested)

	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	var progress: float = clampf(elapsed / GameState.RUN_BASE_DURATION_SEC, 0.0, 1.0)
	var time_hp_scale: float = TimelineBalance.compute_normal_hp_scale(progress)
	if (
		data.tier == EnemyData.Tier.ELITE
		or data.tier == EnemyData.Tier.MINI_BOSS
		or data.tier == EnemyData.Tier.BOSS
	):
		time_hp_scale = TimelineBalance.compute_elite_hp_scale(progress)
	var hp_scale: float = time_hp_scale * _get_effective_difficulty_scale(elapsed)
	if _beyond_midnight:
		hp_scale *= pow(TimelineBalance.MIDNIGHT_CYCLE_HP_STEP, _get_midnight_effective_cycle())
	# Fixed-TTK bosses (e.g. #54 Noctos Leviathan or flagged Mod bosses) are exempt from midnight 1.68x
	# jump!
	var apply_enraged: bool = _beyond_midnight
	if data.fixed_ttk_hp:
		hp_scale = _get_effective_difficulty_scale(elapsed)
		apply_enraged = false
	var d_scale: float = _get_midnight_enemy_dmg_scale(progress)
	var s_scale: float = _get_midnight_enemy_speed_scale()
	var kb_bonus: float = _get_midnight_bonus_kb_resist()
	var serial_id: int = _next_enemy_serial_id
	_next_enemy_serial_id += 1
	enemy.stage_ref = _stage
	enemy.set_spatial_grid_mode(true)
	enemy.setup(
		data,
		world_pos,
		_player,
		hp_scale,
		apply_enraged,
		d_scale,
		s_scale,
		kb_bonus,
		p_squad_id,
		p_squad_offset,
		serial_id
	)
	_active_enemies.append(enemy)
	_spatial_grid.mark_dirty()
	if _telemetry != null and data != null:
		var spawn_t: float = _get_total_elapsed_sec()
		_telemetry.record_enemy_spawned(enemy.get_instance_id(), data.tier, spawn_t)
		if data.tier == EnemyData.Tier.ELITE:
			_telemetry.record_elite_spawned(enemy.get_instance_id(), data.enemy_id, spawn_t)
	return enemy


func _spawn_pickup(world_pos: Vector2, kind: int, value: int) -> void:
	var safe_pos: Vector2 = world_pos
	if not _in_pocket_trial and _stage != null:
		safe_pos = _stage.find_clear_point(world_pos, StageBalance.PICKUP_MIN_CLEARANCE_PX, false, false)

	if kind == PickupItem.Kind.STAR_CORE:
		var core_pool: ObjectPool = _star_core_pool if _star_core_pool != null else _pickup_pool
		var core_inst: Node = core_pool.acquire()
		if core_inst == null or not (core_inst is PickupItem):
			# Never lose permanent Star-Core currency even if 128+ cores lie uncollected!
			GameState.run["collected_star_cores"] = (
				int(GameState.run.get("collected_star_cores", 0)) + maxi(1, value)
			)
			return
		var core_item: PickupItem = core_inst as PickupItem
		core_item.enable_batch_mode()
		if not core_item.collected.is_connected(_on_pickup_collected):
			core_item.collected.connect(_on_pickup_collected)
		core_item.setup(safe_pos, kind, value, _vfx_rng.randf_range(0.0, TAU))
		_active_pickups.append(core_item)
		return

	var inst: Node = _pickup_pool.acquire()
	if inst == null or not (inst is PickupItem):
		# Stardust pool full (320 active): merge into nearest off-screen unmagnetized Stardust
		# while recording merged_count so Midnight XP decay never eats minimum 1-XP packet floors!
		var merge_target: PickupItem = _find_stardust_merge_target(safe_pos)
		if merge_target != null:
			merge_target.merge_stardust(value)
		return
	var item: PickupItem = inst as PickupItem
	item.enable_batch_mode()
	if not item.collected.is_connected(_on_pickup_collected):
		item.collected.connect(_on_pickup_collected)
	item.setup(safe_pos, kind, value, _vfx_rng.randf_range(0.0, TAU))
	_active_pickups.append(item)


func _find_stardust_merge_target(drop_pos: Vector2) -> PickupItem:
	## Overhaul V2.1: Prioritize merging into ON-SCREEN unmagnetized Stardust first so visible
	## combat drops never starve off-screen; fall back to outer orbs if screen is clear.
	var n_pk: int = _active_pickups.size()
	if n_pk == 0:
		return null
	var p_pos: Vector2 = _player.global_position if _player != null else Vector2.ZERO
	var onscreen_r_sq: float = 340.0 * 340.0
	var best_onscreen: PickupItem = null
	var best_onscreen_d2: float = 1e15
	var best_outer: PickupItem = null
	var best_outer_d2: float = 1e15
	var max_checks: int = mini(n_pk, 32)
	for step_i: int in range(max_checks):
		var idx: int = (_merge_pickup_cursor + step_i) % n_pk
		var item: PickupItem = _active_pickups[idx]
		if item == null or not is_instance_valid(item) or not item.visible:
			continue
		if item.kind != PickupItem.Kind.STARDUST or item.is_magnetized():
			continue
		var dp2: float = item.global_position.distance_squared_to(p_pos)
		var dd2: float = item.global_position.distance_squared_to(drop_pos)
		if dp2 <= onscreen_r_sq:
			if dd2 < best_onscreen_d2:
				best_onscreen_d2 = dd2
				best_onscreen = item
		elif dd2 < best_outer_d2:
			best_outer_d2 = dd2
			best_outer = item
	_merge_pickup_cursor = (_merge_pickup_cursor + 7) % maxi(1, n_pk)
	return best_onscreen if best_onscreen != null else best_outer


func _spawn_floating_text(
	world_pos: Vector2,
	text_value: String,
	color: Color,
	scale_mult: float = 1.0,
	priority: bool = true
) -> void:
	if not priority and _ftext_pool.get_active_count() >= 32:
		return
	var inst: Node = _ftext_pool.acquire()
	if inst == null or not (inst is FloatingText):
		return
	var ft: FloatingText = inst as FloatingText
	if not ft.finished.is_connected(_on_floating_text_finished):
		ft.finished.connect(_on_floating_text_finished)
	var jitter: Vector2 = Vector2(_vfx_rng.randf_range(-10.0, 10.0), _vfx_rng.randf_range(-8.0, 2.0))
	ft.setup(world_pos + jitter, text_value, color, scale_mult)


func _spawn_enemy_damage_text(
	enemy: EnemyBase,
	amount: float,
	is_crit: bool,
	world_pos: Vector2,
	color: Color,
	scale_mult: float
) -> void:
	var eid: int = enemy.get_instance_id() if (enemy != null and is_instance_valid(enemy)) else 0
	var anchor: Vector2 = world_pos + Vector2(0.0, -14.0)
	if eid != 0 and _enemy_dmg_text_map.has(eid):
		var existing: Variant = _enemy_dmg_text_map[eid]
		if existing != null and is_instance_valid(existing) and existing is FloatingText:
			var ex_ft: FloatingText = existing as FloatingText
			if ex_ft.can_merge_for_enemy(eid, 0.14):
				ex_ft.accumulate_damage(amount, is_crit, anchor)
				return
		_enemy_dmg_text_map.erase(eid)

	# Keep 12 priority slots reserved for status/block/reward text so combat readability never starves
	if _ftext_pool.get_active_count() >= 32:
		return
	var inst: Node = _ftext_pool.acquire()
	if inst == null or not (inst is FloatingText):
		return
	var ft: FloatingText = inst as FloatingText
	if not ft.finished.is_connected(_on_floating_text_finished):
		ft.finished.connect(_on_floating_text_finished)
	var jitter := Vector2(_vfx_rng.randf_range(-8.0, 8.0), _vfx_rng.randf_range(-6.0, 2.0))
	ft.setup_damage(anchor + jitter, eid, amount, is_crit, color, scale_mult)
	if eid != 0:
		_enemy_dmg_text_map[eid] = ft


func _tick_cover_cliff_easter_egg(delta: float) -> void:
	if _cliff_relic_claimed or _player == null or _stage == null:
		return
	var cliff_pos: Vector2 = _stage.get_cover_cliff_position()
	var near_cliff: bool = _player.global_position.distance_to(cliff_pos) <= COVER_CLIFF_RADIUS
	if near_cliff and (Input.is_action_just_pressed("interact") or _player.velocity.length() < 8.0):
		if Input.is_action_just_pressed("interact"):
			_cliff_stand_timer = COVER_CLIFF_WAIT_SEC
		else:
			_cliff_stand_timer += delta
		if _cliff_stand_timer >= COVER_CLIFF_WAIT_SEC:
			if GameState.get_bounty_rank() > 8:
				_cliff_stand_timer = 0.0
				_spawn_floating_text(
					_player.get_body_center_global() + PLAYER_OVERHEAD_TEXT_OFFSET,
					"海风似有旧曲余音（需达 8 阶解封）",
					Color(0.76, 0.86, 0.98, 0.92),
					0.95
				)
				return
			_cliff_relic_claimed = true
			GameState.unlock_relic(&"relic_scratched_emblem")
			GameState.unlock_easter_egg(&"egg_cover_cliff_emblem")
			AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 1.0)
			_vfx_pool.emit_warm_burst(_player.get_body_center_global())
			_spawn_floating_text(
				_player.get_body_center_global() + PLAYER_OVERHEAD_TEXT_OFFSET, "拾获「划痕徽记」",
				Color(1.0, 0.92, 0.52, 1.0), 1.15
			)
			_hud.show_alert(&"gold", "东北悬崖风铃轻响，拾获隐藏旧物：划痕徽记", 4.0)
	else:
		_cliff_stand_timer = 0.0


func _tick_field_story_interactables(delta: float) -> void:
	if _field_interact_cd > 0.0:
		_field_interact_cd = maxf(0.0, _field_interact_cd - delta)
		return
	if _player == null or _stage == null or not Input.is_action_just_pressed("interact"):
		return
	if _active_boss != null and is_instance_valid(_active_boss) and _active_boss.enemy_data != null:
		if (
			_active_boss.enemy_data.enemy_id == &"dying_sun_jailer"
			and EndgameDirector.can_trigger_ending_c()
		):
			return
	var ppos: Vector2 = _player.global_position
	# Overhaul V2.1: Fake FixedShrine mechanism cycling REMOVED.
	# Real WorldMechanism, SalvageVortex & TideVaultPortal nodes handle their own InteractableZone!
	# Tide Scale Stele near spawn / shoreline (Rank <= 3)
	if GameState.get_bounty_rank() <= 3:
		var stele_pos: Vector2 = _stage.get_spawn_position() + Vector2(180.0, 0.0)
		if ppos.distance_to(stele_pos) <= 120.0:
			perform_tide_scale_return()
			_field_interact_cd = 1.2
			return
	# Magnetic salvage near any lit lamp post safe island
	for evt: WorldEventNode in _world_events:
		if evt != null and is_instance_valid(evt) and evt.is_safe_island_active():
			if ppos.distance_to(evt.global_position) <= 120.0:
				var lamp_k: String = "lamp_%d" % evt.get_instance_id()
				if try_start_safe_island_salvage(lamp_k):
					_field_interact_cd = 1.2
					return


func interact_world_mechanism(mechanism_id: StringName) -> Dictionary:
	var res: Dictionary = ExpeditionDirector.interact_mechanism(mechanism_id)
	var msg: String = str(res.get("message", ""))
	if _world_map_overlay != null:
		_world_map_overlay.sync_mechanism_states(GameState.get_all_mechanism_states())
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.2)
		if _vfx_pool != null and _player != null:
			_vfx_pool.emit_warm_burst(_player.get_body_center_global())
		if _hud != null and not msg.is_empty():
			_hud.show_alert(&"gold", msg, 3.6)
	elif _hud != null and not msg.is_empty():
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
		_hud.show_alert(&"danger", msg, 3.4)
	return res


func _update_boss_hud() -> void:
	if (
		_active_boss == null
		or not is_instance_valid(_active_boss)
		or not _active_boss.visible
		or _active_boss.enemy_data == null
	):
		_active_boss = _find_fallback_active_boss()
	else:
		if _active_boss.is_dead_fast():
			_active_boss = _find_fallback_active_boss()
		elif _active_boss.enemy_data.tier == EnemyData.Tier.MINI_BOSS:
			# Always prioritize a Tier.BOSS on the top gauge if one enters while a Mini-Boss is still alive
			var higher_boss: EnemyBase = _find_fallback_active_boss(true)
			if higher_boss != null:
				_active_boss = higher_boss

	if (
		_active_boss != null
		and is_instance_valid(_active_boss)
		and _active_boss.visible
		and _active_boss.enemy_data != null
	):
		var hc: HealthComponent = _active_boss.get_node_or_null("Health") as HealthComponent
		if hc != null and not hc.is_dead:
			_hud.update_boss_bar(
				true,
				_active_boss.enemy_data.display_name,
				hc.current_hp,
				hc.max_hp,
				_active_boss.enemy_data,
				_active_boss.get_instance_id(),
				_active_boss.is_phase_locked(),
				_active_boss.boss_phase
			)
			return
	_active_boss = null
	_hud.update_boss_bar(false)


func _find_fallback_active_boss(boss_only: bool = false) -> EnemyBase:
	var best_miniboss: EnemyBase = null
	for enemy: EnemyBase in _active_enemies:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.enemy_data == null:
			continue
		var tier: int = enemy.enemy_data.tier
		if tier != EnemyData.Tier.MINI_BOSS and tier != EnemyData.Tier.BOSS:
			continue
		if boss_only and tier != EnemyData.Tier.BOSS:
			continue
		if enemy.is_dead_fast():
			continue
		if tier == EnemyData.Tier.BOSS:
			return enemy
		if best_miniboss == null:
			best_miniboss = enemy
	return best_miniboss


func _update_event_pointer() -> void:
	RunWorldOps._update_event_pointer(self)


func _is_world_aabb_visible_in_viewport(
	xform: Transform2D,
	vis_vp: Rect2,
	world_center: Vector2,
	world_half: Vector2,
	occluded_by_dock: bool = false,
	dock_rect: Rect2 = Rect2()
) -> bool:
	return RunWorldOps._is_world_aabb_visible_in_viewport(
		self, xform, vis_vp, world_center, world_half, occluded_by_dock, dock_rect
	)


func _update_dynamic_lights() -> void:
	RunWorldOps._update_dynamic_lights(self)


func _set_ambient_color(color: Color) -> void:
	var shader_mat: ShaderMaterial = _light_rect.material as ShaderMaterial
	if shader_mat != null:
		shader_mat.set_shader_parameter("ambient_color", color)


func _add_trauma(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _get_difficulty_scale() -> float:
	var run_diff: String = str(GameState.run.get("difficulty_id", ""))
	var diff_key: String = (
		run_diff if not run_diff.is_empty() else String(GameState.get_selected_difficulty_id())
	)
	var base_scale: float = float(TimelineBalance.DIFFICULTY_SCALES.get(diff_key, 1.0))
	var pressure_mult: float = float(GameState.run.get("meta_pressure_mult", 1.0))
	return base_scale * pressure_mult


func _get_effective_difficulty_scale(elapsed: float) -> float:
	var target_scale: float = _get_difficulty_scale()
	if TimelineBalance.DIFFICULTY_RAMP_SEC <= 0.0:
		return target_scale
	var ramp_t: float = clampf(elapsed / TimelineBalance.DIFFICULTY_RAMP_SEC, 0.0, 1.0)
	return lerpf(1.0, target_scale, ramp_t)


func _get_midnight_effective_cycle() -> float:
	if not _beyond_midnight:
		return 0.0
	var cyc_idx: float = float(maxi(0, _midnight_cycle - 1))
	var cyc_sec: float = maxf(30.0, TimelineBalance.MIDNIGHT_CYCLE_SEC)
	var intra: float = 1.0
	if _active_beacon == null or not is_instance_valid(_active_beacon):
		intra = clampf(1.0 - _beacon_timer / cyc_sec, 0.0, 1.0)
	return cyc_idx + TimelineBalance.MIDNIGHT_INTRA_CYCLE_BLEND * intra


func _get_midnight_reward_mult() -> float:
	if not _beyond_midnight:
		return 1.0
	var cyc_idx: float = float(maxi(0, _midnight_cycle - 1))
	return TimelineBalance.MIDNIGHT_CYCLE_REWARD_BASE * pow(
		TimelineBalance.MIDNIGHT_CYCLE_REWARD_STEP, cyc_idx
	)


func _get_midnight_heal_mult() -> float:
	if not _beyond_midnight:
		return 1.0
	var eff_c: float = _get_midnight_effective_cycle()
	return maxf(
		TimelineBalance.MIDNIGHT_HEAL_MULT_FLOOR,
		pow(TimelineBalance.MIDNIGHT_CYCLE_HEAL_DECAY, eff_c + 0.5)
	)


func _get_midnight_xp_mult() -> float:
	if not _beyond_midnight:
		return 1.0
	var eff_c: float = _get_midnight_effective_cycle()
	return maxf(
		TimelineBalance.MIDNIGHT_XP_MULT_FLOOR,
		pow(TimelineBalance.MIDNIGHT_CYCLE_XP_DECAY, eff_c)
	)


func _get_midnight_enemy_dmg_scale(progress: float) -> float:
	if not _beyond_midnight:
		return 1.0 + MonsterBalance.PRE_MIDNIGHT_END_DMG_BONUS * pow(progress, 1.5)
	var eff_c: float = _get_midnight_effective_cycle()
	return MonsterBalance.MIDNIGHT_ENRAGED_DMG_MULT * pow(
		TimelineBalance.MIDNIGHT_CYCLE_DMG_STEP, eff_c + 0.5
	)


func _get_midnight_enemy_speed_scale() -> float:
	if not _beyond_midnight:
		return 1.0
	var eff_c: float = _get_midnight_effective_cycle()
	return minf(
		TimelineBalance.MIDNIGHT_SPEED_MULT_CAP,
		MonsterBalance.MIDNIGHT_ENRAGED_SPEED_MULT
		+ TimelineBalance.MIDNIGHT_CYCLE_SPEED_ADD * (eff_c + 0.5)
	)


func _get_midnight_bonus_kb_resist() -> float:
	if not _beyond_midnight:
		return 0.0
	var eff_c: float = _get_midnight_effective_cycle()
	return minf(
		MonsterBalance.MIDNIGHT_NORMAL_KB_RESIST_CAP,
		MonsterBalance.MIDNIGHT_CYCLE_KB_RESIST_ADD * (eff_c + 0.5)
	)


func _scale_midnight_cores(base_cores: int) -> int:
	if base_cores <= 0:
		return 0
	if not _beyond_midnight:
		return base_cores
	var exact: float = float(base_cores) * _get_midnight_reward_mult()
	var whole: int = int(floor(exact))
	var frac: float = exact - float(whole)
	if _spawn_rng.randf() < frac:
		whole += 1
	return maxi(1, whole)


func _get_camera_world_rect() -> Rect2:
	return RunWorldOps._get_camera_world_rect(self)


func _pick_outer_perimeter_spawn_pos(
	min_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MIN_PX,
	max_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MAX_PX,
	monster_foot_radius: float = 14.0
) -> Vector2:
	return RunWorldOps._pick_outer_perimeter_spawn_pos(
		self, min_margin, max_margin, monster_foot_radius
	)


func _clamp_outside_view_in_stage(pos: Vector2, view_rect: Rect2, pad_out: float = 28.0) -> Vector2:
	return RunWorldOps._clamp_outside_view_in_stage(self, pos, view_rect, pad_out)


func _pick_ring_spawn_pos(min_r: float, max_r: float) -> Vector2:
	return RunWorldOps._pick_ring_spawn_pos(self, min_r, max_r)


func _clamp_to_stage(pos: Vector2) -> Vector2:
	return RunWorldOps._clamp_to_stage(self, pos)


func _open_next_level_up_draft() -> void:
	_level_up_delay_active = false
	if _pending_draft_queue.is_empty() or _run_finished or _dying_sequence_active:
		return
	var source: StringName = _pending_draft_queue.pop_front() as StringName
	_active_draft_source = source
	var is_reliquary: bool = (source == &"reliquary")
	var is_ace_shrine: bool = (source == &"ace_shrine")
	if _is_cold_open:
		_clear_cold_open_slowmo()
		if _tutorial_overlay != null:
			_tutorial_overlay.hide_skill_callout()
			_tutorial_overlay.hide_move_guide()
			_tutorial_overlay.visible = false
	get_tree().paused = true
	var choices: Array[Dictionary] = (
		UpgradeDirector.roll_ace_milestone_choices(
			_weapon_mgr,
			_draft_rng,
			DraftEconomyBalance.DRAFT_CHOICE_COUNT
		)
		if is_ace_shrine
		else UpgradeDirector.roll_choices(
			_weapon_mgr,
			_player.level,
			_draft_rng,
			DraftEconomyBalance.DRAFT_CHOICE_COUNT,
			is_reliquary
		)
	)
	if _telemetry != null and is_reliquary:
		_telemetry.record_reliquary_opened(
			_get_total_elapsed_sec(), _choices_have_awakening(choices)
		)
	var header_text: String = _build_draft_header_text(is_reliquary, choices, is_ace_shrine)
	_level_up_overlay.open_with_choices(choices, _rerolls_left, header_text, _weapon_mgr)


func _toggle_pause_modal() -> void:
	if _run_modal.visible:
		_run_modal.trigger_resume()
	else:
		if _is_cold_open:
			_clear_cold_open_slowmo()
		get_tree().paused = true
		var live_summary: Dictionary = {
			"night_number": int(GameState.run.get("night_number", 1)),
			"kills": int(GameState.run.get("kills", 0)),
			"earned_cores": int(GameState.run.get("collected_star_cores", 0)),
			"kept_cores": int(GameState.run.get("collected_star_cores", 0)),
			"beyond_midnight": _beyond_midnight,
			"hide_return_btn": _is_cold_open,
		}
		_run_modal.open_modal(&"pause", _player.stats, _weapon_mgr, live_summary)


func _finish_run(outcome: StringName) -> void:
	if _run_finished:
		return
	_run_finished = true
	_dying_sequence_active = false
	var run_elapsed: float = _get_total_elapsed_sec()
	var final_lvl: int = _player.level if _player != null else 1
	_pending_draft_queue.clear()
	Engine.time_scale = 1.0
	get_tree().paused = true
	_level_up_overlay.close()
	var summary: Dictionary = GameState.end_current_run(outcome)
	if _telemetry != null:
		var should_write: bool = (
			not telemetry_dir_override.is_empty() or GameState.save_path_override.is_empty()
		)
		if should_write:
			var out_dir: String = (
				telemetry_dir_override
				if not telemetry_dir_override.is_empty()
				else RunTelemetry.DEFAULT_TELEMETRY_DIR
			)
			var payload: Dictionary = _telemetry.build_payload(
				outcome, run_elapsed, final_lvl, summary
			)
			_telemetry.write_to_dir(payload, out_dir)
	summary["materials_gained"] = _run_materials_gained.duplicate()
	_run_modal.open_modal(outcome, _player.stats, _weapon_mgr, summary)


func _trigger_boss_execution_ritual(boss_pos: Vector2, boss_data: EnemyData = null) -> void:
	RunTrialOps._trigger_boss_execution_ritual(self, boss_pos, boss_data)


func record_run_material_gain(mat_id: StringName, amount: int) -> void:
	if mat_id == &"" or amount <= 0:
		return
	GameState.add_material(mat_id, amount)
	_run_materials_gained[mat_id] = int(_run_materials_gained.get(mat_id, 0)) + amount
	if _satchel_overlay != null:
		_satchel_overlay.push_material_pickup(mat_id, amount)


func _sweep_uncollected_star_cores() -> void:
	var core_pool: ObjectPool = _star_core_pool if _star_core_pool != null else _pickup_pool
	for item: PickupItem in _active_pickups.duplicate():
		if is_instance_valid(item) and item.visible and item.kind == PickupItem.Kind.STAR_CORE:
			GameState.run["collected_star_cores"] = (
				int(GameState.run.get("collected_star_cores", 0)) + item.value
			)
			_active_pickups.erase(item)
			core_pool.release(item)


func open_boss_victory_choice() -> void:
	if _run_finished or _run_modal == null:
		return
	get_tree().paused = true
	var choice_summary: Dictionary = {
		"night_number": int(GameState.run.get("night_number", 1)),
		"kills": int(GameState.run.get("kills", 0)),
		"earned_cores": int(GameState.run.get("collected_star_cores", 0)),
		"kept_cores": int(GameState.run.get("collected_star_cores", 0)),
		"beyond_midnight": _beyond_midnight,
	}
	_run_modal.open_modal(&"boss_choice", _player.stats, _weapon_mgr, choice_summary)


func _on_boss_victory_ritual_done() -> void:
	if _run_finished:
		return
	Engine.time_scale = 1.0
	if _beyond_midnight:
		_hud.show_alert(&"gold", "%s已溃散！坚守午夜暗潮等待归港信标开启" % _last_boss_victory_name, 4.5)
	elif _boss_defeated:
		if (
			_level_up_overlay != null
			and _level_up_overlay.visible
		) or not _pending_draft_queue.is_empty():
			_pending_boss_victory_choice = true
		else:
			open_boss_victory_choice()
	else:
		_hud.show_alert(
			&"gold", "%s已溃散！可选直接凯旋返港，或留战跨过 00:00 迎战暗潮" % _last_boss_victory_name, 4.8
		)


func _release_projectile(proj: CombatProjectile) -> void:
	_active_projectiles.erase(proj)
	_proj_pool.release(proj)


func _on_player_xp_changed(current_xp: int, required_xp: int, lvl: int) -> void:
	if _hud != null:
		_hud.update_xp(current_xp, required_xp, lvl)


func _on_player_energy_changed(current_energy: float, max_energy: float) -> void:
	if _hud != null:
		_hud.update_energy(current_energy, max_energy)


func _on_player_leveled_up(new_level: int) -> void:
	if _run_finished or _dying_sequence_active:
		return
	if _telemetry != null:
		_telemetry.record_level_up(_get_total_elapsed_sec(), new_level)
	StoryDirector.emit_event(&"level_up", {"level": new_level})
	if _weapon_mgr != null and _player != null:
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_LEVEL_UP,
			{"player": _player, "level": new_level}
		)
	_pending_draft_queue.append(&"level_up")
	AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.5)
	if _player != null and is_instance_valid(_player):
		_player.play_level_up_celebration(new_level)
		_vfx_pool.emit_warm_burst(_player.get_body_center_global())
	if not get_tree().paused and not _level_up_overlay.visible and not _level_up_delay_active:
		_level_up_delay_active = true
		var timer: SceneTreeTimer = get_tree().create_timer(0.42, false)
		timer.timeout.connect(_open_next_level_up_draft)


func _on_player_hit_feedback(shield_only: bool, hp_lost: float, world_pos: Vector2) -> void:
	_hud.flash_hit_vignette(shield_only)
	_add_trauma(0.22 if shield_only else 0.42)
	# Player hurt feedback is intentionally silent: shield absorption relies on cyan vignette,
	# block sparks & unobstructed white-shield ice-cyan drain trail (zero text covering the bar);
	# HP loss & dodge spawn cleanly above OverheadBarBg (-56..-50).
	if shield_only:
		_vfx_pool.emit_block_impact(world_pos, Vector2(_player.facing_sign, 0.0))
	else:
		_vfx_pool.emit_crimson_burst(world_pos)
		_spawn_floating_text(
			world_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "-%d" % int(round(hp_lost)),
			Color(1.0, 0.34, 0.42, 1.0), 1.05
		)


func _on_player_dodged(world_pos: Vector2) -> void:
	AudioManager.play_sfx_named("dash", "SFX_Impact", 0.08, -4.0)
	_vfx_pool.emit_block_burst(world_pos)
	_spawn_floating_text(
		world_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "闪避", Color(0.55, 0.92, 0.96, 1.0), 1.0
	)


func _on_player_lethal_guard_burst(world_pos: Vector2) -> void:
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 0.5)
	_vfx_pool.emit_star_reliquary_burst(world_pos, 1.0)
	_add_trauma(0.5)
	_spawn_floating_text(
		world_pos + Vector2(0.0, -48.0),
		"断楔余辉",
		Color(1.0, 0.92, 0.52, 1.0),
		1.15
	)
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy:
			if proj.global_position.distance_to(
				_player.global_position
			) <= PlayerBalance.OVERLOAD_SHATTER_RADIUS_PX:
				_release_projectile(proj)


func _on_player_died() -> void:
	if _run_finished or _dying_sequence_active:
		return
	if DisplayServer.get_name() == "headless":
		if not _beyond_midnight:
			_hud.show_alert(&"gold", "星印触发 · 回溯归返旧星盘", 2.5)
			_finish_run(&"recalled")
		else:
			_finish_run(&"defeat")
		return

	_dying_sequence_active = true
	_pending_draft_queue.clear()
	_level_up_overlay.close()
	if _weapon_mgr != null:
		_weapon_mgr.transition_locked = true
	AudioManager.fade_out_bgm(0.95)
	_add_trauma(0.58)
	Engine.time_scale = 0.26
	_hitstop_timer = 0.20
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy:
			_release_projectile(proj)

	if not _beyond_midnight:
		_hud.show_alert(&"gold", "星印绽亮 · 化光回溯落星酒馆", 2.6)
		AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.0, -1.0)
		if _vfx_pool != null and _player != null:
			_vfx_pool.emit_star_reliquary_burst(_player.get_body_center_global(), 1.05)
		if _player != null:
			_player.play_emergency_star_recall(_finish_run.bind(&"recalled"))
		else:
			_finish_run(&"recalled")
	else:
		_hud.show_alert(&"danger", "星火失守 · 坠入午夜暗潮", 2.6)
		AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Priority", -0.10, 0.0)
		_hud.flash_hit_vignette(false)
		if _vfx_pool != null and _player != null:
			_vfx_pool.emit_crimson_burst(_player.get_body_center_global())
			_vfx_pool.emit_enemy_death_poof(_player.get_body_center_global(), 1.15)
		if _player != null:
			_player.play_midnight_defeat_collapse(_finish_run.bind(&"defeat"))
		else:
			_finish_run(&"defeat")


func _on_player_dashed(_direction: Vector2) -> void:
	_vfx_pool.emit_warm_burst(_player.get_body_center_global())
	if _weapon_mgr != null:
		_weapon_mgr.on_player_dash_reduce_cooldowns()
	if _is_cold_open and not _cold_open_dash_done:
		if _cold_open_phase == COLD_OPEN_PHASE_WAIT_DASH or _cold_open_phase == COLD_OPEN_PHASE_DASH_PROMPT:
			_complete_cold_open_dash_step()


func _on_weapon_mgr_rerolls_granted(amount: int) -> void:
	_rerolls_left += maxi(0, amount)


func _on_weapon_mgr_floating_text_requested(text_value: String, color: Color) -> void:
	if _player != null and is_instance_valid(_player) and not text_value.is_empty():
		_spawn_floating_text(
			_player.get_body_center_global() + PLAYER_OVERHEAD_TEXT_OFFSET,
			text_value,
			color,
			0.96
		)


func _on_weapon_mgr_graph_vfx_requested(vfx_kind: StringName, world_pos: Vector2) -> void:
	if _vfx_pool == null:
		return
	match vfx_kind:
		&"crimson_burst":
			_vfx_pool.emit_crimson_burst(world_pos)
		&"sonic_spark", &"cut_spark":
			_vfx_pool.emit_sonic_cut_spark(world_pos, Vector2.UP)
		&"reliquary_burst":
			_vfx_pool.emit_star_reliquary_burst(world_pos, 1.0)
		_:
			_vfx_pool.emit_warm_burst(world_pos)


func _on_weapon_mgr_custom_vfx_requested(
	visual_spec: VisualSpec,
	world_pos: Vector2,
	rot_rad: float,
	scale_mult: float,
	tint: Color
) -> void:
	if _vfx_pool == null or visual_spec == null or visual_spec.texture == null:
		return
	var sf: SpriteFrames = visual_spec.get_or_build_sprite_frames(&"mod_vfx", false)
	var eff_s: float = visual_spec.scale_factor * maxf(0.5, scale_mult)
	var mat: Material = (
		visual_spec.shared_material
		if visual_spec.shared_material != null
		else VisualSpec.get_shared_blend_material(visual_spec.blend_mode)
	)
	_vfx_pool.emit_custom_vfx(
		sf, &"mod_vfx", world_pos, rot_rad, Vector2(eff_s, eff_s), visual_spec.z_band, Vector2.ZERO, tint,
		mat
	)


func _on_weapon_mgr_graph_shake_requested(trauma: float) -> void:
	_add_trauma(clampf(trauma, 0.0, 0.45))


func _on_player_overload_ended() -> void:
	if _player == null or _weapon_mgr == null:
		return
	_weapon_mgr.dispatch_combat_event(
		CompiledActionGraph.EventType.ON_OVERLOAD_END, {"player": _player}
	)


func _on_player_overload_activated(duration: float) -> void:
	if _is_cold_open:
		_cold_open_q_fired = true
		_clear_cold_open_slowmo()
		_apply_cold_open_locks(false, false, false, false)
		if _tutorial_overlay != null:
			_tutorial_overlay.hide_skill_callout()
			_tutorial_overlay.show_confirm_toast("✓ 燃夜超载爆发！", 1.35)
		if _cold_open_draft_done and _cold_open_phase < COLD_OPEN_PHASE_RECALL_CLIMAX:
			if _cold_open_miniboss_defeated or not _is_cold_open_miniboss_alive():
				_complete_cold_open_miniboss_victory()
			else:
				var mhc: HealthComponent = _cold_open_miniboss.get_node_or_null("HealthComponent") as HealthComponent
				if mhc != null:
					mhc.current_hp = minf(mhc.current_hp, 78.0)
				_cold_open_phase = COLD_OPEN_PHASE_MINIBOSS_FINISH
				_cold_open_phase_sec = 0.0
	_vfx_pool.emit_warm_burst(_player.get_body_center_global())
	_add_trauma(0.36)
	var cid: StringName = _player.get_character_id() if _player != null else &"yao"
	var ov_name: String = (
		_player.character_data.overload_name
		if _player != null and _player.character_data != null
		and not _player.character_data.overload_name.is_empty()
		else "燃夜超载"
	)
	if not _is_cold_open:
		_hud.show_alert(&"gold", "%s！全功率爆发" % ov_name, 2.6)
	if _weapon_mgr != null and _player != null:
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_OVERLOAD_START,
			{"player": _player, "world_pos": _player.global_position}
		)
	var shatter_r: float = (
		440.0 if cid == &"wuzhong" else PlayerBalance.OVERLOAD_SHATTER_RADIUS_PX
	)
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy and proj.cuttable:
			if proj.global_position.distance_to(_player.global_position) <= shatter_r:
				_on_echo_bell_orb_cut(
					proj, proj.global_position,
					(proj.global_position - _player.global_position).normalized()
				)
	_trigger_character_overload_burst(cid, duration)


func _trigger_character_overload_burst(cid: StringName, duration: float) -> void:
	if _player == null:
		return
	var ppos: Vector2 = _player.global_position
	var atk: float = _player.stats.get_attack()
	var area_mult: float = _player.stats.get_skill_area()
	match cid:
		&"yao":
			# ADC Q「耀阳星雨」: instant 12-bolt 360-deg oversized piercing Solar Starburst Salvo + 6s periodic Star-Rain + 420px magnet sweep
			_fire_yao_solar_star_salvo(12, true)
			_yao_q_barrage_timer = 0.42
			for item: PickupItem in _active_pickups:
				if is_instance_valid(item) and item.visible and item.global_position.distance_to(ppos) <= 420.0:
					item.start_magnet(_player)
		&"aland":
			# Tank Q「破渊旋风掷」: 5.0s Hammer-Throw Empowered Battleaxe Whirlwind -> Throw -> 0.5s Embed Charge -> Mega Explosion!
			if _tide_halberd_field != null:
				_tide_halberd_field.activate_aland_whirlwind_throw({
					"duration": duration,
					"attack": atk,
					"armor": _player.stats.get_armor(),
					"area_mult": area_mult,
				})
			_spawn_floating_text(ppos + PLAYER_OVERHEAD_TEXT_OFFSET, "破渊旋风掷!", Color(1.0, 0.88, 0.42, 1.0), 1.04)
		&"beryl":
			# Combat Support Q「永昼圣泉」: 6s large emerald-gold Sanctuary Spring (rapid HoT + burn pulse + orb cleanse)
			if _oil_flask_field != null:
				_oil_flask_field.activate_sanctuary_spring(ppos, 165.0 * area_mult, duration, atk * 1.35)
		&"shuoxing":
			# High-Burst Mage Q「浑天星阵」: 4 corner astrolabe prisms + center Starfall Arcane Nova burst
			if _star_prism_beam_field != null:
				_star_prism_beam_field.activate_astrolabe_matrix(ppos, duration, atk * 3.2)


func _on_player_space_skill_activated(
	cid: StringName, dir: Vector2, start_pos: Vector2, end_pos: Vector2
) -> void:
	if _player == null:
		return
	var atk: float = _player.stats.get_attack()
	var area_mult: float = _player.stats.get_skill_area()
	match cid:
		&"yao":
			# ADC Space「星轨闪烁」: blink + landing 280px stardust vacuum (calibration +2 handled on Player)
			_vfx_pool.emit_warm_burst(end_pos + Vector2(0.0, -18.0))
			for item: PickupItem in _active_pickups:
				if is_instance_valid(item) and item.visible and item.global_position.distance_to(end_pos) <= 280.0:
					item.start_magnet(_player)
			_spawn_floating_text(end_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "星轨闪烁!", Color(1.0, 0.92, 0.56, 1.0), 0.92)
		&"aland":
			# Tank Space「重甲冲跃」: blink + 12% shield (on Player) + landing 145px knockback shockwave
			_vfx_pool.emit_warm_burst(end_pos + Vector2(0.0, -18.0))
			for enemy: EnemyBase in _active_enemies:
				if is_instance_valid(enemy) and enemy.visible:
					var rel_a: Vector2 = enemy.global_position - end_pos
					var ed_a: float = Vector2(rel_a.x, rel_a.y / 0.62).length()
					if ed_a <= 145.0 * area_mult:
						var push_a: Vector2 = rel_a.normalized() if rel_a.length_squared() > 1.0 else dir
						enemy.receive_combat_hit(atk * 0.9, false, push_a * 260.0, end_pos, &"w16_tidebreaker_halberd", true)
			_spawn_floating_text(end_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "重甲冲跃!", Color(1.0, 0.88, 0.44, 1.0), 0.92)
		&"beryl":
			# Support Space「药雾闪烁」: blink + instant 12% heal (on Player) + detonate nearby oil pools at start_pos
			if _oil_flask_field != null:
				_oil_flask_field.detonate_nearby_pools(start_pos, 215.0 * area_mult)
			var blast_r: float = 195.0 * area_mult
			for enemy: EnemyBase in _active_enemies:
				if is_instance_valid(enemy) and enemy.visible:
					var rel_b: Vector2 = enemy.global_position - start_pos
					var ed_b: float = Vector2(rel_b.x, rel_b.y / 0.62).length()
					if ed_b <= blast_r:
						var push_b: Vector2 = rel_b.normalized() if rel_b.length_squared() > 1.0 else Vector2.RIGHT
						enemy.receive_combat_hit(atk * 1.45, false, push_b * 150.0, start_pos, &"w08_star_oil_flask", true)
			_spawn_floating_text(end_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "药雾闪烁!", Color(0.54, 0.98, 0.74, 1.0), 0.92)
		&"shuoxing":
			# High-Burst Mage「星轨闪烁」: guaranteed-crit cutting laser along blink path
			if _star_prism_beam_field != null:
				_star_prism_beam_field.fire_blink_cut_beam(start_pos, end_pos, atk * 1.65)
			_spawn_floating_text(end_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "星轨闪烁!", Color(0.68, 0.96, 1.0, 1.0), 0.94)


func _on_aland_parry_triggered(world_pos: Vector2, attacker_pos: Vector2) -> void:
	if _player == null:
		return
	var atk: float = _player.stats.get_attack()
	var area_mult: float = _player.stats.get_skill_area()
	var parry_r: float = 185.0 * area_mult
	_add_trauma(0.28)
	_vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -24.0))
	_spawn_floating_text(world_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "铁壁弹反!", Color(1.0, 0.86, 0.34, 1.0), 1.08)
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy:
			if proj.global_position.distance_to(world_pos) <= parry_r:
				_on_echo_bell_orb_cut(proj, proj.global_position, (proj.global_position - world_pos).normalized())
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible:
			var rel: Vector2 = enemy.global_position - world_pos
			var ed: float = Vector2(rel.x, rel.y / 0.62).length()
			if ed <= parry_r:
				var push: Vector2 = rel.normalized() if rel.length_squared() > 1.0 else Vector2.RIGHT
				enemy.apply_marrow_stun(1.2, 2.0)
				enemy.receive_combat_hit(atk * 1.2, true, push * 320.0, world_pos, &"w16_tidebreaker_halberd", true)
	var counter_dir: Vector2 = (attacker_pos - world_pos).normalized() if world_pos.distance_squared_to(attacker_pos) > 4.0 else _player.get_facing_vector()
	if _tide_halberd_field != null:
		_tide_halberd_field.trigger_from_spec({
			"origin": world_pos,
			"visual_y_offset": _player.get_hand_cast_height_y(),
			"follow_player": true,
			"dir": counter_dir,
			"damage": atk * 2.2,
			"is_crit": true,
			"radius": 148.0 * area_mult * 1.45,
			"range": 175.0 * area_mult * 1.45,
			"knockback": 260.0,
			"awakened": true,
		})


func _on_star_prism_beam_requested(spec: Dictionary) -> void:
	if _star_prism_beam_field == null:
		return
	_star_prism_beam_field.fire_refracting_beam(spec)


func _on_prism_beam_hit_requested(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	origin: Vector2,
	weapon_id: StringName,
	bypass_front_block: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy) or not enemy.visible:
		return
	enemy.receive_combat_hit(dmg, is_crit, kb, origin, weapon_id, bypass_front_block)


func _on_beryl_sanctuary_spring_pulse(center_pos: Vector2, radius: float, pulse_dmg: float) -> void:
	if _player == null:
		return
	var batk: float = _player.stats.get_attack()
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj) and proj.visible and proj.is_enemy:
			if proj.global_position.distance_to(center_pos) <= radius:
				_on_echo_bell_orb_cut(proj, proj.global_position, (proj.global_position - center_pos).normalized())
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible:
			var rel: Vector2 = enemy.global_position - center_pos
			var ed: float = Vector2(rel.x, rel.y / 0.62).length()
			if ed <= radius:
				var push: Vector2 = rel.normalized() if rel.length_squared() > 1.0 else Vector2.RIGHT
				enemy.receive_combat_hit(pulse_dmg, false, push * 110.0, center_pos, &"w08_star_oil_flask", true)
				enemy.apply_ace_burn(batk, &"w08_star_oil_flask")


func _tick_character_abilities(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _greed_incense_timer > 0.0:
		_greed_incense_timer = maxf(0.0, _greed_incense_timer - delta)
	_tick_ending_c_silent_ceremony(delta)
	var cid: StringName = _player.get_character_id()
	# Yao ADC Q「耀阳星雨」: periodic 4-bolt oversized piercing Solar Star-Rain volleys during Ultimate
	if cid == &"yao" and _player.overload_timer > 0.0:
		_yao_q_barrage_timer -= delta
		if _yao_q_barrage_timer <= 0.0:
			_yao_q_barrage_timer = 0.42
			_fire_yao_solar_star_salvo(4, false)
	else:
		_yao_q_barrage_timer = 0.0
	# Aland Tank Guard: intercept enemy projectiles entering guard radius -> Iron Wall Parry!
	if cid == &"aland" and _player.is_aland_guarding():
		var p_center: Vector2 = _player.get_body_center_global()
		for proj: CombatProjectile in _active_projectiles.duplicate():
			if is_instance_valid(proj) and proj.visible and proj.is_enemy:
				if proj.global_position.distance_to(p_center) <= 38.0:
					_on_echo_bell_orb_cut(proj, proj.global_position, (proj.global_position - p_center).normalized())
					if _player.try_aland_parry_intercept(proj.global_position):
						break
	# Beryl Combat Support: continuous HoT when standing in own fire pools or Q Sanctuary Spring!
	if cid == &"beryl" and _oil_flask_field != null:
		var ppos: Vector2 = _player.global_position
		if _oil_flask_field.is_point_in_active_pool(ppos):
			var pool_heal: float = (4.0 + _player.stats.get_hp_regen() * 0.6) * delta * _player.midnight_sustain_mult
			_player.apply_heal_with_overheal(pool_heal)
		if _oil_flask_field.is_point_in_sanctuary_spring(ppos):
			var hc_b: HealthComponent = _player.get_health_component()
			if hc_b != null:
				_player.apply_heal_with_overheal(hc_b.max_hp * 0.08 * delta * _player.midnight_sustain_mult)
			_player.grant_beryl_sanctuary_pulse(0.35)


func _on_loadout_changed() -> void:
	if _hud != null:
		_hud.update_loadout(_weapon_mgr)


func _on_weapon_awakened(weapon_data: WeaponData) -> void:
	GameState.run["awakenings"] = int(GameState.run.get("awakenings", 0)) + 1
	if _telemetry != null and weapon_data != null:
		_telemetry.record_awakening(_get_total_elapsed_sec(), weapon_data.weapon_id)
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 0.5)
	_vfx_pool.emit_star_reliquary_burst(_player.get_body_center_global(), 1.0)
	var marrow: MarrowData = _weapon_mgr.get_slot_marrow(
		weapon_data.weapon_id
	) if weapon_data != null else null
	if marrow != null:
		_hud.show_alert(
			&"gold",
			"★ 星髓淬变：%s·%s" % [weapon_data.awakened_name, marrow.awaken_suffix],
			4.2
		)
	else:
		_hud.show_alert(&"gold", "★ 星核觉醒：%s" % weapon_data.awakened_name, 3.8)


func _fire_yao_solar_star_salvo(bolt_count: int, full_circle: bool) -> void:
	if _player == null or _weapon_mgr == null:
		return
	var cast_center: Vector2 = _player.get_hand_cast_center_global()
	var base_dir: Vector2 = _player.get_facing_vector()
	var targets: Array[EnemyBase] = _weapon_mgr._find_nearby_enemies(580.0, maxi(bolt_count, 1), true, cast_center)
	if not targets.is_empty():
		base_dir = (targets[0].get_torso_global_position() - cast_center).normalized()
	var atk: float = _player.stats.get_attack()
	var bolt_dmg: float = atk * (1.25 if full_circle else 0.95)
	var pierce: int = _player.stats.get_pierce() + 1
	for i: int in range(bolt_count):
		var ang: float = (
			(TAU * float(i) / float(maxi(bolt_count, 1)))
			if full_circle
			else ((float(i) - float(bolt_count - 1) * 0.5) * 0.24)
		)
		var b_dir: Vector2 = base_dir.rotated(ang)
		var b_target: EnemyBase = targets[i % targets.size()] if not targets.is_empty() else null
		var b_origin: Vector2 = _player.get_hand_cast_origin_global(b_dir)
		_on_friendly_projectile_requested({
			"origin": b_origin,
			"dir": b_dir,
			"speed": 520.0 if full_circle else 540.0,
			"damage": bolt_dmg,
			"is_crit": full_circle,
			"knockback": 65.0,
			"pierce": pierce,
			"infinite_pierce": false,
			"motion_type": CombatProjectile.MotionType.HOMING,
			"weapon_id": &"w01_firefly_bolt",
			"lifetime": 1.65,
			"scale": 1.38 if full_circle else 1.28,
			"target": b_target,
			"tint": Color(1.0, 0.92, 0.52, 1.0),
			"cuts_enemy_light_orbs": true,
		})


func _on_friendly_projectile_requested(spec: Dictionary) -> void:
	RunCombatOps._on_friendly_projectile_requested(self, spec)


func _register_unified_weapon_fields() -> void:
	_weapon_fields.clear()
	var ctx: Dictionary = {
		"stage": _stage,
		"player": _player,
		"spatial_grid": _spatial_grid,
		"projectiles": _active_projectiles,
	}
	# Index strictly by WeaponSpec.DeliveryStyle (zero hardcoded weapon_id coupling!)
	var pairs: Array = [
		[WeaponSpec.DeliveryStyle.DIRECTIONAL_FISSURE, _hearth_pulse_field],
		[WeaponSpec.DeliveryStyle.PROXIMITY_MINE, _molten_mine_field],
		[WeaponSpec.DeliveryStyle.ALTERNATING_SWEEP_THRUST, _tide_halberd_field],
		[WeaponSpec.DeliveryStyle.ANCHOR_HARPOON, _tidal_harpoon_field],
	]
	for pair: Variant in pairs:
		var style_code: int = int(pair[0])
		var fld: WeaponFieldBase = pair[1] as WeaponFieldBase
		if fld == null:
			continue
		fld.bind_context(ctx)
		if not fld.combat_hit_requested.is_connected(_on_field_combat_hit_requested):
			fld.combat_hit_requested.connect(_on_field_combat_hit_requested)
		if not fld.orb_cut_requested.is_connected(_on_echo_bell_orb_cut):
			fld.orb_cut_requested.connect(_on_echo_bell_orb_cut)
		if not fld.field_effect_requested.is_connected(_on_field_effect_requested):
			fld.field_effect_requested.connect(_on_field_effect_requested)
		_weapon_fields[style_code] = fld


func _on_weapon_field_triggered(weapon_id: StringName, spec: Dictionary) -> void:
	var wdef: WeaponData = ContentRegistry.get_weapon(weapon_id)
	if wdef == null:
		return
	var style_code: int = wdef.get_compiled_spec().delivery_style
	var fld: WeaponFieldBase = _weapon_fields.get(style_code) as WeaponFieldBase
	if fld != null:
		fld.trigger_from_spec(spec)


func _on_field_combat_hit_requested(req: Dictionary) -> void:
	var enemy: EnemyBase = req.get("enemy") as EnemyBase
	if enemy == null or not is_instance_valid(enemy) or not enemy.visible:
		return
	var wid: StringName = req.get("weapon_id", &"") as StringName
	enemy.receive_combat_hit(
		float(req.get("damage", 10.0)),
		bool(req.get("is_crit", false)),
		req.get("knockback", Vector2.ZERO) as Vector2,
		req.get("origin", Vector2.ZERO) as Vector2,
		wid,
		bool(req.get("bypass_front_block", false)),
		bool(req.get("is_dot_tick", false)),
		int(req.get("surface_fx", 0))
	)
	if bool(req.get("mark_friendly_zone", false)) and is_instance_valid(enemy) and enemy.visible:
		enemy.mark_in_friendly_zone(
			0.85, _weapon_mgr != null and _weapon_mgr.has_mechanic_flag(&"zone_burn_vuln")
		)
	if bool(req.get("break_guard", false)) and is_instance_valid(enemy) and enemy.visible:
		if enemy.enemy_data != null and enemy.enemy_data.trait_front_block:
			enemy.apply_marrow_stun(0.75, 5.0)


func _on_field_effect_requested(evt: Dictionary) -> void:
	var kind: StringName = evt.get("kind", &"") as StringName
	var pos: Vector2 = evt.get("pos", Vector2.ZERO) as Vector2
	var trauma: float = float(evt.get("trauma", 0.0))
	if trauma > 0.0:
		_add_trauma(trauma)
	match kind:
		&"hearth_pulse":
			AudioManager.play_sfx_named("oil_pool_burn", "SFX_Weapon", 0.06, -4.5, 0.92)
		&"hearth_flare":
			AudioManager.play_sfx_named("meteor_impact", "SFX_Weapon", 0.04, -4.0, 1.12)
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(pos)
			if bool(evt.get("grant_shield", false)) and _player != null:
				var hc: HealthComponent = _player.get_health_component()
				if hc != null and not hc.is_dead:
					var gain: float = float(evt.get("shield_amount", 12.0)) * _player.midnight_sustain_mult
					var allow_over: bool = hc.max_shield <= 0.5
					var temp_cap: float = float(evt.get("temp_shield_cap", 24.0))
					hc.add_shield(gain, allow_over, temp_cap)
		&"mine_place":
			AudioManager.play_sfx_named("ui_click", "SFX_Weapon", 0.08, -9.0, 0.78)
		&"mine_blast":
			AudioManager.play_sfx_named("oil_flask_shatter", "SFX_Weapon", 0.06, -4.0, 0.88)
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(pos)
		&"halberd_sweep":
			AudioManager.play_sfx_named("dash", "SFX_Weapon", 0.06, -5.0, 0.84)
		&"halberd_thrust":
			AudioManager.play_sfx_named("rust_guard_slam", "SFX_Weapon", 0.05, -6.0, 1.28)
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(pos)
		&"aland_axe_whirlwind":
			var wpitch: float = float(evt.get("pitch", 1.0))
			AudioManager.play_sfx_named("dash", "SFX_Weapon", 0.05, -4.5, wpitch)
		&"aland_axe_throw":
			AudioManager.play_sfx_named("oil_flask_throw", "SFX_Priority", 0.04, -1.5, 0.78)
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(pos + Vector2(0.0, -24.0))
			_spawn_floating_text(pos + PLAYER_OVERHEAD_TEXT_OFFSET, "破渊投掷!", Color(1.0, 0.90, 0.45, 1.0), 1.0)
		&"aland_axe_land":
			AudioManager.play_sfx_named("rust_guard_slam", "SFX_Priority", 0.04, -1.0, 0.86)
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(pos)
		&"aland_axe_explode":
			AudioManager.play_sfx_named("meteor_impact", "SFX_Priority", 0.03, 1.0, 0.85)
			if _vfx_pool != null:
				_vfx_pool.emit_star_reliquary_burst(pos + Vector2(0.0, -16.0), 1.45)
				_vfx_pool.emit_warm_burst(pos)
			_spawn_floating_text(pos + Vector2(0.0, -54.0), "破渊崩裂!", Color(1.0, 0.84, 0.30, 1.0), 1.18)
		&"harpoon_throw":
			AudioManager.play_sfx_named("oil_flask_throw", "SFX_Weapon", 0.05, -5.5, 1.18)
		&"harpoon_anchor":
			AudioManager.play_sfx_named("block_metal", "SFX_Weapon", 0.06, -5.0, 1.15)


func _on_projectile_ricochet_finale(
	proj: CombatProjectile, world_pos: Vector2, burst_dmg: float, burst_rad: float
) -> void:
	if _vfx_pool != null:
		_vfx_pool.emit_custom_vfx(
			VFX_REWIND_CROSS_FRAMES, &"w13_rewind_cross", world_pos, 0.0, Vector2(1.1, 1.1), 14
		)
	AudioManager.play_sfx_named("wall_star_ricochet", "SFX_Weapon", 0.04, -3.0, 1.35)
	_add_trauma(0.05)
	_spatial_grid.query_ellipse_ground(world_pos, burst_rad, 0.62, 8.0, _grid_query_scratch, false)
	for enemy: EnemyBase in _grid_query_scratch:
		if is_instance_valid(enemy) and enemy.visible:
			enemy.receive_combat_hit(burst_dmg, proj.is_crit, Vector2.ZERO, world_pos, proj.weapon_id, true)


func _on_projectile_sword_judgement(
	proj: CombatProjectile, world_pos: Vector2, burst_dmg: float, burst_rad: float
) -> void:
	if _vfx_pool != null:
		_vfx_pool.emit_custom_vfx(
			VFX_JUDGEMENT_CROSS_FRAMES, &"w14_judgement_cross", world_pos, 0.0, Vector2(1.25, 1.25), 14
		)
	AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Weapon", 0.04, -3.5, 1.12)
	_add_trauma(0.065)
	_spatial_grid.query_ellipse_ground(world_pos, burst_rad, 0.62, 8.0, _grid_query_scratch, false)
	for enemy: EnemyBase in _grid_query_scratch:
		if is_instance_valid(enemy) and enemy.visible:
			enemy.receive_combat_hit(
				burst_dmg * 0.55, proj.is_crit, Vector2.ZERO, world_pos, proj.weapon_id, true
			)


func _on_friendly_zone_requested(spec: Dictionary) -> void:
	var inst: Node = _hazard_pool.acquire()
	if inst == null or not (inst is GroundHazard):
		return
	var hz: GroundHazard = inst as GroundHazard
	if not hz.expired.is_connected(_on_hazard_expired):
		hz.expired.connect(_on_hazard_expired)
		hz.triggered_hit.connect(_on_hazard_triggered_hit)
	if not hz.spatial_pulse_requested.is_connected(_on_friendly_zone_pulse):
		hz.spatial_pulse_requested.connect(_on_friendly_zone_pulse)
	hz.setup_friendly_zone(
		spec.get("pos", _player.global_position) as Vector2,
		float(spec.get("radius", 96.0)),
		float(spec.get("damage", 16.0)),
		float(spec.get("duration", 2.0)),
		spec.get("weapon_id", &"") as StringName,
		bool(spec.get("cut_orbs", false)),
		spec.get("visual_spec") as VisualSpec,
		spec.get("tint", Color(1.0, 0.94, 0.72, 0.72)) as Color
	)


func _on_friendly_zone_pulse(hz: GroundHazard) -> void:
	if hz == null or not is_instance_valid(hz) or hz.is_enemy:
		return
	var zpos: Vector2 = hz.global_position
	var zrad: float = hz.radius
	if hz.cuts_enemy_orbs:
		for ep: CombatProjectile in _active_projectiles.duplicate():
			if ep != null and is_instance_valid(ep) and ep.visible and ep.is_enemy and ep.cuttable:
				var rel_o: Vector2 = ep.global_position - zpos
				if Vector2(rel_o.x, rel_o.y / GroundHazard.PERSPECTIVE_Y).length() <= zrad:
					_on_echo_bell_orb_cut(ep, ep.global_position, rel_o.normalized())
	_spatial_grid.query_ellipse_ground(
		zpos, zrad, GroundHazard.PERSPECTIVE_Y, 6.0, _grid_query_scratch, true
	)
	var targets: Array[EnemyBase] = _grid_query_scratch.duplicate()
	var wdef: WeaponData = ContentRegistry.get_weapon(hz.weapon_id)
	var wspec: WeaponSpec = wdef.get_compiled_spec() if wdef != null else null
	var atk_v: float = _player.stats.get_attack() if _player != null else 18.0
	for enemy: EnemyBase in targets:
		if enemy == null or not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var res_z: Dictionary = enemy.receive_combat_hit(
			hz.damage, false, Vector2.ZERO, zpos, hz.weapon_id, true, true
		)
		if is_instance_valid(enemy) and enemy.visible:
			enemy.mark_in_friendly_zone(
				0.85, _weapon_mgr != null and _weapon_mgr.has_mechanic_flag(&"zone_burn_vuln")
			)
			if bool(res_z.get("landed", false)) and wspec != null and wspec.apply_status_id != &"":
				StatusTable.try_apply_named_status(
					enemy,
					wspec.apply_status_id,
					wspec.apply_status_duration,
					wspec.apply_status_magnitude,
					hz.weapon_id,
					atk_v
				)


func _on_orbit_hit_requested(
	hurtbox: HurtboxComponent, dmg: float, is_crit: bool, kb: Vector2, weapon_id: StringName,
	origin: Vector2
) -> void:
	var owner_node: Node = hurtbox.owner
	if owner_node is EnemyBase:
		(owner_node as EnemyBase).receive_combat_hit(dmg, is_crit, kb, origin, weapon_id)


func _on_star_wedge_requested(spec: Dictionary) -> void:
	if _star_wedge_field == null:
		return
	var raw_pos: Vector2 = spec.get("pos", _player.global_position) as Vector2
	var desired_pos: Vector2 = (
		_stage.resolve_aoe_drop_position(
			raw_pos,
			StageBalance.AOE_DEFAULT_CORE_RADIUS_PX,
			StarWedgeField.SINGLE_WEDGE_RADIUS * float(spec.get("area_mult", 1.0))
		)
		if (_stage != null and not _in_pocket_trial)
		else _clamp_to_stage(raw_pos)
	)
	_star_wedge_field.summon_wedge(
		desired_pos,
		int(spec.get("level", 1)),
		bool(spec.get("awakened", false)),
		float(spec.get("base_attack_damage", 18.0)),
		bool(spec.get("is_crit", false)),
		float(spec.get("area_mult", 1.0))
	)


func _on_wedge_hit_requested(
	hurtbox: HurtboxComponent, dmg: float, is_crit: bool, kb: Vector2, weapon_id: StringName,
	origin: Vector2
) -> void:
	var owner_node: Node = hurtbox.owner
	if owner_node is EnemyBase:
		(owner_node as EnemyBase).receive_combat_hit(dmg, is_crit, kb, origin, weapon_id, true)


func _on_circuit_detonated(
	center_pos: Vector2, awakened: bool, poly_floor: PackedVector2Array
) -> void:
	AudioManager.play_sfx_named("overload", "SFX_Weapon", 0.05, -2.0)
	_vfx_pool.emit_warm_burst(center_pos)
	_add_trauma(0.36 if awakened else 0.24)
	if awakened:
		for proj: CombatProjectile in _active_projectiles.duplicate():
			if is_instance_valid(proj) and proj.visible and proj.is_enemy and proj.cuttable:
				if StarWedgeField.is_point_in_or_near_polygon(proj.global_position, poly_floor, 28.0):
					_release_projectile(proj)


func _on_echo_bell_requested(spec: Dictionary) -> void:
	if _echo_bell_field == null:
		return
	_echo_bell_field.trigger_bell_wave(
		_player,
		spec.get("origin", _player.global_position) as Vector2,
		int(spec.get("level", 1)),
		bool(spec.get("awakened", false)),
		float(spec.get("damage", 18.0)),
		bool(spec.get("is_crit", false)),
		float(spec.get("radius", 155.0)),
		float(spec.get("knockback", 220.0))
	)


func _on_echo_bell_wave_hit(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	origin: Vector2,
	apply_vuln: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var res: Dictionary = enemy.receive_combat_hit(dmg, is_crit, kb, origin, EchoBellField.WEAPON_ID)
	if apply_vuln and bool(res.get("landed", false)):
		var newly_applied: bool = enemy.apply_bell_resonance(
			EchoBellField.ELITE_VULN_DURATION_SEC,
			EchoBellField.ELITE_VULN_BONUS_PCT
		)
		if newly_applied:
			_spawn_floating_text(
				enemy.get_torso_global_position() + Vector2(0.0, -34.0),
				"震荡易伤",
				Color(0.549, 0.878, 0.922, 1.0),
				1.04
			)


func _on_echo_bell_orb_cut(
	proj: CombatProjectile, world_pos: Vector2, outward_dir: Vector2
) -> void:
	if proj != null and is_instance_valid(proj):
		_release_projectile(proj)
	if _vfx_pool != null:
		_vfx_pool.emit_sonic_cut_spark(world_pos, outward_dir)
	var now_sec: float = _get_total_elapsed_sec()
	if now_sec - _last_orb_cut_sfx_sec >= 0.09:
		_last_orb_cut_sfx_sec = now_sec
		AudioManager.play_sfx_named("sonic_orb_shatter", "SFX_Impact", 0.08, -6.5)
	if _weapon_mgr != null and _player != null:
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_ORB_CUT,
			{"player": _player, "world_pos": world_pos, "dir": outward_dir}
		)


func _on_echo_bell_chime_pulsed(
	world_pos: Vector2, pulse_idx: int, is_awakened: bool, is_finale: bool
) -> void:
	if is_finale:
		AudioManager.play_sfx_named("echo_bell_awakened", "SFX_Weapon", 0.02, -2.5)
	elif is_awakened:
		# Soft-rising ethereal buildup on wave 1 (-9 dB) -> wave 2 (-6 dB) before finale bloom
		var build_db: float = -9.0 if pulse_idx == 0 else -6.0
		AudioManager.play_sfx_named("fire_bell", "SFX_Weapon", 0.03, build_db)
	else:
		AudioManager.play_sfx_named("fire_bell", "SFX_Weapon", 0.04, -2.0)
	if is_finale:
		_add_trauma(0.18)
		if _vfx_pool != null:
			_vfx_pool.emit_warm_burst(world_pos)
	elif is_awakened:
		_add_trauma(0.08 if pulse_idx == 1 else 0.05)
	else:
		_add_trauma(0.05)


func _on_meteor_rain_requested(strikes: Array[Dictionary]) -> void:
	if _meteor_rain_field == null:
		return
	var clamped: Array[Dictionary] = []
	for item: Dictionary in strikes:
		var copy_item: Dictionary = item.duplicate()
		var raw_pos: Vector2 = item.get("target_pos", _player.global_position) as Vector2
		var m_rad: float = float(item.get("radius", 68.0))
		copy_item["target_pos"] = (
			_stage.resolve_aoe_drop_position(raw_pos, 24.0, m_rad)
			if (_stage != null and not _in_pocket_trial)
			else _clamp_to_stage(raw_pos)
		)
		clamped.append(copy_item)
	_meteor_rain_field.trigger_meteor_volley(clamped)


func _on_meteor_hit_requested(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	impact_pos: Vector2,
	_is_aftershock: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.receive_combat_hit(
		dmg, is_crit, kb, impact_pos, MeteorRainField.WEAPON_ID, true, false, EnemyBase.SurfaceFxMode.BURN
	)


func _on_meteor_crater_tick_requested(
	enemy: EnemyBase,
	dmg: float,
	crater_pos: Vector2
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.receive_combat_hit(
		dmg, false, Vector2.ZERO, crater_pos,
		MeteorRainField.WEAPON_ID, true, true, EnemyBase.SurfaceFxMode.BURN
	)
	if is_instance_valid(enemy) and enemy.visible:
		enemy.mark_in_friendly_zone(
			0.85, _weapon_mgr != null and _weapon_mgr.has_mechanic_flag(&"zone_burn_vuln")
		)


func _on_meteor_impact_pulsed(
	world_pos: Vector2,
	_radius: float,
	is_awakened: bool,
	is_aftershock: bool
) -> void:
	if is_aftershock:
		_add_trauma(0.04)
	else:
		_add_trauma(0.09 if is_awakened else 0.06)
		if _vfx_pool != null:
			_vfx_pool.emit_warm_burst(world_pos)


func _on_soul_butterfly_requested(spec: Dictionary) -> void:
	if _soul_butterfly_field == null:
		return
	_soul_butterfly_field.spawn_butterfly_volley(spec)


func _on_soul_butterfly_hit_requested(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	origin_pos: Vector2,
	is_burst: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.receive_combat_hit(dmg, is_crit, kb, origin_pos, SoulButterflyField.WEAPON_ID)
	if is_burst:
		_add_trauma(0.03)


func _on_soul_butterfly_heal_requested(heal_amount: float, _wisp_pos: Vector2) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var hc: HealthComponent = _player.get_health_component()
	if hc == null or hc.is_dead:
		return
	var scaled_heal: float = maxf(1.0, round(heal_amount * _player.midnight_sustain_mult))
	var actual_gained: float = hc.heal(scaled_heal)
	_player.play_empower_absorb_feedback(Color(0.68, 0.96, 1.0, 1.0))
	AudioManager.play_sfx_named("stardust_soft", "SFX_UI", 0.05, -7.5)
	if actual_gained > 0.05:
		_spawn_floating_text(
			_player.get_body_center_global() + PLAYER_OVERHEAD_TEXT_OFFSET,
			"+%d HP" % maxi(1, int(round(actual_gained))),
			Color(0.62, 0.98, 0.86, 1.0),
			0.92
		)


func _on_thunder_spire_requested(drops: Array[Dictionary]) -> void:
	if _thunder_spire_field == null:
		return
	var clamped: Array[Dictionary] = []
	for item: Dictionary in drops:
		var entry: Dictionary = item.duplicate()
		var raw_p: Vector2 = entry.get("target_pos", Vector2.ZERO) as Vector2
		var s_rad: float = float(entry.get("radius", 78.0))
		if _stage != null and not _in_pocket_trial:
			entry["target_pos"] = _stage.resolve_aoe_drop_position(
				raw_p, StageBalance.AOE_DEFAULT_CORE_RADIUS_PX, s_rad
			)
		else:
			entry["target_pos"] = _clamp_to_stage(raw_p)
		clamped.append(entry)
	_thunder_spire_field.spawn_thunder_volley(clamped)


func _on_thunder_spire_hit_requested(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	origin_pos: Vector2,
	apply_paralysis: bool,
	is_slam: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.receive_combat_hit(
		dmg,
		is_crit,
		kb,
		origin_pos,
		ThunderSpireField.WEAPON_ID,
		true,
		not is_slam,
		EnemyBase.SurfaceFxMode.ELECTRIC
	)
	if apply_paralysis and is_instance_valid(enemy) and enemy.visible:
		enemy.apply_micro_paralysis()
	if not is_slam and is_instance_valid(enemy) and enemy.visible:
		enemy.mark_in_friendly_zone(
			0.85, _weapon_mgr != null and _weapon_mgr.has_mechanic_flag(&"zone_burn_vuln")
		)


func _on_thunder_spire_slammed(_world_pos: Vector2, is_awakened: bool, is_finale: bool) -> void:
	if is_finale:
		_add_trauma(0.11)
	else:
		_add_trauma(0.07 if is_awakened else 0.045)


func _on_thunder_spire_pull_requested(enemy: EnemyBase, center: Vector2) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.apply_thunder_pull(
		center,
		SkillBalance.THUNDER_AWAKENED_PULL_SPEED_NORMAL,
		SkillBalance.THUNDER_AWAKENED_PULL_SPEED_ELITE,
		SkillBalance.THUNDER_AWAKENED_PULL_MIN_RADIUS_PX
	)


func _on_oil_flask_requested(throws: Array[Dictionary]) -> void:
	if _oil_flask_field == null:
		return
	var clamped: Array[Dictionary] = []
	for item: Dictionary in throws:
		var entry: Dictionary = item.duplicate()
		var raw_p: Vector2 = entry.get("target_pos", Vector2.ZERO) as Vector2
		var p_rad: float = float(entry.get("radius", 62.0))
		if _stage != null and not _in_pocket_trial:
			entry["target_pos"] = _stage.resolve_aoe_drop_position(raw_p, 24.0, p_rad)
		else:
			entry["target_pos"] = _clamp_to_stage(raw_p)
		clamped.append(entry)
	_oil_flask_field.spawn_flask_volley(clamped)


func _on_oil_flask_hit_requested(
	enemy: EnemyBase,
	dmg: float,
	is_crit: bool,
	kb: Vector2,
	origin_pos: Vector2,
	is_dot_tick: bool,
	apply_oil_slow: bool
) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.receive_combat_hit(
		dmg,
		is_crit,
		kb,
		origin_pos,
		OilFlaskField.WEAPON_ID,
		true,
		is_dot_tick,
		EnemyBase.SurfaceFxMode.BURN
	)
	if is_dot_tick and is_instance_valid(enemy) and enemy.visible:
		enemy.mark_in_friendly_zone(
			0.85, _weapon_mgr != null and _weapon_mgr.has_mechanic_flag(&"zone_burn_vuln")
		)
	if apply_oil_slow and is_instance_valid(enemy) and enemy.visible:
		enemy.apply_oil_slow(
			SkillBalance.FLASK_AWAKENED_SLOW_DURATION_SEC,
			SkillBalance.FLASK_AWAKENED_SLOW_NORMAL,
			SkillBalance.FLASK_AWAKENED_SLOW_ELITE,
			SkillBalance.FLASK_AWAKENED_SLOW_BOSS
		)


func _on_oil_flask_shattered(world_pos: Vector2, is_awakened: bool, is_subpool: bool) -> void:
	if not is_subpool:
		_add_trauma(0.055 if is_awakened else 0.035)
		if _vfx_pool != null:
			_vfx_pool.emit_warm_burst(world_pos + Vector2(0.0, -6.0))


func _count_active_elites() -> int:
	var count: int = 0
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible and enemy.enemy_data != null:
			if enemy.enemy_data.tier == EnemyData.Tier.ELITE:
				count += 1
	return count


func _on_projectile_despawned(proj: CombatProjectile) -> void:
	_release_projectile(proj)


func _on_projectile_hit_hurtbox(proj: CombatProjectile, target_hurtbox: HurtboxComponent) -> void:
	RunCombatOps._on_projectile_hit_hurtbox(self, proj, target_hurtbox)


func _on_hazard_expired(hazard: GroundHazard) -> void:
	_hazard_pool.release(hazard)


func _on_hazard_triggered_hit(
	target_hurtbox: HurtboxComponent, dmg: float, weapon_id: StringName, is_enemy: bool
) -> void:
	var owner_node: Node = target_hurtbox.owner
	if is_enemy:
		if owner_node == _player:
			target_hurtbox.receive_hit(dmg, Vector2.ZERO, null)
	else:
		if owner_node is EnemyBase:
			var enemy_node: EnemyBase = owner_node as EnemyBase
			var kb: Vector2 = Vector2.ZERO
			var kb_wd: WeaponData = ContentRegistry.get_weapon(weapon_id)
			if kb_wd != null and kb_wd.knockback > 0.0:
				var push_dir: Vector2 = (enemy_node.global_position - _player.global_position).normalized()
				kb = push_dir * kb_wd.knockback
			enemy_node.receive_combat_hit(dmg, false, kb, _player.global_position, weapon_id, true)


func _on_enemy_damage_taken(
	enemy: EnemyBase, amount: float, is_crit: bool, world_pos: Vector2, weapon_id: StringName
) -> void:
	if _player != null and is_instance_valid(_player):
		_player.notify_combat_hit(weapon_id, is_crit)
	RunCombatOps._on_enemy_damage_taken(self, enemy, amount, is_crit, world_pos, weapon_id)


func _try_proc_weapon_marrow_on_enemy(
	enemy: EnemyBase, world_pos: Vector2, weapon_id: StringName
) -> void:
	RunCombatOps._try_proc_weapon_marrow_on_enemy(self, enemy, world_pos, weapon_id)


func _on_enemy_marrow_burn_ticked(
	enemy: EnemyBase,
	amount: float,
	world_pos: Vector2,
	weapon_id: StringName
) -> void:
	_weapon_mgr.record_damage(weapon_id, amount)
	_spawn_enemy_damage_text(
		enemy, amount, false, world_pos + Vector2(0.0, -4.0), Color(1.0, 0.60, 0.28, 1.0), 0.88
	)
	if _weapon_mgr != null and _player != null and enemy != null and is_instance_valid(enemy):
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_DOT_TICK,
			{
				"player": _player,
				"enemy": enemy,
				"world_pos": world_pos,
				"weapon_id": weapon_id,
				"trigger_depth": 1,
			}
		)


func _on_enemy_frozen_deflected(enemy: EnemyBase, world_pos: Vector2) -> void:
	var now_sec: float = _get_total_elapsed_sec()
	var key: int = (
		enemy.spawn_serial_id
		if (enemy != null and enemy.spawn_serial_id > 0)
		else (enemy.get_instance_id() if enemy != null else 0)
	)
	var last_sec: float = float(_frozen_feedback_sec.get(key, -99.0))
	if now_sec - last_sec < 0.22:
		return
	_frozen_feedback_sec[key] = now_sec
	_vfx_pool.emit_sonic_cut_spark(world_pos, Vector2.UP)
	_spawn_floating_text(world_pos + Vector2(0.0, -22.0), "霜封", Color(0.58, 0.96, 1.0, 1.0), 0.92)


func _on_enemy_blocked_hit(enemy: EnemyBase, world_pos: Vector2) -> void:
	if _weapon_mgr != null and _player != null and enemy != null and is_instance_valid(enemy):
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_HIT_BLOCKED,
			{
				"player": _player,
				"enemy": enemy,
				"world_pos": world_pos,
				"trigger_depth": enemy.get_last_hit_trigger_depth(),
			}
		)
	var now_sec: float = _get_total_elapsed_sec()
	var key: int = (
		enemy.spawn_serial_id
		if (enemy != null and enemy.spawn_serial_id > 0)
		else (enemy.get_instance_id() if enemy != null else 0)
	)
	var last_sec: float = float(_block_feedback_sec.get(key, -99.0))
	if now_sec - last_sec < 0.16:
		return
	_block_feedback_sec[key] = now_sec
	# Enemy frontal [铁壁] block is intentionally silent (visual spark + shield flash + "格挡!" text only)
	var to_attacker: Vector2 = -enemy.get_last_hit_dir() if enemy != null else Vector2.LEFT
	_vfx_pool.emit_block_impact(world_pos, to_attacker)
	_spawn_floating_text(world_pos + Vector2(0.0, -22.0), "格挡!", Color(0.76, 0.84, 0.96, 1.0), 1.0)


func _on_enemy_cast_orb(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool
) -> void:
	var inst: Node = _proj_pool.acquire()
	if inst == null or not (inst is CombatProjectile):
		return
	var proj: CombatProjectile = inst as CombatProjectile
	proj.proj_serial_id = _next_proj_serial_id
	_next_proj_serial_id += 1
	proj.enable_batch_mode(_spatial_grid, null if _in_pocket_trial else _stage)
	if not proj.despawned.is_connected(_on_projectile_despawned):
		proj.despawned.connect(_on_projectile_despawned)
		proj.hit_hurtbox.connect(_on_projectile_hit_hurtbox)
		proj.hit_world_wall.connect(_on_projectile_hit_world_wall)
	proj.setup_enemy(
		origin, direction, speed, damage, cuttable, MonsterBalance.ENEMY_ORB_LIFETIME_SEC, 1.05
	)
	_active_projectiles.append(proj)


func _on_enemy_cast_sigil(target_pos: Vector2, radius: float, damage: float) -> void:
	var inst: Node = _hazard_pool.acquire()
	if inst == null or not (inst is GroundHazard):
		return
	var safe_pos: Vector2 = target_pos
	if _stage != null and not _in_pocket_trial:
		safe_pos = _stage.resolve_aoe_drop_position(target_pos, 22.0, radius)
	var hz: GroundHazard = inst as GroundHazard
	if not hz.expired.is_connected(_on_hazard_expired):
		hz.expired.connect(_on_hazard_expired)
		hz.triggered_hit.connect(_on_hazard_triggered_hit)
	hz.setup_enemy_sigil(safe_pos, radius, damage, MonsterBalance.SIGIL_TELEGRAPH_SEC)


func _prewarm_active_region_enemies() -> void:
	var rkey: String = _get_active_region_key()
	var rdef: RegionData = ContentRegistry.get_region(StringName(rkey))
	var to_pack: Array[EnemyData] = []
	if rdef != null:
		for eid_n: StringName in rdef.normal_pool:
			var ed: EnemyData = load_enemy_data_by_id(eid_n)
			if ed != null:
				to_pack.append(ed)
		for eid_e: StringName in rdef.elite_pool:
			var ed2: EnemyData = load_enemy_data_by_id(eid_e)
			if ed2 != null:
				to_pack.append(ed2)
	if ENEMY_RAT != null:
		BalanceSync.apply_to_enemy(ENEMY_RAT)
		_enemy_data_cache[&"star_rat"] = ENEMY_RAT
		to_pack.append(ENEMY_RAT)
	if rdef != null and rdef.miniboss_id != &"":
		load_enemy_data_by_id(rdef.miniboss_id)
	if rdef != null and rdef.boss_id != &"":
		load_enemy_data_by_id(rdef.boss_id)
	EnemyAtlasPacker.pack_region_enemies(rkey, to_pack)


func load_enemy_data_by_id(enemy_id: StringName) -> EnemyData:
	if _enemy_data_cache.has(enemy_id):
		return _enemy_data_cache[enemy_id] as EnemyData
	var reg_e: EnemyData = ContentRegistry.get_enemy(enemy_id)
	if reg_e != null:
		BalanceSync.ensure_enemy_synced(reg_e)
		_enemy_data_cache[enemy_id] = reg_e
		return reg_e
	var path: String = "res://entities/enemies/data/%s.tres" % String(enemy_id)
	if not ResourceLoader.exists(path):
		return null
	var edata: EnemyData = load(path) as EnemyData
	if edata != null:
		BalanceSync.apply_to_enemy(edata)
		_enemy_data_cache[enemy_id] = edata
	return edata


func get_active_enemies() -> Array[EnemyBase]:
	return _active_enemies


func _count_active_summoned_minions() -> int:
	var cnt: int = 0
	for enemy: EnemyBase in _active_enemies:
		if is_instance_valid(enemy) and enemy.visible and enemy.is_summoned_minion():
			cnt += 1
	return cnt


func _on_enemy_hazard_requested(
	kind: StringName, pos: Vector2, radius: float, damage: float, duration: float
) -> void:
	# Reserve top 12 slots in HazardPool (96 max) for high-danger sigils / mines
	var is_high_prio: bool = (
		kind == &"phosphor_mine"
		or kind == &"time_echo"
		or kind == &"fake_lure_trap"
		or kind == &"shock_ring"
	)
	if not is_high_prio and _hazard_pool.get_active_count() >= 84:
		return
	var inst: Node = _hazard_pool.acquire()
	if inst == null or not (inst is GroundHazard):
		return
	var safe_pos: Vector2 = pos
	if _stage != null and not _in_pocket_trial:
		safe_pos = _stage.resolve_aoe_drop_position(pos, 18.0, radius)
	var hz: GroundHazard = inst as GroundHazard
	if not hz.expired.is_connected(_on_hazard_expired):
		hz.expired.connect(_on_hazard_expired)
		hz.triggered_hit.connect(_on_hazard_triggered_hit)
	hz.setup_enemy_hazard(kind, safe_pos, radius, damage, duration, _player)


func _on_enemy_minion_spawn_requested(enemy_id: StringName, pos: Vector2, count: int) -> void:
	var edata: EnemyData = load_enemy_data_by_id(enemy_id)
	if edata == null or count <= 0:
		return
	var cur_summoned: int = _count_active_summoned_minions()
	var room_total: int = maxi(0, TimelineBalance.ACTIVE_ENEMY_CAP_HARD - _active_enemies.size())
	var room_summon: int = maxi(0, 16 - cur_summoned)
	var spawn_n: int = mini(count, mini(room_total, room_summon))
	for i: int in range(spawn_n):
		var ang: float = float(i) * TAU / float(maxi(1, spawn_n)) + _vfx_rng.randf_range(-0.3, 0.3)
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * _vfx_rng.randf_range(18.0, 38.0)
		var s_pos: Vector2 = _clamp_to_stage(pos + off)
		var minion: EnemyBase = _spawn_single_enemy(edata, s_pos)
		if minion != null:
			minion.mark_summoned()


var _last_enemy_sfx_sec: float = -99.0


func _on_enemy_sfx_requested(sfx_key: String, _world_pos: Vector2) -> void:
	if sfx_key.is_empty():
		return
	var now_sec: float = _get_total_elapsed_sec()
	if now_sec - _last_enemy_sfx_sec < 0.08:
		return
	_last_enemy_sfx_sec = now_sec
	AudioManager.play_sfx_named(sfx_key, "SFX_Impact", 0.04, -2.5)


func _on_enemy_tempo_requested(tempo_mult: float, duration_sec: float) -> void:
	_enemy_proj_tempo_mult = clampf(tempo_mult, 0.35, 1.85)
	_enemy_proj_tempo_timer = maxf(0.4, duration_sec)
	if _hud != null:
		var lbl: String = "十三响 · 敌弹骤缓！" if _enemy_proj_tempo_mult < 1.0 else "十三响 · 敌弹急拍！"
		_hud.show_alert(&"danger", lbl, 1.8)


func _on_enemy_reverse_orb_requested(
	origin: Vector2, direction: Vector2, speed: float, damage: float, cuttable: bool
) -> void:
	var inst: Node = _proj_pool.acquire()
	if inst == null or not (inst is CombatProjectile):
		return
	var proj: CombatProjectile = inst as CombatProjectile
	proj.proj_serial_id = _next_proj_serial_id
	_next_proj_serial_id += 1
	proj.enable_batch_mode(_spatial_grid, null if _in_pocket_trial else _stage)
	if not proj.despawned.is_connected(_on_projectile_despawned):
		proj.despawned.connect(_on_projectile_despawned)
		proj.hit_hurtbox.connect(_on_projectile_hit_hurtbox)
		proj.hit_world_wall.connect(_on_projectile_hit_world_wall)
	proj.setup_enemy(origin, direction, speed, damage, cuttable, 3.6, 1.0)
	proj.motion_type = CombatProjectile.MotionType.REVERSE_NEEDLE
	_active_projectiles.append(proj)


func _on_projectile_hit_world_wall(
	proj: CombatProjectile,
	world_pos: Vector2,
	wall_normal: Vector2,
	bounced: bool
) -> void:
	if _vfx_pool != null:
		if proj != null and proj.is_enemy:
			_vfx_pool.emit_crimson_burst(world_pos)
		elif bounced:
			_vfx_pool.emit_sonic_cut_spark(world_pos, wall_normal)
		else:
			_vfx_pool.emit_warm_burst(world_pos, wall_normal)
	# Only special wall-ricochet mechanics (W11 Star Prism mirror-bank / W12 Boomerang rebound) play
	# SFX;
	# ordinary bolts & enemy orbs dissipating on high walls stay silent to preserve combat audio
	# headroom.
	if bounced and (proj == null or not proj.is_enemy):
		var now_sec: float = _get_total_elapsed_sec()
		if now_sec - _last_wall_hit_sfx_sec >= 0.16:
			_last_wall_hit_sfx_sec = now_sec
			AudioManager.play_sfx_named("wall_star_ricochet", "SFX_Impact", 0.04, -4.5)


func _on_player_star_leap_wall_clipped(world_pos: Vector2, wall_normal: Vector2) -> void:
	if _vfx_pool != null:
		_vfx_pool.emit_sonic_cut_spark(world_pos, wall_normal)


func _bind_stage_shrines() -> void:
	if _stage == null:
		return
	for shrine: FixedShrine in _stage.get_fixed_shrines():
		shrine.bind_player(_player)
		if not shrine.shrine_activated.is_connected(_on_shrine_activated):
			shrine.shrine_activated.connect(_on_shrine_activated)
			shrine.shrine_bell_pulsed.connect(_on_shrine_bell_pulsed)
			shrine.shrine_brazier_ticked.connect(_on_shrine_brazier_ticked)
			shrine.shrine_monolith_ticked.connect(_on_shrine_monolith_ticked)
	for mech: WorldMechanism in _stage.get_world_mechanisms():
		if not mech.mechanism_interacted.is_connected(_on_world_mechanism_interacted):
			mech.mechanism_interacted.connect(_on_world_mechanism_interacted)
	for vx: SalvageVortex in _stage.get_salvage_vortices():
		if not vx.salvage_requested.is_connected(_on_salvage_vortex_requested):
			vx.salvage_requested.connect(_on_salvage_vortex_requested)
	for vp: TideVaultPortal in _stage.get_tide_vault_portals():
		if not vp.vault_enter_requested.is_connected(_on_tide_vault_portal_requested):
			vp.vault_enter_requested.connect(_on_tide_vault_portal_requested)


func _on_world_mechanism_interacted(mech: WorldMechanism, res: Dictionary) -> void:
	var msg: String = str(res.get("message", ""))
	if _world_map_overlay != null:
		_world_map_overlay.sync_mechanism_states(GameState.get_all_mechanism_states())
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.2)
		if _vfx_pool != null and mech != null:
			_vfx_pool.emit_warm_burst(mech.global_position + Vector2(0.0, -32.0))
		if mech != null and mech.mechanism_id == &"g2_2_bell_towers":
			_sync_bay_fog_overlay()
		if _hud != null and not msg.is_empty():
			_hud.show_alert(&"gold", msg, 3.6)
	elif _hud != null and not msg.is_empty():
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
		_hud.show_alert(&"danger", msg, 3.4)


func _on_salvage_vortex_requested(vortex: SalvageVortex) -> void:
	if vortex == null:
		return
	var vkey: String = "vortex_%s_%d" % [String(vortex.vortex_id), vortex.get_instance_id()]
	if try_start_safe_island_salvage(vkey):
		vortex.consume_vortex()


func _on_tide_vault_portal_requested(portal: TideVaultPortal, target_vault_id: StringName) -> void:
	if portal == null or _in_pocket_trial:
		return
	portal.mark_entered()
	var m_pool: Array[MarrowData] = _get_active_trial_marrows()
	var marrow: MarrowData = m_pool[0] if not m_pool.is_empty() else null
	enter_sunken_vault_immediate(target_vault_id, marrow)


func _apply_cold_open_locks(
	lock_leap: bool,
	lock_overload: bool,
	lock_xp: bool,
	highlight_stardust: bool = false
) -> void:
	if _player != null:
		_player.tutorial_lock_leap = lock_leap
		_player.tutorial_lock_overload = lock_overload
		_player.tutorial_xp_cap_enabled = lock_xp
	PickupItem.tutorial_stardust_highlight = highlight_stardust
	if not highlight_stardust and _tut_stardust_beacon != null:
		_tut_stardust_beacon.visible = false


func _update_cold_open_stardust_beacon(t_sec: float) -> void:
	if _tut_stardust_beacon == null:
		return
	if not _is_cold_open or _cold_open_phase != COLD_OPEN_PHASE_LEVEL_UP or _player == null:
		_tut_stardust_beacon.visible = false
		return
	var best_item: PickupItem = null
	var best_d2: float = 1e12
	var ppos: Vector2 = _player.global_position
	for item: PickupItem in _active_pickups:
		if item == null or not is_instance_valid(item) or not item.visible:
			continue
		if item.kind != PickupItem.Kind.STARDUST:
			continue
		var d2: float = item.global_position.distance_squared_to(ppos)
		if d2 < best_d2:
			best_d2 = d2
			best_item = item
	if best_item == null:
		_tut_stardust_beacon.visible = false
		return
	_tut_stardust_beacon.visible = true
	_tut_stardust_beacon.global_position = best_item.global_position
	if _tut_stardust_arrow != null:
		_tut_stardust_arrow.position.y = roundf(-22.0 - absf(sin(t_sec * 6.2)) * 9.0)
	if _tut_stardust_halo != null:
		# Inward-contracting glow cycle clearly communicates "walk over to absorb"
		var phase_in: float = 1.0 - fmod(t_sec * 1.6, 1.0)
		var sc: float = 0.14 + 0.24 * phase_in
		_tut_stardust_halo.scale = Vector2(sc, sc)
		_tut_stardust_halo.modulate.a = 0.35 + 0.55 * (1.0 - phase_in)


func _spawn_cold_open_flashing_stardust_ring(radius_base: float = 118.0, count: int = 7) -> void:
	if _player == null:
		return
	var face_dir: Vector2 = Vector2(_player.facing_sign, 0.0)
	if face_dir.length_squared() < 0.01:
		face_dir = Vector2.RIGHT
	var base_ang: float = face_dir.angle()
	for i: int in range(count):
		var frac: float = (float(i) / maxf(1.0, float(count - 1))) - 0.5
		var ang: float = base_ang + frac * 1.65
		var rad: float = radius_base + float(i % 2) * 24.0
		var pos: Vector2 = _clamp_to_stage(_player.global_position + Vector2(cos(ang), sin(ang)) * rad)
		_spawn_pickup(pos, PickupItem.Kind.STARDUST, 3)


func _start_cold_open_skirmish() -> void:
	_is_cold_open = true
	_cold_open_elapsed = 0.0
	_cold_open_phase = COLD_OPEN_PHASE_MOVE
	_cold_open_phase_sec = 0.0
	_cold_open_dash_done = false
	_cold_open_draft_done = false
	_cold_open_q_fired = false
	_cold_open_slowmo_active = false
	_cold_open_slowmo_scale = 1.0
	_cold_open_slowmo_sec = 0.0
	_cold_open_dash_wave_spawned = false
	_cold_open_xp_boosted = false
	_cold_open_recall_beat_shown = false
	_cold_open_miniboss = null
	_cold_open_miniboss_defeated = false
	if _weapon_mgr != null:
		var bonus_w: WeaponData = ContentRegistry.get_weapon(&"w06_orbit_fire")
		if bonus_w != null:
			_weapon_mgr.add_or_upgrade_weapon(bonus_w)
	if _player != null:
		_cold_open_start_pos = _player.global_position
		if _player.current_energy < 1.2:
			_player.add_energy(1.2 - _player.current_energy, true)
	# Step 1 (WASD): lock Space, Q, and XP cap so nothing prematurely interrupts move onboarding!
	_apply_cold_open_locks(true, true, true, false)
	if _tutorial_overlay != null:
		_tutorial_overlay.reset_all()
		_tutorial_overlay.show_story_radio(
			"阿曜",
			"",
			"第一次出北门，旧罗盘好烫！",
			BattleTutorialOverlay.PORTRAIT_YAO,
			5.0
		)
		_tutorial_overlay.show_move_guide()


func _is_cold_open_miniboss_alive() -> bool:
	return _cold_open_miniboss != null and is_instance_valid(_cold_open_miniboss) and _cold_open_miniboss.visible


func _spawn_cold_open_miniboss() -> void:
	if _player == null:
		return
	var face_dir: Vector2 = Vector2(_player.facing_sign, 0.0)
	if face_dir.length_squared() < 0.01:
		face_dir = Vector2.RIGHT
	var boss_pos: Vector2 = _clamp_to_stage(_player.global_position + face_dir * 215.0)
	var bell_data: EnemyData = ContentRegistry.get_enemy(&"bell_ringer")
	var boss_data: EnemyData = bell_data if bell_data != null else ENEMY_HYDRA
	if boss_data != null:
		_cold_open_miniboss = _spawn_single_enemy(boss_data, boss_pos)
		if _cold_open_miniboss != null:
			var hc: HealthComponent = _cold_open_miniboss.get_node_or_null("HealthComponent") as HealthComponent
			if hc != null:
				hc.max_hp = 175.0
				hc.current_hp = 175.0
	if ENEMY_HYDRA != null:
		for sign_y: float in [-1.0, 1.0]:
			var esc_pos: Vector2 = _clamp_to_stage(boss_pos + Vector2(-32.0 * face_dir.x, sign_y * 64.0))
			var esc: EnemyBase = _spawn_single_enemy(ENEMY_HYDRA, esc_pos)
			if esc != null:
				var ehc: HealthComponent = esc.get_node_or_null("HealthComponent") as HealthComponent
				if ehc != null:
					ehc.current_hp = minf(ehc.current_hp, maxf(16.0, ehc.max_hp * 0.40))


func _complete_cold_open_miniboss_victory() -> void:
	if _cold_open_miniboss_defeated:
		return
	_cold_open_miniboss_defeated = true
	_cold_open_miniboss = null
	_clear_cold_open_slowmo()
	GameState.run["collected_star_cores"] = int(GameState.run.get("collected_star_cores", 0)) + 15
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -1.5)
	if _player != null:
		_spawn_floating_text(
			_player.global_position + Vector2(0.0, -48.0),
			"+15 星核",
			Color(1.0, 0.88, 0.42, 1.0),
			1.05,
			true
		)
	_apply_cold_open_locks(false, false, false, false)
	if _tutorial_overlay != null:
		_tutorial_overlay.hide_skill_callout()
		_tutorial_overlay.show_confirm_toast("✓ 击破浅滩先驱 · +15 星核", 1.85)
		_tutorial_overlay.show_story_radio(
			"阿曜",
			"",
			"赢了！打出了星核！",
			BattleTutorialOverlay.PORTRAIT_YAO,
			3.0
		)
	_cold_open_phase = COLD_OPEN_PHASE_RECALL_CLIMAX
	_cold_open_phase_sec = 0.0
	_cold_open_recall_beat_shown = false


func _set_cold_open_slowmo(scale_val: float) -> void:
	_cold_open_slowmo_active = true
	_cold_open_slowmo_scale = clampf(scale_val, 0.22, 1.0)
	_cold_open_slowmo_sec = 0.0
	Engine.time_scale = _cold_open_slowmo_scale


func _clear_cold_open_slowmo() -> void:
	if _cold_open_slowmo_active:
		_cold_open_slowmo_active = false
		_cold_open_slowmo_scale = 1.0
		_cold_open_slowmo_sec = 0.0
		if _hitstop_timer <= 0.0:
			Engine.time_scale = 1.0


func _get_nearest_enemy_distance_to_player() -> float:
	if _player == null:
		return 9999.0
	var ppos: Vector2 = _player.global_position
	var best: float = 9999.0
	for enemy: EnemyBase in _active_enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.visible:
			var d: float = enemy.global_position.distance_to(ppos)
			if d < best:
				best = d
	return best


func _spawn_cold_open_dash_threat() -> void:
	if _player == null or ENEMY_HYDRA == null:
		return
	var face_dir: Vector2 = Vector2(_player.facing_sign, 0.0)
	if face_dir.length_squared() < 0.01:
		face_dir = Vector2.RIGHT
	for sign_y: float in [-1.0, 1.0]:
		var off: Vector2 = (face_dir * 148.0) + Vector2(0.0, sign_y * 42.0)
		var pos: Vector2 = _clamp_to_stage(_player.global_position + off)
		_spawn_single_enemy(ENEMY_HYDRA, pos)


func _spawn_cold_open_stardust_squad() -> void:
	if _player == null or ENEMY_HYDRA == null:
		return
	for i: int in range(3):
		var ang: float = -0.6 + float(i) * 0.65
		var pos: Vector2 = _clamp_to_stage(
			_player.global_position + Vector2(cos(ang), sin(ang)) * 165.0
		)
		var spawned: EnemyBase = _spawn_single_enemy(ENEMY_HYDRA, pos)
		if spawned != null:
			var hc: HealthComponent = spawned.get_node_or_null("HealthComponent") as HealthComponent
			if hc != null:
				hc.current_hp = minf(hc.current_hp, maxf(14.0, hc.max_hp * 0.42))


func _complete_cold_open_dash_step() -> void:
	_cold_open_dash_done = true
	_clear_cold_open_slowmo()
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -3.0)
	# Unlock XP cap & light up ground Stardust crystals brightly so player's eye locks onto ground pickups!
	_apply_cold_open_locks(false, true, false, true)
	_spawn_cold_open_stardust_squad()
	_spawn_cold_open_flashing_stardust_ring(116.0, 7)
	if _tutorial_overlay != null:
		_tutorial_overlay.hide_skill_callout()
		_tutorial_overlay.show_confirm_toast("✓ 星跃闪避！", 1.25)
		_tutorial_overlay.show_story_radio(
			"老锚（叮嘱）",
			"",
			"「去捡地上发光的星屑，吸饱就升级！」",
			BattleTutorialOverlay.PORTRAIT_ANCHOR,
			5.8
		)
		if _hud != null:
			_tutorial_overlay.show_skill_callout(
				&"xp",
				_hud.get_xp_ring_global_rect(),
				"拾取星屑",
				""
			)
	_cold_open_phase = COLD_OPEN_PHASE_LEVEL_UP
	_cold_open_phase_sec = 0.0


func get_cold_open_phase() -> int:
	return _cold_open_phase


func _tick_cold_open_and_r1_prologue(delta: float) -> void:
	if _is_cold_open:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
		_cold_open_elapsed += real_dt
		_cold_open_phase_sec += real_dt

		# Tutorial safety floor: prevent accidental death before onboarding completes
		if _player != null:
			var phc: HealthComponent = _player.get_health_component()
			if phc != null and phc.current_hp < phc.max_hp * 0.28:
				phc.current_hp = phc.max_hp * 0.28

		if _cold_open_slowmo_active:
			_cold_open_slowmo_sec += real_dt
			var slowmo_cap: float = 3.2 if _cold_open_phase == COLD_OPEN_PHASE_DASH_PROMPT else 3.5
			if _cold_open_slowmo_sec >= slowmo_cap:
				_clear_cold_open_slowmo()

		match _cold_open_phase:
			COLD_OPEN_PHASE_MOVE:
				var wasd_cnt: int = (
					_tutorial_overlay.get_distinct_wasd_count()
					if _tutorial_overlay != null
					else 0
				)
				if wasd_cnt >= 4 or _cold_open_phase_sec >= 45.0:
					_cold_open_phase = COLD_OPEN_PHASE_WAIT_DASH
					_cold_open_phase_sec = 0.0
					# Step 2 (Space): unlock Space only; keep Q & XP locked until Space completes!
					_apply_cold_open_locks(false, true, true, false)
					AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
					if _tutorial_overlay != null:
						_tutorial_overlay.hide_move_guide()
						_tutorial_overlay.show_confirm_toast("✓ 走位就绪", 1.15)
						_tutorial_overlay.show_story_radio(
							"阿曜",
							"",
							"旧罗盘自动开火了！前面有潮兽！",
							BattleTutorialOverlay.PORTRAIT_YAO,
							4.2
						)
			COLD_OPEN_PHASE_WAIT_DASH:
				var nearest_d: float = _get_nearest_enemy_distance_to_player()
				if not _cold_open_dash_wave_spawned and nearest_d > 175.0 and _cold_open_phase_sec >= 1.1:
					_cold_open_dash_wave_spawned = true
					_spawn_cold_open_dash_threat()
				if nearest_d <= 142.0 or _cold_open_phase_sec >= 3.8:
					if _player != null and _player.current_energy < 1.25:
						_player.add_energy(1.25 - _player.current_energy, true)
					_cold_open_phase = COLD_OPEN_PHASE_DASH_PROMPT
					_cold_open_phase_sec = 0.0
					_apply_cold_open_locks(false, true, true, false)
					_set_cold_open_slowmo(0.28)
					AudioManager.play_sfx_named("ui_hover", "SFX_UI", 0.0, 0.0)
					if _tutorial_overlay != null and _hud != null:
						_tutorial_overlay.show_skill_callout(
							&"space",
							_hud.get_star_leap_global_rect(),
							"星跃闪避",
							""
						)
						_tutorial_overlay.show_story_radio(
							"老锚（叮嘱）",
							"",
							"「潮兽扑脸，按 Space 星跃躲开！」",
							BattleTutorialOverlay.PORTRAIT_ANCHOR,
							5.0
						)
			COLD_OPEN_PHASE_DASH_PROMPT:
				if _player != null and _player.current_energy < 1.15:
					_player.add_energy(1.15 - _player.current_energy, true)
				if _tutorial_overlay != null and _hud != null and _tutorial_overlay.is_skill_callout_active(&"space"):
					_tutorial_overlay.update_skill_callout_target(_hud.get_star_leap_global_rect())
				if _cold_open_phase_sec >= 30.0:
					_complete_cold_open_dash_step()
			COLD_OPEN_PHASE_LEVEL_UP:
				_update_cold_open_stardust_beacon(_cold_open_elapsed)
				if _tutorial_overlay != null and _hud != null and _tutorial_overlay.is_skill_callout_active(&"xp"):
					_tutorial_overlay.update_skill_callout_target(_hud.get_xp_ring_global_rect())
				# Keep ground stardust highlighted; if player walked away, drop a fresh glowing cluster nearby
				if _player != null and _player.level < 2 and not _cold_open_xp_boosted and _cold_open_phase_sec >= 8.5:
					_cold_open_xp_boosted = true
					_spawn_cold_open_flashing_stardust_ring(88.0, 5)
			COLD_OPEN_PHASE_MINIBOSS_ENGAGE:
				if not _is_cold_open_miniboss_alive():
					_complete_cold_open_miniboss_victory()
				else:
					if _player != null and _player.current_energy < PlayerController.MAX_ENERGY_BARS:
						_player.add_energy(real_dt * 0.65, true)
					var boss_hp_ratio: float = 1.0
					var bhc: HealthComponent = _cold_open_miniboss.get_node_or_null("HealthComponent") as HealthComponent
					if bhc != null and bhc.max_hp > 0.0:
						boss_hp_ratio = bhc.current_hp / bhc.max_hp
					if _cold_open_phase_sec >= 3.2 or boss_hp_ratio <= 0.68:
						_cold_open_phase = COLD_OPEN_PHASE_WAIT_OVERLOAD
						_cold_open_phase_sec = 0.0
			COLD_OPEN_PHASE_WAIT_OVERLOAD:
				if not _is_cold_open_miniboss_alive():
					_complete_cold_open_miniboss_victory()
				else:
					if _player != null and _player.current_energy < PlayerController.MAX_ENERGY_BARS:
						_player.add_energy(real_dt * 2.2, true)
					var energy_full: bool = (
						_player != null and _player.current_energy >= PlayerController.MAX_ENERGY_BARS
					)
					if energy_full or _cold_open_phase_sec >= 2.2:
						if _player != null and _player.current_energy < PlayerController.MAX_ENERGY_BARS:
							_player.add_energy(PlayerController.MAX_ENERGY_BARS - _player.current_energy, true)
						_cold_open_phase = COLD_OPEN_PHASE_OVERLOAD_PROMPT
						_cold_open_phase_sec = 0.0
						# Step 4 (Q): LOCK Space so player cannot accidentally burn energy or bypass Q!
						_apply_cold_open_locks(true, false, false, false)
						_set_cold_open_slowmo(0.30)
						AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.02, -1.0)
						if _tutorial_overlay != null and _hud != null:
							_tutorial_overlay.show_skill_callout(
								&"q",
								_hud.get_overload_global_rect(),
								"燃夜超载",
								""
							)
							_tutorial_overlay.show_story_radio(
								"老锚（叮嘱）",
								"",
								"「聚星环满了！按 Q 燃夜超载！」",
								BattleTutorialOverlay.PORTRAIT_ANCHOR,
								4.8
							)
			COLD_OPEN_PHASE_OVERLOAD_PROMPT:
				if not _is_cold_open_miniboss_alive():
					_complete_cold_open_miniboss_victory()
				else:
					# Pin energy at 3/3 while waiting for Q so it is strictly guaranteed ready
					if _player != null and _player.current_energy < PlayerController.MAX_ENERGY_BARS:
						_player.add_energy(PlayerController.MAX_ENERGY_BARS - _player.current_energy, true)
					if _tutorial_overlay != null and _hud != null and _tutorial_overlay.is_skill_callout_active(&"q"):
						_tutorial_overlay.update_skill_callout_target(_hud.get_overload_global_rect())
					if _cold_open_phase_sec >= 30.0:
						_clear_cold_open_slowmo()
						_apply_cold_open_locks(false, false, false, false)
						if _tutorial_overlay != null:
							_tutorial_overlay.hide_skill_callout()
						_cold_open_phase = COLD_OPEN_PHASE_MINIBOSS_FINISH
						_cold_open_phase_sec = 0.0
			COLD_OPEN_PHASE_MINIBOSS_FINISH:
				if not _is_cold_open_miniboss_alive():
					_complete_cold_open_miniboss_victory()
				elif _cold_open_phase_sec >= 6.5:
					var fhc: HealthComponent = _cold_open_miniboss.get_node_or_null("HealthComponent") as HealthComponent
					if fhc != null:
						fhc.take_damage(fhc.current_hp + 50.0)
					if not _cold_open_miniboss_defeated:
						_complete_cold_open_miniboss_victory()
			COLD_OPEN_PHASE_RECALL_CLIMAX:
				if not _cold_open_recall_beat_shown and _cold_open_phase_sec >= 2.1:
					_cold_open_recall_beat_shown = true
					_add_trauma(0.42)
					if _hud != null:
						_hud.flash_hit_vignette(false)
					AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", -0.10, 0.0)
					if _tutorial_overlay != null:
						_tutorial_overlay.show_story_radio(
							"阿曜",
							"",
							"深海有巨影压来——旧星盘在拉我！",
							BattleTutorialOverlay.PORTRAIT_YAO,
							3.2
						)
				if _cold_open_phase_sec >= 4.4 and not _is_extracting:
					_finish_cold_open_recall()

		if _cold_open_elapsed >= 180.0 and not _is_extracting:
			_finish_cold_open_recall()
		return
	# R1 g1_1 05:00 Prologue Mini-Boss (300s elapsed in Wisteria Shallows)
	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	if (
		not _g1_prologue_miniboss_spawned
		and _get_active_region_key() == "wisteria_shallows"
		and elapsed >= 300.0
		and GameState.get_mechanism_state(&"g1_1_north_lamp_gate") != WorldMechanismData.STATE_PURIFIED
	):
		_g1_prologue_miniboss_spawned = true
		var gate_mech: WorldMechanism = (
			_stage.get_mechanism_by_id(&"g1_1_north_lamp_gate") if _stage != null else null
		)
		var spawn_pt: Vector2 = (
			gate_mech.global_position + Vector2(0.0, 96.0)
			if gate_mech != null
			else _pick_ring_spawn_pos(220.0, 320.0)
		)
		var bell_data: EnemyData = ContentRegistry.get_enemy(&"bell_ringer")
		if bell_data != null:
			_spawn_single_enemy(bell_data, spawn_pt)
		if _hud != null:
			_hud.show_alert(&"gold", "北门总灯闸异动！摇铃客正逼近灯阵（击退即可破封）", 4.4)
	# 8-Minute (480s) Ebb Signal Flare early boss summon beacon across R1/R2/R3
	if not _ebb_flare_armed and not _boss_spawned and elapsed >= 480.0:
		arm_ebb_signal_flare()


func _roll_quadrant_poi_variants() -> void:
	_active_quadrant_pois.clear()
	var poi_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var rseed: int = int(GameState.run.get("run_seed", 1))
	poi_rng.seed = int(abs((str(rseed) + ":" + _get_active_region_key()).hash()))
	for q_key: String in QUADRANT_POI_VARIANTS.keys():
		var opts: Array = QUADRANT_POI_VARIANTS[q_key] as Array
		if not opts.is_empty():
			var pick: Dictionary = opts[poi_rng.randi_range(0, opts.size() - 1)] as Dictionary
			_active_quadrant_pois[q_key] = pick.duplicate(true)


func get_active_quadrant_pois() -> Dictionary:
	return _active_quadrant_pois.duplicate(true)


func _sync_bay_fog_overlay() -> void:
	if _stage == null:
		return
	var fog_node: Node2D = _stage.get_node_or_null("BayFogOverlay") as Node2D
	if fog_node == null:
		return
	var st: StringName = GameState.get_mechanism_state(&"g2_2_bell_towers")
	fog_node.visible = (st != WorldMechanismData.STATE_OPEN and st != WorldMechanismData.STATE_PURIFIED)


func _on_weapon_synergy_activated(_syn_id: StringName, title: String, desc: String) -> void:
	if _hud != null:
		_hud.show_alert(&"gold", "★ 跨武器连携【%s】激活！%s" % [title, desc], 4.2)


func arm_ebb_signal_flare() -> void:
	if _ebb_flare_armed or _boss_spawned:
		return
	_ebb_flare_armed = true
	if _ebb_flare_node != null:
		var anchor_pos: Vector2 = (
			_player.global_position + Vector2(96.0, 0.0)
			if _player != null
			else (_stage.get_spawn_position() if _stage != null else Vector2(1600.0, 1184.0))
		)
		if _stage != null:
			var wb: Rect2 = _stage.walkable_bounds
			anchor_pos = anchor_pos.clamp(wb.position + Vector2(64.0, 64.0), wb.end - Vector2(64.0, 64.0))
		_ebb_flare_node.global_position = anchor_pos
		_ebb_flare_node.visible = true
	if _ebb_flare_zone != null:
		_ebb_flare_zone.set_zone_enabled(true)
	if _hud != null:
		_hud.show_alert(&"gold", "★ 退潮信号弹已就绪！按 [E] 发射可提前召出海域首领（+120 星核赏金）", 4.6)


func _on_ebb_signal_flare_interacted(_zone_id: StringName, _actor: Node) -> void:
	trigger_ebb_signal_flare()


func trigger_ebb_signal_flare() -> bool:
	if _ebb_flare_triggered or _boss_spawned:
		return false
	_ebb_flare_triggered = true
	_ebb_flare_armed = true
	if _ebb_flare_node != null:
		_ebb_flare_node.visible = false
	if _ebb_flare_zone != null:
		_ebb_flare_zone.set_zone_enabled(false)
	GameState.run["collected_star_cores"] = int(GameState.run.get("collected_star_cores", 0)) + 120
	if _vfx_pool != null and _player != null:
		_vfx_pool.emit_warm_burst(_player.global_position + Vector2(0.0, -32.0))
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 0.4)
	_spawn_region_boss()
	if _hud != null:
		_hud.show_alert(&"gold", "★ 退潮信号弹升空！海域首领提前现身，获赏 +120 星核！", 4.5)
	return true


func _finish_cold_open_recall() -> void:
	_is_cold_open = false
	_clear_cold_open_slowmo()
	_apply_cold_open_locks(false, false, false, false)
	if _tutorial_overlay != null:
		_tutorial_overlay.reset_all()
	_is_extracting = true
	GameState.meta["cold_open_completed"] = true
	GameState.pending_cold_open_debrief = true
	record_run_material_gain(&"m_r1_01_phosphor", 2)
	record_run_material_gain(&"m_r1_02_wisteria_resin", 1)
	GameState.save_meta_profile()
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 1.0)
	if _hud != null:
		_hud.show_alert(&"gold", "酒馆地砖里的【旧星盘】发来牵引——化光归港！", 2.6)
	if _player != null:
		_player.play_emergency_star_recall(func() -> void:
			GameState.pending_tavern_spawn_tag = &"from_star_disk"
			GameState.transition_to_scene_adaptive(TAVERN_SCENE, &"tavern", 0.30, 0.34)
		)
	else:
		GameState.pending_tavern_spawn_tag = &"from_star_disk"
		GameState.transition_to_scene_adaptive(TAVERN_SCENE, &"tavern", 0.30, 0.34)


func _on_shrine_activated(_shrine: FixedShrine, kind: int, world_pos: Vector2) -> void:
	RunWorldOps._on_shrine_activated(self, _shrine, kind, world_pos)


func _on_shrine_bell_pulsed(_shrine: FixedShrine, world_pos: Vector2) -> void:
	RunWorldOps._on_shrine_bell_pulsed(self, _shrine, world_pos)


func _get_current_normal_benchmark_hp() -> float:
	var elapsed: float = GameState.RUN_BASE_DURATION_SEC - _remaining_sec
	var progress: float = clampf(elapsed / GameState.RUN_BASE_DURATION_SEC, 0.0, 1.0)
	var scale_t: float = TimelineBalance.compute_normal_hp_scale(
		progress
	) * _get_effective_difficulty_scale(elapsed)
	if _beyond_midnight:
		scale_t *= (
			MonsterBalance.MIDNIGHT_ENRAGED_HP_MULT
			* pow(TimelineBalance.MIDNIGHT_CYCLE_HP_STEP, _get_midnight_effective_cycle())
		)
	var base_hydra_hp: float = ENEMY_HYDRA.max_hp if ENEMY_HYDRA != null else 38.0
	return base_hydra_hp * scale_t


func _on_shrine_brazier_ticked(_shrine: FixedShrine, world_pos: Vector2, _tick_idx: int) -> void:
	RunWorldOps._on_shrine_brazier_ticked(self, _shrine, world_pos, _tick_idx)


func _on_shrine_monolith_ticked(_shrine: FixedShrine, world_pos: Vector2, delta: float) -> void:
	RunWorldOps._on_shrine_monolith_ticked(self, _shrine, world_pos, delta)


func _on_enemy_chain_explosion(
	origin: Vector2, radius: float, damage: float, source_enemy: EnemyBase
) -> void:
	var cur_pf: int = Engine.get_physics_frames()
	if cur_pf != _death_vfx_phys_frame:
		_death_vfx_phys_frame = cur_pf
		_death_poof_count_in_frame = 0
		_phosphor_vfx_count_in_frame = 0
	if _phosphor_vfx_count_in_frame < 3:
		_phosphor_vfx_count_in_frame += 1
		_vfx_pool.emit_phosphor_explosion(origin)
	_add_trauma(0.16)
	if _player.global_position.distance_to(origin) <= radius:
		var ph: HurtboxComponent = _player_hurtbox_cached
		if ph == null or not is_instance_valid(ph):
			ph = _player.get_node_or_null("Hurtbox") as HurtboxComponent
			_player_hurtbox_cached = ph
		if ph != null:
			ph.receive_hit(
				damage * MonsterBalance.PHOSPHOR_CHAIN_PLAYER_DMG_MULT,
				(_player.global_position - origin).normalized() * 140.0, source_enemy
			)
	_spatial_grid.query_circle_ground(origin, radius, _grid_query_scratch, true)
	var chain_targets: Array[EnemyBase] = _grid_query_scratch.duplicate()
	var max_chain_hits: int = mini(chain_targets.size(), 18)
	for ct_i: int in range(max_chain_hits):
		var other: EnemyBase = chain_targets[ct_i]
		if other == source_enemy or not is_instance_valid(other) or not other.visible:
			continue
		if other.global_position.distance_to(origin) <= radius:
			other.receive_combat_hit(
				damage, false, (other.global_position - origin).normalized() * 150.0, origin, &"phosphor_chain"
			)


func _on_boss_phase_changed(enemy: EnemyBase, new_phase: int) -> void:
	AudioManager.play_sfx_named("overload", "SFX_Priority", 0.0, 0.0)
	_vfx_pool.emit_crimson_burst(enemy.get_torso_global_position())
	_add_trauma(0.45)
	_hud.show_alert(&"danger", "%s 进入第 %d 阶段！" % [enemy.enemy_data.display_name, new_phase], 3.0)
	if _weapon_mgr != null and _player != null and enemy != null and is_instance_valid(enemy):
		_weapon_mgr.dispatch_combat_event(
			CompiledActionGraph.EventType.ON_BOSS_PHASE,
			{
				"player": _player,
				"enemy": enemy,
				"boss_phase": new_phase,
				"world_pos": enemy.global_position,
			}
		)


func _on_enemy_melee_telegraph(enemy: EnemyBase, kind: StringName, world_pos: Vector2) -> void:
	if kind == &"shield_charge":
		AudioManager.play_sfx_named("rust_guard_windup", "SFX_Impact", 0.04, -2.5, 1.00)
	elif kind == &"shield_slam":
		AudioManager.play_sfx_named("rust_guard_windup", "SFX_Impact", 0.04, -1.8, 0.86)
	elif kind == &"pressure_buildup":
		AudioManager.play_sfx_named("rust_guard_pressure", "SFX_Impact", 0.03, -2.0, 1.00)
		var origin: Vector2 = enemy.global_position if enemy != null else world_pos
		_vfx_pool.emit_custom_vfx(
			VFX_RUST_GUARD_FRAMES,
			&"pressure_aura",
			origin + Vector2(0.0, -68.0),
			0.0,
			Vector2(1.48, 1.48),
			-1,
			Vector2(0.0, 0.0)
		)


func _on_enemy_melee_impact(
	enemy: EnemyBase,
	kind: StringName,
	world_pos: Vector2,
	impact_dir: Vector2
) -> void:
	RunCombatOps._on_enemy_melee_impact(self, enemy, kind, world_pos, impact_dir)


func _on_enemy_guard_broken(_enemy: EnemyBase, world_pos: Vector2) -> void:
	AudioManager.play_sfx_named("rust_guard_break", "SFX_Impact", 0.04, -1.5, 1.00)
	_vfx_pool.emit_custom_vfx(
		VFX_RUST_GUARD_FRAMES,
		&"guard_break",
		world_pos + Vector2(0.0, -6.0),
		0.0,
		Vector2(1.48, 1.48),
		12,
		Vector2(10.0, 3.0)
	)
	_spawn_floating_text(world_pos + Vector2(0.0, -36.0), "破盾!", Color(0.58, 0.96, 1.0, 1.0), 1.15)
	_add_trauma(0.22)


func _spawn_ending_b_leviathan() -> void:
	_ending_b_leviathan_spawned = true
	var lev_data: EnemyData = load_enemy_data_by_id(&"noctos_leviathan")
	if lev_data == null:
		return
	var lev: EnemyBase = _spawn_single_enemy(
		lev_data,
		_pick_outer_perimeter_spawn_pos(72.0, 128.0, lev_data.foot_radius)
	)
	if lev != null:
		_active_boss = lev
		AudioManager.play_bgm_named("boss", -3.2)
		_hud.show_alert(
			&"gold", "三枚原初火种逆向注火！终极古骸《玄溟》自沉暮海渊升起！", 5.0
		)
		_add_trauma(0.55)


func _tick_ending_c_silent_ceremony(delta: float) -> void:
	if _ending_c_triggered or _active_boss == null or not is_instance_valid(_active_boss):
		_ending_c_hold_sec = 0.0
		return
	if _active_boss.enemy_data == null or _active_boss.enemy_data.enemy_id != &"dying_sun_jailer":
		return
	if not EndgameDirector.can_trigger_ending_c():
		return
	if not _ending_c_prompted:
		_ending_c_prompted = true
		if _hud != null:
			_hud.show_alert(
				&"gold", "《残日狱卒》认出了旧罗盘、顿枪停手——长按交互键 3 秒可归还星光、合盖熄光", 5.0
			)
	if Input.is_action_pressed("interact"):
		if _weapon_mgr != null:
			_weapon_mgr.transition_locked = true
		_active_boss.velocity = Vector2.ZERO
		if _ending_c_hold_sec <= 0.01 and _player != null:
			if not _ending_c_grace_used:
				_ending_c_grace_used = true
				_player.grant_brief_invulnerability(3.2)
			if _hud != null:
				_hud.show_alert(&"cyan", "武装收鞘，散尽星核合盖熄光……", 3.0)
		_ending_c_hold_sec += delta
		if _ending_c_hold_sec >= 3.0:
			_ending_c_triggered = true
			GameState.run["collected_star_cores"] = 0
			trigger_story_ending(&"ending_c")
	else:
		if _ending_c_hold_sec > 0.0 and _weapon_mgr != null and not _is_extracting:
			_weapon_mgr.transition_locked = false
		_ending_c_hold_sec = 0.0


func trigger_story_ending(sequence_id: StringName) -> void:
	if _story_overlay == null:
		return
	if not _story_overlay.chronicle_finished.is_connected(_on_run_story_chronicle_finished):
		_story_overlay.chronicle_finished.connect(_on_run_story_chronicle_finished)
	get_tree().paused = true
	_story_overlay.play_sequence(sequence_id)


func _on_run_story_chronicle_finished(_sequence_id: StringName, _choice_id: StringName) -> void:
	get_tree().paused = false
	_finish_run(&"victory")


func _apply_active_night_pacts() -> void:
	_active_pact_mods = EndgameDirector.get_active_pact_modifiers()
	var heat: int = int(_active_pact_mods.get("heat", 0))
	if _player == null:
		return
	if bool(_active_pact_mods.get("disable_reroll", false)):
		_rerolls_left = 0
	if bool(_active_pact_mods.get("revive_disabled", false)):
		var hc: HealthComponent = _player.get_health_component()
		if hc != null:
			hc.lethal_guard_charges = 0
	if bool(_active_pact_mods.get("disable_assist", false)):
		_player.assist_disabled = true
	if bool(_active_pact_mods.get("compressed_window", false)):
		_remaining_sec = minf(_remaining_sec, 720.0)
	if FactionDirector.has_perk(&"perk_starfall_shield"):
		var hc_s: HealthComponent = _player.get_health_component()
		if hc_s != null:
			hc_s.add_shield(25.0)
	if heat > 0 and _hud != null:
		_hud.show_alert(&"gold", "夜行契约激活 · 总热度 %d（星核收益 ×%.2f）" % [
			heat, float(_active_pact_mods.get("core_reward_mult", 1.0))
		], 3.0)


func _apply_tonight_forecast_and_assist() -> void:
	if _player == null:
		return
	var force_high_risk: bool = bool(_active_pact_mods.get("force_high_risk_forecast", false))
	var run_fc_id: String = str(GameState.run.get("forecast_id", ""))
	_active_forecast_mods = ForecastDirector.get_active_modifiers(run_fc_id, force_high_risk)
	_player.stats.remove_modifiers_by_source(&"night_forecast")
	if _active_forecast_mods.has("visibility_mult"):
		var vis_delta: float = float(_active_forecast_mods["visibility_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"light_radius", StatRegistry.StageOp.ADD_PCT, vis_delta
		)
	if _active_forecast_mods.has("aoe_area_mult"):
		var aoe_delta: float = float(_active_forecast_mods["aoe_area_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"skill_area", StatRegistry.StageOp.ADD_PCT, aoe_delta
		)
	if _active_forecast_mods.has("burn_duration_mult"):
		var dur_delta: float = float(_active_forecast_mods["burn_duration_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"duration_mult", StatRegistry.StageOp.ADD_PCT, dur_delta
		)
	if _active_forecast_mods.has("xp_gain_mult"):
		var xp_delta: float = float(_active_forecast_mods["xp_gain_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"shard_xp_mult", StatRegistry.StageOp.ADD_PCT, xp_delta
		)
	if _active_forecast_mods.has("charge_rate_mult"):
		var ch_delta: float = float(_active_forecast_mods["charge_rate_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"charge_rate", StatRegistry.StageOp.ADD_PCT, ch_delta
		)
	if _active_forecast_mods.has("cooldown_mult"):
		var cdr_add: float = 1.0 - float(_active_forecast_mods["cooldown_mult"])
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"cdr", StatRegistry.StageOp.ADD_PCT, cdr_add
		)
	if _active_forecast_mods.has("player_speed_mult"):
		var spd_delta: float = float(_active_forecast_mods["player_speed_mult"]) - 1.0
		_player.stats.add_scoped_modifier(
			&"night_forecast", &"move_speed", StatRegistry.StageOp.ADD_PCT, spd_delta
		)
	if _active_forecast_mods.has("crit_dmg_add"):
		_player.stats.add_scoped_modifier(
			&"night_forecast",
			&"crit_damage",
			StatRegistry.StageOp.FLAT,
			float(_active_forecast_mods["crit_dmg_add"])
		)

	var aid: StringName = StringName(str(GameState.run.get("assist_id", "")))
	if aid != &"" and aid != _player.get_character_id():
		var bond_lv: int = AssistDirector.get_bond_level(aid)
		_player.configure_assist(aid, bond_lv)
	else:
		_player.configure_assist(&"", 0)

	# Wave 2 Coastal Outpost live tactical support bonuses
	var reg_id: String = str(GameState.run.get("region_id", "wisteria_shallows"))
	_active_outpost_bonuses = OutpostDirector.get_region_outpost_bonuses(reg_id)
	_branch_ops.init_for_run(reg_id, int(GameState.run.get("seed", 1024)))
	_outpost_support_timer = 0.0
	_outpost_midnight_granted = false
	_player.stats.remove_modifiers_by_source(&"coastal_outpost")
	var fog_red: float = float(_active_outpost_bonuses.get("r2_fog_reduction", 0.0))
	if fog_red > 0.0:
		_player.stats.add_scoped_modifier(
			&"coastal_outpost", &"light_radius", StatRegistry.StageOp.ADD_PCT, fog_red
		)
	var prism_chg: float = float(_active_outpost_bonuses.get("r3_prism_charge_bonus", 0.0))
	if prism_chg > 0.0:
		_player.stats.add_scoped_modifier(
			&"coastal_outpost", &"charge_rate", StatRegistry.StageOp.ADD_PCT, prism_chg
		)
	var start_lamps: int = int(_active_outpost_bonuses.get("r1_start_lit_lamps", 0))
	if start_lamps > 0 and _stage != null and _stage.has_method("get_streetlamps"):
		var lamps_v: Variant = _stage.call("get_streetlamps")
		if typeof(lamps_v) == TYPE_ARRAY and not (lamps_v as Array).is_empty():
			var first_lamp: Variant = (lamps_v as Array)[0]
			if first_lamp is Node and (first_lamp as Node).has_method("ignite"):
				(first_lamp as Node).call("ignite")


const ASSIST_VFX_FRAMES: Dictionary = {
	&"yao": preload("res://assets/vfx/assists/assist_yao_frames.tres"),
	&"wuzhong": preload("res://assets/vfx/assists/assist_wuzhong_frames.tres"),
	&"shuoxing": preload("res://assets/vfx/assists/assist_shuoxing_frames.tres"),
	&"aland": preload("res://assets/vfx/assists/assist_aland_frames.tres"),
	&"klo": preload("res://assets/vfx/assists/assist_klo_frames.tres"),
	&"beryl": preload("res://assets/vfx/assists/assist_beryl_frames.tres"),
}
const ASSIST_VFX_TINTS: Dictionary = {
	&"yao": Color(1.0, 0.90, 0.62, 0.96),
	&"wuzhong": Color(0.62, 0.92, 1.0, 0.96),
	&"shuoxing": Color(0.92, 0.98, 1.0, 0.98),
	&"aland": Color(1.0, 0.72, 0.45, 0.96),
	&"klo": Color(0.76, 0.95, 0.84, 0.96),
	&"beryl": Color(0.95, 0.78, 1.0, 0.96),
}


func _on_player_assist_triggered(assist_id: StringName, bond_lv: int) -> void:
	if _player == null or _run_finished:
		return
	var origin: Vector2 = _player.global_position
	var facing: Vector2 = Vector2(_player.facing_sign, 0.0)
	var atk: float = _player.stats.get_attack()
	var res: Dictionary = AssistDirector.execute_assist_cast(
		assist_id, bond_lv, origin, facing, atk, _active_enemies, _active_projectiles
	)
	if not bool(res.get("ok", false)):
		return
	var shield_gain: float = float(res.get("shield_restored", 0.0))
	if shield_gain > 0.0:
		var hc: HealthComponent = _player.get_health_component()
		if hc != null:
			hc.add_shield(shield_gain)
	var field: Dictionary = res.get("active_field", {}) as Dictionary
	if not field.is_empty():
		_active_assist_fields.append(field)
	if _vfx_pool != null:
		_vfx_pool.emit_star_reliquary_burst(origin, 0.95)
		var af: SpriteFrames = ASSIST_VFX_FRAMES.get(assist_id, null) as SpriteFrames
		if af != null:
			var tint: Color = ASSIST_VFX_TINTS.get(assist_id, Color.WHITE) as Color
			var rot: float = facing.angle() if assist_id == &"aland" else 0.0
			var sc: Vector2 = Vector2(1.5, 1.5) if assist_id == &"shuoxing" else Vector2(1.25, 1.25)
			_vfx_pool.emit_custom_vfx(af, &"default", origin, rot, sc, 12, Vector2.ZERO, tint)
	AudioManager.play_sfx_named(str(res.get("sfx", "ui_click")), "SFX_COMBAT", 0.04, -3.0)
	if _hud != null:
		_hud.show_alert(&"cyan", "副手助战 · %s！" % str(res.get("skill_name", "")), 2.0)


func _tick_wave1_systems(delta: float, player_pos: Vector2) -> void:
	if _player == null:
		return
	# Pact #24: suppress Star-Leap i-frames during active Region Boss fight (keep movement)
	_player.dash_invuln_suppressed = (
		bool(_active_pact_mods.get("boss_disable_dash_invuln", false))
		and _active_boss != null
		and is_instance_valid(_active_boss)
		and not _active_boss.is_dead_fast()
	)
	# Tick active Assist Lv.4 / persistent fields
	_player.stats.remove_modifiers_by_source(&"assist_lv4_field")
	var f_idx: int = _active_assist_fields.size() - 1
	while f_idx >= 0:
		var fld: Dictionary = _active_assist_fields[f_idx]
		var rem: float = float(fld.get("remaining", 0.0)) - delta
		fld["remaining"] = rem
		var kind: StringName = fld.get("kind", &"") as StringName
		var f_origin: Vector2 = fld.get("origin", player_pos) as Vector2
		var f_rad: float = float(fld.get("radius", 140.0))
		if kind == &"yao_warm_band":
			if AssistDirector.is_in_ground_ellipse(f_origin, player_pos, f_rad):
				_player.stats.add_scoped_modifier(
					&"assist_lv4_field",
					&"move_speed",
					StatRegistry.StageOp.ADD_PCT,
					float(fld.get("move_speed_add", 0.12))
				)
		elif kind == &"aland_banner":
			if AssistDirector.is_in_ground_ellipse(f_origin, player_pos, f_rad):
				_player.stats.add_scoped_modifier(
					&"assist_lv4_field",
					&"attack_speed",
					StatRegistry.StageOp.ADD_PCT,
					float(fld.get("atk_spd_add", 0.15))
				)
		elif kind == &"shuoxing_prisms":
			var tcd: float = float(fld.get("tick_cd", 0.6)) - delta
			if tcd <= 0.0:
				fld["tick_cd"] = float(fld.get("tick_interval", 0.6))
				var bdmg: float = float(fld.get("beam_dmg", 10.0))
				var lv4_v: bool = bool(fld.get("lv4_vuln", false))
				var hits: int = 0
				for e: EnemyBase in _active_enemies:
					if hits >= 2:
						break
					if e != null and is_instance_valid(e) and not e.is_dead_fast():
						if AssistDirector.is_in_ground_ellipse(player_pos, e.get_ground_global_position(), f_rad * 2.2):
							e.receive_combat_hit(bdmg, false, Vector2.ZERO, player_pos, &"assist_shuoxing", true)
							if lv4_v:
								e.apply_bell_resonance(4.0, 0.15)
							hits += 1
			else:
				fld["tick_cd"] = tcd
		elif kind == &"beryl_oil_zones":
			var bcd: float = float(fld.get("tick_cd", 1.0)) - delta
			if bcd <= 0.0:
				fld["tick_cd"] = float(fld.get("tick_interval", 1.0))
				var tdmg: float = float(fld.get("tick_dmg", 8.0))
				var centers: Array = fld.get("centers", []) as Array
				for e: EnemyBase in _active_enemies:
					if e == null or not is_instance_valid(e) or e.is_dead_fast():
						continue
					var gpos: Vector2 = e.get_ground_global_position()
					for c_v: Variant in centers:
						if AssistDirector.is_in_ground_ellipse(c_v as Vector2, gpos, f_rad):
							var was_alive: bool = not e.is_dead_fast()
							e.receive_combat_hit(tdmg, false, Vector2.ZERO, c_v as Vector2, &"assist_beryl", true)
							if was_alive and e.is_dead_fast() and bool(fld.get("lv4_explode", false)):
								var ex_r: float = float(fld.get("explode_radius", 90.0))
								var ex_d: float = float(fld.get("explode_dmg", 12.0))
								for other: EnemyBase in _active_enemies:
									if other != null and is_instance_valid(other) and not other.is_dead_fast():
										if AssistDirector.is_in_ground_ellipse(gpos, other.get_ground_global_position(), ex_r):
											other.receive_combat_hit(ex_d, false, Vector2.ZERO, gpos, &"assist_beryl", true)
							break
			else:
				fld["tick_cd"] = bcd
		if rem <= 0.0:
			if kind == &"klo_time_dial" and bool(fld.get("lv4_detonate", false)):
				var det_d: float = float(fld.get("detonate_dmg", 20.0))
				for e: EnemyBase in _active_enemies:
					if e != null and is_instance_valid(e) and not e.is_dead_fast():
						if AssistDirector.is_in_ground_ellipse(f_origin, e.get_ground_global_position(), f_rad):
							e.receive_combat_hit(det_d, false, Vector2.ZERO, f_origin, &"assist_klo", true)
			_active_assist_fields.remove_at(f_idx)
		else:
			_active_assist_fields[f_idx] = fld
		f_idx -= 1

	# Tick Pact #23 elite martyr delayed explosions
	var m_idx: int = _pending_martyr_explosions.size() - 1
	while m_idx >= 0:
		var ex: Dictionary = _pending_martyr_explosions[m_idx]
		var rem_m: float = float(ex.get("remaining", 0.0)) - delta
		if rem_m <= 0.0:
			var epos: Vector2 = ex.get("pos", Vector2.ZERO) as Vector2
			if _vfx_pool != null:
				_vfx_pool.emit_warm_burst(epos)
			if AssistDirector.is_in_ground_ellipse(epos, player_pos, 95.0):
				var ph: HurtboxComponent = _player_hurtbox_cached
				if ph != null and ph.has_method("receive_hit"):
					ph.call("receive_hit", 18.0, Vector2.ZERO, null)
			_pending_martyr_explosions.remove_at(m_idx)
		else:
			ex["remaining"] = rem_m
			_pending_martyr_explosions[m_idx] = ex
		m_idx -= 1

	# Tick Field Encounters (E12/E13/E14) & Live Outpost Support
	_tick_outpost_support(delta, player_pos)
	if _stage is BranchRegionBase:
		_branch_ops.step_branch_combat(
			delta, _stage as BranchRegionBase, _player, _active_enemies, _active_projectiles, _get_total_elapsed_sec()
		)
	if not _encounter_ops.has_active_encounter():
		if (_run_physics_step % 60) == 0:
			var started: Dictionary = _encounter_ops.try_trigger_encounter(
				_remaining_sec,
				GameState.get_bounty_rank(),
				_active_forecast_mods,
				player_pos,
				_active_pact_mods
			)
			if not started.is_empty() and _hud != null:
				_hud.show_alert(&"gold", "野外偶遇 · %s！" % str(started.get("name", "")), 3.0)
	else:
		var enc_done: Dictionary = _encounter_ops.tick(delta, player_pos)
		if bool(enc_done.get("finished", false)):
			var bonus_c: int = int(enc_done.get("cores", 0))
			if bonus_c > 0:
				GameState.run["collected_star_cores"] = int(GameState.run.get("collected_star_cores", 0)) + bonus_c
				_total_cores_earned_run += bonus_c
			if bool(enc_done.get("grant_reliquary", false)):
				_pending_draft_queue.append(&"reliquary")
				if not _level_up_overlay.visible:
					_open_next_level_up_draft()
			if _hud != null:
				var msg: String = str(enc_done.get("message", "野外偶遇已结算"))
				_hud.show_alert(&"gold" if bool(enc_done.get("won", false)) else &"cyan", msg, 2.8)


func try_start_safe_island_salvage(lamp_key: String) -> bool:
	if not _encounter_ops.can_salvage_at_lamp(lamp_key):
		return false
	if _salvage_bar_ref is SalvageMinigameBar:
		var sbar: SalvageMinigameBar = _salvage_bar_ref as SalvageMinigameBar
		if sbar.is_salvage_active():
			return false
		sbar.begin_salvage(lamp_key, Vector2(640.0, 304.0))
		return true
	return false


func _on_salvage_resolved(grade: StringName, _offset_sec: float) -> void:
	var lamp_key: String = ""
	if _salvage_bar_ref is SalvageMinigameBar:
		lamp_key = (_salvage_bar_ref as SalvageMinigameBar).get_active_lamp_key()
	var h6_lv: int = GameState.get_outpost_level(&"h6_wisteria_lighthouse")
	var drop: Dictionary = _encounter_ops.resolve_salvage_drop(
		lamp_key, grade, _active_forecast_mods, h6_lv
	)
	if not bool(drop.get("ok", false)):
		return
	var c_gain: int = int(drop.get("cores", 0))
	if c_gain > 0:
		GameState.run["collected_star_cores"] = int(GameState.run.get("collected_star_cores", 0)) + c_gain
		_total_cores_earned_run += c_gain
	var h_pct: float = float(drop.get("heal_pct", 0.0))
	if h_pct > 0.0 and _player != null:
		_player.heal_percent(h_pct)
	var e_gain: float = float(drop.get("energy_bars", 0.0))
	if e_gain > 0.0 and _player != null:
		_player.add_energy(e_gain, true)
	var sd_gain: int = int(drop.get("stardust", 0))
	if sd_gain > 0 and _player != null:
		_player.add_stardust(sd_gain, 1)
	var mat_id_v: Variant = drop.get("mat_id", &"")
	var mat_qty_v: int = int(drop.get("mat_qty", 0))
	if mat_id_v is StringName and (mat_id_v as StringName) != &"" and mat_qty_v > 0:
		var mid: StringName = mat_id_v as StringName
		_run_materials_gained[mid] = int(_run_materials_gained.get(mid, 0)) + mat_qty_v
		if _satchel_overlay != null:
			_satchel_overlay.push_material_pickup(mid, mat_qty_v)
	if _hud != null:
		_hud.show_alert(&"cyan", "磁钩打捞完成（%s）" % String(drop.get("grade", grade)).to_upper(), 2.0)


func use_tactical_potion(potion_id: StringName) -> Dictionary:
	if bool(_active_pact_mods.get("disable_potion", false)):
		return {"ok": false, "reason": "disabled_by_pact"}
	var res: Dictionary = ExpeditionDirector.consume_tactical_potion(potion_id)
	if not bool(res.get("ok", false)) or _player == null:
		return res
	GameState.run["potions_used"] = int(GameState.run.get("potions_used", 0)) + 1
	var ppos: Vector2 = _player.global_position
	var atk: float = _player.stats.get_attack()
	match potion_id:
		&"pot_01_resin_balm":
			_player.heal_percent(0.40)
			var hc: HealthComponent = _player.get_health_component()
			if hc != null:
				hc.add_shield(hc.max_shield)
			_player.play_empower_absorb_feedback(Color(1.0, 0.92, 0.56, 1.0))
		&"pot_02_fog_flare":
			_vfx_pool.emit_star_reliquary_burst(ppos, 1.1)
			_player.play_empower_absorb_feedback(Color(1.0, 0.94, 0.65, 1.0))
		&"pot_03_star_bomb":
			_vfx_pool.emit_warm_burst(ppos)
			for enemy: EnemyBase in _active_enemies:
				if is_instance_valid(enemy) and enemy.visible:
					if enemy.global_position.distance_to(ppos) <= 220.0:
						enemy.receive_combat_hit(atk * 3.5, true, Vector2.ZERO, ppos, &"pot_03_star_bomb", true)
						enemy.apply_ace_burn(atk, &"pot_03_star_bomb")
		&"pot_04_calm_dew":
			_calm_dew_armed = true
		&"pot_05_greed_incense":
			_greed_incense_timer = 90.0
		&"pot_06_ring_elixir":
			_player.add_energy(PlayerController.MAX_ENERGY_BARS, true)
		&"pot_07_hourglass_tonic":
			_enemy_proj_tempo_mult = 0.50
			_enemy_proj_tempo_timer = maxf(_enemy_proj_tempo_timer, 12.0)
	if _hud != null:
		_hud.show_alert(&"cyan", "已使用《%s》！" % str(res.get("name", "")), 2.2)
	return res


func _on_enemy_died(enemy: EnemyBase, data: EnemyData, world_pos: Vector2) -> void:
	RunCombatOps._on_enemy_died(self, enemy, data, world_pos)
	if _is_cold_open and _cold_open_miniboss != null and enemy == _cold_open_miniboss:
		_complete_cold_open_miniboss_victory()
	if data == null:
		return
	_encounter_ops.notify_enemy_killed()
	if _player != null and is_instance_valid(_player):
		_player.notify_enemy_killed()
		if data.tier == EnemyData.Tier.BOSS or data.tier == EnemyData.Tier.MINI_BOSS:
			_player.add_assist_resonance(AssistDirector.CHARGE_BOSS_PHASE)
		elif data.tier == EnemyData.Tier.ELITE:
			_player.add_assist_resonance(AssistDirector.CHARGE_ELITE_KILL)
		else:
			_player.add_assist_resonance(AssistDirector.CHARGE_NORMAL_KILL)
	if data.tier == EnemyData.Tier.ELITE and bool(_active_pact_mods.get("elite_death_explode", false)):
		_pending_martyr_explosions.append({"pos": world_pos, "remaining": 0.9})
	var r_id: StringName = StringName(_get_active_region_key())
	ExpeditionDirector.record_run_kill_for_quest(data.enemy_id, r_id)
	StoryDirector.emit_event(
		&"enemy_killed", {"enemy_id": String(data.enemy_id), "region_id": String(r_id)}
	)
	var drop: Dictionary = ExpeditionDirector.roll_material_drop_for_enemy(
		data, _vfx_rng, _greed_incense_timer > 0.0
	)
	if not drop.is_empty():
		var mat_id: StringName = drop["item_id"] as StringName
		var mat_amt: int = int(drop.get("amount", 1))
		record_run_material_gain(mat_id, mat_amt)
		if _player != null:
			_spawn_floating_text(
				world_pos + Vector2(0.0, -34.0),
				"+%d %s" % [mat_amt, str(drop.get("display_name", ""))],
				Color(0.68, 0.94, 0.82, 1.0),
				0.88,
				false
			)
	if data.enemy_id == &"bell_ringer":
		ExpeditionDirector.grant_quest_token(&"token_bell_shard")
	elif data.enemy_id == &"haishi_boss":
		ExpeditionDirector.grant_quest_token(&"token_haishi_crystal")
	elif data.enemy_id == &"greed_galleon":
		ExpeditionDirector.grant_quest_token(&"token_knight_crest")
	elif data.enemy_id == &"thirteenth_ringer":
		ExpeditionDirector.grant_quest_token(&"token_array_seal")
	elif data.enemy_id == &"dying_sun_jailer":
		ExpeditionDirector.grant_quest_token(&"token_crown_shell")
		if EndgameDirector.can_trigger_ending_b() and not _ending_b_leviathan_spawned:
			_spawn_ending_b_leviathan()
	elif data.enemy_id == &"noctos_leviathan":
		trigger_story_ending(&"ending_b")


func _on_pickup_collected(pickup: PickupItem, kind: int, value: int) -> void:
	var min_packets: int = pickup.merged_count if pickup != null else 1
	_active_pickups.erase(pickup)
	if kind == PickupItem.Kind.STAR_CORE:
		var core_pool: ObjectPool = _star_core_pool if _star_core_pool != null else _pickup_pool
		core_pool.release(pickup)
		AudioManager.play_pickup_chime()
		GameState.run["collected_star_cores"] = int(GameState.run.get("collected_star_cores", 0)) + value
		_total_cores_earned_run += value
		if _weapon_mgr != null:
			_weapon_mgr.sync_a08_cores(_total_cores_earned_run, _beyond_midnight)
		_spawn_floating_text(
			_player.get_body_center_global() + PLAYER_OVERHEAD_TEXT_OFFSET, "+%d ◆" % value,
			Color(1.0, 0.88, 0.42, 1.0), 0.95
		)
	else:
		_pickup_pool.release(pickup)
		AudioManager.play_stardust_pickup()
		GameState.run["stardust"] = int(GameState.run.get("stardust", 0)) + value
		_player.add_stardust(value, min_packets)


func _on_floating_text_finished(ft: FloatingText) -> void:
	if ft != null and ft.owner_enemy_id != 0 and _enemy_dmg_text_map.get(ft.owner_enemy_id) == ft:
		_enemy_dmg_text_map.erase(ft.owner_enemy_id)
	_ftext_pool.release(ft)


func _on_brazier_wisp_absorbed(
	evt: WorldEventNode, core_amount: int, energy_amount: float, tint: Color, is_final: bool
) -> void:
	if _telemetry != null and evt != null:
		_telemetry.record_world_event_participated(evt.get_instance_id())
	AudioManager.play_pickup_chime_step(evt.brazier_wisp_step if evt != null else 0)
	var scaled_cores: int = _scale_midnight_cores(core_amount)
	GameState.run["collected_star_cores"] = (
		int(GameState.run.get("collected_star_cores", 0)) + scaled_cores
	)
	_player.add_energy(energy_amount)
	if is_final:
		_player.heal_percent(DraftEconomyBalance.BRAZIER_HEAL_PCT)
		var disp_cores: int = int(
			round(float(DraftEconomyBalance.BRAZIER_CORE_TOTAL) * _get_midnight_reward_mult())
		)
		var disp_heal: int = maxi(
			1, int(round(DraftEconomyBalance.BRAZIER_HEAL_PCT * _get_midnight_heal_mult() * 100.0))
		)
		_spawn_floating_text(
			_player.get_body_center_global() + Vector2(0.0, -48.0),
			"+%d ◆  +1 蓄能  +%d%% 生命" % [disp_cores, disp_heal],
			tint,
			0.98
		)


func _on_reliquary_burst_peak(evt: WorldEventNode) -> void:
	if _telemetry != null and evt != null:
		_telemetry.record_world_event_participated(evt.get_instance_id())
	# Graceful magical unsealing (NO explosive shockwave blast, NO camera hurt-shake!)
	AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.0)
	_vfx_pool.emit_warm_burst(evt.global_position + Vector2(0.0, -28.0))
	if _player != null and is_instance_valid(_player):
		_player.heal_percent(DraftEconomyBalance.RELIQUARY_HEAL_PCT)
		_player.play_empower_absorb_feedback(Color(1.0, 0.94, 0.62, 1.0))
	for i: int in range(DraftEconomyBalance.RELIQUARY_CORE_DROPS_COUNT):
		var ang: float = float(i) * TAU / float(DraftEconomyBalance.RELIQUARY_CORE_DROPS_COUNT) + 0.35
		var offset: Vector2 = Vector2(cos(ang), sin(ang)) * 28.0
		_spawn_pickup(
			evt.global_position + offset,
			PickupItem.Kind.STAR_CORE,
			_scale_midnight_cores(DraftEconomyBalance.RELIQUARY_CORE_VALUE_EACH)
		)
	_spawn_floating_text(
		evt.global_position + Vector2(0.0, -56.0),
		"星核锁匣解封！",
		Color(1.0, 0.94, 0.62, 1.0),
		1.04
	)


func _on_reliquary_draft_ready(_evt: WorldEventNode) -> void:
	_pending_draft_queue.append(&"reliquary")
	if not get_tree().paused and not _level_up_overlay.visible and not _level_up_delay_active:
		_open_next_level_up_draft()


func enter_sunken_vault_immediate(vault_id: StringName, marrow: MarrowData) -> void:
	RunTrialOps.enter_sunken_vault_immediate(self, vault_id, marrow)


func _on_sunken_vault_finished(
	won: bool,
	marrow: MarrowData,
	purity: int,
	resolution: StringName,
	bonus_reliquary: bool,
	archive_id: StringName,
	summary_text: String
) -> void:
	RunTrialOps.exit_sunken_vault_immediate(
		self, won, marrow, purity, resolution, bonus_reliquary, archive_id, summary_text
	)
	if won:
		var v_key: String = String(_pocket_trial_host.vault_id) if _pocket_trial_host != null else ""
		if v_key.is_empty():
			v_key = String(archive_id) if archive_id != &"" else String(get_region_default_vault_id(0))
		GameState.record_vault_cleared(StringName(v_key), resolution)


func _on_world_event_completed(evt: WorldEventNode, kind: int) -> void:
	RunTrialOps._on_world_event_completed(self, evt, kind)


func _apply_lamp_safe_island_repulsion(delta: float) -> void:
	if _world_events.is_empty():
		return
	for evt: WorldEventNode in _world_events:
		if evt == null or not is_instance_valid(evt) or not evt.is_safe_island_active():
			continue
		var center: Vector2 = evt.global_position
		var safe_r: float = evt.get_safe_island_radius()
		var core_r: float = safe_r * 0.78
		_spatial_grid.query_circle_ground(center, safe_r, _grid_query_scratch, true)
		for enemy: EnemyBase in _grid_query_scratch:
			if enemy == null or not is_instance_valid(enemy) or not enemy.visible:
				continue
			if enemy.enemy_data == null:
				continue
			if enemy.enemy_data.tier == EnemyData.Tier.NORMAL:
				var diff: Vector2 = enemy.global_position - center
				var dist: float = diff.length()
				if dist < core_r:
					var out_dir: Vector2 = (
						diff / dist if dist > 0.001 else Vector2.RIGHT
					)
					var push_px: float = minf(core_r - dist, 240.0 * delta)
					enemy.global_position += out_dir * push_px
					var inward_v: float = enemy.velocity.dot(-out_dir)
					if inward_v > 0.0:
						enemy.velocity += out_dir * inward_v
			else:
				enemy.velocity *= 0.90


func _on_lamp_extraction_completed(evt: WorldEventNode) -> void:
	if _is_extracting or _run_finished or _beyond_midnight:
		return
	_is_extracting = true
	if _weapon_mgr != null:
		_weapon_mgr.transition_locked = true
	if _vfx_pool != null and _player != null:
		_vfx_pool.emit_warm_burst(_player.get_body_center_global())
	elif _vfx_pool != null and evt != null:
		_vfx_pool.emit_warm_burst(evt.global_position + Vector2(0.0, -48.0))
	AudioManager.play_sfx_named("north_gate_depart", "SFX_Priority", 0.0, -3.5)
	AudioManager.fade_out_bgm(1.25)
	if _hud != null:
		_hud.show_alert(&"gold", "古灯桩星辉共鸣！正在安全归港……", 2.5)
	if _player != null:
		_player.play_recall_extract_ascend(_on_recall_extraction_finished)
	else:
		_on_recall_extraction_finished()


func _on_recall_extraction_finished() -> void:
	if _run_finished:
		return
	_finish_run(&"extracted")


func _on_swarm_tick(_evt: WorldEventNode) -> void:
	if _telemetry != null and _evt != null:
		_telemetry.record_world_event_participated(_evt.get_instance_id())
	_player.add_energy(DraftEconomyBalance.SWARM_TICK_ENERGY_GAIN)
	for item: PickupItem in _active_pickups:
		if is_instance_valid(item) and item.visible and not item.is_magnetized():
			item.start_magnet(_player)


func _on_level_up_choice_selected(choice: Dictionary) -> void:
	if _weapon_mgr != null:
		_weapon_mgr.sync_a08_cores(_total_cores_earned_run, _beyond_midnight)
	UpgradeDirector.apply_choice(choice, _weapon_mgr, _player)
	var c_kind: StringName = choice.get("kind", &"") as StringName
	if _beyond_midnight and c_kind == &"bonus_heal_cores":
		var extra_cores: int = maxi(
			0,
			_scale_midnight_cores(DraftEconomyBalance.FALLBACK_BONUS_CORES)
			- DraftEconomyBalance.FALLBACK_BONUS_CORES
		)
		if extra_cores > 0:
			GameState.run["collected_star_cores"] = (
				int(GameState.run.get("collected_star_cores", 0)) + extra_cores
			)
	if _hud != null:
		_hud.play_choice_linkage_fx(choice, _weapon_mgr)
	if _tutorial_overlay != null:
		_tutorial_overlay.visible = true
	if _is_cold_open and not _cold_open_draft_done:
		_cold_open_draft_done = true
		_cold_open_phase = COLD_OPEN_PHASE_MINIBOSS_ENGAGE
		_cold_open_phase_sec = 0.0
		_apply_cold_open_locks(false, true, false, false)
		_spawn_cold_open_miniboss()
		_add_trauma(0.18)
		AudioManager.play_sfx_named("beacon_bell", "SFX_UI", -0.08, -3.0)
		if _tutorial_overlay != null:
			_tutorial_overlay.hide_move_guide()
			_tutorial_overlay.hide_skill_callout()
			_tutorial_overlay.show_confirm_toast("★ 浅滩先驱现身！", 1.55)
			_tutorial_overlay.show_story_radio(
				"阿曜",
				"",
				"新武装成了——前面是浅滩先驱！",
				BattleTutorialOverlay.PORTRAIT_YAO,
				4.2
			)
	if not _pending_draft_queue.is_empty():
		_open_next_level_up_draft()
	elif _pending_boss_victory_choice:
		_pending_boss_victory_choice = false
		open_boss_victory_choice()
	else:
		get_tree().paused = false


func _on_level_up_reroll_requested() -> void:
	if _rerolls_left <= 0:
		return
	_rerolls_left -= 1
	var is_reliquary: bool = (_active_draft_source == &"reliquary")
	var is_ace_shrine: bool = (_active_draft_source == &"ace_shrine")
	var choices: Array[Dictionary] = (
		UpgradeDirector.roll_ace_milestone_choices(
			_weapon_mgr,
			_draft_rng,
			DraftEconomyBalance.DRAFT_CHOICE_COUNT
		)
		if is_ace_shrine
		else UpgradeDirector.roll_choices(
			_weapon_mgr,
			_player.level,
			_draft_rng,
			DraftEconomyBalance.DRAFT_CHOICE_COUNT,
			is_reliquary
		)
	)
	if _telemetry != null and is_reliquary:
		_telemetry.update_last_reliquary_awakening_offer(_choices_have_awakening(choices))
	var header_text: String = _build_draft_header_text(is_reliquary, choices, is_ace_shrine)
	_level_up_overlay.open_with_choices(choices, _rerolls_left, header_text, _weapon_mgr)


func _on_resume_pressed() -> void:
	var was_boss_choice: bool = (_run_modal != null and _run_modal.get_mode() == &"boss_choice")
	_run_modal.close_modal()
	if _level_up_overlay != null and _level_up_overlay.visible:
		get_tree().paused = true
	elif not _pending_draft_queue.is_empty() and not _level_up_delay_active:
		_open_next_level_up_draft()
	else:
		get_tree().paused = false
	if was_boss_choice and _hud != null:
		_hud.show_alert(&"gold", "主动留战！守至 00:00 跨过午夜，迎战深渊密钥与归港信标", 4.5)


func _settle_unfinished_run_before_leave() -> void:
	if _run_finished:
		return
	_run_finished = true
	var outcome: StringName = &"victory" if (_boss_defeated and not _beyond_midnight) else &"recalled"
	if outcome == &"victory":
		_sweep_uncollected_star_cores()
	var run_elapsed: float = _get_total_elapsed_sec()
	var final_lvl: int = _player.level if _player != null else 1
	var summary: Dictionary = GameState.end_current_run(outcome)
	if _telemetry != null:
		var should_write: bool = (
			not telemetry_dir_override.is_empty() or GameState.save_path_override.is_empty()
		)
		if should_write:
			var out_dir: String = (
				telemetry_dir_override
				if not telemetry_dir_override.is_empty()
				else RunTelemetry.DEFAULT_TELEMETRY_DIR
			)
			var payload: Dictionary = _telemetry.build_payload(
				outcome, run_elapsed, final_lvl, summary
			)
			_telemetry.write_to_dir(payload, out_dir)


func _on_return_tavern_pressed() -> void:
	if _is_scene_exiting or _is_cold_open:
		return
	_is_scene_exiting = true
	Engine.time_scale = 1.0
	# Keep the outgoing battle scene frozen underneath the closing curtain so enemies,
	# projectiles, and AoE fields never resume ticking or emitting SFX during transition.
	get_tree().paused = true
	if _weapon_mgr != null:
		_weapon_mgr.transition_locked = true
	if _run_modal != null:
		_run_modal.prepare_for_scene_exit()
	_settle_unfinished_run_before_leave()
	AudioManager.stop_gameplay_sfx()
	AudioManager.fade_out_bgm(0.50)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	GameState.transition_to_scene_adaptive(TAVERN_SCENE, &"tavern", 0.36, 0.38)


func _get_total_elapsed_sec() -> float:
	var pre_midnight: float = maxf(0.0, GameState.RUN_BASE_DURATION_SEC - _remaining_sec)
	var post_midnight: float = (
		float(GameState.run.get("midnight_elapsed", 0.0)) if _beyond_midnight else 0.0
	)
	return pre_midnight + post_midnight


func _on_telemetry_player_damaged(
	hp_loss: float,
	absorbed_by_shield: float,
	_remaining_hp: float
) -> void:
	if _telemetry != null:
		_telemetry.record_player_damaged(_get_total_elapsed_sec(), hp_loss, absorbed_by_shield)


func _on_telemetry_player_healed(amount: float, _current_hp: float) -> void:
	if _telemetry != null:
		_telemetry.record_player_healed(_get_total_elapsed_sec(), amount)


func _world_event_kind_name(kind: int) -> String:
	match kind:
		WorldEventNode.Kind.LAMP_POST:
			return "lamp_post"
		WorldEventNode.Kind.SUNKEN_CHEST:
			return "sunken_chest"
		WorldEventNode.Kind.STARFIRE_SWARM:
			return "starfire_swarm"
		WorldEventNode.Kind.PRIMAL_ALTAR:
			return "primal_altar"
		WorldEventNode.Kind.RECALL_BEACON:
			return "recall_beacon"
		WorldEventNode.Kind.ECHO_RIFT:
			return "echo_rift"
		WorldEventNode.Kind.ACE_SHRINE:
			return "ace_shrine"
	return "unknown"


func _choices_have_awakening(choices: Array[Dictionary]) -> bool:
	for c: Dictionary in choices:
		if (c.get("kind", &"") as StringName) == &"awakening":
			return true
	return false


func _choices_have_marrow_awakening(choices: Array[Dictionary]) -> bool:
	for c: Dictionary in choices:
		if (c.get("kind", &"") as StringName) == &"awakening" and c.get("marrow") != null:
			return true
	return false


func _build_draft_header_text(
	is_reliquary: bool,
	choices: Array[Dictionary],
	is_ace_shrine: bool = false
) -> String:
	if _is_cold_open and not is_reliquary and not is_ace_shrine:
		return "旧罗盘共鸣 · 择一星辉武装强化战力"
	if is_ace_shrine:
		return "亲授秘印圣坛 · 择一铭刻本局王牌"
	if not is_reliquary:
		return "星辉共鸣 · 点击择一强化"
	if _choices_have_marrow_awakening(choices):
		return "星核锁匣启封 · 星髓淬变就绪"
	return "星核锁匣启封 · 点击择一强化"


func is_in_pocket_trial() -> bool:
	return _in_pocket_trial


func perform_tide_scale_return() -> Dictionary:
	var r_id: StringName = StringName(_get_active_region_key())
	if GameState.get_bounty_rank() > 3:
		return {"ok": false, "reason": "rank_too_low"}
	var carried: int = int(GameState.run.get("collected_star_cores", 0))
	if carried <= 0:
		if _hud != null:
			_hud.show_alert(&"cyan", "潮汐天平碑需携至少 1 枚星核方可完成归还", 2.8)
		return {"ok": false, "reason": "no_cores_carried"}
	GameState.run["collected_star_cores"] = 0
	var added: bool = EndgameDirector.record_tide_scale_return(r_id)
	if _hud != null:
		_hud.show_alert(
			&"cyan",
			"潮汐天平碑归还星核（%d ◆）· 归还者进度 %d / 3" % [
				carried, EndgameDirector.get_tide_scale_return_count()
			],
			3.8
		)
	return {"ok": true, "newly_recorded": added, "count": EndgameDirector.get_tide_scale_return_count()}


func get_region_default_vault_id(vault_index: int = 0) -> StringName:
	match StringName(_get_active_region_key()):
		&"wreckmist_bay":
			return &"v2_bell_well" if (vault_index % 2 == 0) else &"v3_oil_atelier"
		&"sol_crater":
			return &"v1_tidal_calibrator" if (vault_index % 2 == 0) else &"v4_armillary_dome"
		_:
			return &"v5_core_shaft"


func _on_rift_triggered(_evt: WorldEventNode, marrow: MarrowData) -> void:
	if _in_pocket_trial or _trial_transitioning or _run_finished or _is_extracting:
		return
	var chosen: MarrowData = marrow if marrow != null else MARROW_THUNDER_ARC
	AudioManager.play_sfx_named("north_gate_depart", "SFX_Priority", 0.0, -3.5)
	_play_trial_warp_transition(func() -> void: enter_pocket_trial_immediate(chosen))


func enter_pocket_trial_immediate(marrow: MarrowData) -> void:
	RunTrialOps.enter_pocket_trial_immediate(self, marrow)


func _on_pocket_trial_finished(won: bool, marrow: MarrowData, summary_text: String) -> void:
	if not _in_pocket_trial:
		return
	for proj: CombatProjectile in _active_projectiles.duplicate():
		if is_instance_valid(proj):
			_release_projectile(proj)
	_play_trial_warp_transition(func() -> void: exit_pocket_trial_immediate(won, marrow, summary_text))


func exit_pocket_trial_immediate(won: bool, marrow: MarrowData, summary_text: String) -> void:
	RunTrialOps.exit_pocket_trial_immediate(self, won, marrow, summary_text)


func _play_trial_warp_transition(midpoint_cb: Callable) -> void:
	RunTrialOps._play_trial_warp_transition(self, midpoint_cb)


func _on_player_trial_poise_hit(world_pos: Vector2) -> void:
	_hud.flash_hit_vignette(true)
	_add_trauma(0.22)
	AudioManager.play_sfx_named("block_metal", "SFX_Impact", 0.05, -2.5)
	_vfx_pool.emit_block_burst(world_pos)
	_spawn_floating_text(
		world_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "定力 -1", Color(0.62, 0.94, 1.0, 1.0), 1.0
	)
	if _pocket_trial_host != null:
		_pocket_trial_host.on_player_trial_poise_hit()
		if _in_pocket_trial:
			_hud.update_trial_banner(_pocket_trial_host.get_hud_status())


func _on_pocket_trial_orb_requested(
	origin: Vector2, direction: Vector2, speed: float, damage: float
) -> void:
	if not _in_pocket_trial:
		return
	_on_enemy_cast_orb(origin, direction, speed, damage, false)


func _on_pocket_trial_lightning_hit_player(world_pos: Vector2) -> void:
	_hud.flash_hit_vignette(true)
	_add_trauma(0.28)
	_vfx_pool.emit_sonic_cut_spark(world_pos, Vector2.UP)
	_spawn_floating_text(
		world_pos + PLAYER_OVERHEAD_TEXT_OFFSET, "雷殛麻痹!", Color(0.68, 0.98, 1.0, 1.0), 1.04
	)


func _on_pocket_trial_pillar_hit(world_pos: Vector2, shattered: bool) -> void:
	AudioManager.play_sfx_named("block_metal", "SFX_Impact", 0.06, -3.5)
	_vfx_pool.emit_sonic_cut_spark(world_pos, Vector2.UP)
	if shattered:
		_add_trauma(0.20)
		_spawn_floating_text(world_pos + Vector2(0.0, -16.0), "冰柱碎裂!", Color(0.62, 0.94, 1.0, 1.0), 0.96)


func _tick_outpost_support(delta: float, player_pos: Vector2) -> void:
	if _active_outpost_bonuses.is_empty() or _player == null:
		return
	# H8 Lv.3: Grant 2 star rings on midnight crossing (elapsed >= 900s)
	var mid_grant: int = int(_active_outpost_bonuses.get("r3_midnight_charge_grant", 0))
	if mid_grant > 0 and not _outpost_midnight_granted and _get_total_elapsed_sec() >= 900.0:
		_outpost_midnight_granted = true
		if _player.has_method("add_charge"):
			_player.call("add_charge", float(mid_grant) * 100.0)
	var sweep_iv: float = float(_active_outpost_bonuses.get("r1_beacon_sweep_interval", 0.0))
	var flare_iv: float = float(_active_outpost_bonuses.get("r2_flare_cannon_interval", 0.0))
	if sweep_iv <= 0.0 and flare_iv <= 0.0:
		return
	_outpost_support_timer += delta
	if sweep_iv > 0.0 and _outpost_support_timer >= sweep_iv:
		_outpost_support_timer -= sweep_iv
		for e: EnemyBase in _active_enemies:
			if e != null and is_instance_valid(e) and not e.is_dead_fast():
				if AssistDirector.is_in_ground_ellipse(player_pos, e.get_ground_global_position(), 420.0):
					e.apply_bell_resonance(3.0, 0.25)
	elif flare_iv > 0.0 and _outpost_support_timer >= flare_iv:
		_outpost_support_timer -= flare_iv
		var base_atk: float = _player.stats.get_attack()
		for e: EnemyBase in _active_enemies:
			if e != null and is_instance_valid(e) and not e.is_dead_fast():
				if AssistDirector.is_in_ground_ellipse(player_pos, e.get_ground_global_position(), 360.0):
					e.receive_combat_hit(base_atk * 2.5, false, Vector2.ZERO, player_pos, &"outpost_h7_flare", true)
