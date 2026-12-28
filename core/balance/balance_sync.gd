class_name BalanceSync
extends RefCounted
## 启动期单一真相源同步器：将 core/balance/*.gd 的集中数值表灌入预加载的 .tres Resource 单例。
## 保证 .tres 负责美术/动画/图标/文案资产，而所有战斗数值始终以 core/balance/*.gd 为唯一权威源。

const CHARACTER_PATHS: Array[String] = [
	"res://entities/player/yao_data.tres",
	"res://entities/player/wuzhong_data.tres",
	"res://entities/player/shuoxing_data.tres",
	"res://entities/player/aland_data.tres",
	"res://entities/player/klo_data.tres",
	"res://entities/player/beryl_data.tres",
]

const REGION_PATHS: Array[String] = [
	"res://stages/regions/r01_wisteria_shallows.tres",
	"res://stages/regions/r02_wreckmist_bay.tres",
	"res://stages/regions/r03_sol_crater.tres",
	"res://stages/regions/r1b_withered_saltmarsh.tres",
	"res://stages/regions/r1c_ruined_beacon_cliff.tres",
	"res://stages/regions/r2b_whalebone_oilpool.tres",
	"res://stages/regions/r2c_mute_bell_sunken_city.tres",
	"res://stages/regions/r3b_mirror_frost_gallery.tres",
	"res://stages/regions/r3c_council_siphon_ruins.tres",
]

const OFFICIAL_REGION_POOLS: Dictionary = {
	"wisteria_shallows": {
		"normal_pool": [
			&"hydra_polyp", &"phosphor_moth", &"hermit_crab", &"wisteria_vineworm",
			&"shadow_mudskipper", &"shard_jelly", &"oil_roach", &"twin_conch",
			&"frost_bat", &"stone_turtle",
		],
		"elite_pool": [
			&"bell_ringer", &"rust_guard", &"maelstrom_wisp",
			&"wisteria_weaver", &"pyro_moth_matron", &"tide_eye_scout",
		],
		"miniboss_id": &"pearl_clam",
		"boss_id": &"haishi_boss",
	},
	"wreckmist_bay": {
		"normal_pool": [
			&"drown_jelly", &"ink_raven", &"anchor_drowned", &"shipworm_swarm",
			&"oil_dolphin", &"mast_puppet", &"foghorn_conch", &"current_eel",
			&"greed_barnacle", &"oar_wraith",
		],
		"elite_pool": [
			&"ferryman_ghost", &"cannon_crab", &"winch_guard",
			&"lantern_wisp_spirit", &"oil_devourer",
		],
		"miniboss_id": &"siren_bone",
		"boss_id": &"greed_galleon",
	},
	"sol_crater": {
		"normal_pool": [
			&"chrono_beetle", &"etch_ant", &"rewind_raven", &"mirror_sprite",
			&"ember_hound", &"chain_wyrm", &"faceless_thrall", &"star_parasite",
			&"obsidian_roller", &"hollow_sentinel",
		],
		"elite_pool": [
			&"shadow_tailor", &"prism_warden", &"chained_cerberus",
			&"hourglass_mage", &"chain_colossus",
		],
		"miniboss_id": &"thirteenth_ringer",
		"boss_id": &"dying_sun_jailer",
	},
	"withered_saltmarsh": {
		"normal_pool": [&"hydra_polyp", &"wisteria_vineworm", &"shadow_mudskipper", &"shard_jelly", &"stone_turtle", &"hermit_crab"],
		"elite_pool": [&"wisteria_weaver", &"rust_guard", &"maelstrom_wisp"],
		"miniboss_id": &"pearl_clam",
		"boss_id": &"salt_rot_matron",
	},
	"ruined_beacon_cliff": {
		"normal_pool": [&"phosphor_moth", &"frost_bat", &"twin_conch", &"hydra_polyp", &"oil_roach", &"hermit_crab"],
		"elite_pool": [&"bell_ringer", &"tide_eye_scout", &"pyro_moth_matron"],
		"miniboss_id": &"pearl_clam",
		"boss_id": &"broken_beacon_warden",
	},
	"whalebone_oilpool": {
		"normal_pool": [&"oil_dolphin", &"drown_jelly", &"anchor_drowned", &"shipworm_swarm", &"greed_barnacle", &"oar_wraith"],
		"elite_pool": [&"oil_devourer", &"cannon_crab", &"winch_guard"],
		"miniboss_id": &"siren_bone",
		"boss_id": &"whalebone_abyssal",
	},
	"mute_bell_sunken_city": {
		"normal_pool": [&"foghorn_conch", &"current_eel", &"ink_raven", &"mast_puppet", &"drown_jelly", &"oar_wraith"],
		"elite_pool": [&"ferryman_ghost", &"lantern_wisp_spirit", &"winch_guard"],
		"miniboss_id": &"siren_bone",
		"boss_id": &"silent_archbell",
	},
	"mirror_frost_gallery": {
		"normal_pool": [&"mirror_sprite", &"rewind_raven", &"chrono_beetle", &"obsidian_roller", &"star_parasite", &"hollow_sentinel"],
		"elite_pool": [&"prism_warden", &"hourglass_mage", &"shadow_tailor"],
		"miniboss_id": &"thirteenth_ringer",
		"boss_id": &"myriad_prism_doll",
	},
	"council_siphon_ruins": {
		"normal_pool": [&"ember_hound", &"chain_wyrm", &"etch_ant", &"faceless_thrall", &"obsidian_roller", &"hollow_sentinel"],
		"elite_pool": [&"chain_colossus", &"chained_cerberus", &"prism_warden"],
		"miniboss_id": &"thirteenth_ringer",
		"boss_id": &"senate_siphon_colossus",
	},
}

const WEAPON_PATHS: Array[String] = [
	"res://weapons/data/w01_firefly_bolt.tres",
	"res://weapons/data/w02_star_scatter.tres",
	"res://weapons/data/w03_meteor_rain.tres",
	"res://weapons/data/w04_soul_butterfly.tres",
	"res://weapons/data/w05_thunder_spire.tres",
	"res://weapons/data/w06_orbit_fire.tres",
	"res://weapons/data/w07_lamp_post.tres",
	"res://weapons/data/w08_star_oil_flask.tres",
	"res://weapons/data/w09_hearth_pulse.tres",
	"res://weapons/data/w10_molten_mine.tres",
	"res://weapons/data/w11_star_prism.tres",
	"res://weapons/data/w12_boomerang_star.tres",
	"res://weapons/data/w13_timesand_saw.tres",
	"res://weapons/data/w14_star_swords.tres",
	"res://weapons/data/w15_echo_bell.tres",
	"res://weapons/data/w16_tidebreaker_halberd.tres",
	"res://weapons/data/w17_tidal_harpoon.tres",
	"res://weapons/data/w18_beacon_drone.tres",
]

const WICK_PATHS: Array[String] = [
	"res://upgrades/data/p01_stardust_needle.tres",
	"res://upgrades/data/p02_wide_hood.tres",
	"res://upgrades/data/p03_focus_lens.tres",
	"res://upgrades/data/p04_ember_sachet.tres",
	"res://upgrades/data/p05_gold_filament.tres",
	"res://upgrades/data/p07_moon_veil.tres",
	"res://upgrades/data/p08_longlight_resin.tres",
	"res://upgrades/data/p11_dawn_shard.tres",
	"res://upgrades/data/p12_gale_feather.tres",
	"res://upgrades/data/p18_echo_ring.tres",
	"res://upgrades/data/p20_greed_scale.tres",
]

const ACE_PATHS: Array[String] = [
	"res://upgrades/data/a01_refract_mirror.tres",
	"res://upgrades/data/a02_harbor_bell_heart.tres",
	"res://upgrades/data/a03_eternal_oil.tres",
	"res://upgrades/data/a04_expedition_oath.tres",
	"res://upgrades/data/a05_twin_hairspring.tres",
	"res://upgrades/data/a06_zero_star_seal.tres",
	"res://upgrades/data/a07_alchemy_resonator.tres",
	"res://upgrades/data/a08_midnight_pact.tres",
]

const ENEMY_PATHS: Array[String] = [
	"res://entities/enemies/data/hydra_polyp.tres",
	"res://entities/enemies/data/phosphor_moth.tres",
	"res://entities/enemies/data/bell_ringer.tres",
	"res://entities/enemies/data/rust_guard.tres",
	"res://entities/enemies/data/pearl_clam.tres",
	"res://entities/enemies/data/haishi_boss.tres",
	"res://entities/enemies/data/star_rat.tres",
	"res://entities/enemies/data/hermit_crab.tres",
	"res://entities/enemies/data/wisteria_vineworm.tres",
	"res://entities/enemies/data/shadow_mudskipper.tres",
	"res://entities/enemies/data/shard_jelly.tres",
	"res://entities/enemies/data/oil_roach.tres",
	"res://entities/enemies/data/twin_conch.tres",
	"res://entities/enemies/data/mini_conch.tres",
	"res://entities/enemies/data/frost_bat.tres",
	"res://entities/enemies/data/stone_turtle.tres",
	"res://entities/enemies/data/maelstrom_wisp.tres",
	"res://entities/enemies/data/wisteria_weaver.tres",
	"res://entities/enemies/data/pyro_moth_matron.tres",
	"res://entities/enemies/data/tide_eye_scout.tres",
	"res://entities/enemies/data/drown_jelly.tres",
	"res://entities/enemies/data/ink_raven.tres",
	"res://entities/enemies/data/anchor_drowned.tres",
	"res://entities/enemies/data/shipworm_swarm.tres",
	"res://entities/enemies/data/oil_dolphin.tres",
	"res://entities/enemies/data/mast_puppet.tres",
	"res://entities/enemies/data/foghorn_conch.tres",
	"res://entities/enemies/data/current_eel.tres",
	"res://entities/enemies/data/greed_barnacle.tres",
	"res://entities/enemies/data/oar_wraith.tres",
	"res://entities/enemies/data/ferryman_ghost.tres",
	"res://entities/enemies/data/cannon_crab.tres",
	"res://entities/enemies/data/winch_guard.tres",
	"res://entities/enemies/data/lantern_wisp_spirit.tres",
	"res://entities/enemies/data/oil_devourer.tres",
	"res://entities/enemies/data/siren_bone.tres",
	"res://entities/enemies/data/greed_galleon.tres",
	"res://entities/enemies/data/chrono_beetle.tres",
	"res://entities/enemies/data/etch_ant.tres",
	"res://entities/enemies/data/rewind_raven.tres",
	"res://entities/enemies/data/mirror_sprite.tres",
	"res://entities/enemies/data/ember_hound.tres",
	"res://entities/enemies/data/chain_wyrm.tres",
	"res://entities/enemies/data/faceless_thrall.tres",
	"res://entities/enemies/data/star_parasite.tres",
	"res://entities/enemies/data/obsidian_roller.tres",
	"res://entities/enemies/data/hollow_sentinel.tres",
	"res://entities/enemies/data/shadow_tailor.tres",
	"res://entities/enemies/data/prism_warden.tres",
	"res://entities/enemies/data/chained_cerberus.tres",
	"res://entities/enemies/data/hourglass_mage.tres",
	"res://entities/enemies/data/chain_colossus.tres",
	"res://entities/enemies/data/thirteenth_ringer.tres",
	"res://entities/enemies/data/dying_sun_jailer.tres",
	"res://entities/enemies/data/noctos_leviathan.tres",
	"res://entities/enemies/data/salt_rot_matron.tres",
	"res://entities/enemies/data/broken_beacon_warden.tres",
	"res://entities/enemies/data/whalebone_abyssal.tres",
	"res://entities/enemies/data/silent_archbell.tres",
	"res://entities/enemies/data/myriad_prism_doll.tres",
	"res://entities/enemies/data/senate_siphon_colossus.tres",
]

static var _boot_synced: bool = false
static var _core_synced: bool = false
static var _synced: bool = false
static var _synced_enemy_ids: Dictionary = {}
static var _pinned_core_resources: Dictionary = {}
static var _vanilla_enemy_snapshots: Dictionary = {}


static func ensure_boot_synced() -> void:
	if DisplayServer.get_name() == "headless":
		ensure_synced()
		return
	if _boot_synced:
		return
	_boot_synced = true
	sync_all_characters()


static func ensure_core_synced(force: bool = false) -> void:
	if _core_synced and not force:
		return
	_boot_synced = true
	_core_synced = true
	sync_all_characters()
	sync_all_regions()
	sync_all_weapons()
	sync_all_wicks()
	sync_all_aces()


static func is_fully_synced() -> bool:
	return _synced


static func run_sync_step(step_index: int) -> void:
	match step_index:
		0:
			sync_all_characters()
			sync_all_regions()
		1:
			sync_all_weapons()
		2:
			sync_all_wicks()
			sync_all_aces()
			_core_synced = true
		3:
			sync_all_enemies()
			_core_synced = true
			_synced = true


static func ensure_synced(force: bool = false) -> void:
	if _synced and not force:
		return
	_core_synced = true
	_synced = true
	if force:
		_synced_enemy_ids.clear()
	sync_all_characters()
	sync_all_regions()
	sync_all_weapons()
	sync_all_wicks()
	sync_all_aces()
	sync_all_enemies()


static func sync_all_characters() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in CHARACTER_PATHS:
		var cdata: CharacterData = load(res_path) as CharacterData
		if cdata == null:
			continue
		_pinned_core_resources[res_path] = cdata
		apply_to_character(cdata)
		ContentRegistry.register_character(cdata)


static func apply_to_character(cdata: CharacterData) -> void:
	var key: String = String(cdata.character_id)
	if not PlayerBalance.CHARACTERS.has(key):
		return
	var cfg: Dictionary = PlayerBalance.CHARACTERS[key] as Dictionary
	cdata.base_max_hp = float(cfg.get("base_max_hp", cdata.base_max_hp))
	cdata.base_attack = float(cfg.get("base_attack", cdata.base_attack))
	cdata.base_armor = float(cfg.get("base_armor", cdata.base_armor))
	cdata.base_move_speed = float(cfg.get("base_move_speed", cdata.base_move_speed))
	cdata.base_light_radius = float(cfg.get("base_light_radius", cdata.base_light_radius))
	cdata.dash_distance = float(cfg.get("dash_distance", cdata.dash_distance))
	cdata.dash_duration = float(cfg.get("dash_duration", cdata.dash_duration))
	cdata.dash_energy_cost = float(cfg.get("dash_energy_cost", cdata.dash_energy_cost))
	cdata.dash_cooldown_sec = float(cfg.get("dash_cooldown_sec", cdata.dash_cooldown_sec))
	cdata.charge_passive_mult = float(cfg.get("charge_passive_mult", cdata.charge_passive_mult))
	cdata.overload_duration_sec = float(cfg.get("overload_duration_sec", cdata.overload_duration_sec))
	cdata.overload_atk_spd_mult = float(cfg.get("overload_atk_spd_mult", cdata.overload_atk_spd_mult))
	cdata.overload_light_mult = float(cfg.get("overload_light_mult", cdata.overload_light_mult))
	if cfg.has("innate_weapon_id"):
		cdata.innate_weapon_id = StringName(str(cfg["innate_weapon_id"]))


static func sync_all_regions() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in REGION_PATHS:
		var rdata: RegionData = load(res_path) as RegionData
		if rdata == null:
			continue
		_pinned_core_resources[res_path] = rdata
		var rkey: String = String(rdata.region_id)
		if OFFICIAL_REGION_POOLS.has(rkey):
			var pcfg: Dictionary = OFFICIAL_REGION_POOLS[rkey] as Dictionary
			rdata.normal_pool.clear()
			for n_id: Variant in pcfg.get("normal_pool", []) as Array:
				rdata.normal_pool.append(n_id as StringName)
			rdata.elite_pool.clear()
			for e_id: Variant in pcfg.get("elite_pool", []) as Array:
				rdata.elite_pool.append(e_id as StringName)
			rdata.miniboss_id = pcfg.get("miniboss_id", &"") as StringName
			rdata.boss_id = pcfg.get("boss_id", &"") as StringName
		ContentRegistry.register_region(rdata)
	if ContentRegistry.get_region(&"abyss_finale") == null:
		var abyss := RegionData.new()
		abyss.region_id = &"abyss_finale"
		abyss.display_name = "终局渊口"
		abyss.boss_id = &"noctos_leviathan"
		var sol_cfg: Dictionary = OFFICIAL_REGION_POOLS["sol_crater"] as Dictionary
		for sn: Variant in sol_cfg["normal_pool"] as Array:
			abyss.normal_pool.append(sn as StringName)
		for se: Variant in sol_cfg["elite_pool"] as Array:
			abyss.elite_pool.append(se as StringName)
		abyss.miniboss_id = &"thirteenth_ringer"
		_pinned_core_resources["virtual://abyss_finale"] = abyss
		ContentRegistry.register_region(abyss)


static func sync_all_weapons() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in WEAPON_PATHS:
		var wdata: WeaponData = load(res_path) as WeaponData
		if wdata == null:
			continue
		_pinned_core_resources[res_path] = wdata
		apply_to_weapon(wdata)
		ContentRegistry.register_weapon(wdata)


static func apply_to_weapon(wdata: WeaponData) -> void:
	var key: String = String(wdata.weapon_id)
	if not SkillBalance.WEAPONS.has(key):
		return
	var cfg: Dictionary = SkillBalance.WEAPONS[key] as Dictionary
	wdata.base_damage_mult = float(cfg.get("base_damage_mult", wdata.base_damage_mult))
	wdata.damage_mult_per_level = float(cfg.get("damage_mult_per_level", wdata.damage_mult_per_level))
	wdata.base_cooldown = float(cfg.get("base_cooldown", wdata.base_cooldown))
	wdata.cooldown_reduction_per_level = float(
		cfg.get("cooldown_reduction_per_level", wdata.cooldown_reduction_per_level)
	)
	wdata.base_projectiles = int(cfg.get("base_projectiles", wdata.base_projectiles))
	wdata.projectile_speed = float(cfg.get("projectile_speed", wdata.projectile_speed))
	wdata.base_pierce = int(cfg.get("base_pierce", wdata.base_pierce))
	wdata.base_range = float(cfg.get("base_range", wdata.base_range))
	wdata.base_radius = float(cfg.get("base_radius", wdata.base_radius))
	wdata.knockback = float(cfg.get("knockback", wdata.knockback))
	wdata.cuts_enemy_light_orbs = bool(cfg.get("cuts_enemy_light_orbs", wdata.cuts_enemy_light_orbs))
	if cfg.has("scaling_tags"):
		wdata.scaling_tags = int(cfg["scaling_tags"])
	if cfg.has("awakened_scaling_tags"):
		wdata.awakened_scaling_tags = int(cfg["awakened_scaling_tags"])
	wdata.proc_coeff = float(cfg.get("proc_coeff", 0.75))
	wdata.count_unit = str(cfg.get("count_unit", "飞弹"))
	wdata.lv5_bonus_count = int(cfg.get("lv5_bonus_count", 0))
	wdata.awakening_delta = str(cfg.get("awakening_delta", SkillBalance.AWAKENING_CARD_DELTA_TEXT))
	wdata.open_tags.clear()
	for t_raw: Variant in cfg.get("open_tags", []) as Array:
		wdata.open_tags.append(StringName(str(t_raw)))
	wdata.awakened_open_tags.clear()
	for at_raw: Variant in cfg.get("awakened_open_tags", []) as Array:
		wdata.awakened_open_tags.append(StringName(str(at_raw)))
	wdata.custom_spec = cfg.duplicate(true)
	wdata.compiled_spec = WeaponSpec.compile_from_config(wdata.custom_spec)
	wdata.invalidate_tag_cache()


static func sync_all_wicks() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in WICK_PATHS:
		var wick: WickData = load(res_path) as WickData
		if wick == null:
			continue
		_pinned_core_resources[res_path] = wick
		apply_to_wick(wick)
		ContentRegistry.register_wick(wick)


static func apply_to_ace(ace: AceSealData, cfg: Dictionary) -> void:
	if ace == null or cfg.is_empty():
		return
	if cfg.has("display_name"):
		ace.display_name = str(cfg["display_name"])
	if cfg.has("min_level"):
		ace.min_level = int(cfg["min_level"])
	if cfg.has("short_desc"):
		ace.short_desc = str(cfg["short_desc"])
	if cfg.has("delta_summary"):
		ace.delta_summary = str(cfg["delta_summary"])
	ace.affinity_when_shielded = bool(cfg.get("affinity_when_shielded", false))
	ace.required_any_open_tags.clear()
	for rt: Variant in cfg.get("required_any_open_tags", []) as Array:
		ace.required_any_open_tags.append(StringName(str(rt)))
	ace.affinity_open_tags.clear()
	for at: Variant in cfg.get("affinity_open_tags", []) as Array:
		ace.affinity_open_tags.append(StringName(str(at)))
	ace.influenced_stat_ids.clear()
	for si: Variant in cfg.get("influenced_stat_ids", []) as Array:
		ace.influenced_stat_ids.append(StringName(str(si)))
	ace.granted_flags.clear()
	for gf: Variant in cfg.get("granted_flags", []) as Array:
		ace.granted_flags.append(StringName(str(gf)))
	ace.stat_modifiers.clear()
	for sm_v: Variant in cfg.get("stat_modifiers", []) as Array:
		if typeof(sm_v) == TYPE_DICTIONARY:
			ace.stat_modifiers.append((sm_v as Dictionary).duplicate(true))
	if typeof(cfg.get("action_graph")) == TYPE_DICTIONARY:
		ace.action_graph_spec = (cfg["action_graph"] as Dictionary).duplicate(true)
	else:
		ace.action_graph_spec = {}
	ace.compiled_graph = ActionGraphCompiler.compile_graph(ace.ace_id, ace.action_graph_spec)


static func sync_all_aces() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in ACE_PATHS:
		var ace: AceSealData = load(res_path) as AceSealData
		if ace == null:
			continue
		_pinned_core_resources[res_path] = ace
		var key: String = String(ace.ace_id)
		if WickBalance.ACES.has(key):
			apply_to_ace(ace, WickBalance.ACES[key] as Dictionary)
		ContentRegistry.register_ace(ace)


static func apply_to_wick(wick: WickData) -> void:
	var key: String = String(wick.wick_id)
	if not WickBalance.WICKS.has(key):
		return
	var cfg: Dictionary = WickBalance.WICKS[key] as Dictionary
	if cfg.has("display_name"):
		wick.display_name = str(cfg["display_name"])
	wick.max_level = int(cfg.get("max_level", wick.max_level))
	if cfg.has("short_desc"):
		wick.short_desc = str(cfg.get("short_desc", wick.short_desc))
	wick.required_scaling_tag = int(cfg.get("required_scaling_tag", 0))
	wick.affinity_scaling_tags = int(cfg.get("affinity_scaling_tags", 0))
	wick.attack_speed_per_lvl = float(cfg.get("attack_speed_per_lvl", 0.0))
	wick.cdr_per_lvl = float(cfg.get("cdr_per_lvl", 0.0))
	wick.crit_chance_per_lvl = float(cfg.get("crit_chance_per_lvl", 0.0))
	wick.crit_damage_per_lvl = float(cfg.get("crit_damage_per_lvl", 0.0))
	wick.attack_pct_per_lvl = float(cfg.get("attack_pct_per_lvl", 0.0))
	wick.skill_area_per_lvl = float(cfg.get("skill_area_per_lvl", 0.0))
	wick.duration_pct_per_lvl = float(cfg.get("duration_pct_per_lvl", 0.0))
	wick.pierce_per_lvl = int(cfg.get("pierce_per_lvl", 0))
	wick.extra_proj_per_lvl = int(cfg.get("extra_proj_per_lvl", 0))
	wick.max_shield_per_lvl = float(cfg.get("max_shield_per_lvl", 0.0))
	wick.move_speed_pct_per_lvl = float(cfg.get("move_speed_pct_per_lvl", 0.0))
	wick.dodge_per_lvl = float(cfg.get("dodge_per_lvl", 0.0))
	wick.charge_rate_per_lvl = float(cfg.get("charge_rate_per_lvl", 0.0))
	wick.armor_per_lvl = float(cfg.get("armor_per_lvl", 0.0))
	wick.shard_xp_mult_per_lvl = float(cfg.get("shard_xp_mult_per_lvl", 0.0))
	wick.pickup_radius_pct_per_lvl = float(cfg.get("pickup_radius_pct_per_lvl", 0.0))
	wick.max_hp_per_lvl = float(cfg.get("max_hp_per_lvl", 0.0))
	wick.hp_regen_per_lvl = float(cfg.get("hp_regen_per_lvl", 0.0))


static func sync_all_enemies() -> void:
	ContentRegistry.ensure_initialized()
	for res_path: String in ENEMY_PATHS:
		var edata: EnemyData = load(res_path) as EnemyData
		if edata == null:
			continue
		_pinned_core_resources[res_path] = edata
		apply_to_enemy(edata)


static func ensure_enemy_synced(edata: EnemyData) -> void:
	if edata == null:
		return
	var iid: int = edata.get_instance_id()
	if _synced_enemy_ids.has(iid):
		return
	apply_to_enemy(edata)


static func apply_to_enemy(edata: EnemyData) -> void:
	if edata == null:
		return
	_synced_enemy_ids[edata.get_instance_id()] = true
	var key: String = String(edata.enemy_id)
	if not _vanilla_enemy_snapshots.has(key):
		_vanilla_enemy_snapshots[key] = {
			"brain_spec": edata.brain_spec.duplicate(true),
			"phase_locks": edata.phase_locks.duplicate(),
		}
	if MonsterBalance.ENEMIES.has(key):
		var cfg: Dictionary = MonsterBalance.ENEMIES[key] as Dictionary
		edata.max_hp = float(cfg.get("max_hp", edata.max_hp))
		edata.move_speed = float(cfg.get("move_speed", edata.move_speed))
		edata.contact_damage = float(cfg.get("contact_damage", edata.contact_damage))
		edata.knockback_resist = float(cfg.get("knockback_resist", edata.knockback_resist))
		edata.xp_drops = int(cfg.get("xp_drops", edata.xp_drops))
		edata.star_core_drops = int(cfg.get("star_core_drops", edata.star_core_drops))
		if cfg.has("cast_interval"):
			edata.cast_interval = float(cfg.get("cast_interval", edata.cast_interval))
		if cfg.has("preferred_stop_distance"):
			edata.preferred_stop_distance = float(
				cfg.get("preferred_stop_distance", edata.preferred_stop_distance)
			)
		if cfg.has("explosion_radius"):
			edata.explosion_radius = float(cfg.get("explosion_radius", edata.explosion_radius))
		if cfg.has("explosion_damage"):
			edata.explosion_damage = float(cfg.get("explosion_damage", edata.explosion_damage))
		edata.is_heavy_shield_roster = bool(
			cfg.get("is_heavy_shield_roster", edata.is_heavy_shield_roster)
		)
		edata.fixed_ttk_hp = bool(cfg.get("fixed_ttk_hp", edata.fixed_ttk_hp))
	if EnemyBrainCatalog.BRAINS.has(key):
		edata.brain_spec = (EnemyBrainCatalog.BRAINS[key] as Dictionary).duplicate(true)
		edata.compiled_brain = BrainCompiler.compile_brain(
			edata.enemy_id, edata.brain_spec, edata.move_speed, edata.tier
		)
		edata.phase_locks = edata.compiled_brain.phase_locks
	else:
		var snap: Dictionary = _vanilla_enemy_snapshots.get(key, {}) as Dictionary
		edata.brain_spec = (snap.get("brain_spec", {}) as Dictionary).duplicate(true)
		edata.compiled_brain = null
		if snap.has("phase_locks"):
			edata.phase_locks = (snap["phase_locks"] as PackedFloat32Array).duplicate()
	if ContentRegistry.get_enemy(edata.enemy_id) == null:
		ContentRegistry.register_enemy(edata)
