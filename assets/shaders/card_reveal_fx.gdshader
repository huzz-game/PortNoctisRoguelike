shader_type canvas_item;
render_mode blend_add, unshaded;
// Per-card simultaneous reveal & 2-beat confirm-ascend VFX overlay (gl_compatibility safe):
// 1) Reveal (reveal_progress 0..1): LOCKED — clean circular starlight ring flash expanding from
//    the top icon medallion + soft ornate perimeter ignition glow.
// 2) Confirm Selected (confirm_progress 0..1):
//    - Beat 1 (0.00..0.42): Power Lock Implosion — outer starlight ring contracts rapidly INWARD
//      into the icon medallion while full border frame locks blazing bright!
//    - Beat 2 (0.42..1.00): Ascension Starlight Burst — crisp vertical ascension beam + radiant
//      4-point star flare + pixel ember scatter rising upward as the card turns into pure light!

instance uniform float reveal_progress = 1.0;
instance uniform float confirm_progress = 0.0;
instance uniform vec3 tint_rgb = vec3(1.0, 0.86, 0.42);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float rp = clamp(reveal_progress, 0.0, 1.0);
	float cp = clamp(confirm_progress, 0.0, 1.0);
	if (rp >= 0.999 && cp <= 0.001) {
		discard;
	}

	// Crisp pixel grid matching 112x160 tarot card
	vec2 cell = floor(UV * vec2(56.0, 80.0));
	vec2 u = cell / vec2(56.0, 80.0);
	vec2 edge_d = min(u, vec2(1.0) - u);
	float min_edge = min(edge_d.x, edge_d.y * 1.42);
	float border_ring = smoothstep(0.085, 0.0, min_edge) * step(0.008, min_edge);

	// Distance centered on the card's circular icon medallion (0.5, 0.265)
	vec2 icon_d = (u - vec2(0.5, 0.265)) * vec2(1.0, 1.42);
	float ir = length(icon_d);

	// --- MODE 1: Simultaneous Reveal (LOCKED circular ring flash expanding outward) ---
	float rev_env = sin(rp * 3.1415926);
	float rev_ring_r = mix(0.10, 0.56, pow(rp, 0.72));
	float rev_ring = smoothstep(0.055, 0.0, abs(ir - rev_ring_r)) * rev_env;
	float rev_core = smoothstep(0.30, 0.0, ir) * pow(1.0 - rp, 1.8) * 0.75;
	float rev_edge = border_ring * pow(1.0 - rp, 1.35) * 0.82;
	float rev_alpha = rev_ring * 0.95 + rev_core + rev_edge;

	// --- MODE 2: Confirm Selected (Beat 1 Inward Lock Implosion -> Beat 2 Ascension Light Burst) ---
	float conf_active = step(0.001, cp);
	// Beat 1 (0.0..0.42): Inward contracting ring + full blazing border lock
	float b1 = clamp(cp / 0.42, 0.0, 1.0);
	float b1_mask = step(cp, 0.45);
	float impl_r = mix(0.62, 0.05, b1 * b1);
	float impl_ring = smoothstep(0.06, 0.0, abs(ir - impl_r)) * b1_mask * sin(b1 * 3.1415926);
	float border_lock = smoothstep(0.11, 0.0, min_edge) * (1.0 - cp * 0.65);

	// Beat 2 (0.36..1.0): Vertical ascension light pillar + 4-point star flare + rising pixel embers!
	float b2 = clamp((cp - 0.36) / 0.64, 0.0, 1.0);
	float b2_env = sin(b2 * 3.1415926);
	float dx_center = abs(u.x - 0.5) * 2.0;
	float pillar_w = mix(0.95, 0.14, b2);
	float pillar = smoothstep(pillar_w, 0.0, dx_center) * b2_env * 0.88;
	vec2 ia = abs(icon_d);
	float star_h = smoothstep(0.036, 0.0, ia.y) * smoothstep(mix(0.12, 0.66, b2), 0.0, ia.x);
	float star_v = smoothstep(0.036, 0.0, ia.x) * smoothstep(mix(0.12, 0.72, b2), 0.0, ia.y);
	float star_burst = (star_h + star_v + smoothstep(0.32, 0.0, ir) * (1.0 - b2)) * b2_env;
	// Rising golden pixel spark embers dissolving upward
	float rnd = hash21(cell + vec2(0.0, floor(b2 * 18.0)));
	float embers = step(0.935, rnd) * b2_env * smoothstep(1.0, 0.1, u.y);

	float conf_alpha = conf_active * (impl_ring * 1.05 + border_lock * 0.92 + pillar + star_burst * 1.1 + embers * 0.95);

	vec3 hot_white = vec3(1.0, 0.99, 0.92);
	float white_mix = clamp(rev_ring * 0.55 + (star_burst * 0.85 + pillar * 0.55 + impl_ring * 0.65 + embers) * conf_active, 0.0, 1.0);
	vec3 rgb = mix(tint_rgb, hot_white, white_mix);
	float alpha = clamp((rev_alpha + conf_alpha) * v_modulate.a, 0.0, 0.98);
	COLOR = vec4(rgb * v_modulate.rgb, alpha);
}
