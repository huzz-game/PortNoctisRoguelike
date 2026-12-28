shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis Aland Q Embedded Axe 0.5s Impact Telegraph & Mega Explosion Shockwave.
// Mode 0 (0.50s charge): Crisp 1:1 pixel danger ring + inward-collapsing charge ring + glowing ground fissures.
// Mode 1 (0.42s blast): Expanding incandescent double-crest tidal-gold explosion shockwave.

instance uniform float effect_radius_px = 195.0;
instance uniform float rect_half_w = 212.0;
instance uniform float rect_half_h = 136.0;
instance uniform float mode : hint_range(0.0, 1.0) = 0.0;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	vec2 ep = vec2(px.x, px.y / 0.62);
	float edist = length(ep);
	float ang = atan(ep.y, ep.x);
	float u_ang = fract(ang / 6.2831853 + 1.0);
	float rad = max(48.0, effect_radius_px);

	vec4 out_col = vec4(0.0);
	if (fade_alpha > 0.01) {
		vec3 c_ink = vec3(0.18, 0.06, 0.04);
		vec3 c_amber = vec3(1.00, 0.54, 0.08);
		vec3 c_gold = vec3(1.00, 0.84, 0.30);
		vec3 c_cyan = vec3(0.42, 0.94, 1.00);
		vec3 c_hot = vec3(1.00, 0.98, 0.86);

		if (mode < 0.5) {
			// === STAGE 4: 0.50s Embedded Axe Charge Telegraph ===
			float p = clamp(progress, 0.0, 1.0);
			vec2 d_cell = floor(px * 0.5);
			float checker = mod(d_cell.x + d_cell.y, 2.0);
			if (edist < rad) {
				float fill_r = mix(rad * 0.16, rad, p);
				float in_fill = step(edist, fill_r);
				float wash_a = (0.08 + 0.22 * p * in_fill) * (0.55 + 0.45 * checker);
				out_col = vec4(mix(c_amber, c_gold, p * 0.65), wash_a);

				// 8 radiating molten ground fracture cracks charging outward from embedded axe
				float crack_f = abs(fract(u_ang * 8.0 + 0.5) - 0.5) * (6.2831853 * max(edist, 8.0) / 8.0);
				float crack_len = rad * mix(0.32, 0.96, p);
				if (edist <= crack_len && crack_f <= 1.35) {
					vec3 cc = mix(c_amber, c_hot, smoothstep(0.35, 1.0, p));
					out_col = vec4(cc, 0.88);
				}
			}

			// Outer boundary ring
			float d_out = abs(edist - (rad - 2.0));
			if (d_out <= 3.0) {
				out_col = vec4(c_ink, 0.78);
				if (d_out <= 1.6) {
					out_col = vec4(mix(c_amber, c_gold, p), 0.95);
				}
			}

			// Rapidly collapsing inward charge ring (rad -> 12px over 0.50s)
			float col_r = mix(rad, 10.0, pow(p, 1.25));
			float d_col = abs(edist - col_r);
			if (d_col <= 2.8) {
				vec3 rc = (d_col <= 1.2) ? c_hot : mix(c_cyan, c_gold, p);
				out_col = vec4(rc, 0.96);
			}

			// Pre-detonation white-gold flash spike at 0.86..1.0
			if (p > 0.84 && edist < rad * 0.65) {
				float flash_u = (p - 0.84) / 0.16;
				out_col = vec4(mix(out_col.rgb, c_hot, flash_u * 0.85), max(out_col.a, flash_u * 0.82));
			}
			out_col.a *= fade_alpha;
		} else {
			// === STAGE 5: Mega Explosion Expanding Double-Crest Shockwave ===
			float p = clamp(progress, 0.0, 1.0);
			float ease_p = 1.0 - pow(1.0 - p, 2.6);
			float front_r = mix(rad * 0.14, rad * 1.12, ease_p);
			float echo_r = front_r - 16.0;

			// Scorched molten crater glow inside blast radius
			if (edist < rad * 0.78) {
				float glow_u = smoothstep(rad * 0.78, 0.0, edist) * (1.0 - p);
				out_col = vec4(mix(c_amber, c_hot, glow_u), glow_u * 0.62);
			}

			// Primary blazing outer shockwave crest
			float d_front = abs(edist - front_r);
			if (d_front <= 5.2) {
				vec3 fc = c_amber;
				if (d_front <= 3.0) {
					fc = c_gold;
				}
				if (d_front <= 1.4) {
					fc = c_hot;
				}
				out_col = vec4(fc, 0.96);
			} else if (echo_r > 12.0 && abs(edist - echo_r) <= 2.4) {
				float seg = step(0.18, fract(u_ang * 12.0 + p * 0.4));
				if (seg > 0.5) {
					out_col = vec4(c_cyan, 0.85);
				}
			}

			out_col.a *= clamp(1.0 - p * 0.92, 0.0, 1.0) * fade_alpha;
		}
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
