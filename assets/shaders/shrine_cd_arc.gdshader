shader_type canvas_item;
render_mode unshaded;
// Crisp 1:1 world-pixel 3/4-perspective ground arc gauge for FixedShrine dwell & cooldown (gl_compatibility safe).
// Zero-UBO shared material: (fill_ratio, ring_mode * 0.5, outer_radius_px / 255.0, 1.0) packed in ColorRect.color.

varying vec4 v_params;

void vertex() {
	v_params = COLOR;
}

void fragment() {
	float fill_ratio = clamp(v_params.r, 0.0, 1.0);
	float ring_mode = v_params.g * 2.0;
	float outer_r = v_params.b > 0.002 ? floor(v_params.b * 255.0 + 0.5) : 42.0;
	float inner_r = outer_r - 6.5;
	float half_w = outer_r + 4.0;
	float half_h = ceil(outer_r * 0.62) + 4.0;
	vec2 rect_size = vec2(half_w * 2.0, half_h * 2.0);
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	vec2 ep = vec2(px.x, px.y / 0.62);
	float dist = length(ep);
	vec4 out_col = vec4(0.0);

	if (dist >= inner_r && dist <= outer_r) {
		float ang = atan(ep.x, -ep.y);
		float norm_ang = fract(ang / 6.2831853);
		bool rim = (dist < inner_r + 1.35 || dist > outer_r - 1.35);
		if (rim) {
			out_col = vec4(0.08, 0.09, 0.18, 0.84);
		} else if (norm_ang <= fill_ratio && fill_ratio > 0.002) {
			if (ring_mode < 0.5) {
				// Dwell activation: warm lantern gold -> starlight white
				vec3 dwell_col = mix(vec3(0.96, 0.68, 0.22), vec3(1.0, 0.96, 0.74), fill_ratio);
				out_col = vec4(dwell_col, 0.94);
			} else if (ring_mode < 1.5) {
				// Active sanctuary/flame pulse: bright starlight amber
				float pulse = 0.88 + 0.12 * sin(TIME * 8.0);
				out_col = vec4(vec3(1.0, 0.88, 0.44) * pulse, 0.86);
			} else {
				// Cooldown recharge arc: cool twilight teal-cyan filling clockwise
				vec3 cd_col = mix(vec3(0.24, 0.48, 0.62), vec3(0.55, 0.88, 0.92), fill_ratio);
				out_col = vec4(cd_col, 0.90);
			}
		} else {
			out_col = vec4(0.12, 0.15, 0.24, 0.62);
		}
		// 8 cardinal/diagonal brass tick notches on 1:1 world-pixel ellipse
		float tick = abs(sin(ang * 4.0));
		if (!rim && tick < 0.08) {
			out_col.rgb = mix(out_col.rgb, vec3(0.08, 0.09, 0.18), 0.55);
		}
	}
	COLOR = out_col;
}
