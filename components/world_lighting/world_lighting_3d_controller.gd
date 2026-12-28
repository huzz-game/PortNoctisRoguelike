class_name WorldLighting3DController
extends Node
## Shared 2.5D Modular Smooth 3D Lighting Controller for `world_25d_modular_lit.gdshader`.
## Manages up to 16 nearest warm golden 3D streetlamps + live handheld player star-lantern
## across all unique ShaderMaterials in the active world (zero UBO instance uniforms).

const MAX_LAMPS: int = 16
const MAX_REFLECTORS: int = 16
const MAX_FOOTPRINTS: int = 64
const MODULAR_LIT_SHADER_PATH: String = "res://assets/shaders/world_25d_modular_lit.gdshader"
const WATER_SHADER_PATH: String = "res://assets/shaders/harbor_twilight_water.gdshader"
const WEATHER_OVERLAY_SHADER_PATH: String = "res://assets/shaders/world_weather_overlay.gdshader"
const WIND_ELASTIC_SHADER_PATH: String = "res://assets/shaders/world_v5_elastic_clean_lit.gdshader"
const PUDDLE_MASK_TEX_PATH: String = "res://stages/common/world/weather/v6_puddle_mask_tile.png"
const SNOW_DRIFT_MASK_TEX_PATH: String = "res://stages/common/world/weather/v6_snow_drift_mask_tile.png"

enum WeatherState {
	CLEAR = 0,
	RAIN = 1,
	SNOW = 2,
	SAND = 3,
}

const TIME_SCALE_PRESETS: Array[float] = [1.0, 5.0, 15.0]

signal weather_changed(new_state: int)
signal time_of_day_changed(hour: float)

## 24-hour astronomical diurnal keyframes (hour, sun_dir, sun, sky, gnd, tint, lamp, plamp)
const DIURNAL_KEYFRAMES: Array[Dictionary] = [
	{
		"h": 0.0,
		"sun_dir": Vector3(0.28, 0.42, 0.86),
		"sun": Color(0.16, 0.21, 0.34, 1.0),
		"sky": Color(0.26, 0.33, 0.50, 1.0),
		"gnd": Color(0.15, 0.19, 0.31, 1.0),
		"tint": Color(0.84, 0.90, 1.04, 1.0),
		"lamp": 0.96,
		"plamp": 0.44,
	},
	{
		"h": 6.0,
		"sun_dir": Vector3(0.70, 0.30, 0.65),
		"sun": Color(0.56, 0.40, 0.28, 1.0),
		"sky": Color(0.64, 0.58, 0.64, 1.0),
		"gnd": Color(0.40, 0.34, 0.36, 1.0),
		"tint": Color(1.02, 0.96, 0.94, 1.0),
		"lamp": 0.44,
		"plamp": 0.20,
	},
	{
		"h": 10.0,
		"sun_dir": Vector3(0.36, 0.28, 0.89),
		"sun": Color(0.54, 0.50, 0.40, 1.0),
		"sky": Color(0.76, 0.76, 0.70, 1.0),
		"gnd": Color(0.50, 0.46, 0.40, 1.0),
		"tint": Color(1.02, 1.00, 0.96, 1.0),
		"lamp": 0.14,
		"plamp": 0.08,
	},
	{
		"h": 14.5,
		"sun_dir": Vector3(-0.46, 0.30, 0.83),
		"sun": Color(0.58, 0.50, 0.36, 1.0),
		"sky": Color(0.78, 0.74, 0.64, 1.0),
		"gnd": Color(0.52, 0.44, 0.36, 1.0),
		"tint": Color(1.03, 0.99, 0.93, 1.0),
		"lamp": 0.22,
		"plamp": 0.10,
	},
	{
		"h": 18.25,
		"sun_dir": Vector3(-0.74, 0.34, 0.58),
		"sun": Color(0.62, 0.36, 0.18, 1.0),
		"sky": Color(0.54, 0.46, 0.54, 1.0),
		"gnd": Color(0.32, 0.26, 0.32, 1.0),
		"tint": Color(1.02, 0.91, 0.84, 1.0),
		"lamp": 0.76,
		"plamp": 0.30,
	},
	{
		"h": 21.0,
		"sun_dir": Vector3(-0.42, 0.40, 0.81),
		"sun": Color(0.22, 0.26, 0.40, 1.0),
		"sky": Color(0.32, 0.38, 0.56, 1.0),
		"gnd": Color(0.19, 0.23, 0.36, 1.0),
		"tint": Color(0.88, 0.92, 1.04, 1.0),
		"lamp": 0.92,
		"plamp": 0.40,
	},
	{
		"h": 24.0,
		"sun_dir": Vector3(0.28, 0.42, 0.86),
		"sun": Color(0.16, 0.21, 0.34, 1.0),
		"sky": Color(0.26, 0.33, 0.50, 1.0),
		"gnd": Color(0.15, 0.19, 0.31, 1.0),
		"tint": Color(0.84, 0.90, 1.04, 1.0),
		"lamp": 0.96,
		"plamp": 0.44,
	},
]

@export var world_root_path: NodePath
@export var player_path: NodePath
@export var weather_overlay_path: NodePath
@export var reflection_viewport_path: NodePath
@export var reflection_camera_path: NodePath
@export var preset_id: StringName = &"clear_starlight"
@export_range(0.0, 24.0, 0.05) var time_of_day_hours: float = 14.5
@export var use_time_of_day_override: bool = false
@export var time_cycle_enabled: bool = false
@export var time_cycle_speed: float = 0.45

@export var weather_enabled: bool = true
@export var weather_state: WeatherState = WeatherState.CLEAR
@export var allowed_weathers: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
## Global weather simulation time multiplier: 1.0 = realistic game pace (1-3 min), 5.0/15.0 = accelerated demo!
@export var weather_time_scale: float = 1.0
@export var wind_vec: Vector2 = Vector2(-0.26, 1.0)
@export var player_ground_z_px: float = 0.0
@export var step_stride_px: float = 13.0
@export var footprint_fade_sec: float = 14.0
## Attribute-driven surface & weather audio bindings:
@export var surface_attr_map_path: String = ""
@export var surface_attr_origin: Vector2 = Vector2.ZERO
@export var enable_surface_footsteps: bool = true
@export var enable_weather_ambience: bool = true
## Fallback stride distance when actor has no playing walk AnimatedSprite2D (matches ~0.40s @ 135px/s).
@export var footstep_stride_px: float = 52.0

@export var sun_dir: Vector3 = Vector3(-0.48, 0.36, 0.80)
@export var sun_color: Color = Color(0.44, 0.42, 0.37, 1.0)
@export var sky_ambient: Color = Color(0.60, 0.63, 0.70, 1.0)
@export var ground_ambient: Color = Color(0.38, 0.40, 0.50, 1.0)
@export var base_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
## Optional biome-neutral puddle/water sky reflection tint override (eliminates cobalt-blue puddles on warm stone!)
@export var sky_reflect_override_enabled: bool = false
@export var sky_reflect_override_color: Color = Color(0.46, 0.50, 0.48, 1.0)
## Upward surface rain-wetting luminance floor (0.76 legacy heavy storm, ~0.90 bright crisp coastal drizzle)
@export_range(0.68, 0.96, 0.01) var rain_wet_darken_floor: float = 0.76

@export var player_light_radius: float = 200.0
@export var player_light_strength: float = 0.18
@export var player_light_z_px: float = 24.0
@export var player_light_color: Vector3 = Vector3(1.18, 0.78, 0.28)

@export var lamp_strength: float = 0.36
@export var clear_petal_strength: float = 0.0
@export var clear_cloud_shadow_strength: float = 0.0
@export var lamp_color: Vector3 = Vector3(1.24, 0.80, 0.26)
@export var lamp_default_radius: float = 200.0
@export var lamp_default_z_px: float = 56.0
@export var enable_flicker: bool = true
## Unlit verification mode: ambient = 1.0, sun = 0.0, all lamps = 0.0, water frozen at t = 0.
@export var unlit_preview_mode: bool = false

var weather_system: WorldWeatherSystem = WorldWeatherSystem.new()
var surface_audio_resolver: WorldSurfaceAudioResolver = WorldSurfaceAudioResolver.new()
var reflection_sync: PlanarReflectionSync = PlanarReflectionSync.new()
var last_footstep_info: Dictionary = {}
var _last_snapshot: Dictionary = {}
var _last_delta: float = 0.016
var _saved_outdoor_transition: Dictionary = {}
var _materials: Array[ShaderMaterial] = []
var _water_materials: Array[ShaderMaterial] = []
var _wind_materials: Array[ShaderMaterial] = []
var _puddle_eligible: Dictionary = {}
var _footprint_eligible: Dictionary = {}
var _overlay_node: CanvasItem = null
var _overlay_material: ShaderMaterial = null
var _ref_vp: SubViewport = null
var _ref_cam: Camera2D = null
var _last_ref_rect: Vector4 = Vector4(0.0, -360.0, 1280.0, 1080.0)
var _puddle_mask_tex: Texture2D = null
var _snow_drift_tex: Texture2D = null
var _lamps: Array[Vector4] = []
var _lamp_local_zs: Array[float] = []
var _lantern_glows: Array[Sprite2D] = []
var _reflectors: Array[Vector4] = []
var _player_node: Node2D = null
var _world_root: Node = null
var _elapsed: float = 0.0
var _packed_lamps: PackedVector4Array = PackedVector4Array()
var _packed_lamp_local_z: PackedFloat32Array = PackedFloat32Array()
var _packed_reflectors: PackedVector4Array = PackedVector4Array()
var _packed_footprints: PackedVector4Array = PackedVector4Array()
var _packed_footprint_dirs: PackedVector4Array = PackedVector4Array()
var _packed_footprint_kinds: PackedVector4Array = PackedVector4Array()
var _fp_head: int = 0
var _fp_count: int = 0

const TRACK_PROFILES: Dictionary = {
	"biped_boot": {
		"shape_id": 0.0, "stride_px": 14.0, "stance_half_width_px": 3.5,
		"half_len_px": 3.2, "half_wid_px": 1.65, "alternating": true,
		"dual_simultaneous": false, "toe_out_rad": 0.14,
	},
	"quadruped_paw": {
		"shape_id": 1.0, "stride_px": 13.0, "stance_half_width_px": 4.2,
		"half_len_px": 2.6, "half_wid_px": 2.2, "alternating": true,
		"dual_simultaneous": false, "toe_out_rad": 0.08,
	},
	"wheeled_rut": {
		"shape_id": 2.0, "stride_px": 9.0, "stance_half_width_px": 7.5,
		"half_len_px": 4.5, "half_wid_px": 1.25, "alternating": false,
		"dual_simultaneous": true, "toe_out_rad": 0.0,
	},
	"sled_drag": {
		"shape_id": 3.0, "stride_px": 8.0, "stance_half_width_px": 0.0,
		"half_len_px": 4.8, "half_wid_px": 6.0, "alternating": false,
		"dual_simultaneous": false, "toe_out_rad": 0.0,
	},
}
var _footprint_actors: Array[Dictionary] = []
var _grass_actors: Array[Dictionary] = []
var _ground_height_chunks: Array[Dictionary] = []
var _audio_has_last_step: bool = false
var _audio_last_step_pos: Vector2 = Vector2.ZERO
var _audio_last_frame_pos: Vector2 = Vector2.ZERO
var _audio_last_walk_frame: int = -1
var _audio_step_parity: int = 0
var _player_sprite: AnimatedSprite2D = null
var _grass_last_pos: Vector2 = Vector2(-9999.0, -9999.0)
var _grass_smooth_vel: Vector2 = Vector2.ZERO
var _grass_wake_cursor: int = 0
var _grass_wakes: Array[Dictionary] = []


func _ready() -> void:
	_packed_lamps.resize(MAX_LAMPS)
	_packed_lamp_local_z.resize(MAX_LAMPS)
	_packed_reflectors.resize(MAX_REFLECTORS)
	_packed_footprints.resize(MAX_FOOTPRINTS)
	_packed_footprint_dirs.resize(MAX_FOOTPRINTS)
	_packed_footprint_kinds.resize(int(ceil(float(MAX_FOOTPRINTS) / 4.0)))
	_grass_wakes.clear()
	for _wi: int in range(3):
		_grass_wakes.append({"pos": Vector2(-9999.0, -9999.0), "age": 99.0, "active": false})
	clear_footprints()
	if ResourceLoader.exists(PUDDLE_MASK_TEX_PATH):
		_puddle_mask_tex = load(PUDDLE_MASK_TEX_PATH) as Texture2D
	if ResourceLoader.exists(SNOW_DRIFT_MASK_TEX_PATH):
		_snow_drift_tex = load(SNOW_DRIFT_MASK_TEX_PATH) as Texture2D
	if _puddle_mask_tex != null:
		surface_audio_resolver.set_puddle_mask_texture(_puddle_mask_tex)
	if not surface_attr_map_path.is_empty():
		surface_audio_resolver.load_surface_attr_map(surface_attr_map_path, surface_attr_origin)
	weather_system.time_scale = weather_time_scale
	weather_system.set_condition(_state_to_kind(weather_state), WeatherCondition.IntensityTier.MEDIUM, WeatherCondition.WindTier.BREEZE, true)
	apply_preset(preset_id)
	if use_time_of_day_override:
		_apply_diurnal_hour(time_of_day_hours)
	var wr: Node = get_node_or_null(world_root_path) if not world_root_path.is_empty() else get_parent()
	var pl: Node2D = get_node_or_null(player_path) as Node2D if not player_path.is_empty() else null
	if wr != null:
		refresh_bindings(wr, pl)


func _exit_tree() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("stop_weather_ambience"):
		am.call("stop_weather_ambience")


static func _state_to_kind(state: WeatherState) -> WeatherCondition.PrecipKind:
	match state:
		WeatherState.RAIN:
			return WeatherCondition.PrecipKind.RAIN
		WeatherState.SNOW:
			return WeatherCondition.PrecipKind.SNOW
		WeatherState.SAND:
			return WeatherCondition.PrecipKind.SAND
		_:
			return WeatherCondition.PrecipKind.NONE


func apply_preset(id: StringName) -> void:
	preset_id = id
	clear_petal_strength = 0.0
	clear_cloud_shadow_strength = 0.0
	match id:
		&"dusk_harbor":
			sun_dir = Vector3(-0.54, 0.34, 0.77)
			sun_color = Color(0.50, 0.44, 0.36, 1.0)
			sky_ambient = Color(0.56, 0.60, 0.70, 1.0)
			ground_ambient = Color(0.35, 0.38, 0.48, 1.0)
			base_tint = Color(1.0, 0.99, 0.97, 1.0)
			lamp_strength = 0.48
			player_light_strength = 0.26
		&"overcast_reef":
			sun_dir = Vector3(-0.36, 0.40, 0.84)
			sun_color = Color(0.40, 0.44, 0.46, 1.0)
			sky_ambient = Color(0.62, 0.68, 0.74, 1.0)
			ground_ambient = Color(0.38, 0.44, 0.50, 1.0)
			base_tint = Color(0.98, 1.0, 1.02, 1.0)
			lamp_strength = 0.34
			player_light_strength = 0.18
		&"wreckmist_bay":
			sun_dir = Vector3(-0.42, 0.38, 0.82)
			sun_color = Color(0.38, 0.42, 0.46, 1.0)
			sky_ambient = Color(0.54, 0.60, 0.68, 1.0)
			ground_ambient = Color(0.34, 0.38, 0.46, 1.0)
			base_tint = Color(0.96, 0.99, 1.02, 1.0)
			lamp_strength = 0.46
			player_light_strength = 0.28
		&"coastal_neutral_day":
			# Balanced warm-neutral overcast daylight (zero blue shift on warm sandstone/sand; rich amber lantern pools!)
			sun_dir = Vector3(-0.38, 0.34, 0.86)
			sun_color = Color(0.42, 0.40, 0.36, 1.0)
			sky_ambient = Color(0.68, 0.67, 0.63, 1.0)
			ground_ambient = Color(0.48, 0.46, 0.42, 1.0)
			base_tint = Color(1.0, 0.99, 0.96, 1.0)
			lamp_strength = 0.64
			player_light_strength = 0.22
		&"peeled_neutral_1x1":
			# Exact 1.000 flat-ground identity daylight for Route B peeled-layer verification (keeps live 3D lamps & diurnal shift!)
			sun_dir = Vector3(-0.30, 0.30, 0.90)
			sun_color = Color(0.30, 0.30, 0.30, 1.0)
			sky_ambient = Color(0.60, 0.60, 0.60, 1.0)
			ground_ambient = Color(0.50, 0.50, 0.50, 1.0)
			base_tint = Color(1.0, 1.0, 1.0, 1.0)
			lamp_strength = 0.36
			player_light_strength = 0.14
		&"s0_faithful_day":
			# V13 PS-Layer Hybrid 1.000 flat-ground S0 albedo identity in clear daylight (zero washout, zero daytime lamp overexposure;
			# diurnal cycle & starlight night still smoothly ramp lamps & windows to full 3D normal-mapped warmth!)
			sun_dir = Vector3(-0.30, 0.30, 0.90)
			sun_color = Color(0.30, 0.30, 0.30, 1.0)
			sky_ambient = Color(0.60, 0.60, 0.60, 1.0)
			ground_ambient = Color(0.50, 0.50, 0.50, 1.0)
			base_tint = Color(1.0, 1.0, 1.0, 1.0)
			lamp_strength = 0.06
			player_light_strength = 0.0
		&"crater_ember":
			sun_dir = Vector3(-0.46, 0.35, 0.82)
			sun_color = Color(0.54, 0.44, 0.34, 1.0)
			sky_ambient = Color(0.52, 0.50, 0.62, 1.0)
			ground_ambient = Color(0.36, 0.34, 0.44, 1.0)
			base_tint = Color(1.02, 0.98, 0.95, 1.0)
			lamp_strength = 0.52
			player_light_strength = 0.28
		&"vault_torch":
			sun_dir = Vector3(-0.30, 0.42, 0.86)
			sun_color = Color(0.34, 0.36, 0.42, 1.0)
			sky_ambient = Color(0.50, 0.54, 0.64, 1.0)
			ground_ambient = Color(0.32, 0.34, 0.44, 1.0)
			base_tint = Color(0.96, 0.97, 1.0, 1.0)
			lamp_strength = 0.55
			player_light_strength = 0.34
		&"ghibli_autumn_gold":
			sun_dir = Vector3(-0.56, 0.32, 0.76)
			sun_color = Color(0.58, 0.48, 0.32, 1.0)
			sky_ambient = Color(0.76, 0.72, 0.62, 1.0)
			ground_ambient = Color(0.50, 0.42, 0.34, 1.0)
			base_tint = Color(1.03, 0.99, 0.92, 1.0)
			lamp_strength = 0.42
			player_light_strength = 0.16
		&"sunlit_flower_city":
			sun_dir = Vector3(-0.52, 0.30, 0.80)
			sun_color = Color(0.42, 0.37, 0.29, 1.0)
			sky_ambient = Color(0.55, 0.59, 0.65, 1.0)
			ground_ambient = Color(0.36, 0.35, 0.32, 1.0)
			base_tint = Color(1.0, 0.98, 0.94, 1.0)
			lamp_strength = 0.14
			player_light_strength = 0.08
			clear_petal_strength = 0.85
			clear_cloud_shadow_strength = 0.72
		&"dusk_flower_city":
			sun_dir = Vector3(-0.66, 0.34, 0.67)
			sun_color = Color(0.52, 0.34, 0.20, 1.0)
			sky_ambient = Color(0.42, 0.46, 0.60, 1.0)
			ground_ambient = Color(0.26, 0.27, 0.36, 1.0)
			base_tint = Color(0.96, 0.92, 0.88, 1.0)
			lamp_strength = 0.84
			player_light_strength = 0.24
			clear_petal_strength = 0.45
			clear_cloud_shadow_strength = 0.20
		_:
			# &"clear_starlight" — Port Noctis crisp midtone harbor starlight baseline (zero white-clipping!)
			sun_dir = Vector3(-0.48, 0.36, 0.80)
			sun_color = Color(0.44, 0.42, 0.37, 1.0)
			sky_ambient = Color(0.60, 0.63, 0.70, 1.0)
			ground_ambient = Color(0.38, 0.40, 0.50, 1.0)
			base_tint = Color(1.0, 1.0, 1.0, 1.0)
			lamp_strength = 0.36
			player_light_strength = 0.18
	_push_static_uniforms()


func _preset_default_hour(id: StringName) -> float:
	match id:
		&"ghibli_autumn_gold", &"sunlit_flower_city":
			return 14.5
		&"dusk_harbor", &"dusk_flower_city", &"crater_ember":
			return 18.25
		&"clear_starlight", &"vault_torch":
			return 22.0
		_:
			return 12.0


func set_time_of_day(hour: float, enable_override: bool = true) -> void:
	time_of_day_hours = fposmod(hour, 24.0)
	if enable_override:
		use_time_of_day_override = true
	if use_time_of_day_override:
		_apply_diurnal_hour(time_of_day_hours)
		_push_static_uniforms()
	time_of_day_changed.emit(time_of_day_hours)


func get_time_of_day() -> float:
	return time_of_day_hours if use_time_of_day_override else _preset_default_hour(preset_id)


func set_time_cycle_enabled(enabled: bool) -> void:
	if enabled and not use_time_of_day_override:
		time_of_day_hours = _preset_default_hour(preset_id)
		use_time_of_day_override = true
		_apply_diurnal_hour(time_of_day_hours)
	time_cycle_enabled = enabled


func is_time_cycle_enabled() -> bool:
	return time_cycle_enabled


func reset_to_preset_lighting() -> void:
	time_cycle_enabled = false
	use_time_of_day_override = false
	time_of_day_hours = _preset_default_hour(preset_id)
	apply_preset(preset_id)
	time_of_day_changed.emit(time_of_day_hours)


func get_time_phase_label() -> String:
	var h: float = get_time_of_day()
	if h >= 5.0 and h < 8.5:
		return "晨曦"
	if h >= 8.5 and h < 12.5:
		return "晴昼"
	if h >= 12.5 and h < 16.5:
		return "暖昼"
	if h >= 16.5 and h < 19.75:
		return "暮色"
	if h >= 19.75 and h < 23.0:
		return "星夜"
	return "深夜"


func _apply_diurnal_hour(hour: float) -> void:
	var h: float = fposmod(hour, 24.0)
	var k0: Dictionary = DIURNAL_KEYFRAMES[0]
	var k1: Dictionary = DIURNAL_KEYFRAMES[DIURNAL_KEYFRAMES.size() - 1]
	for i: int in range(DIURNAL_KEYFRAMES.size() - 1):
		var a: Dictionary = DIURNAL_KEYFRAMES[i]
		var b: Dictionary = DIURNAL_KEYFRAMES[i + 1]
		if h >= float(a["h"]) and h <= float(b["h"]):
			k0 = a
			k1 = b
			break
	var span: float = maxf(float(k1["h"]) - float(k0["h"]), 0.001)
	var t_lin: float = clampf((h - float(k0["h"])) / span, 0.0, 1.0)
	var t: float = t_lin * t_lin * (3.0 - 2.0 * t_lin)
	sun_dir = (k0["sun_dir"] as Vector3).lerp(k1["sun_dir"] as Vector3, t).normalized()
	sun_color = (k0["sun"] as Color).lerp(k1["sun"] as Color, t)
	sky_ambient = (k0["sky"] as Color).lerp(k1["sky"] as Color, t)
	ground_ambient = (k0["gnd"] as Color).lerp(k1["gnd"] as Color, t)
	base_tint = (k0["tint"] as Color).lerp(k1["tint"] as Color, t)
	lamp_strength = lerpf(float(k0["lamp"]), float(k1["lamp"]), t)
	player_light_strength = lerpf(float(k0["plamp"]), float(k1["plamp"]), t)


func refresh_bindings(world_root: Node, player_node: Node2D = null) -> void:
	_world_root = world_root
	if player_node != null:
		_player_node = player_node
		_player_sprite = _player_node.get_node_or_null("Sprite") as AnimatedSprite2D
		_audio_last_walk_frame = -1
	_materials.clear()
	_water_materials.clear()
	_wind_materials.clear()
	_puddle_eligible.clear()
	_footprint_eligible.clear()
	_lamps.clear()
	_lamp_local_zs.clear()
	_lantern_glows.clear()
	_reflectors.clear()
	_footprint_actors.clear()
	_grass_actors.clear()
	_ground_height_chunks.clear()
	_overlay_node = null
	_overlay_material = null
	if _world_root != null:
		_scan_tree(_world_root, false, false)
	if _player_node != null:
		_ensure_actor_registered(_player_node)
	_bind_weather_overlay()
	_push_static_uniforms()
	_push_dynamic_uniforms()


func _bind_weather_overlay() -> void:
	_overlay_node = null
	_overlay_material = null
	if not weather_overlay_path.is_empty():
		var ov: CanvasItem = get_node_or_null(weather_overlay_path) as CanvasItem
		if ov != null:
			_overlay_node = ov
			_overlay_material = ov.material as ShaderMaterial
	var host: Node = get_parent()
	if _overlay_node == null and host != null:
		var found: CanvasItem = host.get_node_or_null("WeatherOverlay/WeatherRect") as CanvasItem
		if found != null:
			_overlay_node = found
			_overlay_material = found.material as ShaderMaterial
	_ref_vp = get_node_or_null(reflection_viewport_path) as SubViewport if not reflection_viewport_path.is_empty() else null
	_ref_cam = get_node_or_null(reflection_camera_path) as Camera2D if not reflection_camera_path.is_empty() else null
	if _ref_vp == null and host != null:
		_ref_vp = host.get_node_or_null("ReflectionViewport") as SubViewport
	if _ref_cam == null and _ref_vp != null:
		_ref_cam = _ref_vp.get_node_or_null("ReflectionCamera") as Camera2D
	if _ref_vp != null:
		var main_vp: Viewport = get_viewport()
		if main_vp != null:
			_ref_vp.world_2d = main_vp.world_2d
		_ref_vp.canvas_cull_mask = 1
		_ref_vp.transparent_bg = true
		_ref_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func register_material(mat: ShaderMaterial, allow_puddles_flag: bool = true, allow_footprints_flag: bool = true) -> void:
	if mat == null:
		return
	if not _materials.has(mat):
		_materials.append(mat)
		_puddle_eligible[mat] = allow_puddles_flag
		_footprint_eligible[mat] = allow_footprints_flag
		_apply_static_to_mat(mat)


func set_weather(state: WeatherState, immediate: bool = false) -> void:
	var target_state: WeatherState = state
	if not weather_enabled or (not allowed_weathers.is_empty() and not allowed_weathers.has(int(target_state))):
		target_state = WeatherState.CLEAR
	weather_state = target_state
	weather_system.time_scale = weather_time_scale
	weather_system.set_condition(_state_to_kind(weather_state), weather_system.condition.intensity_tier, -1, immediate)
	wind_vec = weather_system.get_effective_wind_vec()
	_push_static_uniforms()
	_push_dynamic_uniforms()
	weather_changed.emit(int(weather_state))


func set_weather_condition(
	state: WeatherState,
	intensity: WeatherCondition.IntensityTier,
	wind: int = -1,
	immediate: bool = false
) -> void:
	var target_state: WeatherState = state
	if not weather_enabled or (not allowed_weathers.is_empty() and not allowed_weathers.has(int(target_state))):
		target_state = WeatherState.CLEAR
	weather_state = target_state
	weather_system.time_scale = weather_time_scale
	weather_system.set_condition(_state_to_kind(weather_state), intensity, wind, immediate)
	wind_vec = weather_system.get_effective_wind_vec()
	_push_static_uniforms()
	_push_dynamic_uniforms()
	weather_changed.emit(int(weather_state))


func set_weather_by_name(weather_name: StringName, immediate: bool = false) -> void:
	match weather_name:
		&"rain":
			set_weather(WeatherState.RAIN, immediate)
		&"snow":
			set_weather(WeatherState.SNOW, immediate)
		&"sand":
			set_weather(WeatherState.SAND, immediate)
		_:
			set_weather(WeatherState.CLEAR, immediate)


func cycle_weather(immediate: bool = false) -> WeatherState:
	var next_idx: int = (int(weather_state) + 1) % 4
	set_weather(next_idx as WeatherState, immediate)
	return weather_state


func set_intensity_tier(tier: WeatherCondition.IntensityTier, immediate: bool = false) -> void:
	weather_system.set_intensity_tier(tier, immediate)
	_push_static_uniforms()
	_push_dynamic_uniforms()


func cycle_intensity(immediate: bool = false) -> WeatherCondition.IntensityTier:
	var next_i: int = (int(weather_system.condition.intensity_tier) + 1) % 3
	set_intensity_tier(next_i as WeatherCondition.IntensityTier, immediate)
	return weather_system.condition.intensity_tier


func set_wind_tier(tier: WeatherCondition.WindTier, immediate: bool = false) -> void:
	weather_system.set_wind_tier(tier, immediate)
	wind_vec = weather_system.get_effective_wind_vec()
	_push_static_uniforms()
	_push_dynamic_uniforms()


func cycle_wind(immediate: bool = false) -> WeatherCondition.WindTier:
	var next_w: int = (int(weather_system.condition.wind_tier) + 1) % 3
	set_wind_tier(next_w as WeatherCondition.WindTier, immediate)
	return weather_system.condition.wind_tier


func set_weather_time_scale(scale: float) -> void:
	weather_time_scale = clampf(scale, 0.25, 30.0)
	weather_system.time_scale = weather_time_scale


func step_weather_time_scale(dir: int) -> float:
	var best_idx: int = 0
	var best_diff: float = 999.0
	for i: int in range(TIME_SCALE_PRESETS.size()):
		var df: float = absf(weather_time_scale - TIME_SCALE_PRESETS[i])
		if df < best_diff:
			best_diff = df
			best_idx = i
	var next_idx: int = clampi(best_idx + dir, 0, TIME_SCALE_PRESETS.size() - 1)
	set_weather_time_scale(TIME_SCALE_PRESETS[next_idx])
	return weather_time_scale


func get_weather_state() -> WeatherState:
	return weather_state


func get_weather_name() -> StringName:
	match weather_state:
		WeatherState.RAIN:
			return &"rain"
		WeatherState.SNOW:
			return &"snow"
		WeatherState.SAND:
			return &"sand"
		_:
			return &"clear"


func get_rain_intensity() -> float:
	return weather_system.rain_wet


func get_rain_precip() -> float:
	return weather_system.rain_precip


func get_rain_puddle_amount() -> float:
	return weather_system.rain_puddle


func get_snow_amount() -> float:
	return weather_system.get_snow_amount()


func get_snow_precip() -> float:
	return weather_system.get_snow_precip()


func get_sand_amount() -> float:
	return weather_system.get_sand_amount()


func get_sand_precip() -> float:
	return weather_system.get_sand_precip()


func get_deposit_amount() -> float:
	return weather_system.deposit_amount


func get_wind_strength() -> float:
	return weather_system.wind_current


func get_wind_label() -> String:
	return weather_system.condition.get_wind_label()


func get_weather_phase_label() -> String:
	return weather_system.get_phase_label()


func _set_packed_fp_kind(slot_idx: int, shape_id: float) -> void:
	var vec_idx: int = slot_idx >> 2
	var lane: int = slot_idx & 3
	if vec_idx < 0 or vec_idx >= _packed_footprint_kinds.size():
		return
	var v: Vector4 = _packed_footprint_kinds[vec_idx]
	if lane == 0:
		v.x = shape_id
	elif lane == 1:
		v.y = shape_id
	elif lane == 2:
		v.z = shape_id
	else:
		v.w = shape_id
	_packed_footprint_kinds[vec_idx] = v


func record_footprint(
	world_pos: Vector2,
	z_px: float = -1.0,
	age_offset_sec: float = 0.0,
	fwd_dir: Vector2 = Vector2(0.0, 1.0),
	half_len_px: float = 3.2,
	half_wid_px: float = 1.65,
	shape_id: float = 0.0
) -> void:
	var use_z: float = z_px if z_px >= 0.0 else player_ground_z_px
	var born_t: float = weather_system.weather_time - maxf(age_offset_sec, 0.0)
	var dir_n: Vector2 = fwd_dir.normalized() if fwd_dir.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	_packed_footprints[_fp_head] = Vector4(roundf(world_pos.x), roundf(world_pos.y), use_z, born_t)
	_packed_footprint_dirs[_fp_head] = Vector4(dir_n.x, dir_n.y, maxf(half_len_px, 2.0), maxf(half_wid_px, 1.0))
	_set_packed_fp_kind(_fp_head, shape_id)
	_fp_head = (_fp_head + 1) % MAX_FOOTPRINTS
	_fp_count = mini(_fp_count + 1, MAX_FOOTPRINTS)


func clear_footprints() -> void:
	_fp_head = 0
	_fp_count = 0
	for entry: Dictionary in _footprint_actors:
		entry["has_last"] = false
		entry["idle_accum"] = 0.0
	for i: int in range(MAX_FOOTPRINTS):
		_packed_footprints[i] = Vector4(0.0, 0.0, 0.0, -999.0)
		if i < _packed_footprint_dirs.size():
			_packed_footprint_dirs[i] = Vector4(0.0, 1.0, 3.2, 1.65)
	for k: int in range(_packed_footprint_kinds.size()):
		_packed_footprint_kinds[k] = Vector4.ZERO


func get_footprint_actor_count() -> int:
	return _footprint_actors.size()


func sample_ground_z_px(world_pos: Vector2, fallback_z: float = 0.0) -> float:
	## Exact O(1) baked terrain height lookup across L0 / stairs / L1 / L2 from GroundLayer chunk height_tex.
	for chunk: Dictionary in _ground_height_chunks:
		var rect: Rect2 = chunk["rect"] as Rect2
		if rect.has_point(world_pos):
			var img: Image = chunk["image"] as Image
			if img != null:
				var lx: int = clampi(int(floor(world_pos.x - rect.position.x)), 0, img.get_width() - 1)
				var ly: int = clampi(int(floor(world_pos.y - rect.position.y)), 0, img.get_height() - 1)
				return float(chunk["base_z"]) + img.get_pixel(lx, ly).r * 255.0
	return fallback_z


func _actor_casts_footprints(n2: Node2D) -> bool:
	if n2 == null:
		return false
	if n2.has_meta("casts_ground_footprints"):
		return bool(n2.get_meta("casts_ground_footprints"))
	if n2 is WorldActor25D:
		return (n2 as WorldActor25D).casts_ground_footprints
	return n2 == _player_node


func _actor_casts_grass_wake(n2: Node2D) -> bool:
	if n2 == null:
		return false
	if n2.has_meta("casts_grass_wake"):
		return bool(n2.get_meta("casts_grass_wake"))
	if n2 is WorldActor25D:
		return (n2 as WorldActor25D).casts_grass_wake
	return n2 == _player_node


func _ensure_actor_registered(n2: Node2D) -> void:
	if n2 == null:
		return
	if _actor_casts_footprints(n2):
		var already_fp: bool = false
		for entry: Dictionary in _footprint_actors:
			if entry["node"] == n2:
				already_fp = true
				break
		if not already_fp:
			var stride_v: float = step_stride_px
			var foot_off_y: float = 2.0
			var prof_key: String = "biped_boot"
			var stance_hw: float = -1.0
			var toe_out_v: float = -1.0
			if n2 is WorldActor25D:
				var wa: WorldActor25D = n2 as WorldActor25D
				stride_v = wa.footprint_stride_px
				foot_off_y = wa.footprint_foot_offset_y
				prof_key = wa.footprint_track_profile
				stance_hw = wa.footprint_stance_half_width_px
				toe_out_v = wa.footprint_toe_out_rad
			if n2.has_meta("footprint_stride_px"):
				stride_v = float(n2.get_meta("footprint_stride_px"))
			if n2.has_meta("footprint_foot_offset_y"):
				foot_off_y = float(n2.get_meta("footprint_foot_offset_y"))
			if n2.has_meta("footprint_track_profile"):
				prof_key = String(n2.get_meta("footprint_track_profile")).to_lower()
			var tprof: Dictionary = TRACK_PROFILES.get(prof_key, TRACK_PROFILES["biped_boot"]) as Dictionary
			_footprint_actors.append({
				"node": n2,
				"has_last": false,
				"last_pos": n2.global_position,
				"last_dir": Vector2(0.0, 1.0),
				"step_side": 1.0,
				"idle_accum": 0.0,
				"stride_px": maxf(stride_v, 4.0),
				"foot_off_y": foot_off_y,
				"track_profile": prof_key,
				"stance_hw": stance_hw if stance_hw >= 0.0 else float(tprof.get("stance_half_width_px", 3.5)),
				"toe_out_rad": toe_out_v if toe_out_v >= 0.0 else float(tprof.get("toe_out_rad", 0.14)),
				"is_player": n2 == _player_node,
			})
	if _actor_casts_grass_wake(n2):
		var already_gr: bool = false
		for g_entry: Dictionary in _grass_actors:
			if g_entry["node"] == n2:
				already_gr = true
				break
		if not already_gr:
			_grass_actors.append({
				"node": n2,
				"last_pos": Vector2(-9999.0, -9999.0),
				"wake_timer": 0.0,
			})


func get_active_footprint_count() -> int:
	var active: int = 0
	var fade_s: float = weather_system.get_footprint_refill_sec()
	for i: int in range(_fp_count):
		var age: float = weather_system.weather_time - _packed_footprints[i].w
		if age >= -0.01 and age < fade_s:
			active += 1
	return active


func set_lamps(lamps: Array[Vector4], local_zs: Array[float] = []) -> void:
	_lamps = lamps.duplicate()
	_lamp_local_zs.clear()
	for i: int in range(_lamps.size()):
		_lamp_local_zs.append(local_zs[i] if i < local_zs.size() else lamp_default_z_px)
	_push_dynamic_uniforms()


func get_registered_material_count() -> int:
	return _materials.size()


func get_water_material_count() -> int:
	return _water_materials.size()


func get_lamp_count() -> int:
	return mini(_lamps.size(), MAX_LAMPS)


func _scan_tree(node: Node, inside_ysort: bool, inside_decals: bool) -> void:
	var n_name: String = str(node.name)
	var child_ysort: bool = inside_ysort
	var child_decals: bool = inside_decals
	if n_name == "DecalsLayer":
		child_decals = true
	if n_name == "YSortWorld" or node.has_meta("softtop_spec") or node.has_meta("v6_prop_id"):
		child_ysort = true
	if node is CanvasItem:
		var ci: CanvasItem = node as CanvasItem
		if ci is Sprite2D and (bool(ci.get_meta("world_lantern_glow", false)) or n_name.begins_with("LanternHeadGlow")):
			var glow_spr: Sprite2D = ci as Sprite2D
			var glow_parent: CanvasItem = glow_spr.get_parent() as CanvasItem
			if glow_parent != null:
				glow_spr.visibility_layer = glow_parent.visibility_layer
			if not _lantern_glows.has(glow_spr):
				_lantern_glows.append(glow_spr)
		if ci.y_sort_enabled:
			child_ysort = true
		var sm: ShaderMaterial = ci.material as ShaderMaterial
		if sm != null and sm.shader != null:
			var spath: String = sm.shader.resource_path
			if spath == MODULAR_LIT_SHADER_PATH or spath.ends_with("world_25d_modular_lit.gdshader"):
				# Puddles stay strictly on flat GroundLayer chunks (excluded from DecalsLayer props & YSortWorld buildings)
				var puddle_ok: bool = (not child_ysort) and (not child_decals)
				# Footprints work universally on ALL walkable surfaces: GroundLayer chunks, ALL flat ground decals
				# (Anchor/Compass medallions, cracks, leaves), and walkable StairArt/MouthBridge!
				var parent_name: String = str(node.get_parent().name) if node.get_parent() != null else ""
				var is_walkable_stair: bool = n_name == "MouthBridge" or parent_name.begins_with("StairArt")
				var footprint_ok: bool = (not child_ysort) or child_decals or is_walkable_stair
				if not _materials.has(sm):
					_materials.append(sm)
					_puddle_eligible[sm] = puddle_ok
					_footprint_eligible[sm] = footprint_ok
				else:
					if not puddle_ok:
						_puddle_eligible[sm] = false
					if footprint_ok:
						_footprint_eligible[sm] = true
				# Cache flat/terrain GroundLayer chunk height_tex images for O(1) multi-elevation footprint Z lookup
				if puddle_ok and ci is Sprite2D:
					var g_spr: Sprite2D = ci as Sprite2D
					var h_tex: Texture2D = sm.get_shader_parameter("height_tex") as Texture2D
					var g_tex: Texture2D = g_spr.texture
					if h_tex != null and g_tex != null:
						var h_img: Image = h_tex.get_image()
						if h_img != null:
							var sz: Vector2 = g_tex.get_size()
							var tl: Vector2 = g_spr.global_position + g_spr.offset
							if g_spr.centered:
								tl -= sz * 0.5
							var bz_v: Variant = sm.get_shader_parameter("base_z_px")
							var bz: float = float(bz_v) if (bz_v is float or bz_v is int) else 0.0
							_ground_height_chunks.append({
								"rect": Rect2(tl, sz),
								"base_z": bz,
								"image": h_img,
							})
			elif spath == WATER_SHADER_PATH or spath.ends_with("harbor_twilight_water.gdshader"):
				if not _water_materials.has(sm):
					_water_materials.append(sm)
			elif spath == WIND_ELASTIC_SHADER_PATH or spath.ends_with("world_v5_elastic_clean_lit.gdshader"):
				if not _wind_materials.has(sm):
					_wind_materials.append(sm)
			elif spath == WEATHER_OVERLAY_SHADER_PATH or spath.ends_with("world_weather_overlay.gdshader"):
				_overlay_node = ci
				_overlay_material = sm
	if node is Node2D:
		var n2: Node2D = node as Node2D
		var nm: String = str(n2.name)
		if _actor_casts_footprints(n2) or _actor_casts_grass_wake(n2):
			_ensure_actor_registered(n2)
		if n2.has_meta("softtop_spec") and n2.visible:
			var spr_node: Node = n2.get_node_or_null("Sprite")
			var half_w: float = 64.0
			var reach_y: float = 160.0
			var cx: float = n2.global_position.x
			var base_y: float = n2.global_position.y
			var tex_ref: Texture2D = null
			var off_ref: Vector2 = Vector2.ZERO
			if spr_node is Sprite2D:
				var spr: Sprite2D = spr_node as Sprite2D
				tex_ref = spr.texture
				off_ref = spr.offset
			elif spr_node is MeshInstance2D:
				var mi: MeshInstance2D = spr_node as MeshInstance2D
				tex_ref = mi.texture
				var off_v: Variant = mi.get("sprite_offset")
				if off_v is Vector2:
					off_ref = off_v as Vector2
			if tex_ref != null:
				var tsz: Vector2 = tex_ref.get_size()
				var left_x: float = n2.global_position.x + off_ref.x
				var right_x: float = left_x + tsz.x
				cx = (left_x + right_x) * 0.5
				half_w = maxf((right_x - left_x) * 0.5, 24.0)
				var top_y: float = n2.global_position.y + off_ref.y
				var vis_h: float = maxf(base_y - top_y, tsz.y * 0.65)
				reach_y = clampf(vis_h / 1.38 + 8.0, 48.0, 220.0)
			_reflectors.append(Vector4(cx, half_w, base_y, reach_y))
		var is_lamp: bool = false
		if bool(n2.get_meta("world_lantern_glow", false)) or nm.begins_with("LanternHeadGlow"):
			is_lamp = false
		elif n2.has_meta("world_lantern"):
			is_lamp = bool(n2.get_meta("world_lantern", false))
		elif not (n2 is Sprite2D):
			is_lamp = (
				nm.begins_with("Streetlamp")
				or nm.begins_with("DockLantern")
				or nm.begins_with("Lantern")
				or nm.begins_with("HarborLamp")
				or nm.begins_with("StoneBrazier")
			)
		if is_lamp and n2.visible:
			var rad: float = float(n2.get_meta("light_radius", lamp_default_radius))
			var elev_lvl: int = int(n2.get_meta("elevation_level", 0))
			var base_z: float = float(n2.get_meta("light_base_z_px", float(elev_lvl) * 96.0))
			var local_z: float = float(n2.get_meta("light_z_px", lamp_default_z_px))
			var light_off: Vector2 = Vector2.ZERO
			var off_meta: Variant = n2.get_meta("light_offset_px", Vector2.ZERO)
			if off_meta is Vector2:
				light_off = off_meta as Vector2
			# Exact 2.5D projection compensation: node global_position is the foot on base_z;
			# light_offset_px shifts the emitter horizontally (e.g. cantilevered arm +27.5px);
			# the lantern globe is local_z pixels above its ground point -> screen_y = foot_y + off.y - 0.903 * local_z!
			var total_z: float = base_z + local_z
			var globe_sp_x: float = n2.global_position.x + light_off.x
			var globe_sp_y: float = n2.global_position.y + light_off.y - 0.903 * local_z
			_lamps.append(Vector4(globe_sp_x, globe_sp_y, total_z, rad))
			_lamp_local_zs.append(local_z)
	for ch: Node in node.get_children():
		_scan_tree(ch, child_ysort, child_decals)


func _process(delta: float) -> void:
	if _materials.is_empty() and _water_materials.is_empty() and _overlay_material == null:
		return
	_last_delta = delta
	_elapsed += delta
	if time_cycle_enabled:
		time_of_day_hours = fposmod(time_of_day_hours + delta * time_cycle_speed, 24.0)
		use_time_of_day_override = true
		_apply_diurnal_hour(time_of_day_hours)
	weather_system.time_scale = weather_time_scale
	weather_system.step(delta)
	wind_vec = weather_system.get_effective_wind_vec()
	footprint_fade_sec = weather_system.get_footprint_refill_sec()
	_update_player_footprints(delta)
	_update_surface_footsteps()
	_update_weather_ambience()
	_update_grass_wakes(delta)
	_push_static_uniforms()
	_push_dynamic_uniforms()


func resolve_surface_audio_at(world_pos: Vector2) -> Dictionary:
	return surface_audio_resolver.resolve_footstep_acoustic(world_pos, weather_system, weather_enabled)


func get_weather_ambience_targets() -> Dictionary:
	return surface_audio_resolver.compute_weather_ambience_levels(weather_system, weather_enabled)


func _update_surface_footsteps() -> void:
	if not enable_surface_footsteps or _player_node == null:
		return
	# Strictly obey Port Noctis Combat Signal Budget: exploration/hub plays footsteps, combat arenas stay silent!
	var is_hub: bool = bool(_player_node.get("hub_mode"))
	if not is_hub:
		_audio_has_last_step = false
		_audio_last_walk_frame = -1
		return
	var cur_pos: Vector2 = _player_node.global_position
	if not _audio_has_last_step:
		_audio_last_step_pos = cur_pos
		_audio_last_frame_pos = cur_pos
		_audio_has_last_step = true
		return
	var frame_moved: float = cur_pos.distance_to(_audio_last_frame_pos)
	_audio_last_frame_pos = cur_pos
	# Teleport / scene-spawn jump guard
	if frame_moved > 96.0:
		_audio_last_step_pos = cur_pos
		_audio_last_walk_frame = -1
		return

	# Primary mode: 1:1 lock to Yao's real 8-frame @ 10 FPS walk animation foot-plant frames (0 & 4 = 0.40s/step)!
	if _player_sprite == null:
		_player_sprite = _player_node.get_node_or_null("Sprite") as AnimatedSprite2D
	if _player_sprite != null and _player_sprite.is_playing():
		var anim_name: String = String(_player_sprite.animation)
		if anim_name.begins_with("walk"):
			var f_idx: int = _player_sprite.frame
			if f_idx != _audio_last_walk_frame:
				_audio_last_walk_frame = f_idx
				if (f_idx == 0 or f_idx == 4) and frame_moved > 0.25:
					_audio_last_step_pos = cur_pos
					_emit_surface_footstep_at(cur_pos)
			return
		else:
			_audio_last_walk_frame = -1
			_audio_last_step_pos = cur_pos
			return

	# Fallback distance-stride mode (for headless tests / non-animated actors)
	var dist: float = cur_pos.distance_to(_audio_last_step_pos)
	if dist > 96.0:
		_audio_last_step_pos = cur_pos
		return
	if dist < maxf(footstep_stride_px, 16.0):
		return
	_audio_last_step_pos = cur_pos
	_emit_surface_footstep_at(cur_pos)


func _emit_surface_footstep_at(actor_pos: Vector2) -> void:
	_audio_step_parity = 1 - _audio_step_parity
	var foot_pos: Vector2 = actor_pos + Vector2(0.0, 2.0)
	var info: Dictionary = resolve_surface_audio_at(foot_pos)
	last_footstep_info = info
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_surface_footstep"):
		am.call(
			"play_surface_footstep",
			info.get("material", &"stone") as StringName,
			float(info.get("volume_db", -14.0)),
			float(info.get("pitch_base", 1.0)),
			_audio_step_parity
		)


func _update_weather_ambience() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("set_weather_ambience_levels"):
		return
	if not enable_weather_ambience or not weather_enabled:
		am.call("set_weather_ambience_levels", 0.0, 0.0, 0.0, false)
		return
	var lvls: Dictionary = get_weather_ambience_targets()
	am.call(
		"set_weather_ambience_levels",
		float(lvls.get("rain", 0.0)),
		float(lvls.get("wind", 0.0)),
		float(lvls.get("sand", 0.0)),
		true
	)


func _update_grass_wakes(delta: float) -> void:
	if _wind_materials.is_empty():
		return
	for w: Dictionary in _grass_wakes:
		if bool(w["active"]):
			w["age"] = float(w["age"]) + delta
			if float(w["age"]) > 2.4:
				w["active"] = false
	if _player_node != null:
		var cur_p: Vector2 = _player_node.global_position
		if _grass_last_pos.x < -5000.0:
			_grass_last_pos = cur_p
		var raw_vel: Vector2 = (cur_p - _grass_last_pos) / maxf(delta, 0.001)
		_grass_smooth_vel = _grass_smooth_vel.lerp(raw_vel, clampf(delta * 10.0, 0.0, 1.0))
		_grass_last_pos = cur_p
	for g_entry: Dictionary in _grass_actors:
		var actor: Node2D = g_entry["node"] as Node2D
		if actor == null or not is_instance_valid(actor) or not actor.visible:
			continue
		var ap: Vector2 = actor.global_position
		var lp: Vector2 = g_entry["last_pos"] as Vector2
		if lp.x < -5000.0 or ap.distance_to(lp) > 96.0:
			g_entry["last_pos"] = ap
			continue
		var a_spd: float = ap.distance_to(lp) / maxf(delta, 0.001)
		g_entry["last_pos"] = ap
		var wt: float = float(g_entry["wake_timer"]) + delta
		if a_spd > 18.0 and wt >= 0.18:
			wt = 0.0
			var slot: Dictionary = _grass_wakes[_grass_wake_cursor]
			slot["pos"] = ap
			slot["age"] = 0.0
			slot["active"] = true
			_grass_wake_cursor = (_grass_wake_cursor + 1) % _grass_wakes.size()
		g_entry["wake_timer"] = wt


func get_reflection_viewport() -> SubViewport:
	return _ref_vp


func set_reflection_source_active(source_id: StringName, active: bool) -> void:
	## Reference-counted shared ReflectionViewport demand hook (e.g., `&"open_water"` from PixelWaterController).
	reflection_sync.set_source_active(source_id, active)


func set_reflection_quality(tier: PlanarReflectionSync.QualityTier) -> void:
	reflection_sync.quality_tier = tier


func get_atmosphere_snapshot() -> Dictionary:
	## Read-only snapshot consumed by decoupled controllers (e.g. PixelWaterController) without God-Class coupling.
	if _last_snapshot.is_empty():
		var atmo: Dictionary = _compute_effective_atmosphere()
		var eff_wind_str: float = weather_system.wind_current
		var sky_v: Vector3 = atmo["sky"] as Vector3
		var sky_refl := Vector3(
			clampf(sky_v.x * 0.72 + 0.08, 0.14, 0.72),
			clampf(sky_v.y * 0.86 + 0.12, 0.22, 0.84),
			clampf(sky_v.z * 1.04 + 0.16, 0.34, 0.96)
		)
		if sky_reflect_override_enabled:
			sky_refl = Vector3(sky_reflect_override_color.r, sky_reflect_override_color.g, sky_reflect_override_color.b)
		return {
			"sun_dir": sun_dir,
			"sun_color": atmo["sun"] as Vector3,
			"sky_ambient": sky_v,
			"ground_ambient": atmo["gnd"] as Vector3,
			"base_tint": atmo["tint"] as Vector3,
			"sky_reflect_tint": sky_refl,
			"wind_time": weather_system.weather_time,
			"wind_strength": eff_wind_str,
			"wind_advect_speed": lerpf(48.0, 220.0, eff_wind_str),
			"wind_row_v": 0.875 if eff_wind_str > 0.72 else (0.375 if eff_wind_str > 0.20 else 0.125),
			"rain_intensity": weather_system.rain_precip,
			"rain_puddle": weather_system.rain_puddle,
			"snow_amount": weather_system.get_snow_amount(),
			"sand_amount": weather_system.get_sand_amount(),
			"view_world_rect": reflection_sync.last_view_rect,
			"ref_world_rect": reflection_sync.last_ref_rect,
			"reflection_tex": _ref_vp.get_texture() if _ref_vp != null else null,
			"player_world_pos": _player_node.global_position if _player_node != null else Vector2.ZERO,
			"last_footstep_info": last_footstep_info,
		}
	return _last_snapshot


func export_transition_state() -> Dictionary:
	## Export lighting + outdoor weather state across Region A <-> Region B portals.
	if not weather_enabled and not _saved_outdoor_transition.is_empty():
		return _saved_outdoor_transition.duplicate(true)
	return {
		"preset_id": String(preset_id),
		"time_of_day_hours": time_of_day_hours,
		"use_time_of_day_override": use_time_of_day_override,
		"time_cycle_enabled": time_cycle_enabled,
		"weather_state": int(weather_state),
		"intensity_tier": int(weather_system.condition.intensity_tier),
		"wind_tier": int(weather_system.condition.wind_tier),
		"weather_time_scale": weather_time_scale,
		"rain_precip": weather_system.rain_precip,
		"rain_wet": weather_system.rain_wet,
		"rain_puddle": weather_system.rain_puddle,
		"deposit_amount": weather_system.deposit_amount,
		"deposit_precip": weather_system.deposit_precip,
	}


func import_transition_state(state: Dictionary) -> void:
	## Restore cross-portal weather/lighting seamlessly (outdoor->outdoor stays continuous; outdoor->indoor mutes & preserves!).
	if state.is_empty():
		return
	_saved_outdoor_transition = state.duplicate(true)
	var pid_str: String = str(state.get("preset_id", ""))
	if not pid_str.is_empty():
		apply_preset(StringName(pid_str))
	use_time_of_day_override = bool(state.get("use_time_of_day_override", false))
	time_cycle_enabled = bool(state.get("time_cycle_enabled", false))
	time_of_day_hours = fposmod(float(state.get("time_of_day_hours", _preset_default_hour(preset_id))), 24.0)
	if use_time_of_day_override:
		_apply_diurnal_hour(time_of_day_hours)
	weather_time_scale = float(state.get("weather_time_scale", weather_time_scale))
	weather_system.time_scale = weather_time_scale
	if not weather_enabled:
		set_weather_condition(WeatherState.CLEAR, WeatherCondition.IntensityTier.MEDIUM, WeatherCondition.WindTier.CALM, true)
		return
	var req_ws: int = int(state.get("weather_state", int(weather_state)))
	var clamped_ws: int = req_ws if allowed_weathers.has(req_ws) else (int(allowed_weathers[0]) if not allowed_weathers.is_empty() else int(WeatherState.CLEAR))
	var itier: WeatherCondition.IntensityTier = int(state.get("intensity_tier", int(WeatherCondition.IntensityTier.MEDIUM))) as WeatherCondition.IntensityTier
	var wtier: WeatherCondition.WindTier = int(state.get("wind_tier", int(WeatherCondition.WindTier.BREEZE))) as WeatherCondition.WindTier
	set_weather_condition(clamped_ws as WeatherState, itier, wtier, true)
	if clamped_ws == req_ws:
		weather_system.rain_precip = float(state.get("rain_precip", weather_system.rain_precip))
		weather_system.rain_wet = float(state.get("rain_wet", weather_system.rain_wet))
		weather_system.rain_puddle = float(state.get("rain_puddle", weather_system.rain_puddle))
		weather_system.deposit_amount = float(state.get("deposit_amount", weather_system.deposit_amount))
		weather_system.deposit_precip = float(state.get("deposit_precip", weather_system.deposit_precip))
		_push_static_uniforms()
		_push_dynamic_uniforms()


func get_wind_material_count() -> int:
	return _wind_materials.size()


func get_reflector_count() -> int:
	return _reflectors.size()


func _update_player_footprints(delta: float) -> void:
	# Attribute-driven multi-actor footprint & puddle-wake emitter (Player, patrolling HubNpc, any grounded WorldActor25D).
	if _player_node != null and not _ground_height_chunks.is_empty():
		var sampled_pz: float = sample_ground_z_px(_player_node.global_position, player_ground_z_px)
		player_ground_z_px = sampled_pz
		_player_node.set_meta("elevation_level", maxi(0, int(roundf(sampled_pz / 96.0))))
	var has_active_ground_fx: bool = weather_system.deposit_amount > 0.20 or weather_system.rain_puddle > 0.08 or weather_system.rain_wet > 0.25
	for entry: Dictionary in _footprint_actors:
		var actor: Node2D = entry["node"] as Node2D
		if actor == null or not is_instance_valid(actor) or not actor.visible:
			entry["has_last"] = false
			continue
		var cur_pos: Vector2 = actor.global_position
		if not has_active_ground_fx:
			entry["last_pos"] = cur_pos
			entry["has_last"] = true
			entry["idle_accum"] = 0.0
			continue
		if not bool(entry["has_last"]):
			entry["last_pos"] = cur_pos
			entry["has_last"] = true
			continue
		var last_pos: Vector2 = entry["last_pos"] as Vector2
		var delta_v: Vector2 = cur_pos - last_pos
		var dist: float = delta_v.length()
		if dist > 96.0:
			entry["last_pos"] = cur_pos
			entry["idle_accum"] = 0.0
			continue
		var is_pl: bool = bool(entry["is_player"])
		var fallback_z: float = player_ground_z_px if is_pl else float(actor.get_meta("elevation_level", 0)) * 96.0
		var actor_z: float = sample_ground_z_px(cur_pos, fallback_z)
		var foot_off_y: float = float(entry["foot_off_y"])
		var stride_v: float = maxf(float(entry["stride_px"]), 4.0)
		if dist >= stride_v:
			var dir: Vector2 = delta_v / dist
			var perp := Vector2(-dir.y, dir.x)
			var prof_key: String = String(entry.get("track_profile", "biped_boot"))
			var tprof: Dictionary = TRACK_PROFILES.get(prof_key, TRACK_PROFILES["biped_boot"]) as Dictionary
			var stance_hw: float = float(entry.get("stance_hw", tprof.get("stance_half_width_px", 3.5)))
			var toe_out: float = float(entry.get("toe_out_rad", tprof.get("toe_out_rad", 0.14)))
			var half_len: float = float(tprof.get("half_len_px", 3.2))
			var half_wid: float = float(tprof.get("half_wid_px", 1.65))
			var shape_id: float = float(tprof.get("shape_id", 0.0))
			var base_foot: Vector2 = cur_pos + Vector2(0.0, foot_off_y)
			if bool(tprof.get("dual_simultaneous", false)):
				record_footprint(base_foot - perp * stance_hw, actor_z, 0.0, dir.rotated(-toe_out), half_len, half_wid, shape_id)
				record_footprint(base_foot + perp * stance_hw, actor_z, 0.0, dir.rotated(toe_out), half_len, half_wid, shape_id)
			elif bool(tprof.get("alternating", true)):
				var side: float = float(entry["step_side"])
				var foot_pos: Vector2 = base_foot + perp * (side * stance_hw)
				entry["step_side"] = -side
				record_footprint(foot_pos, actor_z, 0.0, dir.rotated(side * toe_out), half_len, half_wid, shape_id)
			else:
				record_footprint(base_foot, actor_z, 0.0, dir, half_len, half_wid, shape_id)
			entry["last_dir"] = dir
			entry["last_pos"] = cur_pos
			entry["idle_accum"] = 0.0
		elif is_pl and weather_system.rain_puddle > 0.12:
			var acc: float = float(entry["idle_accum"]) + delta
			if acc >= 0.85:
				acc = 0.0
				var last_d: Vector2 = entry.get("last_dir", Vector2(0.0, 1.0)) as Vector2
				record_footprint(cur_pos + Vector2(0.0, foot_off_y), actor_z, 0.16, last_d, 3.2, 1.65, 0.0)
			entry["idle_accum"] = acc


func _compute_effective_atmosphere() -> Dictionary:
	var r: float = clampf(maxf(weather_system.rain_precip * 0.85, weather_system.rain_wet), 0.0, 1.0)
	var s: float = clampf(maxf(weather_system.get_snow_precip() * 0.65, weather_system.get_snow_amount()), 0.0, 1.0)
	var d: float = clampf(maxf(weather_system.get_sand_precip() * 0.85, weather_system.get_sand_amount() * 0.75), 0.0, 1.0)
	var eff_sun := Vector3(sun_color.r, sun_color.g, sun_color.b)
	var eff_sky := Vector3(sky_ambient.r, sky_ambient.g, sky_ambient.b)
	var eff_gnd := Vector3(ground_ambient.r, ground_ambient.g, ground_ambient.b)
	var eff_tint := Vector3(base_tint.r, base_tint.g, base_tint.b)
	var lamp_mul: float = 1.0
	var player_mul: float = 1.0

	if r > 0.001:
		eff_sun *= lerpf(1.0, 0.62, r)
		eff_sky *= Vector3(lerpf(1.0, 0.90, r), lerpf(1.0, 0.94, r), lerpf(1.0, 1.02, r))
		eff_gnd *= Vector3(lerpf(1.0, 0.88, r), lerpf(1.0, 0.93, r), lerpf(1.0, 1.02, r))
		eff_tint *= Vector3(lerpf(1.0, 0.94, r), lerpf(1.0, 0.96, r), lerpf(1.0, 1.00, r))
		lamp_mul += 0.26 * r
		player_mul += 0.20 * r

	if s > 0.001:
		eff_sun *= Vector3(lerpf(1.0, 0.90, s), lerpf(1.0, 0.93, s), lerpf(1.0, 0.98, s))
		eff_sky *= Vector3(lerpf(1.0, 0.96, s), lerpf(1.0, 0.99, s), lerpf(1.0, 1.03, s))
		eff_gnd *= Vector3(lerpf(1.0, 0.93, s), lerpf(1.0, 0.97, s), lerpf(1.0, 1.03, s))
		eff_tint *= Vector3(lerpf(1.0, 0.98, s), lerpf(1.0, 0.99, s), lerpf(1.0, 1.01, s))
		lamp_mul += 0.14 * s
		player_mul += 0.12 * s

	if d > 0.001:
		# Dusty warm desert-amber haze during Sandstorm
		eff_sun *= Vector3(lerpf(1.0, 1.06, d), lerpf(1.0, 0.94, d), lerpf(1.0, 0.72, d))
		eff_sky *= Vector3(lerpf(1.0, 1.08, d), lerpf(1.0, 0.96, d), lerpf(1.0, 0.76, d))
		eff_gnd *= Vector3(lerpf(1.0, 1.04, d), lerpf(1.0, 0.94, d), lerpf(1.0, 0.78, d))
		eff_tint *= Vector3(lerpf(1.0, 1.03, d), lerpf(1.0, 0.97, d), lerpf(1.0, 0.86, d))
		lamp_mul += 0.12 * d

	if unlit_preview_mode:
		return {
			"sun": Vector3.ZERO,
			"sky": Vector3.ONE,
			"gnd": Vector3.ONE,
			"tint": Vector3.ONE,
			"lamp_mul": 0.0,
			"player_mul": 0.0,
		}

	return {
		"sun": eff_sun,
		"sky": eff_sky,
		"gnd": eff_gnd,
		"tint": eff_tint,
		"lamp_mul": lamp_mul,
		"player_mul": player_mul,
	}


func _push_static_uniforms() -> void:
	var atmo: Dictionary = _compute_effective_atmosphere()
	for sm: ShaderMaterial in _materials:
		if sm != null:
			_apply_static_to_mat(sm, atmo)


func _apply_static_to_mat(sm: ShaderMaterial, atmo: Dictionary = {}) -> void:
	var a: Dictionary = atmo if not atmo.is_empty() else _compute_effective_atmosphere()
	sm.set_shader_parameter("sun_dir", sun_dir)
	sm.set_shader_parameter("sun_color", a["sun"] as Vector3)
	sm.set_shader_parameter("sky_ambient", a["sky"] as Vector3)
	sm.set_shader_parameter("ground_ambient", a["gnd"] as Vector3)
	sm.set_shader_parameter("base_tint", a["tint"] as Vector3)
	sm.set_shader_parameter("player_light_radius", player_light_radius)
	sm.set_shader_parameter("player_light_color", player_light_color)
	sm.set_shader_parameter("lamp_color", lamp_color)
	sm.set_shader_parameter("wind_vec", wind_vec)
	sm.set_shader_parameter("allow_puddles", 1.0 if bool(_puddle_eligible.get(sm, true)) else 0.0)
	if _puddle_mask_tex != null:
		sm.set_shader_parameter("puddle_mask_tex", _puddle_mask_tex)
		sm.set_shader_parameter("use_puddle_mask_tex", 1.0)
	if _snow_drift_tex != null:
		sm.set_shader_parameter("snow_drift_mask_tex", _snow_drift_tex)
		sm.set_shader_parameter("use_snow_drift_tex", 1.0)


func _push_dynamic_uniforms() -> void:
	var focus_pos: Vector2 = _player_node.global_position if _player_node != null else Vector2(640.0, 360.0)
	var p_base_z: float = player_ground_z_px if _player_node != null else 0.0
	var p_local_z: float = player_light_z_px
	var p_screen: Vector3 = Vector3(focus_pos.x, focus_pos.y - 0.903 * p_local_z, p_base_z + p_local_z)
	var flicker: float = (0.96 + 0.04 * sin(_elapsed * 2.8)) if enable_flicker else 1.0
	var active_count: int = mini(_lamps.size(), MAX_LAMPS)

	# Select up to MAX_LAMPS nearest lamps to focus_pos (zero allocation when <= MAX_LAMPS)
	if _lamps.size() <= MAX_LAMPS:
		for i: int in range(MAX_LAMPS):
			_packed_lamps[i] = _lamps[i] if i < active_count else Vector4.ZERO
			_packed_lamp_local_z[i] = _lamp_local_zs[i] if (i < active_count and i < _lamp_local_zs.size()) else lamp_default_z_px
	else:
		var indexed: Array[Dictionary] = []
		for i: int in range(_lamps.size()):
			var lv: Vector4 = _lamps[i]
			var lz: float = _lamp_local_zs[i] if i < _lamp_local_zs.size() else lamp_default_z_px
			var dx: float = lv.x - focus_pos.x
			var dy: float = lv.y - focus_pos.y
			indexed.append({"d2": dx * dx + dy * dy, "v": lv, "lz": lz})
		indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d2"]) < float(b["d2"]))
		for i: int in range(MAX_LAMPS):
			_packed_lamps[i] = indexed[i]["v"] as Vector4
			_packed_lamp_local_z[i] = float(indexed[i]["lz"])

	var prof: WeatherDepositProfile = weather_system.active_deposit if weather_system.active_deposit != null else weather_system.snow_profile
	var eff_wind_vec: Vector2 = weather_system.get_effective_wind_vec()
	var eff_wind_str: float = weather_system.wind_current
	var eff_fp_fade: float = weather_system.get_footprint_refill_sec()
	var dep_crest := Vector3(prof.crest_color.r, prof.crest_color.g, prof.crest_color.b)
	var dep_mid := Vector3(prof.mid_color.r, prof.mid_color.g, prof.mid_color.b)
	var dep_trough := Vector3(prof.trough_color.r, prof.trough_color.g, prof.trough_color.b)
	var dep_bevel := Vector3(prof.bevel_color.r, prof.bevel_color.g, prof.bevel_color.b)

	var atmo: Dictionary = _compute_effective_atmosphere()
	var eff_lamp_str: float = lamp_strength * float(atmo["lamp_mul"]) * flicker
	var eff_player_str: float = player_light_strength * float(atmo["player_mul"]) * (0.97 + 0.03 * sin(_elapsed * 3.5) if enable_flicker else 1.0)

	# DPI/Retina-invariant 1:1 equal-ratio ReflectionViewport sync via shared PlanarReflectionSync
	# (enabled ONLY when rain puddles OR open water demand it -> 0 cost when dry on land!)
	reflection_sync.set_source_active(&"rain_puddles", weather_system.rain_puddle > 0.01)
	var main_vp_sync: Viewport = get_viewport()
	var sync_res: Dictionary = reflection_sync.sync(
		main_vp_sync,
		_ref_vp,
		_ref_cam,
		null,
		reflection_sync.is_any_source_active(),
		_last_delta
	)
	_last_ref_rect = sync_res["ref_rect"] as Vector4
	var ref_tex: Texture2D = sync_res["ref_tex"] as Texture2D
	var use_refl: float = 1.0 if bool(sync_res["active"]) and weather_system.rain_puddle > 0.01 else 0.0

	var sky_v_refl: Vector3 = atmo["sky"] as Vector3
	var sun_v_refl: Vector3 = atmo["sun"] as Vector3
	var tint_v_refl: Vector3 = atmo["tint"] as Vector3
	var atmo_luma: float = clampf((sky_v_refl.x * 0.299 + sky_v_refl.y * 0.587 + sky_v_refl.z * 0.114) + (sun_v_refl.x * 0.299 + sun_v_refl.y * 0.587 + sun_v_refl.z * 0.114) * 0.7, 0.0, 1.4)
	var night_desat: float = clampf((0.68 - atmo_luma) / 0.30, 0.0, 1.0) * 0.34
	var tint_m_w: float = tint_v_refl.x * 0.299 + tint_v_refl.y * 0.587 + tint_v_refl.z * 0.114
	var water_base_tint: Vector3 = tint_v_refl.lerp(Vector3(tint_m_w * 0.86, tint_m_w * 0.94, tint_m_w * 1.02), night_desat)
	var sky_m_w: float = sky_v_refl.x * 0.299 + sky_v_refl.y * 0.587 + sky_v_refl.z * 0.114
	var water_sky_amb: Vector3 = sky_v_refl.lerp(Vector3(sky_m_w * 0.88, sky_m_w * 0.96, sky_m_w * 1.06), night_desat)
	var sky_refl_tint := Vector3(
		clampf(water_sky_amb.x * 0.72 + 0.08, 0.14, 0.72),
		clampf(water_sky_amb.y * 0.86 + 0.12, 0.22, 0.84),
		clampf(water_sky_amb.z * 1.04 + 0.16, 0.34, 0.96)
	)
	if sky_reflect_override_enabled:
		var luma_scale: float = clampf(atmo_luma / 0.95, 0.28, 1.12)
		sky_refl_tint = Vector3(
			clampf(sky_reflect_override_color.r * luma_scale, 0.10, 0.86),
			clampf(sky_reflect_override_color.g * luma_scale, 0.12, 0.88),
			clampf(sky_reflect_override_color.b * luma_scale, 0.12, 0.88)
		)

	# Pack up to MAX_REFLECTORS nearest YSortWorld building/tree/prop planes (cx, half_w, base_y, reach_y)
	var refl_count: int = mini(_reflectors.size(), MAX_REFLECTORS)
	if _reflectors.size() <= MAX_REFLECTORS:
		for i: int in range(MAX_REFLECTORS):
			_packed_reflectors[i] = _reflectors[i] if i < refl_count else Vector4.ZERO
	else:
		var r_idx: Array[Dictionary] = []
		for i: int in range(_reflectors.size()):
			var rv: Vector4 = _reflectors[i]
			var rdx: float = rv.x - focus_pos.x
			var rdy: float = rv.z - focus_pos.y
			r_idx.append({"d2": rdx * rdx + rdy * rdy, "v": rv})
		r_idx.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d2"]) < float(b["d2"]))
		for i: int in range(MAX_REFLECTORS):
			_packed_reflectors[i] = r_idx[i]["v"] as Vector4

	for sm: ShaderMaterial in _materials:
		if sm == null:
			continue
		sm.set_shader_parameter("player_light_screen", p_screen)
		sm.set_shader_parameter("player_light_strength", eff_player_str)
		sm.set_shader_parameter("lamp_count", active_count)
		sm.set_shader_parameter("lamp_lights", _packed_lamps)
		sm.set_shader_parameter("lamp_local_z", _packed_lamp_local_z)
		sm.set_shader_parameter("lamp_strength", eff_lamp_str)
		sm.set_shader_parameter("weather_rain", weather_system.rain_wet)
		sm.set_shader_parameter("weather_rain_puddle", weather_system.rain_puddle)
		sm.set_shader_parameter("weather_rain_precip", weather_system.rain_precip)
		sm.set_shader_parameter("rain_wet_darken", rain_wet_darken_floor)
		sm.set_shader_parameter("weather_snow", weather_system.get_snow_amount())
		sm.set_shader_parameter("weather_snow_precip", weather_system.get_snow_precip())
		sm.set_shader_parameter("deposit_amount", weather_system.deposit_amount)
		sm.set_shader_parameter("deposit_crest_col", dep_crest)
		sm.set_shader_parameter("deposit_mid_col", dep_mid)
		sm.set_shader_parameter("deposit_trough_col", dep_trough)
		sm.set_shader_parameter("deposit_bevel_col", dep_bevel)
		sm.set_shader_parameter("deposit_adhesion", prof.adhesion)
		sm.set_shader_parameter("deposit_wind_bias", prof.wind_bias)
		sm.set_shader_parameter("deposit_thermal_melt", prof.thermal_melt_rate)
		sm.set_shader_parameter("deposit_cool_desat", prof.cool_desat)
		sm.set_shader_parameter("deposit_sparkle", prof.sparkle_strength)
		sm.set_shader_parameter("deposit_edge_shadow", prof.edge_shadow_strength)
		sm.set_shader_parameter("rain_pattern_offset", weather_system.rain_pattern_offset)
		sm.set_shader_parameter("rain_pattern_scale", weather_system.rain_pattern_scale)
		sm.set_shader_parameter("deposit_pattern_offset", weather_system.deposit_pattern_offset)
		sm.set_shader_parameter("deposit_pattern_scale", weather_system.deposit_pattern_scale)
		sm.set_shader_parameter("wind_vec", eff_wind_vec)
		sm.set_shader_parameter("wind_strength", eff_wind_str)
		sm.set_shader_parameter("footprint_fade_sec", eff_fp_fade)
		sm.set_shader_parameter("weather_time", weather_system.weather_time)
		sm.set_shader_parameter("sky_reflect_tint", sky_refl_tint)
		sm.set_shader_parameter("player_world_pos", focus_pos)
		if bool(_footprint_eligible.get(sm, false)):
			sm.set_shader_parameter("footprint_count", _fp_count)
			sm.set_shader_parameter("snow_footprints", _packed_footprints)
			sm.set_shader_parameter("snow_footprint_dirs", _packed_footprint_dirs)
			sm.set_shader_parameter("snow_footprint_kinds", _packed_footprint_kinds)
		else:
			sm.set_shader_parameter("footprint_count", 0)
		if bool(_puddle_eligible.get(sm, true)):
			sm.set_shader_parameter("use_reflection_tex", use_refl)
			sm.set_shader_parameter("ref_world_rect", _last_ref_rect)
			sm.set_shader_parameter("reflector_count", refl_count)
			sm.set_shader_parameter("reflector_planes", _packed_reflectors)
			if ref_tex != null:
				sm.set_shader_parameter("reflection_tex", ref_tex)
		else:
			sm.set_shader_parameter("use_reflection_tex", 0.0)
			sm.set_shader_parameter("reflector_count", 0)

	# Drive scene-first additive LanternHeadGlow halos directly on each lantern's glass emitter
	if not _lantern_glows.is_empty():
		var base_glow_a: float = clampf((eff_lamp_str - 0.08) * 1.12, 0.0, 0.86)
		for gi: int in range(_lantern_glows.size()):
			var gs: Sprite2D = _lantern_glows[gi]
			if not is_instance_valid(gs):
				continue
			var phase_flk: float = (0.94 + 0.06 * sin(_elapsed * 3.1 + float(gi) * 1.73)) if enable_flicker else 1.0
			var ga: float = clampf(base_glow_a * phase_flk, 0.0, 0.88)
			gs.visible = ga > 0.02
			gs.modulate = Color(1.0, 0.84, 0.44, ga)

	# Drive V5.1 physics wind-swaying native grass & vegetation materials with unified wind + lighting + weather + player wakes!
	if not _wind_materials.is_empty():
		var w_active: float = 1.0 if eff_wind_str > 0.02 or _grass_smooth_vel.length() > 10.0 else 0.0
		var w_str_grass: float = lerpf(0.0, 1.18, eff_wind_str)
		var w_spd_grass: float = lerpf(48.0, 240.0, eff_wind_str)
		var w_row_v: float = 0.875 if eff_wind_str > 0.72 else (0.375 if eff_wind_str > 0.20 else 0.125)
		var w_dir_x: float = -1.0 if eff_wind_vec.x <= 0.0 else 1.0
		var actor_v4 := Vector4(focus_pos.x, focus_pos.y, clampf(_grass_smooth_vel.x / 180.0, -1.0, 1.0), clampf(_grass_smooth_vel.length() / 180.0, 0.0, 1.0))
		var wake_vecs: Array[Vector4] = []
		for wi: int in range(3):
			var wk: Dictionary = _grass_wakes[wi] if wi < _grass_wakes.size() else {"pos": Vector2(-9999.0, -9999.0), "age": 99.0, "active": false}
			var age: float = float(wk["age"])
			var amp: float = 0.0
			if bool(wk["active"]) and age < 2.2:
				amp = exp(-age * 2.2) * cos(age * 9.5)
			var wp: Vector2 = wk["pos"] as Vector2
			wake_vecs.append(Vector4(wp.x, wp.y, amp, 26.0))
		for gm: ShaderMaterial in _wind_materials:
			if gm == null:
				continue
			gm.set_shader_parameter("anim_enabled", w_active)
			gm.set_shader_parameter("wind_time", weather_system.weather_time)
			gm.set_shader_parameter("wind_strength", w_str_grass)
			gm.set_shader_parameter("wind_advect_speed", w_spd_grass)
			gm.set_shader_parameter("wind_row_v", w_row_v)
			gm.set_shader_parameter("wind_dir_x", w_dir_x)
			gm.set_shader_parameter("sun_dir", sun_dir)
			gm.set_shader_parameter("sun_color", atmo["sun"] as Vector3)
			gm.set_shader_parameter("sky_ambient", atmo["sky"] as Vector3)
			gm.set_shader_parameter("ground_ambient", atmo["gnd"] as Vector3)
			gm.set_shader_parameter("base_tint", atmo["tint"] as Vector3)
			gm.set_shader_parameter("player_light_screen", p_screen)
			gm.set_shader_parameter("player_light_radius", player_light_radius)
			gm.set_shader_parameter("player_light_strength", eff_player_str)
			gm.set_shader_parameter("player_light_color", player_light_color)
			gm.set_shader_parameter("lamp_count", active_count)
			gm.set_shader_parameter("lamp_lights", _packed_lamps)
			gm.set_shader_parameter("lamp_local_z", _packed_lamp_local_z)
			gm.set_shader_parameter("lamp_strength", eff_lamp_str)
			gm.set_shader_parameter("lamp_color", lamp_color)
			gm.set_shader_parameter("weather_rain", weather_system.rain_wet)
			gm.set_shader_parameter("deposit_amount", weather_system.deposit_amount)
			gm.set_shader_parameter("deposit_crest_col", dep_crest)
			gm.set_shader_parameter("deposit_mid_col", dep_mid)
			gm.set_shader_parameter("deposit_trough_col", dep_trough)
			gm.set_shader_parameter("deposit_bevel_col", dep_bevel)
			gm.set_shader_parameter("deposit_adhesion", prof.adhesion)
			gm.set_shader_parameter("deposit_edge_shadow", prof.edge_shadow_strength)
			gm.set_shader_parameter("deposit_cool_desat", prof.cool_desat)
			gm.set_shader_parameter("deposit_thermal_melt", prof.thermal_melt_rate)
			gm.set_shader_parameter("deposit_pattern_scale", weather_system.deposit_pattern_scale)
			gm.set_shader_parameter("deposit_pattern_offset", weather_system.deposit_pattern_offset)
			gm.set_shader_parameter("actor_state", actor_v4)
			gm.set_shader_parameter("wake_0", wake_vecs[0])
			gm.set_shader_parameter("wake_1", wake_vecs[1])
			gm.set_shader_parameter("wake_2", wake_vecs[2])

	for wm: ShaderMaterial in _water_materials:
		if wm == null:
			continue
		wm.set_shader_parameter("weather_rain", weather_system.rain_precip)
		wm.set_shader_parameter("weather_snow", maxf(weather_system.get_snow_precip() * 0.6, weather_system.get_snow_amount()))
		wm.set_shader_parameter("weather_sand", maxf(weather_system.get_sand_precip() * 0.7, weather_system.get_sand_amount()))
		wm.set_shader_parameter("weather_time", weather_system.weather_time)
		wm.set_shader_parameter("water_flow_time", weather_system.water_flow_time)

	_last_snapshot = {
		"sun_dir": sun_dir,
		"sun_color": atmo["sun"] as Vector3,
		"sky_ambient": water_sky_amb,
		"ground_ambient": atmo["gnd"] as Vector3,
		"base_tint": water_base_tint,
		"sky_reflect_tint": sky_refl_tint,
		"wind_time": weather_system.weather_time,
		"wind_strength": eff_wind_str,
		"wind_advect_speed": lerpf(48.0, 220.0, eff_wind_str),
		"wind_row_v": 0.875 if eff_wind_str > 0.72 else (0.375 if eff_wind_str > 0.20 else 0.125),
		"rain_intensity": weather_system.rain_precip,
		"rain_puddle": weather_system.rain_puddle,
		"snow_amount": weather_system.get_snow_amount(),
		"sand_amount": weather_system.get_sand_amount(),
		"view_world_rect": reflection_sync.last_view_rect,
		"ref_world_rect": _last_ref_rect,
		"reflection_tex": ref_tex,
		"player_world_pos": focus_pos,
		"last_footstep_info": last_footstep_info,
	}

	if _overlay_node != null and _overlay_material != null:
		var has_clear_gale: bool = eff_wind_str > 0.72
		var clear_atmo_active: bool = (
			clear_petal_strength > 0.001
			or clear_cloud_shadow_strength > 0.001
		)
		var show_overlay: bool = (
			weather_system.rain_precip > 0.001
			or weather_system.get_snow_precip() > 0.001
			or weather_system.get_sand_precip() > 0.001
			or has_clear_gale
			or clear_atmo_active
		)
		_overlay_node.visible = show_overlay
		if show_overlay:
			var vp: Viewport = get_viewport()
			var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
			var cam: Camera2D = vp.get_camera_2d() if vp != null else null
			var cam_tl: Vector2 = (cam.get_screen_center_position() - vp_sz * 0.5).round() if cam != null else Vector2.ZERO
			var sky_v: Vector3 = atmo["sky"] as Vector3
			var w_tint := Vector3(
				clampf(sky_v.x * 1.15 + 0.24, 0.42, 1.0),
				clampf(sky_v.y * 1.15 + 0.26, 0.48, 1.0),
				clampf(sky_v.z * 1.15 + 0.28, 0.56, 1.0)
			)
			_overlay_material.set_shader_parameter("weather_rain", weather_system.rain_precip)
			_overlay_material.set_shader_parameter("weather_snow", weather_system.get_snow_precip())
			_overlay_material.set_shader_parameter("weather_sand", weather_system.get_sand_precip())
			_overlay_material.set_shader_parameter("wind_strength", eff_wind_str)
			_overlay_material.set_shader_parameter("weather_time", weather_system.weather_time)
			_overlay_material.set_shader_parameter("wind_vec", eff_wind_vec)
			_overlay_material.set_shader_parameter("camera_world_pos", cam_tl)
			_overlay_material.set_shader_parameter("viewport_size", vp_sz)
			_overlay_material.set_shader_parameter("weather_tint", w_tint)
			_overlay_material.set_shader_parameter("clear_petal_strength", clear_petal_strength)
			_overlay_material.set_shader_parameter("clear_cloud_shadow_strength", clear_cloud_shadow_strength)
