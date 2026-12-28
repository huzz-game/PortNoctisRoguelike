shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis W08 Alchemy Fire Flask / ★ Eternal Fire Sea (炼金火瓶 / 不熄火海) — 1:1 World-Pixel Oil Pool.
// Zero bitmap upscaling / zero Mixels at ANY radius (42px sub-pool .. 145px+ area-scaled pool):
// - Organic multi-lobed dark-tar puddle with molten ember veins & 1:1 world-pixel animated curling flames.
// - Two offset jittered flame layers break all grid regularity so flames dance organically across the pool!
// - Strict blend_mix luminance cap & zero-blue warm outer flames (never washes out z=-2 red telegraphs!).

uniform vec4 slot_params_a[14];
uniform vec4 slot_params_b[14];

varying flat vec4 v_pa;
varying flat vec4 v_pb;
varying flat float v_is_awk;

void vertex() {
	int r8 = int(floor(COLOR.r * 255.0 + 0.5));
	int g8 = int(floor(COLOR.g * 255.0 + 0.5));
	v_is_awk = step(0.5, float(g8));
	if (r8 >= 14) {
		v_pa = vec4(62.0, 82.0, 62.0, 1.0);
		v_pb = vec4(0.25, 1.0, 0.0, 0.0);
	} else {
		int idx = clamp(r8, 0, 13);
		v_pa = slot_params_a[idx];
		v_pb = slot_params_b[idx];
	}
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float pool_radius_px = v_pa.x;
	float rect_half_w = v_pa.y;
	float rect_half_h = v_pa.z;
	float grow_ratio = v_pa.w;
	float refresh_flash = v_pb.x;
	float fade_alpha = v_pb.y;
	float seed_phase = v_pb.z;

	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	// Keep visual puddle dead-centered on root_n.global_position (exact 1:1 hitbox alignment!)
	vec2 pool_px = px;
	vec2 ep = vec2(pool_px.x, pool_px.y / 0.62);
	float edist = length(ep);
	float ang = atan(ep.y, ep.x);

	float cur_r = max(14.0, pool_radius_px * clamp(grow_ratio, 0.20, 1.0));
	float is_awk = v_is_awk;
	float frame_t = floor(TIME * 12.0 + seed_phase * 5.0);

	// Organic multi-lobed puddle boundary (lobe count scales with radius, zero smooth oval!)
	float lobe_n = max(5.0, floor(cur_r / 13.0 + 0.5));
	float organic = sin(ang * lobe_n + seed_phase * 2.3) * 0.068
		+ cos(ang * (lobe_n + 2.0) - seed_phase * 1.7) * 0.045;
	float edge_n = (value_noise(pool_px * 0.075 + vec2(seed_phase * 3.1, seed_phase * 1.9)) - 0.5) * 8.0;
	float edge_r = cur_r * (0.94 + organic) + edge_n;

	vec4 out_col = vec4(0.0);

	if (fade_alpha > 0.01 && edist <= cur_r + 22.0) {
		bool inside_tar = edist <= edge_r;

		// 1. Dark molten tar puddle surface (1:1 world-pixel viscous oil swirls & glowing ember cracks)
		if (inside_tar) {
			float rim_d = edge_r - edist;
			float oil_n = value_noise(pool_px * 0.07 + vec2(seed_phase * 4.3, -frame_t * 0.04));
			float crack_n = value_noise(pool_px * 0.12 + vec2(-seed_phase * 2.7, frame_t * 0.06));
			float dither = mod(floor(px.x) + floor(px.y), 2.0);

			vec3 tar_deep = vec3(0.08, 0.06, 0.12);
			vec3 tar_mid = vec3(0.16, 0.10, 0.15);
			vec3 crust_dark = vec3(0.46, 0.13, 0.02);
			vec3 ember_orange = vec3(0.96, 0.24, 0.00);
			vec3 ember_gold = vec3(1.00, 0.64, 0.04);

			vec3 base_c = mix(tar_deep, tar_mid, step(0.48, oil_n));
			float base_a = 0.78;

			if (rim_d < 2.2) {
				base_c = vec3(0.05, 0.04, 0.08);
				base_a = 0.88;
			} else if (rim_d < 5.5) {
				float hot_rim = step(0.42 - is_awk * 0.12 - refresh_flash * 0.18, crack_n);
				base_c = mix(crust_dark, ember_orange, hot_rim);
				base_a = 0.84;
			} else {
				float vein_thr = 0.68 - is_awk * 0.09 - refresh_flash * 0.16;
				if (crack_n > vein_thr + 0.13) {
					base_c = ember_gold;
					base_a = 0.86;
				} else if (crack_n > vein_thr) {
					base_c = ember_orange;
					base_a = 0.82;
				} else if (oil_n > 0.64 && dither > 0.5) {
					base_c = crust_dark;
					base_a = 0.80;
				}
			}
			out_col = vec4(base_c, base_a);
		}

		// 2. Organic 1:1 world-pixel curling flame wisps driven by rising FBM noise (ZERO regular grid!)
		// Larger pools naturally host MORE curling flame plumes at exact 1:1 pixel resolution!
		vec2 warp_p = pool_px * vec2(0.095, 0.125) + vec2(seed_phase * 3.7, frame_t * 0.26);
		float n_a = value_noise(warp_p);
		float n_b = value_noise(warp_p * 2.1 + vec2(-frame_t * 0.14, frame_t * 0.34));
		float flame_field = n_a * 0.62 + n_b * 0.38;

		// Concentrate burning flame ribbons along molten rim & scattered interior oil pockets
		float norm_ed = edist / max(edge_r, 1.0);
		float rim_bias = smoothstep(0.55, 0.94, norm_ed) * (1.0 - smoothstep(0.95, 1.06, norm_ed));
		float pocket_bias = value_noise(pool_px * 0.055 + vec2(seed_phase * 6.1, -seed_phase * 2.3));
		float flame_heat = flame_field + rim_bias * 0.20 + (pocket_bias - 0.5) * 0.22 + is_awk * 0.05 + refresh_flash * 0.14;

		// Rising flame tongues can lick up to ~9px above the puddle's top rim without clipping
		vec2 below_px = pool_px + vec2(0.0, 7.0);
		float below_ed = length(vec2(below_px.x, below_px.y / 0.62));
		bool in_flame_zone = (edist <= edge_r * 0.96) || (below_ed <= edge_r * 0.94 && pool_px.y < 0.0);

		if (in_flame_zone && flame_heat > 0.68) {
			// Strict zero-blue warm outer flame -> saturated gold -> warm-white inner core
			vec3 f_col = vec3(0.96, 0.24, 0.00);
			float f_a = 0.88;
			if (flame_heat > 0.77) {
				f_col = vec3(1.00, 0.64, 0.04);
				f_a = 0.92;
			}
			if (flame_heat > 0.85) {
				f_col = vec3(1.00, 0.94, 0.55);
				f_a = 0.95;
			}
			out_col = vec4(f_col, f_a);
		}

		// 3. Occasional 1px rising pixel ember sparks drifting upward over the burning oil
		vec2 sp_cell = floor((px + vec2(0.0, frame_t * 2.0)) / 18.0);
		vec2 sp_loc = fract((px + vec2(0.0, frame_t * 2.0)) / 18.0) * 18.0;
		float sp_h = hash21(sp_cell + vec2(seed_phase * 11.0, 3.3));
		if (sp_h > 0.86 - is_awk * 0.04 && edist <= cur_r * 0.92) {
			vec2 sp_p = vec2(
				4.0 + hash21(sp_cell + vec2(5.1, 9.2)) * 10.0,
				4.0 + hash21(sp_cell + vec2(9.2, 5.1)) * 10.0
			);
			if (max(abs(sp_loc.x - sp_p.x), abs(sp_loc.y - sp_p.y)) <= 1.0) {
				out_col = vec4(1.00, 0.78, 0.16, 0.88);
			}
		}

		if (out_col.a > 0.01 && refresh_flash > 0.01) {
			out_col.rgb = min(vec3(1.0, 0.95, 0.65), out_col.rgb * (1.0 + refresh_flash * 0.20));
		}
		out_col.a *= fade_alpha;
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
