shader_type canvas_item;
render_mode blend_add, unshaded;
// Shared friendly projectile head/flame shader (gl_compatibility safe, 100% batchable).
// Keeps the front arrowhead/core razor-sharp with warm core breathing, animates flame wisps
// in crisp integer texels, and optionally feathers a baked rear tail smoothly into Line2D.

uniform float flutter_amp_px : hint_range(0.0, 5.0) = 2.0;
uniform float flutter_speed : hint_range(1.0, 40.0) = 17.0;
uniform float spatial_freq : hint_range(2.0, 32.0) = 13.5;
uniform float flow_speed : hint_range(1.0, 40.0) = 22.0;
uniform float core_pulse_amp : hint_range(0.0, 0.4) = 0.16;
uniform float tail_start_u : hint_range(0.3, 0.95) = 0.76;
uniform float spark_twinkle : hint_range(0.0, 1.0) = 0.80;
uniform float rear_fade_start : hint_range(0.0, 0.85) = 0.56;
uniform float rear_fade_end : hint_range(0.0, 0.80) = 0.28;

void fragment() {
	vec4 base_unshifted = texture(TEXTURE, UV);
	vec4 v_modulate = (base_unshifted.a > 0.05) ? clamp(COLOR / max(base_unshifted, vec4(0.004)), vec4(0.0), vec4(1.4)) : vec4(1.0, 0.95, 0.80, 0.95);
	float v_phase = 0.0;
	float dist_back = 1.0 - UV.x;
	float tail_mask = smoothstep(tail_start_u, 0.14, UV.x);

	// Pixel-snapped traveling flame wave propagating from head (UV.x=1) to tail (UV.x=0)
	float t = TIME * flutter_speed + v_phase;
	float wave = sin(dist_back * spatial_freq - t) * 0.65
		+ sin(dist_back * (spatial_freq * 1.95) - t * 1.68) * 0.35;
	float dy_px = floor(wave * flutter_amp_px * tail_mask + 0.5);
	vec2 su = UV + vec2(0.0, dy_px * TEXTURE_PIXEL_SIZE.y);
	if (su.y < 0.0 || su.y > 1.0) {
		discard;
	}

	vec4 tex = texture(TEXTURE, su);
	if (tex.a < 0.04) {
		discard;
	}

	// Optional wavy flame-tongue feathering of rigid baked rear tail into the dynamic Line2D ribbon
	float rear_keep = 1.0;
	if (rear_fade_start > rear_fade_end + 0.001) {
		float edge_jitter = 0.05 * sin(UV.y * 26.0 - TIME * 14.0 + v_phase);
		rear_keep = smoothstep(rear_fade_end + edge_jitter, rear_fade_start + edge_jitter, UV.x);
		if (rear_keep < 0.02) {
			discard;
		}
	}

	// Backward-streaming combustion surge along the flame body
	float surge = 1.0 + 0.24 * tail_mask * sin(dist_back * 19.0 - TIME * flow_speed + v_phase);
	float core_mask = smoothstep(0.46, 0.80, UV.x) * smoothstep(0.28, 0.05, abs(UV.y - 0.5));
	float core_pulse = 1.0 + core_pulse_amp * core_mask * sin(TIME * (flutter_speed * 0.9) + v_phase);

	// Pixel-cell twinkle on detached stray sparks around the rear flame
	vec2 cell = floor(su / (TEXTURE_PIXEL_SIZE * 2.0));
	float cell_hash = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float edge_spark = smoothstep(0.07, 0.17, abs(UV.y - 0.5)) * tail_mask;
	float twinkle = 0.45 + 0.75 * (0.5 + 0.5 * sin(TIME * 15.0 + cell_hash * 6.2831853 + v_phase));
	float spark_gain = mix(1.0, twinkle, edge_spark * spark_twinkle);
	float spark_alpha = mix(1.0, clamp(twinkle * 1.15, 0.25, 1.0), edge_spark * spark_twinkle * 0.80);

	vec3 rgb = tex.rgb * v_modulate.rgb * surge * core_pulse * spark_gain;
	float final_a = tex.a * v_modulate.a * spark_alpha * rear_keep;
	COLOR = vec4(rgb, clamp(final_a, 0.0, 1.0));
}
