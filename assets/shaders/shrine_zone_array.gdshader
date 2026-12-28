shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis FixedShrine Ground Arrays (M-01 星钟台 / M-02 星油聚焰炉 / M-03 古港稳光石).
// True 1:1 World-Pixel Architectural Ground Arrays (Zero bitmap upscaling / Zero Mixels at R=240..340px!):
// - mode 0 (M-01 Star Bell, R=300px): Expanding 1:1 pixel cyan-starlight acoustic wave-crest arcs
// - mode 1 (M-02 Oil Brazier, R=240px): Molten 1:1 pixel flame-tongue perimeter & ember scorch ring
// - mode 2 (M-03 Steadfast Monolith, R=340px): Crisp 1:1 pixel starlight astrolabe sanctuary rune array
// gl_compatibility safe: no early return in fragment(), 100% shared ShaderMaterial via instance uniforms.

instance uniform float effect_radius_px = 240.0;
instance uniform float rect_half_w = 260.0;
instance uniform float rect_half_h = 166.0;
instance uniform float shrine_mode : hint_range(0.0, 2.0) = 0.0;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	// True 3/4 Low-Top-Down ground ellipse coordinate space (VIEW_SY = 0.62)
	vec2 ep = vec2(px.x, px.y / 0.62);
	float edist = length(ep);
	float ang = atan(ep.y, ep.x);
	float u_ang = fract(ang / 6.2831853 + 1.0);

	float rad = max(32.0, effect_radius_px);
	float circ = 6.2831853 * rad;
	vec4 out_col = vec4(0.0);

	if (fade_alpha > 0.01) {
		if (shrine_mode < 0.5) {
			// === M-01 STAR BELL: 1:1 pixel expanding acoustic wave-crest ===
			float ease_p = 1.0 - pow(1.0 - clamp(progress, 0.0, 1.0), 2.4);
			float front_r = mix(rad * 0.18, rad, ease_p);
			float front_circ = 6.2831853 * max(front_r, 32.0);
			float seg_cnt = max(10.0, floor(front_circ / 44.0 + 0.5));
			float seg_t = fract(u_ang * seg_cnt + progress * 0.25);
			float seg_open = step(0.14, seg_t) * (1.0 - step(0.90, seg_t));

			float d_front = abs(edist - front_r);
			float d_echo = abs(edist - (front_r - 11.0));
			float d_outer_spark = abs(edist - (front_r + 5.0));

			vec3 c_rim = vec3(0.08, 0.18, 0.34);
			vec3 c_cyan = vec3(0.42, 0.90, 0.98);
			vec3 c_white = vec3(0.94, 0.99, 1.00);
			vec3 c_gold = vec3(1.00, 0.86, 0.42);

			if (d_front <= 3.6 && seg_open > 0.5) {
				out_col = vec4(c_rim, 0.62);
				if (d_front <= 2.2) {
					out_col = vec4(c_cyan, 0.88);
				}
				if (d_front <= 1.1) {
					out_col = vec4(c_white, 0.96);
				}
			} else if (d_echo <= 1.3 && front_r > 28.0) {
				float dash = step(0.28, fract(u_ang * seg_cnt * 2.0 - progress * 0.35));
				if (dash > 0.5) {
					out_col = vec4(mix(c_cyan, c_gold, 0.35), 0.72);
				}
			} else if (d_outer_spark <= 1.0 && seg_open > 0.5) {
				float tick = step(0.82, fract(u_ang * seg_cnt * 3.0));
				if (tick > 0.5) {
					out_col = vec4(c_gold, 0.76);
				}
			}
			out_col.a *= clamp(1.0 - progress * 0.88, 0.0, 1.0) * fade_alpha;

		} else if (shrine_mode < 1.5) {
			// === M-02 OIL BRAZIER: 1:1 pixel molten fire-ring + vertical perimeter flame licks ===
			float frame_t = floor(TIME * 12.0);
			float ring_r = rad - 3.0;
			float d_ring = abs(edist - ring_r);

			// Interior subtle dithered heat wash + scattered 1px embers
			vec2 d_cell = floor(px * 0.5);
			float checker = mod(d_cell.x + d_cell.y, 2.0);
			if (edist < ring_r) {
				float edge_warm = smoothstep(0.55, 0.98, edist / ring_r);
				float wash_a = (0.06 + 0.14 * edge_warm) * (0.5 + 0.5 * checker);
				out_col = vec4(vec3(0.72, 0.20, 0.02), wash_a);

				vec2 sp_c = floor(px / 22.0);
				vec2 sp_l = fract(px / 22.0) * 22.0;
				float sp_h = hash21(sp_c + vec2(frame_t * 0.8, 4.1));
				if (sp_h > 0.88) {
					vec2 sp_p = vec2(4.0 + hash21(sp_c + vec2(2.0, frame_t)) * 14.0, 4.0 + hash21(sp_c + vec2(frame_t, 8.0)) * 14.0);
					if (max(abs(sp_l.x - sp_p.x), abs(sp_l.y - sp_p.y)) <= 1.0) {
						out_col = vec4(1.00, 0.68, 0.08, 0.84);
					}
				}
			}

			// Crisp charred border + molten orange-gold perimeter track
			if (d_ring <= 4.0) {
				out_col = vec4(vec3(0.14, 0.06, 0.04), 0.72);
				if (d_ring <= 2.3) {
					out_col = vec4(vec3(0.96, 0.24, 0.00), 0.88);
				}
				if (d_ring <= 1.1) {
					out_col = vec4(vec3(1.00, 0.64, 0.04), 0.94);
				}
			}

			// True vertical (-Y) 1:1 rising pixel flame tongues anchored strictly to ellipse top/bottom rim!
			// Avoids East/West horizontal radial smearing by computing exact vertical height above rim(x).
			if (abs(px.x) <= ring_r + 3.0) {
				float half_y = 0.62 * sqrt(max(0.0, ring_r * ring_r - px.x * px.x));
				float fy_top = (-half_y) - px.y;
				float fy_bot = (half_y) - px.y;
				float use_fy = -99.0;
				float rim_y = 0.0;
				if (fy_top >= -1.0 && fy_top <= 16.0) {
					use_fy = fy_top;
					rim_y = -half_y;
				}
				if (fy_bot >= -1.0 && fy_bot <= 16.0 && (use_fy < -50.0 || fy_bot < use_fy)) {
					use_fy = fy_bot;
					rim_y = half_y;
				}
				if (use_fy >= -1.0) {
					float rim_ang = atan(rim_y / 0.62, px.x);
					float rim_u = fract(rim_ang / 6.2831853 + 1.0);
					float tongue_cnt = max(18.0, floor(circ / 22.0 + 0.5));
					float tf = rim_u * tongue_cnt;
					float tid = floor(tf);
					float t_loc = (fract(tf) - 0.5) * 22.0; // signed arc offset in world px
					float t_h = 7.0 + floor(hash11(tid * 13.7 + frame_t * 1.7) * 8.0);
					float t_sway = floor(sin(frame_t * 0.9 + tid * 2.3) * 1.8 + 0.5);
					if (use_fy <= t_h) {
						float u_h = clamp(use_fy / max(t_h, 1.0), 0.0, 1.0);
						float hw = mix(4.0, 0.6, pow(u_h, 0.85));
						float x_d = abs(t_loc - t_sway * u_h);
						if (x_d <= hw) {
							vec3 fc = vec3(0.96, 0.24, 0.00);
							if (x_d <= hw * 0.56 && u_h < 0.70) {
								fc = vec3(1.00, 0.64, 0.04);
							}
							if (x_d <= hw * 0.26 && u_h < 0.40) {
								fc = vec3(1.00, 0.94, 0.55);
							}
							out_col = vec4(fc, 0.92);
						}
					}
				}
			}
			out_col.a *= fade_alpha;

		} else {
			// === M-03 STEADFAST MONOLITH: 1:1 pixel Starlight Sanctuary Astrolabe ===
			float spin_u = fract(u_ang + TIME * 0.035);
			float rev_u = fract(u_ang - TIME * 0.025 + 1.0);
			float outer_r = rad - 2.0;
			float inner_r = rad - 13.0;
			float mid_r = rad - 7.5;

			// Glyph/tick count scales with exact circumference so every mark is crisp 1:1 pixel art!
			float glyph_cnt = max(16.0, floor(circ / 28.0 + 0.5));
			float half_g = max(8.0, floor(glyph_cnt * 0.5));
			float gf = spin_u * glyph_cnt;
			float g_id = floor(gf);
			float g_t = fract(gf);
			float outer_seg = step(0.08, fract(rev_u * half_g)) * (1.0 - step(0.92, fract(rev_u * half_g)));

			// Subtle warm checkerboard-dithered sanctuary wash inside the astrolabe
			vec2 d_cell = floor(px * 0.5);
			float checker = mod(d_cell.x + d_cell.y, 2.0);
			if (edist < outer_r) {
				float rim_glow = smoothstep(0.65, 1.0, edist / outer_r);
				float wash_a = (0.05 + 0.10 * rim_glow) * (0.55 + 0.45 * checker);
				out_col = vec4(vec3(0.88, 0.68, 0.26), wash_a);
			}

			// Crisp 1-2px outer & inner astrolabe brass rings
			float d_out = abs(edist - outer_r);
			float d_in = abs(edist - inner_r);
			if (d_out <= 2.4 && outer_seg > 0.5) {
				out_col = vec4(vec3(0.22, 0.14, 0.06), 0.72);
				if (d_out <= 1.25) {
					out_col = vec4(vec3(1.00, 0.84, 0.36), 0.90);
				}
			}
			if (d_in <= 1.15) {
				float in_dash = step(0.22, fract(spin_u * glyph_cnt));
				if (in_dash > 0.5) {
					out_col = vec4(vec3(0.94, 0.74, 0.28), 0.76);
				}
			}

			// Rotating 1:1 pixel rune glyph ticks tucked between inner_r and outer_r
			if (edist >= inner_r + 2.0 && edist <= outer_r - 2.0) {
				float g_pat = hash11(g_id * 17.3);
				float radial_u = (edist - (inner_r + 2.0)) / max((outer_r - inner_r - 4.0), 1.0);
				bool tick_bar = abs(g_t - 0.5) < 0.07;
				bool cross_bar = (g_pat > 0.45) && abs(radial_u - 0.5) < 0.18 && abs(g_t - 0.5) < 0.22;
				bool dot_pair = (g_pat <= 0.45) && (abs(g_t - 0.34) < 0.06 || abs(g_t - 0.66) < 0.06) && abs(radial_u - 0.5) < 0.20;
				if (tick_bar || cross_bar || dot_pair) {
					out_col = vec4(vec3(1.00, 0.93, 0.58), 0.86);
				}
			}

			// 8 crisp cardinal/diagonal brass compass diamonds on the rim
			float card_f = fract(u_ang * 8.0 + 0.5) - 0.5;
			float card_arc_px = abs(card_f) * (circ / 8.0);
			float diamond_d = card_arc_px + abs(edist - mid_r);
			if (diamond_d <= 4.2) {
				out_col = vec4(vec3(1.00, 0.96, 0.72), 0.94);
			}

			float breath = 0.86 + 0.14 * sin(TIME * 4.2);
			out_col.a *= breath * fade_alpha;
		}
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
