shader_type canvas_item;
render_mode unshaded;
// Lightweight world-space macro moisture/luminance perturbation for GroundBaseLayer (gl_compatibility safe).
// Samples low-frequency 288..512px world-space cells snapped to integer 8px blocks — zero blur, zero Mixels.

uniform float macro_strength : hint_range(0.0, 0.16) = 0.075;
uniform vec3 cool_moisture_shift = vec3(0.93, 0.97, 1.05);
uniform vec3 warm_moss_shift = vec3(1.05, 1.02, 0.95);

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash21(vec2 p) {
	vec2 q = fract(p * vec2(127.1, 311.7));
	q += dot(q, q + 34.23);
	return fract(q.x * q.y);
}

float smooth_macro_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	// Godot 4 canvas_item COLOR already equals texture(TEXTURE, UV) * vertex_color;
	// multiplying texture(TEXTURE, UV) again would square RGB and cause dark floor + border seams.
	vec4 base = COLOR;
	// Quantize world position to 16px macro-clusters so pixels inside each 32x32 tile stay razor-crisp without square outlines
	vec2 snapped_world = floor(v_world_pos / 16.0) * 16.0;
	float n_large = smooth_macro_noise(snapped_world / 480.0);
	float n_med = smooth_macro_noise(snapped_world / 256.0 + vec2(13.7, 7.3));
	float band = (n_large * 0.70 + n_med * 0.30) * 2.0 - 1.0;
	vec3 tone_tint = mix(cool_moisture_shift, warm_moss_shift, clamp(band * 0.5 + 0.5, 0.0, 1.0));
	float lum_factor = 1.0 + band * macro_strength;
	vec3 modulated = clamp(base.rgb * mix(vec3(1.0), tone_tint, macro_strength * 3.2) * lum_factor, vec3(0.0), vec3(1.0));
	COLOR = vec4(modulated, base.a);
}
