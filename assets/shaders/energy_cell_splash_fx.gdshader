shader_type canvas_item;
render_mode blend_mix, unshaded;
// 16-bit pixel liquid-gold impact splash when an energy cell (1/3, 2/3, 3/3) slams full into its notch barrier!
// Simulates a pressurized star-gold stream slamming into a solid divider wall:
//   1) Flattened white-gold impact crest hugging the wall
//   2) 9 ballistic pixel droplets fanning outward like splashing water off a surface
//   3) Back-wash luminous pressure wave rebounding backward along the newly filled 1/3 segment
// 100% gl_compatibility safe (zero return in fragment()).

instance uniform float splash_progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float impact_angle = -0.8378; // clockwise radians from 12 o'clock (-48 deg, +48 deg, +144 deg)
instance uniform float seg_index = 0.0;        // 0.0 = Cell 1, 1.0 = Cell 2, 2.0 = Cell 3

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp 2x2 screen-pixel grid (60x60 cells on 120x120 rect centered on Q medallion)
	vec2 cell = floor(UV * 60.0);
	vec2 px = (cell + vec2(0.5)) * 2.0; // [0..120, 0..120], center = (60, 60)
	float p = clamp(splash_progress, 0.0, 1.0);

	// Outward radial & clockwise tangent basis at the notch impact point
	vec2 dir_r = vec2(sin(impact_angle), -cos(impact_angle));
	vec2 dir_t = vec2(cos(impact_angle), sin(impact_angle));
	vec2 center = vec2(60.0, 60.0);
	vec2 hit_pos = center + dir_r * 26.0;

	// Local impact-wall coordinates: u_out = outward along wall, v_back = rebounding against incoming stream
	vec2 d = px - hit_pos;
	float u_out = dot(d, dir_r);
	float v_back = dot(d, -dir_t);

	vec3 col_white  = vec3(1.00, 0.99, 0.90);
	vec3 col_gold   = vec3(1.00, 0.85, 0.30);
	vec3 col_amber  = vec3(0.98, 0.56, 0.14);

	float alpha_out = 0.0;
	vec3 rgb_out = col_gold;

	// 1) Wall-slam flattened impact crest (p = 0.00..0.38): flattens wide along dir_r, compressed against wall
	float crest_t = clamp(p / 0.38, 0.0, 1.0);
	float crest_env = (1.0 - crest_t) * step(p, 0.38) * step(0.001, p);
	float crest_u_rad = mix(4.0, 15.0, sqrt(crest_t));
	float crest_v_rad = mix(5.5, 2.0, crest_t);
	// Center slightly biased outward (+3px along dir_r) so the splash crown erupts visibly past the brass bezel
	float crest_ell = length(vec2((u_out - 3.0) / max(crest_u_rad, 0.1), (v_back - 1.5) / max(crest_v_rad, 0.1)));
	float in_crest = step(crest_ell, 1.0) * step(-1.5, v_back) * crest_env;
	if (in_crest > 0.08) {
		rgb_out = mix(col_gold, col_white, step(crest_ell, 0.65));
		alpha_out = max(alpha_out, clamp(in_crest * 1.35, 0.0, 0.98));
	}

	// 2) Ballistic water-splash fan (9 crisp pixel droplets arching outward & rebounding off the wall!)
	//    Each droplet launches from the impact wall with outward velocity + rebound kick + curved drag/gravity
	float drop_active = step(0.001, p) * step(p, 0.94);
	if (drop_active > 0.5) {
		float ease_p = 1.0 - pow(1.0 - p, 2.2);
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			// Spread fan: primary plume blasts strongly outward (+u_out) & rebounds (-dir_t -> +v_back)
			float fan = (fi - 4.0) / 4.0; // -1.0 .. +1.0
			float is_outer = step(abs(fan), 0.78);
			float speed_out = (14.0 + 14.0 * (1.0 - abs(fan) * 0.55) + mod(fi * 3.7, 5.0)) * (0.75 + 0.35 * is_outer);
			float speed_back = 4.0 + 13.0 * (0.5 + 0.5 * fan) + mod(fi * 2.3, 4.0);
			float delay = mod(fi * 0.037, 0.11);
			float dp = clamp((p - delay) / max(0.86 - delay, 0.1), 0.0, 1.0);
			float d_ease = 1.0 - pow(1.0 - dp, 2.1);

			// Ballistic droplet center in local wall coords + subtle downward screen gravity (+y)
			float du = speed_out * d_ease;
			float dv = speed_back * d_ease - 4.0 * dp * dp;
			vec2 drop_pos = hit_pos + dir_r * du - dir_t * dv + vec2(0.0, 10.0 * dp * dp);

			// Droplet pixel size shrinks cleanly from 2.2px -> 1.1px as it flies
			float d_rad = mix(2.35, 1.05, dp);
			// Elongated streak early (water jet), crisp pixel bead later
			vec2 dd = px - drop_pos;
			float dist_box = max(abs(dd.x), abs(dd.y));
			float alive = step(0.01, dp) * step(dp, 0.96);
			if (dist_box <= d_rad && alive > 0.5) {
				vec3 d_col = dp < 0.28 ? col_white : (dp < 0.65 ? col_gold : col_amber);
				float d_a = (1.0 - smoothstep(0.68, 0.96, dp)) * 0.98;
				if (d_a > alpha_out) {
					rgb_out = d_col;
					alpha_out = d_a;
				}
			}
		}

		// Secondary thin splash arc sheet right outside the wall (p = 0.04..0.46)
		float sheet_p = clamp((p - 0.03) / 0.43, 0.0, 1.0);
		float sheet_r = mix(3.0, 17.5, 1.0 - pow(1.0 - sheet_p, 2.0));
		float d_sheet = length(vec2(u_out - 2.0, v_back * 1.25));
		float in_sheet = step(abs(d_sheet - sheet_r), 1.65) * step(0.0, u_out) * step(-2.0, v_back);
		float sheet_a = in_sheet * (1.0 - sheet_p) * step(p, 0.46) * 0.85;
		if (sheet_a > alpha_out) {
			rgb_out = mix(col_gold, col_white, step(sheet_p, 0.45));
			alpha_out = sheet_a;
		}
	}

	// 3) Back-wash lock-in highlight rebounding backward along the newly filled 1/3 arc segment (p = 0.0..0.44)
	if (p > 0.001 && p < 0.44) {
		vec2 rc = px - center;
		float rad = length(rc);
		if (rad >= 22.8 && rad <= 29.0) {
			float ang_cw = fract(atan(rc.x, -rc.y) / 6.2831853);
			float seg_ang = fract(ang_cw - 0.5);
			float bottom_gap = 0.10;
			float span = 0.80;
			if (seg_ang >= bottom_gap && seg_ang <= 1.0 - bottom_gap) {
				float arc_t = (seg_ang - bottom_gap) / span;
				float seg_start = seg_index / 3.0;
				float seg_end = (seg_index + 1.0) / 3.0;
				if (arc_t >= seg_start && arc_t <= seg_end) {
					float local_t = (arc_t - seg_start) / 0.3333333; // 0..1 (1 = notch impact end)
					float wave_p = p / 0.44;
					// Pressure wave travels backward from 1.0 -> 0.0 along the segment!
					float wave_pos = 1.0 - wave_p * 1.15;
					float d_wave = abs(local_t - wave_pos);
					float bw = smoothstep(0.32, 0.0, d_wave) * (1.0 - wave_p) * 0.88;
					if (bw > alpha_out) {
						rgb_out = col_white;
						alpha_out = bw;
					}
				}
			}
		}
	}

	COLOR = vec4(rgb_out * v_modulate.rgb, alpha_out * v_modulate.a);
}
