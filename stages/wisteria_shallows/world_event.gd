class_name WorldEventNode
extends Node2D
## Reusable night-region interactive world event for Wisteria Shallows.
## - Old Star-Brazier (LAMP_POST): Zero ground magic circle, gradual 4-stage fire growth while
##   charging via player's overhead concentric ring + dotted compass-to-wick tether, full ignition
##   burst with EaseOutBack light island, and 6 wandering Star-Wisps that swoop into Yao's compass.
## - Star-Core Reliquary (SUNKEN_CHEST): Zero ground magic circle, inward starlight essence siphon
##   (shader + converging particles), minimal name-only label, and 3-stage open/burst/dissolve
## sequence.

signal event_completed(event_node: WorldEventNode, kind: int)
signal beacon_expired(event_node: WorldEventNode)
signal brazier_wisp_absorbed(
	event_node: WorldEventNode, core_amount: int, energy_amount: float, tint: Color, is_final: bool
)
signal reliquary_burst_peak(event_node: WorldEventNode)
signal reliquary_draft_ready(event_node: WorldEventNode)
signal rift_triggered(event_node: WorldEventNode, marrow_data: MarrowData)
signal swarm_tick(event_node: WorldEventNode)
signal lamp_extraction_completed(event_node: WorldEventNode)

enum Kind {
	LAMP_POST,
	SUNKEN_CHEST,
	STARFIRE_SWARM,
	PRIMAL_ALTAR,
	RECALL_BEACON,
	ECHO_RIFT,
	ACE_SHRINE,
}

const WICK_OFFSET: Vector2 = Vector2(0.0, -66.0)
const BEACON_ARRIVE_DURATION: float = 0.82
const BEACON_VANISH_DURATION: float = 0.82
const LAMP_SAFE_ISLAND_RADIUS: float = 260.0
const LAMP_EXTRACT_HOLD_SEC: float = 2.5

const MAT_PIXEL_DISSOLVE: ShaderMaterial = preload("res://assets/shaders/mat_pixel_dissolve.tres")
const MAT_RELIQUARY_SIPHON: ShaderMaterial = preload(
	"res://assets/shaders/mat_reliquary_siphon.tres"
)
const MAT_BEACON_SECTOR: ShaderMaterial = preload(
	"res://assets/shaders/mat_recall_beacon_sector.tres"
)
const MAT_BEACON_BEAM: ShaderMaterial = preload("res://assets/shaders/mat_recall_beacon_beam.tres")
const MAT_BEACON_PULL: ShaderMaterial = preload("res://assets/shaders/mat_recall_beacon_pull.tres")
const MAT_BEACON_HALO: ShaderMaterial = preload("res://assets/shaders/mat_recall_beacon_halo.tres")

const WISP_CONFIGS: Array[Dictionary] = [
	{
		"ang": -2.4, "amp": 30.0, "freq": 5.2, "ph": 0.3, "dur": 0.88,
		"col": Color(1.0, 0.925, 0.541, 1.0)
	},
	{
		"ang": -1.6, "amp": 36.0, "freq": 4.6, "ph": 1.4, "dur": 1.02,
		"col": Color(0.659, 0.941, 0.973, 1.0)
	},
	{
		"ang": -0.7, "amp": 32.0, "freq": 5.8, "ph": 2.6, "dur": 1.16,
		"col": Color(1.0, 0.878, 0.463, 1.0)
	},
	{
		"ang": 0.4, "amp": 34.0, "freq": 4.9, "ph": 3.7, "dur": 1.30, "col": Color(1.0, 0.957, 0.690, 1.0)
	},
	{
		"ang": 2.3, "amp": 28.0, "freq": 5.5, "ph": 4.5, "dur": 1.44,
		"col": Color(0.659, 0.941, 0.973, 1.0)
	},
	{
		"ang": 1.4, "amp": 38.0, "freq": 4.3, "ph": 5.4, "dur": 1.58, "col": Color(1.0, 0.894, 0.494, 1.0)
	},
]

var kind: int = Kind.LAMP_POST
var target_player: PlayerController = null
var interact_radius: float = 84.0
var required_hold_sec: float = 3.2
var progress_sec: float = 0.0
var completed: bool = false
var provides_light: bool = false
var light_radius: float = 260.0
var _light_strength: float = 0.96

var _drift_vel: Vector2 = Vector2.ZERO
var _swarm_tick_accum: float = 0.0
var _pulse_time: float = 0.0
var _was_charging_player: bool = false
var beacon_window_total_sec: float = TimelineBalance.BEACON_ACTIVE_WINDOW_SEC
var beacon_window_rem_sec: float = TimelineBalance.BEACON_ACTIVE_WINDOW_SEC
var is_player_casting: bool = false
var _beacon_arriving: bool = false
var _beacon_arrive_timer: float = 0.0
var _beacon_extracting: bool = false
var _beacon_extract_timer: float = 0.0
var _beacon_extract_vanish_fired: bool = false
var _beacon_closing: bool = false
var _beacon_close_timer: float = 0.0

# Brazier ignition & wandering spirit-wisps state
var _brazier_spark_phase: bool = false
var _brazier_spark_timer: float = 0.0
var _brazier_spark_origin: Vector2 = Vector2.ZERO
var _brazier_lit_burst_timer: float = -1.0
var _wisps_active: bool = false
var _wisps_elapsed: float = 0.0
var _wisp_claimed: Array[bool] = [false, false, false, false, false, false]
var brazier_wisp_step: int = 0
var _wisp_absorbed_count: int = 0
var allow_lamp_extraction: bool = true
var lamp_extract_progress_sec: float = 0.0
var _lamp_extract_triggered: bool = false
var _was_lamp_extracting_player: bool = false

# Reliquary 3-stage open/burst/dissolve state
var _reliquary_opening: bool = false
var _reliquary_open_timer: float = 0.0
var _reliquary_burst_emitted: bool = false
var _reliquary_draft_emitted: bool = false
var _siphon_scroll_phase: float = 0.0
var _siphon_spin_phase: float = 0.0
var _siphon_prox_smooth: float = 0.0
var rift_marrow: MarrowData = null

@onready var _ring_sprite: AnimatedSprite2D = $RingSprite
@onready var _beacon_disk_pivot: Node2D = $BeaconDiskPivot
@onready var _beacon_sector_sprite: Sprite2D = $BeaconDiskPivot/BeaconSectorSprite
@onready var _beacon_inward_rays: ColorRect = $BeaconDiskPivot/BeaconInwardRays
@onready var _beacon_inward_particles: CPUParticles2D = $BeaconInwardParticles
@onready var _beacon_beam_rect: ColorRect = $BeaconBeamRect
@onready var _beacon_vfx_anim: AnimatedSprite2D = $BeaconVfxAnim
@onready var _beacon_anchor_pivot: Node2D = $BeaconAnchorPivot
@onready var _beacon_anchor_glow: ColorRect = $BeaconAnchorPivot/BeaconAnchorGlow
@onready var _beacon_anchor_sprite: Sprite2D = $BeaconAnchorPivot/BeaconAnchorSprite
@onready var _beacon_anchor_vfx_anim: AnimatedSprite2D = $BeaconAnchorPivot/BeaconAnchorVfxAnim
@onready var _beacon_cd_pivot: Node2D = $BeaconCdPivot
@onready var _shadow_sprite: Sprite2D = $ShadowSprite
@onready var _brazier_collider: CollisionShape2D = $BrazierBody/CollisionShape2D
@onready var _siphon_aura: Sprite2D = $SiphonAura
@onready var _siphon_particles: CPUParticles2D = $SiphonParticles
@onready var _brazier_anim: AnimatedSprite2D = $BrazierAnim
@onready var _reliquary_anim: AnimatedSprite2D = $ReliquaryAnim
@onready var _rift_portal_sprite: Sprite2D = $RiftPortalSprite
@onready var _rift_marrow_pivot: Node2D = $RiftMarrowPivot
@onready var _rift_marrow_icon: Sprite2D = $RiftMarrowPivot/RiftMarrowIcon
@onready var _ember_particles: CPUParticles2D = $EmberParticles
@onready var _tether_dots_root: Node2D = $TetherDots
@onready var _tether_dots: Array[Sprite2D] = [
	$TetherDots/Dot0 as Sprite2D,
	$TetherDots/Dot1 as Sprite2D,
	$TetherDots/Dot2 as Sprite2D,
	$TetherDots/Dot3 as Sprite2D,
	$TetherDots/Dot4 as Sprite2D,
	$TetherDots/Dot5 as Sprite2D,
	$TetherDots/Dot6 as Sprite2D,
	$TetherDots/Dot7 as Sprite2D,
	$TetherDots/Dot8 as Sprite2D,
	$TetherDots/Dot9 as Sprite2D,
]
@onready var _ignite_spark: Sprite2D = $IgniteSpark
@onready var _wisps_root: Node2D = $SpiritWisps
@onready var _wisp_nodes: Array[Node2D] = [
	$SpiritWisps/Wisp0 as Node2D,
	$SpiritWisps/Wisp1 as Node2D,
	$SpiritWisps/Wisp2 as Node2D,
	$SpiritWisps/Wisp3 as Node2D,
	$SpiritWisps/Wisp4 as Node2D,
	$SpiritWisps/Wisp5 as Node2D,
]
@onready var _label: Label = $PromptLabel


func setup(
	event_kind: int, world_pos: Vector2, player: PlayerController, drift_dir: Vector2 = Vector2.ZERO
) -> void:
	kind = event_kind
	global_position = world_pos
	target_player = player
	completed = false
	progress_sec = 0.0
	_swarm_tick_accum = 0.0
	_drift_vel = drift_dir.normalized() * 34.0
	provides_light = false
	_light_strength = 0.96
	_was_charging_player = false
	_brazier_spark_phase = false
	_brazier_spark_timer = 0.0
	_brazier_lit_burst_timer = -1.0
	_wisps_active = false
	_wisps_elapsed = 0.0
	_wisp_claimed = [false, false, false, false, false, false]
	brazier_wisp_step = 0
	_wisp_absorbed_count = 0
	allow_lamp_extraction = true
	lamp_extract_progress_sec = 0.0
	_lamp_extract_triggered = false
	_was_lamp_extracting_player = false
	_reliquary_opening = false
	_reliquary_open_timer = 0.0
	_reliquary_burst_emitted = false
	_reliquary_draft_emitted = false
	_siphon_scroll_phase = 0.0
	_siphon_spin_phase = 0.0
	_siphon_prox_smooth = 0.0
	beacon_window_total_sec = TimelineBalance.BEACON_ACTIVE_WINDOW_SEC
	beacon_window_rem_sec = beacon_window_total_sec
	is_player_casting = false
	_beacon_arriving = false
	_beacon_arrive_timer = 0.0
	_beacon_extracting = false
	_beacon_extract_timer = 0.0
	_beacon_extract_vanish_fired = false
	_beacon_closing = false
	_beacon_close_timer = 0.0

	_ring_sprite.visible = false
	_beacon_disk_pivot.visible = false
	_beacon_disk_pivot.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_beacon_inward_particles.emitting = false
	_beacon_beam_rect.visible = false
	_beacon_vfx_anim.visible = false
	_beacon_vfx_anim.stop()
	_beacon_anchor_pivot.visible = false
	_beacon_anchor_pivot.scale = Vector2.ONE
	_beacon_anchor_vfx_anim.visible = false
	_beacon_anchor_vfx_anim.stop()
	_beacon_cd_pivot.visible = false
	_siphon_aura.visible = false
	_siphon_aura.material = null
	_siphon_particles.emitting = false
	_brazier_anim.visible = false
	_brazier_anim.self_modulate = Color.WHITE
	if _brazier_collider != null:
		_brazier_collider.set_deferred(&"disabled", true)
	_reliquary_anim.visible = false
	_reliquary_anim.material = null
	_rift_portal_sprite.visible = false
	_rift_portal_sprite.material = null
	_beacon_sector_sprite.material = null
	_beacon_inward_rays.material = null
	_beacon_beam_rect.material = null
	_beacon_anchor_glow.material = null
	_beacon_anchor_sprite.material = null
	_rift_marrow_pivot.visible = false
	_ember_particles.position = Vector2(0.0, -68.0)
	_ember_particles.emitting = false
	_tether_dots_root.visible = false
	_ignite_spark.visible = false
	_wisps_root.visible = false
	for wn: Node2D in _wisp_nodes:
		wn.visible = false
	_label.visible = true

	match kind:
		Kind.LAMP_POST:
			interact_radius = 92.0
			required_hold_sec = 3.0
			provides_light = true
			light_radius = 44.0
			_light_strength = 0.24
			_brazier_anim.visible = true
			if _brazier_collider != null:
				_brazier_collider.set_deferred(&"disabled", false)
			_brazier_anim.play(&"unlit")
			_brazier_anim.self_modulate = Color.WHITE
			_shadow_sprite.visible = true
			_shadow_sprite.scale = Vector2(2.15, 1.65)
			_ember_particles.color = Color(0.549, 0.878, 0.922, 0.72)
			_ember_particles.emitting = true
			_label.position = Vector2(-96.0, -114.0)
			_label.modulate = Color(0.549, 0.878, 0.922, 1.0)
			_label.text = "旧港星火台"
		Kind.SUNKEN_CHEST:
			interact_radius = 64.0
			required_hold_sec = 0.0
			provides_light = true
			light_radius = 148.0
			_light_strength = 0.88
			_reliquary_anim.material = MAT_PIXEL_DISSOLVE
			_reliquary_anim.visible = true
			_reliquary_anim.play(&"idle")
			_reliquary_anim.position = Vector2(0.0, -26.0)
			_reliquary_anim.set_instance_shader_parameter(&"dissolve_progress", 0.0)
			_reliquary_anim.set_instance_shader_parameter(&"flash_amount", 0.0)
			_reliquary_anim.set_instance_shader_parameter(&"emerge_hide", 0.0)
			_siphon_aura.material = MAT_RELIQUARY_SIPHON
			_siphon_aura.visible = true
			_siphon_aura.scale = Vector2.ONE
			_siphon_aura.set_instance_shader_parameter(&"scroll_phase", 0.0)
			_siphon_aura.set_instance_shader_parameter(&"spin_phase", 0.0)
			_siphon_aura.set_instance_shader_parameter(&"siphon_boost", 0.0)
			_siphon_particles.emitting = true
			_shadow_sprite.visible = true
			_shadow_sprite.scale = Vector2(0.82, 0.78)
			_label.position = Vector2(-96.0, -72.0)
			_label.modulate = Color(1.0, 0.941, 0.659, 1.0)
			_label.text = "星核锁匣"
		Kind.STARFIRE_SWARM:
			interact_radius = 96.0
			required_hold_sec = 0.0
			provides_light = true
			light_radius = 220.0
			_shadow_sprite.visible = false
			_ring_sprite.visible = true
			_ring_sprite.play(&"gold")
			_ring_sprite.modulate = Color(1.0, 0.94, 0.72, 0.76)
			_ring_sprite.scale = Vector2(1.42, 1.42)
			_label.position = Vector2(-96.0, -68.0)
			_label.modulate = Color(1.0, 0.941, 0.659, 1.0)
			_label.text = "星萤洄游群"
		Kind.PRIMAL_ALTAR:
			interact_radius = 96.0
			required_hold_sec = 4.0
			provides_light = true
			light_radius = 250.0
			_shadow_sprite.visible = false
			_ring_sprite.visible = true
			_ring_sprite.play(&"gold")
			_ring_sprite.modulate = Color(1.0, 0.84, 0.52, 0.88)
			_ring_sprite.scale = Vector2(1.45, 1.45)
			_siphon_aura.material = MAT_RELIQUARY_SIPHON
			_siphon_aura.visible = true
			_siphon_aura.position = Vector2(0.0, -18.0)
			_siphon_aura.scale = Vector2(1.15, 1.15)
			_ember_particles.color = Color(1.0, 0.86, 0.44, 0.90)
			_ember_particles.emitting = true
			_label.position = Vector2(-96.0, -84.0)
			_label.modulate = Color(1.0, 0.90, 0.52, 1.0)
			_label.text = "原初祭坛"
		Kind.RECALL_BEACON:
			interact_radius = 96.0
			required_hold_sec = TimelineBalance.BEACON_HOLD_CAST_SEC
			beacon_window_total_sec = TimelineBalance.BEACON_ACTIVE_WINDOW_SEC
			beacon_window_rem_sec = beacon_window_total_sec
			provides_light = true
			light_radius = 300.0
			_beacon_arriving = true
			_beacon_arrive_timer = 0.0
			_shadow_sprite.visible = false
			_ring_sprite.visible = false
			_beacon_sector_sprite.material = MAT_BEACON_SECTOR
			_beacon_inward_rays.material = MAT_BEACON_PULL
			_beacon_beam_rect.material = MAT_BEACON_BEAM
			_beacon_anchor_glow.material = MAT_BEACON_HALO
			_beacon_anchor_sprite.material = MAT_PIXEL_DISSOLVE
			_beacon_disk_pivot.visible = true
			_beacon_disk_pivot.modulate.a = 0.0
			_beacon_sector_sprite.set_instance_shader_parameter(&"window_ratio", 1.0)
			_beacon_sector_sprite.set_instance_shader_parameter(&"cast_ratio", 0.0)
			_beacon_sector_sprite.set_instance_shader_parameter(&"is_paused_casting", 0.0)
			_beacon_inward_rays.set_instance_shader_parameter(&"pull_phase", 0.0)
			_beacon_inward_rays.set_instance_shader_parameter(&"cast_ratio", 0.0)
			_beacon_inward_rays.set_instance_shader_parameter(&"urgent_mix", 0.0)
			_beacon_inward_rays.set_instance_shader_parameter(&"fade_alpha", 0.0)
			_beacon_inward_particles.color = Color(0.58, 0.95, 1.0, 0.92)
			_beacon_inward_particles.emitting = false
			_beacon_beam_rect.visible = true
			_beacon_beam_rect.set_instance_shader_parameter(&"cast_ratio", 0.0)
			_beacon_beam_rect.set_instance_shader_parameter(&"urgent_mix", 0.0)
			_beacon_beam_rect.set_instance_shader_parameter(&"fade_alpha", 0.0)
			_beacon_anchor_pivot.visible = true
			_beacon_anchor_pivot.position = Vector2(0.0, -152.0)
			_beacon_anchor_glow.set_instance_shader_parameter(&"cast_ratio", 0.0)
			_beacon_anchor_glow.set_instance_shader_parameter(&"urgent_mix", 0.0)
			_beacon_anchor_glow.set_instance_shader_parameter(&"fade_alpha", 0.0)
			_beacon_anchor_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
			_beacon_anchor_sprite.set_instance_shader_parameter(&"flash_amount", 0.85)
			_beacon_anchor_sprite.set_instance_shader_parameter(&"emerge_hide", 1.0)
			_beacon_cd_pivot.visible = false
			_beacon_vfx_anim.visible = true
			_beacon_vfx_anim.position = Vector2(0.0, -18.0)
			_beacon_vfx_anim.frame = 0
			_beacon_vfx_anim.play(&"arrive")
			_ember_particles.position = Vector2(0.0, -10.0)
			_ember_particles.color = Color(0.66, 0.94, 0.98, 0.88)
			_ember_particles.emitting = true
			_label.position = Vector2(-96.0, -152.0)
			_label.modulate = Color(0.66, 0.94, 0.98, 0.0)
			_label.text = "归港信标"
		Kind.ECHO_RIFT:
			interact_radius = 78.0
			required_hold_sec = TimelineBalance.ECHO_RIFT_HOLD_SEC
			provides_light = true
			light_radius = 210.0
			_light_strength = 0.92
			_shadow_sprite.visible = true
			_shadow_sprite.scale = Vector2(1.55, 1.32)
			_ring_sprite.visible = true
			_ring_sprite.play(&"cyan")
			_ring_sprite.modulate = Color(0.68, 0.94, 1.0, 0.78)
			_ring_sprite.scale = Vector2(1.36, 1.36)
			_rift_portal_sprite.material = MAT_PIXEL_DISSOLVE
			_rift_portal_sprite.visible = true
			_rift_portal_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)
			_rift_portal_sprite.set_instance_shader_parameter(&"flash_amount", 0.0)
			_rift_portal_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
			_siphon_aura.material = MAT_RELIQUARY_SIPHON
			_siphon_aura.visible = true
			_siphon_aura.position = Vector2(0.0, -30.0)
			_siphon_aura.scale = Vector2(1.12, 1.12)
			_ember_particles.position = Vector2(0.0, -36.0)
			_ember_particles.color = Color(0.66, 0.96, 1.0, 0.88)
			_ember_particles.emitting = true
			_label.position = Vector2(-96.0, -110.0)
			_label.modulate = Color(0.68, 0.94, 1.0, 1.0)
			set_rift_marrow(rift_marrow)
		Kind.ACE_SHRINE:
			interact_radius = 84.0
			required_hold_sec = DraftEconomyBalance.ACE_SHRINE_HOLD_SEC
			provides_light = true
			light_radius = 230.0
			_light_strength = 0.94
			_shadow_sprite.visible = false
			_ring_sprite.visible = true
			_ring_sprite.play(&"gold")
			_ring_sprite.modulate = Color(1.0, 0.90, 0.46, 0.90)
			_ring_sprite.scale = Vector2(1.38, 1.38)
			_siphon_aura.material = MAT_RELIQUARY_SIPHON
			_siphon_aura.visible = true
			_siphon_aura.position = Vector2(0.0, -24.0)
			_siphon_aura.scale = Vector2(1.10, 1.10)
			_ember_particles.position = Vector2(0.0, -32.0)
			_ember_particles.color = Color(1.0, 0.90, 0.46, 0.90)
			_ember_particles.emitting = true
			_label.position = Vector2(-96.0, -92.0)
			_label.modulate = Color(1.0, 0.92, 0.52, 1.0)
			_label.text = "亲授秘印坛"


func set_rift_marrow(marrow: MarrowData) -> void:
	rift_marrow = marrow
	if kind != Kind.ECHO_RIFT:
		return
	if rift_marrow != null:
		if _rift_marrow_icon != null and rift_marrow.icon != null:
			_rift_marrow_icon.texture = rift_marrow.icon
		if _rift_marrow_pivot != null:
			_rift_marrow_pivot.visible = true
		_label.text = "星忆裂隙·%s" % rift_marrow.display_name
		_label.modulate = rift_marrow.accent_color
	else:
		if _rift_marrow_pivot != null:
			_rift_marrow_pivot.visible = false
		_label.text = "星忆裂隙阵"


func get_display_pointer_label() -> String:
	match kind:
		Kind.RECALL_BEACON:
			return "▲ 零号归港信标"
		Kind.PRIMAL_ALTAR:
			return "◆ 原初祭坛"
		Kind.ECHO_RIFT:
			if rift_marrow != null:
				return "❖ 星忆裂隙·%s" % rift_marrow.display_name
			return "❖ 星忆裂隙阵"
		Kind.SUNKEN_CHEST:
			return "★ 星核锁匣"
		Kind.ACE_SHRINE:
			return "★ 亲授秘印坛"
		_:
			return "★ 旧港星火台"


func get_light_entry() -> Dictionary:
	if not provides_light or light_radius <= 1.0 or _light_strength <= 0.01:
		return {}
	var offset_y: float = -62.0 if kind == Kind.LAMP_POST else -24.0
	return {
		"position": global_position + Vector2(0.0, offset_y),
		"radius": light_radius,
		"strength": _light_strength,
	}


func mark_consumed() -> void:
	completed = true
	is_player_casting = false
	_label.visible = false
	_ring_sprite.visible = false
	_beacon_disk_pivot.visible = false
	_beacon_inward_particles.emitting = false
	_beacon_beam_rect.visible = false
	_beacon_vfx_anim.visible = false
	_beacon_vfx_anim.stop()
	_beacon_anchor_pivot.visible = false
	_beacon_anchor_vfx_anim.visible = false
	_beacon_anchor_vfx_anim.stop()
	_beacon_cd_pivot.visible = false
	_tether_dots_root.visible = false
	if _was_charging_player and target_player != null and is_instance_valid(target_player):
		target_player.set_world_charge_ring(false, 0.0, 0.0)
		_was_charging_player = false
	if kind == Kind.SUNKEN_CHEST:
		_siphon_aura.visible = false
		_siphon_aura.material = null
		_siphon_particles.emitting = false
		_reliquary_anim.visible = false
		_reliquary_anim.material = null
		_shadow_sprite.visible = false
		provides_light = false
	elif kind == Kind.ECHO_RIFT:
		_siphon_aura.visible = false
		_siphon_aura.material = null
		_ember_particles.emitting = false
		_rift_portal_sprite.visible = false
		_rift_portal_sprite.material = null
		_rift_marrow_pivot.visible = false
		_shadow_sprite.visible = false
		provides_light = false
	elif kind == Kind.PRIMAL_ALTAR or kind == Kind.ACE_SHRINE:
		_siphon_aura.visible = false
		_siphon_aura.material = null
		_ember_particles.emitting = false
		provides_light = false


func _physics_process(delta: float) -> void:
	_pulse_time += delta

	if kind == Kind.LAMP_POST:
		_tick_brazier_post_effects(delta)
	elif kind == Kind.SUNKEN_CHEST:
		_tick_reliquary_visuals(delta)
		if _reliquary_opening:
			_tick_reliquary_opening_sequence(delta)
			return
	elif kind == Kind.RECALL_BEACON and _beacon_extracting:
		_beacon_extract_timer += delta
		var ep: float = clampf(_beacon_extract_timer / 1.38, 0.0, 1.0)
		var lift: float = round(14.0 + minf(1.0, _beacon_extract_timer / 0.85) * 18.0)
		_beacon_anchor_pivot.position = Vector2(0.0, -104.0 - lift)
		_beacon_sector_sprite.set_instance_shader_parameter(&"cast_ratio", 1.0)
		_beacon_beam_rect.set_instance_shader_parameter(&"cast_ratio", 1.0)
		_beacon_anchor_glow.set_instance_shader_parameter(&"cast_ratio", 1.0)
		if _beacon_extract_timer < 0.85:
			_beacon_anchor_sprite.set_instance_shader_parameter(
				&"flash_amount", 0.72 + 0.28 * sin(_pulse_time * 32.0)
			)
			_update_beacon_tether_dots(true, 1.0)
		else:
			if not _beacon_extract_vanish_fired:
				_beacon_extract_vanish_fired = true
				_tether_dots_root.visible = false
				_beacon_inward_particles.emitting = false
				_ember_particles.emitting = false
				_beacon_vfx_anim.visible = true
				_beacon_vfx_anim.position = Vector2(0.0, -8.0)
				_beacon_vfx_anim.frame = 0
				_beacon_vfx_anim.play(&"vanish")
				_beacon_anchor_vfx_anim.visible = true
				_beacon_anchor_vfx_anim.frame = 0
				_beacon_anchor_vfx_anim.play(&"vanish")
			var fade_p: float = clampf((_beacon_extract_timer - 0.85) / 0.48, 0.0, 1.0)
			var body_fade: float = 1.0 - fade_p
			_beacon_disk_pivot.modulate.a = body_fade
			_beacon_inward_rays.set_instance_shader_parameter(&"fade_alpha", body_fade)
			_beacon_beam_rect.set_instance_shader_parameter(&"fade_alpha", body_fade)
			_beacon_anchor_sprite.set_instance_shader_parameter(&"dissolve_progress", fade_p)
			_beacon_anchor_glow.set_instance_shader_parameter(&"fade_alpha", body_fade)
			_light_strength = body_fade * 0.96
		if ep >= 1.0:
			provides_light = false
			queue_free()
		return
	elif kind == Kind.RECALL_BEACON and _beacon_closing:
		_beacon_close_timer += delta
		var cp: float = clampf(_beacon_close_timer / BEACON_VANISH_DURATION, 0.0, 1.0)
		var body_fade: float = clampf(1.0 - cp / 0.56, 0.0, 1.0)
		_beacon_disk_pivot.modulate.a = body_fade
		_beacon_inward_rays.set_instance_shader_parameter(&"fade_alpha", body_fade)
		_beacon_beam_rect.set_instance_shader_parameter(&"fade_alpha", body_fade)
		_beacon_anchor_sprite.set_instance_shader_parameter(
			&"dissolve_progress", clampf(cp / 0.54, 0.0, 1.0)
		)
		_beacon_anchor_glow.set_instance_shader_parameter(&"fade_alpha", body_fade)
		_light_strength = body_fade * 0.90
		if cp >= 1.0:
			provides_light = false
			queue_free()
		return

	if kind == Kind.STARFIRE_SWARM and not completed:
		global_position += _drift_vel * delta
		if _pulse_time >= 22.0:
			completed = true
			queue_free()
			return

	if completed or target_player == null or not is_instance_valid(target_player):
		return

	var diff: Vector2 = target_player.global_position - global_position
	var ellip_sy: float = 0.62 if kind == Kind.RECALL_BEACON else 0.68
	var ellip_dist: float = Vector2(diff.x, diff.y / ellip_sy).length()
	var inside: bool = ellip_dist <= interact_radius

	match kind:
		Kind.LAMP_POST:
			_tick_brazier_charging(delta, inside)
		Kind.PRIMAL_ALTAR:
			if inside:
				progress_sec += delta
				var ratio: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
				target_player.set_world_charge_ring(true, ratio, 0.0)
				_was_charging_player = true
				if progress_sec >= required_hold_sec:
					completed = true
					_label.visible = false
					_ring_sprite.visible = false
					_siphon_aura.visible = false
					_siphon_aura.material = null
					_ember_particles.emitting = false
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false
					event_completed.emit(self, kind)
			else:
				progress_sec = maxf(0.0, progress_sec - delta * 0.5)
				if _was_charging_player:
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false
		Kind.RECALL_BEACON:
			_tick_recall_beacon(delta, inside)
		Kind.SUNKEN_CHEST:
			if inside and not _reliquary_opening:
				_begin_reliquary_opening()
		Kind.STARFIRE_SWARM:
			if inside:
				_swarm_tick_accum += delta
				if _swarm_tick_accum >= 0.4:
					_swarm_tick_accum = 0.0
					swarm_tick.emit(self)
		Kind.ECHO_RIFT:
			var bob_r: float = round(sin(_pulse_time * 3.8) * 3.0)
			_rift_marrow_pivot.position = Vector2(0.0, -76.0 + bob_r)
			_siphon_scroll_phase = fposmod(_siphon_scroll_phase + delta * 0.72, 1000.0)
			_siphon_spin_phase = fposmod(_siphon_spin_phase + delta * 0.58, TAU * 100.0)
			_siphon_aura.set_instance_shader_parameter(&"scroll_phase", _siphon_scroll_phase)
			_siphon_aura.set_instance_shader_parameter(&"spin_phase", _siphon_spin_phase)
			if inside:
				progress_sec = minf(required_hold_sec, progress_sec + delta)
				var ratio_r: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
				var imp_r: float = clampf((ratio_r - 0.88) / 0.12, 0.0, 1.0)
				target_player.set_world_charge_ring(true, ratio_r, imp_r)
				_was_charging_player = true
				_rift_portal_sprite.set_instance_shader_parameter(&"flash_amount", ratio_r * 0.55)
				if progress_sec >= required_hold_sec:
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false
					mark_consumed()
					rift_triggered.emit(self, rift_marrow)
					event_completed.emit(self, kind)
					queue_free()
			else:
				progress_sec = maxf(0.0, progress_sec - delta * 0.65)
				_rift_portal_sprite.set_instance_shader_parameter(&"flash_amount", 0.0)
				if _was_charging_player:
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false
		Kind.ACE_SHRINE:
			_siphon_scroll_phase = fposmod(_siphon_scroll_phase + delta * 0.78, 1000.0)
			_siphon_spin_phase = fposmod(_siphon_spin_phase + delta * 0.64, TAU * 100.0)
			_siphon_aura.set_instance_shader_parameter(&"scroll_phase", _siphon_scroll_phase)
			_siphon_aura.set_instance_shader_parameter(&"spin_phase", _siphon_spin_phase)
			if inside:
				progress_sec = minf(required_hold_sec, progress_sec + delta)
				var ratio_a: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
				var imp_a: float = clampf((ratio_a - 0.88) / 0.12, 0.0, 1.0)
				target_player.set_world_charge_ring(true, ratio_a, imp_a)
				_was_charging_player = true
				if progress_sec >= required_hold_sec:
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false
					mark_consumed()
					event_completed.emit(self, kind)
					queue_free()
			else:
				progress_sec = maxf(0.0, progress_sec - delta * 0.60)
				if _was_charging_player:
					target_player.set_world_charge_ring(false, 0.0, 0.0)
					_was_charging_player = false


func _tick_brazier_charging(delta: float, inside: bool) -> void:
	if _brazier_spark_phase:
		_brazier_spark_timer += delta
		var p_spark: float = clampf(_brazier_spark_timer / 0.16, 0.0, 1.0)
		var p0: Vector2 = _brazier_spark_origin
		var p2: Vector2 = global_position + WICK_OFFSET
		var p1: Vector2 = (p0 + p2) * 0.5 + Vector2(0.0, -18.0)
		var q: Vector2 = _quad_bezier(p0, p1, p2, p_spark)
		_ignite_spark.global_position = q
		_ignite_spark.visible = true
		var spark_boost: float = p_spark * 0.65
		_brazier_anim.self_modulate = Color(
			1.0 + spark_boost * 0.72, 1.0 + spark_boost * 0.66, 1.0 + spark_boost * 0.44, 1.0
		)
		if target_player != null and is_instance_valid(target_player):
			target_player.set_world_charge_ring(false, 1.0, 1.0)
		if p_spark >= 1.0:
			_brazier_spark_phase = false
			_ignite_spark.visible = false
			_complete_brazier_ignition()
		return

	if inside:
		progress_sec = minf(required_hold_sec, progress_sec + delta)
		var ratio: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
		var implode_p: float = clampf((ratio - 0.90) / 0.10, 0.0, 1.0)
		target_player.set_world_charge_ring(true, ratio, implode_p)
		_was_charging_player = true
		_update_brazier_gradual_fire(ratio)
		_update_tether_dots(true)
		if progress_sec >= required_hold_sec:
			_brazier_spark_phase = true
			_brazier_spark_timer = 0.0
			_brazier_spark_origin = target_player.get_world_charge_ring_global()
			_tether_dots_root.visible = false
	else:
		progress_sec = maxf(0.0, progress_sec - delta * 0.45)
		var ratio: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
		_update_brazier_gradual_fire(ratio)
		_update_tether_dots(false)
		if _was_charging_player:
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_was_charging_player = false


func _update_brazier_gradual_fire(ratio: float) -> void:
	# Gradual 4-stage fire growth as charging progresses (0% -> 100%)
	var target_anim: StringName = &"unlit"
	if ratio >= 0.72:
		target_anim = &"stage_3"
	elif ratio >= 0.42:
		target_anim = &"stage_2"
	elif ratio >= 0.14:
		target_anim = &"stage_1"
	if _brazier_anim.animation != target_anim:
		_brazier_anim.play(target_anim)

	light_radius = lerpf(44.0, 148.0, ratio)
	_light_strength = lerpf(0.24, 0.86, ratio)
	_ember_particles.color = Color(0.549, 0.878, 0.922, 0.75).lerp(
		Color(1.0, 0.88, 0.44, 0.92), clampf(ratio * 1.4, 0.0, 1.0)
	)
	if ratio > 0.05:
		_label.modulate = Color(1.0, 0.941, 0.659, 1.0)
	else:
		_label.modulate = Color(0.549, 0.878, 0.922, 1.0)


func _update_tether_dots(active: bool) -> void:
	_tether_dots_root.visible = active
	if not active or target_player == null or not is_instance_valid(target_player):
		return
	var p0: Vector2 = target_player.get_weapon_anchor_global()
	var p2: Vector2 = global_position + WICK_OFFSET
	var p1: Vector2 = (p0 + p2) * 0.5 + Vector2(0.0, -18.0)
	var count: int = _tether_dots.size()
	for i: int in range(count):
		var u: float = fposmod(_pulse_time * 1.45 + float(i) / float(count), 1.0)
		var dot: Sprite2D = _tether_dots[i]
		dot.global_position = _quad_bezier(p0, p1, p2, u)
		var env: float = sin(u * PI)
		dot.modulate.a = env * 0.95
		var s: float = 0.42 + 0.30 * env
		dot.scale = Vector2(s, s)


func _complete_brazier_ignition() -> void:
	completed = true
	_was_charging_player = false
	_label.visible = false
	_tether_dots_root.visible = false
	_brazier_lit_burst_timer = 0.0
	_brazier_anim.play(&"ignite_burst")
	_brazier_anim.self_modulate = Color(1.50, 1.45, 1.30, 1.0)
	_ember_particles.color = Color(1.0, 0.86, 0.44, 0.90)
	_ember_particles.emitting = true
	# Launch 6 organic wandering Spirit-Wisps that auto-home into Yao's hand compass!
	_wisps_active = true
	_wisps_elapsed = 0.0
	brazier_wisp_step = 0
	_wisp_absorbed_count = 0
	lamp_extract_progress_sec = 0.0
	_lamp_extract_triggered = false
	_was_lamp_extracting_player = false
	_wisps_root.visible = true
	for i: int in range(_wisp_nodes.size()):
		_wisp_claimed[i] = false
		_wisp_nodes[i].visible = true
		_wisp_nodes[i].global_position = global_position + WICK_OFFSET
	event_completed.emit(self, kind)


func _tick_brazier_post_effects(delta: float) -> void:
	if _brazier_lit_burst_timer >= 0.0:
		_brazier_lit_burst_timer += delta
		var bp: float = clampf(_brazier_lit_burst_timer / 0.62, 0.0, 1.0)
		# EaseOutBack light island expansion!
		var u: float = bp - 1.0
		var ease_back: float = 1.0 + 2.70158 * (u * u * u) + 1.70158 * (u * u)
		light_radius = 120.0 + 148.0 * minf(1.12, ease_back)
		_light_strength = 0.98
		var burst_f: float = maxf(0.0, 1.0 - bp * 3.5) * 0.65
		_brazier_anim.self_modulate = Color(
			1.0 + burst_f * 0.72, 1.0 + burst_f * 0.66, 1.0 + burst_f * 0.44, 1.0
		)
		if bp >= 1.0:
			_brazier_lit_burst_timer = -1.0
			_brazier_anim.play(&"lit_loop")
			_brazier_anim.self_modulate = Color.WHITE
	elif completed:
		light_radius = 264.0 + 8.0 * sin(_pulse_time * 4.2)
		_light_strength = 0.96

	if _wisps_active:
		_tick_spirit_wisps(delta)
	if completed and not _lamp_extract_triggered:
		_tick_lamp_voluntary_extraction(delta)


func is_safe_island_active() -> bool:
	return kind == Kind.LAMP_POST and completed and provides_light


func get_safe_island_radius() -> float:
	return LAMP_SAFE_ISLAND_RADIUS


func _tick_lamp_voluntary_extraction(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player):
		return
	var diff: Vector2 = target_player.global_position - global_position
	var ellip_dist: float = Vector2(diff.x, diff.y / 0.68).length()
	var inside: bool = ellip_dist <= interact_radius
	if not inside:
		_label.visible = false
		lamp_extract_progress_sec = maxf(0.0, lamp_extract_progress_sec - delta * 1.5)
		if _was_lamp_extracting_player:
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_update_tether_dots(false)
			_was_lamp_extracting_player = false
		return

	_label.visible = true
	if not allow_lamp_extraction:
		_label.text = "暗潮吞没归途 · 寻零号信标"
		_label.modulate = Color(0.95, 0.48, 0.45, 0.92)
		lamp_extract_progress_sec = 0.0
		if _was_lamp_extracting_player:
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_update_tether_dots(false)
			_was_lamp_extracting_player = false
		return

	_label.text = "[长按 E] 借星火安全归港"
	_label.modulate = Color(1.0, 0.92, 0.58, 1.0)
	if Input.is_action_pressed("interact"):
		lamp_extract_progress_sec = minf(LAMP_EXTRACT_HOLD_SEC, lamp_extract_progress_sec + delta)
		var ratio: float = clampf(lamp_extract_progress_sec / LAMP_EXTRACT_HOLD_SEC, 0.0, 1.0)
		var imp: float = clampf((ratio - 0.88) / 0.12, 0.0, 1.0)
		target_player.set_world_charge_ring(true, ratio, imp)
		_update_tether_dots(true)
		_was_lamp_extracting_player = true
		if lamp_extract_progress_sec >= LAMP_EXTRACT_HOLD_SEC:
			_lamp_extract_triggered = true
			_label.visible = false
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_update_tether_dots(false)
			_was_lamp_extracting_player = false
			lamp_extraction_completed.emit(self)
	else:
		lamp_extract_progress_sec = maxf(0.0, lamp_extract_progress_sec - delta * 1.2)
		if _was_lamp_extracting_player:
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_update_tether_dots(false)
			_was_lamp_extracting_player = false


func _tick_spirit_wisps(delta: float) -> void:
	_wisps_elapsed += delta
	var target_pos: Vector2 = target_player.get_weapon_anchor_global() if (
		target_player != null
		and is_instance_valid(target_player)
	) else global_position
	var any_remaining: bool = false
	for i: int in range(mini(_wisp_nodes.size(), WISP_CONFIGS.size())):
		if _wisp_claimed[i]:
			continue
		var cfg: Dictionary = WISP_CONFIGS[i]
		var dur: float = float(cfg["dur"])
		if _wisps_elapsed >= dur:
			_wisp_claimed[i] = true
			_wisp_nodes[i].visible = false
			var w_col: Color = cfg["col"] as Color
			if target_player != null and is_instance_valid(target_player):
				target_player.play_empower_absorb_feedback(w_col)
			# 6 wisps total -> +6 Star Cores (1 each, matching DraftEconomyBalance.BRAZIER_CORE_TOTAL) & +1.0
			# Energy bar!
			var core_amt: int = maxi(1, int(round(float(DraftEconomyBalance.BRAZIER_CORE_TOTAL) / 6.0)))
			var is_last: bool = (i == mini(_wisp_nodes.size(), WISP_CONFIGS.size()) - 1)
			brazier_wisp_step = _wisp_absorbed_count
			_wisp_absorbed_count += 1
			brazier_wisp_absorbed.emit(self, core_amt, 1.0 / 6.0, w_col, is_last)
			continue

		any_remaining = true
		var head_pos: Vector2 = _eval_wisp_global(cfg, _wisps_elapsed, target_pos)
		var wn: Node2D = _wisp_nodes[i]
		wn.global_position = head_pos
		var t1: Sprite2D = wn.get_node("Trail1") as Sprite2D
		var t2: Sprite2D = wn.get_node("Trail2") as Sprite2D
		var t3: Sprite2D = wn.get_node("Trail3") as Sprite2D
		t1.global_position = _eval_wisp_global(cfg, maxf(0.0, _wisps_elapsed - 0.045), target_pos)
		t2.global_position = _eval_wisp_global(cfg, maxf(0.0, _wisps_elapsed - 0.095), target_pos)
		t3.global_position = _eval_wisp_global(cfg, maxf(0.0, _wisps_elapsed - 0.150), target_pos)

	if not any_remaining:
		_wisps_active = false
		_wisps_root.visible = false


func _eval_wisp_global(cfg: Dictionary, t_local: float, target_pos: Vector2) -> Vector2:
	var dur: float = maxf(float(cfg["dur"]), 0.1)
	var u: float = clampf(t_local / dur, 0.0, 1.0)
	var origin: Vector2 = global_position + WICK_OFFSET
	var wander_env: float = sin(minf(1.0, u / 0.78) * PI)
	var ang: float = float(cfg["ang"]) + sin(t_local * float(cfg["freq"]) + float(cfg["ph"])) * 1.15
	var amp: float = float(cfg["amp"])
	var wander_pos := Vector2(
		origin.x + cos(ang) * amp * wander_env + sin(t_local * 7.2 + float(cfg["ph"])) * 9.0 * (1.0 - u),
		origin.y + sin(ang) * amp * 0.78 * wander_env - 14.0 * wander_env + cos(
			t_local * 6.4
			+ float(cfg["ph"])
		) * 7.0 * (1.0 - u)
	)
	var pull: float = clampf((u - 0.30) / 0.70, 0.0, 1.0)
	var pull_e: float = pull * pull * (3.0 - 2.0 * pull)
	return wander_pos.lerp(target_pos, pull_e)


func _tick_reliquary_visuals(delta: float) -> void:
	if _reliquary_opening or completed:
		return
	var bob: float = round(sin(_pulse_time * 3.4) * 3.0)
	_reliquary_anim.position = Vector2(0.0, -26.0 + bob)
	_siphon_aura.position = Vector2(0.0, -26.0 + bob)
	var sh_s: float = 0.82 - bob * 0.025
	_shadow_sprite.scale = Vector2(sh_s, sh_s * 0.94)

	# Smoothly integrated phase accumulation: speeds up smoothly when player approaches
	# and slows down smoothly when walking away — NEVER jumps or reverses rotation!
	var target_prox: float = 0.0
	if target_player != null and is_instance_valid(target_player):
		var dist: float = target_player.global_position.distance_to(global_position)
		target_prox = clampf(1.0 - dist / 180.0, 0.0, 1.0)
	_siphon_prox_smooth = lerpf(_siphon_prox_smooth, target_prox, clampf(delta * 5.0, 0.0, 1.0))

	_siphon_scroll_phase = fposmod(
		_siphon_scroll_phase + delta * (0.54 + 0.32 * _siphon_prox_smooth), 1000.0
	)
	_siphon_spin_phase = fposmod(
		_siphon_spin_phase + delta * (0.45 + 0.34 * _siphon_prox_smooth), TAU * 100.0
	)
	var aura_scale: float = lerpf(1.0, 0.90, _siphon_prox_smooth)
	_siphon_aura.scale = Vector2(aura_scale, aura_scale)
	_siphon_aura.set_instance_shader_parameter(&"scroll_phase", _siphon_scroll_phase)
	_siphon_aura.set_instance_shader_parameter(&"spin_phase", _siphon_spin_phase)
	_siphon_aura.set_instance_shader_parameter(&"siphon_boost", _siphon_prox_smooth)


func _begin_reliquary_opening() -> void:
	_reliquary_opening = true
	_reliquary_open_timer = 0.0
	_reliquary_burst_emitted = false
	_reliquary_draft_emitted = false
	_label.visible = false
	_siphon_aura.visible = false
	_siphon_particles.emitting = false
	if target_player != null and is_instance_valid(target_player):
		target_player.grant_brief_invulnerability(0.75)


func _tick_reliquary_opening_sequence(delta: float) -> void:
	_reliquary_open_timer += delta
	# Stage 1 (0.00..0.18s): Lift + rapid anticipation shake + warm-white charge flash
	if _reliquary_open_timer < 0.18:
		var ap: float = _reliquary_open_timer / 0.18
		var jx: float = round(sin(_reliquary_open_timer * 95.0) * 2.0)
		_reliquary_anim.position = Vector2(jx, -26.0 - round(ap * 7.0))
		_reliquary_anim.set_instance_shader_parameter(&"flash_amount", ap * 0.85)
		return

	# Stage 2 (0.18..0.55s): 7-frame opening burst + peak star-core fountain
	if not _reliquary_burst_emitted:
		_reliquary_burst_emitted = true
		_reliquary_anim.position = Vector2(0.0, -32.0)
		_reliquary_anim.set_instance_shader_parameter(&"flash_amount", 0.25)
		_reliquary_anim.play(&"open")
		light_radius = 195.0
		_light_strength = 1.0
		reliquary_burst_peak.emit(self)

	if _reliquary_open_timer < 0.55:
		var op: float = (_reliquary_open_timer - 0.18) / 0.37
		_reliquary_anim.set_instance_shader_parameter(&"flash_amount", maxf(0.0, (1.0 - op * 2.2) * 0.4))
		return

	# Climax trigger at 0.55s: open Level-Up draft modal right after the burst!
	if not _reliquary_draft_emitted:
		_reliquary_draft_emitted = true
		completed = true
		reliquary_draft_ready.emit(self)
		event_completed.emit(self, kind)

	# Stage 3 (0.55..0.98s): Empty shell pixel-ember dissolve + gentle light fade out -> clean
	# queue_free
	var dp: float = clampf((_reliquary_open_timer - 0.55) / 0.43, 0.0, 1.0)
	_reliquary_anim.set_instance_shader_parameter(&"dissolve_progress", dp)
	_reliquary_anim.set_instance_shader_parameter(&"flash_amount", 0.0)
	_shadow_sprite.modulate.a = 1.0 - dp
	_light_strength = (1.0 - dp) * 0.92
	if dp >= 1.0:
		provides_light = false
		queue_free()


func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, u: float) -> Vector2:
	var inv: float = 1.0 - u
	return p0 * (inv * inv) + p1 * (2.0 * inv * u) + p2 * (u * u)


func _tick_recall_beacon(delta: float, inside: bool) -> void:
	if _beacon_arriving:
		_beacon_arrive_timer += delta
		if _beacon_arrive_timer >= BEACON_ARRIVE_DURATION:
			_beacon_arriving = false
			_beacon_vfx_anim.visible = false
			_beacon_disk_pivot.modulate.a = 1.0
			_beacon_anchor_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
			_beacon_inward_particles.emitting = true

	var target_prox: float = 0.0
	if target_player != null and is_instance_valid(target_player):
		var dist: float = target_player.global_position.distance_to(global_position)
		target_prox = 1.0 if inside else clampf(1.0 - dist / 240.0, 0.0, 1.0)
	_siphon_prox_smooth = lerpf(_siphon_prox_smooth, target_prox, clampf(delta * 5.0, 0.0, 1.0))
	_siphon_scroll_phase = fposmod(
		_siphon_scroll_phase + delta * (0.58 + 0.48 * _siphon_prox_smooth), 1000.0
	)
	_siphon_spin_phase = fposmod(
		_siphon_spin_phase + delta * (0.46 + 0.42 * _siphon_prox_smooth), TAU * 100.0
	)

	if inside:
		# Standing inside the Recall Beacon PAUSES the 30s expiration countdown while channeling!
		is_player_casting = true
		progress_sec = minf(required_hold_sec, progress_sec + delta)
		var cast_r: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
		var win_r: float = clampf(beacon_window_rem_sec / maxf(beacon_window_total_sec, 0.1), 0.0, 1.0)
		var implode_p: float = clampf((cast_r - 0.90) / 0.10, 0.0, 1.0)
		target_player.set_world_charge_ring(true, cast_r, implode_p)
		_was_charging_player = true
		_update_recall_beacon_visuals(win_r, cast_r, true)
		_update_beacon_tether_dots(true, cast_r)
		if progress_sec >= required_hold_sec:
			completed = true
			is_player_casting = false
			if target_player != null and is_instance_valid(target_player):
				target_player.set_world_charge_ring(false, 0.0, 0.0)
			_was_charging_player = false
			_label.visible = false
			_beacon_cd_pivot.visible = false
			play_beacon_extraction_ascend()
			event_completed.emit(self, kind)
	else:
		is_player_casting = false
		progress_sec = maxf(0.0, progress_sec - delta * 0.65)
		beacon_window_rem_sec = maxf(0.0, beacon_window_rem_sec - delta)
		if _was_charging_player:
			target_player.set_world_charge_ring(false, 0.0, 0.0)
			_was_charging_player = false
		_tether_dots_root.visible = false
		var win_r: float = clampf(beacon_window_rem_sec / maxf(beacon_window_total_sec, 0.1), 0.0, 1.0)
		var cast_r: float = clampf(progress_sec / maxf(required_hold_sec, 0.1), 0.0, 1.0)
		_update_recall_beacon_visuals(win_r, cast_r, false)
		if beacon_window_rem_sec <= 0.0:
			completed = true
			_beacon_arriving = false
			_beacon_closing = true
			_beacon_close_timer = 0.0
			_label.visible = false
			_beacon_cd_pivot.visible = false
			_beacon_inward_particles.emitting = false
			_ember_particles.emitting = false
			_beacon_vfx_anim.visible = true
			_beacon_vfx_anim.position = Vector2(0.0, -8.0)
			_beacon_vfx_anim.frame = 0
			_beacon_vfx_anim.play(&"vanish")
			_beacon_anchor_vfx_anim.visible = true
			_beacon_anchor_vfx_anim.frame = 0
			_beacon_anchor_vfx_anim.play(&"vanish")
			beacon_expired.emit(self)


func _update_recall_beacon_visuals(win_r: float, cast_r: float, casting: bool) -> void:
	var urgent_f: float = 1.0 if (beacon_window_rem_sec <= 8.0 and not casting) else 0.0
	var paused_f: float = 1.0 if casting else 0.0
	var ap: float = (
		clampf(_beacon_arrive_timer / BEACON_ARRIVE_DURATION, 0.0, 1.0) if _beacon_arriving else 1.0
	)
	var disk_alpha: float = clampf((ap - 0.10) / 0.45, 0.0, 1.0)
	var pull_alpha: float = clampf((ap - 0.35) / 0.50, 0.0, 1.0)
	var beam_alpha: float = clampf((ap - 0.25) / 0.52, 0.0, 1.0)
	var seal_p: float = clampf((ap - 0.12) / 0.55, 0.0, 1.0)
	var seal_ease: float = 1.0 - pow(1.0 - seal_p, 3.0)
	if _beacon_arriving and ap >= 0.42:
		_beacon_inward_particles.emitting = true

	_beacon_disk_pivot.modulate.a = disk_alpha
	_beacon_sector_sprite.set_instance_shader_parameter(&"window_ratio", win_r)
	_beacon_sector_sprite.set_instance_shader_parameter(&"cast_ratio", cast_r)
	_beacon_sector_sprite.set_instance_shader_parameter(&"is_paused_casting", paused_f)

	_beacon_inward_rays.set_instance_shader_parameter(&"pull_phase", _siphon_scroll_phase)
	_beacon_inward_rays.set_instance_shader_parameter(&"cast_ratio", cast_r)
	_beacon_inward_rays.set_instance_shader_parameter(&"urgent_mix", urgent_f)
	_beacon_inward_rays.set_instance_shader_parameter(&"fade_alpha", pull_alpha)
	_beacon_anchor_glow.set_instance_shader_parameter(&"cast_ratio", cast_r)
	_beacon_anchor_glow.set_instance_shader_parameter(&"urgent_mix", urgent_f)
	_beacon_anchor_glow.set_instance_shader_parameter(&"fade_alpha", beam_alpha)

	var bob: float = round(sin(_pulse_time * 3.0) * 3.0)
	var lift: float = round(cast_r * 14.0)
	var drop_y: float = round(lerpf(-48.0, 0.0, seal_ease))
	var jx: float = (
		round(sin(_pulse_time * 78.0) * 1.5) if (casting and cast_r > 0.78) else 0.0
	)
	_beacon_anchor_pivot.position = Vector2(jx, -104.0 - lift + bob + drop_y)
	_label.position = Vector2(-96.0, -152.0 - lift + bob + drop_y)
	_beacon_anchor_sprite.set_instance_shader_parameter(&"emerge_hide", 1.0 - seal_ease)
	_beacon_anchor_sprite.set_instance_shader_parameter(
		&"flash_amount", maxf(cast_r * 0.58, (1.0 - seal_p) * 0.85)
	)

	_beacon_beam_rect.set_instance_shader_parameter(&"cast_ratio", cast_r)
	_beacon_beam_rect.set_instance_shader_parameter(&"urgent_mix", urgent_f)
	_beacon_beam_rect.set_instance_shader_parameter(&"fade_alpha", beam_alpha)

	var cyan_tint := Color(0.56, 0.94, 1.0, 0.92)
	var urg_tint := Color(1.0, 0.72, 0.30, 0.94)
	var gold_tint := Color(1.0, 0.90, 0.48, 0.98)
	var active_tint: Color = gold_tint if casting else (urg_tint if urgent_f > 0.5 else cyan_tint)
	_beacon_inward_particles.color = active_tint
	_ember_particles.color = active_tint
	var lbl_col: Color = (
		Color(1.0, 0.941, 0.659, 1.0)
		if casting
		else (Color(1.0, 0.72, 0.32, 1.0) if urgent_f > 0.5 else Color(0.66, 0.94, 0.98, 1.0))
	)
	lbl_col.a = clampf((ap - 0.45) / 0.40, 0.0, 1.0)
	_label.modulate = lbl_col
	_label.text = "归港信标"


func play_beacon_extraction_ascend() -> void:
	_beacon_arriving = false
	_beacon_extracting = true
	_beacon_extract_timer = 0.0
	_beacon_extract_vanish_fired = false
	_beacon_vfx_anim.visible = false
	_beacon_disk_pivot.visible = true
	_beacon_disk_pivot.modulate.a = 1.0
	_beacon_beam_rect.visible = true
	_beacon_anchor_pivot.visible = true
	_beacon_anchor_sprite.set_instance_shader_parameter(&"emerge_hide", 0.0)
	_beacon_anchor_sprite.set_instance_shader_parameter(&"dissolve_progress", 0.0)


func _update_beacon_tether_dots(active: bool, cast_r: float) -> void:
	_tether_dots_root.visible = active
	if not active or target_player == null or not is_instance_valid(target_player):
		return
	var p0: Vector2 = target_player.get_body_center_global()
	var p2: Vector2 = global_position + _beacon_anchor_pivot.position
	var p1: Vector2 = (p0 + p2) * 0.5 + Vector2(sin(_pulse_time * 4.5) * 14.0, -8.0)
	var speed: float = lerpf(1.45, 2.75, cast_r)
	var count: int = _tether_dots.size()
	for i: int in range(count):
		var u: float = fposmod(_pulse_time * speed + float(i) / float(count), 1.0)
		var dot: Sprite2D = _tether_dots[i]
		dot.global_position = _quad_bezier(p0, p1, p2, u)
		var env: float = sin(u * PI)
		dot.modulate = Color(1.0, 0.95, 0.68, env * 0.96)
		var s: float = 0.45 + 0.42 * env * (0.75 + 0.45 * cast_r)
		dot.scale = Vector2(s, s)
