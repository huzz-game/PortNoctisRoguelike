shader_type canvas_item;
render_mode unshaded;
// Crisp circular portrait mask for HubProfileHud medallion (gl_compatibility safe).

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float d = length(UV - vec2(0.5));
	float mask = (d <= 0.492) ? 1.0 : 0.0;
	// Warm forged-brass inner bezel vignette matching Scheme-3 medallion depth
	float rim_dim = smoothstep(0.28, 0.492, d) * 0.42;
	vec3 rgb = mix(base.rgb, vec3(0.095, 0.055, 0.045), rim_dim);
	COLOR = vec4(rgb, base.a * mask);
}
