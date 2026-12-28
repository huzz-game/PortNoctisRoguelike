shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis Beryl Q Sanctuary Spring (永昼圣泉) — Hybrid 1:1 Hand-Painted Magic Circle.
// Combines 320x320 botanical-gold outer alchemy ring (TEXTURE) with counter-rotating
// 160x160 glowing emerald-gold inner sigil (core_tex) snapped to exact pixel grid
// around dead-center (0.5, 0.5), plus luminous spell-light transmittance and 1.0s pulse waves.

uniform sampler2D core_tex : filter_nearest;
instance uniform float appear_progress : hint_range(0.0, 1.0) = 1.0;
instance uniform float pulse_progress : hint_range(0.0, 1.0) = 1.0;
instance uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float ap = clamp(appear_progress, 0.0, 1.0);
	float fa = clamp(fade_alpha, 0.0, 1.0);
	vec4 final_col = vec4(0.0);

	if (ap > 0.01 && fa > 0.01) {
		vec2 c = UV - vec2(0.5);
		float r = length(c) * 2.0;

		// 1. Outer 320x320 hand-painted alchemy ring rotating clockwise strictly around (0.5, 0.5)
		float rot_out = TIME * 0.24;
		float co = cos(rot_out);
		float so = sin(rot_out);
		vec2 uv_out = vec2(c.x * co - c.y * so, c.x * so + c.y * co) + vec2(0.5);
		uv_out = (floor(uv_out * 320.0) + vec2(0.5)) / 320.0;
		float out_bounds = step(0.0, uv_out.x) * step(uv_out.x, 1.0) * step(0.0, uv_out.y) * step(uv_out.y, 1.0);
		vec4 outer_px = texture(TEXTURE, clamp(uv_out, vec2(0.0), vec2(1.0))) * out_bounds;

		// Make dark gaps ethereal semi-transparent while keeping lush emerald leaves & gold filigree luminous
		float out_luma = dot(outer_px.rgb, vec3(0.299, 0.587, 0.114));
		float out_magic_a = outer_px.a * smoothstep(0.05, 0.34, out_luma) * 0.90;
		vec3 out_rgb = outer_px.rgb * vec3(1.06, 1.18, 1.04) + vec3(0.08, 0.24, 0.14) * smoothstep(0.20, 0.78, out_luma);

		// 2. Inner 160x160 glowing emerald-gold alchemy star core counter-rotating strictly around (0.5, 0.5)
		float rot_in = -TIME * 0.36;
		float ci = cos(rot_in);
		float si = sin(rot_in);
		vec2 c_in = c / 0.50;
		vec2 uv_in = vec2(c_in.x * ci - c_in.y * si, c_in.x * si + c_in.y * ci) + vec2(0.5);
		uv_in = (floor(uv_in * 160.0) + vec2(0.5)) / 160.0;
		float in_bounds = step(0.0, uv_in.x) * step(uv_in.x, 1.0) * step(0.0, uv_in.y) * step(uv_in.y, 1.0) * step(r, 0.52);
		vec4 core_px = texture(core_tex, clamp(uv_in, vec2(0.0), vec2(1.0))) * in_bounds;

		float core_luma = dot(core_px.rgb, vec3(0.299, 0.587, 0.114));
		float core_magic_a = core_px.a * smoothstep(0.04, 0.26, core_luma) * 0.94;
		float core_breath = 0.92 + 0.14 * sin(TIME * 4.0);
		vec3 core_rgb = core_px.rgb * vec3(1.08, 1.24, 1.08) * core_breath;

		// 3. Soft translucent emerald healing mist pool beneath the rings
		float pool_mask = smoothstep(0.98, 0.52, r);
		float center_glow = smoothstep(0.42, 0.0, r);
		vec3 pool_rgb = mix(vec3(0.16, 0.68, 0.48), vec3(0.46, 1.00, 0.72), center_glow);
		float pool_a = pool_mask * 0.18 + center_glow * 0.22;

		// Composite pool -> outer botanical ring -> inner glowing star-core
		vec3 comp_rgb = pool_rgb;
		float comp_a = pool_a;

		comp_rgb = mix(comp_rgb, out_rgb, out_magic_a);
		comp_a = max(comp_a, out_magic_a);

		comp_rgb = mix(comp_rgb, core_rgb, core_magic_a);
		comp_a = max(comp_a, core_magic_a);

		// 4. Crisp 1.0s expanding emerald-gold healing pulse wave strictly from center (0.5, 0.5)
		if (pulse_progress < 0.98) {
			float ease_p = 1.0 - pow(1.0 - clamp(pulse_progress, 0.0, 1.0), 2.0);
			float wave_r = mix(0.08, 0.98, ease_p);
			float d_wave = abs(r - wave_r);
			if (d_wave <= 0.024) {
				float wa = (1.0 - pulse_progress) * 0.92;
				vec3 wc = (d_wave <= 0.010) ? vec3(0.94, 1.00, 0.88) : vec3(0.40, 1.00, 0.70);
				comp_rgb = mix(comp_rgb, wc, wa);
				comp_a = max(comp_a, wa);
			}
		}

		// 5. Delicate rising 1:1 pixel '+' healing motes inside the sanctuary circle
		if (r < 0.90) {
			vec2 px = floor(UV * 320.0);
			vec2 cell_sz = vec2(32.0, 28.0);
			vec2 scroll_px = px + vec2(0.0, floor(TIME * 18.0));
			vec2 cid = floor(scroll_px / cell_sz);
			vec2 cloc = fract(scroll_px / cell_sz) * cell_sz;
			float ch = hash21(cid + vec2(3.7, 9.1));
			if (ch > 0.76) {
				vec2 cp = vec2(6.0 + floor(hash21(cid + vec2(1.2, 5.4)) * 20.0), 6.0 + floor(hash21(cid + vec2(7.8, 2.1)) * 16.0));
				vec2 dp = abs(cloc - cp);
				bool is_plus = (dp.x <= 0.6 && dp.y <= 2.4) || (dp.y <= 0.6 && dp.x <= 2.4);
				if (is_plus) {
					float blink = 0.55 + 0.45 * sin(TIME * 5.2 + ch * 18.0);
					comp_rgb = mix(comp_rgb, vec3(0.88, 1.00, 0.86), 0.90 * blink);
					comp_a = max(comp_a, 0.88 * blink);
				}
			}
		}

		float reveal = smoothstep(r - 0.14, r + 0.14, ap * 1.24);
		float breath = 0.92 + 0.08 * sin(TIME * 3.6);
		final_col = vec4(comp_rgb, comp_a * ap * reveal * breath * fa);
	}

	if (final_col.a <= 0.01) {
		discard;
	}
	COLOR = final_col;
}
