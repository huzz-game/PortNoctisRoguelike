shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis W05 Thunder Spire (落雷星针 / ★ 天穹雷狱) — 1:1 World-Pixel Fractal Thunder Zone.
// Zero bitmap upscaling / zero Mixels at ANY radius (78px..245px+):
// - Line widths & spark sizes remain strictly 1-2px in world pixels.
// - Continuous piecewise-linear jagged perimeter arcs + forked interior lightning bolts
//   whose segment/bolt counts scale naturally with zone_radius_px (zero wheel/spiderweb grid!).
// - gl_compatibility safe: no early return in fragment(), 100% batched via shared 32-bit uniform arrays.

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
		v_pa = vec4(78.0, 104.0, 68.0, 1.0);
		v_pb = vec4(0.35, 1.0, 0.0, 0.25);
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
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float zone_radius_px = v_pa.x;
	float rect_half_w = v_pa.y;
	float rect_half_h = v_pa.z;
	float unfold_ratio = v_pa.w;
	float flash_amount = v_pb.x;
	float fade_alpha = v_pb.y;
	float seed_phase = v_pb.z;
	float pull_ratio = v_pb.w;

	// True 1:1 world-pixel coordinates centered at spire foot (0, 0)
	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	vec2 px = floor(UV * rect_size) + 0.5 - rect_size * 0.5;
	// 3/4 Low-Top-Down ground ellipse coordinate space (VIEW_SY = 0.62)
	vec2 ep = vec2(px.x, px.y / 0.62);
	float edist = length(ep);
	float ang = atan(ep.y, ep.x);
	float u_ang = fract(ang / 6.2831853 + 1.0);

	float pull_p = clamp(pull_ratio, 0.0, 1.0);
	float pull_shrink = 1.0 - 0.28 * pull_p * pull_p;
	float cur_r = max(14.0, zone_radius_px * clamp(unfold_ratio, 0.12, 1.0) * pull_shrink);
	float is_awk = v_is_awk;
	// Screen-space radial width compensation so top/bottom 0.62 ellipse arcs never thin out!
	float y_comp = mix(1.0, 1.48, sin(ang) * sin(ang));

	// Stepped 14fps pixel-art animation clock
	float frame_t = floor(TIME * 14.0 + seed_phase * 3.7);
	float slow_t = floor(TIME * 7.0 + seed_phase * 2.1);

	vec4 out_col = vec4(0.0);

	if (edist <= cur_r + 16.0 && fade_alpha > 0.01) {
		float circ = 6.2831853 * max(cur_r, 24.0);

		// 1. Perimeter fractal lightning arcs: high-frequency jagged segments scaling with circumference!
		float seg_cnt = max(10.0, floor(circ / 24.0 + 0.5));
		float seg_f = u_ang * seg_cnt;
		float seg_id = floor(seg_f);
		float seg_t = fract(seg_f);
		float next_id = mod(seg_id + 1.0, seg_cnt);

		// Continuous sharp V/W kinks along each perimeter segment (endpoint-matched!)
		float r_off0 = (hash11(seg_id * 13.7 + frame_t * 1.9 + seed_phase) - 0.5) * 10.0;
		float r_off1 = (hash11(next_id * 13.7 + frame_t * 1.9 + seed_phase) - 0.5) * 10.0;
		float r_q1 = (hash11(seg_id * 29.3 + frame_t * 3.1 + seed_phase * 2.0) - 0.5) * 15.0;
		float r_q2 = (hash11(seg_id * 47.7 + frame_t * 2.7 + seed_phase * 3.0) - 0.5) * 13.0;
		float arc_r_off = 0.0;
		if (seg_t < 0.34) {
			arc_r_off = mix(r_off0, r_q1, seg_t / 0.34);
		} else if (seg_t < 0.67) {
			arc_r_off = mix(r_q1, r_q2, (seg_t - 0.34) / 0.33);
		} else {
			arc_r_off = mix(r_q2, r_off1, (seg_t - 0.67) / 0.33);
		}
		// Deliberate crackling gaps (~18% broken segments) so it NEVER reads as a smooth geometric circle
		float seg_alive = step(0.18, hash11(seg_id * 7.1 + frame_t * 2.3 + seed_phase));
		float d_main_arc = abs(edist - (cur_r - 2.0 + arc_r_off));

		// Secondary staggered crackling double-filament hugging the perimeter
		float seg2_cnt = max(12.0, floor(circ / 36.0 + 0.5));
		float seg2_f = fract(u_ang + 0.04 * sin(slow_t * 1.3)) * seg2_cnt;
		float seg2_id = floor(seg2_f);
		float seg2_t = fract(seg2_f);
		float r2_a = (hash11(seg2_id * 19.1 + frame_t * 2.7 + seed_phase * 1.3) - 0.5) * 12.0;
		float r2_m = (hash11(seg2_id * 37.3 + frame_t * 1.9 + seed_phase * 2.3) - 0.5) * 16.0;
		float r2_b = (hash11(mod(seg2_id + 1.0, seg2_cnt) * 19.1 + frame_t * 2.7 + seed_phase * 1.3) - 0.5) * 12.0;
		float r2_off = (seg2_t < 0.5) ? mix(r2_a, r2_m, seg2_t * 2.0) : mix(r2_m, r2_b, (seg2_t - 0.5) * 2.0);
		float seg2_alive = step(0.46, hash11(seg2_id * 11.3 + frame_t * 1.7 + seed_phase));
		float d_sec_arc = abs(edist - (cur_r - 8.5 + r2_off));

		// 2. Continuous jagged forked lightning bolts radiating from the planted spire (interpolated vertices!)
		float bolt_slots = max(4.0, floor(cur_r / 28.0 + 0.5));
		float sp_ang_shift = hash11(frame_t * 0.73 + seed_phase) * 0.85;
		float sp_f = fract(u_ang + sp_ang_shift) * bolt_slots;
		float sp_id = floor(sp_f);
		float sp_sector = 6.2831853 / bolt_slots;
		float sp_local_a = (fract(sp_f) - 0.5) * sp_sector;
		// Only ~35-55% of angular slots fire on any given frame so bolts flash organically (not a spoked wheel!)
		float sp_alive = step(0.62 - is_awk * 0.14 - flash_amount * 0.24, hash11(sp_id * 17.3 + frame_t * 2.9 + seed_phase));
		float sp_max_r = cur_r * (0.64 + 0.34 * hash11(sp_id * 5.7 + frame_t * 0.5 + seed_phase));
		// Interpolate between consecutive radial vertices (16px step) for continuous crisp zigzag bolts!
		float r_step = edist / 16.0;
		float r_i0 = floor(r_step);
		float r_frac = fract(r_step);
		float zig0 = (hash11(sp_id * 31.1 + r_i0 * 7.3 + frame_t * 1.3 + seed_phase) - 0.5) * 18.0 * smoothstep(8.0, 26.0, edist);
		float zig1 = (hash11(sp_id * 31.1 + (r_i0 + 1.0) * 7.3 + frame_t * 1.3 + seed_phase) - 0.5) * 18.0 * smoothstep(8.0, 26.0, edist + 16.0);
		float bolt_lat = sp_local_a * edist;
		float d_bolt = abs(bolt_lat - mix(zig0, zig1, r_frac));
		// Secondary side-fork branching off mid-bolt
		float fork_start = sp_max_r * 0.45;
		float fork_sign = (hash11(sp_id * 53.1 + frame_t) > 0.5) ? 1.0 : -1.0;
		float fork_off = mix(zig0, zig1, r_frac) + fork_sign * max(0.0, edist - fork_start) * 0.42;
		float d_fork = abs(bolt_lat - fork_off);
		float bolt_in_range = sp_alive * step(10.0, edist) * step(edist, sp_max_r);
		float bolt_core = bolt_in_range * (1.0 - step(1.15, d_bolt));
		float bolt_glow = bolt_in_range * (1.0 - step(2.45, d_bolt));
		float fork_hit = bolt_in_range * step(fork_start, edist) * step(edist, fork_start + 34.0) * (1.0 - step(1.05, d_fork));

		// 3. Random crawling surface arcs inside larger zones (no rigid concentric ring!)
		vec2 arc_cell = floor(px / 34.0);
		vec2 arc_loc = fract(px / 34.0) * 34.0 - vec2(17.0);
		float cell_h = hash21(arc_cell + vec2(frame_t * 1.1, seed_phase * 5.0));
		float surface_arc = 0.0;
		if (cell_h > 0.80 - is_awk * 0.06 - flash_amount * 0.12 && edist < cur_r - 12.0 && edist > 14.0) {
			float ca = hash21(arc_cell + vec2(3.7, frame_t)) * 6.2831853;
			vec2 cdir = vec2(cos(ca), sin(ca));
			float proj_t = dot(arc_loc, cdir);
			float perp_d = dot(arc_loc, vec2(-cdir.y, cdir.x));
			float kink = sin(proj_t * 0.45 + cell_h * 19.0) * 3.2;
			if (abs(proj_t) < 12.0 && abs(perp_d - kink) < 1.15) {
				surface_arc = 1.0;
			}
		}

		// 4. Crisp 1:1 world-pixel crackling static sparks (constant per-area density!)
		vec2 spark_cell = floor(px / 18.0);
		vec2 spark_in = fract(px / 18.0) * 18.0;
		float spk_h = hash21(spark_cell + vec2(frame_t * 1.7, seed_phase * 9.0));
		vec2 spk_pt = vec2(
			3.0 + hash21(spark_cell + vec2(11.3, frame_t)) * 12.0,
			3.0 + hash21(spark_cell + vec2(frame_t, 27.1)) * 12.0
		);
		float d_spk = max(abs(spark_in.x - spk_pt.x), abs(spark_in.y - spk_pt.y));
		float spark_hit = step(0.86 - flash_amount * 0.10, spk_h) * step(edist, cur_r - 5.0) * step(10.0, edist) * (1.0 - step(1.15, d_spk));

		// 5. Subtle 2px checkerboard-dithered floor field wash (NEVER obscures entities or z=-2 telegraphs)
		float norm_r = clamp(edist / cur_r, 0.0, 1.2);
		vec2 d_cell = floor(px * 0.5);
		float checker = mod(d_cell.x + d_cell.y, 2.0);
		float floor_band = smoothstep(0.14, 0.94, norm_r) * (1.0 - smoothstep(0.94, 1.02, norm_r));
		float floor_alpha = (0.06 + 0.12 * floor_band + 0.08 * flash_amount) * (0.55 + 0.45 * checker) * step(edist, cur_r);

		// Combine masks with crisp 1:1 pixel line hierarchy (gradient-compensated on top/bottom!)
		float main_core = seg_alive * (1.0 - step(1.25 * y_comp, d_main_arc));
		float main_glow = seg_alive * (1.0 - step(2.85 * y_comp, d_main_arc));
		float main_rim = seg_alive * (1.0 - step(4.30 * y_comp, d_main_arc));
		float sec_hit = seg2_alive * (1.0 - step(1.25 * y_comp, d_sec_arc));

		// Pre-finale Awakened centripetal suction ring racing inward during pull_ratio > 0
		float suction_core = 0.0;
		if (pull_p > 0.02) {
			float in_wave = fract(pull_p * 2.4);
			float r_in = cur_r * (1.0 - in_wave * 0.78);
			float d_in = abs(edist - r_in);
			float dash_ok = step(0.32, fract(u_ang * 10.0 + frame_t * 0.27));
			suction_core = dash_ok * (1.0 - step(1.55 * y_comp, d_in)) * smoothstep(0.0, 0.18, pull_p);
		}

		// Palette locked to Port Noctis 128-color Friendly Starlight/Thunder grammar (ZERO crimson!)
		vec3 col_shadow = mix(vec3(0.08, 0.14, 0.30), vec3(0.24, 0.14, 0.05), is_awk);
		vec3 col_mid = mix(vec3(0.26, 0.84, 0.96), vec3(1.00, 0.68, 0.10), is_awk);
		vec3 col_core = mix(vec3(0.92, 0.99, 1.00), vec3(1.00, 0.96, 0.72), is_awk);
		vec3 col_fork = mix(vec3(0.56, 0.95, 1.00), vec3(0.68, 0.96, 1.00), is_awk);
		vec3 col_wash = mix(vec3(0.14, 0.44, 0.62), vec3(0.54, 0.36, 0.08), is_awk);

		vec3 rgb = col_wash;
		float a = floor_alpha;

		if (main_rim > 0.5) {
			rgb = col_shadow;
			a = max(a, 0.54);
		}
		if (sec_hit > 0.5 || bolt_glow > 0.5 || fork_hit > 0.5) {
			rgb = mix(col_mid, col_fork, 0.50);
			a = max(a, 0.74);
		}
		if (main_glow > 0.5) {
			rgb = col_mid * (1.0 + flash_amount * 0.16 + pull_p * 0.14);
			a = max(a, 0.90);
		}
		if (bolt_core > 0.5 || surface_arc > 0.5) {
			rgb = mix(col_fork, col_core, 0.65);
			a = max(a, 0.90);
		}
		if (main_core > 0.5 || spark_hit > 0.5 || suction_core > 0.5) {
			rgb = col_core;
			a = max(a, 0.96);
		}

		// Bright crackling corner node where perimeter segments join
		float node_d = min(seg_t, 1.0 - seg_t) * (circ / seg_cnt);
		if (seg_alive > 0.5 && node_d < 2.2 && d_main_arc < 2.6) {
			rgb = col_core;
			a = max(a, 0.96);
		}

		out_col = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), clamp(a * fade_alpha, 0.0, 0.95));
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
