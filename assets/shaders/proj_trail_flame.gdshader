shader_type canvas_item;
render_mode blend_add, unshaded;
// Shared friendly magic/flame/prism Line2D trail shader (gl_compatibility safe, 100% batchable).
// Uses progressive head->tail flame erosion + detached pixel sparks + 3-tier cooling palette
// so the trail dissolves organically like living fire/plasma with zero seam hotspot.

uniform float scroll_speed : hint_range(0.5, 10.0) = 3.6;
uniform float tile_x : hint_range(0.5, 4.0) = 1.25;
uniform float wobble_amp : hint_range(0.0, 0.25) = 0.09;
uniform float wobble_speed : hint_range(2.0, 35.0) = 19.0;
uniform vec4 outer_color : source_color = vec4(0.96, 0.24, 0.0, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.64, 0.04, 1.0);
uniform vec4 core_hot_color : source_color = vec4(1.0, 0.94, 0.55, 1.0);
uniform float head_fade_span : hint_range(0.05, 0.45) = 0.28;
uniform vec2 tex_res = vec2(64.0, 16.0);

void fragment() {
	vec4 v_grad = vec4(1.0, 1.0, 1.0, 0.95);
	float v_phase = 0.0;
	float along = UV.x;
	float back = 1.0 - along;

	// Pixel-snapped internal flame lick streaming from head (along=1) to tail (along=0)
	float lick = sin(back * 9.5 - TIME * wobble_speed + v_phase) * 0.65
		+ sin(back * 18.0 - TIME * (wobble_speed * 1.5) + v_phase) * 0.35;
	float v_off = lick * wobble_amp * (back * back);
	float v_q = floor(clamp(UV.y + v_off, 0.0, 0.999) * tex_res.y) / tex_res.y;

	// Dual-phase backward-scrolling pixel texture (weighted blend preserves airy flame gaps!)
	float p1 = fract(along * tile_x + TIME * scroll_speed);
	float p2 = fract(p1 + 0.5);
	float w1 = sin(p1 * 3.14159265);
	float w2 = sin(p2 * 3.14159265);
	float u1 = floor(mix(0.22, 0.96, p1) * tex_res.x) / tex_res.x;
	float u2 = floor(mix(0.22, 0.96, p2) * tex_res.x) / tex_res.x;
	float a1 = texture(TEXTURE, vec2(u1, v_q)).a;
	float a2 = texture(TEXTURE, vec2(u2, v_q)).a;
	float w_sum = max(w1 + w2, 0.001);
	float flame_tex = (a1 * w1 + a2 * w2) / w_sum;
	float spark_tex = max(a1 * w1, a2 * w2);

	// Progressive flame erosion & tapered ribbon width toward tail tip so Sprite2D ribbon narrows organically
	float dist_y = abs(UV.y - 0.5) * 2.0;
	float width_env = mix(0.28, 1.0, smoothstep(0.0, 0.76, along));
	float spine_env = smoothstep(width_env, width_env * 0.14, dist_y);
	float erode_ripple = 0.78 + 0.34 * sin(back * 17.0 - TIME * (wobble_speed * 1.15) + v_q * 9.0 + v_phase);
	float density = flame_tex * spine_env * erode_ripple;

	float erode_thresh = mix(0.54, 0.14, smoothstep(0.0, 0.78, along));
	float body_a = smoothstep(erode_thresh, erode_thresh + 0.24, density);
	float spark_a = step(0.64, spark_tex) * smoothstep(0.04, 0.34, along) * 0.85;
	float shape_a = max(body_a, spark_a);

	// Smooth complementary fade-in behind head (eliminates additive white hotspot at seam!)
	float tail_fade = smoothstep(0.0, 0.34, along);
	float head_blend = smoothstep(1.0, 1.0 - head_fade_span, along);
	float final_a = shape_a * tail_fade * head_blend * v_grad.a;
	if (final_a < 0.04) {
		discard;
	}

	// Natural thermal cooling: hot cream-gold ONLY at inner neck, cooling to fiery amber-orange at tail
	float heat = clamp(
		density * mix(0.26, 1.10, along) + (1.0 - dist_y) * 0.22 * along * along,
		0.0,
		1.0
	);
	vec3 ramp = mix(outer_color.rgb, mid_color.rgb, smoothstep(0.14, 0.52, heat));
	ramp = mix(ramp, core_hot_color.rgb, smoothstep(0.64, 0.92, heat));
	float pulse = 0.92 + 0.14 * sin(back * 12.0 - TIME * wobble_speed + v_phase);
	COLOR = vec4(ramp * pulse, clamp(final_a, 0.0, 1.0));
}
