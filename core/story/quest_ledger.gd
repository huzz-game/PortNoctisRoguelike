class_name QuestLedger
extends RefCounted
## Unified pure-static Quest State & Visual Icon SSOT for Port Noctis.
## Consolidates StoryDirector pending dialogues, ExpeditionDirector rank quests,
## WorldMechanism / Outpost progression, and Alchemy crafting goals into crisp
## icon-first QuestEntry payloads (short labels <= 8 chars, zero HUD text walls).

const TRACK_MAIN: StringName = &"main"
const TRACK_BOUNTY: StringName = &"bounty"
const TRACK_FACILITY: StringName = &"facility"

const ICON_EXCLAIM: StringName = &"exclaim"
const ICON_TURN_IN: StringName = &"turn_in"
const ICON_IN_PROGRESS: StringName = &"in_progress"
const ICON_BEACON: StringName = &"beacon"
const ICON_MECHANISM: StringName = &"mechanism"
const ICON_VAULT: StringName = &"vault"
const ICON_BOSS: StringName = &"boss"
const ICON_ALCHEMY: StringName = &"alchemy"
const ICON_WORKSHOP: StringName = &"workshop"


static func get_active_entries(current_hub_id: String = "") -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var primary: Dictionary = get_primary_entry(current_hub_id)
	if not primary.is_empty():
		entries.append(primary)
	var secondary: Dictionary = get_secondary_bounty_entry(primary)
	if not secondary.is_empty():
		entries.append(secondary)
	return entries


static func get_primary_entry(current_hub_id: String = "") -> Dictionary:
	StoryDirector.ensure_initialized()
	var bb: WorldBlackboard = StoryDirector.get_blackboard()
	var pending: Array[Dictionary] = StoryDirector.get_pending_dialogues()

	# 1. Active rank quest ready to turn in takes bright-gold [?] priority!
	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def()
	if not qdef.is_empty() and ExpeditionDirector.can_complete_active_rank_quest():
		var qtitle: String = str(qdef.get("title", "悬赏考核"))
		return {
			"id": "turn_in_rank_quest",
			"track": TRACK_MAIN,
			"icon_kind": ICON_TURN_IN,
			"short_title": "交付 · 老锚",
			"progress_text": "✓",
			"is_turn_in_ready": true,
			"turn_in_npc_id": "old_anchor",
			"target_hub_id": "h1_starfall_tavern",
			"target_harbor_zone": "Z1",
			"target_zone_id": &"enchant_forge",
			"map_layer": &"world",
			"map_anchor_id": &"port_noctis_tavern",
			"detail_title": "可交付 · 《%s》" % qtitle,
			"detail_subtitle": "落星酒馆 · 吧台（老锚）",
			"detail_body": "考核目标已达成！返回落星酒馆与头顶亮金问号的【老锚】交谈完成晋阶。点击可打开地图定位。",
		}

	# 2. Pending StoryDirector NPC dialogue ([!])
	if not pending.is_empty():
		var top: Dictionary = pending[0]
		var npc_id: String = str(top.get("npc", "old_anchor"))
		var speaker: String = str(top.get("speaker", "老锚"))
		var target_hub: String = HubQuestDirector.resolve_npc_hub_id(npc_id)
		var harbor_zone: String = HubQuestDirector.resolve_npc_harbor_zone(npc_id)
		var hub_name: String = str(HubQuestDirector.HUB_DISPLAY_NAMES.get(target_hub, "落星酒馆"))
		return {
			"id": "pending_dialogue:" + str(top.get("rule_id", npc_id)),
			"track": TRACK_MAIN,
			"icon_kind": ICON_EXCLAIM,
			"short_title": "%s" % speaker,
			"progress_text": "!",
			"is_turn_in_ready": false,
			"turn_in_npc_id": "",
			"target_npc_id": npc_id,
			"target_hub_id": target_hub,
			"target_harbor_zone": harbor_zone,
			"target_zone_id": &"enchant_forge" if (npc_id == "old_anchor" or npc_id == "anchor") else StringName("npc_" + npc_id),
			"map_layer": &"world",
			"map_anchor_id": &"port_noctis_tavern",
			"detail_title": "新线索 · %s" % speaker,
			"detail_subtitle": "位置：%s（%s）" % [hub_name, harbor_zone],
			"detail_body": "前往 %s 与头顶金色感叹号的【%s】交谈推进主线。点击此芯片或按 [M] 查看地图。" % [hub_name, speaker],
		}

	# 3. G1-1 resealed & missing Rust Oil Can -> Alchemy Workbench
	var g1_state: String = str(bb.get_fact("mech.g1_1_north_lamp_gate", "locked"))
	if g1_state == "resealed" and not GameState.has_adventure_item(&"item_rust_oil_can"):
		var phos: int = GameState.get_material_count(&"m_r1_01_phosphor")
		var resn: int = GameState.get_material_count(&"m_r1_02_wisteria_resin")
		var ready_craft: bool = phos >= 3 and resn >= 1
		return {
			"id": "act1_craft_rust_oil_can",
			"track": TRACK_MAIN,
			"icon_kind": ICON_TURN_IN if ready_craft else ICON_ALCHEMY,
			"short_title": "蚀锈星油罐" if ready_craft else "浅滩采料",
			"progress_text": "可炼" if ready_craft else "%d/4" % (mini(phos, 3) + mini(resn, 1)),
			"is_turn_in_ready": ready_craft,
			"turn_in_npc_id": "beryl" if ready_craft else "",
			"target_hub_id": "h1_starfall_tavern" if ready_craft else "port_noctis_harbor",
			"target_harbor_zone": "Z1" if ready_craft else "Z4",
			"target_zone_id": &"alchemy_workbench" if ready_craft else &"harbor_embark_skiff",
			"map_layer": &"world",
			"map_anchor_id": &"port_noctis_tavern" if ready_craft else &"g1_1_lamp_gate",
			"detail_title": "炼制《蚀锈星油罐》",
			"detail_subtitle": "暗磷粉 %d/3 · 紫藤脂 %d/1" % [phos, resn],
			"detail_body": (
				"材料已齐！前往落星酒馆东北角【琉璃蒸馏桌】炼制，再带回紫霜浅滩永久净化北门总灯闸。"
				if ready_craft
				else "北门总灯闸次夜复封。登北码头小艇前往【紫霜浅滩】搜集暗磷粉与紫藤脂。"
			),
		}

	# 4. Outpost repair milestone (H6)
	if g1_state == "purified" and OutpostDirector.get_level(&"h6_wisteria_lighthouse") == 0:
		return {
			"id": "act1_repair_h6_outpost",
			"track": TRACK_MAIN,
			"icon_kind": ICON_WORKSHOP,
			"short_title": "星港工坊",
			"progress_text": "Z2",
			"is_turn_in_ready": false,
			"turn_in_npc_id": "",
			"target_hub_id": "port_noctis_harbor",
			"target_harbor_zone": "Z2",
			"target_zone_id": &"harbor_workshop",
			"map_layer": &"world",
			"map_anchor_id": &"port_noctis_tavern",
			"detail_title": "修缮前沿封舱哨",
			"detail_subtitle": "无日港 · Z2 东城集市",
			"detail_body": "前往东城集市【星港工坊】修缮「紫藤古灯塔封舱哨」，扩大夜域安全区与补给能力。",
		}

	# 5. Default expedition embark (North Gate Skiff -> Active Sea Region)
	var runs: int = int(GameState.meta.get("total_runs", 0))
	var next_region_name: String = "沉舟雾湾" if g1_state == "purified" else "紫霜浅滩"
	var sea_anchor: StringName = &"g2_1_boardwalk" if g1_state == "purified" else &"g1_1_lamp_gate"
	var in_harbor: bool = HubQuestDirector.normalize_hub_scene_id(current_hub_id) == "port_noctis_harbor"
	return {
		"id": "act0_depart_wisteria" if runs == 0 else "loop_depart",
		"track": TRACK_MAIN,
		"icon_kind": ICON_BEACON,
		"short_title": "北码头登船" if not in_harbor else "远征小艇",
		"progress_text": "Z4",
		"is_turn_in_ready": false,
		"turn_in_npc_id": "",
		"target_hub_id": "port_noctis_harbor",
		"target_harbor_zone": "Z4",
		"target_zone_id": &"harbor_embark_skiff",
		"map_layer": &"world",
		"map_anchor_id": sea_anchor,
		"sea_anchor_id": sea_anchor,
		"detail_title": "启航 · %s" % next_region_name,
		"detail_subtitle": "无日港 · Z4 北防栈桥（远征小艇）",
		"detail_body": "前往无日港北防城门外木栈桥登上远征小艇，开启夜航探索与机关破封。点击打开星图查看航域。",
	}


static func get_secondary_bounty_entry(primary: Dictionary) -> Dictionary:
	if str(primary.get("id", "")) == "turn_in_rank_quest":
		return {}
	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def()
	if qdef.is_empty():
		return {}
	var qtitle: String = str(qdef.get("title", "悬赏考核"))
	var ready: bool = ExpeditionDirector.can_complete_active_rank_quest()
	var short_name: String = qtitle.left(6)
	return {
		"id": "bounty:" + str(qdef.get("quest_id", "rank")),
		"track": TRACK_BOUNTY,
		"icon_kind": ICON_TURN_IN if ready else ICON_IN_PROGRESS,
		"short_title": short_name,
		"progress_text": "✓" if ready else "进行中",
		"is_turn_in_ready": ready,
		"turn_in_npc_id": "old_anchor" if ready else "",
		"map_layer": &"world",
		"map_anchor_id": &"port_noctis_tavern" if ready else &"g1_1_lamp_gate",
		"detail_title": "悬赏晋阶 · 《%s》" % qtitle,
		"detail_subtitle": "可回吧台交付" if ready else "当前悬赏考核",
		"detail_body": str(qdef.get("brief", "完成当阶海域考核目标后返回酒馆交付。")),
	}
