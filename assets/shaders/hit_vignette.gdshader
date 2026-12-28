shader_type canvas_item;
render_mode unshaded;
// Radial perimeter damage/shield vignette shader (keeps screen center crystal clear).

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(2.0, 2.0);
	float dist = length(centered);
	float edge = smoothstep(0.52, 1.28, dist);
	COLOR = vec4(COLOR.rgb, COLOR.a * edge);
}
