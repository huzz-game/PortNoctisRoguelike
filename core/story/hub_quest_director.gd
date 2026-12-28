class_name HubQuestDirector
extends RefCounted
## Unified 4-Scene + 6-Harbor-Zone Quest & Spatial Portal Routing SSOT (Overhaul V2.1).
## Physical Hub Scenes (exactly 4):
##   1. res://stages/hub/starfall_tavern.tscn   (H1 落星酒馆)
##   2. res://stages/hub/port_noctis_harbor.tscn (一体化无日港 · Z1..Z6)
##   3. res://stages/hub/tavern_cellar.tscn      (H9 酒馆地下密窖)
##   4. res://stages/hub/underchannel_market.tscn (H5 潮汐暗渠)
## Pure static facade (zero extra Autoloads, zero runtime Node.new()).

const SCENE_TAVERN: String = "res://stages/hub/starfall_tavern.tscn"
const SCENE_HARBOR: String = "res://stages/hub/port_noctis_harbor.tscn"
const SCENE_CELLAR: String = "res://stages/hub/tavern_cellar.tscn"
const SCENE_UNDERCHANNEL: String = "res://stages/hub/underchannel_market.tscn"

const LIVE_HUB_SCENES: Array[String] = [
	SCENE_TAVERN,
	SCENE_HARBOR,
	SCENE_CELLAR,
	SCENE_UNDERCHANNEL,
]

## Single Source of Truth for all SeamlessPortal connections across all 4 physical scenes.
const PORTAL_ROUTES: Dictionary = {
	&"tavern_to_harbor": {
		"from_scene": SCENE_TAVERN,
		"target_scene": SCENE_HARBOR,
		"spawn_tag": &"from_tavern",
		"entry_dir": &"south",
		"arrival_facing": &"south",
		"prompt": "[E] 推门步入无日港",
		"label": "正南大门 → 无日港外庭",
	},
	&"tavern_to_cellar": {
		"from_scene": SCENE_TAVERN,
		"target_scene": SCENE_CELLAR,
		"spawn_tag": &"from_tavern",
		"entry_dir": &"north",
		"arrival_facing": &"east",
		"prompt": "[E] 下阶进入地下密窖",
		"label": "东侧地窖木门 → 酒馆地下密窖",
	},
	&"harbor_to_tavern": {
		"from_scene": SCENE_HARBOR,
		"target_scene": SCENE_TAVERN,
		"spawn_tag": &"from_harbor",
		"entry_dir": &"north",
		"arrival_facing": &"north",
		"prompt": "[E] 推门返回落星酒馆",
		"label": "落星酒馆大门 → 返回酒馆",
	},
	&"harbor_to_underchannel": {
		"from_scene": SCENE_HARBOR,
		"target_scene": SCENE_UNDERCHANNEL,
		"spawn_tag": &"from_harbor",
		"entry_dir": &"north",
		"arrival_facing": &"east",
		"prompt": "[E] 步入潮汐暗渠",
		"label": "东海堤铁栅拱门 → 潮汐暗渠",
	},
	&"harbor_embark_skiff": {
		"from_scene": SCENE_HARBOR,
		"target_scene": "",
		"spawn_tag": &"",
		"entry_dir": &"north",
		"arrival_facing": &"north",
		"prompt": "[E] 登船展开航海图",
		"label": "外港木栈桥 → 远征小艇入潮",
	},
	&"cellar_to_tavern": {
		"from_scene": SCENE_CELLAR,
		"target_scene": SCENE_TAVERN,
		"spawn_tag": &"from_cellar",
		"entry_dir": &"west",
		"arrival_facing": &"west",
		"prompt": "[E] 沿石梯返回酒馆",
		"label": "西侧上行石梯 → 落星酒馆",
	},
	&"underchannel_to_harbor": {
		"from_scene": SCENE_UNDERCHANNEL,
		"target_scene": SCENE_HARBOR,
		"spawn_tag": &"from_underchannel",
		"entry_dir": &"west",
		"arrival_facing": &"west",
		"prompt": "[E] 沿铁栅返回东海堤",
		"label": "西侧铁栅入口 → 无日港东海堤",
	},
}

const HARBOR_ZONES: Dictionary = {
	"Z1": {"name": "落星酒馆外庭", "center": Vector2(1152.0, 1216.0)},
	"Z2": {"name": "东城集市与星港工坊", "center": Vector2(1952.0, 832.0)},
	"Z3": {"name": "西北高崖圣台", "center": Vector2(480.0, 672.0)},
	"Z4": {"name": "北防城门与外港栈桥", "center": Vector2(1376.0, 224.0)},
	"Z5": {"name": "南石堤观海长廊", "center": Vector2(1200.0, 1408.0)},
	"Z6": {"name": "东海堤暗渠口", "center": Vector2(2176.0, 1216.0)},
}

const HUB_DISPLAY_NAMES: Dictionary = {
	"h1_starfall_tavern": "落星酒馆",
	"port_noctis_harbor": "无日港",
	"h2_lower_market": "无日港 · 东城集市",
	"h3_harbor_dock": "无日港 · 北门栈桥",
	"h4_sanctum_terrace": "无日港 · 高崖圣台",
	"h5_underchannel_market": "潮汐暗渠",
	"h9_tavern_cellar": "酒馆地下密窖",
}

## Directed 4-scene + 6-zone logical routing graph
const WORLD_GRAPH: Dictionary = {
	"h1_starfall_tavern": [
		{"to": "port_noctis_harbor", "zone_id": &"tavern_to_harbor", "label": "正南大门 → 无日港"},
		{"to": "h9_tavern_cellar", "zone_id": &"tavern_to_cellar", "label": "东侧地窖门 → 地下密窖"},
		{"to": "h3_harbor_dock", "zone_id": &"star_disk_warp", "label": "中央旧星盘折跃 → 北门栈桥"},
	],
	"port_noctis_harbor": [
		{"to": "h1_starfall_tavern", "zone_id": &"harbor_to_tavern", "label": "落星酒馆大门 → 返回酒馆"},
		{"to": "h5_underchannel_market", "zone_id": &"harbor_to_underchannel", "label": "东海堤铁栅 → 潮汐暗渠"},
		{"to": "h2_lower_market", "zone_id": &"harbor_workshop", "label": "东城集市 · 星港工坊"},
		{"to": "h3_harbor_dock", "zone_id": &"harbor_embark_skiff", "label": "北防城门 → 外港木栈桥"},
		{"to": "h4_sanctum_terrace", "zone_id": &"sanctum_stele", "label": "西北宽石阶 → 高崖圣台"},
	],
	"h5_underchannel_market": [
		{"to": "port_noctis_harbor", "zone_id": &"underchannel_to_harbor", "label": "西侧铁栅 → 无日港东海堤"},
	],
	"h9_tavern_cellar": [
		{"to": "h1_starfall_tavern", "zone_id": &"cellar_to_tavern", "label": "西侧上行石梯 → 落星酒馆"},
	],
}

const HUB_CONTROLS_HINTS: Dictionary = {
	"h1_starfall_tavern": "",
	"port_noctis_harbor": "",
	"h5_underchannel_market": "",
	"h9_tavern_cellar": "",
}


static func resolve_portal(portal_id: StringName) -> Dictionary:
	return (PORTAL_ROUTES.get(portal_id, {}) as Dictionary).duplicate(true)


static func normalize_hub_scene_id(hub_id: String) -> String:
	if hub_id in ["h2_lower_market", "h2_port_street", "h3_harbor_dock", "h4_sanctum_terrace", "port_noctis_harbor"]:
		return "port_noctis_harbor"
	if hub_id in ["h1_starfall_tavern", "h5_underchannel_market", "h9_tavern_cellar"]:
		return hub_id
	return "port_noctis_harbor"


static func resolve_npc_harbor_zone(npc_id: String) -> String:
	match npc_id:
		"old_anchor", "anchor", "sf_bartender_mu", "beryl", "wuzhong", "shuoxing", "aland", "klo":
			return "Z1"
		"captain_xicheng", "harbor_artisan", "market_fishwife":
			return "Z2"
		"elder_cangji", "os_scholar_lin":
			return "Z3"
		"rival_chixiao", "ek_widow_mei":
			return "Z4"
		"guild_fishmaster":
			return "Z5"
		"queen_moya", "bm_scribe_ye", "sf_veteran_shen":
			return "Z6"
		_:
			return "Z1"


static func resolve_npc_hub_id(npc_id: String) -> String:
	if npc_id.is_empty() or npc_id == "old_anchor" or npc_id == "anchor":
		return "h1_starfall_tavern"
	StoryDirector.ensure_initialized()
	var prof: Dictionary = StoryDirector.get_npc_profile(npc_id)
	var raw_hid: String = str(prof.get("hub_id", "h1_starfall_tavern"))
	if raw_hid in ["h1_starfall_tavern", "h5_underchannel_market", "h9_tavern_cellar"]:
		return raw_hid
	return "port_noctis_harbor"


static func _get_total_runs() -> int:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var gs: Node = (ml as SceneTree).root.get_node_or_null("/root/GameState")
		if gs != null:
			var meta_v: Variant = gs.get("meta")
			if meta_v is Dictionary:
				return int((meta_v as Dictionary).get("total_runs", 0))
	return 0


static func get_next_hop(from_hub: String, to_hub: String) -> Dictionary:
	var src: String = normalize_hub_scene_id(from_hub)
	var dst: String = normalize_hub_scene_id(to_hub)
	if src == dst:
		# Same unified harbor scene: route straight to target sub-zone beacon
		if to_hub == "h3_harbor_dock":
			return {"to": to_hub, "zone_id": &"harbor_embark_skiff", "label": "沿星港大道直穿北防城门 → 外港栈桥"}
		if to_hub == "h4_sanctum_terrace":
			return {"to": to_hub, "zone_id": &"sanctum_stele", "label": "沿西北宽石阶登高崖圣台"}
		if to_hub == "h2_lower_market":
			return {"to": to_hub, "zone_id": &"harbor_workshop", "label": "前往东城集市与星港工坊"}
		return {}

	var prefer_walk: bool = _get_total_runs() == 0
	var queue: Array[Array] = [[src, {}]]
	var visited: Dictionary = {src: true}
	while not queue.is_empty():
		var cur: Array = queue.pop_front() as Array
		var node_hub: String = str(cur[0])
		var first_edge: Dictionary = cur[1] as Dictionary
		var edges: Array = WORLD_GRAPH.get(node_hub, []) as Array
		for edge_v: Variant in edges:
			var edge: Dictionary = edge_v as Dictionary
			if prefer_walk and edge.get("zone_id", &"") == &"star_disk_warp":
				continue
			var nxt: String = normalize_hub_scene_id(str(edge.get("to", "")))
			if visited.has(nxt):
				continue
			var chosen_first: Dictionary = edge if first_edge.is_empty() else first_edge
			if nxt == dst:
				return chosen_first
			visited[nxt] = true
			queue.append([nxt, chosen_first])
	return {}


static func get_pending_npcs_in_hub(hub_id: String) -> Array[String]:
	StoryDirector.ensure_initialized()
	var norm_hub: String = normalize_hub_scene_id(hub_id)
	var result: Array[String] = []
	var seen: Dictionary = {}
	for qd: Dictionary in StoryDirector.get_pending_dialogues():
		var nid: String = str(qd.get("npc", ""))
		if nid.is_empty() or seen.has(nid):
			continue
		if normalize_hub_scene_id(resolve_npc_hub_id(nid)) == norm_hub:
			result.append(nid)
			seen[nid] = true
	return result


static func get_primary_quest_step() -> Dictionary:
	StoryDirector.ensure_initialized()
	var bb: WorldBlackboard = StoryDirector.get_blackboard()
	var pending: Array[Dictionary] = StoryDirector.get_pending_dialogues()

	if not pending.is_empty():
		var top: Dictionary = pending[0]
		var npc_id: String = str(top.get("npc", "old_anchor"))
		var speaker: String = str(top.get("speaker", "老锚"))
		var target_hub: String = resolve_npc_hub_id(npc_id)
		var target_zone: StringName = &"enchant_forge" if (npc_id == "old_anchor" or npc_id == "anchor") else StringName("npc_" + npc_id)
		var hub_name: String = str(HUB_DISPLAY_NAMES.get(target_hub, "落星酒馆"))
		return {
			"step_id": "pending_dialogue:" + str(top.get("rule_id", npc_id)),
			"target_hub_id": target_hub,
			"target_harbor_zone": resolve_npc_harbor_zone(npc_id),
			"target_npc_id": npc_id,
			"target_zone_id": target_zone,
			"local_goal": "★ 与【%s】交谈" % speaker,
			"remote_goal": "★ 前往【%s】与【%s】交谈" % [hub_name, speaker],
			"battle_goal": "★ 主线：探查浅滩并安全归港，回【%s】找【%s】复命" % [hub_name, speaker],
		}

	var g1_state: String = str(bb.get_fact("mech.g1_1_north_lamp_gate", "locked"))
	var has_oil_can: bool = GameState.has_adventure_item(&"item_rust_oil_can")
	if g1_state == "resealed" and not has_oil_can:
		return {
			"step_id": "act1_craft_rust_oil_can",
			"target_hub_id": "h1_starfall_tavern",
			"target_harbor_zone": "Z1",
			"target_npc_id": "beryl",
			"target_zone_id": &"alchemy_workbench",
			"local_goal": "★ 主线：到东北角【琉璃蒸馏桌】炼制《蚀锈星油罐》（3 暗磷粉 + 1 紫藤脂）",
			"remote_goal": "★ 主线：返回【落星酒馆】东北角琉璃蒸馏桌，炼制《蚀锈星油罐》",
			"battle_goal": "★ 主线：在浅滩收集 3 暗磷粉 + 1 紫藤脂，回酒馆炼制《蚀锈星油罐》",
		}

	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def()
	if not qdef.is_empty() and ExpeditionDirector.can_complete_active_rank_quest():
		var qtitle: String = str(qdef.get("title", "悬赏晋阶"))
		return {
			"step_id": "turn_in_rank_quest",
			"target_hub_id": "h1_starfall_tavern",
			"target_harbor_zone": "Z1",
			"target_npc_id": "old_anchor",
			"target_zone_id": &"enchant_forge",
			"local_goal": "★ 晋阶可交付：找吧台【老锚】交付《%s》考核" % qtitle,
			"remote_goal": "★ 晋阶可交付：返回【落星酒馆】找【老锚】交付《%s》" % qtitle,
			"battle_goal": "★ 目标已达成：返回【落星酒馆】向老锚交付《%s》" % qtitle,
		}

	var runs: int = int(GameState.meta.get("total_runs", 0))
	if g1_state == "locked" or g1_state == "closed" or runs == 0:
		return {
			"step_id": "act0_depart_wisteria",
			"target_hub_id": "port_noctis_harbor",
			"target_harbor_zone": "Z4",
			"target_npc_id": "",
			"target_zone_id": &"harbor_embark_skiff",
			"local_goal": "★ 前往北码头【远征小艇】启航紫霜浅滩",
			"remote_goal": "★ 推开酒馆南门前往北码头【远征小艇】启航",
			"battle_goal": "★ 主线：在【紫霜浅滩】推亮北门总灯闸（6 盏灯火）并击破序幕小首领",
		}

	if g1_state == "purified" and OutpostDirector.get_level(&"h6_wisteria_lighthouse") == 0:
		return {
			"step_id": "act1_repair_h6_outpost",
			"target_hub_id": "port_noctis_harbor",
			"target_harbor_zone": "Z2",
			"target_npc_id": "",
			"target_zone_id": &"harbor_workshop",
			"local_goal": "★ 据点建设：前往 Z2 东城集市【星港工坊】修缮「紫藤古灯塔封舱哨」",
			"remote_goal": "★ 据点建设：步入无日港东城集市【星港工坊】修缮前沿封舱哨",
			"battle_goal": "★ 探索目标：搜集浅滩材料与星核，回港修缮紫藤古灯塔封舱哨",
		}

	var cores: int = GameState.get_star_cores()
	var next_region_name: String = "沉舟雾湾" if g1_state == "purified" else "紫霜浅滩"
	return {
		"step_id": "loop_depart",
		"target_hub_id": "port_noctis_harbor",
		"target_harbor_zone": "Z4",
		"target_npc_id": "",
		"target_zone_id": &"harbor_embark_skiff",
		"local_goal": "★ 出征：登北栈桥【远征小艇】驶入【%s】（手头 ◆%d 星核）" % [next_region_name, cores],
		"remote_goal": "★ 出征：步入无日港或踩旧星盘折跃北栈桥，登船深入【%s】" % next_region_name,
		"battle_goal": "★ 夜航探索：在【%s】破除实体机关、潜入星髓密室并凯旋归港" % next_region_name,
	}


static func get_hub_objective(current_hub_id: String) -> Dictionary:
	var norm_cur: String = normalize_hub_scene_id(current_hub_id)
	var step: Dictionary = get_primary_quest_step()
	var target_hub: String = normalize_hub_scene_id(str(step.get("target_hub_id", "h1_starfall_tavern")))
	var pending_local: Array[String] = get_pending_npcs_in_hub(norm_cur)
	var hint_text: String = str(HUB_CONTROLS_HINTS.get(norm_cur, ""))

	if target_hub == norm_cur:
		return {
			"step_id": str(step.get("step_id", "")),
			"goal_text": str(step.get("local_goal", "")),
			"hint_text": hint_text,
			"target_hub_id": target_hub,
			"target_harbor_zone": str(step.get("target_harbor_zone", "Z1")),
			"target_npc_id": str(step.get("target_npc_id", "")),
			"target_zone_id": step.get("target_zone_id", &"") as StringName,
			"pending_npc_ids": pending_local,
			"next_exit_label": "",
		}

	var hop: Dictionary = get_next_hop(norm_cur, target_hub)
	var exit_zone_id: StringName = hop.get("zone_id", &"") as StringName
	var exit_label: String = str(hop.get("label", ""))
	var goal_text: String = str(step.get("remote_goal", ""))
	if not exit_label.is_empty():
		goal_text = "%s（路线：%s）" % [goal_text, exit_label]
	return {
		"step_id": str(step.get("step_id", "")),
		"goal_text": goal_text,
		"hint_text": hint_text,
		"target_hub_id": target_hub,
		"target_harbor_zone": str(step.get("target_harbor_zone", "Z1")),
		"target_npc_id": "",
		"target_zone_id": exit_zone_id,
		"pending_npc_ids": pending_local,
		"next_exit_label": exit_label,
	}


static func get_battle_objective_text(region_id: String = "") -> String:
	var step: Dictionary = get_primary_quest_step()
	var base: String = str(step.get("battle_goal", "★ 探索夜域并安全带回星核"))
	if region_id == "wreckmist_bay" and base.contains("紫霜浅滩"):
		return "★ 夜航探索：在【沉舟雾湾】架设浮桥、敲响镇海钟并击破黄金船骸"
	if region_id == "sol_crater" and not base.contains("星核坠坑"):
		return "★ 夜航探索：在【星核坠坑】降下锁链吊桥、逆转抽核石阵并直面残日狱卒"
	return base


static func apply_hub_quest_beacons(world_root: Node, target_zone_id: StringName, badge: String = "★") -> void:
	if world_root == null:
		return
	var stack: Array[Node] = [world_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is SeamlessPortal:
			var sp: SeamlessPortal = cur as SeamlessPortal
			sp.set_quest_arrow_highlighted(target_zone_id != &"" and sp.portal_id == target_zone_id)
		elif cur is InteractableZone:
			var iz: InteractableZone = cur as InteractableZone
			var is_portal_zone: bool = iz.suppress_text_beacon or (iz.get_parent() is SeamlessPortal)
			var is_target: bool = (not is_portal_zone) and (target_zone_id != &"" and iz.zone_id == target_zone_id)
			iz.set_quest_highlight(is_target, badge)
		for ch: Node in cur.get_children():
			stack.append(ch)
