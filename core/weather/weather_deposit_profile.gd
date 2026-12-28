class_name WeatherDepositProfile
extends Resource
## Object-Oriented Depositable Weather Material ("可挂物配置" — Snow, Sand, Ash, Frost...).
## Drives the generic Receiver x Deposit shader pipeline with pure data instead of weather-specific branches!

@export var deposit_id: StringName = &"snow"
@export var display_name: String = "积雪"

## 4-tone sculpted pixel-art deposit palette (sunlit crest -> mid -> wind trough -> 2.5D south thickness bevel)
@export var crest_color: Color = Color(0.95, 0.97, 1.00, 1.0)
@export var mid_color: Color = Color(0.85, 0.89, 0.94, 1.0)
@export var trough_color: Color = Color(0.71, 0.78, 0.88, 1.0)
@export var bevel_color: Color = Color(0.64, 0.73, 0.85, 1.0)
@export var particle_tint: Color = Color(0.96, 0.98, 1.00, 1.0)

## Physical interaction traits:
## - adhesion: stickiness on vertical cliffs, rock shelves & wall eaves (Snow high 0.95, Sand moderate 0.58)
## - wind_bias: how strongly wind pushes deposit onto windward shelves & sculpts wind-streaks
## - thermal_melt_rate: 1.0 = melts around warm lanterns (Snow), 0.0 = immune to lantern heat (Sand!)
## - rain_wash_rate: how fast rain washes this deposit away when transitioning to Rain
## - cool_desat: ambient desaturation under indigo night lighting (Snow ~0.52 to avoid electric blue, Sand 0.0)
## - sparkle_strength: subtle 1x1 pixel crystal glints on crests
@export_range(0.0, 1.5, 0.01) var adhesion: float = 0.95
@export_range(0.0, 1.5, 0.01) var wind_bias: float = 0.35
@export_range(0.0, 1.5, 0.01) var thermal_melt_rate: float = 1.0
@export_range(0.0, 2.5, 0.05) var rain_wash_rate: float = 1.65
@export_range(0.0, 1.0, 0.01) var cool_desat: float = 0.52
@export_range(0.0, 1.0, 0.01) var sparkle_strength: float = 1.0
## Edge contact shadow & thickness bevel strength: 1.0 for thick packed snowbanks, 0.0 for feathery loose sand (ZERO black outlines!)
@export_range(0.0, 1.0, 0.01) var edge_shadow_strength: float = 1.0

## Real-game 1x baseline durations at MEDIUM intensity (0.68) — tuned to snappy 3x-promoted pace:
## Light (~0.34) builds slower & caps lower; Heavy (~1.0) builds faster & reaches full cap!
@export var base_accumulate_sec: float = 40.0
@export var base_clear_sec: float = 25.0
@export var footprint_refill_sec: float = 14.0

## Attribute-driven acoustic overrides (generic across Snow, Sand, future Ash, etc.):
## When `deposit_amount * surface.top_deposit_affinity >= footstep_override_threshold`,
## footsteps resolve to `footstep_material_id` instead of the underlying bare geological surface.
@export var footstep_material_id: StringName = &"snow"
@export_range(0.05, 1.0, 0.01) var footstep_override_threshold: float = 0.24
@export var footstep_volume_db: float = -9.2
@export var ambient_loop_key: StringName = &""
@export_range(0.0, 1.5, 0.05) var ambient_precip_gain: float = 0.0


static func create_snow() -> WeatherDepositProfile:
	var p := WeatherDepositProfile.new()
	p.deposit_id = &"snow"
	p.display_name = "积雪"
	p.crest_color = Color(0.95, 0.97, 1.00, 1.0)
	p.mid_color = Color(0.85, 0.89, 0.94, 1.0)
	p.trough_color = Color(0.71, 0.78, 0.88, 1.0)
	p.bevel_color = Color(0.64, 0.73, 0.85, 1.0)
	p.particle_tint = Color(0.96, 0.98, 1.00, 1.0)
	p.adhesion = 0.95
	p.wind_bias = 0.35
	p.thermal_melt_rate = 1.0
	p.rain_wash_rate = 1.65
	p.cool_desat = 0.52
	p.sparkle_strength = 1.0
	p.edge_shadow_strength = 1.0
	p.base_accumulate_sec = 40.0
	p.base_clear_sec = 25.0
	p.footprint_refill_sec = 14.0
	p.footstep_material_id = &"snow"
	p.footstep_override_threshold = 0.24
	p.footstep_volume_db = -15.8
	p.ambient_loop_key = &""
	p.ambient_precip_gain = 0.0
	return p


static func create_sand() -> WeatherDepositProfile:
	var p := WeatherDepositProfile.new()
	p.deposit_id = &"sand"
	p.display_name = "黄沙"
	p.crest_color = Color(0.91, 0.80, 0.56, 1.0)
	p.mid_color = Color(0.82, 0.69, 0.46, 1.0)
	p.trough_color = Color(0.74, 0.61, 0.40, 1.0)
	p.bevel_color = Color(0.75, 0.62, 0.41, 1.0)
	p.particle_tint = Color(0.92, 0.80, 0.56, 1.0)
	p.adhesion = 0.62
	p.wind_bias = 0.88
	p.thermal_melt_rate = 0.0
	p.rain_wash_rate = 2.10
	p.cool_desat = 0.0
	p.sparkle_strength = 0.22
	p.edge_shadow_strength = 0.0
	p.base_accumulate_sec = 34.0
	p.base_clear_sec = 22.0
	p.footprint_refill_sec = 10.0
	p.footstep_material_id = &"sand"
	p.footstep_override_threshold = 0.26
	p.footstep_volume_db = -16.0
	p.ambient_loop_key = &"sand"
	p.ambient_precip_gain = 1.0
	return p
