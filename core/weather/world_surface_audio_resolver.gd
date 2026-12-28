class_name WorldSurfaceAudioResolver
extends RefCounted
## Attribute-Driven World Surface & Weather Acoustic Resolver.
## Resolves footstep acoustic material AND weather ambient bed gains purely from:
##   1. Scene-baked `*_full_attr.png` (R = SurfaceClass, B = avoid_mask) -> `WorldSurfaceProfile`
##   2. Live `WorldWeatherSystem` reservoirs + `WeatherDepositProfile` (Snow, Sand, future Ash...)
##   3. Shared `v6_puddle_mask_tile.png` + per-storm `rain_pattern_offset/scale` (1:1 visual parity!)
## Zero per-object or per-stair `if` special-casing — every region works automatically once its
## surface attributes are baked by Stage 5c of the V6 world pipeline.

var _attr_img: Image = null
var _attr_w: int = 0
var _attr_h: int = 0
var _attr_origin: Vector2 = Vector2.ZERO
var _puddle_img: Image = null
var _puddle_w: int = 0
var _puddle_h: int = 0
var _profiles: Dictionary = {}


func _init() -> void:
	for cls_val: int in [
		WorldSurfaceProfile.SurfaceClass.GROUND_STONE,
		WorldSurfaceProfile.SurfaceClass.GROUND_GRASS,
		WorldSurfaceProfile.SurfaceClass.GROUND_WOOD,
		WorldSurfaceProfile.SurfaceClass.STAIR,
		WorldSurfaceProfile.SurfaceClass.CLIFF_ROCK,
		WorldSurfaceProfile.SurfaceClass.BRICK_WALL,
		WorldSurfaceProfile.SurfaceClass.BUILDING_ROOF,
		WorldSurfaceProfile.SurfaceClass.BUILDING_WALL,
		WorldSurfaceProfile.SurfaceClass.FOLIAGE,
		WorldSurfaceProfile.SurfaceClass.WATER_BODY,
	]:
		_profiles[cls_val] = WorldSurfaceProfile.create_for_class(
			cls_val as WorldSurfaceProfile.SurfaceClass
		)


func load_surface_attr_map(res_path: String, origin: Vector2 = Vector2.ZERO) -> bool:
	_attr_origin = origin
	_attr_img = null
	_attr_w = 0
	_attr_h = 0
	if res_path.is_empty():
		return false
	var img: Image = _load_image_from_res(res_path)
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return false
	_attr_img = img
	_attr_w = img.get_width()
	_attr_h = img.get_height()
	return true


func set_surface_attr_image(img: Image, origin: Vector2 = Vector2.ZERO) -> void:
	_attr_origin = origin
	_attr_img = img
	_attr_w = img.get_width() if img != null else 0
	_attr_h = img.get_height() if img != null else 0


func load_puddle_mask(res_path: String) -> bool:
	_puddle_img = null
	_puddle_w = 0
	_puddle_h = 0
	if res_path.is_empty():
		return false
	var img: Image = _load_image_from_res(res_path)
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return false
	_puddle_img = img
	_puddle_w = img.get_width()
	_puddle_h = img.get_height()
	return true


func set_puddle_mask_texture(tex: Texture2D) -> void:
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img != null and img.get_width() > 0 and img.get_height() > 0:
		if img.is_compressed():
			img.decompress()
		_puddle_img = img
		_puddle_w = img.get_width()
		_puddle_h = img.get_height()


func has_surface_attr_map() -> bool:
	return _attr_img != null and _attr_w > 0 and _attr_h > 0


func sample_surface_sample(world_pos: Vector2) -> Dictionary:
	if not has_surface_attr_map():
		return {
			"surface_class": WorldSurfaceProfile.SurfaceClass.GROUND_STONE,
			"hang_slot": 0.0,
			"avoid_mask": 0.0,
		}
	var lx: int = clampi(int(roundf(world_pos.x - _attr_origin.x)), 0, _attr_w - 1)
	var ly: int = clampi(int(roundf(world_pos.y - _attr_origin.y)), 0, _attr_h - 1)
	var c: Color = _attr_img.get_pixel(lx, ly)
	return {
		"surface_class": WorldSurfaceProfile.decode_attr_red(c.r),
		"hang_slot": c.g,
		"avoid_mask": c.b,
	}


func sample_surface_class(world_pos: Vector2) -> WorldSurfaceProfile.SurfaceClass:
	var s: Dictionary = sample_surface_sample(world_pos)
	return s["surface_class"] as WorldSurfaceProfile.SurfaceClass


func get_profile_for_class(cls: WorldSurfaceProfile.SurfaceClass) -> WorldSurfaceProfile:
	if _profiles.has(int(cls)):
		return _profiles[int(cls)] as WorldSurfaceProfile
	return _profiles[int(WorldSurfaceProfile.SurfaceClass.GROUND_STONE)] as WorldSurfaceProfile


func evaluate_puddle_fill(
	world_pos: Vector2,
	weather: WorldWeatherSystem,
	prof: WorldSurfaceProfile,
	avoid_mask: float
) -> float:
	## Mirrors `world_25d_modular_lit.gdshader` puddle basin math so puddle splash audio matches
	## the exact visual puddles on screen (including per-storm random offset/scale!).
	if weather == null or prof == null or not prof.puddle_audio_eligible:
		return 0.0
	if weather.rain_puddle <= 0.05 or prof.puddle_capacity <= 0.05:
		return 0.0
	var edge_wiggle: float = (_fbm2(world_pos * 0.022 + Vector2(3.7, 11.3)) - 0.5) * 0.86 \
		+ (_fbm2(world_pos * 0.068 + Vector2(17.1, 5.9)) - 0.5) * 0.32
	var organic_avoid: float = clampf(avoid_mask + edge_wiggle * _smoothstep(0.0, 0.30, avoid_mask), 0.0, 1.0)
	var hard_coping_cut: float = 1.0 - _smoothstep(0.94, 0.995, avoid_mask)
	var overhang_att: float = _smoothstep(0.86, 0.06, organic_avoid) * hard_coping_cut
	if hard_coping_cut <= 0.01:
		return 0.0
	if _puddle_img == null or _puddle_w <= 0 or _puddle_h <= 0:
		# Deterministic fallback when mask texture is unavailable
		return clampf(weather.rain_puddle * prof.puddle_capacity * overhang_att, 0.0, 1.0)
	var w_rain: Vector2 = world_pos * weather.rain_pattern_scale + weather.rain_pattern_offset
	var p_warp := Vector2(
		_fbm2(w_rain * 0.0046 + Vector2(1.3, 5.7)) - 0.5,
		_fbm2(w_rain * 0.0046 + Vector2(19.1, 3.3)) - 0.5
	) * 68.0
	var uv_x: float = fposmod((w_rain.x + p_warp.x) / 448.0, 1.0)
	var uv_y: float = fposmod((w_rain.y + p_warp.y) / 448.0, 1.0)
	var px: int = clampi(int(uv_x * float(_puddle_w)), 0, _puddle_w - 1)
	var py: int = clampi(int(uv_y * float(_puddle_h)), 0, _puddle_h - 1)
	var pm_r: float = _puddle_img.get_pixel(px, py).r
	if pm_r < 0.02:
		return 0.0
	var macro_drain: float = _fbm2(w_rain * 0.0033 + Vector2(7.3, 13.9))
	var macro_var: float = lerpf(0.46, 1.22, _smoothstep(0.18, 0.82, macro_drain))
	var wall_slope_drop: float = _smoothstep(0.04, 0.86, organic_avoid) * 1.25
	var eff_basin: float = clampf((pm_r * macro_var - wall_slope_drop) * prof.puddle_capacity * hard_coping_cut, 0.0, 1.25)
	var fill_level: float = lerpf(1.02, 0.08, pow(weather.rain_puddle, 0.92))
	var raw_fill: float = _smoothstep(fill_level - 0.14, fill_level + 0.46, eff_basin)
	return raw_fill * _smoothstep(0.0, 0.10, weather.rain_puddle)


func resolve_footstep_acoustic(
	world_pos: Vector2,
	weather: WorldWeatherSystem,
	weather_enabled: bool = true
) -> Dictionary:
	## Pure attribute-driven footstep resolution:
	##   1. Read static geological SurfaceClass -> WorldSurfaceProfile
	##   2. If outdoor weather active, apply generic WeatherDepositProfile override (Snow/Sand/Ash...)
	##   3. Otherwise apply generic Rain Puddle / Wet Stone override if surface accepts water
	##   4. Otherwise play the base geological acoustic material (&"stone", &"grass", &"wood", ...)
	var sample: Dictionary = sample_surface_sample(world_pos)
	var cls: WorldSurfaceProfile.SurfaceClass = sample["surface_class"] as WorldSurfaceProfile.SurfaceClass
	var avoid_m: float = float(sample["avoid_mask"])
	var prof: WorldSurfaceProfile = get_profile_for_class(cls)

	if weather_enabled and weather != null:
		# 1. Generic Solid Deposit Override (Snow / Sand / future Ash — ZERO hardcoded weather branches!)
		var dep_prof: WeatherDepositProfile = weather.active_deposit
		if weather.deposit_amount > 0.01 and dep_prof != null and dep_prof.footstep_material_id != &"":
			var eff_dep: float = weather.deposit_amount * prof.top_deposit_affinity
			if eff_dep >= dep_prof.footstep_override_threshold:
				return {
					"material": dep_prof.footstep_material_id,
					"surface_class": int(cls),
					"volume_db": dep_prof.footstep_volume_db,
					"pitch_base": prof.footstep_pitch_base,
					"reason": "deposit_override",
				}

		# 2. Generic Liquid Puddle / Wet Surface Override
		var puddle_fill: float = evaluate_puddle_fill(world_pos, weather, prof, avoid_m)
		if puddle_fill >= 0.16:
			return {
				"material": &"puddle",
				"surface_class": int(cls),
				"volume_db": lerpf(-15.0, -13.8, clampf(puddle_fill, 0.0, 1.0)),
				"pitch_base": 1.0,
				"reason": "rain_puddle",
			}
		if weather.rain_wet >= 0.35 and prof.acoustic_material == &"stone":
			return {
				"material": &"wet_stone",
				"surface_class": int(cls),
				"volume_db": -14.5,
				"pitch_base": prof.footstep_pitch_base,
				"reason": "rain_wet_stone",
			}

	# 3. Bare Static Geological Surface
	return {
		"material": prof.acoustic_material,
		"surface_class": int(cls),
		"volume_db": prof.footstep_volume_db,
		"pitch_base": prof.footstep_pitch_base,
		"reason": "base_surface",
	}


func compute_weather_ambience_levels(
	weather: WorldWeatherSystem,
	weather_enabled: bool = true
) -> Dictionary:
	## Compute normalized [0.0..1.0] ambience bed gains purely from weather reservoirs + deposit traits.
	## Indoor zones (`weather_enabled == false`) deterministically return 0.0 across all beds!
	if not weather_enabled or weather == null:
		return {"rain": 0.0, "wind": 0.0, "sand": 0.0}

	var rain_lvl: float = 0.0
	if weather.rain_precip > 0.005:
		rain_lvl = clampf(pow(weather.rain_precip, 0.85), 0.0, 1.0)

	# Calm (0.0) and ordinary Breeze (0.45) stay completely silent (0.0) — wind ambience
	# only fades in cleanly when wind strengthens past Breeze into Gale / storm gusts (> 0.55)!
	var w_cur: float = clampf(weather.wind_current, 0.0, 1.0)
	var gale_factor: float = _smoothstep(0.55, 1.0, w_cur)
	var storm_boost: float = 1.0 + 0.12 * maxf(weather.rain_precip, weather.deposit_precip)
	var wind_lvl: float = clampf(gale_factor * 0.85 * storm_boost, 0.0, 1.0)

	# Generic deposit-driven ambience (e.g. Sandstorm declares `ambient_loop_key = &"sand"`)
	var sand_lvl: float = 0.0
	var dep_prof: WeatherDepositProfile = weather.active_deposit
	if (
		dep_prof != null
		and dep_prof.ambient_loop_key == &"sand"
		and dep_prof.ambient_precip_gain > 0.0
		and weather.deposit_precip > 0.005
	):
		sand_lvl = clampf(
			pow(weather.deposit_precip, 0.85) * dep_prof.ambient_precip_gain * (0.62 + 0.38 * w_cur),
			0.0,
			1.0
		)
		# Gently tuck pure coastal wind beneath textured sandstorm wind so they never double-stack loudness
		wind_lvl *= lerpf(1.0, 0.45, sand_lvl)

	return {
		"rain": rain_lvl,
		"wind": wind_lvl,
		"sand": sand_lvl,
	}


static func _load_image_from_res(res_path: String) -> Image:
	var img: Image = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			img = (res as Texture2D).get_image()
		elif res is Image:
			img = res as Image
	if img == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
	if img != null and img.is_compressed():
		img.decompress()
	return img


static func _hash2(p: Vector2) -> float:
	var h: float = p.dot(Vector2(127.1, 311.7))
	return fposmod(sin(h) * 43758.5453123, 1.0)


static func _vnoise(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	var u: Vector2 = f * f * (Vector2(3.0, 3.0) - f * 2.0)
	var a: float = _hash2(i)
	var b: float = _hash2(i + Vector2(1.0, 0.0))
	var c: float = _hash2(i + Vector2(0.0, 1.0))
	var d: float = _hash2(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func _fbm2(p: Vector2) -> float:
	var v: float = 0.0
	v += 0.55 * _vnoise(p)
	v += 0.30 * _vnoise(p * 2.07 + Vector2(11.4, 5.2))
	v += 0.15 * _vnoise(p * 4.13 + Vector2(27.1, 13.7))
	return v


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	if absf(edge1 - edge0) < 0.00001:
		return 1.0 if x >= edge1 else 0.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
