shader_type canvas_item;
render_mode unshaded;

// Port Noctis Option B Modular 2.5D Smooth Macro-Normal + Height 3D Lighting Shader (OpenGL 3 / gl_compatibility).
// Zero giant world normal/height maps required:
//   - use_flat_ground = 1.0: TileMapLayer & flat Ground Decals use flat upward normal (0,0,1) at base_z_px.
//   - use_flat_ground = 0.0: Standalone Soft-Top Buildings & Elevation Set-Pieces sample their own tiny local
//     normal_tex & height_tex, offset by base_z_px.
// World coordinates come automatically from MODEL_MATRIX, so dragging any prefab/decal/tile anywhere in the
// Godot Editor updates 3D directional sun & dynamic 3D lanterns live with zero manual origin wiring.

uniform float use_flat_ground = 0.0;
uniform float base_z_px = 0.0;
uniform sampler2D normal_tex : filter_nearest;
uniform sampler2D height_tex : filter_nearest;
// Optional baked deterministic Surface Attribute Map (`*_attr.png`):
//   R = SurfaceClass ID (0.10 Stone .. 0.90 Foliage), G = Geometric Hang-Slot (0..1), B = Avoid/Warm-Window Immunity
uniform sampler2D surface_attr_tex : filter_nearest;
uniform float use_surface_attr = 0.0;
// Optional separated 3-channel dynamic shadow map (`*_shadow.png`, R=Contact AO, G=Day Cast, B=Dusk Cast):
// Keeps ground albedo 100% clean while letting live sun_dir, weather & night dynamically drive cast shadows!
uniform sampler2D shadow_map_tex : filter_nearest;
uniform float use_shadow_map = 0.0;

uniform vec3 sun_dir = vec3(-0.48, 0.36, 0.80);
uniform vec3 sun_color = vec3(0.44, 0.42, 0.37);
uniform vec3 sky_ambient = vec3(0.60, 0.63, 0.70);
uniform vec3 ground_ambient = vec3(0.38, 0.40, 0.50);
uniform vec3 base_tint = vec3(1.0, 1.0, 1.0);

// Light 0: Player handheld star-lantern (follows Yao in real time; xy = world pos px, z = height z_px)
uniform vec3 player_light_screen = vec3(640.0, 480.0, 24.0);
uniform float player_light_radius = 230.0;
uniform float player_light_strength = 0.0;
uniform vec3 player_light_color = vec3(1.52, 0.84, 0.16);

// Dynamic world street lanterns (up to 16 per 03 §4)
// Each vec4 packs: xy = globe screen/world pos (px), z = total height z_px, w = light radius (px)
uniform int lamp_count = 0;
uniform vec4 lamp_lights[16];
uniform float lamp_local_z[16];
uniform float lamp_strength = 0.0;
uniform vec3 lamp_color = vec3(1.52, 0.84, 0.16);

// Dynamic Physical Weather Uniforms — driven by WorldWeatherSystem via WorldLighting3DController
// Progressive Rain channels:
//   - weather_rain: surface moisture / wetting (0..1)
//   - weather_rain_puddle: standing puddle depth/growth (0..1; <0 falls back to weather_rain)
//   - weather_rain_precip: active falling rain intensity for ground splashes & ripples (0..1; <0 falls back to weather_rain)
uniform float weather_rain = 0.0;
uniform float weather_rain_puddle = -1.0;
uniform float weather_rain_precip = -1.0;
uniform float rain_wet_darken = 0.76; // 0.76 legacy stormy harbor; ~0.90 bright coastal drizzle clarity!
// Legacy alias for snow depth (falls back cleanly when deposit_amount == 0)
uniform float weather_snow = 0.0;
uniform float weather_snow_precip = 0.0;
// Seamless 512x512 RGBA Weather Mask Tiles:
//   - puddle_mask_tex: R=concave basin depth, G=edge SDF/24, B=north shoreline dist/64, A=porous wet-stone soak rim
//   - snow_drift_mask_tex: R=wind-sculpted drift height, G=2.5D pillow relief, B=micro frost dusting grain
uniform sampler2D puddle_mask_tex : filter_linear, repeat_enable;
uniform float use_puddle_mask_tex = 0.0;
uniform sampler2D snow_drift_mask_tex : filter_linear, repeat_enable;
uniform float use_snow_drift_tex = 0.0;
// Generic WeatherDepositProfile uniforms (drives Snow, Sand, Ash identically via Receiver x Deposit math!)
uniform float deposit_amount = 0.0;
uniform vec3 deposit_crest_col = vec3(0.95, 0.97, 1.00);
uniform vec3 deposit_mid_col = vec3(0.85, 0.89, 0.94);
uniform vec3 deposit_trough_col = vec3(0.71, 0.78, 0.88);
uniform vec3 deposit_bevel_col = vec3(0.64, 0.73, 0.85);
uniform float deposit_adhesion = 0.95;
uniform float deposit_wind_bias = 0.35;
uniform float deposit_thermal_melt = 1.0;
uniform float deposit_cool_desat = 0.52;
uniform float deposit_sparkle = 1.0;
uniform float deposit_edge_shadow = 1.0;
uniform vec2 rain_pattern_offset = vec2(0.0, 0.0);
uniform float rain_pattern_scale = 1.0;
uniform vec2 deposit_pattern_offset = vec2(0.0, 0.0);
uniform float deposit_pattern_scale = 1.0;
uniform float wind_strength = 0.45;
uniform float footprint_fade_sec = 14.0;

uniform float weather_time = 0.0;
uniform vec2 wind_vec = vec2(-0.26, 1.0);
// 1.0 on flat ground chunks & decals (enables world-space puddles & footprints), 0.0 on vertical props/buildings/trees
uniform float allow_puddles = 1.0;

// Universal Pixel Water Puddle Optics (ported from 07_universal_pixel_water_architecture.md):
// Real 1:1 DPI-invariant ReflectionSubViewport (Class 1 buildings/trees/lanterns/Yao) — active ONLY when puddles > 0!
uniform sampler2D reflection_tex : filter_nearest, repeat_disable;
uniform float use_reflection_tex = 0.0;
uniform vec4 ref_world_rect = vec4(0.0, -360.0, 1280.0, 1080.0);
uniform int reflector_count = 0;
// Each vec4 packs a YSortWorld building/tree/prop constant mirror plane: (cx, half_w, base_y, reach_y)
uniform vec4 reflector_planes[16];
uniform vec2 player_world_pos = vec2(640.0, 480.0);
uniform vec3 sky_reflect_tint = vec3(0.24, 0.46, 0.68);

// Dynamic oriented ground-track ring buffer (SSOT ILocomotionTrack: biped_boot / quadruped_paw / wheeled_rut / sled_drag)
// snow_footprints[i]       = (x_px, y_px, z_px, born_time)
// snow_footprint_dirs[i]   = (fwd_x, fwd_y, half_len_px, half_wid_px)
// snow_footprint_kinds[16] = 64 packed shape_ids (4 per vec4, keeps uniform budget < 256 on mobile GLES3)
uniform int footprint_count = 0;
uniform vec4 snow_footprints[64];
uniform vec4 snow_footprint_dirs[64];
uniform vec4 snow_footprint_kinds[16];

varying vec2 v_world_pos;
varying vec4 v_modulate;

float eval_25d_track_sdf(vec2 d_fp, vec4 fdir, float shape_id) {
	vec2 fwd = fdir.xy;
	float flen_chk = length(fwd);
	fwd = (flen_chk > 0.01) ? (fwd / flen_chk) : vec2(0.0, 1.0);
	vec2 rgt = vec2(-fwd.y, fwd.x);
	float hl = max(fdir.z, 2.2);
	float hw = max(fdir.w, 1.2);
	float along = dot(d_fp, fwd);
	float across = dot(d_fp, rgt);
	if (shape_id < 0.5) {
		float d_fore = length(vec2((along - hl * 0.34) / (hl * 0.62), across / (hw * 1.02)));
		float d_heel = length(vec2((along + hl * 0.58) / (hl * 0.38), across / (hw * 0.80)));
		float d_arch = max(abs(along + hl * 0.14) / (hl * 0.34), abs(across) / (hw * 0.64));
		return min(min(d_fore, d_heel), d_arch);
	} else if (shape_id < 1.5) {
		float d_pad = length(vec2((along + hl * 0.24) / (hl * 0.52), across / (hw * 0.68)));
		float d_t0 = length(vec2((along - hl * 0.52) / (hl * 0.30), across / (hw * 0.34)));
		float d_t1 = length(vec2((along - hl * 0.30) / (hl * 0.28), (abs(across) - hw * 0.54) / (hw * 0.32)));
		return min(d_pad, min(d_t0, d_t1));
	} else {
		vec2 q = abs(vec2(along, across)) - vec2(max(hl - 0.6, 0.5), max(hw - 0.5, 0.4));
		float box_d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
		return 1.0 + box_d / max(min(hl, hw), 1.0);
	}
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_modulate = COLOR;
}

// Projection constants locked to low top-down camera profile: cos(64.8 deg) = 0.426, sin = 0.903
vec3 to_world_3d(vec2 sp, float z_px) {
	float wy = (sp.y + 0.903 * z_px) / 0.426;
	float wz = z_px / 0.903;
	return vec3(sp.x, wy, wz);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.13 + vec2(17.3, 9.1)) * 0.35;
}

// Pure-float 4x4 Bayer threshold matrix in (0, 1) for crisp pixel-art edges (gl_compatibility safe)
float bayer4(vec2 px) {
	vec2 p = mod(floor(px), 4.0);
	float b0 = mod(p.x, 2.0) * 2.0 + mod(p.y, 2.0);
	float b1 = floor(p.x * 0.5) * 2.0 + floor(p.y * 0.5);
	float c0 = (b0 < 0.5) ? 0.0 : ((b0 < 1.5) ? 3.0 : ((b0 < 2.5) ? 2.0 : 1.0));
	float c1 = (b1 < 0.5) ? 0.0 : ((b1 < 1.5) ? 3.0 : ((b1 < 2.5) ? 2.0 : 1.0));
	return (c0 * 4.0 + c1 + 0.5) / 16.0;
}

// Coherent organic stone-basin puddle field (broader, smoother hollows — zero noisy speckling!)
float eval_puddle_basin(vec2 wp) {
	float p_macro = fbm2(wp * 0.0155 + vec2(4.2, 11.7));
	float p_med = vnoise(wp * 0.036 + vec2(21.4, 6.9));
	float p_edge = vnoise(wp * 0.075 + vec2(9.1, 33.2));
	return p_macro * 0.68 + p_med * 0.22 + p_edge * 0.10;
}

// 2.5D elliptical concentric double-ring pixel raindrop ripples (ported directly from world_universal_pixel_water.gdshader, sy = 0.50!)
float eval_universal_rain_ring(vec2 wpx, float t, float cell_sz, float period, vec2 seed_off) {
	vec2 cid = floor((wpx + seed_off) / cell_sz);
	float ph = hash21(cid + vec2(11.7, 3.3));
	float cyc = floor(t / period + ph);
	float act = step(0.32, hash21(cid + vec2(cyc * 1.73, 7.19)));
	float age = fract(t / period + ph);
	float alive = (1.0 - step(0.78, age)) * act;
	float u = clamp(age / 0.78, 0.0, 1.0);
	vec2 rc = vec2(hash21(cid + vec2(cyc * 3.1, 1.9)), hash21(cid + vec2(2.7, cyc * 4.3)));
	vec2 ctr = cid * cell_sz - seed_off + floor(vec2(10.0) + rc * (cell_sz - 20.0));
	vec2 d = wpx - ctr;
	float dist = length(vec2(d.x, d.y / 0.50));
	float fade_in = smoothstep(0.0, 0.18, u);
	float rad1 = 3.2 + u * 11.0;
	float ring1 = smoothstep(1.05, 0.25, abs(dist - rad1)) * fade_in * (1.0 - u * 0.85);
	float u2 = clamp((u - 0.28) / 0.72, 0.0, 1.0);
	float rad2 = 3.4 + u2 * 7.2;
	float ring2 = step(0.28, u) * smoothstep(0.28, 0.42, u) * smoothstep(0.95, 0.25, abs(dist - rad2)) * (1.0 - u2) * 0.62;
	return max(ring1, ring2) * alive;
}

vec2 eval_puddle_ripples(vec2 wpx, float t) {
	float r1 = eval_universal_rain_ring(wpx, t, 44.0, 0.88, vec2(0.0, 0.0));
	float r2 = eval_universal_rain_ring(wpx, t, 56.0, 1.12, vec2(21.0, 19.0));
	float r3 = eval_universal_rain_ring(wpx, t, 68.0, 1.34, vec2(37.0, 11.0));
	float r_crest = clamp(r1 + r2 + r3, 0.0, 1.0);
	// Subtle outer trough shadow right outside active ring crest
	float r_trough = clamp((r1 + r2) * 0.28, 0.0, 0.45);
	return vec2(r_crest, r_trough);
}

// Physically grounded 4-stage pixel raindrop impact splashes on ANY upward surface (N.z > 0.70: stone, pier, roof, grass)
// Returns vec2(bright_splash_crown, dark_wet_contact_ring) so splashes read crisply on BOTH bright & dark surfaces!
vec2 eval_ground_splash_layer(vec2 wpx, float t, float cell_sz, float period, vec2 seed_off) {
	vec2 cid = floor((wpx + seed_off) / cell_sz);
	float ph = hash21(cid + vec2(9.7, 21.3));
	float cyc = floor(t / period + ph);
	float active = step(0.34, hash21(cid + vec2(cyc * 2.17, 13.9)));
	float age = fract(t / period + ph);
	float alive = (1.0 - step(0.56, age)) * active;
	float u = clamp(age / 0.56, 0.0, 1.0);
	vec2 rc = vec2(
		hash21(cid + vec2(cyc * 3.7, 5.3)),
		hash21(cid + vec2(11.1, cyc * 4.1))
	);
	vec2 ctr = cid * cell_sz - seed_off + floor(vec2(5.0) + rc * (cell_sz - 10.0));
	vec2 d = wpx - ctr;
	float bright = 0.0;
	float wet_ring = 0.0;
	if (u < 0.24) {
		// Frame 1: crisp impact dot + 1px upward bounce + tiny dark wet contact base
		bright = (abs(d.x) < 0.5 && (abs(d.y) < 0.5 || abs(d.y + 1.0) < 0.5)) ? 1.0 : 0.0;
		wet_ring = (abs(d.x) <= 1.2 && abs(d.y) < 0.5 && abs(d.x) > 0.4) ? 0.65 : 0.0;
	} else if (u < 0.56) {
		// Frame 2: crisp 3x2 V-splash crown leaping upward + center splash glint
		float vspray = (abs(abs(d.x) - 1.0) < 0.5 && (abs(d.y + 1.0) < 0.5 || abs(d.y + 2.0) < 0.5)) ? 0.92 : 0.0;
		float side_ring = (abs(abs(d.x) - 2.0) < 0.5 && abs(d.y) < 0.5) ? 0.68 : 0.0;
		bright = max(vspray, side_ring);
		wet_ring = (abs(d.x) <= 1.2 && abs(d.y - 1.0) < 0.5) ? 0.55 : 0.0;
	} else {
		// Frame 3: settling 5x3 elliptical wet micro-ring on stone/roof/planks
		float dist = length(vec2(d.x, d.y / 0.52));
		float ring = (1.0 - step(0.68, abs(dist - 2.3))) * (1.0 - (u - 0.56) / 0.44);
		bright = ring * 0.56;
		wet_ring = (1.0 - step(0.72, abs(dist - 3.0))) * (1.0 - (u - 0.56) / 0.44) * 0.45;
	}
	float fade = 1.0 - u * 0.35;
	return vec2(bright * alive * fade, wet_ring * alive * fade);
}

vec2 eval_ground_rain_splashes(vec2 wpx, float t) {
	vec2 s1 = eval_ground_splash_layer(wpx, t, 29.0, 0.46, vec2(0.0, 0.0));
	vec2 s2 = eval_ground_splash_layer(wpx, t, 41.0, 0.62, vec2(17.0, 23.0));
	vec2 s3 = eval_ground_splash_layer(wpx, t, 53.0, 0.78, vec2(31.0, 9.0));
	return clamp(s1 + s2 + s3, vec2(0.0), vec2(1.0));
}

// Poetic snowflake touchdown & slow-melting feedback on bare stone, roofs & lantern-warmed ground!
// Returns vec2(white_flake_bloom, damp_melted_speck):
//   1x1 crisp white flake lands -> slowly blooms into translucent 2x2 melting slush -> leaves brief damp speck -> vanishes!
vec2 eval_snow_melt_layer(vec2 wpx, float t, float cell_sz, float period, vec2 seed_off) {
	vec2 cid = floor((wpx + seed_off) / cell_sz);
	float ph = hash21(cid + vec2(13.1, 7.7));
	float cyc = floor(t / period + ph);
	float active = step(0.38, hash21(cid + vec2(cyc * 1.91, 29.3)));
	float age = fract(t / period + ph);
	float alive = (1.0 - step(0.86, age)) * active;
	float u = clamp(age / 0.86, 0.0, 1.0);
	vec2 rc = vec2(
		hash21(cid + vec2(cyc * 4.1, 9.7)),
		hash21(cid + vec2(5.3, cyc * 3.3))
	);
	vec2 ctr = cid * cell_sz - seed_off + floor(vec2(5.0) + rc * (cell_sz - 10.0));
	vec2 d = wpx - ctr;
	float adx = abs(d.x);
	float ady = abs(d.y);
	float flake_w = 0.0;
	float damp_m = 0.0;
	if (u < 0.24) {
		// Stage 1: crisp 1x1 bright snowflake lands cleanly
		flake_w = (adx < 0.5 && ady < 0.5) ? 0.96 : 0.0;
	} else if (u < 0.64) {
		// Stage 2: slowly melts & blooms outward into tiny translucent cross/2x2 slush halo
		float su = (u - 0.24) / 0.40;
		float core = (adx < 0.5 && ady < 0.5) ? mix(0.88, 0.22, su) : 0.0;
		float halo = ((adx + ady) <= 1.2 && (adx + ady) > 0.4) ? (0.48 * sin(su * 3.14159)) : 0.0;
		flake_w = max(core, halo);
		damp_m = (adx <= 1.1 && ady <= 1.1) ? su * 0.35 : 0.0;
	} else {
		// Stage 3: brief subtle damp melt-dot slowly evaporating away
		float eu = (u - 0.64) / 0.36;
		damp_m = ((adx + ady) <= 1.2) ? (1.0 - eu) * 0.52 : 0.0;
	}
	return vec2(flake_w * alive, damp_m * alive);
}

vec2 eval_snow_melt_impacts(vec2 wpx, float t) {
	vec2 m1 = eval_snow_melt_layer(wpx, t, 31.0, 1.55, vec2(4.0, 11.0));
	vec2 m2 = eval_snow_melt_layer(wpx, t, 47.0, 2.05, vec2(23.0, 31.0));
	return clamp(m1 + m2, vec2(0.0), vec2(1.0));
}

// Continuous smooth organic snowdrift height field (sampled at wpx and +/-2px N/S for 3D snowbank thickness & cast contact shadow!)
float eval_snow_drift_noise(vec2 p) {
	float n_macro = fbm2(p * 0.015 + vec2(3.1, 7.4));
	float n_med = vnoise(p * 0.038 + vec2(14.7, 2.3));
	float n_scallop = vnoise(p * 0.088 + vec2(27.1, 11.9));
	return n_macro * 0.56 + n_med * 0.28 + n_scallop * 0.16;
}

float eval_point_light(vec3 P, vec3 N, vec3 l_screen, float radius) {
	vec3 L_pos = to_world_3d(l_screen.xy, l_screen.z);
	vec3 v = L_pos - P;
	float dist = length(v);
	float safe_radius = max(radius, 1.0);
	float att = smoothstep(safe_radius, 0.0, dist);
	att = att * att;
	float nd = clamp(dot(N, v / max(dist, 1.0)) * 0.72 + 0.28, 0.0, 1.0);
	return att * nd;
}

// 2.5D puddle mirror reflection for a warm lantern: smooth liquid amber pool with organic 2D water-caustic
// modulation & live ripple distortion (ZERO artificial horizontal zebra stripes!).
float eval_puddle_reflection(vec2 wpx, float z_px, vec3 l_screen, float radius, float local_h, float t, float ripple) {
	float lamp_base_z = max(l_screen.z - local_h, 0.0);
	float z_match = 1.0 - smoothstep(64.0, 118.0, abs(z_px - lamp_base_z));
	vec2 lamp_foot = vec2(l_screen.x, l_screen.y + 0.903 * local_h);
	vec2 d = wpx - lamp_foot;
	float rx = max(radius * 0.72, 68.0);
	float ry = max(radius * 0.56, 54.0);
	vec2 dn = vec2(d.x / rx, (d.y - 10.0) / ry);
	float radial = smoothstep(1.0, 0.0, length(dn));
	float core = smoothstep(0.62, 0.0, length(vec2(d.x / (rx * 0.48), (d.y - 10.0) / (ry * 0.65))));
	// Gentle organic 2D water caustic shimmer (no rigid horizontal scanline zebra stripes!)
	float caust = fbm2(vec2(wpx.x * 0.075, wpx.y * 0.115 - t * 0.65)) * 0.70
		+ vnoise(vec2(wpx.x * 0.16 + t * 0.45, wpx.y * 0.20 - t * 0.85)) * 0.30;
	float soft_shimmer = mix(0.62, 1.12, smoothstep(0.32, 0.76, caust + ripple * 0.35));
	return z_match * (radial * radial * 0.55 + core * 0.65) * soft_shimmer;
}

// Ground-projected 2.5D thermal melt around a warm lantern/brazier:
// Compact radius decoupled from large light_radius, height-attenuated (tall streetlamps gently soften
// snow instead of punching giant 200px bald holes; low ground braziers carve tighter cozy thaw rings),
// and world-noise perturbed so snowdrifts naturally creep in with organic feathered edges!
float eval_lamp_heat(vec2 wpx, float z_px, vec3 l_screen, float radius, float local_h) {
	float lamp_base_z = max(l_screen.z - local_h, 0.0);
	float z_match = 1.0 - smoothstep(64.0, 118.0, abs(z_px - lamp_base_z));
	vec2 lamp_foot = vec2(l_screen.x, l_screen.y + 0.903 * local_h);
	vec2 d = wpx - lamp_foot;
	float melt_rx = clamp(radius * 0.20, 26.0, 48.0);
	float melt_ry = melt_rx * 0.64;
	float edge_noise = (fbm2(wpx * 0.042 + vec2(5.3, 11.7)) - 0.5) * 0.44;
	float ellip = length(vec2(d.x / melt_rx, d.y / melt_ry)) + edge_noise;
	float h = smoothstep(1.0, 0.0, ellip);
	h = h * h;
	// Inverse-square height falloff: low ground braziers (~36..42px) melt locally; tall 74..103px posts stay gentle!
	float h_norm = max(local_h, 24.0) / 42.0;
	float height_att = clamp(1.0 / (0.45 + 0.55 * h_norm * h_norm), 0.20, 1.0);
	return z_match * h * height_att;
}

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	float alpha = tex_col.a * v_modulate.a;
	if (alpha <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 N = vec3(0.0, 0.0, 1.0);
		float z_px = base_z_px;
		if (use_flat_ground < 0.5) {
			vec3 n_raw = texture(normal_tex, UV).rgb * 2.0 - 1.0;
			N = normalize(n_raw + vec3(0.0, 0.0, 0.0001));
			z_px = base_z_px + texture(height_tex, UV).r * 255.0;
		}

		vec2 wpx = floor(v_world_pos);
		vec3 P = to_world_3d(v_world_pos, z_px);
		vec3 sdir = normalize(sun_dir + vec3(0.0, 0.0, 0.0001));
		vec3 V = normalize(vec3(0.0, 0.903, 0.426));
		float ndotl_sun = max(dot(N, sdir), 0.0);
		float hemi_t = clamp(N.z * 0.5 + 0.5, 0.0, 1.0);

		float rain_wet_amt = clamp(weather_rain, 0.0, 1.0);
		float rain_puddle_amt = (weather_rain_puddle >= 0.0) ? clamp(weather_rain_puddle, 0.0, 1.0) : rain_wet_amt;
		float rain_precip_amt = (weather_rain_precip >= 0.0) ? clamp(weather_rain_precip, 0.0, 1.0) : rain_wet_amt;
		float rain_amt = max(rain_wet_amt, max(rain_puddle_amt, rain_precip_amt));
		float dep_amt = max(clamp(deposit_amount, 0.0, 1.0), clamp(weather_snow, 0.0, 1.0));
		float snow_precip_amt = clamp(weather_snow_precip, 0.0, 1.0);
		bool has_rain = rain_amt > 0.001;
		bool has_deposit = (dep_amt > 0.001) || (snow_precip_amt > 0.001);

		vec3 base_albedo = tex_col.rgb * v_modulate.rgb;
		float base_luma = dot(base_albedo, vec3(0.299, 0.587, 0.114));

		// Object-Oriented Surface Receiver Decode (from baked `surface_attr_tex` when available, with legacy fallback!)
		float surf_puddle_cap = 0.0;
		float surf_top_catch = 0.60;
		float surf_vert_hang = 0.0;
		float surf_is_stair = 0.0;
		float surf_is_foliage = 0.0;
		float surf_is_bldg_wall = 0.0;
		float surf_is_bldg_glass_host = 0.0;
		float surf_hang_slot = 0.0;
		float surf_avoid = 0.0;

		if (use_surface_attr > 0.5) {
			vec3 attr = texture(surface_attr_tex, UV).rgb;
			float cls_id = floor(attr.r * 10.0 + 0.5);
			surf_hang_slot = attr.g;
			surf_avoid = attr.b;
			if (cls_id < 1.5) {
				// 1: GROUND_STONE
				surf_puddle_cap = 1.0;
				surf_top_catch = 0.58;
			} else if (cls_id < 2.5) {
				// 2: GROUND_GRASS
				surf_top_catch = 0.74;
			} else if (cls_id < 3.5) {
				// 3: GROUND_WOOD (pier planks)
				surf_top_catch = 0.32;
			} else if (cls_id < 4.5) {
				// 4: STAIR (N-S & E-W stone stairs — light tread dusting while preserving EVERY step riser & handrail!)
				surf_top_catch = 0.34;
				surf_vert_hang = 0.18;
				surf_is_stair = 1.0;
			} else if (cls_id < 5.5) {
				// 5: CLIFF_ROCK (L2 craggy brown rock cliff — STRICTLY vertical, high hang-slot affinity!)
				surf_top_catch = 0.0;
				surf_vert_hang = 1.0;
			} else if (cls_id < 6.5) {
				// 6: BRICK_WALL (L1 stone brick retaining wall, seawall & E-W stair brick support wall — STRICTLY vertical!)
				surf_top_catch = 0.0;
				surf_vert_hang = 0.86;
			} else if (cls_id < 7.5) {
				// 7: BUILDING_ROOF (Tavern roof, Sanctum dome, Well cap, Stall awning, Barrel lids)
				surf_top_catch = 0.68;
				surf_vert_hang = 0.72;
				surf_is_bldg_glass_host = 1.0;
			} else if (cls_id < 8.5) {
				// 8: BUILDING_WALL (Tavern/Sanctum walls, Well posts, Stall counter, Barrel staves)
				surf_top_catch = 0.0;
				surf_vert_hang = 0.92;
				surf_is_bldg_wall = 1.0;
				surf_is_bldg_glass_host = 1.0;
			} else {
				// 9: FOLIAGE (Pine tree canopy)
				surf_top_catch = 0.64;
				surf_vert_hang = 0.20;
				surf_is_foliage = 1.0;
			}
		} else {
			// Backward-compatible fallback for scenes without baked `*_attr.png`
			float grass_m = smoothstep(-0.025, 0.020, tex_col.g - tex_col.r);
			float wood_m = smoothstep(0.116, 0.146, tex_col.r - tex_col.g) * smoothstep(0.235, 0.275, tex_col.r - tex_col.b);
			float is_gnd_fb = max(allow_puddles, use_flat_ground) * step(0.95, N.z);
			surf_is_stair = allow_puddles * step(0.82, N.z) * (1.0 - step(0.94, N.z));
			surf_is_foliage = (1.0 - is_gnd_fb) * (1.0 - surf_is_stair)
				* smoothstep(0.025, 0.065, tex_col.g - tex_col.r)
				* smoothstep(0.030, 0.075, tex_col.g - tex_col.b)
				* (1.0 - smoothstep(0.36, 0.43, tex_col.b));
			surf_puddle_cap = is_gnd_fb * (1.0 - grass_m) * (1.0 - wood_m);
			surf_top_catch = mix(mix(0.82, 0.64, surf_is_foliage), mix(0.58, 0.72, grass_m) - 0.28 * wood_m, is_gnd_fb);
			surf_top_catch = mix(surf_top_catch, 0.44, surf_is_stair);
			surf_vert_hang = (N.z <= 0.62) ? 0.75 : 0.0;
			surf_avoid = smoothstep(0.22, 0.38, tex_col.r - tex_col.b) * smoothstep(0.62, 0.82, tex_col.r);
		}

		// Precompute artist-crafted organic rainwater puddles (v6_puddle_mask_tile.png + smooth thin-film filling — ZERO sudden blob pop!)
		float puddle_mask = 0.0;
		float puddle_depth = 0.0;
		float puddle_contact_px = 0.0;
		float puddle_rim = 0.0;
		float puddle_north_edge_dist = 0.0;
		float puddle_ripple = 0.0;
		float puddle_trough = 0.0;
		vec2 ground_rain_splash = vec2(0.0);
		float rain_wake_soft = 0.0;
		float rain_wake_crest = 0.0;
		float rain_boot_spray = 0.0;
		vec3 N_wet = N;
		if (has_rain && tex_col.a > 0.5) {
			// Lively 4-stage raindrop impact splashes on ANY upward surface (stone, roof, pier, grass, stalls!)
			float up_splash_gate = step(0.70, N.z);
			if (up_splash_gate > 0.5 && rain_precip_amt > 0.01) {
				ground_rain_splash = eval_ground_rain_splashes(wpx, weather_time) * rain_precip_amt;
			}

			float flat_ground_gate = allow_puddles * smoothstep(0.90, 0.97, N.z);
			if (rain_puddle_amt > 0.005 && flat_ground_gate * surf_puddle_cap > 0.05) {
				// Per-elevation-tier puddle offset (L0/L1/L2 have independent layouts — never straddling a cliff!)
				float elev_tier = floor(z_px / 64.0 + 0.5);
				vec2 tier_shift = vec2(elev_tier * 193.0, elev_tier * 137.0);
				// Organic noise-wiggled wall/seam margin: curls puddles naturally around cobblestones instead of
				// slicing them with a ruler-straight vertical/horizontal cut!
				float stone_crevice = smoothstep(0.62, 0.24, base_luma);
				float edge_wiggle = (fbm2(wpx * 0.022 + vec2(3.7, 11.3)) - 0.5) * 0.86
					+ (fbm2(wpx * 0.068 + vec2(17.1, 5.9)) - 0.5) * 0.32
					- stone_crevice * 0.18;
				float organic_avoid = clamp(surf_avoid + edge_wiggle * smoothstep(0.0, 0.30, surf_avoid), 0.0, 1.0);
				float hard_coping_cut = 1.0 - smoothstep(0.94, 0.995, surf_avoid);
				float overhang_att = smoothstep(0.86, 0.06, organic_avoid) * hard_coping_cut;
				float p_appear = smoothstep(0.0, 0.16, rain_puddle_amt);
				if (use_puddle_mask_tex > 0.5) {
					// Artist-crafted seamless 512x512 RGBA Puddle Basin Mask + per-storm dynamic offset/scale
					// + per-tier shift + smooth low-frequency domain warp (+-34px) + asymmetric drainage envelope!
					vec2 w_rain = wpx * rain_pattern_scale + rain_pattern_offset + tier_shift;
					vec2 p_warp = vec2(
						fbm2(w_rain * 0.0046 + vec2(1.3, 5.7)) - 0.5,
						fbm2(w_rain * 0.0046 + vec2(19.1, 3.3)) - 0.5
					) * 68.0;
					vec2 p_uv = fract((w_rain + p_warp) / 448.0);
					vec4 pm = texture(puddle_mask_tex, p_uv);
					float macro_drain = fbm2(w_rain * 0.0033 + vec2(7.3, 13.9));
					float macro_var = mix(0.46, 1.22, smoothstep(0.18, 0.82, macro_drain));
					// Prevent tiny puddle slivers from leaking into small coils/props sitting on wooden piers
					float wood_nbr_l = texture(surface_attr_tex, clamp(UV + vec2(-12.0 * TEXTURE_PIXEL_SIZE.x, 0.0), vec2(0.001), vec2(0.999))).r;
					float wood_nbr_r = texture(surface_attr_tex, clamp(UV + vec2(12.0 * TEXTURE_PIXEL_SIZE.x, 0.0), vec2(0.001), vec2(0.999))).r;
					float on_wood_deck = (use_surface_attr > 0.5)
						? max(step(0.25, wood_nbr_l) * (1.0 - step(0.35, wood_nbr_l)), step(0.25, wood_nbr_r) * (1.0 - step(0.35, wood_nbr_r)))
						: 0.0;
					float clean_cap = surf_puddle_cap * (1.0 - on_wood_deck);
					// Cobblestone & flagstone mortar-crevice modulation + organic wall-margin basin slope:
					// Subtracting 1.25x noise-wiggled slope pinches puddles organically BEFORE dist=14px (ZERO straight cut!)
					float wall_slope_drop = smoothstep(0.04, 0.86, organic_avoid) * 1.25;
					float eff_basin = clamp((pm.r * macro_var + stone_crevice * 0.16 * step(0.05, pm.r) - wall_slope_drop) * clean_cap * flat_ground_gate * hard_coping_cut, 0.0, 1.25);

					// Evenly-spread 0..100% continuous heightfield sweep (matching Snow/Sand smoothness in BOTH formation & receding!)
					// Soft thin water film creeps pixel-by-pixel from deepest mortar seam outward with ZERO abrupt jump or fast shrink!
					float fill_level = mix(1.02, 0.08, pow(rain_puddle_amt, 0.92));
					float raw_fill = smoothstep(fill_level - 0.14, fill_level + 0.46, eff_basin);
					puddle_mask = raw_fill * smoothstep(0.0, 0.10, rain_puddle_amt) * step(0.02, pm.r);
					puddle_depth = smoothstep(fill_level - 0.02, fill_level + 0.56, eff_basin) * puddle_mask;
					puddle_contact_px = pm.g * 24.0 * smoothstep(fill_level - 0.08, fill_level + 0.42, eff_basin);
					puddle_north_edge_dist = max(pm.b * 64.0 * smoothstep(0.10, 0.88, rain_puddle_amt), 2.0);
					// Continuous porous stone capillary soak rim BEFORE & AROUND the water edge (removed harsh staircase step!)
					float pre_soak = smoothstep(fill_level - 0.34, fill_level + 0.08, eff_basin) * (1.0 - puddle_mask);
					float outer_soak = pm.a * smoothstep(0.25, 0.90, rain_puddle_amt) * smoothstep(0.35, 0.65, macro_drain) * (1.0 - puddle_mask);
					float rim_raw = clamp(max(pre_soak, outer_soak) * clean_cap * flat_ground_gate * overhang_att * smoothstep(0.0, 0.12, rain_puddle_amt), 0.0, 1.0);
					puddle_rim = rim_raw * 0.72;
				} else {
					float p_noise = eval_puddle_basin(wpx);
					float p_field = p_noise * surf_puddle_cap * flat_ground_gate * overhang_att;
					float thresh = mix(0.78, 0.56, rain_puddle_amt);
					puddle_mask = smoothstep(thresh - 0.02, thresh + 0.08, p_field) * p_appear;
					puddle_depth = smoothstep(thresh, thresh + 0.16, p_field) * puddle_mask;
					puddle_contact_px = clamp((p_field - thresh) * 135.0, 0.0, 24.0) * puddle_mask;
					puddle_north_edge_dist = 18.0;
					float rim_raw = smoothstep(thresh - 0.068, thresh, p_field) * (1.0 - puddle_mask) * p_appear;
					puddle_rim = floor(rim_raw * 3.0 + 0.5) / 3.0;
				}

				if (puddle_mask > 0.02) {
					vec2 rip = eval_puddle_ripples(wpx, weather_time) * puddle_mask * rain_precip_amt * smoothstep(0.6, 4.2, puddle_contact_px);
					puddle_ripple = rip.x;
					puddle_trough = rip.y;
					float wav_x = sin(wpx.x * 0.14 + weather_time * (2.4 + 2.0 * wind_strength)) * (0.03 + 0.05 * wind_strength) + puddle_ripple * 0.16;
					float wav_y = cos(wpx.y * 0.18 - weather_time * (2.0 + 1.6 * wind_strength)) * (0.03 + 0.05 * wind_strength) - puddle_ripple * 0.12;
					N_wet = normalize(vec3(wav_x, wav_y, 1.0));
				}
			}

			// Strictly puddle-masked 2.5D 1px pixel-snapped double concentric wading wakes + boot water-spray!
			// ZERO rings on dry cobblestones; crisp organic 1px pixel ripples (never thick #FFFFFF crescents or smooth vector ovals!).
			if (puddle_mask > 0.5 && footprint_count > 0) {
				float foam_web = fbm2(wpx * 0.14 + vec2(weather_time * 0.45, -weather_time * 0.35));
				for (int j = 0; j < 64; j++) {
					if (j < footprint_count) {
						vec4 fp = snow_footprints[j];
						float age = weather_time - fp.w;
						if (age >= 0.0 && age < 1.10 && abs(z_px - fp.z) < 48.0) {
							vec2 rel = wpx - floor(fp.xy);
							// 1.68:1 low top-down foreshortening + integer-quantized organic wobble (zero smooth vector ovals!)
							vec2 erel = vec2(rel.x, rel.y * 1.68);
							float wobble = floor((foam_web - 0.46) * 2.8 + 0.5);
							float d_wake = length(erel) + wobble * 0.85;
							float fade = 1.0 - smoothstep(0.25, 1.10, age);

							// Crisp 1px-thin pixel-snapped double concentric expanding rings (r1 primary + r2 trailing at +0.22s)
							float r1 = floor(3.5 + age * 22.0 + 0.5);
							float r2 = floor(2.0 + max(0.0, age - 0.22) * 16.0 + 0.5);
							float ring1 = (1.0 - step(0.82, abs(d_wake - r1))) * fade;
							float ring2 = (age > 0.22) ? (1.0 - step(0.78, abs(d_wake - r2))) * fade * 0.65 : 0.0;

							// Organic pixel angular breakup as rings expand
							float ang = atan(erel.y, erel.x);
							float breakup = step(0.22, 0.52 + 0.36 * sin(ang * 5.0 + float(j) * 2.3) + (foam_web - 0.45) * 0.55);
							float ring_vis = max(ring1, ring2) * mix(1.0, breakup, smoothstep(0.28, 0.85, age));
							rain_wake_soft = max(rain_wake_soft, ring_vis * 0.72);
							rain_wake_crest = max(rain_wake_crest, ring_vis * step(0.54, foam_web));

							// Crisp 1x1 / 2x1 pixel water-spray droplets arcing outward right around the boot for 0.30s
							if (age < 0.30) {
								float su = age / 0.30;
								float arc_y = -floor(sin(su * 3.14159) * 3.0 + 0.5);
								float spr_r = floor(3.0 + su * 7.0 + 0.5);
								float d_l = (abs(rel.x + spr_r) < 0.6 && abs(rel.y - (arc_y - 1.0)) < 0.6) ? 1.0 : 0.0;
								float d_r = (abs(rel.x - spr_r) < 0.6 && abs(rel.y - (arc_y - 1.0)) < 0.6) ? 1.0 : 0.0;
								float d_f = (abs(rel.x - floor(spr_r * 0.55)) < 0.6 && abs(rel.y - (arc_y + 1.0)) < 0.6) ? 0.85 : 0.0;
								float d_b = (abs(rel.x + floor(spr_r * 0.55)) < 0.6 && abs(rel.y - (arc_y + 1.0)) < 0.6) ? 0.85 : 0.0;
								float droplets = max(max(d_l, d_r), max(d_f, d_b)) * (1.0 - su * 0.45);
								rain_boot_spray = max(rain_boot_spray, droplets);
							}
						}
					}
				}
				rain_wake_soft *= rain_amt * puddle_mask;
				rain_wake_crest *= rain_amt * puddle_mask;
				rain_boot_spray *= rain_amt * puddle_mask;
				puddle_ripple = clamp(puddle_ripple + rain_wake_soft * 0.35, 0.0, 1.0);
			}
		}

		// Point lights (optional player lantern + real painted building lanterns)
		float pt_player = eval_point_light(P, N, player_light_screen, player_light_radius) * player_light_strength;
		float puddle_refl_player = 0.0;
		float thermal_heat = 0.0;
		if (puddle_mask > 0.01 && player_light_strength > 0.001) {
			puddle_refl_player = eval_puddle_reflection(wpx, z_px, player_light_screen, player_light_radius, 24.0, weather_time, puddle_ripple) * clamp(player_light_strength * 1.35, 0.0, 1.25);
		}
		// NOTE: Stationary streetlamps gently warm & melt snow right beneath them, whereas the
		// walking player's handheld star-lantern must NOT melt a giant circle of ground snow!
		// Player interaction with snow happens strictly via crisp recessed `snow_footprints[]`.

		float pt_lamps_sum = 0.0;
		float puddle_refl_lamps_sum = 0.0;
		for (int i = 0; i < 16; i++) {
			if (i < lamp_count) {
				vec4 lamp = lamp_lights[i];
				if (lamp.w > 0.001) {
					float lh = (lamp_local_z[i] > 1.0) ? lamp_local_z[i] : 54.0;
					pt_lamps_sum += eval_point_light(P, N, lamp.xyz, lamp.w);
					if (puddle_mask > 0.01 && lamp_strength > 0.001) {
						puddle_refl_lamps_sum += eval_puddle_reflection(wpx, z_px, lamp.xyz, lamp.w, lh, weather_time, puddle_ripple);
					}
					if (has_deposit && deposit_thermal_melt > 0.01 && lamp_strength > 0.05) {
						thermal_heat += eval_lamp_heat(wpx, z_px, lamp.xyz, lamp.w, lh) * clamp(lamp_strength, 0.0, 1.0);
					}
				}
			}
		}
		float pt_lamps = pt_lamps_sum * lamp_strength;
		float puddle_refl_lamps = puddle_refl_lamps_sum * clamp(lamp_strength * 1.35, 0.0, 1.35);

		// Surface albedo modification from Rain & Generic Solid Deposit (Snow / Sand / Ash)
		vec3 surf_albedo = base_albedo;
		float wet_sheen_mask = 0.0;
		float deposit_cov = 0.0;
		float deposit_spark = 0.0;
		float melt_damp = 0.0;
		vec2 snow_melt_fx = vec2(0.0);

		if (has_rain) {
			// Upward-facing surfaces darken & saturate gradually with surface wetness (rain_wet_amt); vertical walls stay crisp!
			float up_wet = smoothstep(0.55, 0.88, N.z) * rain_wet_amt;
			vec3 sat_albedo = mix(vec3(base_luma), surf_albedo, 1.0 + 0.16 * up_wet);
			float darken = mix(1.0, clamp(rain_wet_darken, 0.68, 0.96), up_wet);
			surf_albedo = sat_albedo * darken;
			wet_sheen_mask = up_wet;

			// Crisp 3-step pixel-art damp wet-stone soak border right outside the puddle edge (C0-continuous porous stone soak!)
			if (puddle_rim > 0.01) {
				float rim_dk = mix(0.67, 0.84, clamp((rain_wet_darken - 0.76) / 0.16, 0.0, 1.0));
				surf_albedo *= mix(vec3(1.0), vec3(rim_dk, rim_dk + 0.01, rim_dk + 0.02), puddle_rim);
			}
			// Universal Pixel Water Puddle Optics (07_universal_pixel_water_architecture.md §5.4):
			// Smooth continuous blend from wet porous stone -> translucent thin film -> glassy shallow sky mirror!
			if (puddle_mask > 0.01) {
				float refr_x = floor(sin(wpx.y * 0.20 + weather_time * (1.8 + 1.4 * wind_strength)) * (0.45 + 0.45 * wind_strength) + (puddle_ripple + rain_wake_soft) * 1.4 + 0.5);
				float refr_y = 1.0;
				vec2 refr_uv = clamp(UV + vec2(refr_x, refr_y) * TEXTURE_PIXEL_SIZE, vec2(0.001), vec2(0.999));
				vec3 refr_stone = texture(TEXTURE, refr_uv).rgb * v_modulate.rgb;
				vec3 wet_ground = refr_stone * vec3(0.58, 0.61, 0.68);
				float day_luma = clamp(dot(sky_ambient + sun_color * 0.7, vec3(0.299, 0.587, 0.114)) / 0.92, 0.22, 1.42);
				vec3 puddle_sky = mix(sky_reflect_tint * 0.92, sky_ambient * 1.15, 0.42);
				float center_fresnel = smoothstep(0.0, 10.0, puddle_contact_px) * (0.28 + 0.16 * (1.0 - day_luma * 0.4));
				vec3 puddle_col = mix(wet_ground, puddle_sky, clamp(center_fresnel, 0.10, 0.48));
				surf_albedo = mix(surf_albedo, puddle_col, puddle_mask);
				if (puddle_trough > 0.05) {
					surf_albedo *= mix(1.0, 0.84, puddle_trough * puddle_mask);
				}
			}
		}

		// Generic Receiver x Deposit pipeline (drives Snow, Sand, Ash identically with ZERO weather-specific branches!)
		if (has_deposit && tex_col.a > 0.5) {
			// Vertical classes (`surf_top_catch <= 0.01`, e.g., CLIFF_ROCK, BRICK_WALL, BUILDING_WALL) NEVER receive
			// top-surface snow/sand blankets even on stylized sprites whose lighting N.z > 0.62 — they route straight to hang-slots!
			float up_catch = smoothstep(0.64, 0.85, N.z) * step(0.62, N.z) * step(0.01, surf_top_catch);
			float melt = clamp(thermal_heat * deposit_thermal_melt, 0.0, 1.0);

			if (up_catch > 0.001) {
				float is_ground = max(allow_puddles, use_flat_ground) * step(0.95, N.z);
				if (surf_is_foliage > 0.5) {
					up_catch *= smoothstep(0.84, 0.94, N.z);
				}

				// Preserve roof shingle grooves, dark pixel outlines & stair step-riser seams so geometry NEVER vanishes!
				float prop_crevice_lo = mix(0.36, 0.18, is_ground);
				float prop_crevice_hi = mix(0.58, 0.34, is_ground);
				float crevice_lo = mix(prop_crevice_lo, 0.58, surf_is_stair);
				float crevice_hi = mix(prop_crevice_hi, 0.78, surf_is_stair);
				float crevice_keep = smoothstep(crevice_lo, crevice_hi, base_luma) * (1.0 - surf_avoid * surf_is_stair * 0.88);

				// Combine per-storm dynamic isotropic harbor drift envelope (70%) with gently warped artist wind-sculpted heightmap (30%)
				// NOTE: `surf_avoid` on flat ground primarily excludes liquid puddles from cliff brinks; solid snow/sand
				// should flow naturally right up to grassy cliff/bank brows instead of leaving an artificial 11px bare moat!
				float surface_bias = (surf_top_catch - 0.58) * 0.48 - 0.03 * surf_avoid * is_ground - 0.24 * surf_avoid * surf_is_stair;
				vec2 w_dep = wpx * deposit_pattern_scale + deposit_pattern_offset;
				float iso_c = clamp((eval_snow_drift_noise(w_dep) - 0.24) / 0.52, 0.0, 1.0);
				float iso_n = clamp((eval_snow_drift_noise(w_dep + vec2(0.0, -2.0 * deposit_pattern_scale)) - 0.24) / 0.52, 0.0, 1.0);
				float iso_s = clamp((eval_snow_drift_noise(w_dep + vec2(0.0, 2.0 * deposit_pattern_scale)) - 0.24) / 0.52, 0.0, 1.0);
				float drift_h_c = iso_c;
				float drift_h_n = iso_n;
				float drift_h_s = iso_s;
				float pillow_tex = iso_c;
				float micro_tex = vnoise(w_dep * 0.15 + vec2(3.1, 7.7));
				if (use_snow_drift_tex > 0.5) {
					vec2 d_warp = vec2(
						fbm2(w_dep * 0.0052 + vec2(4.1, 13.7)) - 0.5,
						fbm2(w_dep * 0.0052 + vec2(17.3, 2.9)) - 0.5
					) * 56.0;
					vec4 dm_c = texture(snow_drift_mask_tex, fract((w_dep + d_warp) / 512.0));
					vec4 dm_n = texture(snow_drift_mask_tex, fract((w_dep + vec2(0.0, -2.0) + d_warp) / 512.0));
					vec4 dm_s = texture(snow_drift_mask_tex, fract((w_dep + vec2(0.0, 2.0) + d_warp) / 512.0));
					drift_h_c = mix(iso_c, dm_c.r, 0.30);
					drift_h_n = mix(iso_n, dm_n.r, 0.30);
					drift_h_s = mix(iso_s, dm_s.r, 0.30);
					pillow_tex = dm_c.g;
					micro_tex = dm_c.b;
				}

				float field_here = clamp(drift_h_c * 0.68 + micro_tex * 0.18 + crevice_keep * 0.14 + surface_bias, 0.02, 0.98);
				float field_north = clamp(drift_h_n * 0.68 + micro_tex * 0.18 + crevice_keep * 0.14 + surface_bias, 0.02, 0.98);
				float field_south = clamp(drift_h_s * 0.68 + micro_tex * 0.18 + crevice_keep * 0.14 + surface_bias, 0.02, 0.98);

				float eff_dep = clamp(dep_amt * up_catch, 0.0, 1.0);
				float prog_curve = pow(eff_dep, 0.78);
				float final_floor = mix(0.38, 0.22, is_ground);
				float edge_th = mix(0.96, final_floor, prog_curve) + melt * mix(0.46, 0.24, prog_curve);
				float active_gate = step(0.01, dep_amt) * step(0.18, crevice_keep);

				float raw_depth = clamp((field_here - edge_th) / 0.28, 0.0, 1.0) * active_gate;
				float raw_north = clamp((field_north - edge_th) / 0.28, 0.0, 1.0) * active_gate;
				float raw_south = clamp((field_south - edge_th) / 0.28, 0.0, 1.0) * active_gate;
				// Cap staircase tread deposit to light powdery/thin dusting so individual steps ALWAYS read cleanly!
				if (surf_is_stair > 0.5) {
					raw_depth = min(raw_depth, 0.66);
					raw_north = min(raw_north, 0.66);
					raw_south = min(raw_south, 0.66);
				}

				// Crisp 3-tier pixel opacity (0.30 powdery rime frost -> 0.64 thin snow -> 1.0 full sculpted bank!)
				float dep_alpha = (raw_depth > 0.70) ? 1.0 : ((raw_depth > 0.40) ? 0.64 : ((raw_depth > 0.14) ? 0.30 : 0.0));
				float dep_north_thick = step(0.68, raw_north);
				float dep_south_thick = step(0.68, raw_south);
				deposit_cov = dep_alpha;
				float sf_here = clamp(0.42 + raw_depth * 0.58, 0.0, 1.0);

				// Live snowflake landing & slow-melting feedback on bare / lightly-frosted upward surfaces & warm lantern areas!
				if (snow_precip_amt > 0.05 && dep_alpha < 0.72) {
					snow_melt_fx = eval_snow_melt_impacts(wpx, weather_time) * snow_precip_amt * up_catch;
					if (snow_melt_fx.y > 0.02) {
						surf_albedo *= mix(1.0, 0.78, snow_melt_fx.y);
					}
				}

				// Dynamic player footprints pressed into solid deposits (Snow & Sand both support self-refilling tracks!)
				float fp_pit = 0.0;
				float fp_inner_shadow = 0.0;
				float fp_push_rim = 0.0;
				float fp_fresh_max = 0.0;
				float fade_dur = max(footprint_fade_sec, 3.0);
				if ((is_ground > 0.5 || surf_is_stair > 0.5) && footprint_count > 0 && deposit_cov > 0.25) {
					for (int j = 0; j < 64; j++) {
						if (j < footprint_count) {
							vec4 fp = snow_footprints[j];
							float age = weather_time - fp.w;
							if (age >= -0.05 && age < fade_dur && abs(z_px - fp.z) < 48.0) {
								float fresh = 1.0 - smoothstep(fade_dur * 0.28, fade_dur, max(age, 0.0));
								vec2 dfp = wpx - floor(fp.xy);
								int v_idx = j / 4;
								int lane = j - v_idx * 4;
								vec4 ks = snow_footprint_kinds[v_idx];
								float shape_id = (lane == 0) ? ks.x : ((lane == 1) ? ks.y : ((lane == 2) ? ks.z : ks.w));
								float ed = eval_25d_track_sdf(dfp, snow_footprint_dirs[j], shape_id);
								if (ed <= 1.0 && fresh > 0.08) {
									fp_pit = 1.0;
									fp_fresh_max = max(fp_fresh_max, fresh);
									if (dfp.y <= -0.3) {
										fp_inner_shadow = max(fp_inner_shadow, fresh);
									}
								} else if (ed > 1.0 && ed <= 1.44 && dfp.y >= 0.2 && fresh > 0.28) {
									fp_push_rim = max(fp_push_rim, fresh);
								}
							}
						}
					}
				}

				if (dep_alpha < 0.05) {
					// 2.5D cast contact shadow ONLY for thick packed snowbanks (deposit_edge_shadow=1.0; ZERO dark rim on feathery Sand!)
					if (dep_north_thick > 0.5 && deposit_edge_shadow > 0.05) {
						vec3 shad_mul = mix(vec3(0.74, 0.70, 0.66), vec3(0.72, 0.76, 0.84), deposit_cool_desat);
						surf_albedo *= mix(vec3(1.0), shad_mul, deposit_edge_shadow);
					}
					// Damp dark thawed stone ONLY for thermally melting deposits (Snow melts wet; Sand stays dry!)
					if (melt > 0.22 && deposit_thermal_melt > 0.1) {
						melt_damp = clamp((melt - 0.22) * 1.25, 0.0, 1.0) * dep_amt;
						surf_albedo *= mix(1.0, 0.80, melt_damp);
					}
				} else {
					// Artist-guided wind-sculpted multi-tone pixel deposit texture (snow pillows OR feathery golden sand dunes!)
					float w_stretch = mix(0.028, 0.016, deposit_wind_bias * 0.75);
					float drift_wave = fbm2(vec2(wpx.x * w_stretch + wpx.y * (0.015 + 0.025 * deposit_wind_bias), wpx.y * (0.062 + 0.035 * deposit_wind_bias) + 4.3));
					float sculpt = pillow_tex * 0.52 + drift_wave * 0.34 + raw_depth * 0.14;

					vec3 dep_col = mix(deposit_trough_col, deposit_mid_col, step(0.44, sculpt));
					dep_col = mix(dep_col, deposit_crest_col, step(0.68, sculpt));

					// 2.5D bank thickness bevel ONLY for packed snow (deposit_edge_shadow > 0.1); loose Sand feathers cleanly with ZERO dark edge!
					if (dep_alpha > 0.85 && deposit_edge_shadow > 0.05) {
						if (dep_south_thick < 0.5) {
							dep_col = mix(dep_col, deposit_bevel_col, deposit_edge_shadow);
						} else if (dep_north_thick < 0.5) {
							dep_col = mix(dep_col, deposit_crest_col, deposit_edge_shadow);
						}
					}

					// Recessed player boot tracks pressed into thick snow/sand banks
					if (dep_alpha > 0.55 && fp_pit > 0.5) {
						vec3 pressed_bed = mix(deposit_bevel_col * 0.90, base_albedo * 0.68, fp_fresh_max * 0.65);
						vec3 recessed = mix(pressed_bed, deposit_bevel_col * 0.65, fp_inner_shadow * 0.85);
						dep_col = mix(dep_col, recessed, clamp(fp_fresh_max * 1.15, 0.0, 1.0));
					} else if (dep_alpha > 0.55 && fp_push_rim > 0.1) {
						dep_col = mix(dep_col, deposit_crest_col, fp_push_rim * 0.75);
					}

					// Subtle twinkling 1x1px crystal/quartz glints scaled by deposit_sparkle
					if (deposit_sparkle > 0.05 && dep_alpha > 0.55 && fp_pit < 0.5) {
						float sp_hash = hash21(wpx + vec2(3.7, 17.1));
						if (sp_hash > 0.990) {
							float tw = 0.5 + 0.5 * sin(weather_time * 2.1 + sp_hash * 628.0);
							deposit_spark = step(0.72, tw) * dep_amt * deposit_sparkle;
						}
					}

					// Smoothly blend translucent rime frost (0.30) -> thin blanket (0.64) -> full opaque bank (1.0)!
					surf_albedo = mix(surf_albedo, dep_col, dep_alpha);
				}
			} else if (use_flat_ground < 0.5 && surf_vert_hang > 0.01) {
				// Generic Receiver x Deposit Vertical Surface Clinging ("可被挂表面 x 可挂物"):
				// Driven 100% deterministically by baked geometric `hang_slot` (cliff lips, craggy rock shelves,
				// brick courses, building eaves/beams/sills) x surface affinity x deposit adhesion x windward bias!
				float wall_stage = smoothstep(0.22, 0.92, dep_amt);
				vec2 w_hang = wpx * deposit_pattern_scale + deposit_pattern_offset;
				float drift_here = clamp((eval_snow_drift_noise(w_hang) - 0.24) / 0.52, 0.0, 1.0);
				float drift_gate = smoothstep(0.18, 0.62, drift_here);
				if (wall_stage > 0.01 && surf_avoid < 0.45 && melt < 0.45) {
					float hang_val = surf_hang_slot;
					if (use_surface_attr < 0.5) {
						// Fallback geometric lip detection if `*_attr.png` is not bound
						vec2 uv_lip = clamp(UV + vec2(0.0, -3.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999));
						float nz_lip = normalize(texture(normal_tex, uv_lip).rgb * 2.0 - 1.0 + vec3(0.0, 0.0, 0.0001)).z;
						hang_val = step(0.72, nz_lip) * 0.85;
					}
					float wind_dir_x = (wind_vec.x >= 0.0) ? 1.0 : -1.0;
					float windward = clamp(0.90 + 0.28 * wind_strength * deposit_wind_bias * (0.5 - N.x * wind_dir_x), 0.75, 1.24);
					// Architectural ledges on buildings (eaves, window sills, beams, stone plinths) catch reliably
					// even in mild drift troughs; organic horizontal pillow-wave breaks up ruler-flat straight lines
					// into plump sculpted 2.5D snow mounds with convex top highlights & cast contact shadows!
					float min_drift_keep = mix(0.32, 0.56, surf_is_bldg_wall);
					float mound_wave = fbm2(vec2(wpx.x * 0.13, wpx.y * 0.04) + deposit_pattern_offset * 0.17);
					float micro_scal = vnoise(vec2(wpx.x * 0.32, wpx.y * 0.10) + vec2(7.3, 19.1));
					float ledge_sculpt = mix(0.64, 1.22, mound_wave * 0.68 + micro_scal * 0.32);
					float hang_scale = surf_vert_hang * deposit_adhesion * windward * (1.0 - surf_avoid) * mix(min_drift_keep, 1.0, drift_gate) * ledge_sculpt;
					float hang_potential = hang_val * hang_scale;
					float hang_thresh = mix(0.86, 0.44, wall_stage);
					float wall_cov = step(hang_thresh, hang_potential) * (1.0 - step(0.40, melt));

					if (wall_cov > 0.5) {
						deposit_cov = 1.0;
						// Check 1px north & 1px south hang_slot for true 3-tone 2.5D convex pillow volume:
						// sunlit top crest bulge -> sculpted mid body -> crisp shaded underside bevel!
						float north_hang = (use_surface_attr > 0.5)
							? texture(surface_attr_tex, clamp(UV + vec2(0.0, -1.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).g * hang_scale
							: 0.0;
						float south_hang = (use_surface_attr > 0.5)
							? texture(surface_attr_tex, clamp(UV + vec2(0.0, 1.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).g * hang_scale
							: 0.0;
						float is_top_crest = 1.0 - step(hang_thresh, north_hang);
						float is_bottom_lip = 1.0 - step(hang_thresh, south_hang);
						vec3 wall_mid = mix(deposit_trough_col, deposit_mid_col, smoothstep(0.46, 0.84, hang_val * 0.72 + mound_wave * 0.28));
						vec3 wall_col = mix(wall_mid, deposit_crest_col, is_top_crest * (0.62 + 0.30 * mound_wave));
						wall_col = mix(wall_col, deposit_bevel_col, is_bottom_lip * (1.0 - is_top_crest * 0.45) * 0.88 * deposit_edge_shadow);
						surf_albedo = wall_col;
					} else if (use_surface_attr > 0.5 && deposit_edge_shadow > 0.05 && melt < 0.40) {
						// Crisp 1..2px cast contact shadow directly underneath overhanging snow onto beams/sills/walls!
						vec3 attr_n1 = texture(surface_attr_tex, clamp(UV + vec2(0.0, -1.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).rgb;
						vec3 attr_n2 = texture(surface_attr_tex, clamp(UV + vec2(0.0, -2.0 * TEXTURE_PIXEL_SIZE.y), vec2(0.001), vec2(0.999))).rgb;
						float n1_cov = step(hang_thresh, attr_n1.g * hang_scale) * (1.0 - step(0.45, attr_n1.b));
						float n2_cov = step(hang_thresh, attr_n2.g * hang_scale) * (1.0 - step(0.45, attr_n2.b));
						float overhang_sh = max(n1_cov * 0.92, n2_cov * 0.44) * deposit_edge_shadow;
						if (overhang_sh > 0.05) {
							vec3 sh_tint = mix(vec3(0.72, 0.68, 0.64), vec3(0.66, 0.72, 0.82), deposit_cool_desat);
							surf_albedo *= mix(vec3(1.0), sh_tint, overhang_sh);
						}
					}
				}
				// Universal wall-foot ground-contact drift coupling for standing Soft-Top buildings & props:
				// Banks an organic 3..8px snow/sand drift collar along the bottom collision base wherever the
				// world drift field covers the ground right in front of the wall (fuses base cleanly into ground!).
				float foot_z = max(z_px - base_z_px, 0.0);
				float base_stage = smoothstep(0.34, 0.94, dep_amt) * (1.0 - smoothstep(0.35, 0.78, melt));
				if (allow_puddles < 0.5 && deposit_cov < 0.5 && base_stage > 0.01 && foot_z <= 11.0 && surf_avoid < 0.45) {
					float b_wave = vnoise(vec2(wpx.x * 0.075, wpx.y * 0.04) + deposit_pattern_offset * 0.1);
					float bank_h = base_stage * smoothstep(0.24, 0.66, drift_here) * mix(3.0, 8.5, b_wave) * clamp(deposit_adhesion, 0.45, 1.0);
					if (foot_z <= bank_h && bank_h > 1.2) {
						deposit_cov = 0.92;
						float near_lip = smoothstep(bank_h - 2.2, bank_h, foot_z);
						vec3 bank_col = mix(deposit_mid_col, deposit_crest_col, near_lip * 0.82);
						if (foot_z < 1.5 && deposit_edge_shadow > 0.05) {
							bank_col = mix(bank_col, deposit_bevel_col, deposit_edge_shadow * 0.42);
						}
						surf_albedo = mix(surf_albedo, bank_col, 0.92);
					}
				}
			}
		}

		// Standard 3D lighting equation (identical to Clear baseline when rain=0 & deposit=0)
		vec3 eff_sky_l = sky_ambient;
		vec3 eff_gnd_l = ground_ambient;
		vec3 eff_tint_l = base_tint;
		if (deposit_cov > 0.05 && deposit_cool_desat > 0.01) {
			float cd = deposit_cool_desat * deposit_cov;
			float sky_m = dot(eff_sky_l, vec3(0.299, 0.587, 0.114));
			float gnd_m = dot(eff_gnd_l, vec3(0.299, 0.587, 0.114));
			float tint_m = dot(eff_tint_l, vec3(0.299, 0.587, 0.114));
			eff_sky_l = mix(eff_sky_l, vec3(sky_m * 0.94, sky_m * 0.98, sky_m * 1.08), cd);
			eff_gnd_l = mix(eff_gnd_l, vec3(gnd_m * 0.92, gnd_m * 0.97, gnd_m * 1.08), cd);
			eff_tint_l = mix(eff_tint_l, vec3(tint_m * 0.96, tint_m * 0.99, tint_m * 1.05), cd);
		}
		// Algorithmic Layer 2: Biome Ground-Bounce & Base Seam Coupling on vertical props (0..14px above foot)
		// Keeps Soft-Top props 100% clean-base & cross-biome reusable while fusing their base into ANY ground tone!
		if (use_flat_ground < 0.5 && allow_puddles < 0.5) {
			float foot_z = max(z_px - base_z_px, 0.0);
			float bounce_band = smoothstep(14.0, 0.0, foot_z) * (1.0 - smoothstep(0.55, 0.90, N.z));
			float crease_ao = smoothstep(4.0, 0.0, foot_z) * 0.14;
			vec3 bounce_col = eff_gnd_l * 1.18;
			surf_albedo = mix(surf_albedo, surf_albedo * (0.86 + 0.28 * bounce_col), bounce_band * 0.45);
			surf_albedo *= (1.0 - crease_ao);
		}

		// Separated 3-Channel Dynamic Ground Shadow Map (Option I: 1 texture tap, zero burned-in albedo stains!)
		// R = Omnidirectional Move_L0 & wall-foot Contact AO (always active)
		// G = Exact 3D Daytime Cast Shadow, B = Exact 3D Low-Angle Dusk Cast Shadow (fades cleanly in rain/night!)
		float eff_ndotl_sun = ndotl_sun;
		float sh_amb_mul = 1.0;
		if (use_shadow_map > 0.5) {
			vec3 sh_rgb = texture(shadow_map_tex, UV).rgb;
			// Strictly lock ground-projected shadows to horizontal walkable pixels (N.z > 0.72) -> ZERO smear on 96px vertical wall bricks!
			float flat_n_mask = smoothstep(0.68, 0.90, N.z);
			float sh_ao = sh_rgb.r * flat_n_mask;
			float low_sun_t = clamp((0.80 - sun_dir.z) / 0.16, 0.0, 1.0);
			float sh_cast = mix(sh_rgb.g, sh_rgb.b, low_sun_t) * flat_n_mask;
			float sun_luma = dot(sun_color, vec3(0.299, 0.587, 0.114));
			float sun_vis = clamp((sun_luma - 0.21) / 0.14, 0.0, 1.0) * (1.0 - clamp(weather_rain * 0.72 + deposit_amount * 0.35, 0.0, 0.88));
			// Active warm streetlamps & player lantern naturally melt dark dusk sun-shadows inside their light pools!
			float lamp_melt = 1.0 - clamp((pt_lamps + pt_player) * 0.78, 0.0, 0.82);
			float dir_shadow = sh_cast * sun_vis * lamp_melt;
			eff_ndotl_sun = ndotl_sun * (1.0 - dir_shadow * 0.92);
			// Cool sky-ambient tint survives inside cast shadows while contact AO anchors prop feet!
			sh_amb_mul = clamp(1.0 - sh_ao * 0.34 - dir_shadow * 0.18, 0.46, 1.0);
		}

		vec3 norm_light = mix(eff_gnd_l, eff_sky_l, hemi_t) * sh_amb_mul + sun_color * eff_ndotl_sun;
		vec3 base_light = mix(eff_tint_l * sh_amb_mul, norm_light * 1.15, 0.62);
		vec3 pt_l = player_light_color * pt_player + lamp_color * pt_lamps;
		vec3 warm_add = vec3(0.18, 0.075, 0.006) * (pt_player + pt_lamps) * mix(1.0, mix(0.65, 0.24, deposit_cool_desat), deposit_cov);
		vec3 out_rgb = surf_albedo * (base_light + pt_l * mix(1.0, mix(0.72, 0.42, deposit_cool_desat), deposit_cov)) + warm_add;

		// Unified Noon-Cool / Night-Warm Window & Lantern Glass (`(BUILDING_WALL | BUILDING_ROOF) && attr.b > 0.5`)
		// Strictly gated to building/prop surfaces so stair dark stone crevices (CLS_STAIR) NEVER emit light.
		if (use_surface_attr > 0.5 && surf_is_bldg_glass_host > 0.5 && surf_avoid > 0.5) {
			float night_em = clamp((lamp_strength - 0.14) / 0.34, 0.0, 1.0);
			float gl_luma = dot(surf_albedo, vec3(0.299, 0.587, 0.114));
			vec3 cool_glass = vec3(gl_luma * 0.62, gl_luma * 0.72, gl_luma * 0.86) * base_light;
			vec3 warm_glass = max(out_rgb, surf_albedo * vec3(1.24, 1.10, 0.88) + vec3(0.22, 0.12, 0.02));
			out_rgb = mix(cool_glass, warm_glass, night_em);
		}

		// Rain wet sheen + cool sky mirror sheen + high-contrast 1px golden lantern reflections + grounded splashes & ripples
		if (has_rain) {
			vec3 H_sun = normalize(sdir + V);
			float sun_wet_spec = pow(max(dot(N_wet, H_sun), 0.0), 14.0) * ndotl_sun;
			vec3 wet_glint = (sun_color * 0.55 + sky_ambient * 0.22) * sun_wet_spec * wet_sheen_mask * 0.22;
			out_rgb += wet_glint;

			if (puddle_mask > 0.01) {
				float day_luma_p = clamp(dot(sky_ambient + sun_color * 0.7, vec3(0.299, 0.587, 0.114)) / 0.92, 0.22, 1.42);
				// 1) 100% MATHEMATICALLY TRUE UPSIDE-DOWN PLANAR REFLECTION (Constant Horizontal Mirror Plane per Object!)
				//    d(mirror_y) / d(wpx.y) === -1.38 ALWAYS (zero warped/clamped right-side-up double ghosting!)
				if (use_reflection_tex > 0.5) {
					vec2 ref_world_to_uv = 1.0 / max(ref_world_rect.zw, vec2(1.0));
					float rip_x = floor((sin(wpx.y * 0.24 + weather_time * (2.6 + 2.2 * wind_strength)) * (0.6 + 1.4 * wind_strength) + (puddle_ripple + rain_wake_soft) * 2.4) + 0.5);
					float rip_y = floor((puddle_ripple + rain_wake_soft) * 1.4 + 0.5);
					float f_angle = smoothstep(0.0, 4.5, puddle_contact_px) * smoothstep(0.05, 0.48, puddle_depth) * 0.96;
					vec3 refl_tint_tod = mix(vec3(0.76, 0.86, 0.96), vec3(1.00, 0.90, 0.80), clamp((sun_color.r - sun_color.b) * 2.0, 0.0, 0.65));

					// 1a) Find front-most constant building/tree/well/stall reflector plane directly north of wpx!
					float best_base_y = -1.0e6;
					float best_reach_y = 0.0;
					for (int ri = 0; ri < 16; ri++) {
						if (ri < reflector_count) {
							vec4 rp = reflector_planes[ri];
							if (abs(wpx.x - rp.x) <= rp.y && wpx.y >= rp.z && wpx.y < rp.z + rp.w) {
								if (rp.z > best_base_y) {
									best_base_y = rp.z;
									best_reach_y = rp.w;
								}
							}
						}
					}
					if (best_base_y > -1.0e5) {
						float dy_w = wpx.y - best_base_y;
						float ref_u = clamp(dy_w / max(best_reach_y, 1.0), 0.0, 1.0);
						float mirror_y = best_base_y - dy_w * 1.38;
						vec2 ref_uv = (vec2(wpx.x + rip_x, mirror_y + rip_y) - ref_world_rect.xy) * ref_world_to_uv;
						if (ref_uv.x > 0.002 && ref_uv.x < 0.998 && ref_uv.y > 0.004 && ref_uv.y < 0.996) {
							vec4 ref_c = texture(reflection_tex, ref_uv);
							float em_step1 = 6.0 * ref_world_to_uv.y;
							float em_step2 = 13.0 * ref_world_to_uv.y;
							vec4 ref_u1 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y - em_step1, 0.002, 0.998)));
							vec4 ref_d1 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y + em_step1, 0.002, 0.998)));
							vec4 ref_u2 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y - em_step2, 0.002, 0.998)));
							vec4 ref_d2 = texture(reflection_tex, vec2(ref_uv.x, clamp(ref_uv.y + em_step2, 0.002, 0.998)));
							float em_c = smoothstep(0.48, 0.88, ref_c.r - ref_c.b * 0.45) * smoothstep(0.42, 0.82, dot(ref_c.rgb, vec3(0.299, 0.587, 0.114))) * ref_c.a;
							float em_u1 = smoothstep(0.48, 0.88, ref_u1.r - ref_u1.b * 0.45) * smoothstep(0.44, 0.84, dot(ref_u1.rgb, vec3(0.299, 0.587, 0.114))) * ref_u1.a;
							float em_d1 = smoothstep(0.48, 0.88, ref_d1.r - ref_d1.b * 0.45) * smoothstep(0.44, 0.84, dot(ref_d1.rgb, vec3(0.299, 0.587, 0.114))) * ref_d1.a;
							float em_u2 = smoothstep(0.48, 0.88, ref_u2.r - ref_u2.b * 0.45) * smoothstep(0.48, 0.88, dot(ref_u2.rgb, vec3(0.299, 0.587, 0.114))) * ref_u2.a;
							float em_d2 = smoothstep(0.48, 0.88, ref_d2.r - ref_d2.b * 0.45) * smoothstep(0.48, 0.88, dot(ref_d2.rgb, vec3(0.299, 0.587, 0.114))) * ref_d2.a;
							float streak_em = clamp(em_c + (em_u1 + em_d1) * 0.58 + (em_u2 + em_d2) * 0.36, 0.0, 1.25);

							if (ref_c.a > 0.08 || streak_em > 0.05) {
								float dist_fade = pow(1.0 - ref_u, 0.78) * mix(1.0, 0.72, clamp(wind_strength * 0.55, 0.0, 1.0));
								vec3 arch_col = ref_c.rgb * refl_tint_tod;
								out_rgb = mix(out_rgb, arch_col * 0.98, clamp(0.62 * dist_fade * f_angle * ref_c.a, 0.0, 0.68) * puddle_mask);
								out_rgb += vec3(1.00, 0.80, 0.36) * streak_em * dist_fade * 0.72 * puddle_mask;
							}
						}
					}

					// 1b) True boot-to-boot upside-down reflection for Yao (constant plane at boot bottom = player_world_pos.y - 3.0;
					//     strictly opaque sprite alpha > 0.65 skips ShadowSprite so boots kiss cleanly & hair points straight DOWN!)
					float yao_plane_y = player_world_pos.y - 3.0;
					if (abs(wpx.x - player_world_pos.x) < 24.0 && wpx.y >= yao_plane_y && wpx.y < yao_plane_y + 48.0) {
						float p_dy = wpx.y - yao_plane_y;
						float p_mirror_y = yao_plane_y - p_dy * 1.38;
						vec2 p_uv = (vec2(wpx.x + rip_x * 0.6, p_mirror_y + rip_y * 0.4) - ref_world_rect.xy) * ref_world_to_uv;
						if (p_uv.x > 0.002 && p_uv.x < 0.998 && p_uv.y > 0.004 && p_uv.y < 0.996) {
							vec4 p_ref = texture(reflection_tex, p_uv);
							if (p_ref.a > 0.65) {
								float p_fade = pow(1.0 - p_dy / 48.0, 0.65) * smoothstep(24.0, 16.0, abs(wpx.x - player_world_pos.x));
								out_rgb = mix(out_rgb, p_ref.rgb * refl_tint_tod * 0.96, clamp(0.64 * p_fade * f_angle, 0.0, 0.66) * puddle_mask);
							}
						}
					}
				}

				// 2) Subtle wind micro-ripples across glassy puddle surface (matches world_universal_pixel_water.gdshader!)
				if (wind_strength > 0.05) {
					float w_chop = vnoise(wpx * vec2(0.055, 0.12) - vec2(weather_time * (1.2 + 2.4 * wind_strength), 0.0))
						- vnoise(wpx * vec2(0.085, 0.17) + vec2(weather_time * (0.9 + 1.8 * wind_strength), 3.7));
					float p_rip = smoothstep(0.14, 0.32, w_chop * wind_strength) * smoothstep(1.0, 6.0, puddle_contact_px);
					out_rgb = mix(out_rgb, sky_reflect_tint * 1.22, p_rip * 0.22 * puddle_mask);
				}

				// 3) Subtle point-light warm sheen + soft sun glint (restrained, zero zebra stripes!)
				float sun_puddle = pow(max(dot(N_wet, H_sun), 0.0), 22.0) * max(sdir.z, 0.0);
				vec3 sun_refl = (sun_color * 0.72 + sky_ambient * 0.28) * sun_puddle * 0.20;
				float refl_energy = clamp(puddle_refl_lamps + puddle_refl_player, 0.0, 1.20);
				vec3 gold_refl = vec3(1.0, 0.72, 0.28) * refl_energy * 0.34;
				out_rgb += (sun_refl + gold_refl) * puddle_mask;

				// 4) Crisp 3-layer 2.5D elliptical concentric pixel raindrop ripples (exact world_universal_pixel_water look!)
				if (puddle_ripple > 0.01) {
					vec3 ring_col = mix(
						mix(vec3(0.86, 0.95, 1.00), sky_reflect_tint * 1.60 + vec3(0.22), 0.35) * clamp(day_luma_p + 0.30, 0.70, 1.18),
						vec3(1.0, 0.84, 0.48),
						clamp(refl_energy * 0.85, 0.0, 0.65)
					);
					out_rgb = mix(out_rgb, ring_col, clamp(puddle_ripple * 0.78, 0.0, 0.84));
				}

				// 5) Crisp 1px thin specular meniscus highlight ALL AROUND the inner rain puddle edge (fades in smoothly with puddle_mask!)
				if (puddle_contact_px > 0.35 && puddle_contact_px < 2.25) {
					float rim_spec = (1.0 - abs(puddle_contact_px - 1.25) / 1.05) * clamp(0.28 + 0.20 * day_luma_p, 0.18, 0.44) * puddle_mask;
					vec3 rim_hi = mix(sky_reflect_tint * 1.38, vec3(0.88, 0.95, 1.00), 0.45);
					out_rgb = mix(out_rgb, rim_hi, clamp(rim_spec, 0.0, 0.40));
				}
			}

			// Live grounded 4-stage raindrop impact splashes (on ALL upward stone/roof/pier surfaces!) + puddle wading wakes!
			float refl_hint = clamp(puddle_refl_lamps + puddle_refl_player, 0.0, 1.0);
			vec3 wake_col = mix(
				clamp(sky_ambient * 0.86 + vec3(0.30, 0.40, 0.52), vec3(0.0), vec3(0.86)),
				vec3(0.98, 0.80, 0.44),
				refl_hint * 0.72
			);
			vec3 wake_hi = mix(vec3(0.78, 0.88, 0.94), vec3(1.00, 0.88, 0.58), refl_hint * 0.60);
			if (rain_wake_soft > 0.01) {
				out_rgb = mix(out_rgb, wake_col, clamp(rain_wake_soft * 0.62, 0.0, 0.62));
			}
			if (rain_wake_crest > 0.01) {
				out_rgb = mix(out_rgb, wake_hi, clamp(rain_wake_crest * 0.58, 0.0, 0.58));
			}
			if (ground_rain_splash.y > 0.01) {
				out_rgb *= mix(1.0, 0.72, ground_rain_splash.y * 0.75);
			}
			float any_splash = max(ground_rain_splash.x * 0.76, rain_boot_spray * 0.82);
			if (any_splash > 0.01) {
				vec3 splash_col = mix(clamp(sky_ambient * 0.94 + vec3(0.38, 0.46, 0.56), vec3(0.0), vec3(0.96)), wake_hi, step(0.05, rain_boot_spray));
				out_rgb = mix(out_rgb, splash_col, clamp(any_splash, 0.0, 0.86));
			}
		}

		// Live snowflake landing & slow-melting bloom VFX on bare stone / roofs / lantern-warmed ground!
		if (snow_melt_fx.x > 0.01) {
			vec3 melt_flake_col = mix(vec3(0.88, 0.94, 1.0), vec3(1.0, 0.98, 0.95), 0.45);
			out_rgb = mix(out_rgb, melt_flake_col, clamp(snow_melt_fx.x * 0.82, 0.0, 0.85));
		}

		// Deposit soft highlight shoulder + delicate 1px crystal/quartz sparkles (ZERO #FFFFFF blowout!)
		if (deposit_cov > 0.25) {
			vec3 over = max(out_rgb - vec3(0.78), vec3(0.0));
			out_rgb = min(out_rgb, vec3(0.78)) + over / (vec3(1.0) + over * 3.0);
			if (deposit_spark > 0.05) {
				out_rgb = mix(out_rgb, deposit_crest_col, clamp(deposit_spark * 0.55, 0.0, 0.55));
			}
		}

		COLOR = vec4(clamp(out_rgb, vec3(0.0), vec3(1.0)), alpha);
	}
}
