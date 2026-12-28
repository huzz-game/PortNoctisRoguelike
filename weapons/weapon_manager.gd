class_name WeaponManager
extends Node
## Declarative Enchanted Arms & Event-Action Graph runtime controller.
## Manages 5 weapon slots (1 innate + 4 free extra slots), Lv.1-5 scaling, Core/Marrow Awakenings,
## Star-Wicks, T3 Ace Seals, companion orbit visuals, and damage telemetry.
## 100% homologous for official and Mod content — zero `match data.pattern` or `match ace.ace_id`.

signal loadout_changed()
signal weapon_awakened(weapon_data: WeaponData)
signal synergy_activated(synergy_id: StringName, title: String, desc: String)
signal friendly_projectile_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal friendly_zone_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal star_wedge_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal echo_bell_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal meteor_rain_requested(strikes: Array[Dictionary])
@warning_ignore("unused_signal")
signal soul_butterfly_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal thunder_spire_requested(drops: Array[Dictionary])
@warning_ignore("unused_signal")
signal oil_flask_requested(throws: Array[Dictionary])
@warning_ignore("unused_signal")
signal star_prism_beam_requested(spec: Dictionary)
@warning_ignore("unused_signal")
signal weapon_field_triggered(weapon_id: StringName, spec: Dictionary)
signal orbit_hit_requested(
	hurtbox: HurtboxComponent, damage: float, is_crit: bool, knockback: Vector2, weapon_id: StringName,
	origin: Vector2
)
signal rerolls_granted(amount: int)
signal floating_text_requested(text: String, color: Color)
@warning_ignore("unused_signal")
signal graph_vfx_requested(vfx_kind: StringName, world_pos: Vector2)
@warning_ignore("unused_signal")
signal custom_vfx_requested(
	visual_spec: VisualSpec, world_pos: Vector2, rot_rad: float, scale_mult: float, tint: Color
)
@warning_ignore("unused_signal")
signal graph_shake_requested(trauma: float)

const MAX_WEAPON_SLOTS: int = SkillBalance.MAX_EXTRA_WEAPON_SLOTS
const MAX_UNFUSED_MARROWS: int = 3
const ORBIT_ORB_SCENE: PackedScene = preload("res://entities/projectiles/orbit_orb.tscn")

## Overhaul V2.1: 7 Cross-Weapon Awakening Synergies (auto-activate when both weapons are owned!)
const CROSS_WEAPON_SYNERGIES: Array[Dictionary] = [
	{
		"id": &"syn_ember_firefly",
		"pair": [&"w01_firefly_bolt", &"w08_star_oil_flask"],
		"title": "流萤燃海",
		"dmg_bonus": 0.18,
		"desc": "流萤点星与炼金星油壶连携：弹道与火海伤害 +18%",
	},
	{
		"id": &"syn_storm_boomerang",
		"pair": [&"w05_thunder_spire", &"w12_boomerang_star"],
		"title": "奔雷回潮",
		"dmg_bonus": 0.16,
		"desc": "引雷尖碑与回旋星刃连携：雷电与回旋伤害 +16%",
	},
	{
		"id": &"syn_solar_corona",
		"pair": [&"w06_orbit_fire", &"w09_hearth_pulse"],
		"title": "残阳日冕",
		"dmg_bonus": 0.20,
		"desc": "环绕星火与炉心震波连携：近身灼烧与震波伤害 +20%",
	},
	{
		"id": &"syn_magma_shatter",
		"pair": [&"w03_meteor_rain", &"w10_molten_mine"],
		"title": "陨熔碎裂",
		"dmg_bonus": 0.20,
		"desc": "坠星陨雨与熔核地雷连携：范围爆裂伤害 +20%",
	},
	{
		"id": &"syn_resonant_wraith",
		"pair": [&"w04_soul_butterfly", &"w15_echo_bell"],
		"title": "灵蝶鸣钟",
		"dmg_bonus": 0.18,
		"desc": "游魂星蝶与回声镇钟连携：追魂与声波伤害 +18%",
	},
	{
		"id": &"syn_starlight_prism",
		"pair": [&"w02_star_scatter", &"w11_star_prism"],
		"title": "折光星扇",
		"dmg_bonus": 0.16,
		"desc": "星辉散射与折光星棱连携：折射散弹伤害 +16%",
	},
	{
		"id": &"syn_abyss_harpoon",
		"pair": [&"w16_tidebreaker_halberd", &"w17_tidal_harpoon"],
		"title": "破潮双锚",
		"dmg_bonus": 0.22,
		"desc": "破潮长戟与深海捕叉连携：重劈与穿刺伤害 +22%",
	},
]

var _active_synergies: Dictionary = {}

var player: PlayerController = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var firing_disabled: bool = false
var transition_locked: bool = false

# Each slot: {"data": WeaponData, "level": int, "awakened": bool, "marrow": MarrowData, "cooldown":
# float, "disabled": bool}
var weapon_slots: Array[Dictionary] = []
var innate_weapon_id: StringName = &""
# wick_id (StringName) -> {"data": WickData, "level": int}
var owned_wicks: Dictionary = {}
# ace_id (StringName) -> AceSealData
var owned_aces: Dictionary = {}
# Unfused Tempered Marrows earned from Pocket-Realm Echo Rift trials
var unfused_marrows: Array[MarrowData] = []
# weapon_id (StringName) -> float total damage dealt
var damage_by_weapon: Dictionary = {}

var action_runner: ActionGraphRunner = ActionGraphRunner.new()
var _mechanic_flags: Dictionary = {}
var _cd_reduced_budget_by_weapon: Dictionary = {}
var _cd_budget_decay_accum: float = 0.0

var _orbit_angle: float = 0.0
var _beacon_angle: float = 0.0
var _orbit_hit_icd: Dictionary = {}
var _beacon_beam_icd: Dictionary = {}
var _orbit_orbs: Array[OrbitFireOrb] = []
var _sword_arch_nodes: Array[AnimatedSprite2D] = []
var _beacon_lantern_nodes: Array[AnimatedSprite2D] = []
var _beacon_beam_nodes: Array[Sprite2D] = []
var _swords_hidden: bool = true
var _beacons_hidden: bool = true
var _pending_sword_shots: Array[Dictionary] = []
var _orbit_root: Node2D = null
var _homing_volley_index: int = 0
var _projectiles_ref: Array[CombatProjectile] = []
var _has_projectiles_ref: bool = false
var _last_thunder_positions: Array[Vector2] = []
var _last_flask_positions: Array[Vector2] = []
var _thunder_spire_field: Node = null
var _oil_flask_field: Node = null
var _stage_ref: StageFieldBase = null
var _spatial_grid: SpatialGrid = null
var _grid_scratch: Array[EnemyBase] = []


func bind_spatial_grid(grid: SpatialGrid) -> void:
	_spatial_grid = grid


func bind_stage_ref(stage: StageFieldBase) -> void:
	_stage_ref = stage


func _collect_candidates_circle_ground(
	center: Vector2, radius: float, include_frozen: bool = false
) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_circle_ground(center, radius, _grid_scratch, include_frozen)
		return _grid_scratch
	_grid_scratch.clear()
	if get_tree() == null:
		return _grid_scratch
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and (include_frozen or not e.is_amber_frozen()):
				if e.global_position.distance_to(center) <= radius + e.get_ground_footprint_radius():
					_grid_scratch.append(e)
	return _grid_scratch


func _collect_candidates_circle_torso(
	center: Vector2, radius: float, include_frozen: bool = false
) -> Array[EnemyBase]:
	if _spatial_grid != null:
		_spatial_grid.query_circle_torso(center, radius, _grid_scratch, include_frozen)
		return _grid_scratch
	_grid_scratch.clear()
	if get_tree() == null:
		return _grid_scratch
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var e: EnemyBase = node as EnemyBase
			if e.visible and (include_frozen or not e.is_amber_frozen()):
				if e.get_torso_global_position().distance_to(center) <= radius:
					_grid_scratch.append(e)
	return _grid_scratch


func bind_projectiles_ref(projectiles_ref: Array[CombatProjectile]) -> void:
	_projectiles_ref = projectiles_ref
	_has_projectiles_ref = true


func bind_thunder_spire_field(field: Node) -> void:
	_thunder_spire_field = field


func bind_oil_flask_field(field: Node) -> void:
	_oil_flask_field = field


func initialize(
	target_player: PlayerController,
	starting_weapon: WeaponData,
	run_rng: RandomNumberGenerator,
	orbit_parent: Node2D
) -> void:
	BalanceSync.ensure_core_synced()
	player = target_player
	rng = run_rng if run_rng != null else RandomNumberGenerator.new()
	weapon_slots.clear()
	innate_weapon_id = starting_weapon.weapon_id if starting_weapon != null else &""
	owned_wicks.clear()
	owned_aces.clear()
	unfused_marrows.clear()
	damage_by_weapon.clear()
	_active_synergies.clear()
	action_runner.clear_all()
	_mechanic_flags.clear()
	_cd_reduced_budget_by_weapon.clear()
	_cd_budget_decay_accum = 0.0
	_homing_volley_index = 0
	_orbit_hit_icd.clear()
	_beacon_beam_icd.clear()
	_pending_sword_shots.clear()
	_last_thunder_positions.clear()
	_last_flask_positions.clear()
	_clear_orbit_visuals()
	_orbit_root = orbit_parent
	_bind_static_orbit_slots()
	if starting_weapon != null:
		add_or_upgrade_weapon(starting_weapon)


func has_mechanic_flag(flag_id: StringName) -> bool:
	return bool(_mechanic_flags.get(flag_id, false))


func next_homing_volley_index() -> int:
	_homing_volley_index += 1
	return _homing_volley_index


func grant_mechanic_flag(flag_id: StringName) -> void:
	if flag_id == &"":
		return
	_mechanic_flags[flag_id] = true
	if flag_id == &"overload_guaranteed_crit" and player != null and player.stats != null:
		player.stats.ace_overload_guaranteed_crit = true


func register_custom_action_graph(owner_id: StringName, raw_graph: Dictionary) -> void:
	if raw_graph.is_empty():
		return
	var cg: CompiledActionGraph = ActionGraphCompiler.compile_graph(owner_id, raw_graph)
	action_runner.register_graph(cg)


func dispatch_combat_event(
	event_type: int, ctx: Dictionary = {}, owner_filter: StringName = &""
) -> Dictionary:
	var res: Dictionary = action_runner.dispatch_event(event_type, ctx, self, owner_filter)
	var granted_r: int = int(res.get("rerolls_granted", 0))
	if granted_r > 0:
		rerolls_granted.emit(granted_r)
	for ft_v: Variant in (res.get("floating_texts", []) as Array):
		if typeof(ft_v) == TYPE_DICTIONARY:
			var ft: Dictionary = ft_v as Dictionary
			floating_text_requested.emit(str(ft.get("text", "")), ft.get("color", Color.WHITE) as Color)
	return res


func add_or_upgrade_weapon(data: WeaponData) -> void:
	if data == null:
		return
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if wdata.weapon_id == data.weapon_id:
			var cur_lvl: int = int(slot["level"])
			if cur_lvl < 5:
				slot["level"] = cur_lvl + 1
			_rebuild_orbit_visuals()
			loadout_changed.emit()
			return

	if data.weapon_id != innate_weapon_id and is_extra_slots_full():
		return
	weapon_slots.append({
		"data": data,
		"level": 1,
		"awakened": false,
		"marrow": null,
		"cooldown": 0.15,
		"disabled": false,
	})
	if not damage_by_weapon.has(data.weapon_id):
		damage_by_weapon[data.weapon_id] = 0.0
	if (
		data.custom_spec.has("action_graph")
		and typeof(data.custom_spec["action_graph"]) == TYPE_DICTIONARY
	):
		register_custom_action_graph(data.weapon_id, data.custom_spec["action_graph"] as Dictionary)
	_rebuild_orbit_visuals()
	_refresh_cross_weapon_synergies()
	loadout_changed.emit()


func _refresh_cross_weapon_synergies() -> void:
	var owned_ids: Dictionary = {}
	for slot: Dictionary in weapon_slots:
		var wd: WeaponData = slot.get("data") as WeaponData
		if wd != null:
			owned_ids[wd.weapon_id] = true
	for syn: Dictionary in CROSS_WEAPON_SYNERGIES:
		var sid: StringName = syn["id"] as StringName
		var pair: Array = syn["pair"] as Array
		var has_both: bool = pair.size() == 2 and owned_ids.has(pair[0]) and owned_ids.has(pair[1])
		if has_both and not _active_synergies.has(sid):
			_active_synergies[sid] = syn
			var title: String = str(syn.get("title", ""))
			var desc: String = str(syn.get("desc", ""))
			synergy_activated.emit(sid, title, desc)
			floating_text_requested.emit("★ 连携激活：%s" % title, Color(1.0, 0.90, 0.45, 1.0))
		elif not has_both and _active_synergies.has(sid):
			_active_synergies.erase(sid)


func get_active_synergies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for syn_v: Variant in _active_synergies.values():
		if syn_v is Dictionary:
			out.append((syn_v as Dictionary).duplicate(true))
	return out


func get_synergy_damage_mult(weapon_id: StringName) -> float:
	var bonus: float = 0.0
	for syn_v: Variant in _active_synergies.values():
		if syn_v is Dictionary:
			var pair: Array = (syn_v as Dictionary).get("pair", []) as Array
			if pair.has(weapon_id):
				bonus += float((syn_v as Dictionary).get("dmg_bonus", 0.0))
	return 1.0 + bonus


func get_innate_weapon_slot() -> Dictionary:
	if innate_weapon_id == &"":
		return {}
	return get_weapon_slot(innate_weapon_id)


func get_extra_weapon_slots() -> Array[Dictionary]:
	var extras: Array[Dictionary] = []
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if wdata != null and wdata.weapon_id != innate_weapon_id:
			extras.append(slot)
	return extras


func is_extra_slots_full() -> bool:
	return get_extra_weapon_slots().size() >= MAX_WEAPON_SLOTS


func get_weapon_damage(weapon_id: StringName) -> int:
	return int(round(float(damage_by_weapon.get(weapon_id, 0.0))))


func get_awakening_min_level() -> int:
	var delta_lvl: int = 0
	if player != null and player.stats != null:
		delta_lvl = int(round(player.stats.get_custom_stat(&"awaken_min_level_delta")))
	return clampi(SkillBalance.MAX_WEAPON_LEVEL + delta_lvl, 1, SkillBalance.MAX_WEAPON_LEVEL)


func awaken_weapon(weapon_id: StringName, marrow: MarrowData = null) -> bool:
	var min_lvl: int = get_awakening_min_level()
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if wdata.weapon_id == weapon_id and int(slot["level"]) >= min_lvl and not bool(slot["awakened"]):
			slot["awakened"] = true
			slot["marrow"] = marrow
			var matched_recipe: Dictionary = UpgradeDirector._find_matching_recipe(weapon_id, marrow)
			if not matched_recipe.is_empty():
				slot["recipe"] = matched_recipe
				if (
					matched_recipe.has("grant_open_tags")
					and typeof(matched_recipe["grant_open_tags"]) == TYPE_ARRAY
				):
					var bonus_tags: Array[StringName] = []
					for gt_v: Variant in matched_recipe["grant_open_tags"] as Array:
						var gt := StringName(str(gt_v))
						if gt != &"" and not bonus_tags.has(gt):
							bonus_tags.append(gt)
					slot["bonus_open_tags"] = bonus_tags
			_rebuild_orbit_visuals()
			weapon_awakened.emit(wdata)
			loadout_changed.emit()
			return true
	return false


func can_awaken_weapon(data: WeaponData) -> bool:
	return data != null


func add_unfused_marrow(marrow: MarrowData) -> bool:
	if marrow == null:
		return false
	for existing: MarrowData in unfused_marrows:
		if existing != null and existing.marrow_id == marrow.marrow_id:
			return false
	if unfused_marrows.size() >= MAX_UNFUSED_MARROWS:
		unfused_marrows.pop_front()
	unfused_marrows.append(marrow)
	loadout_changed.emit()
	return true


func consume_unfused_marrow(marrow_id: StringName) -> MarrowData:
	for i: int in range(unfused_marrows.size()):
		var entry: MarrowData = unfused_marrows[i]
		if entry != null and entry.marrow_id == marrow_id:
			unfused_marrows.remove_at(i)
			loadout_changed.emit()
			return entry
	return null


func get_slot_marrow(weapon_id: StringName) -> MarrowData:
	for slot: Dictionary in weapon_slots:
		var m: MarrowData = slot.get("marrow") as MarrowData
		if m != null:
			var wdata: WeaponData = slot.get("data") as WeaponData
			if wdata != null and wdata.weapon_id == weapon_id:
				return m
	return null


func get_slot_display_name(slot: Dictionary) -> String:
	if slot.is_empty():
		return ""
	var wdata: WeaponData = slot.get("data") as WeaponData
	if wdata == null:
		return ""
	if bool(slot.get("awakened", false)):
		if slot.has("recipe") and typeof(slot["recipe"]) == TYPE_DICTIONARY:
			var r_title: String = str((slot["recipe"] as Dictionary).get("awakened_title", ""))
			if not r_title.is_empty():
				return r_title
		var marrow: MarrowData = slot.get("marrow") as MarrowData
		if marrow != null and not marrow.awaken_suffix.is_empty():
			return "%s·%s" % [wdata.awakened_name, marrow.awaken_suffix]
		return wdata.awakened_name
	return wdata.display_name


func get_weapon_slot(weapon_id: StringName) -> Dictionary:
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if wdata.weapon_id == weapon_id:
			return slot
	return {}


func set_firing_disabled(disabled: bool) -> void:
	firing_disabled = disabled
	_sync_orbit_visibility()


func is_slot_disabled(slot: Dictionary) -> bool:
	if slot.is_empty():
		return false
	return bool(slot.get("disabled", false))


func set_slot_disabled(slot: Dictionary, disabled: bool) -> void:
	if slot.is_empty():
		return
	slot["disabled"] = disabled
	_sync_orbit_visibility()
	loadout_changed.emit()


func set_all_slots_disabled(disabled: bool) -> void:
	firing_disabled = false
	for slot: Dictionary in weapon_slots:
		slot["disabled"] = disabled
	_sync_orbit_visibility()
	loadout_changed.emit()


func are_all_slots_disabled() -> bool:
	if firing_disabled:
		return true
	if weapon_slots.is_empty():
		return false
	for slot: Dictionary in weapon_slots:
		if not bool(slot.get("disabled", false)):
			return false
	return true


func remove_extra_weapon(weapon_id: StringName) -> bool:
	if weapon_id == &"" or weapon_id == innate_weapon_id:
		return false
	for i: int in range(weapon_slots.size()):
		var wdata: WeaponData = weapon_slots[i]["data"] as WeaponData
		if wdata != null and wdata.weapon_id == weapon_id:
			weapon_slots.remove_at(i)
			_rebuild_orbit_visuals()
			loadout_changed.emit()
			return true
	return false


func force_set_slot_tier(slot: Dictionary, target_level: int, awakened: bool) -> void:
	if slot.is_empty():
		return
	slot["level"] = clampi(target_level, 1, 5)
	slot["awakened"] = awakened
	if not awakened:
		slot["marrow"] = null
	slot["cooldown"] = minf(float(slot.get("cooldown", 0.5)), 0.35)
	_rebuild_orbit_visuals()
	_refresh_cross_weapon_synergies()
	loadout_changed.emit()


func add_or_upgrade_wick(data: WickData) -> void:
	if data == null or player == null:
		return
	var cur_lvl: int = 0
	if owned_wicks.has(data.wick_id):
		var entry: Dictionary = owned_wicks[data.wick_id] as Dictionary
		cur_lvl = int(entry["level"])
		if cur_lvl >= data.max_level:
			return
		entry["level"] = cur_lvl + 1
	else:
		owned_wicks[data.wick_id] = {"data": data, "level": 1}

	var sb: StatBlock = player.stats
	sb.bonus_attack_speed += data.attack_speed_per_lvl
	sb.bonus_cdr += data.cdr_per_lvl
	sb.bonus_crit_chance += data.crit_chance_per_lvl
	sb.bonus_crit_damage += data.crit_damage_per_lvl
	sb.bonus_attack_pct += data.attack_pct_per_lvl
	sb.bonus_skill_area += data.skill_area_per_lvl
	sb.bonus_duration_pct += data.duration_pct_per_lvl
	sb.bonus_pierce += data.pierce_per_lvl
	sb.bonus_extra_projectiles += data.extra_proj_per_lvl
	sb.bonus_max_shield += data.max_shield_per_lvl
	sb.bonus_move_speed_pct += data.move_speed_pct_per_lvl
	sb.bonus_dodge += data.dodge_per_lvl
	sb.bonus_charge_rate += data.charge_rate_per_lvl
	sb.bonus_armor += data.armor_per_lvl
	sb.bonus_shard_xp_mult += data.shard_xp_mult_per_lvl
	sb.bonus_pickup_radius_pct += data.pickup_radius_pct_per_lvl
	sb.bonus_max_hp += data.max_hp_per_lvl
	sb.bonus_hp_regen += data.hp_regen_per_lvl
	var scope_bits: PackedInt64Array = data.get_scope_tag_bitset()
	for sm: Dictionary in data.scoped_modifiers_per_lvl:
		var sid: StringName = StringName(str(sm.get("stat_id", "")))
		var op: int = StatBlock.parse_modifier_op(sm.get("op", StatRegistry.StageOp.ADD_PCT))
		var val: float = float(sm.get("value", 0.0))
		var cond: StringName = StringName(str(sm.get("condition_id", "")))
		sb.add_scoped_modifier(data.wick_id, sid, op, val, scope_bits, cond)
	player.refresh_stats_and_vitals(true)
	loadout_changed.emit()


func has_ace(ace_id: StringName) -> bool:
	if owned_aces.is_empty():
		return false
	return owned_aces.has(ace_id)


func get_owned_ace_count() -> int:
	return owned_aces.size()


func add_ace(ace: AceSealData) -> bool:
	if ace == null or player == null or owned_aces.has(ace.ace_id):
		return false
	BalanceSync.ensure_core_synced()
	if (
		ace.stat_modifiers.is_empty()
		and ace.action_graph_spec.is_empty()
		and ace.granted_flags.is_empty()
	):
		var fallback_key: String = String(ace.ace_id)
		if WickBalance.ACES.has(fallback_key):
			BalanceSync.apply_to_ace(ace, WickBalance.ACES[fallback_key] as Dictionary)
	owned_aces[ace.ace_id] = ace

	var sb: StatBlock = player.stats
	for gf: StringName in ace.granted_flags:
		grant_mechanic_flag(gf)
	for sm: Dictionary in ace.stat_modifiers:
		var sid: StringName = StringName(str(sm.get("stat_id", "")))
		var op: int = StatBlock.parse_modifier_op(sm.get("op", "add_pct"))
		var val: float = float(sm.get("value", 0.0))
		var cond: StringName = StringName(str(sm.get("condition_id", "")))
		var scope_arr: Array = sm.get("scope_tags", []) as Array if typeof(
			sm.get("scope_tags")
		) == TYPE_ARRAY else []
		var scope_bits: PackedInt64Array = TagRegistry.make_bitset(scope_arr)
		sb.apply_permanent_stat_modifier(ace.ace_id, sid, op, val, scope_bits, cond)

	player.refresh_stats_and_vitals(true)
	var cg: CompiledActionGraph = ace.get_compiled_graph()
	if cg != null and cg.node_count > 0:
		action_runner.register_graph(cg)
		dispatch_combat_event(CompiledActionGraph.EventType.ON_ACQUIRE, {"player": player}, ace.ace_id)
		if cg.has_event_handlers(CompiledActionGraph.EventType.ON_COUNTER_SYNC):
			dispatch_combat_event(
				CompiledActionGraph.EventType.ON_COUNTER_SYNC,
				{"player": player, "is_midnight": sb.ace_midnight_active},
				ace.ace_id
			)
	loadout_changed.emit()
	return true


func reduce_active_weapon_cooldowns(cut_sec: float) -> void:
	if cut_sec <= 0.0:
		return
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if wdata == null:
			continue
		var spec: WeaponSpec = wdata.get_compiled_spec()
		if spec.chassis_kind == WeaponSpec.ChassisKind.ORBIT:
			continue
		var wid: StringName = wdata.weapon_id
		var used_budget: float = float(_cd_reduced_budget_by_weapon.get(wid, 0.0))
		var allow_cut: float = clampf(2.0 - used_budget, 0.0, cut_sec)
		if allow_cut <= 0.0:
			continue
		_cd_reduced_budget_by_weapon[wid] = used_budget + allow_cut
		var min_floor: float = spec.dash_cd_floor_sec if bool(
			slot["awakened"]
		) else WeaponSpec.HARD_MIN_FIRE_INTERVAL_SEC
		slot["cooldown"] = maxf(min_floor, float(slot["cooldown"]) - allow_cut)


func on_elite_or_miniboss_killed() -> void:
	if player == null:
		return
	action_runner.add_counter(&"elite_kills", 1)
	dispatch_combat_event(CompiledActionGraph.EventType.ON_ELITE_KILL, {"player": player})


func on_player_dash_reduce_cooldowns() -> bool:
	if player == null:
		return false
	var res: Dictionary = dispatch_combat_event(
		CompiledActionGraph.EventType.ON_DASH, {"player": player}
	)
	return bool(res.get("cooldown_reduced", false))


func sync_a08_cores(total_earned_cores: int, is_midnight: bool) -> void:
	if player == null or player.stats == null:
		return
	player.stats.ace_midnight_active = is_midnight
	action_runner.set_counter(&"star_cores_earned", maxi(0, total_earned_cores))
	dispatch_combat_event(
		CompiledActionGraph.EventType.ON_COUNTER_SYNC,
		{"player": player, "is_midnight": is_midnight}
	)


func get_owned_scaling_tags() -> int:
	var mask: int = 0
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot.get("data") as WeaponData
		if wdata == null:
			continue
		mask |= wdata.scaling_tags
		if bool(slot.get("awakened", false)):
			mask |= wdata.awakened_scaling_tags
	return mask


func count_owned_weapons_matching_tags(tag_mask: int) -> int:
	if tag_mask == 0:
		return 0
	return count_owned_weapons_matching_bitset(TagRegistry.from_legacy_mask(tag_mask))


func get_slot_effective_tag_bitset(slot: Dictionary) -> PackedInt64Array:
	var wdata: WeaponData = slot.get("data") as WeaponData
	if wdata == null:
		return TagRegistry.empty_bitset()
	var bits: PackedInt64Array = wdata.get_effective_tag_bitset(bool(slot.get("awakened", false)))
	if (
		bool(slot.get("awakened", false))
		and slot.has("bonus_open_tags")
		and typeof(slot["bonus_open_tags"]) == TYPE_ARRAY
	):
		bits = TagRegistry.bitset_or(bits, TagRegistry.make_bitset(slot["bonus_open_tags"] as Array))
	return bits


func get_owned_tag_bitset() -> PackedInt64Array:
	var out: PackedInt64Array = TagRegistry.empty_bitset()
	for slot: Dictionary in weapon_slots:
		out = TagRegistry.bitset_or(out, get_slot_effective_tag_bitset(slot))
	return out


func count_owned_weapons_matching_bitset(req_bits: PackedInt64Array) -> int:
	if TagRegistry.bitset_is_empty(req_bits):
		return 0
	var count: int = 0
	for slot: Dictionary in weapon_slots:
		var eff_bits: PackedInt64Array = get_slot_effective_tag_bitset(slot)
		if TagRegistry.bitset_has_any(eff_bits, req_bits):
			count += 1
	return count


func resolve_weapon_stats(data: WeaponData, level: int, awakened: bool) -> Dictionary:
	return ChassisExecutor.resolve_stats(data, data.get_compiled_spec(), level, awakened, player)


func record_damage(weapon_id: StringName, amount: float) -> void:
	if weapon_id == &"" or amount <= 0.0:
		return
	damage_by_weapon[weapon_id] = float(damage_by_weapon.get(weapon_id, 0.0)) + amount


func get_damage_report() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var listed_ids: Dictionary = {}
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		listed_ids[wdata.weapon_id] = true
		var label: String = get_slot_display_name(slot)
		rows.append({
			"weapon_id": wdata.weapon_id,
			"name": label,
			"icon": wdata.icon,
			"level": int(slot["level"]),
			"damage": int(round(float(damage_by_weapon.get(wdata.weapon_id, 0.0)))),
			"awakened": bool(slot["awakened"]),
		})
	for ace_k: Variant in owned_aces.keys():
		var aid: StringName = ace_k as StringName
		if listed_ids.has(aid):
			continue
		var ace_dmg: int = int(round(float(damage_by_weapon.get(aid, 0.0))))
		if ace_dmg > 0:
			var ace_obj: AceSealData = owned_aces[aid] as AceSealData
			rows.append({
				"weapon_id": aid,
				"name": ace_obj.display_name if ace_obj != null else String(aid),
				"icon": ace_obj.icon if ace_obj != null else null,
				"level": 1,
				"damage": ace_dmg,
				"awakened": true,
			})
	return rows


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.hub_mode:
		return
	if player.get_health_component().is_dead:
		return
	if firing_disabled or transition_locked:
		return

	action_runner.tick_timers(delta)
	if not _cd_reduced_budget_by_weapon.is_empty():
		_cd_budget_decay_accum += delta
		if _cd_budget_decay_accum >= 0.25:
			var decay_amt: float = _cd_budget_decay_accum * 2.0
			_cd_budget_decay_accum = 0.0
			var clear_keys: Array[StringName] = []
			for k_v: Variant in _cd_reduced_budget_by_weapon.keys():
				var k_sn: StringName = k_v as StringName
				var next_b: float = float(_cd_reduced_budget_by_weapon[k_sn]) - decay_amt
				if next_b <= 0.0:
					clear_keys.append(k_sn)
				else:
					_cd_reduced_budget_by_weapon[k_sn] = next_b
			for ck: StringName in clear_keys:
				_cd_reduced_budget_by_weapon.erase(ck)

	_tick_orbit_icd(delta)
	_tick_pending_sword_shots(delta)
	_tick_companion_orbit_visuals(delta)
	var atk_spd: float = player.stats.get_attack_speed()

	for slot: Dictionary in weapon_slots:
		if bool(slot.get("disabled", false)):
			continue
		var wdata: WeaponData = slot["data"] as WeaponData
		var spec: WeaponSpec = wdata.get_compiled_spec()
		var lvl: int = int(slot["level"])
		var awakened: bool = bool(slot["awakened"])
		if spec.chassis_kind == WeaponSpec.ChassisKind.ORBIT:
			_process_orbit_weapon(wdata, lvl, awakened, delta)
			continue

		var density_mult: float = 1.0
		if spec.density_accel_per_enemy > 0.0 and spec.density_accel_cap > 0.0:
			var light_r: float = player.stats.get_light_radius()
			var near_cnt: int = _collect_candidates_circle_ground(
				player.global_position, light_r, false
			).size()
			var density_bonus: float = minf(
				spec.density_accel_cap, float(near_cnt) * spec.density_accel_per_enemy
			)
			density_mult = 1.0 + density_bonus

		var cd_rate: float = atk_spd * density_mult
		var cd: float = float(slot["cooldown"]) - delta * cd_rate
		if cd <= 0.0:
			if spec.require_target_in_range:
				if _find_nearest_enemy(wdata.base_range * 1.15) == null:
					slot["cooldown"] = spec.empty_retry_sec
					continue
			_fire_weapon(wdata, lvl, awakened)
			var resolved_cd: Dictionary = resolve_weapon_stats(wdata, lvl, awakened)
			slot["cooldown"] = ChassisExecutor.compute_next_slot_cooldown(
				float(resolved_cd["cooldown"]), atk_spd, density_mult, spec
			)
		else:
			slot["cooldown"] = cd


func _fire_weapon(data: WeaponData, level: int, awakened: bool) -> void:
	var spec: WeaponSpec = data.get_compiled_spec()
	var r: Dictionary = ChassisExecutor.resolve_stats(data, spec, level, awakened, player)
	var syn_mult: float = get_synergy_damage_mult(data.weapon_id)
	if syn_mult > 1.001:
		r["dmg_mult"] = float(r.get("dmg_mult", 1.0)) * syn_mult
	ChassisExecutor.execute_fire(self, data, spec, level, awakened, r)


func _process_orbit_weapon(data: WeaponData, level: int, awakened: bool, delta: float) -> void:
	var orb_count: int = _get_orbit_orb_count(data, level, awakened)
	if _orbit_orbs.size() != orb_count:
		_rebuild_orbit_visuals()

	var w_bits: PackedInt64Array = data.get_effective_tag_bitset(awakened)
	var cdr: float = player.stats.get_cdr(w_bits)
	var atk_spd: float = player.stats.get_attack_speed(w_bits)
	var spin_base: float = (
		SkillBalance.ORBIT_SPIN_SPEED_AWAKENED
		if awakened
		else SkillBalance.ORBIT_SPIN_SPEED_NORMAL
	)
	var spin_speed: float = spin_base * (1.0 + cdr) * (1.0 + maxf(0.0, atk_spd - 1.0) * 0.45)
	_orbit_angle += delta * spin_speed
	var orbit_radius: float = data.base_range * player.stats.get_skill_area(w_bits) * (
		SkillBalance.ORBIT_AWAKENED_RANGE_MULT
		if awakened
		else 1.0
	)
	var center: Vector2 = player.get_body_center_global()
	var hit_radius: float = data.base_radius * player.stats.get_skill_area(w_bits)
	var dmg_mult: float = data.base_damage_mult + float(level - 1) * data.damage_mult_per_level
	if awakened:
		dmg_mult *= data.get_compiled_spec().awakened_dmg_mult
	dmg_mult *= get_synergy_damage_mult(data.weapon_id)
	var eff_orbit_icd: float = maxf(
		SkillBalance.ORBIT_HIT_ICD_MIN_SEC, SkillBalance.ORBIT_HIT_ICD_SEC * (1.0 - cdr)
	)

	var base_scale: float = 1.20 if awakened else 1.0
	var max_orb_reach: float = orbit_radius + hit_radius + 32.0
	var enemies_near: Array[EnemyBase] = _collect_candidates_circle_torso(center, max_orb_reach, false)
	for i: int in range(_orbit_orbs.size()):
		var ang: float = _orbit_angle + float(i) * TAU / maxf(float(orb_count), 1.0)
		var cos_a: float = cos(ang)
		var sin_a: float = sin(ang)
		var orb_pos: Vector2 = center + Vector2(cos_a * orbit_radius, sin_a * orbit_radius * 0.62)
		var tangent_dir: Vector2 = Vector2(-sin_a, cos_a * 0.62).normalized()
		var depth_z: int = -1 if sin_a < 0.0 else 12
		var depth_s: float = base_scale * lerpf(0.86, 1.10, (sin_a + 1.0) * 0.5)
		_orbit_orbs[i].update_orbit_state(orb_pos, tangent_dir, depth_z, depth_s, delta)

		for enemy: EnemyBase in enemies_near:
			if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
				continue
			var enemy_id: int = (
				enemy.spawn_serial_id
				if enemy.spawn_serial_id > 0
				else enemy.get_instance_id()
			)
			if _orbit_hit_icd.has(enemy_id):
				continue
			var torso: Vector2 = enemy.get_torso_global_position()
			if orb_pos.distance_to(torso) <= hit_radius + 18.0:
				_orbit_hit_icd[enemy_id] = eff_orbit_icd
				var roll: Dictionary = player.stats.compute_hit_damage(dmg_mult, rng, w_bits)
				var hurtbox: HurtboxComponent = enemy.get_hurtbox()
				if hurtbox != null:
					var kb_dir: Vector2 = (torso - center).normalized() * data.knockback
					orbit_hit_requested.emit(
						hurtbox, float(roll["damage"]), bool(roll["is_crit"]), kb_dir, data.weapon_id, orb_pos
					)


func _get_orbit_orb_count(data: WeaponData, level: int, awakened: bool) -> int:
	var w_bits: PackedInt64Array = data.get_effective_tag_bitset(awakened)
	var base: int = data.base_projectiles + int(
		floor(float(level) * 0.5)
	) + player.stats.get_extra_projectiles(w_bits)
	if awakened:
		base += SkillBalance.ORBIT_AWAKENED_EXTRA_ORBS
	return clampi(base, 1, SkillBalance.ORBIT_MAX_ORBS)


func _rebuild_orbit_visuals() -> void:
	_clear_orbit_visuals()
	if _orbit_root == null or player == null:
		return
	for slot: Dictionary in weapon_slots:
		var wdata: WeaponData = slot["data"] as WeaponData
		if (
			wdata == null
			or wdata.get_compiled_spec().companion_visual != WeaponSpec.CompanionVisualKind.ORBIT_ORBS
		):
			continue
		var awakened: bool = bool(slot["awakened"])
		var cnt: int = _get_orbit_orb_count(wdata, int(slot["level"]), awakened)
		for i: int in range(cnt):
			var orb: OrbitFireOrb = ORBIT_ORB_SCENE.instantiate() as OrbitFireOrb
			_orbit_root.add_child(orb)
			orb.set_phase_offset(i, awakened)
			_orbit_orbs.append(orb)
	_sync_orbit_visibility()


func _sync_orbit_visibility() -> void:
	var show_orbs: bool = not firing_disabled
	if show_orbs:
		var orbit_enabled: bool = false
		for slot: Dictionary in weapon_slots:
			var wdata: WeaponData = slot["data"] as WeaponData
			if (
				wdata != null
				and wdata.get_compiled_spec().companion_visual == WeaponSpec.CompanionVisualKind.ORBIT_ORBS
			):
				if not bool(slot.get("disabled", false)):
					orbit_enabled = true
					break
		show_orbs = orbit_enabled
	for orb: OrbitFireOrb in _orbit_orbs:
		if is_instance_valid(orb):
			orb.visible = show_orbs


func _clear_orbit_visuals() -> void:
	for orb: OrbitFireOrb in _orbit_orbs:
		if is_instance_valid(orb):
			orb.queue_free()
	_orbit_orbs.clear()


func _tick_orbit_icd(delta: float) -> void:
	if not _orbit_hit_icd.is_empty():
		var done: Array = []
		for key: Variant in _orbit_hit_icd.keys():
			var rem: float = float(_orbit_hit_icd[key]) - delta
			if rem <= 0.0:
				done.append(key)
			else:
				_orbit_hit_icd[key] = rem
		for key: Variant in done:
			_orbit_hit_icd.erase(key)
	if not _beacon_beam_icd.is_empty():
		var b_done: Array = []
		for key: Variant in _beacon_beam_icd.keys():
			var rem: float = float(_beacon_beam_icd[key]) - delta
			if rem <= 0.0:
				b_done.append(key)
			else:
				_beacon_beam_icd[key] = rem
		for key: Variant in b_done:
			_beacon_beam_icd.erase(key)


func _bind_static_orbit_slots() -> void:
	_sword_arch_nodes.clear()
	_beacon_lantern_nodes.clear()
	_beacon_beam_nodes.clear()
	_swords_hidden = true
	_beacons_hidden = true
	if _orbit_root == null:
		return
	var arch_root: Node = _orbit_root.get_node_or_null("SwordArchSlots")
	if arch_root != null:
		for i: int in range(6):
			var sp: AnimatedSprite2D = arch_root.get_node_or_null("SwordSlot%d" % i) as AnimatedSprite2D
			if sp != null:
				sp.visible = false
				_sword_arch_nodes.append(sp)
	var beacon_root: Node = _orbit_root.get_node_or_null("BeaconLanternSlots")
	if beacon_root != null:
		for i: int in range(4):
			var lp: AnimatedSprite2D = beacon_root.get_node_or_null("Lantern%d" % i) as AnimatedSprite2D
			if lp != null:
				lp.visible = false
				_beacon_lantern_nodes.append(lp)
			var bm: Sprite2D = beacon_root.get_node_or_null("Beam%d" % i) as Sprite2D
			if bm != null:
				bm.visible = false
				_beacon_beam_nodes.append(bm)


func _tick_pending_sword_shots(delta: float) -> void:
	if _pending_sword_shots.is_empty():
		return
	var remaining: Array[Dictionary] = []
	var origin: Vector2 = player.get_weapon_anchor_global()
	for shot: Dictionary in _pending_sword_shots:
		var d: float = float(shot["delay"]) - delta
		if d > 0.0:
			shot["delay"] = d
			remaining.append(shot)
			continue
		var spawn_pos: Vector2 = player.global_position + (shot["arch_offset"] as Vector2)
		var tgt: EnemyBase = shot.get("target") as EnemyBase
		var s_dir: Vector2 = shot["fallback_dir"] as Vector2
		if tgt != null and is_instance_valid(tgt) and tgt.visible and not tgt.is_amber_frozen():
			s_dir = (tgt.get_torso_global_position() - spawn_pos).normalized()
		elif origin.length_squared() > 0.0:
			var repl: EnemyBase = _find_highest_threat_enemy(560.0, spawn_pos)
			if repl != null:
				s_dir = (repl.get_torso_global_position() - spawn_pos).normalized()
		AudioManager.play_sfx_named("fire_bolt", "SFX_Weapon", 0.05, -6.5, 1.32)
		friendly_projectile_requested.emit({
			"origin": spawn_pos,
			"dir": s_dir,
			"speed": float(shot["speed"]),
			"damage": float(shot["damage"]),
			"is_crit": bool(shot["is_crit"]),
			"knockback": float(shot["knockback"]),
			"pierce": int(shot["pierce"]),
			"infinite_pierce": false,
			"motion_type": CombatProjectile.MotionType.STRAIGHT,
			"weapon_id": shot["weapon_id"] as StringName,
			"lifetime": float(shot.get("lifetime", SkillBalance.SWORD_LIFETIME_SEC)),
			"scale": float(shot["scale"]),
			"is_finale_sword": bool(shot["is_finale_sword"]),
			"area_mult": float(shot["area_mult"]),
			"tint": shot.get("tint", Color(0.92, 0.98, 1.0, 0.98)) as Color,
			"apply_status_id": shot.get("apply_status_id", &"") as StringName,
			"apply_status_duration": float(shot.get("apply_status_duration", 0.0)),
			"apply_status_magnitude": float(shot.get("apply_status_magnitude", 0.0)),
			"cuts_enemy_light_orbs": bool(shot.get("cuts_enemy_light_orbs", false)),
			"custom_texture": shot.get("custom_texture") as Texture2D,
		})
	_pending_sword_shots = remaining


func _find_slot_by_companion_visual(comp_kind: int) -> int:
	for i: int in range(weapon_slots.size()):
		var wdata: WeaponData = weapon_slots[i]["data"] as WeaponData
		if wdata != null and wdata.get_compiled_spec().companion_visual == comp_kind:
			return i
	return -1


func _tick_companion_orbit_visuals(delta: float) -> void:
	# 1. Back-upper fan arch companion (`COMPANION_BACK_ARCH_SWORDS`, z=-1)
	var sword_idx: int = _find_slot_by_companion_visual(
		WeaponSpec.CompanionVisualKind.BACK_ARCH_SWORDS
	)
	var show_swords: bool = sword_idx >= 0 and not bool(weapon_slots[sword_idx].get("disabled", false))
	if not show_swords:
		if not _swords_hidden:
			for sp: AnimatedSprite2D in _sword_arch_nodes:
				sp.visible = false
			_swords_hidden = true
	else:
		_swords_hidden = false
		var sword_slot: Dictionary = weapon_slots[sword_idx]
		var sr: Dictionary = resolve_weapon_stats(
			sword_slot["data"] as WeaponData, int(sword_slot["level"]), bool(sword_slot["awakened"])
		)
		var sword_cnt: int = mini(int(sr["total_proj"]), _sword_arch_nodes.size())
		for i: int in range(_sword_arch_nodes.size()):
			var sp: AnimatedSprite2D = _sword_arch_nodes[i]
			if i < sword_cnt:
				var frac: float = float(i) - float(sword_cnt - 1) * 0.5
				var bob: float = sin(_beacon_angle * 2.4 + float(i) * 0.9) * 2.5
				sp.global_position = player.global_position + Vector2(
					frac * 14.0, -50.0 - absf(frac) * 4.0 + bob
				)
				sp.rotation = -PI * 0.5 + frac * 0.14
				sp.visible = true
				if not sp.is_playing():
					sp.play(&"w14_star_sword")
			else:
				sp.visible = false

	# 2. Mid-ring brass lanterns (`COMPANION_MID_RING_LANTERNS`, r=52px, z=-1/11) + Awakened Q Overload
	# golden beams
	_beacon_angle += delta * 1.75
	var beacon_idx: int = _find_slot_by_companion_visual(
		WeaponSpec.CompanionVisualKind.MID_RING_LANTERNS
	)
	var show_beacons: bool = beacon_idx >= 0 and not bool(
		weapon_slots[beacon_idx].get("disabled", false)
	)
	if not show_beacons:
		if not _beacons_hidden:
			for i: int in range(_beacon_lantern_nodes.size()):
				_beacon_lantern_nodes[i].visible = false
				if i < _beacon_beam_nodes.size() and _beacon_beam_nodes[i] != null:
					_beacon_beam_nodes[i].visible = false
			_beacons_hidden = true
		return

	_beacons_hidden = false
	var center: Vector2 = player.get_body_center_global()
	var beacon_slot: Dictionary = weapon_slots[beacon_idx]
	var beacon_wdata: WeaponData = beacon_slot["data"] as WeaponData
	var b_awakened: bool = bool(beacon_slot["awakened"])
	var b_stats: Dictionary = resolve_weapon_stats(beacon_wdata, int(beacon_slot["level"]), b_awakened)
	var lantern_cnt: int = mini(int(b_stats["total_proj"]), _beacon_lantern_nodes.size())
	var overload_beams_active: bool = b_awakened and player.overload_timer > 0.0
	var beam_target: EnemyBase = _find_highest_threat_enemy(
		540.0, center
	) if overload_beams_active else null
	for i: int in range(_beacon_lantern_nodes.size()):
		var lp: AnimatedSprite2D = _beacon_lantern_nodes[i]
		var bm: Sprite2D = _beacon_beam_nodes[i] if i < _beacon_beam_nodes.size() else null
		if i < lantern_cnt:
			var ang: float = _beacon_angle + float(i) * TAU / maxf(float(lantern_cnt), 1.0)
			var pos: Vector2 = center + Vector2(
				cos(ang) * SkillBalance.BEACON_ORBIT_RADIUS_PX,
				sin(ang) * SkillBalance.BEACON_ORBIT_RADIUS_PX * 0.62
			)
			lp.global_position = pos
			lp.z_index = -1 if sin(ang) < 0.0 else 11
			lp.visible = true
			if not lp.is_playing():
				lp.play(&"w18_beacon_lantern")
			if bm != null:
				if overload_beams_active:
					var b_dir: Vector2 = Vector2.RIGHT.rotated(ang)
					if beam_target != null and is_instance_valid(beam_target) and beam_target.visible:
						b_dir = (beam_target.get_torso_global_position() - pos).normalized()
					var b_len: float = 440.0
					bm.global_position = pos + b_dir * (b_len * 0.5)
					bm.rotation = b_dir.angle()
					bm.scale = Vector2(b_len / 52.0, 1.0)
					bm.visible = true
					_sweep_beacon_overload_beam(pos, pos + b_dir * b_len, b_stats, beacon_wdata.weapon_id)
				else:
					bm.visible = false
		else:
			lp.visible = false
			if bm != null:
				bm.visible = false


func _sweep_beacon_overload_beam(
	p0: Vector2, p1: Vector2, b_stats: Dictionary, beam_weapon_id: StringName
) -> void:
	var mid: Vector2 = (p0 + p1) * 0.5
	var half_len: float = p0.distance_to(p1) * 0.5 + 24.0
	var candidates: Array[EnemyBase] = _collect_candidates_circle_torso(mid, half_len, false)
	var dmg_mult: float = float(
		b_stats.get("dmg_mult", 1.0)
	) * SkillBalance.BEACON_OVERLOAD_BEAM_DMG_MULT
	var w_bits: PackedInt64Array = b_stats.get(
		"tag_bitset", TagRegistry.empty_bitset()
	) as PackedInt64Array
	for enemy: EnemyBase in candidates:
		if not is_instance_valid(enemy) or not enemy.visible or enemy.is_amber_frozen():
			continue
		var eid: int = enemy.spawn_serial_id if enemy.spawn_serial_id > 0 else enemy.get_instance_id()
		if _beacon_beam_icd.has(eid):
			continue
		var torso: Vector2 = enemy.get_torso_global_position()
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(torso, p0, p1)
		if torso.distance_to(closest) <= SkillBalance.BEACON_OVERLOAD_BEAM_WIDTH_PX + 14.0:
			_beacon_beam_icd[eid] = SkillBalance.BEACON_OVERLOAD_BEAM_ICD_SEC
			var roll: Dictionary = player.stats.compute_hit_damage(dmg_mult, rng, w_bits)
			var hb: HurtboxComponent = enemy.get_hurtbox()
			if hb != null:
				orbit_hit_requested.emit(
					hb, float(roll["damage"]), bool(roll["is_crit"]), Vector2.ZERO, beam_weapon_id, closest
				)


func _count_active_weapon_projectiles(wid: StringName) -> int:
	if not _has_projectiles_ref:
		return 0
	var c: int = 0
	for proj: CombatProjectile in _projectiles_ref:
		if (
			proj != null
			and is_instance_valid(proj)
			and proj.visible
			and not proj.is_enemy
			and proj.weapon_id == wid
		):
			c += 1
	return c


func _find_highest_threat_enemy(max_range: float, origin: Vector2) -> EnemyBase:
	var candidates: Array[EnemyBase] = _collect_candidates_circle_torso(origin, max_range, false)
	return GeometryOps.find_highest_threat_enemy(origin, candidates)


func _find_nearest_enemy(
	max_dist: float,
	prefer_los: bool = false,
	los_origin: Vector2 = Vector2.ZERO
) -> EnemyBase:
	var p_pos: Vector2 = player.global_position
	var ray_from: Vector2 = (
		los_origin
		if los_origin != Vector2.ZERO
		else player.get_weapon_anchor_global()
	)
	var pool: Array[EnemyBase] = _collect_candidates_circle_ground(p_pos, max_dist, false)
	return GeometryOps.find_nearest_enemy(
		p_pos, ray_from, max_dist, prefer_los, pool, _stage_ref, player
	)


func _find_nearby_enemies(
	max_dist: float,
	max_count: int,
	prefer_los: bool = false,
	los_origin: Vector2 = Vector2.ZERO
) -> Array[EnemyBase]:
	var p_pos: Vector2 = player.global_position
	var ray_from: Vector2 = (
		los_origin
		if los_origin != Vector2.ZERO
		else player.get_weapon_anchor_global()
	)
	var pool: Array[EnemyBase] = _collect_candidates_circle_torso(p_pos, max_dist, false)
	return GeometryOps.find_nearby_enemies(
		p_pos, ray_from, max_dist, max_count, prefer_los, pool, _stage_ref, player
	)


func _pick_thunder_spire_targets(
	max_dist: float,
	spire_radius: float,
	count: int,
	fallback_dir: Vector2,
	avoid_active_positions: Array[Vector2] = [],
	history_is_flask: bool = false,
	sep_radius_mult_override: float = -1.0
) -> Array[Dictionary]:
	var p_pos: Vector2 = player.global_position
	var live_avoid: Array[Vector2] = []
	for ap: Vector2 in avoid_active_positions:
		live_avoid.append(ap)
	if (
		not history_is_flask
		and _thunder_spire_field != null
		and is_instance_valid(_thunder_spire_field)
	):
		if _thunder_spire_field.has_method("get_active_spire_positions"):
			var live_raw: Variant = _thunder_spire_field.call("get_active_spire_positions", 0.45)
			if live_raw is Array:
				for p_v: Variant in live_raw as Array:
					if p_v is Vector2:
						live_avoid.append(p_v as Vector2)
	elif history_is_flask and _oil_flask_field != null and is_instance_valid(_oil_flask_field):
		if _oil_flask_field.has_method("get_active_pool_positions"):
			var live_pools: Variant = _oil_flask_field.call("get_active_pool_positions", 0.45)
			if live_pools is Array:
				for p_v2: Variant in live_pools as Array:
					if p_v2 is Vector2:
						live_avoid.append(p_v2 as Vector2)

	var in_range_pool: Array[EnemyBase] = _collect_candidates_circle_ground(
		p_pos, max_dist + 8.0, false
	).duplicate()
	var outer_pool: Array[EnemyBase] = _collect_candidates_circle_ground(
		p_pos, max_dist * 3.2 + 8.0, false
	).duplicate()
	var prev_hist: Array[Vector2] = (
		_last_flask_positions if history_is_flask else _last_thunder_positions
	)
	var picked_pack: Dictionary = GeometryOps.ellipse_repulsion_pick(
		p_pos,
		max_dist,
		spire_radius,
		count,
		fallback_dir,
		in_range_pool,
		outer_pool,
		live_avoid,
		prev_hist,
		rng,
		_spatial_grid,
		sep_radius_mult_override
	)
	var placed_list: Array[Vector2] = picked_pack["placed"] as Array[Vector2]
	if history_is_flask:
		_last_flask_positions = placed_list.duplicate()
	else:
		_last_thunder_positions = placed_list.duplicate()
	return picked_pack["results"] as Array[Dictionary]
