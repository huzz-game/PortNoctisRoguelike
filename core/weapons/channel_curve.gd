class_name ChannelCurve
extends RefCounted
## Precompiled static-typed channel response curve evaluator (`linear`, `sqrt`, `pow`, `step`,
## `table`)
## with clamp bounds and soft-cap volley overflow-to-damage conversion.
## Zero runtime Dictionary/String parsing during combat frames.

enum CurveKind {
	LINEAR = 0,
	SQRT = 1,
	POW = 2,
	STEP = 3,
	TABLE = 4,
}

var kind: int = CurveKind.LINEAR
var stat_id: StringName = &""
var base_value: float = 1.0
var scale: float = 1.0
var exponent: float = 1.0
var step_size: float = 1.0
var step_gain: float = 1.0
var offset: float = 0.0
var clamp_min: float = -999999.0
var clamp_max: float = 999999.0
var table_values: PackedFloat32Array = PackedFloat32Array()
var awakened_override: float = NAN


static func compile_from_dict(spec: Dictionary) -> ChannelCurve:
	var c := ChannelCurve.new()
	var k_str: String = str(spec.get("curve", "linear")).strip_edges().to_lower()
	match k_str:
		"sqrt":
			c.kind = CurveKind.SQRT
		"pow":
			c.kind = CurveKind.POW
		"step":
			c.kind = CurveKind.STEP
		"table":
			c.kind = CurveKind.TABLE
		_:
			c.kind = CurveKind.LINEAR
	c.stat_id = StringName(str(spec.get("stat", "")))
	c.base_value = float(spec.get("base", 1.0))
	c.scale = float(spec.get("scale", 1.0))
	c.exponent = float(spec.get("exp", 1.0))
	c.step_size = maxf(0.0001, float(spec.get("step_size", 1.0)))
	c.step_gain = float(spec.get("step_gain", 1.0))
	c.offset = float(spec.get("offset", 0.0))
	c.clamp_min = float(spec.get("clamp_min", spec.get("min", -999999.0)))
	c.clamp_max = float(spec.get("clamp_max", spec.get("max", 999999.0)))
	if spec.has("table") and typeof(spec["table"]) == TYPE_ARRAY:
		var arr: Array = spec["table"] as Array
		c.table_values.resize(arr.size())
		for i: int in range(arr.size()):
			c.table_values[i] = float(arr[i])
	if spec.has("awakened_value"):
		c.awakened_override = float(spec["awakened_value"])
	return c


func evaluate(input_val: float, level: int = 1, awakened: bool = false) -> float:
	if awakened and not is_nan(awakened_override):
		return clampf(awakened_override, clamp_min, clamp_max)
	var out: float = base_value
	match kind:
		CurveKind.LINEAR:
			out = base_value + input_val * scale + offset
		CurveKind.SQRT:
			out = base_value * sqrt(maxf(0.0, input_val)) * scale + offset
		CurveKind.POW:
			out = base_value * pow(maxf(0.0, input_val), exponent) * scale + offset
		CurveKind.STEP:
			var steps: float = floorf(maxf(0.0, input_val) / step_size)
			out = base_value + steps * step_gain + offset
		CurveKind.TABLE:
			if not table_values.is_empty():
				var idx: int = clampi(level - 1, 0, table_values.size() - 1)
				out = table_values[idx] + offset
	return clampf(out, clamp_min, clamp_max)


func format_step_progress_text(current_stat_val: float) -> String:
	if kind != CurveKind.STEP:
		return ""
	var safe_v: float = maxf(0.0, current_stat_val)
	var cur_steps: int = int(floorf(safe_v / step_size))
	var next_thresh: float = float(cur_steps + 1) * step_size
	if step_size >= 1.0 and is_equal_approx(step_size, roundf(step_size)):
		return "%d / %d" % [int(roundf(safe_v)), int(roundf(next_thresh))]
	return "%.2f / %.2f" % [safe_v, next_thresh]


static func evaluate_capped_count_with_overflow(
	raw_count: int,
	max_volley: int,
	overflow_dmg_per_unit: float
) -> Dictionary:
	if max_volley <= 0 or raw_count <= max_volley:
		return {
			"count": maxi(1, raw_count),
			"overflow": 0,
			"damage_mult": 1.0,
		}
	var capped: int = maxi(1, max_volley)
	var over: int = maxi(0, raw_count - max_volley)
	return {
		"count": capped,
		"overflow": over,
		"damage_mult": 1.0 + float(over) * overflow_dmg_per_unit,
	}


static func evaluate_sqrt_clamped(stat_val: float, min_mult: float, max_mult: float) -> float:
	return clampf(sqrt(maxf(0.0, stat_val)), min_mult, max_mult)
