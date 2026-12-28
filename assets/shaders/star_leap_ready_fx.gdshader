shader_type canvas_item;
render_mode blend_add, unshaded;
// Calm, crisp ice-cyan "Ready" rim shimmer for the 4-o'clock [Space] Star-Leap circular button (energy >= 1.0).
// Fits inside a generous 56x56 rect (28px half-extent) while hugging the exact 16.5px steel-cyan bezel (r = 0.59),
// so ZERO glow ever clips against the square rect edge and NO detached outer ring appears!
// Deliberately calmer & weaker than Q Overload's roaring pixel flames.
// 100% gl_compatibility safe (zero return in fragment()).

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// Crisp 2x2 screen-pixel grid (28x28 cells on 56x56 rect) matching exact pixel art grid
	vec2 u = (floor(UV * 28.0) + vec2(0.5)) / 28.0;
	vec2 c = (u - vec2(0.5)) * 2.0;
	float r = length(c);
	float ang = atan(c.y, c.x); // -PI..PI
	float t = TIME;

	// Strictly confined ON the uniform steel-cyan ring pixels (r in 0.50..0.615), ZERO outer halo & ZERO interior mask!
	// Locked to exact 2.0s harmonic period for 100% seamless infinite looping.
	float on_ring = step(0.50, r) * step(r, 0.615);
	float breath = 0.50 - 0.50 * cos(t * 3.14159265);
	float rim_pulse = on_ring * (0.14 + 0.20 * breath);

	// Single crisp pixel-stepped white-cyan starlight spark gliding cleanly along the ring (1 full turn per 2.0s)
	float orbit_ang = fract(t * 0.50) * 6.2831853 - 3.1415926;
	float diff = mod(orbit_ang - ang + 6.2831853, 6.2831853);
	float head = on_ring * step(diff, 0.24) * 0.62;
	float tail = on_ring * step(0.24, diff) * step(diff, 0.62) * 0.28;

	vec3 col_cyan  = vec3(0.549, 0.878, 0.922);
	vec3 col_white = vec3(0.955, 0.995, 1.000);

	float intensity = clamp(rim_pulse + tail + head, 0.0, 0.88);
	vec3 rgb = mix(col_cyan, col_white, step(0.01, head) * 0.92);
	COLOR = vec4(rgb * v_modulate.rgb, intensity * 0.82 * v_modulate.a);
}
