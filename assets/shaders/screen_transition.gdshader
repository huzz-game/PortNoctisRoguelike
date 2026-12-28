shader_type canvas_item;
render_mode unshaded;
// Port Noctis Multi-Style 16-Bit Pixel Screen Transition (gl_compatibility safe, zero return).
// Inspired by MIT Godot 4 transition libraries (EasyTransition Bayer 4x4 dithering,
// Universal-Transition-Shader radial clock wipe, esdg Diamond Grid, saltmire Iris/Dissolve).
// mode: 0 = Pixel Star-Iris, 1 = 23:45 Clock Wipe, 2 = Pixel Diamond Grid, 3 = Dark-Tide Bayer Dissolve.

uniform int mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float invert_dir = 0.0;
uniform vec2 center_uv = vec2(0.5, 0.5);
uniform vec3 void_color : source_color = vec3(0.031, 0.027, 0.063);
uniform vec3 rim_color : source_color = vec3(1.0, 0.843, 0.388);
uniform vec3 sub_rim_color : source_color = vec3(0.34, 0.26, 0.64);
uniform float pixel_scale = 4.0;

float bayer4(vec2 p) {
	vec2 q = mod(floor(p), 4.0);
	int x = int(q.x);
	int y = int(q.y);
	int idx = y * 4 + x;
	float m = 0.0;
	if (idx == 0) m = 0.0;
	else if (idx == 1) m = 8.0;
	else if (idx == 2) m = 2.0;
	else if (idx == 3) m = 10.0;
	else if (idx == 4) m = 12.0;
	else if (idx == 5) m = 4.0;
	else if (idx == 6) m = 14.0;
	else if (idx == 7) m = 6.0;
	else if (idx == 8) m = 3.0;
	else if (idx == 9) m = 11.0;
	else if (idx == 10) m = 1.0;
	else if (idx == 11) m = 9.0;
	else if (idx == 12) m = 15.0;
	else if (idx == 13) m = 7.0;
	else if (idx == 14) m = 13.0;
	else m = 5.0;
	return (m + 0.5) / 16.0;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float p = clamp(progress, 0.0, 1.0);
	if (p <= 0.001) {
		discard;
	}
	if (p >= 0.999) {
		COLOR = vec4(void_color, 1.0);
	} else {
		// Snap screen coordinates to crisp 16-bit pixel grid (320x180 at 1280x720 with pixel_scale=4)
		vec2 grid_res = vec2(1280.0, 720.0) / max(pixel_scale, 1.0);
		vec2 pix_cell = floor(UV * grid_res);
		vec2 q_uv = (pix_cell + vec2(0.5)) / grid_res;
		float dither = bayer4(pix_cell);
		float aspect = 1280.0 / 720.0;

		float metric = 0.0;
		float edge_band = 0.065;

		if (mode == 0) {
			// Mode 0: Player-centered 4-point Star-Iris closing inward -> opening outward
			vec2 d = q_uv - center_uv;
			d.x *= aspect;
			float r = length(d);
			float ang = atan(d.y, d.x);
			// Subtle 4-point star compass contour blended with circle
			float star_mod = 1.0 - 0.14 * pow(abs(cos(ang * 2.0)), 1.6);
			float norm_r = clamp((r * star_mod) / 1.15, 0.0, 1.0);
			// Closing (invert_dir=0): outer rim closes inward (1 - norm_r); opening reverses cleanly
			metric = 1.0 - norm_r;
			edge_band = 0.075;
		} else if (mode == 1) {
			// Mode 1: 23:45 Port Noctis Pocket-Watch Clockwise Radial Wipe
			vec2 d = q_uv - center_uv;
			d.x *= aspect;
			// Start sweep from 12 o'clock (top) going clockwise
			float ang = atan(d.x, -d.y);
			float cw = fract(ang / 6.2831853);
			metric = (invert_dir > 0.5) ? (1.0 - cw) : cw;
			edge_band = 0.055;
		} else if (mode == 2) {
			// Mode 2: 16-Bit Pixel Diamond Grid Wave
			vec2 tile_grid = vec2(20.0, 11.25);
			vec2 tile_pos = q_uv * tile_grid;
			vec2 cell_id = floor(tile_pos);
			vec2 local = abs(fract(tile_pos) - vec2(0.5)) * 2.0;
			float diamond = (local.x + local.y) * 0.5;
			float wave = (cell_id.x / tile_grid.x) * 0.62 + (cell_id.y / tile_grid.y) * 0.38;
			if (invert_dir > 0.5) {
				wave = 1.0 - wave;
			}
			metric = clamp(wave * 0.62 + diamond * 0.38, 0.0, 1.0);
			edge_band = 0.06;
		} else {
			// Mode 3: Midnight Dark-Tide Bayer Pixel Dissolve from edges inward
			vec2 d = q_uv - center_uv;
			d.x *= aspect;
			float radial = clamp(length(d) / 1.12, 0.0, 1.0);
			vec2 block = floor(pix_cell * 0.5);
			float n = hash21(block) * 0.55 + dither * 0.45;
			metric = clamp((1.0 - radial) * 0.58 + n * 0.42, 0.0, 1.0);
			edge_band = 0.085;
		}

		float thresh = p * (1.0 + edge_band * 1.45) - edge_band * 0.35;
		// Pixel-quantized Bayer dither edge instead of blurry alpha fade
		float dither_shift = (dither - 0.5) * 0.032;
		float dist_to_front = thresh - (metric + dither_shift);

		if (dist_to_front < 0.0) {
			discard;
		}
		vec3 col = void_color;
		if (dist_to_front < edge_band * 0.38) {
			col = rim_color;
		} else if (dist_to_front < edge_band * 0.92) {
			col = mix(sub_rim_color, void_color, step(0.5, dither));
		}
		COLOR = vec4(col, 1.0);
	}
}
