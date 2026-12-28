shader_type canvas_item;
render_mode unshaded;
// Zero-instance-uniform batched readability shader for all enemies (Normal horde to Giant Bosses).
// Packs localized 2D hit flash (8 steps x 4 palettes x 3 X-sides x 3 Y-bands), silhouette-clipped
// 1px elemental surface FX (electric / burn / frost), and status tints into exact 8-bit
// vertex COLOR (Color8) decoded via flat integer varyings:
// - 0 UBO instance uniform slots (100% safe on 16KB UBO Android devices at 300+ mobs)
// - 0 glUseProgram switches across Y-sorted Normal mobs, Elites, Mini-Bosses & Giant Bosses
// - Idle interior fast-path cuts opaque sprite texture fetches from 5 -> 1 (-80% tex bandwidth)

uniform vec4 rim_color : source_color = vec4(1.0, 0.45, 0.62, 0.65);
uniform float contrast_boost : hint_range(1.0, 1.5) = 1.16;

varying flat ivec3 v_code;
varying flat float v_alpha;

highp float hash21(highp vec2 p) {
	highp vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_code = ivec3(floor(COLOR.rgb * 255.0 + vec3(0.5)));
	v_alpha = COLOR.a;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	bool is_idle_white = (v_code.r >= 250 && v_code.g >= 250 && v_code.b >= 250);

	// Fast path: un-tinted idle interior pixels skip all 4 neighbor texture lookups & UV math
	if (is_idle_white && base.a > 0.1) {
		vec3 boosted_idle = clamp(base.rgb * contrast_boost, 0.0, 1.0);
		COLOR = vec4(boosted_idle, base.a * v_alpha);
	} else {
		int r_code = is_idle_white ? 0 : clamp(v_code.r, 0, 127);
		int flash_step = r_code & 7;
		int flash_kind = (r_code >> 3) & 3;
		int hit_side = (r_code >> 5) & 3;

		int g_code = is_idle_white ? 0 : clamp(v_code.g, 0, 127);
		int fx_step = g_code & 7;
		int fx_mode = (g_code >> 3) & 3;
		int hit_band = (g_code >> 5) & 3;

		int b_code = is_idle_white ? 0 : clamp(v_code.b, 0, 15);
		int status_code = clamp(b_code & 7, 0, 5);
		int is_crimson_flash = (b_code >> 3) & 1;

		// Only 384x192 normal-mob atlases exceed 320px width; standalone bosses (<=248px) keep 0..1 UV
		vec2 atlas_px = UV / px;
		bool is_mob_atlas = (px.x < (1.0 / 320.0));
		vec2 local_uv = UV;
		if (is_mob_atlas) {
			vec2 cell_px = mod(atlas_px, 96.0);
			if (atlas_px.y >= 96.0) {
				local_uv = clamp((cell_px - vec2(4.0)) / 88.0, vec2(0.0), vec2(1.0));
			} else {
				local_uv = clamp((cell_px - vec2(16.0)) / 64.0, vec2(0.0), vec2(1.0));
			}
		}

		float hit_flash = float(flash_step) / 7.0;
		float hit_u = 0.50;
		if (hit_side == 0) {
			hit_u = 0.26;
		} else if (hit_side == 2) {
			hit_u = 0.74;
		}
		float hit_v = 0.48;
		if (hit_band == 1) {
			hit_v = 0.26;
		} else if (hit_band == 2) {
			hit_v = 0.72;
		}
		vec2 hit_uv = vec2(hit_u, hit_v);

		vec3 hit_color = vec3(1.0, 0.98, 0.92);
		if (is_crimson_flash == 1) {
			hit_color = vec3(1.0, 0.24, 0.34);
		} else if (flash_kind == 1) {
			hit_color = vec3(1.0, 0.92, 0.52);
		} else if (flash_kind == 2) {
			hit_color = vec3(0.68, 0.96, 1.0);
		} else if (flash_kind == 3) {
			hit_color = vec3(1.0, 0.84, 0.46);
		}

		vec3 status_tint = vec3(1.0, 1.0, 1.0);
		if (status_code == 1) {
			status_tint = vec3(1.0, 0.78, 0.82);
		} else if (status_code == 2) {
			status_tint = vec3(0.80, 0.88, 1.08);
		} else if (status_code == 3) {
			status_tint = vec3(1.16, 0.82, 0.62);
		} else if (status_code == 4) {
			status_tint = vec3(0.84, 1.08, 1.24);
		} else if (status_code == 5) {
			status_tint = vec3(0.54, 0.96, 1.24);
		}

		float sprite_w_px = is_mob_atlas ? 64.0 : (1.0 / max(px.x, 0.0001));
		float hit_radius = mix(0.28, 0.42, clamp((220.0 - sprite_w_px) / 140.0, 0.0, 1.0));
		float local_core = 0.0;
		float local_mix = 0.0;
		if (flash_step > 0) {
			float d = distance(local_uv, hit_uv);
			local_core = smoothstep(hit_radius, hit_radius * 0.14, d);
			local_mix = clamp(local_core * 0.86 + 0.10, 0.0, 0.88) * hit_flash;
		}

		float surface_fx_strength = float(fx_step) / 7.0;

		if (base.a > 0.1) {
			vec3 boosted = clamp(base.rgb * contrast_boost, 0.0, 1.0);
			vec3 tinted = clamp(boosted * status_tint, 0.0, 1.25);
			vec3 final_rgb = mix(tinted, hit_color, local_mix);

			if (fx_step > 0 && fx_mode > 0) {
				float a_up = textureLod(TEXTURE, UV + vec2(0.0, -px.y), 0.0).a;
				float a_dn = textureLod(TEXTURE, UV + vec2(0.0, px.y), 0.0).a;
				float a_lt = textureLod(TEXTURE, UV + vec2(-px.x, 0.0), 0.0).a;
				float a_rt = textureLod(TEXTURE, UV + vec2(px.x, 0.0), 0.0).a;
				float inner_border = 1.0 - step(0.35, min(min(a_up, a_dn), min(a_lt, a_rt)));
				// True 1:1 sprite pixel coordinate across 64x64 mobs, 384x192 atlases & 248x236 bosses
				vec2 texel = floor(atlas_px);
				float t_step = mod(floor(TIME * 15.0), 240.0);

				if (fx_mode == 1) {
					// ELECTRIC: 1px jagged lightning arcs + inner contour pulse
					float j1 = floor(sin(texel.y * 0.38 + t_step * 1.9) * 3.0 + cos(texel.y * 0.17 - t_step * 1.3) * 2.0);
					float j2 = floor(cos(texel.x * 0.34 - t_step * 2.1) * 2.5);
					float vein_v = step(abs(fract((texel.x + j1) * 0.045 + t_step * 0.17) - 0.5), 0.026);
					float vein_h = step(abs(fract((texel.y + j2) * 0.050 - t_step * 0.21) - 0.5), 0.028);
					float seg_gate = step(0.34, hash21(floor(texel * 0.125) + vec2(t_step * 1.7, t_step * 2.3)));
					float arc_px = max(vein_v, vein_h) * seg_gate;
					float rim_pulse = inner_border * (0.48 + 0.52 * step(0.45, hash21(texel + vec2(t_step * 3.1, t_step * 1.9))));
					float elec_mix = clamp((arc_px * 0.90 + rim_pulse * 0.46) * surface_fx_strength, 0.0, 0.92);
					vec3 elec_col = mix(vec3(0.68, 0.96, 1.0), vec3(1.0, 1.0, 1.0), arc_px);
					final_rgb = mix(final_rgb, elec_col, elec_mix);
				} else if (fx_mode == 2) {
					// BURN: jittered 1x2px rising pixel embers + lower-body heat rim (zero square blocks)
					float heat_grad = smoothstep(0.24, 0.95, local_uv.y);
					float rise_t = mod(floor(TIME * 16.0), 256.0);
					vec2 rise_px = texel + vec2(0.0, rise_t);
					vec2 e_cell = floor(rise_px * 0.125);
					vec2 e_sub = rise_px - e_cell * 8.0;
					float eh = hash21(e_cell);
					float has_ember = step(0.56, eh);
					vec2 e_pos = vec2(1.0 + floor(fract(eh * 17.3) * 6.0), 1.0 + floor(fract(eh * 31.7) * 5.0));
					float dx_e = abs(e_sub.x - e_pos.x);
					float dy_e = e_sub.y - e_pos.y;
					float ember_head = step(dx_e, 0.5) * step(abs(dy_e), 0.5) * has_ember;
					float ember_tail = step(dx_e, 0.5) * step(abs(dy_e - 1.0), 0.5) * has_ember;
					float ember_px = max(ember_head, ember_tail * 0.68);
					float burn_mix = clamp((heat_grad * 0.22 + ember_px * (0.45 + heat_grad * 0.42) + inner_border * 0.34) * surface_fx_strength, 0.0, 0.86);
					vec3 burn_col = mix(vec3(1.0, 0.48, 0.12), vec3(1.0, 0.95, 0.58), ember_head);
					final_rgb = mix(final_rgb, burn_col, burn_mix);
				} else {
					// FROST: anchored 1px '+' ice-star glints + 2:1 pixel frost facets + silhouette rime
					float f_phase = mod(floor(TIME * 7.5), 128.0);
					vec2 f_cell = floor(texel * 0.125);
					vec2 f_sub = texel - f_cell * 8.0;
					float fh = hash21(f_cell);
					float twinkle = fract(fh * 7.3 + f_phase * 0.125);
					float has_glint = step(0.68, fh) * step(0.45, twinkle);
					vec2 f_pos = vec2(2.0 + floor(fract(fh * 13.7) * 4.0), 2.0 + floor(fract(fh * 29.3) * 4.0));
					vec2 fd = abs(f_sub - f_pos);
					float glint_core = step(fd.x + fd.y, 0.5) * has_glint;
					float glint_arm = step(min(fd.x, fd.y), 0.5) * step(max(fd.x, fd.y), 1.5) * has_glint;
					float diag_rime = step(abs(fract((texel.x + texel.y * 2.0) * 0.055) - 0.5), 0.028) * step(0.66, hash21(f_cell + vec2(5.0, 9.0)));
					float frost_px = max(glint_core, max(glint_arm * 0.68, diag_rime * 0.42));
					float frost_mix = clamp((0.14 + frost_px * 0.72 + inner_border * 0.46) * surface_fx_strength, 0.0, 0.86);
					vec3 frost_col = mix(vec3(0.66, 0.93, 1.0), vec3(1.0, 1.0, 1.0), glint_core);
					final_rgb = mix(final_rgb, frost_col, frost_mix);
				}
			}

			COLOR = vec4(clamp(final_rgb, 0.0, 1.0), base.a * v_alpha);
		} else {
			float a_up = textureLod(TEXTURE, UV + vec2(0.0, -px.y), 0.0).a;
			float a_dn = textureLod(TEXTURE, UV + vec2(0.0, px.y), 0.0).a;
			float a_lt = textureLod(TEXTURE, UV + vec2(-px.x, 0.0), 0.0).a;
			float a_rt = textureLod(TEXTURE, UV + vec2(px.x, 0.0), 0.0).a;
			float edge = max(max(a_up, a_dn), max(a_lt, a_rt));
			if (edge > 0.35) {
				float rim_flash = clamp(local_core * 0.95 + 0.18, 0.0, 1.0) * hit_flash;
				vec3 rim_rgb = mix(clamp(rim_color.rgb * status_tint, 0.0, 1.0), hit_color, rim_flash);
				float rim_a = mix(rim_color.a, 0.95, rim_flash);
				if (fx_step > 0 && fx_mode > 0) {
					vec2 texel = floor(atlas_px);
					float t_step = mod(floor(TIME * 15.0), 240.0);
					float spark_gate = 0.55 + 0.45 * step(0.45, hash21(texel + vec2(t_step * 2.1, t_step * 1.3)));
					vec3 s_col = vec3(0.82, 0.99, 1.0);
					if (fx_mode == 2) {
						s_col = vec3(1.0, 0.72, 0.28);
					} else if (fx_mode == 3) {
						s_col = vec3(0.76, 0.97, 1.0);
					}
					float s_mix = clamp(surface_fx_strength * spark_gate * 0.88, 0.0, 0.92);
					rim_rgb = mix(rim_rgb, s_col, s_mix);
					rim_a = max(rim_a, mix(rim_color.a, 0.96, s_mix));
				}
				COLOR = vec4(rim_rgb, rim_a * v_alpha);
			} else {
				discard;
			}
		}
	}
}
