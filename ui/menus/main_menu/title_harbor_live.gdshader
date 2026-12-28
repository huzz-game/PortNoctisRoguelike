shader_type canvas_item;
render_mode unshaded;

// Minimal Port Noctis Title Screen shader:
// Keeps ONLY the Summit Star-Core Spire glow and subtle twinkling night-sky pixel stars
// (paired with PixelFireflies in main_menu.tscn); all other harbor elements remain static.
// gl_compatibility safe: zero early return in fragment().

uniform float u_time = 0.0;
uniform int u_ending_mode = 0; // 0: default night, 1: ending A, 2: ending B dawn, 3: ending C sunrise

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float in_rect(vec2 uv, vec2 p0, vec2 p1) {
	vec2 s = step(p0, uv) * step(uv, p1);
	return s.x * s.y;
}

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);
	vec4 col = base;
	vec2 aspect = vec2(1280.0 / 720.0, 1.0);

	// 1. Summit Star-Core Spire breathing glow + rising internal crystal resonance + halo glints
	vec2 core_pos = vec2(0.144, 0.096);
	float core_dist = length((uv - core_pos) * aspect);
	float core_pulse = 0.72 + 0.34 * sin(u_time * 2.0);
	float core_glow = exp(-core_dist * core_dist * 120.0) * 0.42 * core_pulse;
	float core_outer = exp(-core_dist * core_dist * 26.0) * 0.12 * core_pulse;
	vec3 core_color = (u_ending_mode == 1)
		? mix(vec3(1.0, 0.76, 0.34), vec3(0.95, 0.22, 0.30), 0.35 + 0.20 * sin(u_time * 2.2))
		: vec3(1.0, 0.87, 0.48);
	col.rgb += core_color * (core_glow + core_outer);

	float in_spire = in_rect(uv, vec2(0.125, 0.025), vec2(0.156, 0.175)) * smoothstep(0.45, 0.78, base.r);
	float rise_wave = sin((0.18 - uv.y) * 58.0 - u_time * 4.2);
	float spire_sheen = smoothstep(0.15, 0.95, rise_wave) * in_spire;
	col.rgb += vec3(1.0, 0.96, 0.74) * spire_sheen * 0.50;

	vec2 ring_delta = (uv - vec2(0.144, 0.128)) / vec2(0.078, 0.028);
	float ring_r = length(ring_delta);
	float ring_band = exp(-pow((ring_r - 1.0) * 14.0, 2.0));
	float ring_ang = atan(ring_delta.y, ring_delta.x);
	float spark_ang_a = mod(u_time * 1.15, 6.2831853) - 3.1415926;
	float spark_ang_b = mod(-u_time * 0.78 + 2.4, 6.2831853) - 3.1415926;
	float diff_a = abs(atan(sin(ring_ang - spark_ang_a), cos(ring_ang - spark_ang_a)));
	float diff_b = abs(atan(sin(ring_ang - spark_ang_b), cos(ring_ang - spark_ang_b)));
	float glint_a = ring_band * exp(-diff_a * diff_a * 7.5) * 0.65;
	float glint_b = ring_band * exp(-diff_b * diff_b * 10.0) * 0.45;
	float ring_breath = ring_band * (0.12 + 0.08 * sin(u_time * 2.4 + ring_ang * 2.0));
	col.rgb += vec3(1.0, 0.94, 0.66) * (glint_a + ring_breath);
	col.rgb += vec3(0.56, 0.90, 0.96) * glint_b;

	// 2. Subtle Twinkling 2px Pinpoint Pixel Stars in the Deep Indigo Night Sky
	if (uv.y < 0.34 && base.r < 0.16 && base.g < 0.22 && base.b > 0.16 && base.b < 0.36) {
		vec2 star_cell = floor(uv * vec2(640.0, 360.0));
		float s_seed = hash21(star_cell);
		if (s_seed > 0.9988) {
			float tw = 0.5 + 0.5 * sin(u_time * (1.8 + fract(s_seed * 73.1) * 2.2) + s_seed * 40.0);
			float fade_y = 1.0 - smoothstep(0.22, 0.34, uv.y);
			col.rgb += vec3(0.88, 0.94, 1.0) * pow(tw, 2.0) * fade_y * 0.62;
		}
	}

	COLOR = col;
}
