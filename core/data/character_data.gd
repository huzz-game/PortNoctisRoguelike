class_name CharacterData
extends Resource
## Data-driven definition for a playable Port Noctis character.

@export var character_id: StringName = &"yao"
@export var is_playable: bool = true
@export var display_name: String = "阿曜"
@export var role_label: String = "ADC · 持续射手"
@export var title: String = "零号寻星传人"
@export var artifact_name: String = "旧罗盘"
@export var school_name: String = "寻星流焰"
@export var signature_weapon_name: String = "流萤点星"
@export_multiline var bio_quote: String = ""
@export var portrait_texture: Texture2D = null
@export var base_max_hp: float = 100.0
@export var base_attack: float = 12.0
@export var base_armor: float = 4.0
@export var base_move_speed: float = 144.0
@export var base_light_radius: float = 240.0
@export var dash_distance: float = 140.0
@export var dash_duration: float = 0.18
@export var dash_energy_cost: float = 1.0
@export var dash_cooldown_sec: float = 0.45
@export var charge_passive_mult: float = 1.2
@export var overload_duration_sec: float = 6.0
@export var overload_atk_spd_mult: float = 1.8
@export var overload_light_mult: float = 1.45
@export var innate_weapon_id: StringName = &"w01_firefly_bolt"
@export var starting_stat_modifiers: Array[Dictionary] = []
## Extensible per-character depart/arrive visual style (e.g. &"star_circle", &"bell_echo",
## &"prism_refract").
@export var transition_style: StringName = &"star_circle"
@export var custom_sprite_frames: SpriteFrames = null
@export var default_weapon_stance: StringName = &""
@export var sprite_tint: Color = Color.WHITE
@export var passive_name: String = ""
@export var passive_desc: String = ""
@export var space_is_dash: bool = false
@export var space_name: String = "罗盘锁星"
@export var space_desc: String = ""
@export var overload_name: String = ""
@export var overload_desc: String = ""
