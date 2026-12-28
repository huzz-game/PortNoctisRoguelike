shader_type canvas_item;
render_mode unshaded;
// Area-averaged crisp pixel-art upscale shader for 1280x720 world SubViewport (gl_compatibility safe).
// Requires texture_filter = LINEAR on the SubViewportContainer so sub-pixel edges blend cleanly:
// - 1x / 2x / 3x integer scales: 100% razor-sharp nearest texel centers (zero blur)
// - Non-integer scales (1600x900, 1080p 1.5x, embedded editor viewport): exact box-filtered pixel
//   edge blending that eliminates periodic 2px horizontal line doubling / shimmering on 1px brick mortar.

uniform float sharpness : hint_range(1.0, 8.0) = 1.0;

void fragment() {
	vec2 tex_size = vec2(textureSize(TEXTURE, 0));
	vec2 box_size = clamp(fwidth(UV) * tex_size / max(sharpness, 1.0), vec2(1e-5), vec2(1.0));
	vec2 tx = UV * tex_size - 0.5 * box_size;
	vec2 tx_offset = clamp((fract(tx) - (vec2(1.0) - box_size)) / box_size, vec2(0.0), vec2(1.0));
	vec2 final_uv = (floor(tx) + 0.5 + tx_offset) / tex_size;
	COLOR = texture(TEXTURE, final_uv);
}
