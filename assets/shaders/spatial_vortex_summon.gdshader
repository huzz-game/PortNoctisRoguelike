shader_type canvas_item;
render_mode unshaded;
// Kamui-style polar spiral spatial rift summon vortex (3/4 perspective applied via parent scale).
// Crisp golden-white twisting spiral arms around a deep twilight-indigo rift eye.

instance uniform float open_progress = 0.0;
uniform float twist_amount = 5.6;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	if (open_progress <= 0.01) {
		discard;
	}
	// Snap UV to crisp pixel grid (48x48 feel)
	vec2 q_uv = floor(UV * 48.0) / 48.0;
	vec2 centered = (q_uv - vec2(0.5)) * 2.0;
	float r = length(centered);
	float eff_r = r / max(open_progress, 0.06);
	if (eff_r > 1.0) {
		discard;
	}

	float ang = atan(centered.y, centered.x);
	float swirl = twist_amount * pow(1.0 - clamp(eff_r, 0.0, 1.0), 1.45);
	float phase = ang * 3.0 + swirl - TIME * 12.0;
	float arm = smoothstep(0.18, 0.72, sin(phase));
	float arm_hot = smoothstep(0.68, 0.96, sin(phase));

	float core_eye = smoothstep(0.42, 0.14, eff_r);
	float outer_fade = smoothstep(1.0, 0.72, eff_r);

	vec3 void_col = vec3(0.06, 0.05, 0.16);
	vec3 indigo_col = vec3(0.32, 0.25, 0.62);
	vec3 gold_col = vec3(1.0, 0.86, 0.40);
	vec3 hot_col = vec3(1.0, 0.99, 0.90);

	vec3 rgb = mix(indigo_col, gold_col, arm);
	rgb = mix(rgb, hot_col, arm_hot * 0.9);
	rgb = mix(rgb, void_col, core_eye * 0.85);
	float alpha = clamp((core_eye * 0.94 + arm * 0.92 + 0.25) * outer_fade, 0.0, 0.96) * v_modulate.a;
	COLOR = vec4(rgb * v_modulate.rgb, alpha);
}
