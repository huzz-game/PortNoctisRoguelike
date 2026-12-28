shader_type canvas_item;  // gate:ignore SHADER_UNSHADED_DEFAULT
// G-Studio tangent-space normal map shader for TileMapLayer (gl_compatibility safe).
// Keeps TileSetAtlasSource bound to a direct Texture2D PNG (no CanvasTexture indirection hazard)
// while delivering crisp per-pixel 2D PointLight2D normal relief across tile atlases.

uniform sampler2D normal_tex : hint_normal, filter_nearest;
uniform float normal_depth : hint_range(0.0, 2.5) = 1.0;

void fragment() {
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
