shader_type canvas_item;
// gate:ignore SHADER_UNSHADED_DEFAULT — intentionally lit by StarfallTavern normal-mapped PointLight2D.
// Lightweight gl_compatibility-safe player localized hit-flash + zero-backbuffer-copy polygon occlusion shader.

instance uniform vec2 hit_uv = vec2(0.5, 0.5);
instance uniform float hit_flash = 0.0;
instance uniform float hit_radius = 0.42;
instance uniform vec3 hit_color = vec3(1.0, 0.45, 0.48);

// G-Studio runtime polygon occlusion uniforms (zero-cost bypass when point_count == 0)
// Supports up to 2 simultaneous overlapping occlude polygons (slot 0 + slot 1).
uniform int point_count = 0;
uniform vec2 poly[64];
uniform float occlude_opacity : hint_range(0.0, 1.0) = 0.0;
uniform int point_count_1 = 0;
uniform vec2 poly_1[64];
uniform float occlude_opacity_1 : hint_range(0.0, 1.0) = 0.0;
uniform bool use_screen_mask = false;
uniform float brightness_threshold : hint_range(0.0, 1.0) = 0.45;

// 2.5D terrain depth occlusion (zero-cost bypass when has_terrain_depth == false)
uniform bool has_terrain_depth = false;
uniform sampler2D terrain_depth_tex : filter_nearest, repeat_disable;
uniform vec2 terrain_world_size = vec2(2048.0, 1408.0);
uniform float actor_depth_z = 0.0;
uniform float terrain_depth_bias = 4.0;

varying vec4 v_modulate;
varying vec2 v_world_pos;

void vertex() {
	v_modulate = COLOR;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

bool point_in_polygon(vec2 p) {
	bool inside = false;
	int j = point_count - 1;
	for (int i = 0; i < 64; i++) {
		if (i >= point_count) {
			break;
		}
		vec2 pi = poly[i];
		vec2 pj = poly[j];
		if ((pi.y > p.y) != (pj.y > p.y) &&
			p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x) {
			inside = !inside;
		}
		j = i;
	}
	return inside;
}

bool point_in_polygon_1(vec2 p) {
	bool inside = false;
	int j = point_count_1 - 1;
	for (int i = 0; i < 64; i++) {
		if (i >= point_count_1) {
			break;
		}
		vec2 pi = poly_1[i];
		vec2 pj = poly_1[j];
		if ((pi.y > p.y) != (pj.y > p.y) &&
			p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x) {
			inside = !inside;
		}
		j = i;
	}
	return inside;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.05) {
		discard;
	}
	if (has_terrain_depth) {
		vec2 td_uv = v_world_pos / max(terrain_world_size, vec2(1.0));
		if (td_uv.x >= 0.0 && td_uv.x <= 1.0 && td_uv.y >= 0.0 && td_uv.y <= 1.0) {
			vec4 td = texture(terrain_depth_tex, td_uv);
			float terrain_h = (floor(td.r * 255.0 + 0.5) * 256.0 + floor(td.g * 255.0 + 0.5)) / 16.0;
			if (v_world_pos.y + terrain_h > actor_depth_z + terrain_depth_bias) {
				discard;
			}
		}
	}
	float d = distance(UV, hit_uv);
	float local_core = smoothstep(hit_radius, hit_radius * 0.12, d);
	float local_mix = clamp(local_core * 0.80 + 0.14, 0.0, 0.84) * hit_flash;
	vec3 tinted = base.rgb * v_modulate.rgb;
	vec3 out_rgb = mix(tinted, hit_color, local_mix);
	float out_alpha = base.a * v_modulate.a;

	float occ_mult = 1.0;
	if (point_count > 0 && point_in_polygon(v_world_pos)) {
		occ_mult = min(occ_mult, clamp(occlude_opacity, 0.0, 1.0));
	}
	if (point_count_1 > 0 && point_in_polygon_1(v_world_pos)) {
		occ_mult = min(occ_mult, clamp(occlude_opacity_1, 0.0, 1.0));
	}
	out_alpha *= occ_mult;

	COLOR = vec4(out_rgb, out_alpha);
}
