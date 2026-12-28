class_name HubNpcSpawner
extends Node2D
## Unified Scene-First Living-Harbor NPC Roster & Patrol Spawner (Overhaul V2.1).
## Supports:
## - Unified Port Noctis Harbor (up to 18 static HubNpc slots mapped to Marker2D stations + Patrol0..2)
## - Compact Starfall Tavern (<= 8 static slots, live round-table companion seating + anti-monologue)
## - H9 Cellar & H5 Underchannel
## - Zero runtime Node.new(), zero doppelgangers, lin_qi strictly isolated, active hero never duplicated.

signal npc_interacted(npc_data: Dictionary, npc_node: HubNpc)

const MAX_VISIBLE_NPCS: int = 24
const OUTPOST_HUB_IDS: Array[String] = [
	"h6_wisteria_lighthouse",
	"h7_driftwood_flotilla",
	"h8_starwatch_spire",
]
const PLAYABLE_IDS: Array[String] = ["yao", "aland", "beryl", "shuoxing"]

## Unified Harbor functional station coordinates (matched to W1 V6 2560x1664 dry walkable tiles)
const HARBOR_NAMED_ANCHORS: Dictionary = {
	"guild_fishmaster": Vector2(928, 1328),
	"captain_xicheng": Vector2(1408, 648),
	"rival_chixiao": Vector2(1464, 216),
	"ek_widow_mei": Vector2(1360, 216),
	"elder_cangji": Vector2(464, 628),
	"os_scholar_lin": Vector2(640, 616),
}

const HUB_NAMED_ANCHORS: Dictionary = {
	"h1_starfall_tavern": {
		"wuzhong": Vector2(306, 464),
		"shuoxing": Vector2(430, 464),
		"aland": Vector2(324, 524),
		"klo": Vector2(892, 528),
		"yao": Vector2(368, 424),
		"beryl": Vector2(944, 268),
		"sf_bartender_mu": Vector2(840, 256),
		"sf_veteran_shen": Vector2(528, 296),
	},
	"port_noctis_harbor": HARBOR_NAMED_ANCHORS,
	"h5_underchannel_market": {
		"queen_moya": Vector2(152, 376),
		"bm_scribe_ye": Vector2(856, 376),
		"crowd_h5_07": Vector2(216, 624),
		"crowd_h5_01": Vector2(1064, 624),
		"crowd_h5_02": Vector2(1064, 624),
		"crowd_h5_06": Vector2(1064, 624),
	},
	"h9_tavern_cellar": {},
}

const HUB_ANCHORS: Dictionary = {
	"h1_starfall_tavern": [
		Vector2(306, 464), Vector2(430, 464), Vector2(324, 524), Vector2(892, 528),
		Vector2(944, 268), Vector2(840, 256), Vector2(528, 296), Vector2(864, 412),
	],
	"port_noctis_harbor": [
		Vector2(928, 1328), Vector2(1408, 648), Vector2(1464, 216), Vector2(1360, 216),
		Vector2(464, 628), Vector2(640, 616), Vector2(904, 1112), Vector2(1016, 1152),
		Vector2(1184, 1124), Vector2(1288, 1084), Vector2(1388, 864), Vector2(1428, 1032),
		Vector2(1624, 1096), Vector2(1776, 1064), Vector2(1936, 1104), Vector2(2096, 1068),
		Vector2(1712, 996), Vector2(1912, 984), Vector2(768, 1296), Vector2(1216, 1328),
		Vector2(1408, 1296), Vector2(1600, 1332), Vector2(1792, 1300), Vector2(1984, 1336),
	],
	"h5_underchannel_market": [
		Vector2(152, 376), Vector2(856, 376), Vector2(216, 624), Vector2(1064, 624),
		Vector2(544, 616), Vector2(736, 616), Vector2(480, 384), Vector2(1128, 488),
	],
	"h9_tavern_cellar": [
		Vector2(468, 360), Vector2(880, 360), Vector2(640, 564), Vector2(416, 540),
	],
}

@export var hub_id: String = "h1_starfall_tavern"
@export var excluded_npc_ids: PackedStringArray = PackedStringArray()
@export var station_markers_path: NodePath = NodePath("")

var _active_roster: Array[Dictionary] = []
var _crowd_atlas: Texture2D = null


func _ready() -> void:
	for ch: Node in get_children():
		if ch is HubNpc:
			var npc_node: HubNpc = ch as HubNpc
			if not npc_node.npc_interacted.is_connected(_on_slot_npc_interacted):
				npc_node.npc_interacted.connect(_on_slot_npc_interacted)
	if not EventBus.meta_profile_changed.is_connected(_on_meta_profile_changed):
		EventBus.meta_profile_changed.connect(_on_meta_profile_changed)
	refresh_roster()


func _on_meta_profile_changed() -> void:
	if is_inside_tree():
		refresh_roster()


func _on_slot_npc_interacted(npc_data: Dictionary, npc_node: HubNpc) -> void:
	npc_interacted.emit(npc_data, npc_node)


func _collect_scene_stations() -> Dictionary:
	## Reads static Marker2D stations & their Patrol0..Patrol2 children from scene (Scene-First).
	var stations: Dictionary = {}
	if station_markers_path.is_empty():
		return stations
	var root_m: Node = get_node_or_null(station_markers_path)
	if root_m == null:
		return stations
	for ch: Node in root_m.get_children():
		if not (ch is Marker2D):
			continue
		var m: Marker2D = ch as Marker2D
		var pts: Array[Vector2] = [m.position]
		for sub: Node in m.get_children():
			if sub is Marker2D:
				pts.append(m.position + (sub as Marker2D).position)
		stations[str(m.name)] = {"pos": m.position, "patrol": pts}
	return stations


func refresh_roster() -> Array[Dictionary]:
	var norm_id: String = HubQuestDirector.normalize_hub_scene_id(hub_id)
	var computed: Array[Dictionary] = compute_hub_roster(norm_id)
	var filtered: Array[Dictionary] = []
	for npc: Dictionary in computed:
		var nid: String = str(npc.get("id", ""))
		if excluded_npc_ids.has(nid):
			continue
		filtered.append(npc)
	_active_roster = filtered

	var scene_stations: Dictionary = _collect_scene_stations()
	var named_map: Dictionary = HUB_NAMED_ANCHORS.get(norm_id, {}) as Dictionary
	var anchors: Array = HUB_ANCHORS.get(norm_id, HUB_ANCHORS["h1_starfall_tavern"]) as Array
	var used_positions: Array[Vector2] = []
	var named_slots: Dictionary = {}
	var dynamic_slots: Array[HubNpc] = []
	for ch: Node in get_children():
		if not (ch is HubNpc):
			continue
		var slot: HubNpc = ch as HubNpc
		if not slot.preset_npc_id.is_empty():
			named_slots[slot.preset_npc_id] = slot
		else:
			dynamic_slots.append(slot)

	var used_named: Dictionary = {}
	var dyn_idx: int = 0
	var fallback_idx: int = 0
	var placed_count: int = 0

	for i: int in range(_active_roster.size()):
		if placed_count >= MAX_VISIBLE_NPCS:
			break
		var npc: Dictionary = _active_roster[i]
		var nid: String = str(npc.get("id", ""))
		var patrol_pts: Array[Vector2] = []
		if named_slots.has(nid) and not used_named.has(nid):
			# True Scene-First: preserve the designer-authored scene position on the named HubNpc!
			var named_node: HubNpc = named_slots[nid] as HubNpc
			var scene_pos: Vector2 = named_node.position
			if scene_stations.has(nid):
				var st_n: Dictionary = scene_stations[nid] as Dictionary
				patrol_pts = (st_n["patrol"] as Array[Vector2]).duplicate()
			used_positions.append(scene_pos)
			used_named[nid] = true
			named_node.setup_npc(npc, placed_count, scene_pos, _crowd_atlas, patrol_pts)
			placed_count += 1
			continue

		if dyn_idx >= dynamic_slots.size():
			continue
		var npc_slot: HubNpc = dynamic_slots[dyn_idx]
		dyn_idx += 1
		var anchor_pos: Vector2 = Vector2.ZERO
		if scene_stations.has(nid):
			var st: Dictionary = scene_stations[nid] as Dictionary
			anchor_pos = st["pos"] as Vector2
			patrol_pts = (st["patrol"] as Array[Vector2]).duplicate()
		elif named_map.has(nid):
			anchor_pos = named_map[nid] as Vector2
		elif npc_slot.position.length_squared() > 1.0:
			# Respect non-zero scene-authored position on a guest/visitor slot
			anchor_pos = npc_slot.position
		else:
			var picked: bool = false
			var slot_key: String = "Slot_%02d" % i
			if scene_stations.has(slot_key):
				var st_s: Dictionary = scene_stations[slot_key] as Dictionary
				var cand_s: Vector2 = st_s["pos"] as Vector2
				var overlaps_s: bool = false
				for used: Vector2 in used_positions:
					if used.distance_to(cand_s) < 64.0:
						overlaps_s = true
						break
				if not overlaps_s:
					anchor_pos = cand_s
					patrol_pts = (st_s["patrol"] as Array[Vector2]).duplicate()
					picked = true
			if not picked:
				for tries: int in range(anchors.size()):
					var cand: Vector2 = anchors[(fallback_idx + tries) % anchors.size()] as Vector2
					var overlaps: bool = false
					for used: Vector2 in used_positions:
						if used.distance_to(cand) < 64.0:
							overlaps = true
							break
					if not overlaps:
						anchor_pos = cand
						fallback_idx = (fallback_idx + tries + 1) % anchors.size()
						picked = true
						break
			if not picked:
				anchor_pos = anchors[i % anchors.size()] as Vector2
		used_positions.append(anchor_pos)
		npc_slot.setup_npc(npc, placed_count, anchor_pos, _crowd_atlas, patrol_pts)
		placed_count += 1

	# Deactivate any scene-placed named NPCs not active right now (e.g. active hero or locked ally)
	for preset_id: Variant in named_slots.keys():
		var pid_str: String = str(preset_id)
		if not used_named.has(pid_str):
			(named_slots[pid_str] as HubNpc).deactivate()
	# Deactivate unused dynamic overflow slots
	for j: int in range(dyn_idx, dynamic_slots.size()):
		dynamic_slots[j].deactivate()
	return _active_roster


func refresh_quest_markers(
	pending_ids: Array[String], primary_npc_id: String = "", turn_in_npc_id: String = ""
) -> void:
	for ch: Node in get_children():
		if not (ch is HubNpc):
			continue
		var npc_slot: HubNpc = ch as HubNpc
		if not npc_slot.visible:
			continue
		var nid: String = npc_slot.get_npc_id()
		if not turn_in_npc_id.is_empty() and nid == turn_in_npc_id:
			npc_slot.set_quest_marker("?_gold")
		elif pending_ids.has(nid):
			npc_slot.set_quest_marker("!")
		elif not primary_npc_id.is_empty() and nid == primary_npc_id:
			npc_slot.set_quest_marker("?")
		else:
			npc_slot.set_quest_marker("")


func get_npc_node(npc_id: String) -> HubNpc:
	for ch: Node in get_children():
		if ch is HubNpc and (ch as HubNpc).visible and (ch as HubNpc).get_npc_id() == npc_id:
			return ch as HubNpc
	return null


func get_active_roster() -> Array[Dictionary]:
	return _active_roster.duplicate(true)


func get_visible_count() -> int:
	return _active_roster.size()


static func compute_hub_roster(target_hub_id: String) -> Array[Dictionary]:
	# Iron law 1: Outside-dome coastal outposts ALWAYS have 0 permanent residents
	if OUTPOST_HUB_IDS.has(target_hub_id):
		return []
	StoryDirector.ensure_initialized()
	var norm_hub: String = HubQuestDirector.normalize_hub_scene_id(target_hub_id)
	var all_npcs: Array[Dictionary] = StoryDirector.get_all_npcs()
	var active_char: String = str(GameState.get_active_character_id())
	var era: int = StoryDirector.get_current_era()
	var night_num: int = maxi(1, int(GameState.meta.get("night_count", 0)) + 1)
	var rank: int = GameState.get_bounty_rank()

	var mandatory: Array[Dictionary] = []
	var tier3_pool: Array[Dictionary] = []
	var seen_ids: Dictionary = {}

	# In Starfall Tavern: seat all unlocked non-active playable companions + tavern regulars
	if norm_hub == "h1_starfall_tavern":
		for cid: String in PLAYABLE_IDS:
			if cid == active_char:
				continue
			if GameState.is_character_unlocked(StringName(cid)) or cid in ["wuzhong", "shuoxing", "beryl"]:
				var cp: Dictionary = StoryDirector.get_npc_profile(cid)
				if not cp.is_empty() and not seen_ids.has(cid):
					mandatory.append(cp)
					seen_ids[cid] = true

	for raw_npc: Dictionary in all_npcs:
		var nid: String = str(raw_npc.get("id", ""))
		if nid.is_empty() or seen_ids.has(nid):
			continue
		# Iron law 2: lin_qi strictly isolated to time_seam_2359
		if nid == "lin_qi" or str(raw_npc.get("hub_id", "")) == "time_seam_2359":
			continue
		# Iron law 3: Anti-monologue — never spawn the active playable character as an NPC
		if nid == active_char and PLAYABLE_IDS.has(nid):
			continue
		# Timeline consistency (04 §4): Rival Chixiao enters port officially when rank <= 8 && night >= 3 (or era >= 1)
		if nid == "rival_chixiao" and rank > 8 and night_num < 3 and era == 0:
			continue
		var raw_hub: String = str(raw_npc.get("hub_id", ""))
		if HubQuestDirector.normalize_hub_scene_id(raw_hub) != norm_hub:
			continue
		var tier: int = int(raw_npc.get("tier", 3))
		if tier <= 2:
			mandatory.append(raw_npc.duplicate(true))
			seen_ids[nid] = true
		else:
			tier3_pool.append(raw_npc.duplicate(true))

	# Dynamic Migration: E14 salvaged hunter 80% discount stall in Z2 Harbor Bazaar
	if norm_hub == "port_noctis_harbor":
		var wm: Dictionary = GameState.meta.get("world_memory", {}) as Dictionary
		var salvaged: Array = wm.get("salvaged_npc_ids", []) as Array
		if not salvaged.is_empty():
			var sid: String = str(salvaged[salvaged.size() - 1])
			mandatory.append({
				"id": "salvaged_stall_" + sid,
				"name": "获救同行·折扣摊",
				"tier": 2,
				"hub_id": "port_noctis_harbor",
				"is_salvaged_stall": true,
			})

	# Deterministic curated living harbor citizens (18-24 total across all 4 hubs; 12-16 outdoor + 6-8 indoor)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(abs((norm_hub + ":" + str(night_num)).hash()))
	var shuffled_t3: Array[Dictionary] = tier3_pool.duplicate()
	for idx: int in range(shuffled_t3.size() - 1, 0, -1):
		var swap_idx: int = rng.randi_range(0, idx)
		var tmp: Dictionary = shuffled_t3[idx]
		shuffled_t3[idx] = shuffled_t3[swap_idx]
		shuffled_t3[swap_idx] = tmp

	var cap_total: int = 20 if norm_hub == "port_noctis_harbor" else (8 if norm_hub == "h1_starfall_tavern" else 6)
	var t3_cap: int = 14 if norm_hub == "port_noctis_harbor" else (1 if norm_hub == "h1_starfall_tavern" else 2)
	var result: Array[Dictionary] = []
	for m: Dictionary in mandatory:
		if result.size() >= cap_total:
			break
		result.append(m)
	var t3_added: int = 0
	for c: Dictionary in shuffled_t3:
		if result.size() >= cap_total or t3_added >= t3_cap:
			break
		result.append(c)
		t3_added += 1
	return result


static func is_h4_high_alert() -> bool:
	return StoryDirector.get_current_era() >= 3


static func get_h4_gate_dialogue() -> String:
	var rep: int = FactionDirector.get_reputation(&"council")
	if rep <= -40:
		return "城防卫兵：议会通缉令在身？证件记档后放行——别在圣台闹事。"
	if is_h4_high_alert():
		return "城防卫兵：主核进入戒严状态，上阶请保持队形。"
	return "城防卫兵：欢迎登上西北高崖圣台。"


static func has_h3_salvaged_discount_stall() -> bool:
	var wm: Dictionary = GameState.meta.get("world_memory", {}) as Dictionary
	var salvaged: Array = wm.get("salvaged_npc_ids", []) as Array
	return not salvaged.is_empty()
