class_name ContentRegistry
extends RefCounted
## Single unified registration & provenance source for all official and Mod entities:
## Weapons, Passives (Wicks), Ace Seals, Tempered Marrows, Meta Enchants, Characters,
## Enemies/Bosses, Regions/Stages, and Cross-Mod Awakening Recipes.
##
## Provenance Contract (Charter #6):
## - VANILLA (0): unmodified official content
## - MOD_ADDED (1): content added by a Mod (`source_mod_id != &""`)
## - MOD_ALTERED (2): O(1) load-time static flag set ONLY by `override_def(id)`,
##   `replace_asset(id)`, or `register_targeted_hook(target_id)` — global StatBlock
##   modifiers NEVER taint vanilla skills with `MOD_ALTERED`.

enum Provenance {
	VANILLA = 0,
	MOD_ADDED = 1,
	MOD_ALTERED = 2,
}

static var _initialized: bool = false
static var _weapons: Dictionary = {}
static var _weapon_order: Array[StringName] = []
static var _wicks: Dictionary = {}
static var _wick_order: Array[StringName] = []
static var _aces: Dictionary = {}
static var _ace_order: Array[StringName] = []
static var _marrows: Dictionary = {}
static var _marrow_order: Array[StringName] = []
static var _meta_upgrades: Dictionary = {}
static var _meta_upgrade_order: Array[StringName] = []
static var _characters: Dictionary = {}
static var _character_order: Array[StringName] = []
static var _enemies: Dictionary = {}
static var _enemy_order: Array[StringName] = []
static var _regions: Dictionary = {}
static var _region_order: Array[StringName] = []
static var _awakening_recipes: Array[Dictionary] = []

static var _provenance_by_key: Dictionary = {}
static var _source_mod_by_key: Dictionary = {}
static var _altered_by_mods: Dictionary = {}
static var _official_ids_by_kind: Dictionary = {}
static var _active_mod_summaries: Array[Dictionary] = []
static var _mod_badge_16_by_id: Dictionary = {}
static var _mod_icon_48_by_id: Dictionary = {}
static var _mod_display_name_by_id: Dictionary = {}


static func _make_prov_key(kind: StringName, item_id: StringName) -> String:
	return String(kind) + "::" + String(item_id)


static func reset_all() -> void:
	_initialized = false
	_weapons.clear()
	_weapon_order.clear()
	_wicks.clear()
	_wick_order.clear()
	_aces.clear()
	_ace_order.clear()
	_marrows.clear()
	_marrow_order.clear()
	_meta_upgrades.clear()
	_meta_upgrade_order.clear()
	_characters.clear()
	_character_order.clear()
	_enemies.clear()
	_enemy_order.clear()
	_regions.clear()
	_region_order.clear()
	_awakening_recipes.clear()
	_provenance_by_key.clear()
	_source_mod_by_key.clear()
	_altered_by_mods.clear()
	_official_ids_by_kind.clear()
	_active_mod_summaries.clear()
	_mod_badge_16_by_id.clear()
	_mod_icon_48_by_id.clear()
	_mod_display_name_by_id.clear()


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	TagRegistry.ensure_initialized()
	StatRegistry.ensure_initialized()
	StatusRegistry.ensure_initialized()
	_register_official_meta_upgrades()
	_register_official_marrows()


static func _set_provenance_initial(
	kind: StringName, item_id: StringName, source_mod_id: StringName
) -> void:
	var pk: String = _make_prov_key(kind, item_id)
	if source_mod_id == &"":
		_provenance_by_key[pk] = Provenance.VANILLA
		_source_mod_by_key[pk] = &""
		if not _official_ids_by_kind.has(kind):
			_official_ids_by_kind[kind] = {}
		(_official_ids_by_kind[kind] as Dictionary)[item_id] = true
	else:
		if _provenance_by_key.has(pk) and int(_provenance_by_key[pk]) == Provenance.VANILLA:
			mark_targeted_alteration(kind, item_id, source_mod_id)
		else:
			_provenance_by_key[pk] = Provenance.MOD_ADDED
			_source_mod_by_key[pk] = source_mod_id


static func is_official_id(kind: StringName, item_id: StringName) -> bool:
	ensure_initialized()
	if item_id == &"":
		return false
	if not _official_ids_by_kind.has(kind):
		return false
	return (_official_ids_by_kind[kind] as Dictionary).has(item_id)


static func get_official_ids_by_kind() -> Dictionary:
	ensure_initialized()
	var out: Dictionary = {}
	for k_v: Variant in _official_ids_by_kind.keys():
		var k_s: String = String(k_v as StringName)
		var arr: Array[String] = []
		var d: Dictionary = _official_ids_by_kind[k_v] as Dictionary
		for id_v: Variant in d.keys():
			arr.append(String(id_v as StringName))
		arr.sort()
		out[k_s] = arr
	return out


static func mark_targeted_alteration(
	kind: StringName, target_id: StringName, mod_id: StringName
) -> void:
	## Static load-time O(1) mark for `override_def(id)`, `replace_asset(id)`, or targeted
	## hook/modifier.
	if mod_id == &"" or target_id == &"":
		return
	var pk: String = _make_prov_key(kind, target_id)
	var cur: int = int(_provenance_by_key.get(pk, Provenance.VANILLA))
	if cur == Provenance.VANILLA:
		_provenance_by_key[pk] = Provenance.MOD_ALTERED
	if not _altered_by_mods.has(pk):
		_altered_by_mods[pk] = []
	var mod_list: Array = _altered_by_mods[pk] as Array
	if not mod_list.has(mod_id):
		mod_list.append(mod_id)


static func get_provenance(kind: StringName, item_id: StringName) -> int:
	ensure_initialized()
	var pk: String = _make_prov_key(kind, item_id)
	return int(_provenance_by_key.get(pk, Provenance.VANILLA))


static func get_source_mod_id(kind: StringName, item_id: StringName) -> StringName:
	ensure_initialized()
	var pk: String = _make_prov_key(kind, item_id)
	var direct: StringName = _source_mod_by_key.get(pk, &"") as StringName
	if direct != &"":
		return direct
	if _altered_by_mods.has(pk):
		var mods: Array = _altered_by_mods[pk] as Array
		if not mods.is_empty():
			return mods[0] as StringName
	return &""


static func get_altering_mods(kind: StringName, item_id: StringName) -> Array[StringName]:
	ensure_initialized()
	var pk: String = _make_prov_key(kind, item_id)
	var out: Array[StringName] = []
	if _altered_by_mods.has(pk):
		for m: Variant in _altered_by_mods[pk] as Array:
			out.append(m as StringName)
	return out


static func register_active_mod_summary(
	mod_id: StringName, display_name: String, rule_summary: String
) -> void:
	for ex: Dictionary in _active_mod_summaries:
		if (ex["mod_id"] as StringName) == mod_id:
			ex["display_name"] = display_name
			ex["rule_summary"] = rule_summary
			return
	_active_mod_summaries.append({
		"mod_id": mod_id,
		"display_name": display_name,
		"rule_summary": rule_summary,
	})


static func get_active_mod_summaries() -> Array[Dictionary]:
	return _active_mod_summaries


static func has_any_active_mods() -> bool:
	return not _active_mod_summaries.is_empty()


static func register_mod_manifest_icons(
	mod_id: StringName,
	badge_16_tex: Texture2D,
	icon_48_tex: Texture2D,
	display_name: String = ""
) -> void:
	if mod_id == &"":
		return
	if badge_16_tex != null:
		_mod_badge_16_by_id[mod_id] = badge_16_tex
	if icon_48_tex != null:
		_mod_icon_48_by_id[mod_id] = icon_48_tex
	if not display_name.is_empty():
		_mod_display_name_by_id[mod_id] = display_name


static func get_mod_badge_texture(mod_id: StringName) -> Texture2D:
	return _mod_badge_16_by_id.get(mod_id) as Texture2D


static func get_mod_icon_48_texture(mod_id: StringName) -> Texture2D:
	return _mod_icon_48_by_id.get(mod_id) as Texture2D


static func get_mod_display_name(mod_id: StringName) -> String:
	if _mod_display_name_by_id.has(mod_id):
		return str(_mod_display_name_by_id[mod_id])
	for entry: Dictionary in _active_mod_summaries:
		if (entry["mod_id"] as StringName) == mod_id:
			return str(entry.get("display_name", String(mod_id)))
	return String(mod_id)


static func format_provenance_tooltip_line(kind: StringName, item_id: StringName) -> String:
	var prov: int = get_provenance(kind, item_id)
	if prov == Provenance.MOD_ADDED:
		var src_mod: StringName = get_source_mod_id(kind, item_id)
		return "模组新增：%s" % get_mod_display_name(src_mod)
	if prov == Provenance.MOD_ALTERED:
		var mods: Array[StringName] = get_altering_mods(kind, item_id)
		var names := PackedStringArray()
		for m: StringName in mods:
			names.append(get_mod_display_name(m))
		return "模组改动：%s" % ("、".join(names) if not names.is_empty() else "已修改")
	return ""


static func register_weapon(wdata: WeaponData, source_mod_id: StringName = &"") -> void:
	if wdata == null or wdata.weapon_id == &"":
		return
	ensure_initialized()
	var wid: StringName = wdata.weapon_id
	var is_override: bool = _weapons.has(wid)
	_weapons[wid] = wdata
	if not _weapon_order.has(wid):
		_weapon_order.append(wid)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"weapon", wid, source_mod_id)
	else:
		_set_provenance_initial(&"weapon", wid, source_mod_id)


static func get_weapon(weapon_id: StringName) -> WeaponData:
	ensure_initialized()
	return _weapons.get(weapon_id) as WeaponData


static func get_all_weapons() -> Array[WeaponData]:
	ensure_initialized()
	var out: Array[WeaponData] = []
	for wid: StringName in _weapon_order:
		var w: WeaponData = _weapons.get(wid) as WeaponData
		if w != null:
			out.append(w)
	return out


static func weapon_has_tag(weapon_id: StringName, tag: StringName, awakened: bool = false) -> bool:
	var w: WeaponData = get_weapon(weapon_id)
	if w == null:
		return false
	return w.has_open_tag(tag, awakened)


static func register_wick(wick: WickData, source_mod_id: StringName = &"") -> void:
	if wick == null or wick.wick_id == &"":
		return
	ensure_initialized()
	var id: StringName = wick.wick_id
	var is_override: bool = _wicks.has(id)
	_wicks[id] = wick
	if not _wick_order.has(id):
		_wick_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"wick", id, source_mod_id)
	else:
		_set_provenance_initial(&"wick", id, source_mod_id)


static func get_wick(wick_id: StringName) -> WickData:
	ensure_initialized()
	return _wicks.get(wick_id) as WickData


static func get_all_wicks() -> Array[WickData]:
	ensure_initialized()
	var out: Array[WickData] = []
	for id: StringName in _wick_order:
		var wk: WickData = _wicks.get(id) as WickData
		if wk != null:
			out.append(wk)
	return out


static func register_ace(ace: AceSealData, source_mod_id: StringName = &"") -> void:
	if ace == null or ace.ace_id == &"":
		return
	ensure_initialized()
	var id: StringName = ace.ace_id
	var is_override: bool = _aces.has(id)
	_aces[id] = ace
	if not _ace_order.has(id):
		_ace_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"ace", id, source_mod_id)
	else:
		_set_provenance_initial(&"ace", id, source_mod_id)


static func get_ace(ace_id: StringName) -> AceSealData:
	ensure_initialized()
	return _aces.get(ace_id) as AceSealData


static func get_all_aces() -> Array[AceSealData]:
	ensure_initialized()
	var out: Array[AceSealData] = []
	for id: StringName in _ace_order:
		var a: AceSealData = _aces.get(id) as AceSealData
		if a != null:
			out.append(a)
	return out


static func register_marrow(marrow: MarrowData, source_mod_id: StringName = &"") -> void:
	if marrow == null or marrow.marrow_id == &"":
		return
	ensure_initialized()
	var id: StringName = marrow.marrow_id
	var is_override: bool = _marrows.has(id)
	_marrows[id] = marrow
	if not _marrow_order.has(id):
		_marrow_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"marrow", id, source_mod_id)
	else:
		_set_provenance_initial(&"marrow", id, source_mod_id)


static func get_marrow(marrow_id: StringName) -> MarrowData:
	ensure_initialized()
	return _marrows.get(marrow_id) as MarrowData


static func get_all_marrows() -> Array[MarrowData]:
	ensure_initialized()
	var out: Array[MarrowData] = []
	for id: StringName in _marrow_order:
		var m: MarrowData = _marrows.get(id) as MarrowData
		if m != null:
			out.append(m)
	return out


static func register_character(cdata: CharacterData, source_mod_id: StringName = &"") -> void:
	if cdata == null or cdata.character_id == &"":
		return
	ensure_initialized()
	var id: StringName = cdata.character_id
	var is_override: bool = _characters.has(id)
	_characters[id] = cdata
	if not _character_order.has(id):
		_character_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"character", id, source_mod_id)
	else:
		_set_provenance_initial(&"character", id, source_mod_id)


static func get_character(character_id: StringName) -> CharacterData:
	ensure_initialized()
	return _characters.get(character_id) as CharacterData


static func get_all_characters() -> Array[CharacterData]:
	ensure_initialized()
	var out: Array[CharacterData] = []
	for id: StringName in _character_order:
		var c: CharacterData = _characters.get(id) as CharacterData
		if c != null:
			out.append(c)
	return out


static func get_playable_characters() -> Array[CharacterData]:
	ensure_initialized()
	var out: Array[CharacterData] = []
	for id: StringName in _character_order:
		var c: CharacterData = _characters.get(id) as CharacterData
		if c != null and c.is_playable:
			out.append(c)
	return out


static func register_enemy(edata: EnemyData, source_mod_id: StringName = &"") -> void:
	if edata == null or edata.enemy_id == &"":
		return
	ensure_initialized()
	var id: StringName = edata.enemy_id
	var is_override: bool = _enemies.has(id)
	_enemies[id] = edata
	if not _enemy_order.has(id):
		_enemy_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"enemy", id, source_mod_id)
	else:
		_set_provenance_initial(&"enemy", id, source_mod_id)


static func get_enemy(enemy_id: StringName) -> EnemyData:
	ensure_initialized()
	return _enemies.get(enemy_id) as EnemyData


static func get_all_enemies() -> Array[EnemyData]:
	ensure_initialized()
	var out: Array[EnemyData] = []
	for id: StringName in _enemy_order:
		var e: EnemyData = _enemies.get(id) as EnemyData
		if e != null:
			out.append(e)
	return out


static func register_region(rdata: RegionData, source_mod_id: StringName = &"") -> void:
	if rdata == null or rdata.region_id == &"":
		return
	ensure_initialized()
	var id: StringName = rdata.region_id
	var is_override: bool = _regions.has(id)
	_regions[id] = rdata
	if not _region_order.has(id):
		_region_order.append(id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"region", id, source_mod_id)
	else:
		_set_provenance_initial(&"region", id, source_mod_id)


static func get_region(region_id: StringName) -> RegionData:
	ensure_initialized()
	return _regions.get(region_id) as RegionData


static func get_all_regions() -> Array[RegionData]:
	ensure_initialized()
	var out: Array[RegionData] = []
	for id: StringName in _region_order:
		var r: RegionData = _regions.get(id) as RegionData
		if r != null:
			out.append(r)
	return out


static func inject_region_enemies(
	region_id: StringName,
	normals: Array[StringName],
	elites: Array[StringName],
	override_miniboss: StringName = &"",
	override_boss: StringName = &"",
	source_mod_id: StringName = &""
) -> bool:
	var r: RegionData = get_region(region_id)
	if r == null:
		return false
	for nid: StringName in normals:
		if nid != &"" and not r.normal_pool.has(nid):
			r.normal_pool.append(nid)
	for eid: StringName in elites:
		if eid != &"" and not r.elite_pool.has(eid):
			r.elite_pool.append(eid)
	if override_miniboss != &"":
		r.miniboss_id = override_miniboss
	if override_boss != &"":
		r.boss_id = override_boss
	if source_mod_id != &"":
		mark_targeted_alteration(&"region", region_id, source_mod_id)
	return true


static func register_meta_upgrade(
	upgrade_id: StringName, spec: Dictionary, source_mod_id: StringName = &""
) -> void:
	if upgrade_id == &"":
		return
	ensure_initialized()
	var copy: Dictionary = spec.duplicate(true)
	copy["id"] = upgrade_id
	copy["max_lvl"] = clampi(int(copy.get("max_lvl", 5)), 1, 20)
	copy["is_official"] = DraftEconomyBalance.META_ENCHANTS.has(String(upgrade_id))
	var desc_txt: String = str(copy.get("desc", "")).strip_edges()
	if desc_txt.is_empty():
		desc_txt = format_auto_meta_desc(copy)
	copy["desc"] = desc_txt
	var is_override: bool = _meta_upgrades.has(upgrade_id)
	_meta_upgrades[upgrade_id] = copy
	if not _meta_upgrade_order.has(upgrade_id):
		_meta_upgrade_order.append(upgrade_id)
	if is_override and source_mod_id != &"":
		mark_targeted_alteration(&"meta_upgrade", upgrade_id, source_mod_id)
	else:
		_set_provenance_initial(&"meta_upgrade", upgrade_id, source_mod_id)


static func format_auto_meta_desc(spec: Dictionary) -> String:
	## Auto-generates <= 24-char concise fallback summary when Mod `MetaUpgradeDef.desc` is empty.
	var stat_id: String = str(spec.get("stat_id", "attack"))
	var per_lvl: float = float(spec.get("per_lvl", 0.0))
	var max_l: int = clampi(int(spec.get("max_lvl", 5)), 1, 20)
	var sdef: Dictionary = StatRegistry.get_stat_def(StringName(stat_id))
	var label: String = str(sdef.get("label", stat_id))
	var op_raw: Variant = spec.get("op", StatRegistry.StageOp.ADD_PCT)
	var op_code: int = StatBlock.parse_modifier_op(op_raw)
	var flat_stats: Array[String] = ["max_hp", "max_shield", "attack_flat", "armor", "hp_regen"]
	var is_pct: bool = false
	if op_code == StatRegistry.StageOp.FLAT:
		is_pct = stat_id in [
			"crit_chance", "crit_damage", "dodge", "cdr", "attack_speed", "skill_area", "duration_mult"
		]
	else:
		is_pct = not bool(sdef.get("is_int", false)) and stat_id not in flat_stats
	var sign_prefix: String = "+" if per_lvl >= 0.0 else "-"
	var abs_v: float = absf(per_lvl)
	var step_str: String = (
		"%s%.1f%%" % [sign_prefix, abs_v * 100.0]
		if is_pct
		else "%s%s" % [sign_prefix, str(snappedf(abs_v, 0.01))]
	)
	var text: String = "每级%s%s(满%d级)" % [label, step_str, max_l]
	if text.length() > 24:
		text = text.substr(0, 24)
	return text


static func get_meta_upgrade(upgrade_id: StringName) -> Dictionary:
	ensure_initialized()
	return _meta_upgrades.get(upgrade_id, {}) as Dictionary


static func get_official_meta_upgrades() -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for id: StringName in _meta_upgrade_order:
		var d: Dictionary = _meta_upgrades.get(id, {}) as Dictionary
		if bool(d.get("is_official", false)):
			out.append(d)
	return out


static func get_mod_meta_upgrades() -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for id: StringName in _meta_upgrade_order:
		var d: Dictionary = _meta_upgrades.get(id, {}) as Dictionary
		if not d.is_empty() and not bool(d.get("is_official", false)):
			out.append(d)
	return out


static func get_all_meta_upgrades() -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for id: StringName in _meta_upgrade_order:
		var d: Dictionary = _meta_upgrades.get(id, {}) as Dictionary
		if not d.is_empty():
			out.append(d)
	return out


static func register_awakening_recipe(recipe: Dictionary, source_mod_id: StringName = &"") -> void:
	ensure_initialized()
	var copy: Dictionary = recipe.duplicate(true)
	copy["source_mod_id"] = source_mod_id
	_awakening_recipes.append(copy)
	var target_wid: StringName = StringName(str(copy.get("weapon_id", "")))
	if target_wid != &"" and source_mod_id != &"":
		mark_targeted_alteration(&"weapon", target_wid, source_mod_id)


static func get_awakening_recipes_for(weapon_id: StringName) -> Array[Dictionary]:
	ensure_initialized()
	var out: Array[Dictionary] = []
	for r: Dictionary in _awakening_recipes:
		if StringName(str(r.get("weapon_id", ""))) == weapon_id:
			out.append(r)
	return out


static func _register_official_meta_upgrades() -> void:
	var stat_map: Dictionary = {
		"star_hp": &"max_hp",
		"star_shield": &"max_shield",
		"star_speed": &"move_speed",
		"star_regen": &"hp_regen",
		"star_attack": &"attack",
		"star_atk_spd": &"attack_speed",
		"star_crit": &"crit_chance",
		"star_area": &"skill_area",
		"star_charge": &"charge_rate",
		"star_pickup": &"pickup_radius",
		"star_def": &"armor",
		"star_crit_dmg": &"crit_damage",
		"star_reroll": &"rerolls",
		"star_ban": &"banishes",
		"star_xp": &"shard_xp_mult",
		"star_revive": &"lethal_guard",
	}
	var ordered_ids: Array[String] = [
		"star_hp", "star_shield", "star_speed", "star_regen",
		"star_attack", "star_atk_spd", "star_crit", "star_area",
		"star_charge", "star_pickup", "star_def", "star_crit_dmg",
		"star_reroll", "star_ban", "star_xp", "star_revive",
	]
	for raw_id: String in ordered_ids:
		if not DraftEconomyBalance.META_ENCHANTS.has(raw_id):
			continue
		var cfg: Dictionary = (DraftEconomyBalance.META_ENCHANTS[raw_id] as Dictionary).duplicate(true)
		cfg["stat_id"] = stat_map.get(raw_id, &"attack")
		register_meta_upgrade(StringName(raw_id), cfg, &"")


static func _register_official_marrows() -> void:
	var paths: Array[String] = [
		"res://upgrades/marrows/m01_frost_dew.tres",
		"res://upgrades/marrows/m02_bell_crack.tres",
		"res://upgrades/marrows/m03_crimson_resin.tres",
		"res://upgrades/marrows/m04_cold_amber.tres",
		"res://upgrades/marrows/m05_thunder_arc.tres",
	]
	for p: String in paths:
		var m: MarrowData = load(p) as MarrowData
		if m != null:
			register_marrow(m, &"")
