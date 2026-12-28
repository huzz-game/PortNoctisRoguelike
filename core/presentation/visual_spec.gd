class_name VisualSpec
extends RefCounted
## Declarative presentation specification for official `.tscn` view shells and Mod sprite/VFX
## assets.
## Enforces zero `instance uniform` on pooled entities (`self_modulate` 8-bit packing),
## zero Mixels (`scale in {0.5, 1.0, 2.0}`), 2.5D `z_band` bounds, and `ShaderWarmup` registration.

const ANCHOR_FOOT: StringName = &"foot"
const ANCHOR_TORSO: StringName = &"torso"
const ANCHOR_HEAD_CLEARANCE: StringName = &"head_clearance"

const ALLOWED_SCALES: Array[float] = [0.5, 1.0, 2.0]
const FOREGROUND_SPARK_MAX_DURATION_SEC: float = 0.35
const ALLOWED_PRESET_MATERIALS: Array[String] = [
	"",
	"none",
	"friendly_flame",
	"friendly_scatter",
	"friendly_prism",
	"unshaded_add",
	"unshaded_mix",
]

var spec_id: StringName = &""
var preset_scene_path: String = ""
var preset_material_key: StringName = &""
var texture: Texture2D = null
var grid_cols: int = 1
var grid_rows: int = 1
var fps: float = 10.0
var scale_factor: float = 1.0
var anchor_mode: StringName = ANCHOR_TORSO
var z_band: int = 4
var blend_mode: StringName = &"blend_add"
var requires_local_uv: bool = false
var is_pooled: bool = true
var max_duration_sec: float = 1.0
var shared_material: Material = null
var _cached_frames: SpriteFrames = null
var _cached_frames_anim: StringName = &""
var _cached_frames_loop: bool = true

static var _instance_uniform_rx: RegEx = null
static var _shared_mat_add: CanvasItemMaterial = null
static var _shared_mat_mix: CanvasItemMaterial = null


static func get_shared_blend_material(p_blend_mode: StringName) -> CanvasItemMaterial:
	if p_blend_mode == &"blend_mix":
		if _shared_mat_mix == null:
			var mm := CanvasItemMaterial.new()
			mm.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
			mm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_shared_mat_mix = mm
		return _shared_mat_mix
	if _shared_mat_add == null:
		var ma := CanvasItemMaterial.new()
		ma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		ma.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_shared_mat_add = ma
	return _shared_mat_add


func is_animated() -> bool:
	return texture != null and (grid_cols * grid_rows) > 1


func get_frame_size() -> Vector2:
	if texture == null:
		return Vector2.ZERO
	return Vector2(
		float(texture.get_width()) / float(maxi(1, grid_cols)),
		float(texture.get_height()) / float(maxi(1, grid_rows))
	)


func get_or_build_sprite_frames(
	anim_name: StringName = &"mod_vfx", loop: bool = true
) -> SpriteFrames:
	if texture == null:
		return null
	if _cached_frames != null and _cached_frames_anim == anim_name and _cached_frames_loop == loop:
		return _cached_frames
	var sf := SpriteFrames.new()
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, clampf(fps, 1.0, 60.0))
	sf.set_animation_loop(anim_name, loop)
	var cols: int = maxi(1, grid_cols)
	var rows: int = maxi(1, grid_rows)
	var fw: int = int(float(texture.get_width()) / float(cols))
	var fh: int = int(float(texture.get_height()) / float(rows))
	if cols == 1 and rows == 1:
		sf.add_frame(anim_name, texture)
	else:
		for ry: int in range(rows):
			for cx: int in range(cols):
				var at := AtlasTexture.new()
				at.atlas = texture
				at.region = Rect2(float(cx * fw), float(ry * fh), float(fw), float(fh))
				at.filter_clip = true
				sf.add_frame(anim_name, at)
	_cached_frames = sf
	_cached_frames_anim = anim_name
	_cached_frames_loop = loop
	return sf


static func _get_instance_uniform_regex() -> RegEx:
	if _instance_uniform_rx == null:
		_instance_uniform_rx = RegEx.new()
		_instance_uniform_rx.compile("(?m)^\\s*instance\\s+uniform\\b")
	return _instance_uniform_rx


static func is_allowed_scale(s: float) -> bool:
	for allowed: float in ALLOWED_SCALES:
		if is_equal_approx(s, allowed):
			return true
	return false


static func pack_instance_color_8bit(
	phase_01: float,
	progress_01: float,
	hue_tier: int = 0,
	alpha_01: float = 1.0
) -> Color:
	## Packs per-instance animation phase, normalized lifetime progress, and 4-bit hue tier
	## into 8-bit vertex `self_modulate` (`COLOR`) so 200+ pooled entities batch in 1 draw call
	## with ZERO `instance uniform` UBO slots consumed on Android GLES3 / ANGLE!
	var r8: int = clampi(int(round(clampf(phase_01, 0.0, 1.0) * 255.0)), 0, 255)
	var g8: int = clampi(int(round(clampf(progress_01, 0.0, 1.0) * 255.0)), 0, 255)
	var b8: int = clampi(hue_tier, 0, 15) * 17
	var a8: int = clampi(int(round(clampf(alpha_01, 0.0, 1.0) * 255.0)), 0, 255)
	return Color8(r8, g8, b8, a8)


static func unpack_instance_color_8bit(packed: Color) -> Dictionary:
	return {
		"phase": clampf(packed.r, 0.0, 1.0),
		"progress": clampf(packed.g, 0.0, 1.0),
		"hue_tier": clampi(int(round(packed.b * 15.0)), 0, 15),
		"alpha": clampf(packed.a, 0.0, 1.0),
	}


static func validate_pooled_material(mat: Material) -> Dictionary:
	if mat == null:
		return {"ok": true, "reason": "ok"}
	if mat.resource_local_to_scene:
		return {
			"ok": false,
			"reason": "local_to_scene_forbidden",
			"error": (
				"Pooled entity Material must keep resource_local_to_scene=false to preserve 2D batching."
			),
		}
	if mat is ShaderMaterial:
		var sh: Shader = (mat as ShaderMaterial).shader
		if sh != null and _get_instance_uniform_regex().search(sh.code) != null:
			return {
				"ok": false,
				"reason": "instance_uniform_forbidden",
				"error": (
						"Pooled entity ShaderMaterial forbids `instance uniform` (Android 64-slot UBO cap); pack "
						+ "state into `self_modulate` (`COLOR`)."
				),
			}
	return {"ok": true, "reason": "ok"}


static func compile_from_dict(raw: Dictionary, is_friendly: bool = true) -> Dictionary:
	var errors: Array[String] = []
	var spec := VisualSpec.new()
	spec.spec_id = StringName(str(raw.get("id", "")))
	spec.preset_scene_path = str(raw.get("preset_scene", ""))
	var raw_mat_key: String = str(
		raw.get("material_preset", raw.get("preset_material", ""))
	).strip_edges().to_lower()
	if not (raw_mat_key in ALLOWED_PRESET_MATERIALS):
		errors.append(
			"VisualSpec material_preset '%s' is not in allowed whitelist %s."
			% [raw_mat_key, str(ALLOWED_PRESET_MATERIALS)]
		)
	else:
		spec.preset_material_key = StringName(raw_mat_key)
	spec.grid_cols = maxi(1, int(raw.get("grid_cols", 1)))
	spec.grid_rows = maxi(1, int(raw.get("grid_rows", 1)))
	spec.fps = clampf(float(raw.get("fps", 10.0)), 1.0, 60.0)
	spec.scale_factor = float(raw.get("scale", 1.0))
	if not is_allowed_scale(spec.scale_factor):
		errors.append(
			"VisualSpec scale %.3f violates zero-Mixels lock {0.5, 1.0, 2.0}."
			% spec.scale_factor
		)

	var anchor_str: StringName = StringName(str(raw.get("anchor", "torso")))
	if anchor_str in [ANCHOR_FOOT, ANCHOR_TORSO, ANCHOR_HEAD_CLEARANCE]:
		spec.anchor_mode = anchor_str
	else:
		errors.append(
			"Invalid VisualSpec anchor '%s' (expected foot / torso / head_clearance)."
			% String(anchor_str)
		)

	var chassis_kind: String = str(raw.get("chassis_kind", "projectile"))
	var raw_z: int = int(raw.get("z_band", -3 if chassis_kind in ["zone", "ground_zone"] else 4))
	var is_transient_spark: bool = bool(raw.get("is_transient_spark", false))
	var dur_sec: float = maxf(
		0.01, float(raw.get("duration_sec", 0.25 if is_transient_spark else 1.0))
	)

	if chassis_kind in ["zone", "ground_zone", "ground_wave"]:
		if raw_z < -3 or raw_z > -2:
			errors.append("Ground persistent/wave chassis must lock z_band in {-3, -2}, got %d." % raw_z)
		raw_z = clampi(raw_z, -3, -2)
	elif is_transient_spark and raw_z >= 4 and dur_sec > FOREGROUND_SPARK_MAX_DURATION_SEC + 0.0001:
		errors.append(
			"Foreground hit spark at z_band=%d exceeds %.2fs cap (got %.2fs)."
			% [raw_z, FOREGROUND_SPARK_MAX_DURATION_SEC, dur_sec]
		)
		dur_sec = FOREGROUND_SPARK_MAX_DURATION_SEC

	spec.z_band = raw_z
	spec.max_duration_sec = dur_sec
	spec.blend_mode = StringName(
		str(raw.get("blend_mode", "blend_add" if is_friendly else "blend_mix"))
	)
	spec.requires_local_uv = bool(raw.get("requires_local_uv", false))
	spec.is_pooled = bool(raw.get("is_pooled", true))

	if raw.has("material") and raw["material"] is Material:
		spec.shared_material = raw["material"] as Material
		if spec.is_pooled:
			var mat_chk: Dictionary = validate_pooled_material(spec.shared_material)
			if not bool(mat_chk.get("ok", false)):
				errors.append(str(mat_chk.get("error", "Invalid pooled material.")))

	if raw.has("texture") and raw["texture"] is Texture2D:
		spec.texture = raw["texture"] as Texture2D
		var uv_chk: Dictionary = PngValidator.validate_uv_layout(
			spec.texture, spec.requires_local_uv, spec.grid_cols, spec.grid_rows
		)
		if not bool(uv_chk.get("ok", false)):
			errors.append(str(uv_chk.get("error", "Invalid UV texture layout.")))
		if is_friendly and raw.has("image") and raw["image"] is Image:
			var sig_chk: Dictionary = PngValidator.validate_friendly_vfx_signature(
				raw["image"] as Image, spec.blend_mode
			)
			if not bool(sig_chk.get("ok", false)):
				errors.append(str(sig_chk.get("error", "Friendly VFX signature rejected.")))

	return {
		"ok": errors.is_empty(),
		"spec": spec,
		"errors": errors,
	}
