class_name RegionData
extends Resource
## Data-driven definition for a playable night region (stage) in the North Gate Star-Chart Scroll.
## Adding a new region only requires creating a new `.tres` resource and adding it to the catalog.

@export var region_id: StringName = &"wisteria_shallows"
@export var roman_numeral: String = "Ⅰ"
@export var display_name: String = "紫霜浅滩"
@export var subtitle: String = "近岸紫藤台地与旧港古道"
@export var required_bounty_rank: int = 10
@export var prerequisite_region_id: StringName = &""
@export var unlock_hint: String = ""
@export var stage_scene_path: String = "res://stages/wisteria_shallows/wisteria_shallows.tscn"
@export var vista_texture: Texture2D = null
@export var vista_frames: SpriteFrames = null
@export var preview_bgm: AudioStream = null
@export var boss_icon_id: StringName = &"haishi"
@export var boss_name: String = "深潮拟态·海市"
@export var boss_hint: String = "倒计时剩余 02:00 降临 · 击败可选择凯旋或留战跨午夜"
@export var trait_icon_id: StringName = &"lantern"
@export var trait_title: String = "旧港星火台"
@export var trait_desc: String = "近岸台地视野开阔；重燃熄灭的星火台可建立永久暖金安全光岛。"
@export var ambient_night_color: Color = Color(0.055, 0.070, 0.165, 0.0)
@export var normal_pool: Array[StringName] = []
@export var elite_pool: Array[StringName] = []
@export var miniboss_id: StringName = &""
@export var boss_id: StringName = &""
@export var shrine_hooks: Array[Dictionary] = []
