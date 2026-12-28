class_name WeatherCondition
extends RefCounted
## Composable Orthogonal Weather State Value Object.
## Combines mutually-exclusive Precipitation (NONE/RAIN/SNOW/SAND) with independent Intensity (LIGHT/MEDIUM/HEAVY)
## and composable Wind (CALM/BREEZE/GALE + wind_dir).

enum PrecipKind {
	NONE = 0,
	RAIN = 1,
	SNOW = 2,
	SAND = 3,
}

enum IntensityTier {
	LIGHT = 0,
	MEDIUM = 1,
	HEAVY = 2,
}

enum WindTier {
	CALM = 0,
	BREEZE = 1,
	GALE = 2,
}

var precip_kind: PrecipKind = PrecipKind.NONE
var intensity_tier: IntensityTier = IntensityTier.MEDIUM
var wind_tier: WindTier = WindTier.BREEZE
var wind_dir: Vector2 = Vector2(-1.0, 0.35)


func get_intensity_value() -> float:
	if precip_kind == PrecipKind.NONE:
		return 0.0
	match intensity_tier:
		IntensityTier.LIGHT:
			return 0.34
		IntensityTier.HEAVY:
			return 1.0
		_:
			return 0.68


func get_wind_strength() -> float:
	match wind_tier:
		WindTier.CALM:
			return 0.0
		WindTier.GALE:
			return 1.0
		_:
			return 0.45


func get_wind_vector() -> Vector2:
	var w: float = get_wind_strength()
	var dir_x: float = signf(wind_dir.x) if absf(wind_dir.x) > 0.01 else -1.0
	# Horizontal shear scales smoothly from near-vertical (calm) -> gentle slant (breeze) -> driving storm slant (gale)
	return Vector2(dir_x * lerpf(0.06, 0.62, w), 1.0)


func get_intensity_prefix() -> String:
	match precip_kind:
		PrecipKind.RAIN:
			match intensity_tier:
				IntensityTier.LIGHT:
					return "小雨"
				IntensityTier.HEAVY:
					return "大雨"
				_:
					return "中雨"
		PrecipKind.SNOW:
			match intensity_tier:
				IntensityTier.LIGHT:
					return "小雪"
				IntensityTier.HEAVY:
					return "大雪"
				_:
					return "中雪"
		PrecipKind.SAND:
			match intensity_tier:
				IntensityTier.LIGHT:
					return "轻尘"
				IntensityTier.HEAVY:
					return "沙暴"
				_:
					return "扬沙"
		_:
			return "晴朗"


func get_wind_label() -> String:
	match wind_tier:
		WindTier.CALM:
			return "静风"
		WindTier.GALE:
			return "强风"
		_:
			return "微风"
