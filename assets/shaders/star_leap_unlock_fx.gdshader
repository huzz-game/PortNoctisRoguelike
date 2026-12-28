shader_type canvas_item;
render_mode blend_add, unshaded;
// Subtle, compact 16-bit pixel ice-cyan awakening shimmer when [Space] Star-Leap becomes usable!
// Stays tightly within +5px of the 19px circular button rim (zero overshoot over Q medallion).
// 100% gl_compatibility safe (zero return in fragment()).

instance uniform float unlock_progress : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp 2x2 screen-pixel grid (41x41 cells on 82x82 rect centered on StarLeapBtn)
	vec2 cell = floor(UV * 41.0);
	vec2 px = (cell + vec2(0.5)) * 2.0;
	vec2 dc = px - vec2(41.0, 41.0);
	float r = length(dc);
	float p = clamp(unlock_progress, 0.0, 1.0);

	vec3 col_cyan  = vec3(0.549, 0.878, 0.922);
	vec3 col_white = vec3(0.955, 0.995, 1.000);

	float intensity = 0.0;
	float white_mix = 0.0;

	if (p > 0.001 && p < 0.999) {
		float ease_p = 1.0 - pow(1.0 - p, 2.2);

		// 1) Gentle crisp rim-and-core awakening flash strictly inside button radius (r <= 17.5px)
		float core_t = clamp(p / 0.45, 0.0, 1.0);
		float core_a = step(r, 17.0) * (1.0 - core_t) * (1.0 - core_t) * step(p, 0.45) * 0.52;
		intensity = max(intensity, core_a);
		white_mix = max(white_mix, core_a * 0.9);

		// 2) Tight, delicate circular pixel shimmer ring expanding just +4.5px past the bezel (r = 15px -> 23.5px)
		float ring_p = clamp(p / 0.82, 0.0, 1.0);
		float ring_r = mix(15.0, 23.5, 1.0 - pow(1.0 - ring_p, 2.0));
		float on_ring = step(abs(r - ring_r), 1.35) * (1.0 - ring_p) * step(p, 0.82);
		intensity = max(intensity, on_ring * 0.72);
		white_mix = max(white_mix, on_ring * step(ring_p, 0.40));

		// 3) 4 subtle cardinal pixel glints hugging close to the button (r = 16.5px -> 24.5px)
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float s_ang = fi * 1.5707963; // 0, 90, 180, 270 deg
			float s_dist = mix(16.5, 24.5, ease_p);
			vec2 sp = vec2(cos(s_ang), sin(s_ang)) * s_dist;
			vec2 sd = dc - sp;
			float hit = step(max(abs(sd.x), abs(sd.y)), 1.35) * (1.0 - smoothstep(0.50, 0.94, p)) * 0.78;
			if (hit > intensity) {
				intensity = hit;
				white_mix = step(p, 0.45);
			}
		}
	}

	vec3 rgb = mix(col_cyan, col_white, clamp(white_mix, 0.0, 1.0));
	COLOR = vec4(rgb * v_modulate.rgb, clamp(intensity, 0.0, 0.85) * v_modulate.a);
}
