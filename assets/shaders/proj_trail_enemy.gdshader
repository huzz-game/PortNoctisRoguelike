shader_type canvas_item;
render_mode blend_mix, unshaded;
// Shared enemy Line2D void-crimson trail shader (strict faction isolation).
// Alpha-occluding pitch-black devouring core rimmed with scrolling jagged crimson danger wisps.

uniform float scroll_speed : hint_range(0.5, 10.0) = 2.8;
uniform float tile_x : hint_range(0.5, 4.0) = 1.4;
uniform float wobble_amp : hint_range(0.0, 0.25) = 0.12;
uniform float wobble_speed : hint_range(2.0, 35.0) = 15.0;
uniform vec4 void_core_color : source_color = vec4(0.031, 0.024, 0.063, 1.0);
uniform vec4 rim_crimson_color : source_color = vec4(0.88, 0.14, 0.25, 1.0);
uniform vec4 spark_crimson_color : source_color = vec4(1.0, 0.28, 0.38, 1.0);
uniform vec2 tex_res = vec2(64.0, 16.0);

void fragment() {
	vec4 v_grad = vec4(1.0, 0.94, 0.96, 0.95);
	float v_phase = 0.0;
	float along = UV.x;
	float back = 1.0 - along;

	// Pixel-snapped writhing dark wisps flowing from head (UV.x=1) to tail (UV.x=0)
	float lick = sin(back * 10.0 - TIME * wobble_speed + v_phase) * 0.65
		+ sin(back * 19.0 - TIME * (wobble_speed * 1.5) + v_phase) * 0.35;
	float v_off = lick * wobble_amp * (back * back);
	float v_q = floor(clamp(UV.y + v_off, 0.0, 0.999) * tex_res.y) / tex_res.y;

	float p1 = fract(along * tile_x + TIME * scroll_speed);
	float p2 = fract(p1 + 0.5);
	float w1 = sin(p1 * 3.14159265);
	float w2 = sin(p2 * 3.14159265);
	float u1 = floor(mix(0.20, 0.96, p1) * tex_res.x) / tex_res.x;
	float u2 = floor(mix(0.20, 0.96, p2) * tex_res.x) / tex_res.x;
	vec4 s1 = texture(TEXTURE, vec2(u1, v_q));
	vec4 s2 = texture(TEXTURE, vec2(u2, v_q));
	vec4 flow_tex = clamp(max(s1 * w1, s2 * w2) * 1.18, vec4(0.0), vec4(1.0));

	float dist_y = abs(UV.y - 0.5) * 2.0;
	float width_env = mix(0.28, 1.0, smoothstep(0.0, 0.65, along));
	float taper_mask = smoothstep(width_env + 0.22, width_env * 0.42, dist_y);
	float spark_keep = step(0.68, flow_tex.a) * smoothstep(0.04, 0.28, along);
	float shape_a = max(flow_tex.a * taper_mask, spark_keep * 0.88);

	float tail_fade = smoothstep(0.0, 0.30, along);
	float head_soft = smoothstep(1.0, 0.86, along);
	float final_a = shape_a * v_grad.a * tail_fade * head_soft;
	if (final_a < 0.04) {
		discard;
	}

	// Inverted dark-core / crimson-rim danger mapping (NEVER pale pink or white!)
	float core_zone = smoothstep(0.54, 0.16, dist_y)
		* smoothstep(0.12, 0.58, along)
		* smoothstep(0.32, 0.72, flow_tex.a);
	float rim_pulse = 0.5 + 0.5 * sin(back * 13.0 - TIME * (wobble_speed * 1.15) + v_phase);
	vec3 danger_rim = mix(rim_crimson_color.rgb, spark_crimson_color.rgb, rim_pulse * 0.45) * v_grad.rgb;
	vec3 final_rgb = mix(danger_rim, void_core_color.rgb, core_zone);
	COLOR = vec4(final_rgb, clamp(final_a, 0.0, 1.0));
}
