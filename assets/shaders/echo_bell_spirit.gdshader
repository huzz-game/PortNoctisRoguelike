shader_type canvas_item;
render_mode unshaded;
// Floating Echo-Bell Spirit shader: bottom-up starlight condensation, chime impact flash,
// pixel-quantized golden-cyan ember dissolve, and awakened sacred gold rim accent.
// 100% shared material via instance uniforms (gl_compatibility safe).

instance uniform float dissolve_progress = 0.0;
instance uniform float flash_amount = 0.0;
// Zero-safe fail-open emerge clip: 0.0 = 100% visible, 1.0 = fully clipped.
instance uniform float emerge_hide = 0.0;
instance uniform float awakened_glow = 0.0;

uniform vec3 edge_cyan : source_color = vec3(0.55, 0.88, 0.92);
uniform vec3 edge_gold : source_color = vec3(1.0, 0.84, 0.36);
uniform vec3 flash_color : source_color = vec3(1.0, 0.98, 0.88);
uniform float pixel_grid = 24.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.05) {
		discard;
	}

	// Emerge from top/center downward during materialization (zero-safe: 0.0 = fully visible)
	float emerge_vis = 1.0 - clamp(emerge_hide, 0.0, 1.0);
	if (UV.y > emerge_vis) {
		discard;
	}

	vec3 col = base.rgb * v_modulate.rgb;
	float out_a = base.a * v_modulate.a;

	// Pixel-quantized starlight dissolve into cyan/amber flecks
	if (dissolve_progress > 0.001) {
		vec2 cell = floor(UV * pixel_grid);
		float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float threshold = n * 0.62 + (1.0 - UV.y) * 0.38;
		float cut = dissolve_progress * 1.18;
		if (threshold <= cut) {
			discard;
		}
		if (threshold <= cut + 0.16) {
			col = mix(edge_cyan, edge_gold, awakened_glow);
		}
	}

	// Bright condensation line while emerging
	if (emerge_vis < 0.99 && (emerge_vis - UV.y) < 0.08) {
		col = mix(col, edge_cyan, 0.78);
	}

	// Subtle awakened sacred-gold luminance lift on bell highlights
	if (awakened_glow > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, col * vec3(1.16, 1.06, 0.82) + edge_gold * 0.14 * luma, awakened_glow);
	}

	col = mix(col, flash_color, clamp(flash_amount, 0.0, 1.0));
	COLOR = vec4(col, out_a);
}
