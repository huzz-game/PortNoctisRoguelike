shader_type canvas_item;
render_mode unshaded;

uniform vec4 ring_color_light : source_color = vec4(1.0, 0.91, 0.54, 1.0);
uniform vec4 ring_color_mid : source_color = vec4(0.86, 0.67, 0.28, 1.0);
uniform vec4 ring_color_dark : source_color = vec4(0.52, 0.34, 0.12, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.03, 0.05, 0.10, 0.92);
uniform vec4 bg_color : source_color = vec4(0.09, 0.14, 0.25, 1.0);
uniform float pulse_strength : hint_range(0.0, 1.0) = 0.40;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 centered = UV - vec2(0.5, 0.5);
	float dist = length(centered);
	if (dist > 0.50) {
		discard;
	}

	// Frame Yao's head/shoulders cleanly inside the circular portrait window
	vec2 portrait_uv = (UV - vec2(0.5, 0.44)) * 0.82 + vec2(0.5, 0.44);
	vec4 tex_col = texture(TEXTURE, clamp(portrait_uv, vec2(0.0), vec2(1.0)));
	// Subtle vertical radial twilight backdrop behind Yao's bust
	vec3 disc_bg = mix(bg_color.rgb * 1.35, bg_color.rgb * 0.72, clamp(dist / 0.36, 0.0, 1.0));
	vec3 portrait_rgb = mix(disc_bg, tex_col.rgb, tex_col.a);

	float pulse = 0.5 + 0.5 * sin(TIME * 3.4);
	float bevel = clamp(0.52 - (centered.x + centered.y) * 1.25, 0.0, 1.0);
	vec3 brass_rgb = mix(ring_color_dark.rgb, ring_color_mid.rgb, smoothstep(0.0, 0.55, bevel));
	brass_rgb = mix(brass_rgb, ring_color_light.rgb, smoothstep(0.45, 1.0, bevel));
	brass_rgb = mix(brass_rgb, vec3(1.0, 0.97, 0.82), pulse * pulse_strength * 0.28);

	vec4 out_col = vec4(0.0);
	if (dist <= 0.355) {
		// Circular portrait interior with crisp dark inner bevel
		float inner_lip = smoothstep(0.332, 0.355, dist);
		out_col = vec4(mix(portrait_rgb, shadow_color.rgb, inner_lip * 0.78), 1.0);
	} else if (dist <= 0.442) {
		// Solid forged-brass circular medallion ring with thin dark outer keyline
		float aa_in = smoothstep(0.350, 0.365, dist);
		float aa_out = 1.0 - smoothstep(0.426, 0.442, dist);
		vec3 col = mix(shadow_color.rgb, brass_rgb, aa_in * aa_out);
		out_col = vec4(col, 1.0);
	} else {
		// Soft drop shadow & breathing golden rim outside the brass ring
		float outer_a = (1.0 - smoothstep(0.442, 0.498, dist)) * (0.86 + 0.12 * pulse * pulse_strength);
		float gold_rim = (1.0 - smoothstep(0.442, 0.472, dist)) * 0.35 * pulse;
		vec3 rim_rgb = mix(shadow_color.rgb, ring_color_light.rgb, gold_rim);
		out_col = vec4(rim_rgb, outer_a);
	}

	COLOR = out_col * v_modulate;
}
