shader_type canvas_item;
render_mode unshaded;
// Crisp 24x24 pixel concentric circular CD ring matching world_charge_ring.gdshader.
// Uses instance uniforms so all Recall Beacons share one material cleanly (gl_compatibility safe,
// zero return statements in fragment).

instance uniform float fill_ratio = 1.0;
instance uniform float urgent_mix = 0.0;
instance uniform float paused_gold = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 p = floor(UV * 24.0) - vec2(11.5, 11.5);
	float dist = length(p);
	if (dist > 11.2) {
		discard;
	}

	float fr = clamp(fill_ratio, 0.0, 1.0);
	float urg = clamp(urgent_mix, 0.0, 1.0);
	float pgold = clamp(paused_gold, 0.0, 1.0);

	vec4 out_col = vec4(0.06, 0.07, 0.16, 0.78);
	if (dist > 9.8) {
		out_col = vec4(0.031, 0.027, 0.063, 0.94);
	} else if (dist >= 7.5) {
		float ang = atan(p.x, -p.y);
		float norm_ang = fract(ang / 6.2831853);
		if (norm_ang <= fr && fr > 0.002) {
			vec3 cyan_col = vec3(0.549, 0.878, 0.922);
			vec3 urg_col = mix(vec3(0.961, 0.678, 0.220), vec3(1.0, 0.941, 0.659), 0.5 + 0.5 * sin(TIME * 10.0));
			vec3 gold_col = vec3(1.0, 0.843, 0.388);
			vec3 arc_col = mix(cyan_col, urg_col, urg);
			arc_col = mix(arc_col, gold_col, pgold);
			out_col = vec4(arc_col, 1.0);
		} else {
			out_col = vec4(0.18, 0.22, 0.34, 0.86);
		}
	} else {
		vec2 ap = abs(p);
		float star_arm = (ap.x < 0.85 && ap.y < 3.6) || (ap.y < 0.85 && ap.x < 3.6) ? 1.0 : 0.0;
		float star_core = (ap.x < 1.6 && ap.y < 1.6) ? 1.0 : 0.0;
		if (star_arm > 0.5 || star_core > 0.5) {
			vec3 base_star = mix(vec3(0.549, 0.878, 0.922), vec3(0.961, 0.678, 0.220), urg);
			vec3 star_col = mix(base_star, vec3(1.0, 0.984, 0.902), pgold);
			float bright = 0.88 + 0.12 * sin(TIME * (6.0 + 5.0 * urg + 3.0 * pgold));
			out_col = vec4(star_col * bright, 1.0);
		}
	}

	COLOR = vec4(out_col.rgb * v_modulate.rgb, out_col.a * v_modulate.a);
}
