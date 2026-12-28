shader_type canvas_item;
render_mode blend_mix, unshaded;
// Physical 3-stage crater & terrain-scar shader for W03 Meteor Rain (gl_compatibility):
// 1) Active burn / fresh impact heat (heat_ratio = 1.0 -> 0.0): golden-white veins -> red-amber embers -> cold charred stone.
// 2) Outside-in radial weathering (weather_ratio = 0.0 -> 1.0): outer pebbles settle first, deep center crack fades last to 0 alpha.

// Zero-UBO shared material: per-crater (heat_ratio, 1.0 - weather_ratio, pulse_phase / TAU)
// packed in Sprite2D.self_modulate (default Color.WHITE = fresh glowing crater, 0 instance uniforms).

varying vec4 v_params;

void vertex() {
	v_params = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.03) {
		discard;
	}

	float heat_ratio = clamp(v_params.r, 0.0, 1.0);
	float weather_ratio = clamp(1.0 - v_params.g, 0.0, 1.0);
	float pulse_phase = v_params.b * 6.2831853;

	// Distinguish hot fissure pixels (high R-B) from slate/soot rubble pixels
	float warmth = clamp((tex.r - tex.b) * 1.85, 0.0, 1.0);
	float pulse = 0.80 + 0.25 * sin(TIME * 7.2 + pulse_phase);

	// Stage A: Thermal cooling (blazing gold -> glowing orange-red ember -> cold charred slate)
	vec3 cold_soot = mix(tex.rgb, vec3(0.11, 0.13, 0.21), warmth * 0.88);
	vec3 dim_ember = mix(cold_soot, vec3(0.76, 0.27, 0.09), warmth * 0.82);
	float ember_stage = smoothstep(0.0, 0.42, heat_ratio);
	float magma_stage = smoothstep(0.35, 1.0, heat_ratio);

	vec3 base_rgb = mix(cold_soot, dim_ember, ember_stage);
	base_rgb = mix(base_rgb, tex.rgb, magma_stage);
	vec3 glow_boost = vec3(1.0, 0.74, 0.20) * warmth * magma_stage * (pulse * 0.36);
	vec3 cooled_rgb = clamp(base_rgb + glow_boost, vec3(0.0), vec3(1.0));

	// Stage B: Outside-in radial weathering & slate floor assimilation (zero sudden pop!)
	vec2 rel = (UV - vec2(0.5)) * 2.0;
	float edge_dist = clamp(length(rel), 0.0, 1.15);
	float darkness = 1.0 - dot(cooled_rgb, vec3(0.3333));
	float stone_keep = clamp(0.56 - edge_dist * 0.42 + darkness * 0.14, 0.02, 0.68);

	float local_fade = smoothstep(stone_keep * 0.52, min(0.98, stone_keep * 0.52 + 0.50), weather_ratio);
	float global_tail = smoothstep(0.70, 1.0, weather_ratio);
	float visibility = (1.0 - local_fade) * (1.0 - global_tail);

	vec3 final_rgb = mix(cooled_rgb, vec3(0.14, 0.17, 0.26), weather_ratio * 0.52);
	float alpha = tex.a * visibility * 0.92;
	if (alpha < 0.008) {
		discard;
	}
	COLOR = vec4(final_rgb, alpha);
}
