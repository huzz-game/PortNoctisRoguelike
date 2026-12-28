shader_type canvas_item;
render_mode unshaded;
// Lightweight single-pass 2D dynamic starlight & warm lantern halo overlay (gl_compatibility safe).
// Supports up to 12 dynamic warm lights without darkening the battlefield when ambient_color.a == 0.0.

uniform vec4 ambient_color : source_color = vec4(0.055, 0.068, 0.165, 0.0);
uniform vec4 warm_tint : source_color = vec4(1.0, 0.86, 0.50, 1.0);
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform int light_count = 1;
uniform vec2 light_positions[12];
uniform float light_radii[12];
uniform float light_strengths[12];

void fragment() {
	vec2 pixel_pos = UV * viewport_size;
	float total_light = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= light_count) {
			break;
		}
		float radius = max(light_radii[i], 1.0);
		float dist = distance(pixel_pos, light_positions[i]);
		float norm_d = clamp(dist / radius, 0.0, 1.0);
		float falloff = smoothstep(1.0, 0.0, norm_d);
		falloff = falloff * falloff;
		total_light += falloff * light_strengths[i];
	}
	float lit = clamp(total_light, 0.0, 1.0);
	float has_veil = step(0.005, ambient_color.a);
	float veil_alpha = ambient_color.a * (1.0 - lit * 0.96);
	float halo_alpha = lit * 0.13 * (1.0 - has_veil);
	float out_alpha = mix(halo_alpha, veil_alpha, has_veil);
	vec3 out_rgb = mix(warm_tint.rgb, mix(ambient_color.rgb, warm_tint.rgb, lit * 0.55), has_veil);
	COLOR = vec4(out_rgb, out_alpha);
}
