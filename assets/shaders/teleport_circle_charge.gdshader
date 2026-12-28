shader_type canvas_item;
render_mode unshaded;
// Port Noctis Textured Charging Teleportation Magic Circle (gl_compatibility safe, zero return).
// Combines engraved outer star-ring (TEXTURE = vfx_friendly_star_ring_96x96.png)
// with counter-rotating Old Star-Disk core texture (core_tex = prop_old_star_disk_64x64.png).
// Charge injects visibly from 0% -> 100% (clockwise rune ring fill + inward starlight core fill),
// then flashes bright gold-white at full charge to trigger teleportation.

uniform sampler2D core_tex : filter_nearest;
instance uniform float appear_progress = 0.0;
instance uniform float charge_progress = 0.0;
instance uniform float burst_flash = 0.0;

uniform vec3 dormant_tint : source_color = vec3(0.58, 0.62, 0.88);
uniform vec3 charge_gold : source_color = vec3(1.0, 0.86, 0.42);
uniform vec3 charge_cyan : source_color = vec3(0.55, 0.90, 0.96);
uniform vec3 flash_white : source_color = vec3(1.0, 0.99, 0.90);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float ap = clamp(appear_progress, 0.0, 1.0);
	if (ap <= 0.01) {
		discard;
	}
	float ch = clamp(charge_progress, 0.0, 1.0);
	float bf = clamp(burst_flash, 0.0, 1.0);

	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;

	// Outer engraved rune ring slowly rotates clockwise (accelerates as charge approaches 100%)
	float rot_out = TIME * (0.45 + ch * 1.15);
	float co = cos(rot_out);
	float so = sin(rot_out);
	vec2 uv_out = vec2(c.x * co - c.y * so, c.x * so + c.y * co) + vec2(0.5);
	// Snap UV to 96x96 pixel grid for crisp pixel art rotation
	uv_out = (floor(uv_out * 96.0) + vec2(0.5)) / 96.0;
	vec4 outer_px = texture(TEXTURE, clamp(uv_out, vec2(0.0), vec2(1.0)));

	// Inner textured Old Star-Disk counter-rotates smoothly inside hollow center (r < 0.72)
	float rot_in = -TIME * (0.35 + ch * 0.90);
	float ci = cos(rot_in);
	float si = sin(rot_in);
	vec2 c_in = c / 0.66;
	vec2 uv_in = vec2(c_in.x * ci - c_in.y * si, c_in.x * si + c_in.y * ci) + vec2(0.5);
	uv_in = (floor(uv_in * 64.0) + vec2(0.5)) / 64.0;
	float in_bounds = step(0.0, uv_in.x) * step(uv_in.x, 1.0) * step(0.0, uv_in.y) * step(uv_in.y, 1.0) * step(r, 0.68);
	vec4 core_px = texture(core_tex, clamp(uv_in, vec2(0.0), vec2(1.0))) * in_bounds;

	// Clockwise angle [0..1] starting at top (12 o'clock) for visible ring injection fill
	float ang_cw = fract(atan(c.x, -c.y) / 6.2831853);
	float ring_filled = smoothstep(ang_cw - 0.04, ang_cw + 0.02, ch);
	float ring_head = smoothstep(0.07, 0.0, abs(ang_cw - ch)) * step(0.02, ch) * step(ch, 0.99);

	// Inner disk texture fills from outer rim (r=0.66) inward toward central star eye (r=0.0)
	float fill_front_r = mix(0.68, -0.04, ch);
	float core_filled = smoothstep(fill_front_r - 0.05, fill_front_r + 0.06, r);
	float core_wave = smoothstep(0.07, 0.0, abs(r - fill_front_r)) * step(0.02, ch) * step(ch, 0.99);

	// Luminous energy pool filling the interior carved channels as charge increases
	float pool_mask = smoothstep(0.66, 0.56, r) * core_filled;
	float center_eye = smoothstep(0.24, 0.0, r) * pow(ch, 1.6);

	// Color outer engraved ring: luminous moonlit bronze -> blazing gold/cyan as charge arc sweeps past
	vec3 out_dormant = outer_px.rgb * dormant_tint * 1.15;
	vec3 out_lit = outer_px.rgb * mix(vec3(1.18, 1.10, 0.92), charge_gold * 1.45, 0.42);
	vec3 out_rgb = mix(out_dormant, out_lit, ring_filled) + flash_white * ring_head * 0.95;
	float out_a = outer_px.a * mix(0.86, 1.0, ring_filled);

	// Color inner Old Star-Disk texture: carved stone -> molten starlight as content fills in
	vec3 in_dormant = core_px.rgb * dormant_tint * 0.92;
	vec3 in_lit = mix(core_px.rgb * 1.25, charge_cyan * 0.9 + charge_gold * 0.55, 0.45);
	vec3 in_rgb = mix(in_dormant, in_lit, core_filled) + charge_gold * core_wave * 0.95;
	float in_a = core_px.a * mix(0.72, 0.94, core_filled);

	// Soft glowing interior liquid-starlight fill layer
	vec3 pool_rgb = mix(charge_cyan, charge_gold, smoothstep(0.15, 0.62, r));
	float pool_a = pool_mask * (0.14 + 0.34 * ch) + center_eye * 0.55;

	// Composite: interior glow -> core disk texture -> crisp outer star-ring on top
	vec3 comp_rgb = pool_rgb * pool_a;
	float comp_a = pool_a;

	comp_rgb = mix(comp_rgb, in_rgb, in_a);
	comp_a = max(comp_a, in_a);

	comp_rgb = mix(comp_rgb, out_rgb, out_a);
	comp_a = max(comp_a, out_a);

	// 100% full-charge incandescent burst flash right before teleport!
	comp_rgb = mix(comp_rgb, flash_white, bf * 0.85);
	comp_a = clamp(comp_a + bf * 0.25 * smoothstep(0.95, 0.20, r), 0.0, 1.0);

	// Clean reveal mask during appear_progress
	float reveal = smoothstep(r - 0.15, r + 0.15, ap * 1.25);
	float final_a = comp_a * ap * reveal * v_modulate.a;
	if (final_a < 0.02) {
		discard;
	}
	COLOR = vec4(comp_rgb * v_modulate.rgb, final_a);
}
