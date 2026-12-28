shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 core_color : source_color = vec4(1.0, 0.90, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.68, 0.28, 1.0);
uniform float max_range : hint_range(120.0, 900.0) = 440.0;
uniform float half_tan : hint_range(0.10, 0.60) = 0.28;
uniform float peak_alpha : hint_range(0.05, 0.60) = 0.36;

varying vec2 v_local;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = y * 4 + x;
	if (idx == 0) return 0.0 / 16.0;
	if (idx == 1) return 8.0 / 16.0;
	if (idx == 2) return 2.0 / 16.0;
	if (idx == 3) return 10.0 / 16.0;
	if (idx == 4) return 12.0 / 16.0;
	if (idx == 5) return 4.0 / 16.0;
	if (idx == 6) return 14.0 / 16.0;
	if (idx == 7) return 6.0 / 16.0;
	if (idx == 8) return 3.0 / 16.0;
	if (idx == 9) return 11.0 / 16.0;
	if (idx == 10) return 1.0 / 16.0;
	if (idx == 11) return 9.0 / 16.0;
	if (idx == 12) return 15.0 / 16.0;
	if (idx == 13) return 7.0 / 16.0;
	if (idx == 14) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	// Snap strictly to 2px pixel-art texel grid (zero smooth anti-aliased vector edge)
	vec2 px = floor(v_local / 2.0);
	vec2 q = (px + 0.5) * 2.0;
	if (q.x < 4.0) {
		discard;
	}
	float half_w = max(6.0, q.x * half_tan);
	float edge_t = 1.0 - clamp(abs(q.y) / half_w, 0.0, 1.0);
	float dist = length(q);
	float dist_t = 1.0 - clamp((dist - 12.0) / max_range, 0.0, 1.0);
	// Soft quadratic radial + lateral attenuation before 4-band Bayer pixel quantization
	float raw_i = pow(edge_t, 1.35) * pow(dist_t, 1.55);
	float d = bayer4(px);
	float levels = 4.0;
	float stepped = floor(raw_i * levels + d * 0.85) / levels;
	if (stepped <= 0.01) {
		discard;
	}
	vec3 col = mix(rim_color.rgb, core_color.rgb, clamp(stepped * 1.15, 0.0, 1.0));
	COLOR = vec4(col, stepped * peak_alpha);
}
