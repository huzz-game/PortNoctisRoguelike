shader_type canvas_item;
render_mode blend_add, unshaded;
// Port Noctis W05 Full-Height Sky-to-Ground Thunder Strike — 1:1 World-Pixel Shader.
// Spans 760px above the spire foot so the top of the thunderbolt ALWAYS extends past the 720px viewport
// (ZERO mid-air flat cutoff, ZERO opaque z=10 black smoke covering enemies/spire!).
// gl_compatibility safe: no early return in fragment(), 100% batched via shared 32-bit uniform arrays.

uniform vec4 slot_params_a[14];

varying flat vec4 v_pa;
varying flat float v_is_awk;

void vertex() {
	int r8 = int(floor(COLOR.r * 255.0 + 0.5));
	int g8 = int(floor(COLOR.g * 255.0 + 0.5));
	v_is_awk = step(0.5, float(g8));
	if (r8 >= 14) {
		v_pa = vec4(0.25, 0.0, 0.0, 0.0);
	} else {
		int idx = clamp(r8, 0, 13);
		v_pa = slot_params_a[idx];
	}
}

const float RECT_W = 128.0;
const float RECT_H = 760.0;
const float FOOT_Y = 744.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	float strike_progress = v_pa.x;
	float seed_phase = v_pa.y;
	vec2 px = floor(UV * vec2(RECT_W, RECT_H)) + 0.5;
	float x = px.x - RECT_W * 0.5;
	float y_from_foot = FOOT_Y - px.y; // 0 at spire foot, +744 at top of sky
	float p = clamp(strike_progress, 0.0, 1.0);
	float is_awk = v_is_awk;

	vec4 out_col = vec4(0.0);

	if (p > 0.001 && p < 0.999 && y_from_foot >= -16.0) {
		float f_step = floor(p * 6.999);
		float fade = (p < 0.30) ? 1.0 : clamp(1.0 - (p - 0.30) / 0.70, 0.0, 1.0);
		// Slight brief flicker re-brightening on frame 2 for crisp electric snap
		float flicker = (abs(f_step - 2.0) < 0.5) ? 0.78 : 1.0;

		// Strict Port Noctis friendly starlight cyan / zero-blue warm gold palette (blend_add safe!)
		vec3 col_outer = mix(vec3(0.24, 0.72, 0.92), vec3(0.96, 0.42, 0.0), is_awk);
		vec3 col_mid = mix(vec3(0.55, 0.92, 1.00), vec3(1.00, 0.74, 0.08), is_awk);
		vec3 col_core = mix(vec3(0.96, 1.00, 1.00), vec3(1.00, 0.96, 0.68), is_awk);

		// Main vertical jagged trunk (32px vertical segments from y=0 foot all the way to y=744 sky)
		float seg_h = 34.0;
		float h_norm = clamp(y_from_foot / seg_h, 0.0, 24.0);
		float si = floor(h_norm);
		float sf = fract(h_norm);
		float env0 = clamp(si / 1.5, 0.0, 1.0);
		float env1 = clamp((si + 1.0) / 1.5, 0.0, 1.0);
		float j0 = (hash11(si * 17.3 + f_step * 3.1 + seed_phase) - 0.5) * 26.0 * env0;
		float j1 = (hash11((si + 1.0) * 17.3 + f_step * 3.1 + seed_phase) - 0.5) * 26.0 * env1;
		float trunk_x = mix(j0, j1, sf);
		float d_trunk = abs(x - trunk_x);

		float w_scale = mix(1.0, 1.32, is_awk) * mix(1.0, 0.42, clamp((p - 0.25) / 0.75, 0.0, 1.0));
		float a = 0.0;
		vec3 rgb = col_outer;

		if (y_from_foot >= 0.0) {
			if (d_trunk < 6.5 * w_scale) {
				rgb = col_outer;
				a = max(a, 0.42 * fade * flicker);
			}
			if (d_trunk < 3.4 * w_scale) {
				rgb = col_mid;
				a = max(a, 0.85 * fade * flicker);
			}
			if (d_trunk < 1.65 * w_scale) {
				rgb = col_core;
				a = max(a, 1.00 * fade * flicker);
			}

			// 3 sharp side branches splitting off the main trunk in lower/mid sky
			if (p < 0.62) {
				for (int bi = 0; bi < 3; bi++) {
					float bf = float(bi);
					float by0 = 75.0 + bf * 92.0 + hash11(bf * 21.3 + seed_phase) * 35.0;
					float blen = 56.0 + bf * 14.0;
					float bside = (mod(bf + floor(seed_phase), 2.0) < 0.5) ? -1.0 : 1.0;
					if (y_from_foot <= by0 && y_from_foot >= by0 - blen) {
						float bu = (by0 - y_from_foot) / max(blen, 1.0);
						float base_h = clamp(by0 / seg_h, 0.0, 24.0);
						float base_si = floor(base_h);
						float base_sf = fract(base_h);
						float base_j0 = (hash11(base_si * 17.3 + f_step * 3.1 + seed_phase) - 0.5) * 26.0 * clamp(base_si / 1.5, 0.0, 1.0);
						float base_j1 = (hash11((base_si + 1.0) * 17.3 + f_step * 3.1 + seed_phase) - 0.5) * 26.0 * clamp((base_si + 1.0) / 1.5, 0.0, 1.0);
						float base_x = mix(base_j0, base_j1, base_sf);
						float b_seg = bu * 3.0;
						float bk_i = floor(b_seg);
						float bk_f = fract(b_seg);
						float bk0 = (hash11(bf * 37.1 + bk_i * 9.7 + f_step * 2.3 + seed_phase) - 0.5) * 8.0 * sin(clamp(bk_i / 3.0, 0.0, 1.0) * 3.14159);
						float bk1 = (hash11(bf * 37.1 + (bk_i + 1.0) * 9.7 + f_step * 2.3 + seed_phase) - 0.5) * 8.0 * sin(clamp((bk_i + 1.0) / 3.0, 0.0, 1.0) * 3.14159);
						float bx = base_x + bside * bu * (28.0 + is_awk * 10.0) + mix(bk0, bk1, bk_f);
						float d_br = abs(x - bx);
						float br_fade = (1.0 - bu * 0.7) * clamp(1.0 - p / 0.65, 0.0, 1.0);
						if (d_br < 2.2 * w_scale) {
							rgb = (d_br < 1.05 * w_scale) ? col_core : col_mid;
							a = max(a, ((d_br < 1.05 * w_scale) ? 0.92 : 0.62) * br_fade);
						}
					}
				}
			}
		}

		// Clean additive impact star-core flash right at spire foot (0, 0) — ZERO opaque black smoke!
		float d_foot = length(vec2(x, y_from_foot / 0.62));
		float f_rad = mix(18.0, 26.0, is_awk) * (1.0 - p * 0.55);
		if (d_foot < f_rad) {
			float f_k = pow(1.0 - d_foot / max(f_rad, 1.0), 1.6) * fade;
			rgb = mix(col_mid, col_core, clamp(f_k * 1.4, 0.0, 1.0));
			a = max(a, f_k * 0.95);
		}

		out_col = vec4(rgb, clamp(a, 0.0, 1.0));
	}

	if (out_col.a <= 0.01) {
		discard;
	}
	COLOR = out_col;
}
