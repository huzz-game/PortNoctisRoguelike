shader_type canvas_item;
render_mode blend_add, unshaded;
// Foot-plane-originating 3/4 perspective Level-Up ascension VFX:
// 1) Expanding golden elliptical halo wave right on the ground plane under Yao's boots (UV.y ~ 0.88).
// 2) Rising golden-cyan starlight ring + vertical beam sweeping strictly FROM feet UPWARD.

uniform float progress : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp pixel grid (64x104)
	vec2 q = floor(UV * vec2(64.0, 104.0)) / vec2(64.0, 104.0);
	float p = clamp(progress, 0.0, 1.0);

	// 1. Ground-plane 3/4 elliptical shockwave centered at Yao's boots (0.5, 0.86)
	vec2 foot_d = (q - vec2(0.5, 0.86)) * vec2(2.1, 6.2);
	float fr = length(foot_d);
	float wave_r = mix(0.18, 0.96, pow(p, 0.65));
	float foot_ring = smoothstep(0.16, 0.0, abs(fr - wave_r)) * (1.0 - p * 0.85);
	float foot_glow = smoothstep(0.58, 0.0, fr) * (1.0 - p);

	// 2. Vertical ascension beam rising FROM foot plane (y=0.86) UPWARD to top (y=0.05)
	float rise_front = mix(0.86, 0.06, pow(p, 0.72));
	float below_front = smoothstep(rise_front - 0.06, rise_front + 0.08, q.y) * step(q.y, 0.88);
	float dx = abs(q.x - 0.5) * 2.0;
	float col_w = mix(0.62, 0.24, p);
	float col_body = smoothstep(col_w, 0.0, dx) * below_front;
	float col_core = smoothstep(col_w * 0.36, 0.0, dx) * below_front;

	// 3. Rising horizontal bright ring band sweeping upward along the column
	float band_y = mix(0.86, 0.14, p);
	float band = smoothstep(0.08, 0.0, abs(q.y - band_y)) * smoothstep(col_w * 1.15, 0.0, dx);

	// Vertical height fade toward top
	float top_fade = smoothstep(0.02, 0.22, q.y);
	float life_fade = sin(p * 3.1415926);

	vec3 cyan_c = vec3(0.549, 0.878, 0.922);
	vec3 gold_c = vec3(1.0, 0.87, 0.42);
	vec3 white_c = vec3(1.0, 0.99, 0.90);

	vec3 rgb = cyan_c * (col_body * 0.45)
		+ gold_c * (foot_ring * 1.1 + foot_glow * 0.65 + col_body * 0.65 + band * 0.9)
		+ white_c * (col_core * 0.85 + band * 0.7 + foot_ring * 0.5);

	float alpha = clamp((foot_ring * 0.95 + foot_glow * 0.45 + (col_body * 0.48 + col_core * 0.42 + band * 0.82) * top_fade) * (0.25 + 0.75 * life_fade), 0.0, 0.94);
	COLOR = vec4(rgb * v_modulate.rgb, alpha * v_modulate.a);
}
