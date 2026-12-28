shader_type canvas_item;
render_mode unshaded;
// Tiered 1:1 44x44 pixel-grid Rank Crest dynamic VFX shader (gl_compatibility safe, zero UBO).
// Encoding via vertex modulate COLOR (no per-instance uniforms):
//   COLOR.r = float(rank) / 10.0   (0.0 = #0, 0.1 = R1, ..., 1.0 = R10)
//   COLOR.g >= 0.75                -> standard FX active (for #0: broken/erased rift state)
//   COLOR.g in [0.25 .. 0.75)      -> #0 intact pristine dual-halo state
//   COLOR.g < 0.25                 -> FX disabled
//   COLOR.a                        -> standard node alpha
//
// Design rule:
// - Raw iron (10, 9) = ZERO glow.
// - Matte bronze + inlaid star-gem (8, 7) = NO metallic diagonal sheen and ZERO glow spill onto
//   the bronze/copper plate; ONLY the cyan/white inlaid star-gem pixels glow cleanly!
// - Polished steel/gold & #0 (6..1 & #0 broken/intact) = Universal punchy Diagonal Pixel Metallic
//   Sheen PLUS each tier's unmistakable, tier-exclusive signature pixel VFX!

void fragment() {
	vec2 grid = vec2(44.0, 44.0);
	vec2 px = floor(UV * grid);
	vec2 uv_snap = (px + vec2(0.5)) / grid;
	vec4 tex = texture(TEXTURE, uv_snap);

	int tier = int(floor(COLOR.r * 10.0 + 0.5));
	float fx_on = step(0.25, COLOR.g);
	bool is_zero_intact = (tier == 0 && COLOR.g >= 0.25 && COLOR.g < 0.75);
	float t = TIME;

	vec3 out_rgb = tex.rgb;
	float out_a = tex.a;

	vec3 col_star_white = vec3(1.0, 0.984, 0.902);
	vec3 col_gold_pale = vec3(1.0, 0.941, 0.659);
	vec3 col_gold_light = vec3(1.0, 0.843, 0.388);
	vec3 col_brass_bright = vec3(0.961, 0.678, 0.220);
	vec3 col_star_cyan = vec3(0.549, 0.878, 0.922);
	vec3 col_violet_hi = vec3(0.710, 0.549, 0.878);

	if (fx_on > 0.5 && tier <= 8) {
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float solid = step(0.5, tex.a);
		float metal_mask = clamp((lum - 0.14) / 0.45, 0.0, 1.0) * solid;
		vec2 rel = px - vec2(21.5, 21.5);
		float dist = length(rel);
		float ang = atan(rel.y, rel.x);

		// Strict cyan/starlight gem mask (never matches warm yellow/brown copper pixels!)
		float is_cyan = step(0.06, tex.b - tex.r) * step(0.04, tex.g - tex.r);
		float is_star_white = step(0.88, lum) * step(tex.r - tex.b, 0.14);
		float gem_mask = max(is_cyan, is_star_white * step(dist, 8.5)) * solid;
		float core_mask = clamp(1.0 - dist / 14.5, 0.0, 1.0) * max(is_cyan, step(0.65, lum)) * solid;

		vec2 off2 = vec2(2.0) / grid;
		float a_n = texture(TEXTURE, uv_snap + vec2(0.0, -off2.y)).a;
		float a_s = texture(TEXTURE, uv_snap + vec2(0.0, off2.y)).a;
		float a_w = texture(TEXTURE, uv_snap + vec2(-off2.x, 0.0)).a;
		float a_e = texture(TEXTURE, uv_snap + vec2(off2.x, 0.0)).a;
		float near_edge = 1.0 - step(0.5, a_n * a_s * a_w * a_e);
		float rim_mask = near_edge * step(0.18, lum) * solid;

		// =====================================================================
		// UNIVERSAL METALLIC DIAGONAL SHEEN — ONLY for Polished Steel/Gold (6..1 & #0)!
		// Strictly excluded from matte bronze tiers 8 & 7!
		// =====================================================================
		if (tier <= 6) {
			float sheen_period = (tier <= 2) ? 2.0 : 2.35;
			float sheen_dur = 0.64;
			float sheen_phase = mod(t, sheen_period) / sheen_dur;
			if (sheen_phase >= 0.0 && sheen_phase <= 1.0 && metal_mask > 0.02) {
				float sheen_pos = -12.0 + sheen_phase * 76.0;
				float ad = abs((px.x + px.y * 0.74) - sheen_pos);
				if (ad < 3.6) {
					float band = (ad < 1.5) ? 0.96 : 0.56;
					vec3 sheen_col = col_gold_pale;
					if (tier == 0) {
						sheen_col = is_zero_intact ? col_star_white : col_violet_hi;
					} else if (tier == 6 || tier == 5) {
						sheen_col = col_star_white;
					}
					out_rgb = mix(out_rgb, sheen_col, clamp(band * (0.55 + 0.45 * metal_mask), 0.0, 0.96));
				}
			}
		}

		// =====================================================================
		// PER-TIER EXCLUSIVE SIGNATURE EFFECT:
		// =====================================================================

		// Tier 8 (旧铜圆徽): ONLY the central inlaid cyan star gently breathes (zero sheen, zero copper spill!)
		if (tier == 8 && gem_mask > 0.5 && dist < 9.5) {
			float pulse8 = 0.5 + 0.5 * sin(t * 2.5);
			out_rgb = mix(out_rgb, col_star_white, pulse8 * 0.72);
		}

		// Tier 7 (青铜星盘): ONLY the center cyan diamond + 4 cardinal cyan gems pulse in sequence
		// (zero metallic sheen, ZERO light spilling onto the matte yellow-bronze disc!)
		if (tier == 7 && gem_mask > 0.5) {
			float pulse7 = 0.5 + 0.5 * sin(t * 3.1);
			if (dist < 9.0) {
				// Center cyan-white diamond brightens cleanly
				out_rgb = mix(out_rgb, col_star_white, pulse7 * 0.85);
			} else {
				// 4 cardinal cyan gems echo clockwise with crisp crystal twinkle
				float ang_norm = mod((ang + 3.1415926) / 1.5707963, 4.0);
				float seq7 = mod(t * 2.0, 4.0);
				float dt7 = abs(ang_norm - seq7);
				dt7 = min(dt7, 4.0 - dt7);
				float gem_echo = max(pulse7 * 0.45, (dt7 < 0.75) ? (1.0 - dt7 / 0.75) * 0.95 : 0.0);
				out_rgb = mix(out_rgb, col_star_white, gem_echo);
			}
		}

		// Tier 6 (银钢星环): Twin Bright Ice-Silver Comets Orbiting Outer Steel Ring
		if (tier == 6 && solid > 0.5 && dist >= 11.5 && lum > 0.18) {
			float orb = mod(t * 2.8, 6.2831853);
			float d1 = abs(atan(sin(ang - orb), cos(ang - orb)));
			float d2 = abs(atan(sin(ang - (orb + 3.1415926)), cos(ang - (orb + 3.1415926))));
			float d_min = min(d1, d2);
			if (d_min < 0.72) {
				float k = (1.0 - d_min / 0.72);
				out_rgb = mix(out_rgb, (d_min < 0.25) ? col_star_white : col_star_cyan, k * 0.95);
			}
		}

		// Tier 5 (四方星仪): 4 Corner Cyan Star-Anchors Sequential Clockwise Ignition!
		if (tier == 5) {
			float seq = mod(t * 2.2, 4.0);
			for (int c_idx = 0; c_idx < 4; c_idx++) {
				vec2 cp = vec2(9.0, 9.0);
				if (c_idx == 1) {
					cp = vec2(34.0, 9.0);
				} else if (c_idx == 2) {
					cp = vec2(34.0, 34.0);
				} else if (c_idx == 3) {
					cp = vec2(9.0, 34.0);
				}
				float dt_c = abs(seq - float(c_idx));
				dt_c = min(dt_c, 4.0 - dt_c);
				if (dt_c < 0.75) {
					float k = 1.0 - dt_c / 0.75;
					vec2 dp = abs(px - cp);
					float r_c = length(px - cp);
					if (r_c <= 5.2 && solid > 0.5 && lum > 0.16) {
						out_rgb = mix(out_rgb, col_star_white, k * (1.0 - r_c / 5.5) * 0.95);
					}
					float arm = floor(k * 3.2 + 0.3);
					if (((dp.x < 0.5 && dp.y <= arm) || (dp.y < 0.5 && dp.x <= arm)) && arm >= 1.0) {
						out_rgb = (dp.x + dp.y < 1.5) ? col_star_white : col_star_cyan;
						out_a = 1.0;
					}
				}
			}
		}

		// Tier 4 (金羽护盾): Diamond Shield-Contour Pulse Wave (follows V-shield geometry!) + Heart Cross-Star Burst
		if (tier == 4) {
			float d_wave = fract(t * 0.56) * 24.0;
			float shield_d = abs(rel.x) * 1.15 + abs(rel.y) * 0.92;
			float on_d = step(abs(shield_d - d_wave), 1.45) * solid * step(0.18, lum);
			float d_fade = 1.0 - d_wave / 24.0;
			out_rgb = mix(out_rgb, col_gold_pale, on_d * d_fade * 0.92);
			float pulse4 = 0.5 + 0.5 * sin(t * 3.0);
			out_rgb = mix(out_rgb, col_star_cyan, clamp(core_mask * pulse4 * 0.85, 0.0, 0.92));
			float sp_c = mod(t, 1.82);
			if (sp_c < 0.52) {
				float u = sp_c / 0.52;
				float arm = floor(((u < 0.5) ? u * 2.0 : (1.0 - u) * 2.0) * 4.5 + 0.4);
				vec2 dp = abs(px - vec2(21.0, 21.0));
				if (((dp.x < 0.5 && dp.y <= arm) || (dp.y < 0.5 && dp.x <= arm)) && arm >= 1.0) {
					out_rgb = (dp.x + dp.y < 1.5) ? col_star_white : col_star_cyan;
					out_a = 1.0;
				}
			}
		}

		// Tier 3 (小冠金翼): Curved Radial Feather-Fan Shimmer (sweeps upward along V-wings!) + Star-Core & Crown Glint
		if (tier == 3) {
			// Wing-fan polar angle: 0 at bottom (y>0), PI at top (y<0), symmetric left & right!
			float wing_ang = atan(abs(rel.x), rel.y);
			float fan_pos = 0.65 + fract(t * 0.58) * 2.15;
			float on_wing = step(abs(wing_ang - fan_pos), 0.34) * step(9.5, dist) * solid * step(0.22, lum);
			out_rgb = mix(out_rgb, col_star_white, on_wing * 0.92);
			float pulse3 = 0.5 + 0.5 * sin(t * 3.2);
			out_rgb = mix(out_rgb, col_star_cyan, clamp(core_mask * pulse3 * 0.88, 0.0, 0.94));
			float cr_c = mod(t + 0.6, 2.0);
			if (cr_c < 0.46) {
				float u3 = cr_c / 0.46;
				float arm3 = floor(((u3 < 0.5) ? u3 * 2.0 : (1.0 - u3) * 2.0) * 3.4 + 0.35);
				vec2 dp3 = abs(px - vec2(22.0, 10.0));
				if (((dp3.x < 0.5 && dp3.y <= arm3) || (dp3.y < 0.5 && dp3.x <= arm3)) && arm3 >= 1.0) {
					out_rgb = (dp3.x + dp3.y < 1.5) ? col_star_white : col_gold_pale;
					out_a = 1.0;
				}
			}
		}

		// Tier 2 (双羽金冠): 3-Tip Crown Sequential Glints + Golden Perimeter Rim Orbit
		if (tier == 2) {
			if (rim_mask > 0.5) {
				float orb = mod(t * 2.6, 6.2831853);
				float d1 = abs(atan(sin(ang - orb), cos(ang - orb)));
				float d2 = abs(atan(sin(ang - (orb + 3.1415926)), cos(ang - (orb + 3.1415926))));
				float d_min = min(d1, d2);
				if (d_min < 0.82) {
					out_rgb = mix(out_rgb, col_star_white, (1.0 - d_min / 0.82) * 0.92);
				}
			}
			float c_seq = mod(t * 2.4, 3.0);
			for (int k = 0; k < 3; k++) {
				vec2 tip = vec2(16.0, 10.0);
				if (k == 1) {
					tip = vec2(22.0, 7.0);
				} else if (k == 2) {
					tip = vec2(28.0, 10.0);
				}
				float dt_k = abs(c_seq - float(k));
				dt_k = min(dt_k, 3.0 - dt_k);
				if (dt_k < 0.55) {
					float arm = floor((1.0 - dt_k / 0.55) * 3.5 + 0.4);
					vec2 dp = abs(px - tip);
					if (((dp.x < 0.5 && dp.y <= arm) || (dp.y < 0.5 && dp.x <= arm)) && arm >= 1.0) {
						out_rgb = (dp.x + dp.y < 1.5) ? col_star_white : col_gold_pale;
						out_a = 1.0;
					}
				}
			}
		}

		// Tier 1 (无日首席): Rotating 8-Ray Sovereign Sunburst + Dual Star/Crown Cross-Glints + Rising Gold Stardust
		if (tier == 1) {
			if (solid > 0.5 && lum > 0.18) {
				float rays = pow(max(0.0, cos((ang - t * 1.45) * 4.0)), 6.0);
				float ray_mask = rays * smoothstep(3.0, 14.0, dist) * 0.55;
				out_rgb = mix(out_rgb, col_gold_pale, ray_mask);
			}
			if (rim_mask > 0.5) {
				float orb = mod(t * 2.9, 6.2831853);
				float d1 = abs(atan(sin(ang - orb), cos(ang - orb)));
				float d2 = abs(atan(sin(ang - (orb + 3.1415926)), cos(ang - (orb + 3.1415926))));
				float d_min = min(d1, d2);
				if (d_min < 0.88) {
					out_rgb = mix(out_rgb, col_star_white, (1.0 - d_min / 0.88) * 0.95);
				}
			}
			// Dual alternating pixel cross-star glints (Star Heart + Crown Apex)
			float sp1 = mod(t, 1.75);
			if (sp1 < 0.54) {
				float u = sp1 / 0.54;
				float arm = floor(((u < 0.5) ? u * 2.0 : (1.0 - u) * 2.0) * 5.0 + 0.4);
				vec2 dp = abs(px - vec2(22.0, 23.0));
				if (((dp.x < 0.5 && dp.y <= arm) || (dp.y < 0.5 && dp.x <= arm)) && arm >= 1.0) {
					out_rgb = (dp.x + dp.y < 2.0) ? col_star_white : col_gold_light;
					out_a = 1.0;
				}
			}
			float sp2 = mod(t + 0.88, 1.75);
			if (sp2 < 0.48) {
				float u2 = sp2 / 0.48;
				float arm2 = floor(((u2 < 0.5) ? u2 * 2.0 : (1.0 - u2) * 2.0) * 3.8 + 0.4);
				vec2 dp2 = abs(px - vec2(22.0, 7.0));
				if (((dp2.x < 0.5 && dp2.y <= arm2) || (dp2.y < 0.5 && dp2.x <= arm2)) && arm2 >= 1.0) {
					out_rgb = (dp2.x + dp2.y < 1.5) ? col_star_white : col_gold_pale;
					out_a = 1.0;
				}
			}
			// 4 crisp 1x1px rising golden stardust motes
			float p1 = fract((t + 0.00) / 1.85);
			vec2 m1 = vec2(9.0 + floor(sin(p1 * 6.283) * 1.5 + 0.5), floor(28.0 - p1 * 25.0));
			if (p1 < 0.86 && abs(px.x - m1.x) < 0.5 && abs(px.y - m1.y) < 0.5) {
				out_rgb = (p1 < 0.45) ? col_star_white : col_gold_light;
				out_a = 1.0;
			}
			float p2 = fract((t + 0.48) / 2.05);
			vec2 m2 = vec2(34.0 + floor(sin(p2 * 6.283) * 1.5 + 0.5), floor(29.0 - p2 * 26.0));
			if (p2 < 0.86 && abs(px.x - m2.x) < 0.5 && abs(px.y - m2.y) < 0.5) {
				out_rgb = (p2 < 0.45) ? col_gold_pale : col_star_cyan;
				out_a = 1.0;
			}
			float p3 = fract((t + 0.96) / 1.70);
			vec2 m3 = vec2(17.0 + floor(cos(p3 * 6.283) * 1.5 + 0.5), floor(21.0 - p3 * 19.0));
			if (p3 < 0.82 && abs(px.x - m3.x) < 0.5 && abs(px.y - m3.y) < 0.5) {
				out_rgb = col_star_white;
				out_a = 1.0;
			}
			float p4 = fract((t + 1.38) / 1.95);
			vec2 m4 = vec2(27.0 + floor(cos(p4 * 6.283) * 1.5 + 0.5), floor(22.0 - p4 * 20.0));
			if (p4 < 0.82 && abs(px.x - m4.x) < 0.5 && abs(px.y - m4.y) < 0.5) {
				out_rgb = col_gold_light;
				out_a = 1.0;
			}
		}

		// Tier 0 (#0): Two distinct narrative states — Intact Pristine vs Broken/Erased Rift!
		if (tier == 0) {
			float pulse0 = 0.5 + 0.5 * sin(t * 3.3);
			out_rgb = mix(out_rgb, col_star_white, clamp(core_mask * pulse0 * 0.90, 0.0, 0.95));
			if (is_zero_intact) {
				// #0 Intact: Counter-rotating Gold + Cyan Twin Eclipse Halos + Grand Dawn Cross-Glint
				if (solid > 0.5 && dist >= 12.0 && lum > 0.10) {
					float orb_a = mod(t * 2.4, 6.2831853);
					float orb_b = mod(-t * 2.4, 6.2831853);
					float da = abs(atan(sin(ang - orb_a), cos(ang - orb_a)));
					float db = abs(atan(sin(ang - orb_b), cos(ang - orb_b)));
					if (da < 0.85) {
						out_rgb = mix(out_rgb, col_gold_pale, (1.0 - da / 0.85) * 0.94);
					}
					if (db < 0.85) {
						out_rgb = mix(out_rgb, col_star_cyan, (1.0 - db / 0.85) * 0.90);
					}
				}
			} else {
				// #0 Broken (Erased): Reverse Violet Rift Arc + Fractured Cyan Spark Flicker
				if (solid > 0.5 && dist >= 11.5 && lum > 0.08) {
					float ecl = mod(-t * 2.6, 6.2831853);
					float d1 = abs(atan(sin(ang - ecl), cos(ang - ecl)));
					float d2 = abs(atan(sin(ang - (ecl + 3.1415926)), cos(ang - (ecl + 3.1415926))));
					float dm = min(d1, d2);
					if (dm < 1.05) {
						out_rgb = mix(out_rgb, col_violet_hi, (1.0 - dm / 1.05) * 0.96);
					}
				}
				// Intermittent cyan rift spark at the fracture notch (~lower-left)
				float f_flick = step(0.72, fract(t * 2.7));
				if (f_flick > 0.5 && abs(px.x - 10.0) < 1.0 && abs(px.y - 31.0) < 1.0) {
					out_rgb = col_star_cyan;
					out_a = 1.0;
				}
			}
			// Crisp Cyan-White Dawn Cross-Star Glint at center
			float sp0 = mod(t, 1.80);
			if (sp0 < 0.54) {
				float u0 = sp0 / 0.54;
				float arm0 = floor(((u0 < 0.5) ? u0 * 2.0 : (1.0 - u0) * 2.0) * 4.8 + 0.4);
				vec2 dp0 = abs(px - vec2(22.0, 22.0));
				if (((dp0.x < 0.5 && dp0.y <= arm0) || (dp0.y < 0.5 && dp0.x <= arm0)) && arm0 >= 1.0) {
					out_rgb = (dp0.x + dp0.y < 1.5) ? col_star_white : col_star_cyan;
					out_a = 1.0;
				}
			}
		}
	}

	COLOR = vec4(out_rgb, out_a * COLOR.a);
}
