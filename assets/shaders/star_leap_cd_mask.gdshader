shader_type canvas_item;
render_mode blend_mix, unshaded;
// Shared circular clockwise radial pie-wipe strictly inside a skill medallion's inner chamber:
// - invert_active_countdown = false ([Space] CD): neutral grey veil clears clockwise as recovered_ratio 0->1.
// - invert_active_countdown = true  (Q active duration): neutral grey veil fills clockwise as elapsed_ratio 0->1,
//   leaving the remaining active duration sector 100% bright & unmistakable!
// - Zero skill-color tint, zero harsh sweep line, zero touch on outer bezel rim.
// 100% gl_compatibility safe (zero return in fragment()).

uniform float recovered_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float grid_cells : hint_range(8.0, 64.0) = 20.0;
uniform float clip_radius : hint_range(0.1, 0.5) = 0.3725;
uniform bool invert_active_countdown = false;

void fragment() {
	vec2 u = (floor(UV * grid_cells) + vec2(0.5)) / grid_cells;
	vec2 centered = u - vec2(0.5);
	float dist = length(centered);
	if (dist > clip_radius) {
		discard;
	}
	// Clockwise angle starting from 12 o'clock (0.0 .. 1.0)
	float norm_ang = fract(atan(centered.x, -centered.y) / 6.2831853);
	float ratio = clamp(recovered_ratio, 0.0, 1.0);
	bool show_normal = invert_active_countdown ? (norm_ang > ratio) : (norm_ang <= ratio);

	if (show_normal) {
		// Active remaining / CD recovered sector: 100% transparent -> displays exact normal bright icon!
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		// Elapsed / unrecovered CD sector: neutral muted disabled grey veil (no skill-color tint, no bright line)
		COLOR = vec4(0.32, 0.34, 0.40, 0.52);
	}
}
