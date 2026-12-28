class_name BattleHud
extends Control
## Commercial forged-brass pure-pixel Battle HUD.
## Top-center clock crest + boss bar + actionable alerts;
## Top-right crisp pixel counter badge for Kills & Star Cores;
## Flush-bottom dock: Left = Character Portrait + Concentric XP Ring + Level/XP & Innate Slot,
## Center = 4 free extra skill slots (1 innate + 4 free = 5 total) with top-right pixel Roman
## numeral badges,
## Right = 3-segment Tri-Star Energy Ring + Q Overload, plus unified PixelTooltip hover.

const PTR_ICON_BOSS: Texture2D = preload("res://ui/theme/textures/ui_ptr_boss_24x24.png")
const PTR_ICON_ELITE: Texture2D = preload("res://ui/theme/textures/ui_ptr_elite_24x24.png")
const PTR_ICON_BEACON: Texture2D = preload("res://ui/theme/textures/ui_ptr_beacon_24x24.png")
const PTR_ICON_ALTAR: Texture2D = preload("res://ui/theme/textures/ui_ptr_altar_24x24.png")
const PTR_ICON_CHEST: Texture2D = preload("res://ui/theme/textures/ui_ptr_reliquary_24x24.png")
const PTR_ICON_RIFT: Texture2D = preload("res://ui/theme/textures/ui_ptr_rift_24x24.png")
const PTR_ICON_MECH_RESEALED: Texture2D = preload("res://ui/theme/textures/diegetic/ui_wax_seal_resealed_24x24.png")

const ICON_KILLS: Texture2D = preload("res://ui/theme/textures/ui_icon_kills_16x16.png")
const ICON_STAR_CORE: Texture2D = preload(
	"res://entities/pickups/assets/pickup_star_core_16x16.png"
)
const ICON_STARDUST: Texture2D = preload("res://entities/pickups/assets/pickup_stardust_16x16.png")
const ICON_PASSIVE: Texture2D = preload("res://assets/icons/icon_passive_lantern_24x24.png")
const PORTRAIT_DEFAULT: Texture2D = preload("res://assets/portraits/portrait_yao_128x128.png")

const RANK_BADGES: Array[Texture2D] = [
	null,
	preload("res://ui/theme/textures/ui_rank_1_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_2_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_3_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_4_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_5_13x11.png"),
]
const RANK_BADGE_STAR: Texture2D = preload("res://ui/theme/textures/ui_rank_star_13x11.png")

const SLOT_BADGE_BASE_POS := Vector2(30.0, 0.0)
const INNATE_BADGE_BASE_POS := Vector2(22.0, -4.0)

const ICON_STAR_LEAP: Texture2D = preload("res://ui/theme/textures/ui_icon_star_leap_24x24.png")
const ICON_SUN_DIM: Texture2D = preload("res://ui/theme/textures/ui_sun_lantern_dim_24x24.png")
const ICON_SUN_LIT: Texture2D = preload("res://ui/theme/textures/ui_sun_lantern_lit_24x24.png")

const BOSS_GAUGE_FRAME: Texture2D = preload("res://ui/theme/textures/ui_boss_gauge_414x54.png")
const MINIBOSS_GAUGE_FRAME: Texture2D = preload(
	"res://ui/theme/textures/ui_miniboss_gauge_414x54.png"
)
const BOSS_PORTRAIT_DEFAULT: Texture2D = preload(
	"res://entities/enemies/assets/portraits/portrait_haishi_boss_48x48.png"
)
const BOSS_TUBE_COUNT: int = 50
const MINIBOSS_TUBE_COUNT: int = 20
const BOSS_TRAIL_HOLD_SEC: float = 0.36
const BOSS_TRAIL_HEAVY_HOLD_SEC: float = 0.22
const BOSS_TRAIL_DECAY_TUBES_PER_SEC: float = 0.58
const BOSS_MAX_TRAIL_LEAD_TUBES: float = 0.85
const BOSS_TUBE_LABEL_BASE_POS := Vector2(706.0, 30.0)
const BOSS_SPARK_ORIGIN := Vector2(782.0, 54.0)
const BOSS_TUBE_HI_COLORS: Array[Color] = [
	Color(1.000, 0.612, 0.647, 1.0),
	Color(1.000, 0.894, 0.518, 1.0),
	Color(0.639, 0.961, 0.988, 1.0),
	Color(0.710, 0.816, 1.000, 1.0),
	Color(0.886, 0.741, 1.000, 1.0),
]

var _alert_timer: float = 0.0
var _vignette_timer: float = 0.0
var _vignette_color: Color = Color(0.95, 0.16, 0.24, 0.0)
var _overload_pulse_time: float = 0.0

@warning_ignore("unused_private_class_variable")
var _boss_tracked_id: int = 0
@warning_ignore("unused_private_class_variable")
var _boss_cached_enemy_id: StringName = &""
@warning_ignore("unused_private_class_variable")
var _boss_cached_name: String = ""
@warning_ignore("unused_private_class_variable")
var _boss_cached_hp: float = -1.0
@warning_ignore("unused_private_class_variable")
var _boss_cached_max_hp: float = -1.0
@warning_ignore("unused_private_class_variable")
var _boss_cached_phase: int = 1
@warning_ignore("unused_private_class_variable")
var _boss_total_tubes: int = BOSS_TUBE_COUNT
@warning_ignore("unused_private_class_variable")
var _boss_current_tube: int = BOSS_TUBE_COUNT
@warning_ignore("unused_private_class_variable")
var _boss_continuous_tubes: float = float(BOSS_TUBE_COUNT)
@warning_ignore("unused_private_class_variable")
var _boss_trail_continuous: float = float(BOSS_TUBE_COUNT)
@warning_ignore("unused_private_class_variable")
var _boss_trail_hold_timer: float = 0.0
@warning_ignore("unused_private_class_variable")
var _boss_break_flash: float = 0.0
@warning_ignore("unused_private_class_variable")
var _boss_num_slam_pop: float = 0.0
@warning_ignore("unused_private_class_variable")
var _boss_phase_lock_flash: float = 0.0
@warning_ignore("unused_private_class_variable")
var _boss_phase_locked: bool = false
@warning_ignore("unused_private_class_variable")
var _boss_is_miniboss: bool = false
var _boss_fx_rng := RandomNumberGenerator.new()
@warning_ignore("unused_private_class_variable")
var _boss_drop_ghost_cursor: int = 0
@warning_ignore("unused_private_class_variable")
var _boss_drop_ghosts_state: Array[Dictionary] = []
@warning_ignore("unused_private_class_variable")
var _boss_drop_sparks_state: Array[Dictionary] = []

var _player_ref: PlayerController = null
var _weapon_mgr_ref: WeaponManager = null
var _extra_weapon_slots: Array[Dictionary] = []
var _innate_weapon_slot: Dictionary = {}

var _cached_xp: int = 0
var _cached_req_xp: int = 12
var _cached_level: int = 1
var _cached_energy: float = 1.0
var _cached_max_energy: float = 3.0
var _last_filled_cells: int = -1
var _star_leap_cd_remaining: float = 0.0
var _star_leap_cd_total: float = PlayerController.DASH_COOLDOWN_SEC
var _overload_active_remaining: float = 0.0
var _overload_active_total: float = PlayerController.OVERLOAD_DURATION
var _cached_kills: int = 0
var _cached_cores: int = 0
var _last_clock_sec: int = -1
var _last_clock_midnight: int = -1
var _last_clock_kills: int = -1
var _last_clock_cores: int = -1
var _ptr_roots: Array[Control] = []
var _ptr_pivots: Array[Control] = []
var _ptr_tips: Array[TextureRect] = []
var _ptr_rims: Array[TextureRect] = []
var _ptr_icons: Array[TextureRect] = []

var _hovered_key: StringName = &""
var _hovered_anchor: Control = null
var _slot_fx_tween: Tween = null
var _badge_fx_tween: Tween = null
var _energy_splash_tween: Tween = null
var _star_leap_unlock_tween: Tween = null
var _star_leap_unlock_active: bool = false
var _active_fx_slot: Control = null
var _pending_final_icon_visible: bool = false
var _pending_final_badge_tex: Texture2D = null
var _pending_final_badge_visible: bool = false
var _pending_final_badge_pos: Vector2 = SLOT_BADGE_BASE_POS

@onready var _timer_label: Label = $TopCenter/TopCrest/TimerLabel
@onready var _trial_hud_box: PanelContainer = $TopCenter/TrialHudBox
@onready var _trial_title_label: Label = $TopCenter/TrialHudBox/TrialVBox/TrialTitleLabel
@onready var _trial_obj_label: Label = $TopCenter/TrialHudBox/TrialVBox/TrialObjLabel
@onready var _boss_bar_box: Control = $TopCenter/BossBarBox
@warning_ignore("unused_private_class_variable")
@onready var _boss_name_label: Label = $TopCenter/BossBarBox/BossNameLabel
@warning_ignore("unused_private_class_variable")
@onready var _boss_mod_badge: ModBadge = $TopCenter/BossBarBox/BossModBadge
@warning_ignore("unused_private_class_variable")
@onready var _boss_tube_label: Label = $TopCenter/BossBarBox/BossTubeLabel
@warning_ignore("unused_private_class_variable")
@onready var _boss_hp_fill: ColorRect = $TopCenter/BossBarBox/BossHpFill
@warning_ignore("unused_private_class_variable")
@onready var _boss_gauge_frame: TextureRect = $TopCenter/BossBarBox/BossGaugeFrame
@onready var _boss_portrait: TextureRect = $TopCenter/BossBarBox/BossPortrait
@onready var _boss_portrait_hit: Control = $TopCenter/BossBarBox/BossPortraitHit
@warning_ignore("unused_private_class_variable")
@onready var _boss_drop_ghost_nodes: Array[Label] = [
	$TopCenter/BossBarBox/TubeDropLayer/DropGhost0 as Label,
	$TopCenter/BossBarBox/TubeDropLayer/DropGhost1 as Label,
	$TopCenter/BossBarBox/TubeDropLayer/DropGhost2 as Label,
	$TopCenter/BossBarBox/TubeDropLayer/DropGhost3 as Label,
]
@warning_ignore("unused_private_class_variable")
@onready var _boss_drop_spark_nodes: Array[ColorRect] = [
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark0 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark1 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark2 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark3 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark4 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark5 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark6 as ColorRect,
	$TopCenter/BossBarBox/TubeDropLayer/DropSpark7 as ColorRect,
]
@onready var _alert_panel: PanelContainer = $TopCenter/AlertBanner
@onready var _alert_label: Label = $TopCenter/AlertBanner/AlertLabel

@onready var _kills_item: HBoxContainer = $TopRightCounters/HBox/KillsItem
@onready var _kills_value: Label = $TopRightCounters/HBox/KillsItem/KillsValue
@onready var _cores_item: HBoxContainer = $TopRightCounters/HBox/CoresItem
@onready var _cores_value: Label = $TopRightCounters/HBox/CoresItem/CoresValue
@onready var _marrow_tray: PanelContainer = $MarrowTray
@onready var _marrow_icons: Array[TextureRect] = [
	$MarrowTray/HBox/Marrow0 as TextureRect,
	$MarrowTray/HBox/Marrow1 as TextureRect,
	$MarrowTray/HBox/Marrow2 as TextureRect,
]

@onready var _bottom_dock: Control = $BottomDock
@onready var _xp_ring: ColorRect = $BottomDock/XpRing
@onready var _portrait_rect: TextureRect = $BottomDock/Portrait
@onready var _portrait_fx: ColorRect = $BottomDock/PortraitFx
@onready var _portrait_hit: Control = $BottomDock/PortraitHit
@onready var _level_plaque: PanelContainer = $BottomDock/LevelPlaque
@onready var _xp_hover_bg: ColorRect = $BottomDock/LevelPlaque/HoverBg
@onready var _level_label: Label = $BottomDock/LevelPlaque/LevelLabel
@onready var _innate_slot: Control = $BottomDock/InnateSlot
@onready var _innate_icon: TextureRect = $BottomDock/InnateSlot/Icon
@onready var _innate_hover_glow: Control = $BottomDock/InnateSlot/HoverGlow
@onready var _innate_resonance_pending: Control = $BottomDock/InnateSlot/ResonancePending
@onready var _innate_rank_badge: TextureRect = $BottomDock/InnateSlot/RankBadge
@onready var _slots_container: HBoxContainer = $BottomDock/WeaponSlots
@onready var _energy_ring: ColorRect = $BottomDock/EnergyRing
@onready var _overload_icon: TextureRect = $BottomDock/OverloadIcon
@onready var _overload_duration_mask: ColorRect = $BottomDock/OverloadDurationMask
@onready var _overload_burn_fx: ColorRect = $BottomDock/OverloadBurnFx
@onready var _energy_splash_fx: ColorRect = $BottomDock/EnergySplashFx
@onready var _overload_hit: Control = $BottomDock/OverloadHit
@onready var _overload_key_dim: PanelContainer = $BottomDock/QKeycapDim
@onready var _overload_key_ready: PanelContainer = $BottomDock/QKeycapReady
@onready var _star_leap_btn: Control = $BottomDock/StarLeapBtn
@onready var _star_leap_frame: TextureRect = $BottomDock/StarLeapBtn/Frame
@onready var _star_leap_icon: TextureRect = $BottomDock/StarLeapBtn/Icon
@onready var _star_leap_cd_mask: ColorRect = $BottomDock/StarLeapBtn/CooldownMask
@onready var _star_leap_ready_fx: ColorRect = $BottomDock/StarLeapBtn/ReadyAuraFx
@onready var _star_leap_unlock_fx: ColorRect = $BottomDock/StarLeapBtn/UnlockBurstFx
@onready var _star_leap_hover_glow: TextureRect = $BottomDock/StarLeapBtn/HoverGlow
@onready var _star_leap_keycap: PanelContainer = $BottomDock/StarLeapBtn/SpaceKeycap
@onready var _vignette: ColorRect = $HitVignette
@onready var _pointers_layer: Control = $PointersLayer
@onready var _tooltip: PixelTooltip = $HudTooltip


func _ready() -> void:
	_boss_fx_rng.seed = 0x504E4248
	_boss_bar_box.visible = false
	_clear_boss_tube_shatter_fx()
	_alert_panel.visible = false
	_vignette.visible = false
	_tooltip.hide_tooltip()
	_cache_pointer_nodes()
	_refresh_energy_cells()
	_refresh_active_skill_pills()


func _cache_pointer_nodes() -> void:
	_ptr_roots.clear()
	_ptr_pivots.clear()
	_ptr_tips.clear()
	_ptr_rims.clear()
	_ptr_icons.clear()
	if _pointers_layer == null:
		return
	for ptr_node: Node in _pointers_layer.get_children():
		if ptr_node is Control:
			var ptr: Control = ptr_node as Control
			ptr.visible = false
			_ptr_roots.append(ptr)
			_ptr_pivots.append(ptr.get_node("ArrowPivot") as Control)
			_ptr_tips.append(ptr.get_node("ArrowPivot/ArrowTip") as TextureRect)
			_ptr_rims.append(ptr.get_node("RingRim") as TextureRect)
			_ptr_icons.append(ptr.get_node("Icon") as TextureRect)


func _process(delta: float) -> void:
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			_alert_panel.visible = false

	if _vignette_timer > 0.0:
		_vignette_timer = maxf(0.0, _vignette_timer - delta)
		var alpha: float = (_vignette_timer / 0.35) * 0.78
		_vignette.color = Color(_vignette_color.r, _vignette_color.g, _vignette_color.b, alpha)
		_vignette.visible = alpha > 0.01

	if _boss_bar_box != null and _boss_bar_box.visible:
		_tick_boss_bar_fx(delta)

	if _player_ref != null and is_instance_valid(_player_ref):
		var cd_rem: float = _player_ref.get_dash_cooldown_remaining()
		if cd_rem > 0.0 or _star_leap_cd_remaining > 0.0:
			update_star_leap_cooldown(cd_rem, PlayerController.DASH_COOLDOWN_SEC)
		var ov_rem: float = _player_ref.overload_timer
		if ov_rem > 0.0 or _overload_active_remaining > 0.0:
			update_overload_active(ov_rem, PlayerController.OVERLOAD_DURATION)

	if _overload_burn_fx != null and _overload_burn_fx.visible and _overload_icon != null:
		_overload_pulse_time += delta
		# Keep pixel-art icon at exact 1:1 scale (zero irregular NEAREST pixel-crawl jitter);
		# drive an aggressive, exact 1.0s seamlessly loopable solar-core luminance surge!
		_overload_icon.scale = Vector2.ONE
		var surge: float = pow(0.5 - 0.5 * cos(_overload_pulse_time * TAU), 1.8)
		_overload_icon.modulate = Color(
			1.04 + 0.58 * surge, 0.92 + 0.50 * surge, 0.78 + 0.34 * surge, 1.0
		)
	elif _star_leap_ready_fx != null and _star_leap_ready_fx.visible:
		_overload_pulse_time += delta

	if (
		_star_leap_ready_fx != null
		and _star_leap_ready_fx.visible
		and _star_leap_icon != null
		and not _star_leap_unlock_active
	):
		# Keep pixel-art icon at exact 1:1 scale (zero uneven vibration); exact 2.0s seamless calm breath.
		_star_leap_icon.scale = Vector2.ONE
		var lb: float = 1.02 + 0.12 * (0.5 - 0.5 * cos(_overload_pulse_time * PI))
		_star_leap_icon.modulate = Color(lb, lb * 1.03, lb * 1.06, 1.0)


func bind_run_context(player: PlayerController, weapon_mgr: WeaponManager) -> void:
	_player_ref = player
	_weapon_mgr_ref = weapon_mgr
	if (
		_player_ref != null
		and _player_ref.character_data != null
		and _player_ref.character_data.portrait_texture != null
	):
		_portrait_rect.texture = _player_ref.character_data.portrait_texture
	if _weapon_mgr_ref != null:
		update_loadout(_weapon_mgr_ref)


func update_clock(remaining_sec: float, beyond_midnight: bool, kills: int, cores: int) -> void:
	_cached_kills = kills
	_cached_cores = cores
	var midnight_flag: int = 1 if beyond_midnight else 0
	var total_sec: int = 0 if beyond_midnight else int(ceil(remaining_sec))
	if total_sec != _last_clock_sec or midnight_flag != _last_clock_midnight:
		_last_clock_sec = total_sec
		_last_clock_midnight = midnight_flag
		if beyond_midnight:
			_timer_label.text = "00:00"
			_timer_label.modulate = Color(1.0, 0.271, 0.345, 1.0)
		else:
			var mins: int = int(floor(float(total_sec) / 60.0))
			var secs: int = total_sec % 60
			_timer_label.text = "%02d:%02d" % [mins, secs]
			_timer_label.modulate = Color(1.0, 0.941, 0.659, 1.0)
	if kills != _last_clock_kills:
		_last_clock_kills = kills
		_kills_value.text = "%d" % kills
	if cores != _last_clock_cores:
		_last_clock_cores = cores
		_cores_value.text = "%d" % cores


func update_energy(current_energy: float, max_energy: float) -> void:
	var prev_cells: int = _last_filled_cells
	_cached_energy = current_energy
	_cached_max_energy = maxf(max_energy, 1.0)
	var ratio: float = clampf(_cached_energy / _cached_max_energy, 0.0, 1.0)
	var new_cells: int = clampi(int(floor(ratio * 3.0 + 0.0001)), 0, 3)
	_last_filled_cells = new_cells

	_refresh_energy_cells()
	_refresh_active_skill_pills()

	if prev_cells >= 0 and new_cells > prev_cells:
		_trigger_energy_cell_splash(new_cells)
		if prev_cells < 1 and new_cells >= 1 and _star_leap_cd_remaining <= 0.0:
			_trigger_star_leap_unlock_fx()

	if _hovered_key == &"energy" or _hovered_key == &"star_leap" or _hovered_key == &"overload":
		_refresh_active_tooltip()


func update_star_leap_cooldown(
	remaining: float, total: float = PlayerController.DASH_COOLDOWN_SEC
) -> void:
	var was_on_cd: bool = _star_leap_cd_remaining > 0.0
	_star_leap_cd_remaining = maxf(remaining, 0.0)
	_star_leap_cd_total = maxf(total, 0.01)
	var is_on_cd: bool = _star_leap_cd_remaining > 0.0
	_refresh_active_skill_pills()
	if was_on_cd and not is_on_cd and _cached_energy >= 1.0:
		_trigger_star_leap_unlock_fx()


func update_overload_active(
	remaining: float, total: float = PlayerController.OVERLOAD_DURATION
) -> void:
	_overload_active_remaining = maxf(remaining, 0.0)
	_overload_active_total = maxf(total, 0.01)
	_refresh_active_skill_pills()


func _trigger_energy_cell_splash(cell_count: int) -> void:
	if _energy_splash_fx == null:
		return
	if _energy_splash_tween != null and _energy_splash_tween.is_valid():
		_energy_splash_tween.kill()
	# Exact clockwise-from-12-o'clock notch angles for the 3 horseshoe segments (bottom_gap_half =
	# 0.10):
	# Cell 1 -> Notch 1 (-48 deg), Cell 2 -> Notch 2 (+48 deg), Cell 3 -> Right wall of Q (+144 deg)
	var seg_idx: int = clampi(cell_count - 1, 0, 2)
	var notch_angles: Array[float] = [deg_to_rad(-48.0), deg_to_rad(48.0), deg_to_rad(144.0)]
	var hit_ang: float = notch_angles[seg_idx]

	_energy_splash_fx.visible = true
	_energy_splash_fx.set_instance_shader_parameter(&"impact_angle", hit_ang)
	_energy_splash_fx.set_instance_shader_parameter(&"seg_index", float(seg_idx))
	_energy_splash_fx.set_instance_shader_parameter(&"splash_progress", 0.0)

	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.02, -7.5, 0.96 + float(seg_idx) * 0.16)

	_energy_splash_tween = create_tween()
	_energy_splash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_energy_splash_tween.tween_method(
		func(val: float) -> void:
			if is_instance_valid(_energy_splash_fx):
				_energy_splash_fx.set_instance_shader_parameter(&"splash_progress", val)
				if val >= 0.999:
					_energy_splash_fx.visible = false,
		0.0,
		1.0,
		0.50
	)


func _trigger_star_leap_unlock_fx() -> void:
	if _star_leap_unlock_tween != null and _star_leap_unlock_tween.is_valid():
		_star_leap_unlock_tween.kill()
	_star_leap_unlock_active = true

	if _star_leap_btn != null:
		_star_leap_btn.scale = Vector2.ONE
	if _star_leap_frame != null:
		_star_leap_frame.modulate = Color(1.42, 1.54, 1.62, 1.0)
	if _star_leap_icon != null:
		_star_leap_icon.scale = Vector2.ONE
		_star_leap_icon.modulate = Color(1.48, 1.60, 1.68, 1.0)
	if _star_leap_keycap != null:
		_star_leap_keycap.modulate = Color(1.26, 1.42, 1.50, 1.0)
	if _star_leap_ready_fx != null:
		_star_leap_ready_fx.visible = true
		_star_leap_ready_fx.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _star_leap_unlock_fx != null:
		_star_leap_unlock_fx.visible = true
		_star_leap_unlock_fx.set_instance_shader_parameter(&"unlock_progress", 0.0)

	_star_leap_unlock_tween = create_tween()
	_star_leap_unlock_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_star_leap_unlock_tween.set_parallel(true)

	if _star_leap_unlock_fx != null:
		_star_leap_unlock_tween.tween_method(
			func(val: float) -> void:
				if is_instance_valid(_star_leap_unlock_fx):
					_star_leap_unlock_fx.set_instance_shader_parameter(&"unlock_progress", val)
					if val >= 0.999:
						_star_leap_unlock_fx.visible = false,
			0.0,
			1.0,
			0.32
		)
	if _star_leap_frame != null:
		_star_leap_unlock_tween.tween_property(
			_star_leap_frame, "modulate", Color.WHITE, 0.28
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _star_leap_icon != null:
		_star_leap_unlock_tween.tween_property(
			_star_leap_icon, "modulate", Color(1.06, 1.08, 1.10, 1.0), 0.30
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _star_leap_keycap != null:
		_star_leap_unlock_tween.tween_property(
			_star_leap_keycap, "modulate", Color.WHITE, 0.26
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _star_leap_ready_fx != null:
		_star_leap_unlock_tween.tween_property(
			_star_leap_ready_fx, "modulate:a", 1.0, 0.22
		).set_delay(0.08)
	_star_leap_unlock_tween.tween_callback(func() -> void:
		_star_leap_unlock_active = false
	).set_delay(0.31)


func update_xp(current_xp: int, required_xp: int, level: int) -> void:
	_cached_xp = current_xp
	_cached_req_xp = maxi(required_xp, 1)
	_cached_level = level
	var ratio: float = clampf(float(current_xp) / maxf(float(required_xp), 1.0), 0.0, 0.995)
	var mat: ShaderMaterial = _xp_ring.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("fill_ratio", ratio)
	_level_label.text = "Lv.%d" % level
	if _hovered_key == &"xp":
		_refresh_active_tooltip()


func update_loadout(weapon_mgr: WeaponManager) -> void:
	if weapon_mgr == null:
		return
	_weapon_mgr_ref = weapon_mgr
	_innate_weapon_slot = weapon_mgr.get_innate_weapon_slot()
	_update_innate_slot()
	update_weapons(weapon_mgr.get_extra_weapon_slots())
	_update_marrow_tray()


func _update_marrow_tray() -> void:
	if _marrow_tray == null:
		return
	if _weapon_mgr_ref == null or _weapon_mgr_ref.unfused_marrows.is_empty():
		_marrow_tray.visible = false
		return
	_marrow_tray.visible = true
	for i: int in range(_marrow_icons.size()):
		var rect: TextureRect = _marrow_icons[i]
		if rect == null:
			continue
		if i < _weapon_mgr_ref.unfused_marrows.size():
			var md: MarrowData = _weapon_mgr_ref.unfused_marrows[i]
			rect.texture = md.icon if md != null else null
			rect.visible = rect.texture != null
		else:
			rect.texture = null
			rect.visible = false


func _update_innate_slot() -> void:
	if _innate_slot == null:
		return
	if _innate_weapon_slot.is_empty():
		if _innate_resonance_pending != null:
			_innate_resonance_pending.visible = false
		_innate_slot.visible = false
		return
	_innate_slot.visible = true
	var wdata: WeaponData = _innate_weapon_slot["data"] as WeaponData
	var lvl: int = int(_innate_weapon_slot["level"])
	var awakened: bool = bool(_innate_weapon_slot["awakened"])
	if wdata != null:
		_innate_icon.texture = wdata.icon
		_innate_icon.visible = true
	if awakened:
		_innate_rank_badge.texture = RANK_BADGE_STAR
		_innate_rank_badge.visible = true
	else:
		var tex: Texture2D = RANK_BADGES[clampi(lvl, 1, 5)]
		_innate_rank_badge.texture = tex
		_innate_rank_badge.visible = tex != null
	var need_resonance: bool = (lvl >= 5 and not awakened)
	if _innate_resonance_pending != null:
		_innate_resonance_pending.visible = need_resonance


func update_weapons(extra_slots: Array[Dictionary]) -> void:
	_finalize_active_slot_fx()
	_extra_weapon_slots = extra_slots
	var slot_nodes: Array[Node] = _slots_container.get_children()
	for i: int in range(slot_nodes.size()):
		var slot_node: Control = slot_nodes[i] as Control
		var icon_rect: TextureRect = slot_node.get_node("Icon") as TextureRect
		var rank_badge: TextureRect = slot_node.get_node("RankBadge") as TextureRect
		var res_pending: Control = slot_node.get_node_or_null("ResonancePending") as Control
		if i < extra_slots.size():
			var entry: Dictionary = extra_slots[i]
			var wdata: WeaponData = entry["data"] as WeaponData
			var lvl: int = int(entry["level"])
			var awakened: bool = bool(entry["awakened"])
			icon_rect.texture = wdata.icon
			icon_rect.visible = true
			if awakened:
				rank_badge.texture = RANK_BADGE_STAR
				rank_badge.visible = true
			else:
				var tex: Texture2D = RANK_BADGES[clampi(lvl, 1, 5)]
				rank_badge.texture = tex
				rank_badge.visible = tex != null
			var need_resonance: bool = (lvl >= 5 and not awakened)
			if res_pending != null:
				res_pending.visible = need_resonance
		else:
			icon_rect.texture = null
			icon_rect.visible = false
			rank_badge.texture = null
			rank_badge.visible = false
			if res_pending != null:
				res_pending.visible = false
	if _hovered_key != &"":
		_refresh_active_tooltip()


func play_choice_linkage_fx(choice: Dictionary, weapon_mgr: WeaponManager) -> void:
	# Pure visual bottom-dock HUD linkage when player confirms a Level-Up / Reliquary card (no text
	# clutter):
	# - First-Time Weapon Learn: 2-stage empty-socket charge-up anticipation -> forging burst reveal ->
	# I badge stamp
	# - Weapon Upgrade (Lv.2-5) / Awakening: upward slot surge -> Roman numeral coin-flip transform
	# (old -> new) + BadgeFx burst
	# - Innate Weapon / Passive Star-Wick: circular starlight gather & bloom around Yao's portrait
	if weapon_mgr == null:
		return
	var kind: StringName = choice.get("kind", &"wick") as StringName
	var choice_id: StringName = choice.get("id", &"") as StringName
	var is_new: bool = bool(choice.get("is_new", false))

	if kind == &"weapon" or kind == &"awakening":
		var extra_idx: int = -1
		var target_lvl: int = 1
		var target_awakened: bool = (kind == &"awakening")
		var extras: Array[Dictionary] = weapon_mgr.get_extra_weapon_slots()
		for i: int in range(extras.size()):
			var wd: WeaponData = extras[i]["data"] as WeaponData
			if wd != null and wd.weapon_id == choice_id:
				extra_idx = i
				target_lvl = int(extras[i]["level"])
				target_awakened = bool(extras[i]["awakened"])
				break

		if extra_idx >= 0 and extra_idx < _slots_container.get_child_count():
			var slot_node: Control = _slots_container.get_child(extra_idx) as Control
			if is_new and not target_awakened:
				_trigger_new_weapon_learn_fx(slot_node)
			else:
				_trigger_weapon_upgrade_fx(slot_node, target_lvl, target_awakened, false)
			return

		# Innate weapon -> compact octagonal socket cradled at portrait upper-right (0 XP overlap)!
		if _innate_slot != null and _innate_slot.visible:
			var innate: Dictionary = weapon_mgr.get_innate_weapon_slot()
			var innate_lvl: int = int(innate.get("level", 1))
			var innate_awake: bool = target_awakened or bool(innate.get("awakened", false))
			_trigger_weapon_upgrade_fx(_innate_slot, innate_lvl, innate_awake, true)
			return

		var i_tint: Vector3 = Vector3(0.98, 0.68, 1.0) if target_awakened else Vector3(1.0, 0.88, 0.42)
		_trigger_portrait_fx(i_tint)
		return

	# Passive Star-Wick -> astral star-cyan gather & bloom around Portrait
	_trigger_portrait_fx(Vector3(0.55, 0.92, 0.98))


func _finalize_active_slot_fx() -> void:
	if _slot_fx_tween != null and _slot_fx_tween.is_valid():
		_slot_fx_tween.kill()
	_slot_fx_tween = null
	if _badge_fx_tween != null and _badge_fx_tween.is_valid():
		_badge_fx_tween.kill()
	_badge_fx_tween = null

	if _active_fx_slot != null and is_instance_valid(_active_fx_slot):
		var icon_rect: TextureRect = _active_fx_slot.get_node_or_null("Icon") as TextureRect
		var rank_badge: TextureRect = _active_fx_slot.get_node_or_null("RankBadge") as TextureRect
		var slot_fx: ColorRect = _active_fx_slot.get_node_or_null("SlotFx") as ColorRect
		var badge_fx: ColorRect = _active_fx_slot.get_node_or_null("BadgeFx") as ColorRect
		if icon_rect != null:
			icon_rect.visible = _pending_final_icon_visible
			icon_rect.scale = Vector2.ONE
			icon_rect.modulate = Color.WHITE
		if rank_badge != null:
			if _pending_final_badge_tex != null:
				rank_badge.texture = _pending_final_badge_tex
			rank_badge.visible = _pending_final_badge_visible
			rank_badge.scale = Vector2.ONE
			rank_badge.position = _pending_final_badge_pos
			rank_badge.modulate = Color.WHITE
		if slot_fx != null:
			slot_fx.visible = false
		if badge_fx != null:
			badge_fx.visible = false
	_active_fx_slot = null

	if _portrait_rect != null:
		_portrait_rect.scale = Vector2.ONE
		_portrait_rect.modulate = Color.WHITE
	if _portrait_fx != null:
		_portrait_fx.visible = false


func _trigger_new_weapon_learn_fx(slot_node: Control) -> void:
	# 2-stage First-Time Learn choreography:
	# Beat 1 (0.00..0.42s): Icon & RankBadge stay hidden while empty slot gathers inward starlight &
	# heats up
	# Beat 2 (0.42s): Forging starburst erupts -> Icon materializes with snappy elastic pop
	# Beat 3 (0.54s): Roman numeral I stamps into top-right corner with its own BadgeFx burst
	_finalize_active_slot_fx()
	var icon_rect: TextureRect = slot_node.get_node_or_null("Icon") as TextureRect
	var rank_badge: TextureRect = slot_node.get_node_or_null("RankBadge") as TextureRect
	var slot_fx: ColorRect = slot_node.get_node_or_null("SlotFx") as ColorRect
	var badge_fx: ColorRect = slot_node.get_node_or_null("BadgeFx") as ColorRect

	_active_fx_slot = slot_node
	_pending_final_icon_visible = true
	_pending_final_badge_tex = RANK_BADGES[1]
	_pending_final_badge_visible = true
	_pending_final_badge_pos = SLOT_BADGE_BASE_POS

	# Hide icon & badge during Beat 1 charge-up so player feels the empty socket forging the new weapon
	if icon_rect != null:
		icon_rect.visible = false
		icon_rect.pivot_offset = icon_rect.size * 0.5
		icon_rect.scale = Vector2(0.18, 0.18)
		icon_rect.modulate = Color(2.4, 2.2, 1.4, 1.0)
	if rank_badge != null:
		rank_badge.texture = RANK_BADGES[1]
		rank_badge.visible = false
		rank_badge.pivot_offset = rank_badge.size * 0.5
		rank_badge.scale = Vector2(1.36, 1.36)
		rank_badge.position = Vector2(SLOT_BADGE_BASE_POS.x, SLOT_BADGE_BASE_POS.y - 5.0)
		rank_badge.modulate = Color(1.42, 1.32, 1.05, 1.0)

	AudioManager.play_sfx_named("card_deal", "SFX_UI", 0.01, -6.5, 0.86)

	_slot_fx_tween = create_tween()
	_slot_fx_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slot_fx_tween.set_ignore_time_scale(true)
	_slot_fx_tween.set_parallel(true)

	if slot_fx != null:
		slot_fx.visible = true
		slot_fx.set_instance_shader_parameter(&"fx_mode", 0)
		slot_fx.set_instance_shader_parameter(&"tint_rgb", Vector3(1.0, 0.88, 0.42))
		slot_fx.set_instance_shader_parameter(&"fx_progress", 0.0)
		_slot_fx_tween.tween_method(
			func(val: float) -> void:
				if is_instance_valid(slot_fx):
					slot_fx.set_instance_shader_parameter(&"fx_progress", val)
					if val >= 0.999:
						slot_fx.visible = false,
			0.0,
			1.0,
			0.94
		)

	# Beat 2: Materialize weapon icon right at charge peak (p = 0.45 -> t = 0.42s)
	_slot_fx_tween.tween_callback(func() -> void:
		AudioManager.play_sfx_named("card_deal", "SFX_UI", 0.01, -3.5, 1.32)
		if icon_rect != null and is_instance_valid(icon_rect):
			icon_rect.visible = true
	).set_delay(0.42)

	if icon_rect != null:
		_slot_fx_tween.tween_property(
			icon_rect, "scale", Vector2(1.18, 1.18), 0.14
		).set_delay(0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			icon_rect, "scale", Vector2.ONE, 0.18
		).set_delay(0.56).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(icon_rect, "modulate", Color.WHITE, 0.30).set_delay(0.42)

	# Beat 3: Stamp Roman numeral I into top-right corner with mini BadgeFx flash (t = 0.54s)
	_slot_fx_tween.tween_callback(func() -> void:
		if rank_badge != null and is_instance_valid(rank_badge):
			rank_badge.visible = true
		_play_badge_burst(badge_fx, 4, Vector3(1.0, 0.90, 0.44), 0.44)
	).set_delay(0.54)

	if rank_badge != null:
		_slot_fx_tween.tween_property(
			rank_badge, "scale", Vector2.ONE, 0.24
		).set_delay(0.54).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			rank_badge, "position:y", SLOT_BADGE_BASE_POS.y, 0.20
		).set_delay(0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(rank_badge, "modulate", Color.WHITE, 0.28).set_delay(0.54)


func _trigger_weapon_upgrade_fx(
	slot_node: Control, target_lvl: int, is_awake: bool, is_octagon: bool = false
) -> void:
	# 3-beat Upgrade / Awakening choreography centered on Roman numeral transformation:
	# - Square slots use fx_mode 1/2; Octagonal Innate slot uses strictly octagon-clipped fx_mode 6/7!
	# Beat 1 (0.00..0.24s): Upward slot surge feeds into top-right badge while OLD numeral flips
	# edge-on
	# Beat 2 (0.24s): Numeral swaps old -> new (e.g. I -> II, V -> ★), jumps with overshoot & erupts
	# BadgeFx
	# Beat 3 (0.24..0.82s): New numeral settles crisp with warm/prismatic afterglow
	_finalize_active_slot_fx()
	var icon_rect: TextureRect = slot_node.get_node_or_null("Icon") as TextureRect
	var rank_badge: TextureRect = slot_node.get_node_or_null("RankBadge") as TextureRect
	var slot_fx: ColorRect = slot_node.get_node_or_null("SlotFx") as ColorRect
	var badge_fx: ColorRect = slot_node.get_node_or_null("BadgeFx") as ColorRect

	var old_tex: Texture2D = RANK_BADGES[5] if is_awake else RANK_BADGES[clampi(target_lvl - 1, 1, 5)]
	var new_tex: Texture2D = RANK_BADGE_STAR if is_awake else RANK_BADGES[clampi(target_lvl, 1, 5)]
	var tint_v: Vector3 = Vector3(0.98, 0.68, 1.0) if is_awake else Vector3(1.0, 0.88, 0.44)
	var base_badge_pos: Vector2 = INNATE_BADGE_BASE_POS if is_octagon else SLOT_BADGE_BASE_POS

	_active_fx_slot = slot_node
	_pending_final_icon_visible = true
	_pending_final_badge_tex = new_tex
	_pending_final_badge_visible = new_tex != null
	_pending_final_badge_pos = base_badge_pos

	_slot_fx_tween = create_tween()
	_slot_fx_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slot_fx_tween.set_ignore_time_scale(true)
	_slot_fx_tween.set_parallel(true)

	# Slot energy surge (square fx_mode 1/2 OR strictly octagon-clipped fx_mode 6/7)
	if slot_fx != null:
		slot_fx.visible = true
		var mode_id: int = (7 if is_awake else 6) if is_octagon else (2 if is_awake else 1)
		slot_fx.set_instance_shader_parameter(&"fx_mode", mode_id)
		slot_fx.set_instance_shader_parameter(&"tint_rgb", tint_v)
		slot_fx.set_instance_shader_parameter(&"fx_progress", 0.0)
		_slot_fx_tween.tween_method(
			func(val: float) -> void:
				if is_instance_valid(slot_fx):
					slot_fx.set_instance_shader_parameter(&"fx_progress", val)
					if val >= 0.999:
						slot_fx.visible = false,
			0.0,
			1.0,
			0.72 if is_awake else 0.58
		)

	# Icon subtle confident pulse as energy surges through it
	if icon_rect != null:
		icon_rect.visible = true
		icon_rect.pivot_offset = icon_rect.size * 0.5
		icon_rect.scale = Vector2.ONE
		icon_rect.modulate = Color(1.38, 1.32, 1.10, 1.0)
		var peak_s: float = 1.20 if is_awake else 1.12
		_slot_fx_tween.tween_property(
			icon_rect, "scale", Vector2(peak_s, peak_s), 0.14
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			icon_rect, "scale", Vector2.ONE, 0.22
		).set_delay(0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(icon_rect, "modulate", Color.WHITE, 0.34)

	# Roman numeral coin-flip transformation (old numeral -> edge-on -> burst into new numeral)
	if rank_badge != null and new_tex != null:
		rank_badge.visible = true
		rank_badge.texture = old_tex if old_tex != null else new_tex
		rank_badge.pivot_offset = rank_badge.size * 0.5
		rank_badge.scale = Vector2.ONE
		rank_badge.position = base_badge_pos
		rank_badge.modulate = Color.WHITE

		# Wind-up: compress X edge-on & warm-gleam right as the slot surge arrives (0.06..0.24s)
		_slot_fx_tween.tween_property(
			rank_badge, "scale", Vector2(0.08, 1.12), 0.18
		).set_delay(0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_slot_fx_tween.tween_property(
			rank_badge, "modulate", Color(1.38, 1.28, 1.02, 1.0), 0.18
		).set_delay(0.06)

		# Flip impact at t = 0.24s: swap texture to NEW numeral & erupt hollow-center BadgeFx around it
		_slot_fx_tween.tween_callback(func() -> void:
			AudioManager.play_sfx_named("card_deal", "SFX_UI", 0.01, -3.5, 1.38 if is_awake else 1.24)
			if is_instance_valid(rank_badge):
				rank_badge.texture = new_tex
				rank_badge.modulate = Color(1.38, 1.16, 1.48, 1.0) if is_awake else Color(1.42, 1.32, 1.05, 1.0)
			_play_badge_burst(badge_fx, 5 if is_awake else 4, tint_v, 0.66 if is_awake else 0.56)
		).set_delay(0.24)

		# Spring out with crisp pixel-faithful stamp-pop + 4px upward hop, then settle cleanly
		var pop_scale: Vector2 = Vector2(1.30, 1.26) if is_awake else Vector2(1.24, 1.20)
		_slot_fx_tween.tween_property(
			rank_badge, "scale", pop_scale, 0.13
		).set_delay(0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			rank_badge, "position:y", base_badge_pos.y - 4.5, 0.13
		).set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			rank_badge, "scale", Vector2.ONE, 0.24
		).set_delay(0.37).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			rank_badge, "position:y", base_badge_pos.y, 0.22
		).set_delay(0.37).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_slot_fx_tween.tween_property(rank_badge, "modulate", Color.WHITE, 0.34).set_delay(0.28)


func _play_badge_burst(badge_fx: ColorRect, mode: int, tint_v: Vector3, dur: float) -> void:
	if badge_fx == null or not is_instance_valid(badge_fx):
		return
	if _badge_fx_tween != null and _badge_fx_tween.is_valid():
		_badge_fx_tween.kill()
	badge_fx.visible = true
	badge_fx.set_instance_shader_parameter(&"fx_mode", mode)
	badge_fx.set_instance_shader_parameter(&"tint_rgb", tint_v)
	badge_fx.set_instance_shader_parameter(&"fx_progress", 0.0)
	_badge_fx_tween = create_tween()
	_badge_fx_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_badge_fx_tween.set_ignore_time_scale(true)
	_badge_fx_tween.tween_method(
		func(val: float) -> void:
			if is_instance_valid(badge_fx):
				badge_fx.set_instance_shader_parameter(&"fx_progress", val)
				if val >= 0.999:
					badge_fx.visible = false,
		0.0,
		1.0,
		dur
	)


func _trigger_portrait_fx(tint_v: Vector3) -> void:
	_finalize_active_slot_fx()
	AudioManager.play_sfx_named("card_deal", "SFX_UI", 0.01, -4.5, 1.16)
	_slot_fx_tween = create_tween()
	_slot_fx_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slot_fx_tween.set_ignore_time_scale(true)
	_slot_fx_tween.set_parallel(true)

	if _portrait_rect != null:
		_portrait_rect.pivot_offset = _portrait_rect.size * 0.5
		_portrait_rect.scale = Vector2.ONE
		_portrait_rect.modulate = Color.WHITE
		_slot_fx_tween.tween_property(
			_portrait_rect, "scale", Vector2(1.13, 1.13), 0.14
		).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(
			_portrait_rect, "modulate", Color(1.38, 1.34, 1.18, 1.0), 0.14
		).set_delay(0.18)
		_slot_fx_tween.tween_property(
			_portrait_rect, "scale", Vector2.ONE, 0.22
		).set_delay(0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_slot_fx_tween.tween_property(_portrait_rect, "modulate", Color.WHITE, 0.30).set_delay(0.32)

	if _portrait_fx != null:
		_portrait_fx.visible = true
		_portrait_fx.set_instance_shader_parameter(&"fx_mode", 3)
		_portrait_fx.set_instance_shader_parameter(&"tint_rgb", tint_v)
		_portrait_fx.set_instance_shader_parameter(&"fx_progress", 0.0)
		_slot_fx_tween.tween_method(
			func(val: float) -> void:
				if is_instance_valid(_portrait_fx):
					_portrait_fx.set_instance_shader_parameter(&"fx_progress", val)
					if val >= 0.999:
						_portrait_fx.visible = false,
			0.0,
			1.0,
			0.64
		)


static func compute_boss_tube_state(
	current_hp: float, max_hp: float, total_tubes: int
) -> Dictionary:
	var safe_tubes: int = maxi(total_tubes, 1)
	var safe_max: float = maxf(max_hp, 1.0)
	var clamped_hp: float = clampf(current_hp, 0.0, safe_max)
	if clamped_hp <= 0.0:
		return {
			"tube_index": 0,
			"tube_fill": 0.0,
			"total_fill": 0.0,
			"continuous_tubes": 0.0,
			"cur_color_idx": 0,
			"next_color_idx": -1,
		}
	var hp_per_tube: float = safe_max / float(safe_tubes)
	var continuous: float = clampf(clamped_hp / hp_per_tube, 0.0, float(safe_tubes))
	var tube_idx: int = clampi(int(ceil(continuous - 0.0001)), 1, safe_tubes)
	var fill_in_tube: float = clampf(continuous - float(tube_idx - 1), 0.0, 1.0)
	var cur_col: int = (tube_idx - 1) % 5
	var nxt_col: int = ((tube_idx - 2) % 5) if tube_idx > 1 else -1
	return {
		"tube_index": tube_idx,
		"tube_fill": fill_in_tube,
		"total_fill": clampf(clamped_hp / safe_max, 0.0, 1.0),
		"continuous_tubes": continuous,
		"cur_color_idx": cur_col,
		"next_color_idx": nxt_col,
	}


func update_boss_bar(
	active: bool,
	boss_name: String = "",
	current_hp: float = 0.0,
	max_hp: float = 1.0,
	enemy_data: EnemyData = null,
	boss_instance_id: int = 0,
	phase_locked: bool = false,
	boss_phase: int = 1
) -> void:
	BattleHudBossBar.update_boss_bar(
		self, active, boss_name, current_hp, max_hp, enemy_data,
		boss_instance_id, phase_locked, boss_phase
	)


func _tick_boss_bar_fx(delta: float) -> void:
	BattleHudBossBar.tick_fx(self, delta)


func _sync_boss_bar_shader(precomputed_state: Dictionary = {}) -> void:
	BattleHudBossBar.sync_shader(self, precomputed_state)


func _clear_boss_tube_shatter_fx() -> void:
	BattleHudBossBar.clear_shatter_fx(self)


func _spawn_boss_tube_shatter_fx(old_tube: int, new_tube: int) -> void:
	BattleHudBossBar.spawn_shatter_fx(self, old_tube, new_tube)


func update_trial_banner(status: Dictionary) -> void:
	if _trial_hud_box == null:
		return
	var active: bool = bool(status.get("active", false))
	_trial_hud_box.visible = active
	if not active:
		return
	var timer_active: bool = bool(status.get("timer_active", true))
	var t_left: float = maxf(0.0, float(status.get("time_left", 0.0)))
	var title_txt: String = str(status.get("title", "星忆试炼"))
	var obj_txt: String = str(status.get("objective", ""))
	var accent: Color = status.get("accent", Color(0.68, 0.94, 1.0, 1.0)) as Color
	if timer_active:
		_trial_title_label.text = "%s · %04.1fs" % [title_txt, t_left]
		_trial_title_label.modulate = (
			Color(1.0, 0.42, 0.48, 1.0) if t_left <= 6.0 else accent
		)
	else:
		_trial_title_label.text = title_txt
		_trial_title_label.modulate = accent
	_trial_obj_label.text = obj_txt


func show_alert(level_tag: StringName, text: String, duration: float = 3.2) -> void:
	_alert_label.text = text
	match level_tag:
		&"danger":
			_alert_label.modulate = Color(1.0, 0.36, 0.42, 1.0)
		&"gold":
			_alert_label.modulate = Color(1.0, 0.88, 0.45, 1.0)
		_:
			_alert_label.modulate = Color(0.549, 0.878, 0.922, 1.0)
	_alert_panel.visible = true
	_alert_timer = duration


func flash_hit_vignette(shield_only: bool) -> void:
	_vignette_color = Color(0.65, 0.88, 1.0, 1.0) if shield_only else Color(0.92, 0.14, 0.22, 1.0)
	_vignette_timer = 0.35
	_vignette.visible = true


func update_offscreen_pointers(targets: Array[Dictionary]) -> void:
	if _ptr_roots.is_empty() and _pointers_layer != null:
		_cache_pointer_nodes()
	var hud_size: Vector2 = size if (size.x >= 320.0 and size.y >= 240.0) else Vector2(1280.0, 720.0)
	var hud_center: Vector2 = hud_size * 0.5

	for i: int in range(_ptr_roots.size()):
		var ptr: Control = _ptr_roots[i]
		if i >= targets.size():
			if ptr.visible:
				ptr.visible = false
			continue
		var entry: Dictionary = targets[i]
		var ref_size: Vector2 = entry.get("viewport_size", Vector2(1280.0, 720.0)) as Vector2
		if ref_size.x < 320.0 or ref_size.y < 240.0:
			ref_size = Vector2(1280.0, 720.0)
		var scale_to_hud := Vector2(hud_size.x / ref_size.x, hud_size.y / ref_size.y)
		var ref_center: Vector2 = ref_size * 0.5
		var min_x: float = 48.0 / maxf(scale_to_hud.x, 0.01)
		var max_x: float = ref_size.x - min_x
		var min_y: float = 88.0 / maxf(scale_to_hud.y, 0.01)
		var max_y: float = ref_size.y - 92.0 / maxf(scale_to_hud.y, 0.01)
		var raw_origin: Vector2 = entry.get("origin_screen_pos", ref_center) as Vector2
		var origin := Vector2(
			clampf(raw_origin.x, min_x + 40.0, max_x - 40.0),
			clampf(raw_origin.y, min_y + 40.0, max_y - 40.0)
		)
		var screen_pos: Vector2 = entry.get("screen_pos", origin) as Vector2
		var dir: Vector2 = screen_pos - origin
		if dir.length_squared() < 1.0:
			if ptr.visible:
				ptr.visible = false
			continue
		var dir_norm: Vector2 = dir.normalized()
		var bound_x: float = max_x - origin.x if dir_norm.x >= 0.0 else origin.x - min_x
		var bound_y: float = max_y - origin.y if dir_norm.y >= 0.0 else origin.y - min_y
		var scale_x: float = bound_x / maxf(absf(dir_norm.x), 0.001)
		var scale_y: float = bound_y / maxf(absf(dir_norm.y), 0.001)
		var ref_edge: Vector2 = origin + dir_norm * minf(scale_x, scale_y)
		var edge_pos := Vector2(ref_edge.x * scale_to_hud.x, ref_edge.y * scale_to_hud.y)
		var top_bar_limit: float = 88.0
		if _boss_bar_box != null and _boss_bar_box.visible and absf(edge_pos.x - hud_center.x) < 436.0:
			top_bar_limit = 168.0
		if _alert_panel != null and _alert_panel.visible and absf(edge_pos.x - hud_center.x) < 184.0:
			top_bar_limit = maxf(top_bar_limit, 206.0)
		var dock_top_limit: float = (
			hud_size.y - 134.0 if absf(edge_pos.x - hud_center.x) < 236.0 else hud_size.y - 54.0
		)
		edge_pos.y = clampf(edge_pos.y, top_bar_limit, dock_top_limit)
		edge_pos.x = clampf(edge_pos.x, 46.0, hud_size.x - 46.0)

		var arrow_pivot: Control = _ptr_pivots[i]
		var arrow_tip: TextureRect = _ptr_tips[i]
		var ring_rim: TextureRect = _ptr_rims[i]
		var icon_rect: TextureRect = _ptr_icons[i]

		var kind: StringName = entry.get("kind", &"chest") as StringName
		var accent: Color = Color(0.549, 0.878, 0.922, 1.0)
		match kind:
			&"boss", &"miniboss":
				icon_rect.texture = PTR_ICON_BOSS
				accent = Color(1.0, 0.32, 0.40, 1.0)
			&"elite":
				icon_rect.texture = PTR_ICON_ELITE
				accent = Color(0.90, 0.44, 0.96, 1.0)
			&"beacon":
				icon_rect.texture = PTR_ICON_BEACON
				accent = Color(1.0, 0.90, 0.44, 1.0)
			&"altar":
				icon_rect.texture = PTR_ICON_ALTAR
				accent = Color(1.0, 0.72, 0.32, 1.0)
			&"mechanism_resealed":
				icon_rect.texture = PTR_ICON_MECH_RESEALED
				accent = Color(1.0, 0.44, 0.48, 1.0)
			&"rift":
				icon_rect.texture = PTR_ICON_RIFT
				accent = Color(0.62, 0.94, 1.0, 1.0)
			_:
				icon_rect.texture = PTR_ICON_CHEST
				accent = Color(1.0, 0.84, 0.45, 1.0)

		arrow_pivot.rotation = dir_norm.angle() + PI * 0.5
		arrow_tip.modulate = accent
		ring_rim.modulate = accent
		ptr.modulate = Color(1.0, 1.0, 1.0, 1.0)
		ptr.position = edge_pos - ptr.size * 0.5
		ptr.visible = true


func _refresh_energy_cells() -> void:
	if _energy_ring == null:
		return
	var ratio: float = clampf(_cached_energy / maxf(_cached_max_energy, 1.0), 0.0, 1.0)
	var mat: ShaderMaterial = _energy_ring.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("fill_ratio", ratio)


func _refresh_active_skill_pills() -> void:
	var has_leap_energy: bool = _cached_energy >= 1.0
	var leap_on_cd: bool = has_leap_energy and _star_leap_cd_remaining > 0.0
	var leap_ready: bool = has_leap_energy and not leap_on_cd
	var overload_ready: bool = _cached_energy >= _cached_max_energy

	if not leap_ready and _star_leap_unlock_active:
		if _star_leap_unlock_tween != null and _star_leap_unlock_tween.is_valid():
			_star_leap_unlock_tween.kill()
		_star_leap_unlock_active = false
		if _star_leap_btn != null:
			_star_leap_btn.scale = Vector2.ONE
		if _star_leap_unlock_fx != null:
			_star_leap_unlock_fx.visible = false
		if _star_leap_ready_fx != null:
			_star_leap_ready_fx.modulate = Color.WHITE

	if _star_leap_cd_mask != null:
		_star_leap_cd_mask.visible = leap_on_cd
		if leap_on_cd:
			var cd_mat: ShaderMaterial = _star_leap_cd_mask.material as ShaderMaterial
			if cd_mat != null:
				var rec: float = clampf(
					1.0 - (_star_leap_cd_remaining / maxf(_star_leap_cd_total, 0.01)), 0.0, 1.0
				)
				cd_mat.set_shader_parameter("recovered_ratio", rec)

	if not _star_leap_unlock_active:
		if _star_leap_frame != null:
			_star_leap_frame.modulate = Color.WHITE if has_leap_energy else Color(0.42, 0.46, 0.56, 0.85)
		if _star_leap_ready_fx != null:
			_star_leap_ready_fx.visible = leap_ready
		if _star_leap_icon != null:
			if has_leap_energy:
				_star_leap_icon.modulate = Color(1.06, 1.08, 1.10, 1.0) if leap_ready else Color.WHITE
			else:
				_star_leap_icon.scale = Vector2.ONE
				_star_leap_icon.modulate = Color(0.36, 0.40, 0.50, 0.65)
		if _star_leap_keycap != null:
			# Always 100% opaque (alpha = 1.0) so the circular button rim/CD mask never bleeds through the
			# keycap!
			_star_leap_keycap.modulate = Color.WHITE if leap_ready else Color(0.50, 0.54, 0.64, 1.0)

	var overload_active: bool = _overload_active_remaining > 0.0
	if _overload_duration_mask != null:
		_overload_duration_mask.visible = overload_active
		if overload_active:
			var dur_mat: ShaderMaterial = _overload_duration_mask.material as ShaderMaterial
			if dur_mat != null:
				var elapsed_ratio: float = clampf(
					1.0 - (_overload_active_remaining / maxf(_overload_active_total, 0.01)), 0.0, 1.0
				)
				dur_mat.set_shader_parameter("recovered_ratio", elapsed_ratio)

	if _overload_key_ready != null:
		_overload_key_ready.visible = overload_ready or overload_active
	if _overload_key_dim != null:
		_overload_key_dim.visible = not (overload_ready or overload_active)
	if _overload_burn_fx != null:
		_overload_burn_fx.visible = overload_ready
	if _overload_icon != null:
		var charge_ratio: float = clampf(_cached_energy / maxf(_cached_max_energy, 1.0), 0.0, 1.0)
		_overload_icon.texture = ICON_SUN_LIT
		_overload_icon.scale = Vector2.ONE
		if overload_ready or overload_active:
			_overload_icon.modulate = Color(1.20, 1.12, 0.96, 1.0)
		else:
			# Smoothly brighten and increase opacity from dormant 22% -> 100% full opacity as energy
			# accumulates!
			var lum_r: float = lerpf(0.56, 1.02, charge_ratio)
			var lum_g: float = lerpf(0.45, 0.96, charge_ratio)
			var lum_b: float = lerpf(0.36, 0.88, charge_ratio)
			var alpha_v: float = lerpf(0.22, 1.0, charge_ratio)
			_overload_icon.modulate = Color(lum_r, lum_g, lum_b, alpha_v)


func _show_hover(key: StringName, anchor: Control, prefer_below: bool = false) -> void:
	_hovered_key = key
	_hovered_anchor = anchor
	var payload: Dictionary = _build_tooltip_payload(key)
	var clearance_y: float = -1.0 if prefer_below else _bottom_dock.get_global_rect().position.y
	_tooltip.show_for_anchor(anchor, payload, prefer_below, clearance_y)


func _hide_hover(key: StringName) -> void:
	if _hovered_key == key:
		_hovered_key = &""
		_hovered_anchor = null
		_tooltip.hide_tooltip()


func _refresh_active_tooltip() -> void:
	if _hovered_key == &"" or _hovered_anchor == null:
		return
	var prefer_below: bool = (
		_hovered_key == &"kills"
		or _hovered_key == &"cores"
		or _hovered_key == &"marrows"
		or _hovered_key == &"boss_portrait"
	)
	var clearance_y: float = -1.0 if prefer_below else _bottom_dock.get_global_rect().position.y
	_tooltip.show_for_anchor(
		_hovered_anchor, _build_tooltip_payload(_hovered_key), prefer_below, clearance_y
	)


func _build_tooltip_payload(key: StringName) -> Dictionary:
	return BattleHudTooltips.build_payload(self, key)


func _build_portrait_tooltip() -> Dictionary:
	return BattleHudTooltips.build_portrait_tooltip(self)


func _build_marrow_tray_tooltip() -> Dictionary:
	return BattleHudTooltips.build_marrow_tray_tooltip(self)


func _build_innate_tooltip() -> Dictionary:
	return BattleHudTooltips.build_innate_tooltip(self)


func _build_star_leap_tooltip() -> Dictionary:
	return BattleHudTooltips.build_star_leap_tooltip(self)


func _build_overload_tooltip() -> Dictionary:
	return BattleHudTooltips.build_overload_tooltip(self)


func _build_xp_tooltip() -> Dictionary:
	return BattleHudTooltips.build_xp_tooltip(self)


func _build_energy_tooltip() -> Dictionary:
	return BattleHudTooltips.build_energy_tooltip(self)


func _build_weapon_slot_tooltip(slot_idx: int) -> Dictionary:
	return BattleHudTooltips.build_weapon_slot_tooltip(self, slot_idx)


func _on_marrow_tray_hover() -> void:
	if _marrow_tray != null and _marrow_tray.visible:
		_marrow_tray.modulate = Color(1.16, 1.13, 1.06, 1.0)
		_show_hover(&"marrows", _marrow_tray, true)


func _on_marrow_tray_unhover() -> void:
	if _marrow_tray != null:
		_marrow_tray.modulate = Color.WHITE
	_hide_hover(&"marrows")


func _set_slot_hover(idx: int, hovered: bool) -> void:
	var slot_nodes: Array[Node] = _slots_container.get_children()
	if idx < 0 or idx >= slot_nodes.size():
		return
	var slot_node: Control = slot_nodes[idx] as Control
	var glow: Control = slot_node.get_node_or_null("HoverGlow") as Control
	if glow != null:
		glow.visible = hovered
	var key: StringName = StringName("slot_%d" % idx)
	if hovered:
		_show_hover(key, slot_node, false)
	else:
		_hide_hover(key)


func _on_portrait_hover() -> void:
	_portrait_rect.modulate = Color(1.16, 1.13, 1.06, 1.0)
	_show_hover(&"portrait", _portrait_hit, false)


func _on_portrait_unhover() -> void:
	_portrait_rect.modulate = Color.WHITE
	_hide_hover(&"portrait")


func _on_xp_hover() -> void:
	_xp_hover_bg.visible = true
	_show_hover(&"xp", _level_plaque, false)


func _on_xp_unhover() -> void:
	_xp_hover_bg.visible = false
	_hide_hover(&"xp")


func _on_innate_hover() -> void:
	_innate_hover_glow.visible = true
	_show_hover(&"innate", _innate_slot, false)


func _on_innate_unhover() -> void:
	_innate_hover_glow.visible = false
	_hide_hover(&"innate")


func _on_star_leap_hover() -> void:
	_star_leap_hover_glow.visible = true
	_show_hover(&"star_leap", _star_leap_btn, false)


func _on_star_leap_unhover() -> void:
	_star_leap_hover_glow.visible = false
	_hide_hover(&"star_leap")


func _on_overload_hover() -> void:
	_show_hover(&"overload", _overload_hit, false)


func _on_overload_unhover() -> void:
	_hide_hover(&"overload")


func _on_kills_hover() -> void:
	_kills_item.modulate = Color(1.16, 1.13, 1.06, 1.0)
	_show_hover(&"kills", _kills_item, true)


func _on_kills_unhover() -> void:
	_kills_item.modulate = Color.WHITE
	_hide_hover(&"kills")


func _on_cores_hover() -> void:
	_cores_item.modulate = Color(1.16, 1.13, 1.06, 1.0)
	_show_hover(&"cores", _cores_item, true)


func _on_cores_unhover() -> void:
	_cores_item.modulate = Color.WHITE
	_hide_hover(&"cores")


func _on_slot_0_hover() -> void:
	_set_slot_hover(0, true)


func _on_slot_0_unhover() -> void:
	_set_slot_hover(0, false)


func _on_slot_1_hover() -> void:
	_set_slot_hover(1, true)


func _on_slot_1_unhover() -> void:
	_set_slot_hover(1, false)


func _on_slot_2_hover() -> void:
	_set_slot_hover(2, true)


func _on_slot_2_unhover() -> void:
	_set_slot_hover(2, false)


func _on_slot_3_hover() -> void:
	_set_slot_hover(3, true)


func _on_slot_3_unhover() -> void:
	_set_slot_hover(3, false)


func _on_boss_portrait_hover() -> void:
	if not _boss_bar_box.visible:
		return
	_boss_portrait.modulate = Color(1.15, 1.12, 1.06, 1.0)
	_show_hover(&"boss_portrait", _boss_portrait_hit, true)


func _on_boss_portrait_unhover() -> void:
	_boss_portrait.modulate = Color.WHITE
	_hide_hover(&"boss_portrait")


func _build_boss_portrait_tooltip() -> Dictionary:
	return BattleHudTooltips.build_boss_portrait_tooltip(self)


func get_star_leap_global_rect() -> Rect2:
	if _star_leap_btn != null and is_instance_valid(_star_leap_btn):
		return _star_leap_btn.get_global_rect()
	return Rect2()


func get_overload_global_rect() -> Rect2:
	if _energy_ring != null and is_instance_valid(_energy_ring):
		return _energy_ring.get_global_rect()
	return Rect2()


func get_xp_ring_global_rect() -> Rect2:
	if _xp_ring != null and is_instance_valid(_xp_ring):
		return _xp_ring.get_global_rect()
	return Rect2()
