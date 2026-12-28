shader_type canvas_item;
render_mode unshaded;
// Multi-Layer Seamless Pixel Terrain + Sub-Pixel SDF Road/Plaza Splatting (v5.0 Experiment · GLES3 safe).
// Blends 6 seamless terrain textures + 1 real painted cobblestone/packed-earth road texture using a
// 1024x1024 Smooth-Min Road+Plaza Signed Distance Field -> 100% seamless road-to-courtyard grounding!

uniform sampler2D biome_map : filter_linear, repeat_disable;
uniform sampler2D elev_map : filter_linear, repeat_disable;
uniform sampler2D road_plaza_sdf : filter_linear, repeat_disable;
uniform sampler2D tex_deep_ocean : filter_nearest, repeat_enable;
uniform sampler2D tex_shallow_reef : filter_nearest, repeat_enable;
uniform sampler2D tex_meadow : filter_nearest, repeat_enable;
uniform sampler2D tex_redrock : filter_nearest, repeat_enable;
uniform sampler2D tex_frost : filter_nearest, repeat_enable;
uniform sampler2D tex_basalt : filter_nearest, repeat_enable;
uniform sampler2D tex_road_cobble : filter_nearest, repeat_enable;

uniform vec2 world_size_px = vec2(10240.0, 10240.0);
uniform float tile_px = 256.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = y * 4 + x;
	if (idx == 0) return 0.03125;
	if (idx == 1) return 0.53125;
	if (idx == 2) return 0.15625;
	if (idx == 3) return 0.65625;
	if (idx == 4) return 0.78125;
	if (idx == 5) return 0.28125;
	if (idx == 6) return 0.90625;
	if (idx == 7) return 0.40625;
	if (idx == 8) return 0.21875;
	if (idx == 9) return 0.71875;
	if (idx == 10) return 0.09375;
	if (idx == 11) return 0.59375;
	if (idx == 12) return 0.96875;
	if (idx == 13) return 0.46875;
	if (idx == 14) return 0.84375;
	return 0.34375;
}

void fragment() {
	// Crisp 1px-level cartographic pixel coordinate across 10240x10240 world
	vec2 px_grid = floor(UV * world_size_px * 0.5);
	vec2 wpx = px_grid * 2.0;

	// High-frequency organic domain warp for coastlines & biome borders
	float n_macro = vnoise(wpx * 0.0075) - 0.5;
	float n_mid = vnoise(wpx * 0.024) - 0.5;
	float n_fine = vnoise(wpx * 0.072) - 0.5;
	vec2 warp_px = vec2(
		n_macro * 20.0 + n_mid * 8.0,
		(vnoise(wpx * 0.0075 + vec2(31.7, 11.3)) - 0.5) * 20.0 + n_mid * 8.0
	);
	vec2 q_uv = clamp((wpx + warp_px) / world_size_px, vec2(0.001), vec2(0.999));

	vec4 elev_data = texture(elev_map, q_uv);
	vec4 biome_w = texture(biome_map, q_uv);

	float coast_jitter = n_mid * 0.015 + n_fine * 0.008;
	float elev = elev_data.r + coast_jitter;
	float river_m = elev_data.g + n_fine * 0.06;
	float hillshade = elev_data.a;

	float dither = bayer4(px_grid);

	// Seamless 256x256 pixel base textures
	vec2 tile_uv = wpx / tile_px;
	vec2 deep_uv = tile_uv + vec2(TIME * 0.0038, sin(TIME * 0.30 + wpx.y * 0.003) * 0.002);
	vec2 shallow_uv = tile_uv + vec2(-TIME * 0.0028, TIME * 0.0016);

	vec3 c_deep = texture(tex_deep_ocean, deep_uv).rgb;
	vec3 c_shallow = texture(tex_shallow_reef, shallow_uv).rgb;
	// Anti-tiling meadow blend (breaks up repeating tan spot grids at 1.0x zoom!)
	vec3 c_meadow_a = texture(tex_meadow, tile_uv).rgb;
	vec3 c_meadow_b = texture(tex_meadow, tile_uv * 0.63 + vec2(0.37, 0.59)).rgb;
	vec3 c_meadow = mix(c_meadow_a, c_meadow_b, 0.28 + n_macro * 0.18);
	vec3 c_redrock = texture(tex_redrock, tile_uv).rgb;
	vec3 c_frost = texture(tex_frost, tile_uv).rgb;
	vec3 c_basalt = texture(tex_basalt, tile_uv).rgb;

	vec3 col;

	if (elev < 0.50) {
		// Tight 3-tier coastal bathymetry + animated seafoam surf
		vec3 mid_sea = mix(c_deep, c_shallow, 0.45);
		if (elev < 0.36) {
			col = c_deep;
			if (elev < 0.22) {
				col *= mix(0.84, 1.0, clamp(elev / 0.22, 0.0, 1.0));
			}
		} else if (elev < 0.385) {
			float t1 = (elev - 0.36) / 0.025;
			col = mix(c_deep, mid_sea, step(dither, t1));
		} else if (elev < 0.445) {
			col = mid_sea;
		} else if (elev < 0.462) {
			float t2 = (elev - 0.445) / 0.017;
			col = mix(mid_sea, c_shallow, step(dither, t2));
		} else {
			col = c_shallow;
		}

		float wave_pulse = sin(TIME * 1.8 + wpx.x * 0.016 + wpx.y * 0.013) * 0.003;
		float foam = elev + wave_pulse;
		if (foam > 0.491) {
			col = mix(col, vec3(0.88, 0.96, 0.96), 0.92);
		} else if (foam > 0.484) {
			col = mix(col, vec3(0.70, 0.90, 0.92), 0.52);
		}
	} else {
		// Land: pure biome interior + crisp Bayer border transition
		float w0 = biome_w.r;
		float w1 = biome_w.g;
		float w2 = biome_w.b;
		float w3 = biome_w.a;
		float wsum = max(0.001, w0 + w1 + w2 + w3);
		w0 /= wsum;
		w1 /= wsum;
		w2 /= wsum;
		w3 /= wsum;

		float p0 = w0 * w0 * w0;
		float p1 = w1 * w1 * w1;
		float p2 = w2 * w2 * w2;
		float p3 = w3 * w3 * w3;
		float psum = max(0.0001, p0 + p1 + p2 + p3);
		p0 /= psum;
		p1 /= psum;
		p2 /= psum;

		if (dither < p0) {
			col = c_meadow;
		} else if (dither < p0 + p1) {
			col = c_redrock;
		} else if (dither < p0 + p1 + p2) {
			col = c_frost;
		} else {
			col = c_basalt;
		}

		// Crisp dark shore edge + narrow warm beach rim
		if (elev < 0.505) {
			col = mix(col, vec3(0.24, 0.30, 0.32), 0.65);
		} else if (elev < 0.520) {
			vec3 sand_col = mix(vec3(0.84, 0.76, 0.57), vec3(0.76, 0.78, 0.76), w2 + w3);
			float bt = 1.0 - (elev - 0.505) / 0.015;
			col = mix(col, sand_col, step(dither * 0.75, bt) * 0.85);
		}

		// Sub-Pixel Smooth-Min Road + Building Courtyard SDF Splatting (real painted cobble/earth + biome tint + dark-earth AO verge!)
		vec4 rp = texture(road_plaza_sdf, UV);
		float r_sdf = rp.r + n_fine * 0.026 + n_mid * 0.014;
		float r_kind = rp.g; // 1.0 = town plaza/cobble, 0.55 = highway, 0.15 = dirt trail
		if (r_sdf > 0.425 && elev >= 0.506) {
			// Dual-scale cobble blend eliminates patchy bald dirt holes & minimizes stone cookie-cutting!
			vec3 r_a = texture(tex_road_cobble, wpx / 144.0).rgb;
			vec3 r_b = texture(tex_road_cobble, (wpx / 228.0) + vec2(0.41, 0.29)).rgb;
			vec3 c_road = mix(r_a, r_b, 0.42);
			// Biome-harmonized road palette: warm sunlit sandstone on meadow/canyon, weathered frost-slate on Frostveil Shallows!
			vec3 warm_road = mix(vec3(0.88, 0.80, 0.68), vec3(1.02, 0.99, 0.94), clamp(r_kind, 0.0, 1.0));
			vec3 frost_road = vec3(0.76, 0.84, 0.88);
			vec3 biome_road_tint = mix(warm_road, frost_road, clamp(w2 * 1.25, 0.0, 0.90));
			c_road *= biome_road_tint;

			// Grounded 3-layer road transition: dark-earth AO verge -> packed gravel curb -> tactile stone roadbed!
			float ao_verge = smoothstep(0.425, 0.485, r_sdf) * (1.0 - smoothstep(0.495, 0.530, r_sdf));
			float shoulder_t = smoothstep(0.455, 0.502, r_sdf);
			float core_t = smoothstep(0.498, 0.532, r_sdf);
			vec3 grounded_grass = col * (1.0 - ao_verge * 0.24);
			vec3 curb_stone = mix(grounded_grass, c_road * 0.84, shoulder_t * 0.86);
			vec3 final_road = mix(curb_stone, c_road, core_t);
			float edge_pick = max(core_t, step(dither * 0.55, shoulder_t) * shoulder_t);
			col = mix(grounded_grass, final_road, edge_pick);
		}

		// Crisp inland rivers
		if (river_m > 0.52) {
			if (river_m < 0.57) {
				col = mix(col, vec3(0.25, 0.34, 0.34), 0.66);
			} else {
				col = mix(c_shallow, vec3(0.46, 0.78, 0.84), 0.28);
			}
		}

		// Subtle NW cartographic hillshade relief & mountain contours
		float shade_delta = (hillshade - 0.5) * 0.42;
		col *= clamp(1.0 + shade_delta, 0.78, 1.18);
		if (elev > 0.70) {
			float step_line = fract(elev * 13.0);
			if (step_line < 0.07) {
				col *= 0.88;
			}
		}
	}

	COLOR = vec4(col, 1.0);
}
