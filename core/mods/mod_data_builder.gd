class_name ModDataBuilder
extends RefCounted
## Pure-data resource builders & targeted patch applier extracted from ModLoader.


static func to_string_name_array(raw_val: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(raw_val) == TYPE_ARRAY:
		for item: Variant in raw_val as Array:
			var sn := StringName(str(item).strip_edges())
			if sn != &"" and not out.has(sn):
				out.append(sn)
	return out


static func parse_stack_mode(raw_mode: Variant) -> int:
	if typeof(raw_mode) == TYPE_INT:
		return int(raw_mode)
	match str(raw_mode).strip_edges().to_lower():
		"sum_cap":
			return StatusRegistry.StackMode.SUM_CAP
		"independent_dot":
			return StatusRegistry.StackMode.INDEPENDENT_DOT
		_:
			return StatusRegistry.StackMode.MAX


static func register_status_from_dict(raw: Dictionary) -> void:
	var sid := StringName(str(raw.get("id", raw.get("status_id", ""))).strip_edges())
	if sid == &"":
		return
	var spec: Dictionary = raw.duplicate(true)
	spec["stack_mode"] = parse_stack_mode(raw.get("stack_mode", "max"))
	if raw.has("tier_override") and typeof(raw["tier_override"]) == TYPE_DICTIONARY:
		var tov: Dictionary = raw["tier_override"] as Dictionary
		if tov.has("elite_duration"):
			spec["elite_duration"] = float(tov["elite_duration"])
		if tov.has("boss_duration"):
			spec["boss_duration"] = float(tov["boss_duration"])
		if tov.has("elite_magnitude"):
			spec["elite_magnitude"] = float(tov["elite_magnitude"])
		if tov.has("boss_magnitude"):
			spec["boss_magnitude"] = float(tov["boss_magnitude"])
		if tov.has("boss_override_status"):
			spec["boss_override_status"] = StringName(str(tov["boss_override_status"]))
		if tov.has("miniboss_override_status"):
			spec["miniboss_override_status"] = StringName(
				str(tov["miniboss_override_status"])
			)
	if raw.has("immune_if") and typeof(raw["immune_if"]) == TYPE_ARRAY:
		spec["immune_if"] = to_string_name_array(raw["immune_if"])
	StatusRegistry.register_status(sid, spec)


static func resolve_icon_or_manifest_48(
	raw_icon_rel: String,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int] = []
) -> Texture2D:
	if raw_icon_rel.is_empty():
		return manifest.icon_48_tex
	var res: Dictionary = ModLoader._load_fixed_png_from_mod(
		manifest.root_dir, raw_icon_rel, 48, 48
	)
	if not bool(res.get("ok", false)):
		errors.append(
			"Icon '%s': %s" % [raw_icon_rel, str(res.get("error", "invalid 48x48 PNG"))]
		)
		return manifest.icon_48_tex
	if not total_texels.is_empty():
		total_texels[0] += 48 * 48
	return res["texture"] as Texture2D


static func build_weapon_data(
	raw: Dictionary,
	manifest: ModManifest,
	total_texels: Array[int] = [],
	pending_materials: Array[Material] = []
) -> Dictionary:
	var errors: Array[String] = []
	var wid := StringName(str(raw.get("weapon_id", raw.get("id", ""))).strip_edges())
	if wid == &"":
		return {"ok": false, "errors": ["Weapon JSON missing 'weapon_id'."]}

	var min_floor: float = WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC
	var raw_base_cd: float = float(raw.get("base_cooldown", 0.85))
	var raw_min_fi: float = float(raw.get("min_fire_interval_sec", min_floor))
	if raw_base_cd + 1e-6 < min_floor or raw_min_fi + 1e-6 < min_floor:
		errors.append(
			"Weapon '%s' violates >= %.2fs fire interval hard floor (cd=%.3f, min=%.3f)."
			% [String(wid), min_floor, raw_base_cd, raw_min_fi]
		)

	var w := WeaponData.new()
	w.weapon_id = wid
	w.display_name = str(raw.get("display_name", String(wid)))
	w.short_desc = str(raw.get("short_desc", ""))
	w.school_name = str(raw.get("school_name", manifest.display_name))
	w.icon = resolve_icon_or_manifest_48(
		str(raw.get("icon", "")), manifest, errors, total_texels
	)
	w.scaling_tags = int(raw.get("scaling_tags", 0))
	w.awakened_scaling_tags = int(raw.get("awakened_scaling_tags", 0))
	w.awakened_name = str(raw.get("awakened_name", w.display_name + "·真解"))
	w.awakened_desc = str(raw.get("awakened_desc", w.short_desc))
	w.base_damage_mult = maxf(0.05, float(raw.get("base_damage_mult", 1.0)))
	w.damage_mult_per_level = maxf(0.0, float(raw.get("damage_mult_per_level", 0.22)))
	w.base_cooldown = maxf(min_floor, raw_base_cd)
	w.cooldown_reduction_per_level = maxf(
		0.0, float(raw.get("cooldown_reduction_per_level", 0.05))
	)
	w.base_projectiles = maxi(1, int(raw.get("base_projectiles", 1)))
	w.projectile_speed = maxf(0.0, float(raw.get("projectile_speed", 460.0)))
	w.base_pierce = maxi(0, int(raw.get("base_pierce", 0)))
	w.base_range = maxf(32.0, float(raw.get("base_range", 480.0)))
	w.base_radius = maxf(6.0, float(raw.get("base_radius", 24.0)))
	w.knockback = maxf(0.0, float(raw.get("knockback", 60.0)))
	w.cuts_enemy_light_orbs = bool(raw.get("cuts_enemy_light_orbs", false))
	w.proc_coeff = clampf(float(raw.get("proc_coeff", 0.75)), 0.0, 2.0)
	w.count_unit = str(raw.get("count_unit", "星弹"))
	w.lv5_bonus_count = maxi(0, int(raw.get("lv5_bonus_count", 0)))
	w.awakening_delta = str(
		raw.get("awakening_delta", SkillBalance.AWAKENING_CARD_DELTA_TEXT)
	)
	w.open_tags = to_string_name_array(raw.get("open_tags", []))
	w.awakened_open_tags = to_string_name_array(raw.get("awakened_open_tags", []))

	var compiled_vspec: VisualSpec = null
	var compiled_aspec: AudioSpec = null

	if raw.has("visual") and typeof(raw["visual"]) == TYPE_DICTIONARY:
		var vdict: Dictionary = (raw["visual"] as Dictionary).duplicate(true)
		vdict["chassis_kind"] = str(
			raw.get("chassis", vdict.get("chassis_kind", "projectile"))
		)
		if vdict.has("sprite") and not str(vdict["sprite"]).is_empty():
			var png_res: Dictionary = ModLoader._load_any_png_from_mod(
				manifest.root_dir, str(vdict["sprite"])
			)
			if not bool(png_res.get("ok", false)):
				errors.append(
					"Weapon '%s' visual sprite: %s"
					% [String(wid), str(png_res.get("error", "invalid PNG"))]
				)
			else:
				vdict["texture"] = png_res["texture"]
				vdict["image"] = png_res["image"]
				if not total_texels.is_empty():
					total_texels[0] += (
						int(png_res.get("width", 0)) * int(png_res.get("height", 0))
					)
		var v_chk: Dictionary = VisualSpec.compile_from_dict(vdict, true)
		if not bool(v_chk.get("ok", false)):
			for ve: Variant in v_chk.get("errors", []) as Array:
				errors.append("Weapon '%s' VisualSpec: %s" % [String(wid), str(ve)])
		else:
			compiled_vspec = v_chk["spec"] as VisualSpec
			if compiled_vspec.shared_material != null:
				pending_materials.append(compiled_vspec.shared_material)

	if raw.has("audio") and typeof(raw["audio"]) == TYPE_DICTIONARY:
		var adict: Dictionary = (raw["audio"] as Dictionary).duplicate(true)
		if adict.has("file") and not str(adict["file"]).is_empty():
			var f_rel: String = str(adict["file"])
			var abs_f: String = manifest.root_dir.path_join(f_rel)
			if not ModManifest.is_safe_rel_path(f_rel) or not FileAccess.file_exists(abs_f):
				errors.append(
					"Weapon '%s' audio file missing or unsafe: %s" % [String(wid), f_rel]
				)
			else:
				var abytes: PackedByteArray = FileAccess.get_file_as_bytes(abs_f)
				var dec_res: Dictionary = AudioSpec.load_external_audio_bytes(
					abytes, f_rel.get_extension()
				)
				if not bool(dec_res.get("ok", false)):
					errors.append(
						"Weapon '%s' audio decode: %s"
						% [String(wid), str(dec_res.get("error", ""))]
					)
				else:
					adict["stream"] = dec_res["stream"]
		var a_chk: Dictionary = AudioSpec.compile_from_dict(
			adict, AudioSpec.OWNER_PLAYER_WEAPON
		)
		if not bool(a_chk.get("ok", false)):
			for ae: Variant in a_chk.get("errors", []) as Array:
				errors.append("Weapon '%s' AudioSpec: %s" % [String(wid), str(ae)])
		else:
			compiled_aspec = a_chk["spec"] as AudioSpec

	var spec_cfg: Dictionary = raw.duplicate(true)
	if raw.has("spec") and typeof(raw["spec"]) == TYPE_DICTIONARY:
		for k_s: Variant in (raw["spec"] as Dictionary).keys():
			spec_cfg[k_s] = raw["spec"][k_s]
	w.custom_spec = spec_cfg
	w.compiled_spec = WeaponSpec.compile_from_config(spec_cfg)
	w.compiled_spec.visual_spec = compiled_vspec
	w.compiled_spec.audio_spec = compiled_aspec
	w.invalidate_tag_cache()

	return {"ok": errors.is_empty(), "weapon": w, "errors": errors}


static func build_wick_data(
	raw: Dictionary,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int]
) -> WickData:
	var id := StringName(str(raw.get("wick_id", raw.get("id", ""))).strip_edges())
	if id == &"":
		errors.append("Wick entry missing required 'wick_id'.")
		return null
	var wk := WickData.new()
	wk.wick_id = id
	wk.display_name = str(raw.get("display_name", String(id)))
	wk.short_desc = str(raw.get("short_desc", ""))
	wk.icon = resolve_icon_or_manifest_48(
		str(raw.get("icon", "")), manifest, errors, total_texels
	)
	wk.max_level = clampi(int(raw.get("max_level", 5)), 1, 10)
	wk.required_scaling_tag = int(raw.get("required_scaling_tag", 0))
	wk.affinity_scaling_tags = int(raw.get("affinity_scaling_tags", 0))
	wk.attack_speed_per_lvl = float(raw.get("attack_speed_per_lvl", 0.0))
	wk.cdr_per_lvl = float(raw.get("cdr_per_lvl", 0.0))
	wk.crit_chance_per_lvl = float(raw.get("crit_chance_per_lvl", 0.0))
	wk.crit_damage_per_lvl = float(raw.get("crit_damage_per_lvl", 0.0))
	wk.attack_pct_per_lvl = float(raw.get("attack_pct_per_lvl", 0.0))
	wk.skill_area_per_lvl = float(raw.get("skill_area_per_lvl", 0.0))
	wk.duration_pct_per_lvl = float(raw.get("duration_pct_per_lvl", 0.0))
	wk.pierce_per_lvl = int(raw.get("pierce_per_lvl", 0))
	wk.extra_proj_per_lvl = int(raw.get("extra_proj_per_lvl", 0))
	wk.max_shield_per_lvl = float(raw.get("max_shield_per_lvl", 0.0))
	wk.move_speed_pct_per_lvl = float(raw.get("move_speed_pct_per_lvl", 0.0))
	wk.dodge_per_lvl = float(raw.get("dodge_per_lvl", 0.0))
	wk.charge_rate_per_lvl = float(raw.get("charge_rate_per_lvl", 0.0))
	wk.armor_per_lvl = float(raw.get("armor_per_lvl", 0.0))
	wk.shard_xp_mult_per_lvl = float(raw.get("shard_xp_mult_per_lvl", 0.0))
	wk.pickup_radius_pct_per_lvl = float(raw.get("pickup_radius_pct_per_lvl", 0.0))
	wk.max_hp_per_lvl = float(raw.get("max_hp_per_lvl", 0.0))
	wk.hp_regen_per_lvl = float(raw.get("hp_regen_per_lvl", 0.0))
	wk.required_open_tags = to_string_name_array(raw.get("required_open_tags", []))
	wk.affinity_open_tags = to_string_name_array(raw.get("affinity_open_tags", []))
	wk.scope_open_tags = to_string_name_array(raw.get("scope_open_tags", []))
	for sm_v: Variant in raw.get("scoped_modifiers_per_lvl", []) as Array:
		if typeof(sm_v) == TYPE_DICTIONARY:
			wk.scoped_modifiers_per_lvl.append((sm_v as Dictionary).duplicate(true))
	if raw.has("step_curve_hint") and typeof(raw["step_curve_hint"]) == TYPE_DICTIONARY:
		wk.step_curve_hint = (raw["step_curve_hint"] as Dictionary).duplicate(true)
	return wk


static func build_ace_data(
	raw: Dictionary,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int]
) -> AceSealData:
	var id := StringName(str(raw.get("ace_id", raw.get("id", ""))).strip_edges())
	if id == &"":
		errors.append("Ace entry missing required 'ace_id'.")
		return null
	var ace := AceSealData.new()
	ace.ace_id = id
	ace.display_name = str(raw.get("display_name", String(id)))
	ace.mentor_label = str(raw.get("mentor_label", manifest.display_name))
	ace.min_level = maxi(1, int(raw.get("min_level", 6)))
	ace.icon = resolve_icon_or_manifest_48(
		str(raw.get("icon", "")), manifest, errors, total_texels
	)
	ace.short_desc = str(raw.get("short_desc", ""))
	ace.delta_summary = str(raw.get("delta_summary", ace.short_desc))
	ace.affinity_when_shielded = bool(raw.get("affinity_when_shielded", false))
	ace.required_any_open_tags = to_string_name_array(raw.get("required_any_open_tags", []))
	ace.affinity_open_tags = to_string_name_array(raw.get("affinity_open_tags", []))
	ace.influenced_stat_ids = to_string_name_array(raw.get("influenced_stat_ids", []))
	ace.granted_flags = to_string_name_array(raw.get("granted_flags", []))
	for sm_v: Variant in raw.get("stat_modifiers", []) as Array:
		if typeof(sm_v) == TYPE_DICTIONARY:
			ace.stat_modifiers.append((sm_v as Dictionary).duplicate(true))
	if raw.has("action_graph") and typeof(raw["action_graph"]) == TYPE_DICTIONARY:
		ace.action_graph_spec = (raw["action_graph"] as Dictionary).duplicate(true)
	ace.compiled_graph = ActionGraphCompiler.compile_graph(
		ace.ace_id, ace.action_graph_spec
	)
	return ace


static func build_marrow_data(
	raw: Dictionary,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int]
) -> MarrowData:
	var id := StringName(str(raw.get("marrow_id", raw.get("id", ""))).strip_edges())
	if id == &"":
		errors.append("Marrow entry missing required 'marrow_id'.")
		return null
	var m := MarrowData.new()
	m.marrow_id = id
	m.display_name = str(raw.get("display_name", String(id)))
	m.awaken_suffix = str(raw.get("awaken_suffix", m.display_name))
	m.status_kind = MarrowData.StatusKind.CUSTOM
	m.trial_title = str(raw.get("trial_title", m.display_name))
	m.short_desc = str(raw.get("short_desc", ""))
	m.card_delta_line = str(raw.get("card_delta_line", m.short_desc))
	m.icon = resolve_icon_or_manifest_48(
		str(raw.get("icon", "")), manifest, errors, total_texels
	)
	if raw.has("accent_color"):
		m.accent_color = WeaponSpec._parse_color(raw["accent_color"], m.accent_color)
	m.base_proc_chance = clampf(float(raw.get("base_proc_chance", 0.50)), 0.05, 1.0)
	m.duration_sec = maxf(0.2, float(raw.get("duration_sec", 3.0)))
	m.magnitude = maxf(0.01, float(raw.get("magnitude", 0.25)))
	m.registered_status_id = StringName(str(raw.get("registered_status_id", "")))
	m.bonus_arc_atk_mult = maxf(0.0, float(raw.get("bonus_arc_atk_mult", 0.0)))
	return m


static func build_character_data(
	raw: Dictionary,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int]
) -> CharacterData:
	var id := StringName(str(raw.get("character_id", raw.get("id", ""))).strip_edges())
	if id == &"":
		errors.append("Character entry missing required 'character_id'.")
		return null
	var c := CharacterData.new()
	c.character_id = id
	c.display_name = str(raw.get("display_name", String(id)))
	c.title = str(raw.get("title", manifest.display_name))
	c.artifact_name = str(raw.get("artifact_name", "星轨器"))
	c.school_name = str(raw.get("school_name", manifest.display_name))
	c.signature_weapon_name = str(raw.get("signature_weapon_name", ""))
	c.bio_quote = str(raw.get("bio_quote", ""))
	c.portrait_texture = resolve_icon_or_manifest_48(
		str(raw.get("portrait", "")), manifest, errors, total_texels
	)
	if raw.has("sprite_tint"):
		c.sprite_tint = WeaponSpec._parse_color(raw["sprite_tint"], Color.WHITE)
	var sheet_rel: String = str(raw.get("sprite_sheet", "")).strip_edges()
	if not sheet_rel.is_empty():
		var sh_res: Dictionary = ModLoader._load_any_png_from_mod(
			manifest.root_dir, sheet_rel
		)
		if not bool(sh_res.get("ok", false)):
			errors.append(
				"Character '%s' sprite_sheet: %s"
				% [String(id), str(sh_res.get("error", "invalid PNG"))]
			)
		else:
			var sh_tex: Texture2D = sh_res["texture"] as Texture2D
			var cols: int = maxi(1, int(raw.get("grid_cols", 1)))
			var rows: int = maxi(1, int(raw.get("grid_rows", 1)))
			var uv_chk: Dictionary = PngValidator.validate_uv_layout(
				sh_tex, false, cols, rows
			)
			if not bool(uv_chk.get("ok", false)):
				errors.append(
					"Character '%s' sprite_sheet: %s"
					% [String(id), str(uv_chk.get("error", ""))]
				)
			else:
				total_texels[0] += (
					int(sh_res.get("width", 0)) * int(sh_res.get("height", 0))
				)
				var sf := SpriteFrames.new()
				sf.add_animation(&"walk")
				sf.set_animation_speed(&"walk", 8.0)
				sf.set_animation_loop(&"walk", true)
				if not sf.has_animation(&"idle"):
					sf.add_animation(&"idle")
				sf.set_animation_speed(&"idle", 6.0)
				sf.set_animation_loop(&"idle", true)
				var fw: int = int(float(sh_tex.get_width()) / float(cols))
				var fh: int = int(float(sh_tex.get_height()) / float(rows))
				for ry: int in range(rows):
					for cx: int in range(cols):
						var at := AtlasTexture.new()
						at.atlas = sh_tex
						at.region = Rect2(
							float(cx * fw), float(ry * fh), float(fw), float(fh)
						)
						at.filter_clip = true
						sf.add_frame(&"walk", at)
						if ry == 0:
							sf.add_frame(&"idle", at)
				c.custom_sprite_frames = sf
	c.base_max_hp = maxf(1.0, float(raw.get("base_max_hp", 100.0)))
	c.base_attack = maxf(1.0, float(raw.get("base_attack", 12.0)))
	c.base_armor = maxf(0.0, float(raw.get("base_armor", 4.0)))
	c.base_move_speed = clampf(float(raw.get("base_move_speed", 144.0)), 60.0, 400.0)
	c.base_light_radius = clampf(float(raw.get("base_light_radius", 240.0)), 135.0, 600.0)
	c.dash_distance = clampf(float(raw.get("dash_distance", 140.0)), 60.0, 320.0)
	c.dash_duration = clampf(float(raw.get("dash_duration", 0.18)), 0.08, 0.60)
	c.dash_energy_cost = clampf(float(raw.get("dash_energy_cost", 1.0)), 0.25, 3.0)
	c.dash_cooldown_sec = clampf(float(raw.get("dash_cooldown_sec", 0.45)), 0.15, 5.0)
	c.charge_passive_mult = clampf(float(raw.get("charge_passive_mult", 1.2)), 0.25, 5.0)
	c.overload_duration_sec = clampf(float(raw.get("overload_duration_sec", 6.0)), 1.0, 20.0)
	c.overload_atk_spd_mult = clampf(float(raw.get("overload_atk_spd_mult", 1.8)), 1.0, 4.0)
	c.overload_light_mult = clampf(float(raw.get("overload_light_mult", 1.45)), 1.0, 3.0)
	c.innate_weapon_id = StringName(str(raw.get("innate_weapon_id", "w01_firefly_bolt")))
	c.transition_style = StringName(str(raw.get("transition_style", "star_circle")))
	for sm_v: Variant in raw.get("starting_stat_modifiers", []) as Array:
		if typeof(sm_v) == TYPE_DICTIONARY:
			c.starting_stat_modifiers.append((sm_v as Dictionary).duplicate(true))
	return c


static func parse_enemy_tier(raw_tier: Variant) -> EnemyData.Tier:
	if typeof(raw_tier) == TYPE_INT:
		return clampi(int(raw_tier), 0, 4) as EnemyData.Tier
	match str(raw_tier).strip_edges().to_lower():
		"elite":
			return EnemyData.Tier.ELITE
		"mini_boss", "miniboss":
			return EnemyData.Tier.MINI_BOSS
		"boss":
			return EnemyData.Tier.BOSS
		"treasure":
			return EnemyData.Tier.TREASURE
		_:
			return EnemyData.Tier.NORMAL


static func build_enemy_data(
	raw: Dictionary,
	manifest: ModManifest,
	total_texels: Array[int] = []
) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var eid := StringName(str(raw.get("enemy_id", raw.get("id", ""))).strip_edges())
	if eid == &"":
		return {"ok": false, "errors": ["Enemy JSON missing 'enemy_id'."]}

	var e := EnemyData.new()
	e.enemy_id = eid
	e.display_name = str(raw.get("display_name", String(eid)))
	e.tier = parse_enemy_tier(raw.get("tier", "normal"))
	e.max_hp = maxf(1.0, float(raw.get("max_hp", 45.0)))
	e.move_speed = clampf(float(raw.get("move_speed", 68.0)), 0.0, 360.0)
	e.contact_damage = maxf(0.0, float(raw.get("contact_damage", 10.0)))
	e.knockback_resist = clampf(float(raw.get("knockback_resist", 0.0)), 0.0, 1.0)
	e.xp_drops = maxi(0, int(raw.get("xp_drops", 2)))
	e.star_core_drops = maxi(0, int(raw.get("star_core_drops", 1)))
	e.foot_radius = clampf(float(raw.get("foot_radius", 12.0)), 6.0, 48.0)
	e.hurtbox_radius = clampf(float(raw.get("hurtbox_radius", 16.0)), 8.0, 72.0)
	e.hurtbox_height = clampf(float(raw.get("hurtbox_height", 34.0)), 12.0, 128.0)
	e.preferred_stop_distance = maxf(0.0, float(raw.get("preferred_stop_distance", 0.0)))
	e.cast_interval = maxf(0.8, float(raw.get("cast_interval", 4.2)))
	e.trait_phototaxis = bool(raw.get("trait_phototaxis", false))
	e.trait_explosive = bool(raw.get("trait_explosive", false))
	e.trait_front_block = bool(raw.get("trait_front_block", false))
	e.front_block_damage_mult = clampf(
		float(raw.get("front_block_damage_mult", 0.0)), 0.0, 1.0
	)
	e.trait_ranged_caster = bool(raw.get("trait_ranged_caster", false))
	e.orb_cuttable = bool(raw.get("orb_cuttable", true))
	e.trait_thorny_sigil = bool(raw.get("trait_thorny_sigil", false))
	e.trait_flee_treasure = bool(raw.get("trait_flee_treasure", false))
	e.trait_flying = bool(raw.get("trait_flying", false))
	e.is_heavy_shield_roster = bool(raw.get("is_heavy_shield_roster", false))
	e.fixed_ttk_hp = bool(raw.get("fixed_ttk_hp", false))

	e.anim_fps = clampf(float(raw.get("anim_fps", 6.5)), 1.0, 60.0)
	e.idle_fps = clampf(float(raw.get("idle_fps", 6.0)), 1.0, 60.0)
	var sprite_rel: String = str(raw.get("sprite", "")).strip_edges()
	if not sprite_rel.is_empty():
		var sp_res: Dictionary = ModLoader._load_any_png_from_mod(
			manifest.root_dir, sprite_rel
		)
		if not bool(sp_res.get("ok", false)):
			errors.append(
				"Enemy '%s' sprite: %s"
				% [String(eid), str(sp_res.get("error", "invalid PNG"))]
			)
		else:
			var sp_tex: Texture2D = sp_res["texture"] as Texture2D
			var e_cols: int = maxi(1, int(raw.get("grid_cols", 1)))
			var e_rows: int = maxi(1, int(raw.get("grid_rows", 1)))
			var e_uv_chk: Dictionary = PngValidator.validate_uv_layout(
				sp_tex, false, e_cols, e_rows
			)
			if not bool(e_uv_chk.get("ok", false)):
				errors.append(
					"Enemy '%s' sprite: %s"
					% [String(eid), str(e_uv_chk.get("error", "invalid grid"))]
				)
			else:
				if not total_texels.is_empty():
					total_texels[0] += (
						int(sp_res.get("width", 0)) * int(sp_res.get("height", 0))
					)
				if e_cols == 1 and e_rows == 1:
					e.sprite_texture = sp_tex
					e.anim_frames = [sp_tex]
					e.idle_frames = [sp_tex]
				else:
					var efw: int = int(float(sp_tex.get_width()) / float(e_cols))
					var efh: int = int(float(sp_tex.get_height()) / float(e_rows))
					var walk_arr: Array[Texture2D] = []
					var idle_arr: Array[Texture2D] = []
					for ry: int in range(e_rows):
						for cx: int in range(e_cols):
							var at := AtlasTexture.new()
							at.atlas = sp_tex
							at.region = Rect2(
								float(cx * efw), float(ry * efh), float(efw), float(efh)
							)
							at.filter_clip = true
							walk_arr.append(at)
							if ry == 0:
								idle_arr.append(at)
					e.sprite_texture = walk_arr[0]
					e.anim_frames = walk_arr
					e.idle_frames = idle_arr
	elif manifest.icon_48_tex != null:
		e.sprite_texture = manifest.icon_48_tex
		e.anim_frames = [manifest.icon_48_tex]
		e.idle_frames = [manifest.icon_48_tex]

	if raw.has("anim_clips") and typeof(raw["anim_clips"]) == TYPE_DICTIONARY:
		e.anim_spec = AnimSpec.compile_from_dict(raw["anim_clips"] as Dictionary)
	elif raw.has("anim_spec") and typeof(raw["anim_spec"]) == TYPE_DICTIONARY:
		e.anim_spec = AnimSpec.compile_from_dict(raw["anim_spec"] as Dictionary)

	var raw_portrait_rel: String = str(raw.get("portrait", "")).strip_edges()
	if e.tier == EnemyData.Tier.BOSS or not raw_portrait_rel.is_empty():
		e.boss_portrait = resolve_icon_or_manifest_48(
			raw_portrait_rel, manifest, errors, total_texels
		)

	if raw.has("audio") and typeof(raw["audio"]) == TYPE_DICTIONARY:
		var e_adict: Dictionary = (raw["audio"] as Dictionary).duplicate(true)
		if e_adict.has("file") and not str(e_adict["file"]).is_empty():
			var ef_rel: String = str(e_adict["file"])
			var abs_ef: String = manifest.root_dir.path_join(ef_rel)
			if not ModManifest.is_safe_rel_path(ef_rel) or not FileAccess.file_exists(abs_ef):
				errors.append(
					"Enemy '%s' audio file missing or unsafe: %s" % [String(eid), ef_rel]
				)
			else:
				var e_abytes: PackedByteArray = FileAccess.get_file_as_bytes(abs_ef)
				var e_dec: Dictionary = AudioSpec.load_external_audio_bytes(
					e_abytes, ef_rel.get_extension()
				)
				if not bool(e_dec.get("ok", false)):
					errors.append(
						"Enemy '%s' audio decode: %s"
						% [String(eid), str(e_dec.get("error", ""))]
					)
				else:
					e_adict["stream"] = e_dec["stream"]
		var owner_k: StringName = AudioSpec.OWNER_NORMAL_MOB
		if e.tier == EnemyData.Tier.BOSS:
			owner_k = AudioSpec.OWNER_BOSS_PRIORITY
		elif e.tier == EnemyData.Tier.ELITE or e.tier == EnemyData.Tier.MINI_BOSS:
			owner_k = AudioSpec.OWNER_ELITE_SKILL
		var a_chk: Dictionary = AudioSpec.compile_from_dict(e_adict, owner_k)
		if not bool(a_chk.get("ok", false)):
			for ae: Variant in a_chk.get("errors", []) as Array:
				errors.append("Enemy '%s' AudioSpec: %s" % [String(eid), str(ae)])
		else:
			e.audio_spec = a_chk["spec"] as AudioSpec

	if raw.has("phase_locks") and typeof(raw["phase_locks"]) == TYPE_ARRAY:
		var pl := PackedFloat32Array()
		for v_p: Variant in raw["phase_locks"] as Array:
			pl.append(clampf(float(v_p), 0.05, 0.95))
		if not pl.is_empty():
			e.phase_locks = pl

	if raw.has("brain") and typeof(raw["brain"]) == TYPE_DICTIONARY:
		e.brain_spec = (raw["brain"] as Dictionary).duplicate(true)
		if not e.brain_spec.has("phase_locks") and raw.has("phase_locks"):
			e.brain_spec["phase_locks"] = raw["phase_locks"]
		ModLoader._check_enemy_brain_audio_rules(String(eid), e.tier, e.brain_spec, errors)
		e.compiled_brain = BrainCompiler.compile_brain(
			eid, e.brain_spec, e.move_speed, e.tier, false
		)
		e.phase_locks = e.compiled_brain.phase_locks
		for w_str: String in e.compiled_brain.compile_warnings:
			warnings.append("%s: %s" % [String(eid), w_str])

	return {"ok": errors.is_empty(), "enemy": e, "errors": errors, "warnings": warnings}


static func build_region_data(
	raw: Dictionary,
	manifest: ModManifest,
	errors: Array[String],
	total_texels: Array[int]
) -> RegionData:
	var id := StringName(str(raw.get("region_id", raw.get("id", ""))).strip_edges())
	if id == &"":
		errors.append("Region entry missing required 'region_id'.")
		return null
	var r := RegionData.new()
	r.region_id = id
	r.roman_numeral = str(raw.get("roman_numeral", "★"))
	r.display_name = str(raw.get("display_name", String(id)))
	r.subtitle = str(raw.get("subtitle", manifest.display_name))
	r.required_bounty_rank = clampi(int(raw.get("required_bounty_rank", 10)), 0, 10)
	r.prerequisite_region_id = StringName(str(raw.get("prerequisite_region_id", "")))
	r.unlock_hint = str(raw.get("unlock_hint", ""))
	var base_reg: RegionData = ContentRegistry.get_region(&"wisteria_shallows")
	var default_stage: String = "res://stages/wisteria_shallows/wisteria_shallows.tscn"
	var req_stage: String = str(raw.get("stage_scene_path", default_stage)).strip_edges()
	r.stage_scene_path = (
		req_stage if req_stage in ModLoader.ALLOWED_STAGE_SCENES else default_stage
	)
	if base_reg != null:
		r.vista_texture = base_reg.vista_texture
	if raw.has("vista_png") and not str(raw["vista_png"]).is_empty():
		var v_res: Dictionary = ModLoader._load_any_png_from_mod(
			manifest.root_dir, str(raw["vista_png"])
		)
		if not bool(v_res.get("ok", false)):
			errors.append(
				"Region '%s' vista_png: %s"
				% [String(id), str(v_res.get("error", "invalid PNG"))]
			)
		else:
			r.vista_texture = v_res["texture"] as Texture2D
			total_texels[0] += int(v_res.get("width", 0)) * int(v_res.get("height", 0))
	r.boss_icon_id = StringName(str(raw.get("boss_icon_id", "haishi")))
	r.boss_name = str(raw.get("boss_name", "深渊领主"))
	r.boss_hint = str(raw.get("boss_hint", "倒计时剩余 02:00 降临"))
	r.trait_icon_id = StringName(str(raw.get("trait_icon_id", "lantern")))
	r.trait_title = str(raw.get("trait_title", "异域星火"))
	r.trait_desc = str(raw.get("trait_desc", ""))
	if raw.has("ambient_night_color"):
		r.ambient_night_color = WeaponSpec._parse_color(
			raw["ambient_night_color"], r.ambient_night_color
		)
	r.normal_pool = to_string_name_array(raw.get("normal_pool", []))
	r.elite_pool = to_string_name_array(raw.get("elite_pool", []))
	r.miniboss_id = StringName(str(raw.get("miniboss_id", "")))
	r.boss_id = StringName(str(raw.get("boss_id", "")))
	for sh_v: Variant in raw.get("shrine_hooks", []) as Array:
		if typeof(sh_v) == TYPE_DICTIONARY:
			r.shrine_hooks.append((sh_v as Dictionary).duplicate(true))
	return r


static func apply_targeted_patch(
	patch: Dictionary,
	mod_id: StringName,
	field_owners: Dictionary = {},
	conflicts: Array[Dictionary] = [],
	warnings: Array[String] = [],
	override_visual_spec: VisualSpec = null
) -> void:
	var kind := StringName(str(patch.get("target_kind", "")).strip_edges())
	var tid := StringName(str(patch.get("target_id", "")).strip_edges())
	var changes_v: Variant = patch.get("changes", {})
	if kind == &"" or tid == &"" or typeof(changes_v) != TYPE_DICTIONARY:
		return
	var changes: Dictionary = changes_v as Dictionary
	for fk_v: Variant in changes.keys():
		ModLoader._record_owner_or_conflict(
			field_owners, kind, tid, str(fk_v), mod_id, conflicts, warnings
		)

	match kind:
		&"weapon":
			var w: WeaponData = ContentRegistry.get_weapon(tid)
			if w == null:
				return
			var prev_vspec: VisualSpec = (
				w.compiled_spec.visual_spec if w.compiled_spec != null else null
			)
			var prev_aspec: AudioSpec = (
				w.compiled_spec.audio_spec if w.compiled_spec != null else null
			)
			if changes.has("base_damage_mult"):
				w.base_damage_mult = maxf(0.05, float(changes["base_damage_mult"]))
			if changes.has("damage_mult_per_level"):
				w.damage_mult_per_level = maxf(0.0, float(changes["damage_mult_per_level"]))
			if changes.has("base_cooldown"):
				w.base_cooldown = maxf(
					WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC, float(changes["base_cooldown"])
				)
			if changes.has("cooldown_reduction_per_level"):
				w.cooldown_reduction_per_level = maxf(
					0.0, float(changes["cooldown_reduction_per_level"])
				)
			if changes.has("base_projectiles"):
				w.base_projectiles = maxi(1, int(changes["base_projectiles"]))
			if changes.has("projectile_speed"):
				w.projectile_speed = maxf(0.0, float(changes["projectile_speed"]))
			if changes.has("base_pierce"):
				w.base_pierce = maxi(0, int(changes["base_pierce"]))
			if changes.has("base_range"):
				w.base_range = maxf(32.0, float(changes["base_range"]))
			if changes.has("base_radius"):
				w.base_radius = maxf(6.0, float(changes["base_radius"]))
			if changes.has("proc_coeff"):
				w.proc_coeff = clampf(float(changes["proc_coeff"]), 0.0, 2.0)
			if changes.has("add_open_tags"):
				for nt: StringName in to_string_name_array(changes["add_open_tags"]):
					if not w.open_tags.has(nt):
						w.open_tags.append(nt)
			for ck: Variant in changes.keys():
				w.custom_spec[ck] = changes[ck]
			w.compiled_spec = WeaponSpec.compile_from_config(w.custom_spec)
			w.compiled_spec.visual_spec = (
				override_visual_spec if override_visual_spec != null else prev_vspec
			)
			w.compiled_spec.audio_spec = prev_aspec
			w.invalidate_tag_cache()
			ContentRegistry.mark_targeted_alteration(&"weapon", tid, mod_id)

		&"wick":
			var wk: WickData = ContentRegistry.get_wick(tid)
			if wk == null:
				return
			if changes.has("max_level"):
				wk.max_level = clampi(int(changes["max_level"]), 1, 10)
			if changes.has("attack_pct_per_lvl"):
				wk.attack_pct_per_lvl = float(changes["attack_pct_per_lvl"])
			if changes.has("crit_chance_per_lvl"):
				wk.crit_chance_per_lvl = float(changes["crit_chance_per_lvl"])
			if changes.has("crit_damage_per_lvl"):
				wk.crit_damage_per_lvl = float(changes["crit_damage_per_lvl"])
			ContentRegistry.mark_targeted_alteration(&"wick", tid, mod_id)

		&"ace":
			var ace: AceSealData = ContentRegistry.get_ace(tid)
			if ace == null:
				return
			if changes.has("min_level"):
				ace.min_level = maxi(1, int(changes["min_level"]))
			if changes.has("delta_summary"):
				ace.delta_summary = str(changes["delta_summary"])
			ContentRegistry.mark_targeted_alteration(&"ace", tid, mod_id)

		&"enemy":
			var e: EnemyData = ContentRegistry.get_enemy(tid)
			if e == null:
				return
			if changes.has("max_hp"):
				e.max_hp = maxf(1.0, float(changes["max_hp"]))
			if changes.has("move_speed"):
				e.move_speed = clampf(float(changes["move_speed"]), 0.0, 360.0)
			if changes.has("contact_damage"):
				e.contact_damage = maxf(0.0, float(changes["contact_damage"]))
			if changes.has("brain") and typeof(changes["brain"]) == TYPE_DICTIONARY:
				e.brain_spec = (changes["brain"] as Dictionary).duplicate(true)
				e.compiled_brain = BrainCompiler.compile_brain(
					e.enemy_id, e.brain_spec, e.move_speed, e.tier, false
				)
				e.phase_locks = e.compiled_brain.phase_locks
			ContentRegistry.mark_targeted_alteration(&"enemy", tid, mod_id)

		&"region":
			var reg: RegionData = ContentRegistry.get_region(tid)
			if reg == null:
				return
			if changes.has("boss_id"):
				reg.boss_id = StringName(str(changes["boss_id"]))
			ContentRegistry.mark_targeted_alteration(&"region", tid, mod_id)
