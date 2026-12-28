class_name FactionBountyOverlay
extends Control
## Scene-First 6-Faction Reputation, Dynamic Daily Bounties & Daily Seed Overlay (Shortcut B).
## Top row: 6 fixed-width faction reputation cards (zero sibling shift).
## Bottom tabs: Tab 0 = Rank Commission + 4 Daily Bounties + Daily Seed;
##              Tab 1 = Faction Donations, Anti-Deadlock Recovery & Trusted/Allied Perks.

signal close_pressed()
signal daily_seed_launch_requested(daily_config: Dictionary)

const FACTION_ICONS: Dictionary = {
	&"starfall": preload("res://ui/hub/assets/factions/faction_starfall_32x32.png"),
	&"council": preload("res://ui/hub/assets/factions/faction_council_32x32.png"),
	&"old_schools": preload("res://ui/hub/assets/factions/faction_old_schools_32x32.png"),
	&"expedition_kin": preload("res://ui/hub/assets/factions/faction_expedition_kin_32x32.png"),
	&"harbor_guild": preload("res://ui/hub/assets/factions/faction_harbor_guild_32x32.png"),
	&"black_market": preload("res://ui/hub/assets/factions/faction_black_market_32x32.png"),
}

var _active_tab: int = 0
var _selected_faction_idx: int = 0
var _faction_buttons: Array[Button] = []
var _bounty_labels: Array[Label] = []
var _outpost_info_labels: Array[Label] = []
var _outpost_upgrade_btns: Array[Button] = []

@onready var _cores_label: Label = $CenterBox/MainPanel/RootVBox/HeaderRow/CoresLabel
@onready var _tab_bounty_btn: Button = $CenterBox/MainPanel/RootVBox/TabRow/TabBountyBtn
@onready var _tab_faction_btn: Button = $CenterBox/MainPanel/RootVBox/TabRow/TabFactionBtn
@onready var _tab_outpost_btn: Button = $CenterBox/MainPanel/RootVBox/TabRow/TabOutpostBtn
@onready var _outpost_tab: VBoxContainer = $CenterBox/MainPanel/RootVBox/OutpostTab
@onready var _outpost_row: HBoxContainer = $CenterBox/MainPanel/RootVBox/OutpostTab/OutpostRow
@onready var _faction_bar: HBoxContainer = $CenterBox/MainPanel/RootVBox/FactionBar
@onready var _bounty_tab: VBoxContainer = $CenterBox/MainPanel/RootVBox/BountyTab
@onready var _rank_summary: Label = $CenterBox/MainPanel/RootVBox/BountyTab/RankBox/RankSummary
@onready var _bounty_grid: GridContainer = $CenterBox/MainPanel/RootVBox/BountyTab/BountyGrid
@onready var _daily_seed_label: Label = (
	$CenterBox/MainPanel/RootVBox/BountyTab/DailySeedBox/DailySeedRow/DailySeedLabel
)
@onready var _daily_seed_btn: Button = (
	$CenterBox/MainPanel/RootVBox/BountyTab/DailySeedBox/DailySeedRow/DailySeedLaunchBtn
)
@onready var _faction_tab: VBoxContainer = $CenterBox/MainPanel/RootVBox/FactionTab
@onready var _faction_detail_title: Label = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/FactionTitle
)
@onready var _faction_detail_desc: Label = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/FactionDesc
)
@onready var _donate_btn: Button = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/ActionRow/DonateBtn
)
@onready var _recover_btn: Button = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/ActionRow/RecoverBtn
)
@onready var _trusted_perk_btn: Button = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/PerksRow/TrustedPerkBtn
)
@onready var _allied_perk_btn: Button = (
	$CenterBox/MainPanel/RootVBox/FactionTab/FactionDetailBox/DetailVBox/PerksRow/AlliedPerkBtn
)
@onready var _status_label: Label = $CenterBox/MainPanel/RootVBox/StatusLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_static_slots()
	if get_tree().current_scene != self:
		visible = false
	else:
		open_overlay()


func _collect_static_slots() -> void:
	_faction_buttons.clear()
	if _faction_bar != null:
		for i: int in range(_faction_bar.get_child_count()):
			var b: Button = _faction_bar.get_child(i) as Button
			if b != null:
				_faction_buttons.append(b)
				var captured: int = i
				if not b.pressed.is_connected(_on_faction_selected):
					b.pressed.connect(_on_faction_selected.bind(captured))
	_bounty_labels.clear()
	if _bounty_grid != null:
		for i: int in range(_bounty_grid.get_child_count()):
			var card: PanelContainer = _bounty_grid.get_child(i) as PanelContainer
			if card != null and card.get_child_count() > 0:
				var lbl: Label = card.get_child(0) as Label
				if lbl != null:
					_bounty_labels.append(lbl)
	_outpost_info_labels.clear()
	_outpost_upgrade_btns.clear()
	if _outpost_row != null:
		for i: int in range(_outpost_row.get_child_count()):
			var card: PanelContainer = _outpost_row.get_child(i) as PanelContainer
			if card != null and card.get_child_count() > 0:
				var vbox: VBoxContainer = card.get_child(0) as VBoxContainer
				if vbox != null and vbox.get_child_count() >= 2:
					var info_lbl: Label = vbox.get_child(0) as Label
					var up_btn: Button = vbox.get_child(1) as Button
					if info_lbl != null and up_btn != null:
						_outpost_info_labels.append(info_lbl)
						_outpost_upgrade_btns.append(up_btn)
						var cap_idx: int = i
						if not up_btn.pressed.is_connected(_on_outpost_upgrade_pressed):
							up_btn.pressed.connect(_on_outpost_upgrade_pressed.bind(cap_idx))


func open_overlay(initial_tab: int = 0) -> void:
	_active_tab = clampi(initial_tab, 0, 2)
	refresh_view()
	visible = true
	FocusLoopHelper.wire_overlay_tree(self, 2, true)


func set_active_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	refresh_view()


func refresh_view() -> void:
	if _cores_label != null:
		_cores_label.text = "星核 %d◆" % GameState.get_star_cores()
	for i: int in range(mini(_faction_buttons.size(), FactionDirector.FACTION_IDS.size())):
		var fid: StringName = FactionDirector.FACTION_IDS[i]
		var rep: int = FactionDirector.get_reputation(fid)
		var tier: Dictionary = FactionDirector.get_tier_info(rep)
		var btn: Button = _faction_buttons[i]
		btn.icon = FACTION_ICONS.get(fid) as Texture2D
		btn.text = "%s\n%s (%+d)" % [
			str(FactionDirector.FACTION_NAMES.get(fid, String(fid))),
			str(tier.get("name", "中立")),
			rep,
		]
	if _bounty_tab != null:
		_bounty_tab.visible = (_active_tab == 0)
	if _faction_tab != null:
		_faction_tab.visible = (_active_tab == 1)
	if _outpost_tab != null:
		_outpost_tab.visible = (_active_tab == 2)
	if _tab_bounty_btn != null:
		_tab_bounty_btn.modulate = Color(1.0, 0.92, 0.65, 1.0) if _active_tab == 0 else Color(0.82, 0.85, 0.92, 0.9)
	if _tab_faction_btn != null:
		_tab_faction_btn.modulate = Color(1.0, 0.92, 0.65, 1.0) if _active_tab == 1 else Color(0.82, 0.85, 0.92, 0.9)
	if _tab_outpost_btn != null:
		_tab_outpost_btn.modulate = Color(1.0, 0.92, 0.65, 1.0) if _active_tab == 2 else Color(0.82, 0.85, 0.92, 0.9)
	_refresh_bounties_tab()
	_refresh_faction_detail_tab()
	_refresh_outposts_tab()


func _refresh_bounties_tab() -> void:
	var rank: int = GameState.get_bounty_rank()
	if _rank_summary != null:
		_rank_summary.text = "当前阶位：%d 阶「%s」 · 今夜夜况：%s" % [
			rank,
			GameState.get_bounty_rank_title(rank),
			str(ForecastDirector.get_tonight_forecast().get("name", "平潮微风")),
		]
	var slots: Array[Dictionary] = FactionDirector.refresh_daily_bounties(false)
	for i: int in range(_bounty_labels.size()):
		if i < slots.size():
			var b: Dictionary = slots[i]
			var done_tag: String = "【已完成】" if bool(b.get("claimed", false)) else "【进行中】"
			var fid: StringName = StringName(str(b.get("faction_id", "starfall")))
			var fname: String = str(FactionDirector.FACTION_NAMES.get(fid, "港城"))
			_bounty_labels[i].text = "%s %s（%s）\n%s\n奖励：%d◆ · +%d 声望" % [
				done_tag,
				str(b.get("title", "悬赏")),
				fname,
				str(b.get("desc", "")),
				int(b.get("cores", 40)),
				int(b.get("rep", 10)),
			]
	var daily: Dictionary = FactionDirector.get_daily_seed_config()
	if _daily_seed_label != null:
		var claimed_txt: String = (
			"首通赏金已领"
			if bool(daily.get("reward_claimed", false))
			else "首通赏金 %d◆" % FactionDirector.DAILY_SEED_FIRST_CLEAR_CORES
		)
		_daily_seed_label.text = "每日定种 %s | 最佳分：%d | %s" % [
			str(daily.get("date_key", "")),
			int(daily.get("best_score", 0)),
			claimed_txt,
		]
	if _daily_seed_btn != null:
		_daily_seed_btn.text = (
			"再次挑战今日定种" if bool(daily.get("reward_claimed", false)) else "挑战今日定种"
		)


func _refresh_faction_detail_tab() -> void:
	var fid: StringName = FactionDirector.FACTION_IDS[
		clampi(_selected_faction_idx, 0, FactionDirector.FACTION_IDS.size() - 1)
	]
	var rep: int = FactionDirector.get_reputation(fid)
	var tier: Dictionary = FactionDirector.get_tier_info(rep)
	var perk_cfg: Dictionary = FactionDirector.FACTION_PERKS.get(fid, {}) as Dictionary
	if _faction_detail_title != null:
		_faction_detail_title.text = "%s · %s (%+d) · 价格系数 ×%.2f" % [
			str(FactionDirector.FACTION_NAMES.get(fid, String(fid))),
			str(tier.get("name", "中立")),
			rep,
			float(tier.get("price_mult", 1.0)),
		]
	if _faction_detail_desc != null:
		_faction_detail_desc.text = (
			"信赖特权：%s\n同盟特权：%s\n（注：固态星核压模附魔仅归落星酒馆老锚独占）"
			% [str(perk_cfg.get("trusted_desc", "")), str(perk_cfg.get("allied_desc", ""))]
		)
	if _donate_btn != null:
		var can_don: bool = FactionDirector.can_donate_tonight(fid)
		_donate_btn.disabled = not can_don or GameState.get_star_cores() < FactionDirector.DONATION_CORE_COST
		_donate_btn.text = (
			"捐献 %d◆ (+%d 声望)" % [FactionDirector.DONATION_CORE_COST, FactionDirector.DONATION_REP_GAIN]
			if can_don
			else "今夜已捐献"
		)
	if _recover_btn != null:
		_recover_btn.text = "执行挽回悬赏 (+%d 声望)" % FactionDirector.RECOVERY_BOUNTY_REP_GAIN
	if _trusted_perk_btn != null:
		var t_id: StringName = perk_cfg.get("trusted_id", &"") as StringName
		var t_owned: bool = FactionDirector.has_perk(t_id)
		var t_cost: int = maxi(
			1, int(round(float(int(perk_cfg.get("trusted_cost", 160))) * float(tier.get("price_mult", 1.0))))
		)
		_trusted_perk_btn.disabled = t_owned or not bool(tier.get("can_trusted", false))
		_trusted_perk_btn.text = (
			"已购：%s" % str(perk_cfg.get("trusted_name", ""))
			if t_owned
			else "信赖兑换：%s (%d◆)" % [str(perk_cfg.get("trusted_name", "")), t_cost]
		)
	if _allied_perk_btn != null:
		var a_id: StringName = perk_cfg.get("allied_id", &"") as StringName
		var a_owned: bool = FactionDirector.has_perk(a_id)
		var a_cost: int = maxi(
			1, int(round(float(int(perk_cfg.get("allied_cost", 360))) * float(tier.get("price_mult", 1.0))))
		)
		_allied_perk_btn.disabled = a_owned or not bool(tier.get("can_allied", false))
		_allied_perk_btn.text = (
			"已购：%s" % str(perk_cfg.get("allied_name", ""))
			if a_owned
			else "同盟兑换：%s (%d◆)" % [str(perk_cfg.get("allied_name", "")), a_cost]
		)


func _on_tab_bounty_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	set_active_tab(0)


func _on_tab_faction_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	set_active_tab(1)


func _on_faction_selected(idx: int) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	_selected_faction_idx = idx
	_active_tab = 1
	refresh_view()


func _on_donate_pressed() -> void:
	var fid: StringName = FactionDirector.FACTION_IDS[_selected_faction_idx]
	var res: Dictionary = FactionDirector.donate_star_cores(fid)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("rep_stamp", "SFX_UI", 0.03, -4.0)
		if _status_label != null:
			_status_label.text = "捐献完成：%s 声望升至 %+d" % [
				str(FactionDirector.FACTION_NAMES.get(fid, "")), int(res.get("new_rep", 0))
			]
	elif _status_label != null:
		_status_label.text = "当前无法捐献（星核不足或今夜已捐献）"
	refresh_view()


func _on_recover_pressed() -> void:
	var fid: StringName = FactionDirector.FACTION_IDS[_selected_faction_idx]
	var res: Dictionary = FactionDirector.complete_recovery_bounty(fid)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("rep_stamp", "SFX_UI", 0.03, -4.0)
		if _status_label != null:
			_status_label.text = "挽回悬赏完成：%s 声望 +%d" % [
				str(FactionDirector.FACTION_NAMES.get(fid, "")), FactionDirector.RECOVERY_BOUNTY_REP_GAIN
			]
	refresh_view()


func _on_trusted_perk_pressed() -> void:
	var fid: StringName = FactionDirector.FACTION_IDS[_selected_faction_idx]
	var res: Dictionary = FactionDirector.purchase_faction_perk(fid, &"trusted")
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.03, -4.0)
		if _status_label != null:
			_status_label.text = "已购入信赖专属特权"
	refresh_view()


func _on_allied_perk_pressed() -> void:
	var fid: StringName = FactionDirector.FACTION_IDS[_selected_faction_idx]
	var res: Dictionary = FactionDirector.purchase_faction_perk(fid, &"allied")
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.03, -4.0)
		if _status_label != null:
			_status_label.text = "已购入同盟终极特权"
	refresh_view()


func _on_tab_outpost_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.03, -6.0)
	set_active_tab(2)
	FocusLoopHelper.wire_overlay_tree(self, 2, false)


const OUTPOST_MAT_LABELS: Dictionary = {
	&"m_r1_01_phosphor": "浅滩暗磷粉",
	&"m_r1_02_wisteria_resin": "荧光紫藤脂",
	&"m_r1_03_bronze_shard": "旧港青铜片",
	&"m_r1_04_bell_ash": "摇铃蚀铁灰",
	&"m_r2_01_wreck_tar": "沉船焦油块",
	&"m_r2_02_mithril_rivet": "远征秘银铆",
	&"m_r2_03_bell_sand": "镇海钟鸣砂",
	&"m_r2_04_whale_oil_core": "幽蓝鲸脂核",
	&"m_r3_01_chrono_sand": "逆时铜砂",
	&"m_r3_02_obsidian_prism": "折光黑曜片",
	&"m_r3_03_siphon_coil": "过载导雷芯",
	&"m_r3_04_dying_sun_ash": "残阳炽金灰",
}
const OUTPOST_MECH_LABELS: Dictionary = {
	&"g1_1_north_lamp_gate": "北堤引灯闸",
	&"g2_1_pontoon_bridge": "雾湾沉船浮桥",
	&"g3_1_chain_bridge": "黑曜外环断链悬桥",
}


func _refresh_outposts_tab() -> void:
	for i: int in range(mini(_outpost_info_labels.size(), OutpostDirector.OUTPOST_IDS.size())):
		var oid: StringName = OutpostDirector.OUTPOST_IDS[i]
		var spec: Dictionary = OutpostDirector.get_spec(oid)
		var lv: int = OutpostDirector.get_level(oid)
		var next_cost: Dictionary = OutpostDirector.get_next_upgrade_cost(oid)
		var chk: Dictionary = OutpostDirector.can_upgrade(oid)
		var lines: PackedStringArray = PackedStringArray()
		lines.append("%s · %s (Lv.%d / 3)" % [str(spec.get("code", "")), str(spec.get("name", "")), lv])
		if lv >= OutpostDirector.MAX_LEVEL:
			lines.append("【全阵列共振】全部支援已就绪。")
			_outpost_upgrade_btns[i].text = "已满级 Lv.3"
			_outpost_upgrade_btns[i].disabled = true
		else:
			lines.append("下级效果：%s" % str(next_cost.get("summary", "")))
			var mat_parts: PackedStringArray = PackedStringArray()
			var mats: Dictionary = next_cost.get("materials", {}) as Dictionary
			for mid_v: Variant in mats.keys():
				var mid: StringName = StringName(str(mid_v))
				var need: int = int(mats[mid_v])
				var have: int = GameState.get_material_count(mid)
				var m_name: String = str(OUTPOST_MAT_LABELS.get(mid, str(mid)))
				mat_parts.append("%s %d/%d" % [m_name, have, need])
			lines.append("耗材：%d◆ · %s" % [int(next_cost.get("cores", 0)), " / ".join(mat_parts)])
			if not OutpostDirector.is_prereq_met(oid):
				var mech_id: StringName = StringName(str(spec.get("prereq_mechanism", "")))
				var mech_name: String = str(OUTPOST_MECH_LABELS.get(mech_id, str(mech_id)))
				lines.append("前置机关未启封：%s" % mech_name)
			_outpost_upgrade_btns[i].text = "投料升级至 Lv.%d" % (lv + 1)
			_outpost_upgrade_btns[i].disabled = not bool(chk.get("ok", false))
		_outpost_info_labels[i].text = "\n".join(lines)


func _on_outpost_upgrade_pressed(outpost_idx: int) -> void:
	if outpost_idx < 0 or outpost_idx >= OutpostDirector.OUTPOST_IDS.size():
		return
	var oid: StringName = OutpostDirector.OUTPOST_IDS[outpost_idx]
	var res: Dictionary = OutpostDirector.upgrade_outpost(oid)
	if _status_label != null:
		if bool(res.get("ok", false)):
			_status_label.text = "封舱哨已升级至 Lv.%d：%s" % [int(res.get("level", 1)), str(res.get("summary", ""))]
		else:
			_status_label.text = "暂不可升级：%s" % str(res.get("reason", ""))
	refresh_view()


func _on_daily_seed_launch_pressed() -> void:
	AudioManager.play_sfx_named("north_gate_depart", "SFX_UI", 0.02, -4.0)
	daily_seed_launch_requested.emit(FactionDirector.get_daily_seed_config())


func _on_close_pressed() -> void:
	AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.03, -6.0)
	visible = false
	close_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_bounty_board"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
