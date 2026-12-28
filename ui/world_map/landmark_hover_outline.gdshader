shader_type canvas_item;
render_mode unshaded;

// Crisp multi-ring Sel-Out silhouette shader for independent RGBA World Pyramid landmarks.
// Samples built-in TEXTURE directly inside fragment() (avoids Godot 4.7 GLES3 helper-sampler bug).
uniform vec4 outline_color : source_color = vec4(0.08, 0.10, 0.16, 0.88);
uniform float outline_px : hint_range(0.0, 4.0) = 1.0;
uniform float brightness_boost : hint_range(0.5, 1.4) = 1.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a > 0.5) {
		vec3 lit = min(base.rgb * brightness_boost, vec3(1.0));
		COLOR = vec4(lit, base.a) * COLOR;
	} else if (outline_px > 0.1) {
		vec2 s1 = TEXTURE_PIXEL_SIZE * outline_px;
		float m1 = max(
			max(texture(TEXTURE, UV + vec2(0.0, -s1.y)).a, texture(TEXTURE, UV + vec2(0.0, s1.y)).a),
			max(texture(TEXTURE, UV + vec2(-s1.x, 0.0)).a, texture(TEXTURE, UV + vec2(s1.x, 0.0)).a)
		);
		float m2 = max(
			max(texture(TEXTURE, UV + vec2(-s1.x, -s1.y)).a, texture(TEXTURE, UV + vec2(s1.x, -s1.y)).a),
			max(texture(TEXTURE, UV + vec2(-s1.x, s1.y)).a, texture(TEXTURE, UV + vec2(s1.x, s1.y)).a)
		);
		float max_a = max(m1, m2);
		if (outline_px > 1.5) {
			vec2 s2 = TEXTURE_PIXEL_SIZE * (outline_px * 0.5);
			float m3 = max(
				max(texture(TEXTURE, UV + vec2(0.0, -s2.y)).a, texture(TEXTURE, UV + vec2(0.0, s2.y)).a),
				max(texture(TEXTURE, UV + vec2(-s2.x, 0.0)).a, texture(TEXTURE, UV + vec2(s2.x, 0.0)).a)
			);
			max_a = max(max_a, m3);
		}
		if (max_a > 0.5) {
			COLOR = vec4(outline_color.rgb, outline_color.a * COLOR.a);
		} else {
			COLOR = base * COLOR;
		}
	} else {
		COLOR = base * COLOR;
	}
}
