shader_type canvas_item;
render_mode blend_mix, unshaded;
// Shared enemy projectile head shader (strict faction isolation).
// Alpha-blended pitch-black devouring core with pulsing, pixel-snapped writhing crimson spikes.

uniform vec4 void_core_color : source_color = vec4(0.031, 0.024, 0.063, 1.0);
uniform vec4 crimson_peak_color : source_color = vec4(1.0, 0.24, 0.36, 1.0);
uniform float pulse_speed : hint_range(1.0, 30.0) = 12.0;
uniform float writhe_amp_px : hint_range(0.0, 2.5) = 0.9;

void fragment() {
	vec4 base_unshifted = texture(TEXTURE, UV);
	vec4 v_modulate = (base_unshifted.a > 0.08) ? clamp(COLOR / max(base_unshifted, vec4(0.004)), vec4(0.0), vec4(1.2)) : vec4(1.0);
	float v_phase = 0.0;
	vec2 centered = UV - vec2(0.5);
	float r = length(centered);
	float ang = atan(centered.y, centered.x);

	// Keep pure black core rock-solid while outer crimson spikes writhe in crisp integer texels
	float spike_mask = smoothstep(0.18, 0.36, r);
	float w = sin(ang * 4.0 - TIME * pulse_speed + v_phase);
	vec2 dir = (r > 0.001) ? (centered / r) : vec2(0.0);
	vec2 off_px = floor(dir * w * writhe_amp_px * spike_mask + 0.5);
	vec2 su = UV + off_px * TEXTURE_PIXEL_SIZE;
	if (su.x < 0.0 || su.x > 1.0 || su.y < 0.0 || su.y > 1.0) {
		discard;
	}

	vec4 tex = texture(TEXTURE, su);
	if (tex.a < 0.08) {
		discard;
	}

	float is_rim = smoothstep(0.22, 0.55, tex.r);
	float rim_pulse = 0.5 + 0.5 * sin(TIME * pulse_speed + ang * 2.0 + v_phase);
	vec3 base_rgb = tex.rgb * v_modulate.rgb;
	vec3 rim_rgb = mix(base_rgb, crimson_peak_color.rgb, rim_pulse * 0.42);
	vec3 final_rgb = mix(void_core_color.rgb, rim_rgb, is_rim);
	COLOR = vec4(final_rgb, tex.a * v_modulate.a);
}
