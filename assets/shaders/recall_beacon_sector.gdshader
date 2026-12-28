shader_type canvas_item;
render_mode unshaded;
// Port Noctis Recall Beacon — Geodesic Astral-Vine Growth & Recession Shader
// (gl_compatibility safe, zero return in fragment, zero geometric pie wedges / radar hands).
//   TEXTURE  = res://assets/vfx/vfx_recall_vine_192x192.png (128-color-locked astral vine-filigree array)
//   path_tex = res://assets/vfx/vfx_recall_vine_path_192x192.png (geodesic Dijkstra distance along vines:
//              0.02 at central 8-point star -> S-curved stems -> spiral fern curls -> 1.00 outer wreath)
// - 30s Window Countdown (outside-in recession): glowing star-cyan light recedes smoothly from the
//   outer scalloped wreath & spiral curl tips inward along the curving stems toward the center star,
//   leaving subtle dark-carved stone vine grooves on the cobblestones.
// - 3.5s Cast Inside Circle (inside-out growth): recession freezes immediately while warm molten-gold
//   starlight sprouts from the central star-root and grows outward along every curving stem, fork,
//   and spiral tendril until 100% of the vine array blooms in golden radiance!

uniform sampler2D path_tex : filter_nearest;

instance uniform float window_ratio = 1.0;
instance uniform float cast_ratio = 0.0;
instance uniform float is_paused_casting = 0.0;

uniform vec3 etched_stone_rgb : source_color = vec3(0.35, 0.43, 0.58);
uniform vec3 vine_cyan : source_color = vec3(0.52, 0.93, 0.99);
uniform vec3 vine_moon : source_color = vec3(0.88, 0.98, 1.00);
uniform vec3 urgent_amber : source_color = vec3(1.0, 0.56, 0.20);
uniform vec3 cast_gold : source_color = vec3(1.0, 0.84, 0.34);
uniform vec3 bud_white : source_color = vec3(1.0, 0.98, 0.86);

varying vec4 v_modulate;

float bayer4x4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = y * 4 + x;
	float val = 0.0;
	if (idx == 0) { val = 0.0; }
	else if (idx == 1) { val = 8.0; }
	else if (idx == 2) { val = 2.0; }
	else if (idx == 3) { val = 10.0; }
	else if (idx == 4) { val = 12.0; }
	else if (idx == 5) { val = 4.0; }
	else if (idx == 6) { val = 14.0; }
	else if (idx == 7) { val = 6.0; }
	else if (idx == 8) { val = 3.0; }
	else if (idx == 9) { val = 11.0; }
	else if (idx == 10) { val = 1.0; }
	else if (idx == 11) { val = 9.0; }
	else if (idx == 12) { val = 15.0; }
	else if (idx == 13) { val = 7.0; }
	else if (idx == 14) { val = 13.0; }
	else { val = 5.0; }
	return (val + 0.5) / 16.0;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float wr = clamp(window_ratio, 0.0, 1.0);
	float cr = clamp(cast_ratio, 0.0, 1.0);
	float paused = clamp(is_paused_casting, 0.0, 1.0);

	// Exact 1:1 192x192 pixel grid (anchored cleanly in the stone cobblestones, Zero Mixels!)
	vec2 px = floor(UV * 192.0);
	vec2 uv_q = (px + vec2(0.5)) / 192.0;

	vec4 vine_px = texture(TEXTURE, uv_q);
	if (vine_px.a < 0.25) {
		discard;
	}

	float path_t = texture(path_tex, uv_q).r;
	float dither = bayer4x4(px);
	float tex_lum = clamp(max(vine_px.r, max(vine_px.g, vine_px.b)), 0.55, 1.0);

	// -----------------------------------------------------------------------
	// 1. 30s Window Countdown: Outside-In Recession Along Curving Vine Tips!
	//    path_t <= wr stays luminous; path_t > wr withers back to dark stone grooves.
	// -----------------------------------------------------------------------
	float rem_edge = wr - path_t;
	float window_lit = step(dither * 0.03, rem_edge) * step(0.004, wr);
	// Dew-sparkle right at the receding tendril tips (strictly on vine pixels!)
	float recede_tip = (1.0 - smoothstep(0.0, 0.05, abs(rem_edge - 0.015))) * step(0.01, wr) * step(wr, 0.995) * (1.0 - paused);

	// Urgent ember pulse along remaining inner stems during final 8 seconds (<27%)
	float low_time = (1.0 - step(0.27, wr)) * (1.0 - paused);
	float urgency_pulse = low_time * (0.5 + 0.5 * sin(TIME * 11.0 - path_t * 8.0));
	// Gentle bioluminescent sap wave flowing along the vines
	float sap_wave = 0.5 + 0.5 * sin(path_t * 20.0 - TIME * 2.6);

	vec3 active_vine_rgb = mix(vine_cyan, vine_moon, sap_wave * 0.42 + (1.0 - path_t) * 0.28);
	active_vine_rgb = mix(active_vine_rgb, vine_px.rgb * 1.08, 0.22);
	active_vine_rgb = mix(active_vine_rgb, urgent_amber, low_time * (0.52 + 0.42 * urgency_pulse));
	active_vine_rgb += bud_white * recede_tip * 0.85;

	// -----------------------------------------------------------------------
	// 2. 3.5s Cast Inside Circle: Inside-Out Golden Vine Growth!
	//    Molten gold starlight sprouts from center star (path_t=0) and snakes
	//    outward through S-stems, forks, spiral curls, and outer wreath (path_t=1)!
	// -----------------------------------------------------------------------
	float grow_front = cr * 1.03;
	float cast_filled = step(path_t + dither * 0.028, grow_front) * step(0.01, cr);
	float grow_bud_tip = (1.0 - smoothstep(0.0, 0.06, abs(path_t - grow_front))) * step(0.015, cr) * step(cr, 0.995);
	float full_bloom = smoothstep(0.90, 1.0, cr);

	vec3 gold_vine_rgb = mix(cast_gold, bud_white, 0.26 + 0.58 * grow_bud_tip + 0.55 * full_bloom);

	// -----------------------------------------------------------------------
	// 3. Final Composite Strictly on the Carved Vine Filigree:
	//    - Withered outer tendrils -> subtle dark-carved stone grooves (alpha ~0.50)
	//    - Remaining countdown vines -> luminous star-cyan filigree (alpha ~0.96)
	//    - Growing cast vines -> blazing golden starlight tendrils (alpha 1.0)
	// -----------------------------------------------------------------------
	vec3 stone_rgb = etched_stone_rgb * (0.72 + 0.34 * tex_lum);
	float stone_a = vine_px.a * 0.50;

	vec3 final_rgb = mix(stone_rgb, active_vine_rgb, window_lit);
	float final_a = mix(stone_a, vine_px.a * 0.96, window_lit);

	final_rgb = mix(final_rgb, gold_vine_rgb, cast_filled);
	final_a = max(final_a, vine_px.a * cast_filled);

	final_a = clamp(final_a + vine_px.a * (recede_tip * 0.25 + grow_bud_tip * 0.25), 0.0, 1.0) * v_modulate.a;
	COLOR = vec4(final_rgb * v_modulate.rgb, final_a);
}
