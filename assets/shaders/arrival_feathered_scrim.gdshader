shader_type canvas_item;
render_mode unshaded;
// Horizontal rectangular feathered dark band scrim + subtle 2x pixel-snapped bottom bronze hairline.
// Zero per-instance uniforms: COLOR.r = horizontal reveal [0..1], COLOR.a = master opacity [0..1].

void fragment() {
	float reveal = clamp(COLOR.r, 0.02, 1.0);
	float ax = abs(UV.x - 0.5) * 2.0 / reveal;
	float ay = abs(UV.y - 0.5) * 2.0;

	// Rectangular dark plateau covering wings + ZH/EN text, with smooth feathered left/right tails
	// and gentle short top/bottom feathering (zero harsh box edge, full readability over world UI).
	float mask_x = smoothstep(1.0, 0.56, ax);
	float mask_y = smoothstep(1.0, 0.78, ay);
	float band = mask_x * mask_y;

	vec3 c_void = vec3(0.031, 0.027, 0.063);
	vec3 c_navy = vec3(0.078, 0.071, 0.149);
	vec3 col = mix(c_void, c_navy, smoothstep(0.82, 0.0, ay) * 0.42);
	float alpha = band * 0.80 * COLOR.a;

	// Understated 1-art-pixel (2px screen) forged-bronze bottom hairline + tiny 3x3 center pin
	// strictly on the 2x pixel grid (340x74 for 680x148 BannerStage, zero Mixels).
	float line_reveal = clamp((reveal - 0.14) / 0.86, 0.0, 1.0);
	if (line_reveal > 0.01) {
		vec2 cell = floor(UV * vec2(340.0, 74.0));
		float dx = abs(cell.x - 169.5);
		float dy = abs(cell.y - 63.0);
		float half_span = 88.0 * line_reveal;
		float line_a = 0.0;
		vec3 line_col = vec3(0.620, 0.329, 0.137); // #9e5423 muted dark brass

		if (dy < 0.5 && dx <= half_span) {
			float t = dx / max(half_span, 1.0);
			float taper = smoothstep(1.0, 0.28, t);
			line_col = mix(vec3(1.000, 0.843, 0.388), vec3(0.831, 0.490, 0.149), smoothstep(0.0, 0.55, t));
			line_col = mix(line_col, vec3(0.620, 0.329, 0.137), smoothstep(0.55, 1.0, t));
			line_a = taper * 0.78 * line_reveal;
		}
		// Subtle 3x3 art-pixel center diamond punctuation (6x6 screen px)
		float md = dx + dy;
		if (md <= 1.6 && half_span >= 6.0) {
			if (md <= 0.6) {
				line_col = vec3(1.000, 0.941, 0.659); // #fff0a8 pale-gold pinpoint
				line_a = max(line_a, 0.92 * line_reveal);
			} else {
				line_col = vec3(0.961, 0.678, 0.220); // #f5ad38 warm brass shoulder
				line_a = max(line_a, 0.74 * line_reveal);
			}
		}

		float eff_a = line_a * COLOR.a;
		if (eff_a > 0.001) {
			float out_a = eff_a + alpha * (1.0 - eff_a);
			col = (line_col * eff_a + col * alpha * (1.0 - eff_a)) / max(out_a, 0.001);
			alpha = out_a;
		}
	}

	COLOR = vec4(col, alpha);
}
