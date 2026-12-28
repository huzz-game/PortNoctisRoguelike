shader_type canvas_item;
render_mode unshaded;
// 16-bit pixel-quantized ember dissolve + anticipation flash + bottom-up vortex emerge clip.
// Shared material friendly via instance uniforms (gl_compatibility safe).

instance uniform float dissolve_progress = 0.0;
instance uniform float flash_amount = 0.0;
// Zero-safe fail-open emerge clip: 0.0 = 100% visible, 1.0 = fully clipped.
// Never make 0.0 mean invisible in gl_compatibility instance uniforms!
instance uniform float emerge_hide = 0.0;

uniform vec3 burn_edge_color : source_color = vec3(1.0, 0.86, 0.42);
uniform vec3 flash_color : source_color = vec3(1.0, 0.97, 0.84);
uniform float pixel_grid = 24.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float emerge_vis = 1.0 - clamp(emerge_hide, 0.0, 1.0);
	if (UV.y > emerge_vis) {
		discard;
	}
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.05) {
		discard;
	}

	vec3 col = base.rgb * v_modulate.rgb;
	float out_a = base.a * v_modulate.a;

	// Pixel-quantized dissolve from bottom/edges upward into golden embers
	if (dissolve_progress > 0.001) {
		vec2 cell = floor(UV * pixel_grid);
		float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float threshold = n * 0.65 + (1.0 - UV.y) * 0.35;
		float cut = dissolve_progress * 1.15;
		if (threshold <= cut) {
			discard;
		}
		if (threshold <= cut + 0.14) {
			col = burn_edge_color;
		}
	}

	// Subtle golden rim at emerge cut line while rising out of spatial vortex
	if (emerge_vis < 0.99 && (emerge_vis - UV.y) < 0.09) {
		col = mix(col, flash_color, 0.72);
	}

	col = mix(col, flash_color, clamp(flash_amount, 0.0, 1.0));
	COLOR = vec4(col, out_a);
}
