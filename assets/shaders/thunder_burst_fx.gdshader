shader_type canvas_item;
render_mode blend_mix, unshaded;
// Port Noctis W05 Thunder Spire Impact & Finale Burst — 1:1 World-Pixel Dual-Layer Shader.
// Zero bitmap upscaling / zero Mixels at ANY radius (78px..245px+):
// - burst_mode < 0.5 (Normal — Direction A):
//     layer_pass 0 (z=-2): 0.62-perspective shattered fractal shock-ring + Bayer plasma wake + sparks
//     layer_pass 1 (z=+4): fierce asymmetric upward discharge whips around planted spire shaft & crown
// - burst_mode >= 0.5 (Awakened ★ Sky Thunder Prison — Direction B):
//     True 3D volumetric golden electric hemisphere in VIEW_SY = 0.62 camera (CAM_COS = 0.7846),
//     cleanly split at Y = 0 into Back shell (z=-2) and Front shell (z=+4) with smooth continuous
//     depth luminance across Y=0 (ZERO two-material cliff) and tilted great-circle geodesic arches.
// gl_compatibility safe: no early return in fragment(), 100% batched via shared 32-bit uniform arrays.

uniform vec4 slot_params_a[14];
uniform vec4 slot_params_b[14];

varying flat vec4 v_pa;
varying flat vec4 v_pb;
varying flat float v_is_front;
varying flat float v_is_dome;

void vertex() {
	int r8 = int(floor(COLOR.r * 255.0 + 0.5));
	int g8 = int(floor(COLOR.g * 255.0 + 0.5));
	int pass_bit = g8 - (g8 / 2) * 2;
	int dome_bit = (g8 / 2) - (g8 / 4) * 2;
	v_is_front = float(pass_bit);
	v_is_dome = float(dome_bit);
	if (r8 >= 14) {
		v_pa = vec4(78.0, 104.0, 104.0, 0.25);
		v_pb = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		int idx = clamp(r8, 0, 13);
		v_pa = slot_params_a[idx];
		v_pb = slot_params_b[idx];
	}
}

const float VIEW_SY = 0.62;
const float CAM_COS = 0.7846018;
const float TAU_F = 6.2831853;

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

float bayer4(vec2 p) {
	vec2 m = mod(floor(p), 4.0);
	float x = m.x;
	float y = m.y;
	float b0 = mod(x, 2.0) * 2.0 + mod(y, 2.0);
	float b1 = floor(x * 0.5) * 2.0 + floor(y * 0.5);
	float v0 = (b0 < 0.5) ? 0.0 : ((b0 < 1.5) ? 3.0 : ((b0 < 2.5) ? 2.0 : 1.0));
	float v1 = (b1 < 0.5) ? 0.0 : ((b1 < 1.5) ? 3.0 : ((b1 < 2.5) ? 2.0 : 1.0));
	return (v0 * 4.0 + v1) / 16.0;
}

void fragment() {
	float burst_radius_px = v_pa.x;
	float rect_half_w = v_pa.y;
	float rect_half_h = v_pa.z;
	float burst_progress = v_pa.w;
	float seed_phase = v_pb.x;

	vec2 rect_size = vec2(max(rect_half_w * 2.0, 16.0), max(rect_half_h * 2.0, 16.0));
	// Anchor (0, 0) at spire foot! Rect spans [-rect_half_w..+rect_half_w] x [-rect_half_h..+bot_pad]
	// We pass rect_half_h as top extent above foot, and total height = rect_half_h + floor(rect_half_w * VIEW_SY + 14.0).
	float bot_h = floor(rect_half_w * VIEW_SY + 14.0);
	vec2 full_size = vec2(rect_size.x, max(rect_half_h + bot_h, 16.0));
	vec2 px = floor(UV * full_size) + 0.5 - vec2(rect_half_w, rect_half_h);

	float p = clamp(burst_progress, 0.0, 1.0);
	float frame_idx = floor(p * 11.999);
	float is_dome = v_is_dome;
	float is_front = v_is_front;
	float b_thr = bayer4(px);

	vec4 out_col = vec4(0.0);

	if (p > 0.001 && p < 0.999) {
		// Palette locked to Port Noctis 128-color friendly ramps (ZERO crimson!)
		vec3 col_dark = mix(vec3(0.129, 0.200, 0.302), vec3(0.412, 0.212, 0.118), is_dome);
		vec3 col_dim = mix(vec3(0.184, 0.353, 0.431), vec3(0.620, 0.329, 0.137), is_dome);
		vec3 col_mid = mix(vec3(0.310, 0.557, 0.639), vec3(0.831, 0.490, 0.149), is_dome);
		vec3 col_bright = mix(vec3(0.549, 0.878, 0.922), vec3(1.000, 0.843, 0.388), is_dome);
		vec3 col_core = vec3(1.000, 0.984, 0.902);

		float ease = 1.0 - pow(1.0 - clamp(p / 0.52, 0.0, 1.0), 2.45);
		float fade = (p <= 0.45) ? 1.0 : clamp(1.0 - (p - 0.45) / 0.55, 0.0, 1.0);

		if (is_dome < 0.5) {
			// ==================== DIRECTION A (NORMAL): 0.62 SHATTERED SHOCK-RING + SPIRE WHIPS ====================
			if (is_front < 0.5) {
				// Back/Ground layer (z = -2): strictly in 3/4 ground ellipse space
				vec2 ep = vec2(px.x, px.y / VIEW_SY);
				float edist = length(ep);
				float ang = atan(ep.y, ep.x);
				float u_ang = fract(ang / TAU_F + 1.0);
				float y_comp = mix(1.0, 1.45, sin(ang) * sin(ang));
				float cur_r = mix(24.0, burst_radius_px + 6.0, ease);

				if (edist <= cur_r + 18.0 && fade > 0.04) {
					vec3 rgb = col_dim;
					float a = 0.0;

					// 1. Expanding jagged Bayer-dithered shockwave plasma wake (early 55%)
					float wake_str = (p <= 0.18) ? 1.0 : clamp(1.0 - (p - 0.18) / 0.38, 0.0, 1.0);
					if (wake_str > 0.04) {
						float band_w = mix(19.0, 7.0, clamp(p / 0.55, 0.0, 1.0));
						float wobble = sin(ang * 7.0 + frame_idx * 1.7 + seed_phase) * 4.5 + cos(ang * 13.0 - frame_idx * 2.3) * 2.5;
						float d_eff = edist + wobble;
						float r_in = max(0.0, cur_r - band_w);
						if (d_eff >= r_in && d_eff <= cur_r + 4.0) {
							float u = clamp((d_eff - r_in) / max(cur_r + 4.0 - r_in, 1.0), 0.0, 1.0);
							float crest = pow(sin(u * 3.1415926), 0.85);
							if (crest * wake_str > b_thr * 0.90 + 0.08) {
								if (u > 0.62 && p < 0.25) {
									rgb = (crest > 0.74) ? col_core : col_bright;
									a = max(a, 0.92 * wake_str);
								} else if (u > 0.34) {
									rgb = (crest > 0.55) ? col_bright : col_mid;
									a = max(a, 0.78 * wake_str);
								} else {
									rgb = col_dim;
									a = max(a, 0.58 * wake_str);
								}
							}
						}
					}

					// 2. Fractured jagged shock-ring (deliberate widening gaps -> NEVER a smooth circle!)
					float n_seg = max(10.0, floor(TAU_F * max(cur_r, 24.0) / 28.0 + 0.5));
					float sf = fract(u_ang + frame_idx * 0.022 + seed_phase * 0.1) * n_seg;
					float sid = floor(sf);
					float st = fract(sf);
					float nid = mod(sid + 1.0, n_seg);
					float gap_thr = (p < 0.38) ? 0.14 : ((p < 0.65) ? 0.36 : 0.60);
					float alive = step(gap_thr, hash11(sid * 11.3 + frame_idx * 2.1 + seed_phase));
					float k0 = (hash11(sid * 17.1 + frame_idx * 1.9 + seed_phase) - 0.5) * 13.0;
					float k1 = (hash11(nid * 17.1 + frame_idx * 1.9 + seed_phase) - 0.5) * 13.0;
					float km = (hash11(sid * 31.7 + frame_idx * 3.1 + seed_phase * 2.0) - 0.5) * 18.0;
					float kink = (st < 0.5) ? mix(k0, km, st * 2.0) : mix(km, k1, (st - 0.5) * 2.0);
					float d_ring = abs(edist - (cur_r + kink));
					float bold = step(p, 0.44);

					if (alive > 0.5) {
						if (d_ring < (2.9 + bold * 1.1) * y_comp) {
							rgb = col_dim;
							a = max(a, 0.68 * fade);
						}
						if (d_ring < (1.6 + bold * 0.7) * y_comp) {
							rgb = col_bright;
							a = max(a, 0.94 * fade);
						}
						if (d_ring < 0.95 * y_comp && p < 0.55) {
							rgb = col_core;
							a = max(a, 0.98 * fade);
						}
					}

					// 3. Radial ground lightning cracks erupting outward (early 58%)
					if (p < 0.58 && edist > 8.0 && edist < cur_r + 6.0) {
						float n_bolts = 6.0;
						float bf = fract(u_ang + frame_idx * 0.065 + seed_phase * 0.13) * n_bolts;
						float bid = floor(bf);
						float b_loc_a = (fract(bf) - 0.5) * (TAU_F / n_bolts);
						float b_alive = step(0.28 + p * 0.55, hash11(bid * 23.1 + frame_idx * 2.7 + seed_phase));
						float rs = edist / 16.0;
						float ri = floor(rs);
						float rf = fract(rs);
						float z0 = (hash11(bid * 37.3 + ri * 7.1 + frame_idx * 1.3 + seed_phase) - 0.5) * 16.0;
						float z1 = (hash11(bid * 37.3 + (ri + 1.0) * 7.1 + frame_idx * 1.3 + seed_phase) - 0.5) * 16.0;
						float d_b = abs(b_loc_a * edist - mix(z0, z1, rf));
						if (b_alive > 0.5 && d_b < 1.9) {
							rgb = (d_b < 0.9 && p < 0.35) ? col_core : col_bright;
							a = max(a, 0.92 * fade);
						}
					}

					// 4. Bouncing 1-2px pixel sparks around perimeter
					vec2 sc = floor(px / 16.0);
					vec2 si = fract(px / 16.0) * 16.0;
					float sh = hash21(sc + vec2(frame_idx * 1.9, seed_phase * 7.0));
					vec2 spt = vec2(
						3.0 + hash21(sc + vec2(13.1, frame_idx)) * 10.0,
						3.0 + hash21(sc + vec2(frame_idx, 29.3)) * 10.0
					);
					float d_sp = max(abs(si.x - spt.x), abs(si.y - spt.y));
					if (sh > 0.80 && abs(edist - cur_r) < 16.0 && d_sp < 1.15) {
						rgb = (sh > 0.90) ? col_core : col_bright;
						a = max(a, 0.95 * fade);
					}

					out_col = vec4(rgb, clamp(a, 0.0, 0.98));
				}
			} else {
				// Front/Spire layer (z = +4): fierce asymmetric upward discharge whips around the planted spire!
				float s_fade = (p < 0.28) ? 1.0 : clamp(1.0 - (p - 0.28) / 0.38, 0.0, 1.0);
				if (s_fade > 0.04 && abs(px.x) <= 44.0 && px.y >= -74.0 && px.y <= 12.0) {
					vec3 rgb = col_bright;
					float a = 0.0;

					// Compact foot hot-flash on initial slam frames
					if (p < 0.22) {
						float fd = length(px - vec2(0.0, -2.0));
						float fr = mix(7.0, 2.0, p / 0.22);
						if (fd < fr) {
							rgb = (fd < fr * 0.55) ? col_core : col_bright;
							a = max(a, 0.96);
						}
					}

					// 3 asymmetric discharge whips shooting diagonally up/out from shaft & crown
					for (int w = 0; w < 3; w++) {
						float wf = float(w);
						float side = (mod(wf, 2.0) < 0.5) ? -1.0 : 1.0;
						float y_bot = -4.0 - hash11(wf * 13.7 + frame_idx * 2.3 + seed_phase) * 18.0;
						float h_w = 38.0 + hash11(wf * 29.1 + frame_idx * 1.7 + seed_phase) * 24.0;
						float lean = side * (11.0 + hash11(wf * 41.3 + frame_idx * 2.9 + seed_phase) * 16.0);
						if (px.y <= y_bot && px.y >= y_bot - h_w) {
							float u = clamp((y_bot - px.y) / max(h_w, 1.0), 0.0, 1.0);
							float seg_u = u * 5.0;
							float si = floor(seg_u);
							float sf_u = fract(seg_u);
							float j0 = (hash11(wf * 19.3 + si * 7.1 + frame_idx * 3.1 + seed_phase) - 0.5) * 13.0 * sin(clamp(si * 0.2, 0.0, 1.0) * 3.14159);
							float j1 = (hash11(wf * 19.3 + (si + 1.0) * 7.1 + frame_idx * 3.1 + seed_phase) - 0.5) * 13.0 * sin(clamp((si + 1.0) * 0.2, 0.0, 1.0) * 3.14159);
							float x_path = lean * pow(u, 1.15) + mix(j0, j1, sf_u);
							float d_w = abs(px.x - x_path);
							if (d_w < 2.6) {
								rgb = (d_w < 0.95 && p < 0.35) ? col_core : ((d_w < 1.75) ? col_bright : col_dim);
								a = max(a, ((d_w < 1.75) ? 0.94 : 0.64) * s_fade);
							}
						}
					}

					// Crown star-sparks radiating from crystal head at (0, -45)
					vec2 cp = px - vec2(0.0, -45.0);
					float cd = length(cp);
					if (p < 0.40 && cd > 4.0 && cd < 26.0) {
						float ca = fract(atan(cp.y, cp.x) / TAU_F + 1.0 + frame_idx * 0.08 + seed_phase * 0.2) * 5.0;
						float c_loc = (fract(ca) - 0.5) * (TAU_F / 5.0);
						float c_kink = sin(cd * 0.42 + frame_idx * 2.1) * 2.2;
						float d_c = abs(c_loc * cd - c_kink);
						float max_c = 12.0 + p * 34.0;
						if (cd <= max_c && d_c < 1.35) {
							rgb = (d_c < 0.75) ? col_core : col_bright;
							a = max(a, 0.92 * (1.0 - p / 0.42));
						}
					}

					out_col = vec4(rgb, clamp(a, 0.0, 0.98));
				}
			}
		} else {
			// ==================== DIRECTION B (AWAKENED): WILD FORKED 3D LIGHTNING HEMISPHERE ====================
			// Zero regular latitude/longitude wireframe grid! Built from:
			// 1. Noisy, broken crackling Fresnel plasma corona (breaks smooth plastic bubble edge)
			// 2. 6 asymmetric high-frequency jagged 3D lightning bolts + Y-shaped side forks crawling over the dome
			// 3. Chaotic crackling 0.62 ground-contact rim with sharp kinks & wide sparks
			float R = mix(30.0, burst_radius_px, ease);
			float u_x = px.x;
			float v_y = -px.y; // screen UP positive
			float r2 = u_x * u_x + v_y * v_y;

			if (r2 < (R + 18.0) * (R + 18.0) && fade > 0.04) {
				vec3 rgb = col_mid;
				float a = 0.0;

				// Subtle jagged silhouette radius perturbation (~±4.5px) so dome silhouette stays unmistakably hemispherical yet electric!
				float sil_ang = fract(atan(v_y, u_x) / TAU_F + 1.0);
				float sil_seg = sil_ang * 24.0;
				float sil_i = floor(sil_seg);
				float sil_f = fract(sil_seg);
				float sil_n0 = (hash11(sil_i * 19.7 + frame_idx * 2.9 + seed_phase) - 0.5) * 5.0;
				float sil_n1 = (hash11(mod(sil_i + 1.0, 24.0) * 19.7 + frame_idx * 2.9 + seed_phase) - 0.5) * 5.0;
				float R_jagged = max(16.0, R + mix(sil_n0, sil_n1, sil_f));

				// 1. Analytical 3D Ray-Sphere Intersection on volumetric dome (Z >= 0)
				if (r2 < R_jagged * R_jagged) {
					float t_hit = sqrt(max(0.0, R_jagged * R_jagged - r2));
					float ndv = t_hit / max(R_jagged, 1.0);
					float Z_surf = v_y * CAM_COS + t_hit * VIEW_SY;
					float Y_surf = -v_y * VIEW_SY + t_hit * CAM_COS;
					float in_pass = (is_front > 0.5) ? step(0.0, Y_surf) : (1.0 - step(0.0, Y_surf));

					if (Z_surf >= 0.0 && in_pass > 0.5) {
						// Smooth continuous luminance across Y=0 (0.78 deep rear -> 1.00 front, ZERO seam!)
						float y_norm = clamp(Y_surf / max(R_jagged, 1.0), -1.0, 1.0);
						float depth_k = 0.78 + 0.22 * (y_norm * 0.5 + 0.5);
						vec3 sp = vec3(u_x, Y_surf, Z_surf) / max(R_jagged, 1.0);

						// A) Unmistakable 3D Volumetric Hemisphere Fresnel Plasma Shell (Bayer 4x4 dithered, NO regular rings!)
						//    Continuous glowing grazing rim + subtle curved dome top-left volume shading + clear center!
						float shell_str = (p <= 0.44) ? 1.0 : clamp(1.0 - (p - 0.44) / 0.44, 0.0, 1.0);
						if (shell_str > 0.04) {
							float fresnel = pow(1.0 - ndv, 1.95);
							// Subtle 3D top-left hemisphere light bounce so the eye immediately reads convex spherical curvature
							float dome_lit = pow(max(0.0, dot(sp, normalize(vec3(-0.38, 0.30, 0.87)))), 3.0);
							float rim_crackle = 0.84 + 0.24 * hash11(sil_i * 31.3 + frame_idx * 3.7 + seed_phase);
							float plasma_dens = (fresnel * 1.12 * rim_crackle + dome_lit * 0.22 + 0.06 * (1.0 - ndv)) * shell_str * depth_k;
							// Grazing electric corona band hugging the hemisphere contour (crisp, continuous 3D dome silhouette!)
							if (fresnel > 0.78 && plasma_dens > b_thr * 0.42) {
								rgb = (fresnel > 0.90 && p < 0.34) ? col_core : col_bright;
								a = max(a, 0.92 * shell_str * depth_k);
							} else if (fresnel > 0.48 && plasma_dens > b_thr * 0.78 + 0.08) {
								rgb = mix(col_mid, col_bright, clamp((fresnel - 0.48) * 2.4, 0.0, 1.0));
								a = max(a, (0.56 + 0.34 * fresnel) * shell_str * depth_k);
							} else if (plasma_dens > b_thr + 0.14) {
								rgb = (dome_lit > 0.45) ? col_mid : col_dim;
								a = max(a, (0.30 + 0.32 * fresnel + 0.18 * dome_lit) * shell_str * depth_k);
							}
						}

						// B) 6 Asymmetric Wild Jagged 3D Lightning Bolts + Y-Shaped Fork Branches (ZERO regular grid!)
						if (p < 0.84) {
							float bold_w = (p < 0.42) ? 1.0 : 0.0;
							float seg_count = max(14.0, floor(R * 0.14));
							float inv_seg = 3.1415926 / seg_count;
							for (int ai = 0; ai < 6; ai++) {
								float af = float(ai);
								// Irregular random azimuth & steep random tilt per frame -> organic storm web, zero symmetry!
								float az = hash11(af * 27.9 + frame_idx * 1.7 + seed_phase) * 3.1415926;
								float tilt = (hash11(af * 43.3 + frame_idx * 2.3 + seed_phase * 1.7) - 0.5) * 1.65;
								vec3 n_plane = vec3(-sin(az) * cos(tilt), cos(az) * cos(tilt), -sin(tilt));
								vec3 e1 = vec3(cos(az), sin(az), 0.0);
								vec3 e2 = vec3(-sin(az) * sin(tilt), cos(az) * sin(tilt), cos(tilt));
								float arch_ang = atan(dot(sp, e2), dot(sp, e1));

								// Irregular arc span: bolts erupt & terminate organically instead of forming full closed hoops
								float span_lo = hash11(af * 11.1 + frame_idx * 1.3 + seed_phase) * 0.55;
								float span_hi = 3.1415926 - hash11(af * 17.7 + frame_idx * 2.9 + seed_phase) * 0.65;

								if (arch_ang >= span_lo && arch_ang <= span_hi) {
									float k_step = arch_ang / inv_seg;
									float ki = floor(k_step);
									float kf = fract(k_step);
									// Sharp multi-amplitude high-frequency lightning spikes (discrete vertex env -> 100% C0!)
									float env0 = sin(clamp(ki * inv_seg, 0.0, 3.1415926));
									float env1 = sin(clamp((ki + 1.0) * inv_seg, 0.0, 3.1415926));
									float j0 = (hash11(af * 31.3 + ki * 13.7 + frame_idx * 3.1 + seed_phase) - 0.5) * 0.34 * (0.35 + 0.65 * env0);
									float j1 = (hash11(af * 31.3 + (ki + 1.0) * 13.7 + frame_idx * 3.1 + seed_phase) - 0.5) * 0.34 * (0.35 + 0.65 * env1);
									float main_off = mix(j0, j1, kf);
									float plane_d = dot(sp, n_plane);
									float d_bolt = abs(plane_d - main_off);

									// Organic flickering width & crackling segment gaps
									float bolt_thin = (mod(af, 2.0) < 0.5) ? 1.0 : 0.72;
									float line_ang = ((1.35 + bold_w * 0.75) * bolt_thin) / max(R, 24.0);
									float gap_thr = (p < 0.48) ? 0.14 : 0.48;
									float seg_ok = step(gap_thr, hash11(af * 13.1 + ki * 5.3 + frame_idx * 1.9 + seed_phase));

									if (seg_ok > 0.5 && d_bolt < line_ang * 1.9) {
										float a_b = fade * depth_k;
										if (d_bolt < line_ang * 0.60) {
											rgb = (y_norm > -0.25) ? col_core : col_bright;
											a = max(a, 0.97 * a_b);
										} else if (d_bolt < line_ang * 1.15) {
											rgb = (y_norm > -0.55) ? col_bright : col_mid;
											a = max(a, 0.90 * a_b);
										} else if (bold_w > 0.5) {
											rgb = col_dim;
											a = max(a, 0.58 * a_b);
										}
									}

									// Sharp Y-shaped fork branch splitting off mid-bolt at ~38 deg along 3D sphere!
									float fork_ang = 0.75 + hash11(af * 53.7 + frame_idx * 1.1 + seed_phase) * 1.45;
									float fork_len = 0.48 + hash11(af * 61.1 + frame_idx * 1.9 + seed_phase) * 0.42;
									if (arch_ang >= fork_ang && arch_ang <= fork_ang + fork_len) {
										float fk_u = (arch_ang - fork_ang) / max(fork_len, 0.01);
										float f_sign = (hash11(af * 71.3 + frame_idx * 2.7 + seed_phase) > 0.5) ? 1.0 : -1.0;
										// Anchor fork root precisely to main bolt's interpolated offset at fork_ang
										float f_root_k = floor(fork_ang / inv_seg);
										float f_root_f = fract(fork_ang / inv_seg);
										float r_e0 = sin(clamp(f_root_k * inv_seg, 0.0, 3.1415926));
										float r_e1 = sin(clamp((f_root_k + 1.0) * inv_seg, 0.0, 3.1415926));
										float r_j0 = (hash11(af * 31.3 + f_root_k * 13.7 + frame_idx * 3.1 + seed_phase) - 0.5) * 0.34 * (0.35 + 0.65 * r_e0);
										float r_j1 = (hash11(af * 31.3 + (f_root_k + 1.0) * 13.7 + frame_idx * 3.1 + seed_phase) - 0.5) * 0.34 * (0.35 + 0.65 * r_e1);
										float root_off = mix(r_j0, r_j1, f_root_f);

										float fk_s = fk_u * 4.0;
										float fki = floor(fk_s);
										float fkf = fract(fk_s);
										float fj0 = (hash11(af * 83.1 + fki * 11.3 + frame_idx * 2.9 + seed_phase) - 0.5) * 0.16 * clamp(fki * 0.25, 0.0, 1.0);
										float fj1 = (hash11(af * 83.1 + (fki + 1.0) * 11.3 + frame_idx * 2.9 + seed_phase) - 0.5) * 0.16 * clamp((fki + 1.0) * 0.25, 0.0, 1.0);
										float fork_path = root_off + f_sign * fk_u * 0.36 + mix(fj0, fj1, fkf);
										float d_fork = abs(plane_d - fork_path);
										float fork_w = line_ang * mix(0.85, 0.42, fk_u);
										if (d_fork < fork_w * 1.3) {
											float af_k = fade * depth_k * (1.0 - fk_u * 0.35);
											rgb = (d_fork < fork_w * 0.55 && y_norm > -0.3) ? col_core : col_bright;
											a = max(a, ((d_fork < fork_w * 0.55) ? 0.92 : 0.78) * af_k);
										}
									}
								}
							}
						}

						// C) Short crackling surface micro-arcs skittering randomly on the 3D dome skin
						if (p < 0.88) {
							vec2 cell = floor(px / 28.0);
							vec2 loc = fract(px / 28.0) * 28.0 - vec2(14.0);
							float ch = hash21(cell + vec2(frame_idx * 2.1, seed_phase * 5.0));
							if (ch > 0.72) {
								float ca = hash21(cell + vec2(5.3, frame_idx)) * TAU_F;
								vec2 cdir = vec2(cos(ca), sin(ca));
								float pt = dot(loc, cdir);
								float pd = dot(loc, vec2(-cdir.y, cdir.x));
								float ck = sin(pt * 0.52 + ch * 17.0) * 3.6;
								if (abs(pt) < 10.5 && abs(pd - ck) < 1.15) {
									rgb = (ch > 0.86 && y_norm > -0.2) ? col_core : col_bright;
									a = max(a, 0.88 * fade * depth_k);
								}
							}
						}

						// D) Dissolving 3D surface pixel sparks
						if (p > 0.18) {
							vec2 spc = floor(px / 14.0);
							vec2 spi = fract(px / 14.0) * 14.0;
							float sph = hash21(spc + vec2(frame_idx * 2.3, seed_phase * 11.0));
							vec2 spt = vec2(
								2.0 + hash21(spc + vec2(7.3, frame_idx)) * 10.0,
								2.0 + hash21(spc + vec2(frame_idx, 19.7)) * 10.0
							);
							if (sph > 0.82 && max(abs(spi.x - spt.x), abs(spi.y - spt.y)) < 1.15) {
								rgb = (y_norm > -0.2 && sph > 0.90) ? col_core : col_bright;
								a = max(a, 0.94 * fade * depth_k);
							}
						}
					}
				}

				// 2. Jagged Crackling VIEW_SY = 0.62 Ground Contact Arc (high-frequency kinks + wide breaks!)
				float g_in_pass = (is_front > 0.5) ? step(0.0, px.y) : (1.0 - step(0.0, px.y));
				if (g_in_pass > 0.5) {
					vec2 ep = vec2(px.x, px.y / VIEW_SY);
					float edist = length(ep);
					float ang = atan(ep.y, ep.x);
					float u_ang = fract(ang / TAU_F + 1.0);
					float y_comp = mix(1.0, 1.45, sin(ang) * sin(ang));
					float y_norm_g = clamp(ep.y / max(R, 1.0), -1.0, 1.0);
					float dk_g = 0.78 + 0.22 * (y_norm_g * 0.5 + 0.5);
					float n_g = max(18.0, floor(TAU_F * max(R, 24.0) / 18.0 + 0.5));
					float gf = fract(u_ang + frame_idx * 0.023 + seed_phase * 0.07) * n_g;
					float gid = floor(gf);
					float gt = fract(gf);
					float gnid = mod(gid + 1.0, n_g);
					float g_alive = step((p < 0.44) ? 0.24 : 0.56, hash11(gid * 13.7 + frame_idx * 2.1 + seed_phase));
					float gk0 = (hash11(gid * 23.3 + frame_idx * 1.7 + seed_phase) - 0.5) * 16.0;
					float gk1 = (hash11(gnid * 23.3 + frame_idx * 1.7 + seed_phase) - 0.5) * 16.0;
					float gkm = (hash11(gid * 47.1 + frame_idx * 3.3 + seed_phase) - 0.5) * 20.0;
					float g_kink = (gt < 0.5) ? mix(gk0, gkm, gt * 2.0) : mix(gkm, gk1, (gt - 0.5) * 2.0);
					float d_g = abs(edist - (R + g_kink));
					float g_bold = step(p, 0.42);
					if (g_alive > 0.5 && d_g < (2.6 + g_bold * 0.9) * y_comp) {
						float ag = fade * dk_g;
						if (d_g < 1.0 * y_comp && p < 0.55) {
							rgb = (y_norm_g > -0.25) ? col_core : col_bright;
							a = max(a, 0.96 * ag);
						} else if (d_g < (1.65 + g_bold * 0.55) * y_comp) {
							rgb = col_bright;
							a = max(a, 0.92 * ag);
						} else {
							rgb = col_dim;
							a = max(a, 0.60 * ag);
						}
					}
				}

				out_col = vec4(rgb, clamp(a, 0.0, 0.98));
			}
		}
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
