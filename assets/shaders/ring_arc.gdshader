shader_type canvas_item;
render_mode unshaded;
// Parameterized open-bottom horseshoe HUD ring shader:
// Excludes the bottom plaque sector (6 o'clock +/- bottom_gap_half, covered by Lv.1 / Q keycap)
// so 100% of gauge progress & all 3 energy segments sit cleanly inside the visible horseshoe arc!
// - three_notches = false: continuous XP horseshoe filling clockwise from left of Lv.1 over 12 o'clock to right of Lv.1.
// - three_notches = true: 3 EXACT EQUAL visible curved energy segments across the exposed horseshoe arc
//   (1/3 = left arc up to ~10:20, 2/3 = symmetric top crown ~10:20->~1:40, 3/3 = right arc down to right edge of Q).

uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius : hint_range(0.1, 0.49) = 0.36;
uniform float outer_radius : hint_range(0.15, 0.50) = 0.48;
uniform vec4 active_color : source_color = vec4(1.0, 0.843, 0.388, 1.0);
uniform vec4 full_color : source_color = vec4(1.0, 0.984, 0.902, 1.0);
uniform vec4 bg_color : source_color = vec4(0.11, 0.13, 0.21, 0.85);
uniform bool three_notches = false;
uniform bool leave_2359_gap = false;
uniform float bottom_gap_half : hint_range(0.0, 0.25) = 0.080;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);
	if (dist < inner_radius || dist > outer_radius) {
		discard;
	}
	// Clockwise angle starting from 6 o'clock (0.0 = 6 o'clock, 0.5 = 12 o'clock, 1.0 = 6 o'clock)
	float ang = atan(centered.x, -centered.y);
	float norm_ang = fract(ang / 6.2831853);
	float seg_ang = fract(norm_ang - 0.5);

	float span = max(1.0 - 2.0 * bottom_gap_half, 0.001);
	// Metric progress 0.0..1.0 maps strictly across the exposed visible horseshoe [bottom_gap_half .. 1-bottom_gap_half],
	// while the visual start/end tucks seamlessly behind the flat horizontal top edge of Lv.1 / Q (down to 0.045)
	// so ZERO diagonal gap ever appears where the arc meets the plaque!
	float tuck_half = min(bottom_gap_half, 0.045);
	bool in_deep_gap = (seg_ang < tuck_half || seg_ang > 1.0 - tuck_half);

	if (in_deep_gap) {
		COLOR = bg_color;
	} else {
		float arc_t = (seg_ang - bottom_gap_half) / span;
		if (three_notches) {
			float d_n1 = abs(arc_t - 0.3333333);
			float d_n2 = abs(arc_t - 0.6666667);
			bool is_notch = (d_n1 < 0.019 || d_n2 < 0.019);
			bool in_left_tuck = (seg_ang < bottom_gap_half) && (fill_ratio > 0.001);
			bool in_right_tuck = (seg_ang > 1.0 - bottom_gap_half) && (fill_ratio >= 0.99);
			if (is_notch) {
				COLOR = vec4(0.031, 0.027, 0.063, 1.0);
			} else if (in_left_tuck || in_right_tuck || (arc_t >= 0.0 && arc_t <= fill_ratio)) {
				vec4 col = mix(active_color, full_color, step(0.99, fill_ratio));
				COLOR = col;
			} else {
				COLOR = bg_color;
			}
		} else {
			float max_span = leave_2359_gap && fill_ratio < 0.999 ? 0.985 : 1.0;
			bool in_left_tuck = (seg_ang < bottom_gap_half) && (fill_ratio > 0.001);
			bool in_right_tuck = (seg_ang > 1.0 - bottom_gap_half) && (fill_ratio >= 0.999);
			if (in_left_tuck || in_right_tuck || (arc_t >= 0.0 && arc_t <= fill_ratio * max_span)) {
				vec4 col = mix(active_color, full_color, step(0.99, fill_ratio));
				COLOR = col;
			} else {
				COLOR = bg_color;
			}
		}
	}
}
