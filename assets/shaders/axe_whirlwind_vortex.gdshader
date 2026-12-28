shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis Aland Q Hammer-Throw Whirlwind Vortex (破渊旋风掷) — 1:1 World-Pixel 2.5D Arc Ribbon.
// Tracks the exact live angle of the spinning long-handled battleaxe, trailing a blazing
// golden-cyan crescent slash ribbon & escalating wind-shear streaks over the 5s charge spin.

instance uniform float effect_radius_px = 128.0;
instance uniform float rect_half_w = 148.0;
instance uniform float rect_half_h = 98.0;
instance uniform float spin_angle = 0.0;
instance uniform float spin_progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	vec2 ep = vec2(px.x, px.y / 0.62);
	float edist = length(ep);
	float ang = atan(ep.y, ep.x);
	float rad = max(48.0, effect_radius_px);

	vec4 out_col = vec4(0.0);
	if (fade_alpha > 0.01) {
		// Signed lag angle behind live axe head [0..TAU)
		float trail_ang = mod(spin_angle - ang, 6.2831853);
		float trail_span = mix(2.1, 3.6, spin_progress);

		vec3 c_cyan = vec3(0.36, 0.92, 1.00);
		vec3 c_gold = vec3(1.00, 0.78, 0.24);
		vec3 c_hot = vec3(1.00, 0.97, 0.80);

		// 1. Primary blazing blade-sweep crescent ribbon directly behind the battleaxe head
		float band_outer = rad - 2.0;
		float band_inner = rad * mix(0.56, 0.44, spin_progress);
		if (trail_ang <= trail_span && edist >= band_inner && edist <= band_outer) {
			float t_fade = 1.0 - (trail_ang / trail_span);
			float r_norm = (edist - band_inner) / max(band_outer - band_inner, 1.0);
			float edge_peak = smoothstep(0.15, 0.88, r_norm) * smoothstep(1.0, 0.90, r_norm);
			// Crisp pixel-stepped slash striations
			float streak = 0.72 + 0.28 * step(0.45, fract(r_norm * 5.0 + trail_ang * 1.2));
			float a_val = pow(t_fade, 1.35) * (0.25 + 0.75 * edge_peak) * streak;
			vec3 col = mix(c_cyan, c_gold, smoothstep(0.25, 0.82, r_norm));
			col = mix(col, c_hot, smoothstep(0.70, 0.98, t_fade) * smoothstep(0.55, 0.95, r_norm));
			out_col = vec4(col, clamp(a_val * (0.78 + 0.22 * spin_progress), 0.0, 0.95));
		}

		// 2. Crisp 1px outer whirlwind shock rim + fast wind-shear arcs
		float d_rim = abs(edist - (rad - 1.5));
		if (d_rim <= 1.35) {
			float wind_dash = step(0.30, fract((ang - spin_angle * 1.15) / 1.5707963));
			if (wind_dash > 0.5) {
				vec3 rc = mix(c_cyan, c_hot, spin_progress * 0.7);
				out_col = vec4(max(out_col.rgb, rc), max(out_col.a, 0.55 + 0.35 * spin_progress));
			}
		}

		// 3. Inner tightening golden momentum ring (escalates as 5s throw approaches!)
		float inner_ring_r = mix(rad * 0.52, rad * 0.34, spin_progress);
		float d_in = abs(edist - inner_ring_r);
		if (d_in <= 1.2) {
			float dash_in = step(0.22, fract((ang + spin_angle * 0.8) / 0.7853981));
			if (dash_in > 0.5) {
				out_col = vec4(max(out_col.rgb, c_gold), max(out_col.a, 0.45 + 0.45 * spin_progress));
			}
		}

		out_col.a *= fade_alpha;
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
