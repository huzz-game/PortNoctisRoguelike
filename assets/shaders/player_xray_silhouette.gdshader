shader_type canvas_item;
render_mode unshaded;
// Zero-backbuffer-copy local X-ray silhouette shader for Port Noctis (gl_compatibility safe).
// Supports:
//   1. Pixel-accurate sprite-alpha occluders (occ_count 0..2 via XRayOccluder2D — primary path).
//   2. Legacy polygon occluders (count0 / count1 via xray_occlude_y_sort — transition fallback).
// Only the Player's lightweight foreground XRaySilhouette node (z=+8, hidden when clear) draws
// translucent starlight pixels strictly where occluded, keeping exposed limbs/feet 100% crisp.

// Primary pixel-accurate sprite-alpha occluders (up to 2 simultaneous)
uniform int occ_count = 0;
uniform sampler2D occ_tex0 : filter_nearest, repeat_disable;
uniform sampler2D occ_tex1 : filter_nearest, repeat_disable;
uniform vec3 occ0_u = vec3(0.0);
uniform vec3 occ0_v = vec3(0.0);
uniform vec4 occ0_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 occ1_u = vec3(0.0);
uniform vec3 occ1_v = vec3(0.0);
uniform vec4 occ1_bounds = vec4(0.0, 0.0, 1.0, 1.0);

// Legacy polygon fallback (active only when count0 >= 3 or count1 >= 3)
uniform int count0 = 0;
uniform vec2 poly0[48];
uniform int count1 = 0;
uniform vec2 poly1[48];

// 2.5D terrain depth occlusion (matches player_hit_flash.gdshader bit-for-bit)
uniform bool has_terrain_depth = false;
uniform sampler2D terrain_depth_tex : filter_nearest, repeat_disable;
uniform vec2 terrain_world_size = vec2(2048.0, 1408.0);
uniform float actor_depth_z = 0.0;
uniform float terrain_depth_bias = 4.0;

uniform vec4 silhouette_tint : source_color = vec4(0.68, 0.95, 1.0, 1.0);
uniform vec4 silhouette_deep : source_color = vec4(0.20, 0.44, 0.62, 1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.88;
uniform float xray_opacity : hint_range(0.0, 1.0) = 0.62;
uniform float edge_boost : hint_range(0.0, 1.0) = 0.58;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

bool point_in_poly0(vec2 p) {
	if (count0 < 3) {
		return false;
	}
	bool inside = false;
	int j = count0 - 1;
	for (int i = 0; i < 48; i++) {
		if (i >= count0) {
			break;
		}
		vec2 pi = poly0[i];
		vec2 pj = poly0[j];
		if ((pi.y > p.y) != (pj.y > p.y) &&
			p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x) {
			inside = !inside;
		}
		j = i;
	}
	return inside;
}

bool point_in_poly1(vec2 p) {
	if (count1 < 3) {
		return false;
	}
	bool inside = false;
	int j = count1 - 1;
	for (int i = 0; i < 48; i++) {
		if (i >= count1) {
			break;
		}
		vec2 pi = poly1[i];
		vec2 pj = poly1[j];
		if ((pi.y > p.y) != (pj.y > p.y) &&
			p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x) {
			inside = !inside;
		}
		j = i;
	}
	return inside;
}

void fragment() {
	// Redline #006: texture() calls placed directly inside fragment()
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}

	bool occluded = false;
	if (occ_count >= 1) {
		vec3 wp3 = vec3(v_world_pos, 1.0);
		vec2 uv0 = vec2(dot(occ0_u, wp3), dot(occ0_v, wp3));
		if (uv0.x >= occ0_bounds.x && uv0.x < occ0_bounds.z && uv0.y >= occ0_bounds.y && uv0.y < occ0_bounds.w) {
			if (texture(occ_tex0, uv0).a > 0.5) {
				occluded = true;
			}
		}
		if (!occluded && occ_count >= 2) {
			vec2 uv1 = vec2(dot(occ1_u, wp3), dot(occ1_v, wp3));
			if (uv1.x >= occ1_bounds.x && uv1.x < occ1_bounds.z && uv1.y >= occ1_bounds.y && uv1.y < occ1_bounds.w) {
				if (texture(occ_tex1, uv1).a > 0.5) {
					occluded = true;
				}
			}
		}
	}

	if (!occluded && (count0 >= 3 || count1 >= 3)) {
		occluded = point_in_poly0(v_world_pos) || point_in_poly1(v_world_pos);
	}

	if (!occluded && has_terrain_depth) {
		vec2 td_uv = v_world_pos / max(terrain_world_size, vec2(1.0));
		if (td_uv.x >= 0.0 && td_uv.x <= 1.0 && td_uv.y >= 0.0 && td_uv.y <= 1.0) {
			vec4 td = texture(terrain_depth_tex, td_uv);
			float terrain_h = (floor(td.r * 255.0 + 0.5) * 256.0 + floor(td.g * 255.0 + 0.5)) / 16.0;
			if (v_world_pos.y + terrain_h > actor_depth_z + terrain_depth_bias) {
				occluded = true;
			}
		}
	}

	if (!occluded) {
		discard;
	}

	// Stylized monochrome starlight X-ray silhouette + 1px pixel-edge rim so occluded pixels
	// unmistakably read as "behind solid geometry" rather than full-color ghosting in front.
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 sil_col = mix(silhouette_deep.rgb, silhouette_tint.rgb, clamp(lum * 1.15 + 0.15, 0.0, 1.0));
	float a_l = texture(TEXTURE, UV + vec2(-TEXTURE_PIXEL_SIZE.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
	float a_u = texture(TEXTURE, UV + vec2(0.0, -TEXTURE_PIXEL_SIZE.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
	float is_edge = (min(min(a_l, a_r), min(a_u, a_d)) < 0.2) ? 1.0 : 0.0;
	vec3 base_rgb = mix(tex.rgb, sil_col, tint_mix);
	vec3 rim_gold = vec3(1.0, 0.93, 0.68);
	vec3 out_rgb = mix(base_rgb, rim_gold, is_edge * edge_boost);
	float out_a = clamp(tex.a * (xray_opacity + is_edge * 0.24), 0.0, 0.92);
	COLOR = vec4(out_rgb, out_a);
}
