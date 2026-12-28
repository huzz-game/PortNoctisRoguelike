shader_type canvas_item;
render_mode blend_add, unshaded;
// Inward-flowing starlight/essence siphon shader for Star-Core Reliquaries.
// Uses monotonically integrated phases (scroll_phase, spin_phase) from GDScript so
// proximity acceleration/deceleration is 100% continuous and NEVER jumps or reverses.

instance uniform float scroll_phase = 0.0;
instance uniform float spin_phase = 0.0;
instance uniform float siphon_boost = 0.0;
uniform float twist_strength = 0.65;
uniform float max_alpha : hint_range(0.1, 0.85) = 0.72;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	if (r > 1.0 || r < 0.06) {
		discard;
	}
	float ang = atan(centered.y, centered.x);
	float r_scroll = fract(r + scroll_phase);
	float ang_twist = ang + (1.0 - r) * twist_strength - spin_phase;
	vec2 sample_uv = vec2(0.5) + vec2(cos(ang_twist), sin(ang_twist)) * (r_scroll * 0.48);
	vec4 tex = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0)));

	float outer_fade = clamp((1.0 - r) / 0.34, 0.0, 1.0);
	float inner_fade = clamp((r - 0.06) / 0.22, 0.0, 1.0);
	float pulse = 0.82 + 0.18 * sin(scroll_phase * 5.2);
	float alpha = tex.a * outer_fade * inner_fade * pulse * max_alpha * (1.0 + 0.24 * siphon_boost) * v_modulate.a;
	COLOR = vec4(tex.rgb * v_modulate.rgb, clamp(alpha, 0.0, 0.80));
}
