class_name EnemyData
extends Resource
## Data-driven definition for Tidebeasts, Elites, Mini-Bosses, and Region Bosses.

enum Tier {
	NORMAL,
	ELITE,
	MINI_BOSS,
	BOSS,
	TREASURE,
}

@export var enemy_id: StringName = &"hydra_polyp"
@export var display_name: String = "噬光水螅"
@export var tier: Tier = Tier.NORMAL
@export var sprite_texture: Texture2D = null
@export var boss_portrait: Texture2D = null
@export var anim_frames: Array[Texture2D] = []
@export var anim_fps: float = 6.5
@export var idle_frames: Array[Texture2D] = []
@export var idle_fps: float = 6.0
@export var death_frames: Array[Texture2D] = []
@export var death_fps: float = 12.0
@export var action_clips: Dictionary = {}
@export var behavior_script: Script = null
@export var sprite_offset_y: float = -24.0
@export var foot_radius: float = 10.0
@export var preferred_stop_distance: float = 0.0
@export var hurtbox_radius: float = 14.0
@export var hurtbox_height: float = 32.0
@export var hurtbox_offset_y: float = -18.0
@export var hurtbox_rotated_horizontal: bool = false
@export var cast_anchor_offset: Vector2 = Vector2(20.0, -24.0)

@export var max_hp: float = 40.0
@export var move_speed: float = 68.0
@export var contact_damage: float = 10.0
@export var knockback_resist: float = 0.0
@export var xp_drops: int = 2
@export var star_core_drops: int = 1
@export var is_summoned: bool = false
@export var death_split_enemy_id: StringName = &""
@export var death_split_count: int = 0
@export var death_hazard_kind: StringName = &""
@export var sfx_prefix: String = ""

# Tactical traits
@export var trait_phototaxis: bool = false
@export var trait_explosive: bool = false
@export var trait_front_block: bool = false
@export var front_block_damage_mult: float = 0.0
@export var trait_ranged_caster: bool = false
@export var orb_cuttable: bool = true
@export var trait_thorny_sigil: bool = false
@export var trait_flee_treasure: bool = false
@export var trait_flying: bool = false
@export var cast_interval: float = 4.5
@export var explosion_radius: float = 84.0
@export var explosion_damage: float = 18.0
@export var phase_locks: PackedFloat32Array = PackedFloat32Array([0.60, 0.30])
@export var is_heavy_shield_roster: bool = false
@export var fixed_ttk_hp: bool = false

@export var brain_spec: Dictionary = {}
@export var anim_clips_spec: Dictionary = {}
var compiled_brain: CompiledBrainSpec = null
var audio_spec: AudioSpec = null
var anim_spec: AnimSpec = null


func get_compiled_brain() -> CompiledBrainSpec:
	if compiled_brain == null and not brain_spec.is_empty():
		compiled_brain = BrainCompiler.compile_brain(enemy_id, brain_spec, move_speed, tier)
	return compiled_brain


func get_compiled_anim_spec() -> AnimSpec:
	if anim_spec == null and not anim_clips_spec.is_empty():
		anim_spec = AnimSpec.compile_from_dict(anim_clips_spec)
	return anim_spec
