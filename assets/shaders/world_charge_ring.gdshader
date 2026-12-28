shader_type canvas_item;
render_mode unshaded;
// Crisp pixel-art overhead concentric charge ring (24x24) with dark circular backdrop,
// slate ring track, bright gold progress arc, and pulsing 4-point pixel star center.

uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;

void fragment() {
	vec2 p = floor(UV * 24.0) - vec2(11.5, 11.5);
	float dist = length(p);
	if (dist > 11.2) {
		discard;
	}

	vec4 out_col = vec4(0.06, 0.07, 0.16, 0.72);
	if (dist > 9.8) {
		out_col = vec4(0.04, 0.05, 0.12, 0.92);
	} else if (dist >= 7.5) {
		float ang = atan(p.x, -p.y);
		float norm_ang = fract(ang / 6.2831853);
		if (norm_ang <= fill_ratio) {
			vec3 gold = mix(vec3(1.0, 0.86, 0.36), vec3(1.0, 0.98, 0.86), step(0.92, fill_ratio));
			out_col = vec4(gold, 1.0);
		} else {
			out_col = vec4(0.18, 0.22, 0.34, 0.86);
		}
	} else {
		vec2 ap = abs(p);
		float star_arm = (ap.x < 0.85 && ap.y < 3.6) || (ap.y < 0.85 && ap.x < 3.6) ? 1.0 : 0.0;
		float star_core = (ap.x < 1.6 && ap.y < 1.6) ? 1.0 : 0.0;
		if (star_arm > 0.5 || star_core > 0.5) {
			vec3 star_col = mix(vec3(0.66, 0.94, 0.98), vec3(1.0, 0.97, 0.82), clamp(fill_ratio * 1.15, 0.0, 1.0));
			float bright = 0.88 + 0.12 * sin(pulse_time * 9.0);
			out_col = vec4(star_col * bright, 1.0);
		}
	}
	COLOR = out_col;
}
