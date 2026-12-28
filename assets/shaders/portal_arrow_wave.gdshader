shader_type canvas_item;
render_mode unshaded;
// Pipeline-standard 38x38 even-quad (odd-symmetric around px 18) A2 Portal Arrow Shader.
// Even 38x38 canvas guarantees integer [-19, +19] quad vertices under snap_2d_vertices_to_pixel=true
// so UV*38.0 always lands on exact pixel centers (i + 0.5) at any camera position (zero dropped cols!).
// Supports all 4 cardinal directions with true low top-down (2:3 vertical / 3:2 horizontal) ground
// projection + V2 hue-matched warm forged-bronze 1px rim (#6e3410, zero black/grey mud).
// Zero per-instance ShaderMaterial duplicates — per-portal state packed into vertex COLOR:
//   COLOR.r: dir_mode / 3.0  (0 = SOUTH, 1 = NORTH, 2 = EAST, 3 = WEST)
//   COLOR.g: highlight_boost (0.0 idle -> 1.0 near player / quest highlighted)
//   COLOR.b: continuous phase in [0..1) over 1 pitch cycle (8 integer pixel steps); 0 -> TIME fallback
//   COLOR.a: master opacity

uniform float idle_fps : hint_range(4.0, 24.0) = 14.0;
uniform float master_alpha : hint_range(0.0, 1.0) = 0.98;

varying vec4 v_mod;

const float GRID_SIZE = 38.0;
const float CENTER_PX = 18.0;
const float PITCH_PX = 8.0;
const float TOTAL_LEN = 24.0;

void vertex() {
	v_mod = COLOR;
}

// Test if integer pixel (dx, dy) lies inside the fill of a single low top-down chevron
// whose apex is at (0, 0). Returns:
//   0.0 = outside, 1.0 = leading bevel, 2.0 = middle core, 3.0 = trailing bevel, 4.0 = 1px apex jewel
float eval_chevron_fill(float dx, float dy, float pos, float dir_mode) {
	float res = 0.0;
	if (dir_mode < 1.5) {
		// Vertical (0 = SOUTH pointing +Y, 1 = NORTH pointing -Y)
		float half_span = min(9.0, 5.0 + floor(pos / 4.0));
		float adx = abs(dx);
		float depth = (dir_mode < 0.5) ? (-dy) : dy;
		if (adx <= half_span) {
			// Exact period-3 straight low top-down 2:3 V slope (sy = 0.667): 0,1,1,2,3,3,4,5,5,6
			float arm_drop = floor((adx * 2.0 + 1.0) / 3.0);
			float t = depth - arm_drop;
			if (t >= 0.0 && t < 3.0) {
				if (adx < 0.5 && t < 0.5) {
					res = 4.0;
				} else if (t < 0.5) {
					res = 1.0;
				} else if (t < 1.5) {
					res = 2.0;
				} else {
					res = 3.0;
				}
			}
		}
	} else {
		// Horizontal (2 = EAST pointing +X, 3 = WEST pointing -X)
		// Vertical wings foreshortened (~0.67) so chevron lies flat on the low top-down floor
		float half_span = min(6.0, 3.0 + floor(pos / 5.0));
		float ady = abs(dy);
		float depth = (dir_mode < 2.5) ? (-dx) : dx;
		if (ady <= half_span) {
			// Exact reciprocal period-2 straight 3:2 horizontal sweep (1/sy = 1.5): 0,2,3,5,6,8,9
			float arm_sweep = floor((ady * 3.0 + 1.0) / 2.0);
			float t = depth - arm_sweep;
			if (t >= 0.0 && t < 3.0) {
				if (ady < 0.5 && t < 0.5) {
					res = 4.0;
				} else if (t < 0.5) {
					res = 1.0;
				} else if (t < 1.5) {
					res = 2.0;
				} else {
					res = 3.0;
				}
			}
		}
	}
	return res;
}

vec4 sample_single_slot(vec2 p, float pos, float dir_mode, float boost) {
	float u = pos / TOTAL_LEN;
	// Punchy high-visibility envelope: full opacity across 60% of the runway (never vanishes on bright stone)
	float alpha = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.78, 1.0, u));
	vec4 out_col = vec4(0.0);
	if (alpha > 0.01) {
		vec2 apex = vec2(CENTER_PX, CENTER_PX);
		if (dir_mode < 0.5) {
			apex = vec2(CENTER_PX, 9.0 + pos);
		} else if (dir_mode < 1.5) {
			apex = vec2(CENTER_PX, 27.0 - pos);
		} else if (dir_mode < 2.5) {
			apex = vec2(9.0 + pos, CENTER_PX);
		} else {
			apex = vec2(27.0 - pos, CENTER_PX);
		}

		float dx = p.x - apex.x;
		float dy = p.y - apex.y;
		float fill_id = eval_chevron_fill(dx, dy, pos, dir_mode);

		if (fill_id > 0.5) {
			float wing_d = (dir_mode < 1.5) ? abs(dx) : abs(dy);
			float max_w = (dir_mode < 1.5) ? min(9.0, 5.0 + floor(pos / 4.0)) : min(6.0, 3.0 + floor(pos / 5.0));
			vec3 c = vec3(0.955, 0.720, 0.210);
			if (fill_id > 3.5) {
				c = vec3(1.0, 0.988, 0.878);
			} else if (fill_id < 1.5) {
				c = (wing_d <= max(2.0, floor(max_w * 0.35)))
					? vec3(1.0, 0.945, 0.640)
					: vec3(1.0, 0.855, 0.390);
			} else if (fill_id < 2.5) {
				c = (wing_d <= 2.0)
					? vec3(1.0, 0.870, 0.420)
					: vec3(0.955, 0.720, 0.210);
			} else {
				c = (wing_d <= 1.0)
					? vec3(0.945, 0.675, 0.215)
					: vec3(0.845, 0.485, 0.125);
			}
			float glow = (0.18 + boost * 0.28)
				* smoothstep(0.30, 0.62, u) * (1.0 - smoothstep(0.68, 0.94, u));
			c = mix(c, vec3(1.0, 0.980, 0.847), clamp(glow + boost * 0.14, 0.0, 0.65));
			out_col = vec4(c, alpha);
		} else {
			// V2 crisp 4-connected 1px warm forged-bronze rim (#6e3410) — zero black/grey mud on bright stone!
			float n_up = eval_chevron_fill(dx, dy - 1.0, pos, dir_mode);
			float n_dn = eval_chevron_fill(dx, dy + 1.0, pos, dir_mode);
			float n_lt = eval_chevron_fill(dx - 1.0, dy, pos, dir_mode);
			float n_rt = eval_chevron_fill(dx + 1.0, dy, pos, dir_mode);
			if (n_up + n_dn + n_lt + n_rt > 0.5) {
				out_col = vec4(vec3(0.431, 0.204, 0.063), alpha * 0.88);
			}
		}
	}
	return out_col;
}

void fragment() {
	vec2 p = floor(UV * GRID_SIZE);
	float dir_mode = floor(clamp(v_mod.r, 0.0, 1.0) * 3.0 + 0.5);
	float boost = clamp(v_mod.g, 0.0, 1.0);
	float phase_norm = (v_mod.b > 0.0005)
		? fract(v_mod.b)
		: fract(TIME * idle_fps / PITCH_PX);
	float step_idx = floor(phase_norm * PITCH_PX);

	// Composite 3 equally spaced slots from rear (k=0) to front (k=2) over 100% transparent gaps
	vec4 accum = vec4(0.0);
	for (int k = 0; k < 3; k++) {
		float pos = float(k) * PITCH_PX + step_idx;
		vec4 s = sample_single_slot(p, pos, dir_mode, boost);
		if (s.a > 0.001) {
			float out_a = s.a + accum.a * (1.0 - s.a);
			if (out_a > 0.001) {
				accum.rgb = (s.rgb * s.a + accum.rgb * accum.a * (1.0 - s.a)) / out_a;
				accum.a = out_a;
			}
		}
	}

	float final_a = accum.a * master_alpha * v_mod.a;
	COLOR = vec4(accum.rgb, final_a);
}
