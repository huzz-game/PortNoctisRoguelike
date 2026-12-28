shader_type canvas_item;
render_mode unshaded;
// Port Noctis Forged-Brass Star-Conduit Loading Progress Shader (gl_compatibility safe).
// Zero instance uniforms (zero UBO slots): per-bar state is packed into vertex COLOR:
//   COLOR.r = fill_ratio [0..1]
//   COLOR.g = complete_glow [0..1]
//   COLOR.b = bar_width_px / 1000.0 (used to snap crisp 2px pixel grid without Mixels)

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float fill_ratio = clamp(COLOR.r, 0.0, 1.0);
	float complete_glow = clamp(COLOR.g, 0.0, 1.0);
	float bar_w_px = max(64.0, COLOR.b * 1000.0);

	// Snap to crisp 2px pixel grid matching 16-bit UI craft (zero Mixels)
	float gx = max(32.0, round(bar_w_px * 0.5));
	float gy = 5.0;
	vec2 px = floor(UV * vec2(gx, gy));
	int iy = int(clamp(px.y, 0.0, gy - 1.0));
	float u_cell = (px.x + 0.5) / gx;

	// Palette anchors strictly from docs/style_anchor/palette_world_128.json
	vec3 c_void = vec3(0.031, 0.027, 0.063);        // #080710
	vec3 c_trough = vec3(0.078, 0.071, 0.149);      // #141226
	vec3 c_trough_lo = vec3(0.098, 0.137, 0.220);   // #192338
	vec3 c_tick = vec3(0.275, 0.318, 0.451);        // #465173
	vec3 c_brass_dark = vec3(0.620, 0.329, 0.137);  // #9e5423
	vec3 c_brass_mid = vec3(0.831, 0.490, 0.149);   // #d47d26
	vec3 c_amber = vec3(0.961, 0.678, 0.220);       // #f5ad38
	vec3 c_gold = vec3(1.000, 0.843, 0.388);        // #ffd763
	vec3 c_pale = vec3(1.000, 0.941, 0.659);        // #fff0a8
	vec3 c_white = vec3(1.000, 0.984, 0.902);       // #fffbe6
	vec3 c_cyan = vec3(0.549, 0.878, 0.922);        // #8ce0eb

	// Unfilled recessed glass-and-slate trough with engraved calibration ticks at 25/50/75%
	vec3 out_rgb = c_trough;
	if (iy == 0) {
		out_rgb = c_void;
	} else if (iy == 4) {
		out_rgb = c_trough_lo;
	}
	bool is_quarter_tick = (
		abs(u_cell - 0.25) < (0.8 / gx)
		|| abs(u_cell - 0.50) < (0.8 / gx)
		|| abs(u_cell - 0.75) < (0.8 / gx)
	);
	if (is_quarter_tick && (iy == 0 || iy == 4)) {
		out_rgb = c_tick;
	}

	float fill_px = round(fill_ratio * gx);
	bool is_advancing = (fill_ratio > 0.008 && fill_ratio < 0.995);

	if (fill_ratio > 0.002 && px.x < fill_px) {
		// Vertical beveled star-amber conduit gradient
		if (iy == 0) {
			out_rgb = c_pale;
		} else if (iy == 1) {
			out_rgb = c_gold;
		} else if (iy == 2) {
			out_rgb = c_amber;
		} else if (iy == 3) {
			out_rgb = c_brass_mid;
		} else {
			out_rgb = c_brass_dark;
		}

		// Continuous GPU-driven rightward starlight shimmer wave
		float wave_pos = fract(TIME * 0.42);
		float d_wave = abs(u_cell - wave_pos);
		float wrap_d = min(d_wave, 1.0 - d_wave);
		float sheen = smoothstep(0.14, 0.0, wrap_d);
		float flow_ripple = 0.5 + 0.5 * sin(px.x * 0.16 - TIME * 4.8 + float(iy) * 0.9);

		if (iy >= 1 && iy <= 3) {
			out_rgb = mix(out_rgb, c_gold, flow_ripple * 0.24);
			out_rgb = mix(out_rgb, c_pale, sheen * 0.48);
		} else if (iy == 0) {
			out_rgb = mix(out_rgb, c_white, sheen * 0.60);
		}

		// Drifting 1-cell starlight glints inside the conduit
		float drift_x = floor(px.x - TIME * 14.0);
		float h = hash12(vec2(drift_x, float(iy) * 7.3 + 1.9));
		if (h > 0.945 && iy >= 1 && iy <= 2) {
			float blink = 0.5 + 0.5 * sin(TIME * 6.5 + h * 40.0);
			out_rgb = mix(out_rgb, c_white, blink * 0.78);
		}

		// Radiant star-core leading bead at the advancing tip
		float dist_tip = fill_px - px.x;
		if (is_advancing && dist_tip <= 3.5) {
			if (dist_tip <= 1.2) {
				out_rgb = (iy >= 1 && iy <= 2) ? c_white : c_cyan;
			} else if (dist_tip <= 2.4) {
				out_rgb = mix(out_rgb, c_cyan, 0.62);
			} else {
				out_rgb = mix(out_rgb, c_pale, 0.42);
			}
		}

		// 100% completion calm harmonic breath
		if (complete_glow > 0.01) {
			float breath = 0.5 + 0.5 * sin(TIME * 3.8 - u_cell * 4.0);
			out_rgb = mix(out_rgb, c_white, complete_glow * breath * 0.34);
		}
	} else if (is_advancing && px.x >= fill_px && px.x < fill_px + 2.0 && iy >= 1 && iy <= 3) {
		// Faint 1-cell cyan starlight spill just ahead of the advancing tip
		float spill = (px.x < fill_px + 1.0) ? 0.36 : 0.14;
		out_rgb = mix(out_rgb, c_cyan, spill);
	}

	COLOR = vec4(out_rgb, 1.0);
}
