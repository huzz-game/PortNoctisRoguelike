shader_type canvas_item;
render_mode blend_add, unshaded;
// Shared spinning orbit fireball shader (gl_compatibility safe, 100% batchable).
// Softly rounds the flat campfire base of orbit_flame_strip.png into a smooth glowing comet nose
// when rotated along the 3/4 orbital tangent, with subtle warm core breathing.

uniform float frame_count = 10.0;
uniform float nose_center_y = 0.61;
uniform float nose_radius = 0.145;

varying vec4 v_modulate;
varying float v_phase;

void vertex() {
	v_modulate = COLOR;
	vec2 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	v_phase = dot(world_origin, vec2(0.005, 0.004));
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.04) {
		discard;
	}
	vec2 local_uv = vec2(fract(UV.x * frame_count), UV.y);
	float nose_mask = 1.0;
	if (local_uv.y > nose_center_y) {
		vec2 d = vec2((local_uv.x - 0.50) * 1.05, local_uv.y - nose_center_y);
		nose_mask = smoothstep(nose_radius, nose_radius * 0.68, length(d));
	}
	float pulse = 0.94 + 0.10 * sin(TIME * 14.0 + v_phase);
	float final_a = tex.a * v_modulate.a * nose_mask;
	if (final_a < 0.04) {
		discard;
	}
	COLOR = vec4(tex.rgb * v_modulate.rgb * pulse, clamp(final_a, 0.0, 1.0));
}
