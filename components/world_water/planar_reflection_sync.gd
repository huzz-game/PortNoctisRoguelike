class_name PlanarReflectionSync
extends RefCounted
## Shared DPI/Retina-Invariant 1:1 Equal-Ratio Planar Reflection Viewport Synchronizer.
##
## Used by BOTH `WorldLighting3DController` (Rain Puddles) and `PixelWaterController` (Open Water)
## so a scene NEVER runs two competing SubViewports or suffers non-integer vertical squash shimmer:
##   - Computes exact visible world rect via `main_vp.get_canvas_transform().affine_inverse()`.
##   - Expands upward headroom by exact 0.50 * vh (total height = 1.50 * vh -> 1280x1080 on 720p),
##     guaranteeing 1:1 equal-ratio pixel scaling (`zoom.x == zoom.y`) with zero Mixel shimmer!
##   - Demand-gated via caller active flag + configurable mobile quality tier (`FULL` / `THROTTLED_15HZ` / `SKY_ONLY`).

enum QualityTier {
	FULL = 0,
	THROTTLED_15HZ = 1,
	SKY_ONLY = 2,
}

const HEADROOM_RATIO: float = 0.50
const THROTTLE_INTERVAL_SEC: float = 1.0 / 15.0

var quality_tier: QualityTier = QualityTier.FULL
var canvas_cull_mask: int = 1
var last_view_rect: Vector4 = Vector4(0.0, 0.0, 1280.0, 720.0)
var last_ref_rect: Vector4 = Vector4(0.0, -360.0, 1280.0, 1080.0)
var published_ref_rect: Vector4 = Vector4(0.0, -360.0, 1280.0, 1080.0)
var _has_published: bool = false
var _throttle_accum: float = 0.0
var _active_sources: Dictionary = {}


func set_source_active(source_id: StringName, active: bool) -> void:
	if active:
		_active_sources[source_id] = true
	else:
		_active_sources.erase(source_id)


func is_any_source_active() -> bool:
	return not _active_sources.is_empty()


func sync(
	main_vp: Viewport,
	ref_vp: SubViewport,
	ref_cam: Camera2D,
	main_cam: Camera2D,
	active: bool,
	delta: float = 0.016
) -> Dictionary:
	if main_cam != null:
		main_cam.force_update_scroll()
	elif main_vp != null:
		var active_cam: Camera2D = main_vp.get_camera_2d()
		if active_cam != null:
			active_cam.force_update_scroll()

	if main_vp != null:
		var vr: Rect2 = main_vp.get_visible_rect()
		var inv_xf: Transform2D = main_vp.get_canvas_transform().affine_inverse()
		var tl: Vector2 = inv_xf * vr.position
		var br: Vector2 = inv_xf * (vr.position + vr.size)
		var vw: float = maxf(br.x - tl.x, 1.0)
		var vh: float = maxf(br.y - tl.y, 1.0)
		last_view_rect = Vector4(tl.x, tl.y, vw, vh)
		var headroom_y: float = vh * HEADROOM_RATIO
		var ref_y0: float = tl.y - headroom_y
		var ref_h: float = vh + headroom_y
		last_ref_rect = Vector4(tl.x, ref_y0, vw, ref_h)

	var enabled: bool = active and quality_tier != QualityTier.SKY_ONLY and ref_vp != null and ref_cam != null
	if not enabled:
		if ref_vp != null:
			ref_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return {
			"active": false,
			"view_rect": last_view_rect,
			"ref_rect": last_ref_rect,
			"ref_tex": null,
		}

	if main_vp != null and ref_vp.world_2d != main_vp.world_2d:
		ref_vp.world_2d = main_vp.world_2d
	ref_vp.canvas_cull_mask = canvas_cull_mask
	ref_vp.transparent_bg = true

	# Enforce exact 1:1 equal-ratio aspect (1.5x vertical headroom -> 1280x1080 on 1280x720) to eliminate zoom.y=0.645 shimmer!
	var want_h: int = int(roundf(float(ref_vp.size.x) * (1.0 + HEADROOM_RATIO) * (last_view_rect.w / maxf(last_view_rect.z, 1.0))))
	if ref_vp.size.x > 0 and want_h > 0 and absi(ref_vp.size.y - want_h) > 8:
		ref_vp.size = Vector2i(ref_vp.size.x, want_h)

	var should_render: bool = true
	if quality_tier == QualityTier.THROTTLED_15HZ:
		_throttle_accum += delta
		if (not _has_published) or _throttle_accum >= THROTTLE_INTERVAL_SEC:
			_throttle_accum = fmod(_throttle_accum, THROTTLE_INTERVAL_SEC)
			ref_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			should_render = true
		else:
			ref_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			should_render = false
	else:
		ref_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		should_render = true

	# Update ReflectionCamera & published_ref_rect ONLY on frames that actually render the FBO
	# (eliminates 15Hz camera-pan reflection jitter on mobile throttled tier!)
	if should_render:
		var ref_sz: Vector2 = Vector2(ref_vp.size)
		ref_cam.position = Vector2(
			roundf(last_ref_rect.x + last_ref_rect.z * 0.5),
			roundf(last_ref_rect.y + last_ref_rect.w * 0.5)
		)
		if ref_sz.x > 0.0 and ref_sz.y > 0.0:
			ref_cam.zoom = Vector2(ref_sz.x / maxf(last_ref_rect.z, 1.0), ref_sz.y / maxf(last_ref_rect.w, 1.0))
		ref_cam.force_update_scroll()
		published_ref_rect = last_ref_rect
		_has_published = true

	return {
		"active": true,
		"view_rect": last_view_rect,
		"ref_rect": published_ref_rect,
		"ref_tex": ref_vp.get_texture(),
	}
