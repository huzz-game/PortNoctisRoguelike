class_name WorldWeatherSystem
extends RefCounted
## Object-Oriented Composable Weather Physics Engine.
## Drives independent physical reservoirs (falling precip, surface moisture, standing puddles, generic solid deposit,
## and wind field) using intensity-scaled equilibrium caps & buildup durations, plus global `time_scale`!
##
## Real-game 1x baseline durations (Medium intensity = 0.68, promoted from old 3x pace!):
##   - Rain: Light (~52s, wet + tiny damp crevices), Medium (~34s, even 0..100% gradual pools), Heavy (~18s, full deep pools)
##   - Snow: Light (~70s, roof/grass frost), Medium (~40s, drifts + light ledges), Heavy (~21s, full snowbanks + thick cliff/wall hang)
##   - Sand: Light (~55s, light dust), Medium (~34s, wind ripples + crevice sand), Heavy (~18s, full desert storm + cliff hang)

const BASE_RAIN_ACCUM_SEC: float = 34.0
const BASE_RAIN_CLEAR_SEC: float = 26.0

var condition: WeatherCondition = WeatherCondition.new()
var snow_profile: WeatherDepositProfile = WeatherDepositProfile.create_snow()
var sand_profile: WeatherDepositProfile = WeatherDepositProfile.create_sand()
var active_deposit: WeatherDepositProfile = snow_profile

## Global time-scale multiplier: 1.0 = realistic game pace (1-3 min), 5.0 / 15.0 = accelerated preview/demo!
var time_scale: float = 1.0

## Live physical reservoir states (0.0 .. 1.0)
var rain_precip: float = 0.0
var rain_wet: float = 0.0
var rain_puddle: float = 0.0

var deposit_precip: float = 0.0
var deposit_amount: float = 0.0
var deposit_kind: WeatherCondition.PrecipKind = WeatherCondition.PrecipKind.NONE

var wind_current: float = 0.45
var weather_time: float = 0.0
var water_flow_time: float = 0.0

## Dynamic per-storm spatial layout variation (local RNG, re-rolled each new storm from dry/bare ground!)
## Ensures puddles, snowdrifts & sandbanks NEVER repeat the exact same position/size across storms.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var rain_pattern_offset: Vector2 = Vector2.ZERO
var rain_pattern_scale: float = 1.0
var deposit_pattern_offset: Vector2 = Vector2.ZERO
var deposit_pattern_scale: float = 1.0
var storm_roll_count: int = 0


func _init() -> void:
	_rng.randomize()
	reroll_rain_pattern()
	reroll_deposit_pattern()


func set_deterministic_seed(seed_val: int) -> void:
	_rng.seed = seed_val


func reroll_rain_pattern() -> void:
	rain_pattern_offset = Vector2(_rng.randf_range(0.0, 512.0), _rng.randf_range(0.0, 512.0))
	rain_pattern_scale = _rng.randf_range(0.84, 1.22)
	storm_roll_count += 1


func reroll_deposit_pattern() -> void:
	deposit_pattern_offset = Vector2(_rng.randf_range(0.0, 512.0), _rng.randf_range(0.0, 512.0))
	deposit_pattern_scale = _rng.randf_range(0.84, 1.22)
	storm_roll_count += 1


func set_condition(
	kind: WeatherCondition.PrecipKind,
	intensity: WeatherCondition.IntensityTier = WeatherCondition.IntensityTier.MEDIUM,
	wind: int = -1,
	immediate: bool = false
) -> void:
	var prev_kind: WeatherCondition.PrecipKind = condition.precip_kind
	condition.precip_kind = kind
	condition.intensity_tier = intensity
	if wind >= 0:
		condition.wind_tier = wind as WeatherCondition.WindTier
	if kind == WeatherCondition.PrecipKind.RAIN and (prev_kind != kind or rain_puddle <= 0.02):
		if rain_puddle <= 0.02:
			reroll_rain_pattern()
	elif kind == WeatherCondition.PrecipKind.SNOW:
		if deposit_amount <= 0.02 or deposit_kind != kind:
			reroll_deposit_pattern()
		active_deposit = snow_profile
		deposit_kind = WeatherCondition.PrecipKind.SNOW
	elif kind == WeatherCondition.PrecipKind.SAND:
		if deposit_amount <= 0.02 or deposit_kind != kind:
			reroll_deposit_pattern()
		active_deposit = sand_profile
		deposit_kind = WeatherCondition.PrecipKind.SAND
	if immediate:
		snap_to_equilibrium()


func set_intensity_tier(tier: WeatherCondition.IntensityTier, immediate: bool = false) -> void:
	condition.intensity_tier = tier
	if immediate:
		snap_to_equilibrium()


func set_wind_tier(tier: WeatherCondition.WindTier, immediate: bool = false) -> void:
	condition.wind_tier = tier
	if immediate:
		wind_current = condition.get_wind_strength()


func get_rain_wet_cap(intensity_val: float) -> float:
	if intensity_val <= 0.001:
		return 0.0
	# Light rain (0.34) -> 0.65 wet; Medium (0.68) -> 0.94; Heavy (1.0) -> 1.0
	return clampf(0.28 + intensity_val * 0.96, 0.0, 1.0)


func get_rain_puddle_cap(intensity_val: float) -> float:
	if intensity_val <= 0.001:
		return 0.0
	# Light rain (0.34) -> 0.16 (barely damp crevices); Medium (0.68) -> 0.64; Heavy (1.0) -> 1.0
	return clampf(pow(maxf(intensity_val - 0.14, 0.0) / 0.86, 1.35), 0.0, 1.0)


func get_deposit_cap(intensity_val: float) -> float:
	if intensity_val <= 0.001:
		return 0.0
	# Light (0.34) -> 0.48 (roofs/grass frost); Medium (0.68) -> 0.78 (drifts + moderate hang); Heavy (1.0) -> 1.0 (full hang!)
	return clampf(0.22 + pow(intensity_val, 0.82) * 0.78, 0.0, 1.0)


func get_intensity_speed_factor(intensity_val: float) -> float:
	# Nonlinear speed scaling: Light (~0.52x slower), Medium (~1.0x baseline), Heavy (~1.85x faster!)
	return 0.25 + 1.60 * pow(clampf(intensity_val, 0.0, 1.0), 1.35)


func snap_to_equilibrium() -> void:
	var iv: float = condition.get_intensity_value()
	wind_current = condition.get_wind_strength()
	if condition.precip_kind == WeatherCondition.PrecipKind.RAIN:
		rain_precip = iv
		rain_wet = get_rain_wet_cap(iv)
		rain_puddle = get_rain_puddle_cap(iv)
		deposit_precip = 0.0
		deposit_amount = 0.0
	elif condition.precip_kind == WeatherCondition.PrecipKind.SNOW or condition.precip_kind == WeatherCondition.PrecipKind.SAND:
		active_deposit = snow_profile if condition.precip_kind == WeatherCondition.PrecipKind.SNOW else sand_profile
		deposit_kind = condition.precip_kind
		deposit_precip = iv
		deposit_amount = get_deposit_cap(iv)
		rain_precip = 0.0
		rain_wet = 0.0
		rain_puddle = 0.0
	else:
		rain_precip = 0.0
		rain_wet = 0.0
		rain_puddle = 0.0
		deposit_precip = 0.0
		deposit_amount = 0.0


func step(delta: float) -> void:
	weather_time += delta
	var scaled_dt: float = delta * maxf(time_scale, 0.05)

	# 1. Independent composable Wind field smoothly tracks target wind tier
	var target_wind: float = condition.get_wind_strength()
	wind_current = move_toward(wind_current, target_wind, delta * 0.55)

	var is_rain: bool = condition.precip_kind == WeatherCondition.PrecipKind.RAIN
	var is_solid: bool = (
		condition.precip_kind == WeatherCondition.PrecipKind.SNOW
		or condition.precip_kind == WeatherCondition.PrecipKind.SAND
	)
	var target_iv: float = condition.get_intensity_value()

	# 2. Rain 3-reservoir physics (evenly spread 0..100% progression & receding — matching Snow/Sand smoothness!)
	var target_rain_p: float = target_iv if is_rain else 0.0
	var rain_p_sec: float = 1.8 if is_rain else 2.6
	rain_precip = move_toward(rain_precip, target_rain_p, scaled_dt / maxf(rain_p_sec, 0.2))

	var target_wet: float = get_rain_wet_cap(target_iv) if is_rain else 0.0
	var target_puddle: float = get_rain_puddle_cap(target_iv) if is_rain else 0.0
	var rain_spd: float = get_intensity_speed_factor(maxf(rain_precip, target_iv))
	var wind_dry_mul: float = 1.0 + 0.45 * wind_current

	if rain_wet < target_wet and rain_precip > 0.04:
		var wet_rate: float = (scaled_dt / (BASE_RAIN_ACCUM_SEC * 0.78)) * rain_spd * clampf(rain_precip * 1.25, 0.30, 1.2)
		rain_wet = move_toward(rain_wet, target_wet, wet_rate)
	elif rain_wet > target_wet and rain_precip < 0.35 and rain_puddle < 0.70:
		var dry_rate: float = (scaled_dt / (BASE_RAIN_CLEAR_SEC * 0.92)) * wind_dry_mul
		rain_wet = move_toward(rain_wet, target_wet, dry_rate)

	# Begin gentle crevice-to-pool filling almost immediately (rain_wet > 0.05) across the FULL storm duration (0.96x)
	# and drain just as gently across the FULL clearing cycle (0.94x) — eliminating sudden puddle jumps & fast shrink!
	if rain_puddle < target_puddle and rain_wet > 0.05 and rain_precip > 0.06:
		var pd_rate: float = (scaled_dt / (BASE_RAIN_ACCUM_SEC * 0.96)) * rain_spd * clampf(rain_precip * 1.22, 0.28, 1.2)
		rain_puddle = move_toward(rain_puddle, target_puddle, pd_rate)
	elif rain_puddle > target_puddle and (not is_rain or rain_precip <= target_iv + 0.05):
		var drain_rate: float = (scaled_dt / (BASE_RAIN_CLEAR_SEC * 0.94)) * wind_dry_mul
		rain_puddle = move_toward(rain_puddle, target_puddle, drain_rate)

	# 3. Generic Solid Deposit 2-reservoir physics (Snow / Sand / future Ash!)
	var switching_solid_material: bool = is_solid and deposit_kind != condition.precip_kind and deposit_amount > 0.02
	var prof: WeatherDepositProfile = active_deposit if active_deposit != null else snow_profile
	var acc_sec: float = maxf(prof.base_accumulate_sec, 1.0)
	var clr_sec: float = maxf(prof.base_clear_sec, 1.0)

	if is_solid and not switching_solid_material:
		active_deposit = snow_profile if condition.precip_kind == WeatherCondition.PrecipKind.SNOW else sand_profile
		deposit_kind = condition.precip_kind
		prof = active_deposit
		acc_sec = maxf(prof.base_accumulate_sec, 1.0)
		clr_sec = maxf(prof.base_clear_sec, 1.0)
		# Swift precip onset (~1.8s) so falling snowflakes/sand are unmistakably visible in the very first seconds!
		deposit_precip = move_toward(deposit_precip, target_iv, scaled_dt / 1.8)
		var target_dep: float = get_deposit_cap(target_iv)
		var dep_spd: float = get_intensity_speed_factor(maxf(deposit_precip, target_iv))
		# Wind accelerates sand deposition noticeably and adds mild drift speed to snow
		var wind_acc_mul: float = 1.0 + 0.35 * wind_current * prof.wind_bias
		if deposit_amount < target_dep and deposit_precip > 0.04:
			var acc_rate: float = (scaled_dt / (acc_sec * 0.86)) * dep_spd * wind_acc_mul * clampf(deposit_precip * 1.25, 0.35, 1.2)
			deposit_amount = move_toward(deposit_amount, target_dep, acc_rate)
		elif deposit_amount > target_dep:
			var rec_rate: float = (scaled_dt / (clr_sec * 0.85)) * (1.0 + 0.35 * wind_current)
			deposit_amount = move_toward(deposit_amount, target_dep, rec_rate)
	else:
		deposit_precip = move_toward(deposit_precip, 0.0, scaled_dt / 2.6)
		var wash_mul: float = 1.0 + rain_precip * prof.rain_wash_rate
		var wind_clear_mul: float = 1.0 + 0.45 * wind_current
		var swap_mul: float = 2.2 if switching_solid_material else 1.0
		if deposit_precip < 0.35 or switching_solid_material:
			deposit_amount = move_toward(deposit_amount, 0.0, (scaled_dt / (clr_sec * 0.82)) * wash_mul * wind_clear_mul * swap_mul)
			if deposit_amount <= 0.001 and is_solid:
				active_deposit = snow_profile if condition.precip_kind == WeatherCondition.PrecipKind.SNOW else sand_profile
				deposit_kind = condition.precip_kind

	# Continuous water flow phase accelerated by rain & wind, calmed by snow
	var snow_calm: float = deposit_amount if deposit_kind == WeatherCondition.PrecipKind.SNOW else 0.0
	var water_speed_mul: float = 1.0 + 0.36 * rain_precip + 0.28 * wind_current - 0.28 * snow_calm
	water_flow_time += delta * maxf(water_speed_mul, 0.45)


func get_snow_precip() -> float:
	return deposit_precip if deposit_kind == WeatherCondition.PrecipKind.SNOW else 0.0


func get_snow_amount() -> float:
	return deposit_amount if deposit_kind == WeatherCondition.PrecipKind.SNOW else 0.0


func get_sand_precip() -> float:
	return deposit_precip if deposit_kind == WeatherCondition.PrecipKind.SAND else 0.0


func get_sand_amount() -> float:
	return deposit_amount if deposit_kind == WeatherCondition.PrecipKind.SAND else 0.0


func get_effective_wind_vec() -> Vector2:
	var dir_x: float = signf(condition.wind_dir.x) if absf(condition.wind_dir.x) > 0.01 else -1.0
	# Even in CALM coastal weather, rain carries a natural ~6 deg sea-breeze drift (never rigid 0 deg vertical barcode!),
	# ramping smoothly to ~19 deg in BREEZE and ~42 deg storm lashing in GALE!
	var mag: float = lerpf(0.11, 0.90, pow(clampf(wind_current, 0.0, 1.0), 1.12))
	return Vector2(dir_x * mag, 1.0)


func get_footprint_refill_sec() -> float:
	var prof: WeatherDepositProfile = active_deposit if active_deposit != null else snow_profile
	# Heavier snowfall / stronger wind refills footprints faster!
	var boost: float = 1.0 + 0.65 * deposit_precip + 0.55 * wind_current * prof.wind_bias
	return maxf(prof.footprint_refill_sec / boost, 4.0)


func get_phase_label() -> String:
	var base_name: String = condition.get_intensity_prefix()
	var iv: float = condition.get_intensity_value()
	match condition.precip_kind:
		WeatherCondition.PrecipKind.RAIN:
			var tgt_w: float = maxf(get_rain_wet_cap(iv), 0.01)
			var tgt_p: float = maxf(get_rain_puddle_cap(iv), 0.01)
			var frac: float = clampf((rain_precip / maxf(iv, 0.01)) * 0.12 + (rain_wet / tgt_w) * 0.33 + (rain_puddle / tgt_p) * 0.55, 0.0, 1.0)
			var pct: int = clampi(int(roundf(frac * 100.0)), 0, 100)
			if pct >= 99:
				return "%s (终态)" % base_name
			if rain_puddle < tgt_p * 0.18:
				return "%s · 初润石缝 (%d%%)" % [base_name, pct]
			if rain_puddle < tgt_p * 0.68:
				return "%s · 渐湿成洼 (%d%%)" % [base_name, pct]
			return "%s · 满洼映灯 (%d%%)" % [base_name, pct]
		WeatherCondition.PrecipKind.SNOW:
			var tgt_s: float = maxf(get_deposit_cap(iv), 0.01)
			var frac: float = clampf((get_snow_precip() / maxf(iv, 0.01)) * 0.25 + (get_snow_amount() / tgt_s) * 0.75, 0.0, 1.0)
			var pct: int = clampi(int(roundf(frac * 100.0)), 0, 100)
			if pct >= 99:
				return "%s (终态)" % base_name
			if get_snow_amount() < 0.20:
				return "%s · 零星飘雪 (%d%%)" % [base_name, pct]
			if get_snow_amount() < 0.56:
				return "%s · 檐坡初白 (%d%%)" % [base_name, pct]
			return "%s · 积雪挂壁 (%d%%)" % [base_name, pct]
		WeatherCondition.PrecipKind.SAND:
			var tgt_d: float = maxf(get_deposit_cap(iv), 0.01)
			var frac: float = clampf((get_sand_precip() / maxf(iv, 0.01)) * 0.25 + (get_sand_amount() / tgt_d) * 0.75, 0.0, 1.0)
			var pct: int = clampi(int(roundf(frac * 100.0)), 0, 100)
			if pct >= 99:
				return "%s (终态)" % base_name
			if get_sand_amount() < 0.20:
				return "%s · 起尘 (%d%%)" % [base_name, pct]
			if get_sand_amount() < 0.56:
				return "%s · 铺沙 (%d%%)" % [base_name, pct]
			return "%s · 挂沙成纹 (%d%%)" % [base_name, pct]
		_:
			var rem_rain: float = maxf(rain_precip, maxf(rain_wet, rain_puddle))
			var rem_dep: float = maxf(deposit_precip, deposit_amount)
			if rem_rain > 0.02:
				return "晴朗 · 雨歇收干 (%d%%)" % clampi(int(roundf((1.0 - rem_rain) * 100.0)), 0, 99)
			if rem_dep > 0.02:
				var clr_word: String = "沙散" if deposit_kind == WeatherCondition.PrecipKind.SAND else "雪融"
				return "晴朗 · %s (%d%%)" % [clr_word, clampi(int(roundf((1.0 - rem_dep) * 100.0)), 0, 99)]
			return "晴朗"
