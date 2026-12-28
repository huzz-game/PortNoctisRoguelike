shader_type canvas_item;
render_mode unshaded;
// Shared spinning + pulsing pixel sigil shader (gl_compatibility safe: texture() called directly in fragment).

uniform float spin_speed = 1.2;
uniform float pulse_speed = 4.0;
uniform float max_alpha : hint_range(0.1, 1.0) = 0.85;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float a = TIME * spin_speed;
	float c = cos(a);
	float s = sin(a);
	vec2 rotated = vec2(centered.x * c - centered.y * s, centered.x * s + centered.y * c) + vec2(0.5);
	if (rotated.x < 0.0 || rotated.x > 1.0 || rotated.y < 0.0 || rotated.y > 1.0) {
		discard;
	}
	vec4 tex = texture(TEXTURE, rotated);
	float pulse = 0.82 + 0.18 * sin(TIME * pulse_speed);
	COLOR = vec4(tex.rgb * tint_color.rgb, tex.a * tint_color.a * pulse * max_alpha);
}
