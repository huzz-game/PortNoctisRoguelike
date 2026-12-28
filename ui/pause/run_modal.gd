class_name RunModal
extends Control
## Unified compact Pause, Boss-Choice & Run-End modal (~66% viewport width) with pure pixel-icon
## build slots.
## 100% static Scene-First UI: 18 stat rows, 5 single-line damage rows, 5 weapon icon slots, and 32
## passive wick/seal icon slots.

signal resume_pressed()
signal return_tavern_pressed()

const ICON_FIREFLY: Texture2D = preload("res://assets/icons/icon_w01_firefly_bolt_64x64.png")
const ICON_PASSIVE: Texture2D = preload("res://assets/icons/icon_p01_stardust_needle_64x64.png")

const RANK_BADGES: Array[Texture2D] = [
	null,
	preload("res://ui/theme/textures/ui_rank_1_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_2_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_3_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_4_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_5_13x11.png"),
]
const RANK_BADGE_STAR: Texture2D = preload("res://ui/theme/textures/ui_rank_star_13x11.png")

const STAT_ICONS: Array[Texture2D] = [
	preload("res://assets/icons/stats/icon_stat_max_hp_24x24.png"),        # 0 最大生命
	preload("res://assets/icons/stats/icon_stat_attack_24x24.png"),        # 1 基础攻击
	preload("res://assets/icons/stats/icon_stat_armor_24x24.png"),         # 2 护甲减伤
	preload("res://assets/icons/stats/icon_stat_attack_speed_24x24.png"),  # 3 攻击速度
	preload("res://assets/icons/stats/icon_stat_crit_chance_24x24.png"),   # 4 暴击率
	preload("res://assets/icons/stats/icon_stat_crit_damage_24x24.png"),   # 5 暴击伤害
	preload("res://assets/icons/stats/icon_stat_extra_proj_24x24.png"),    # 6 额外弹道
	preload("res://assets/icons/stats/icon_stat_pierce_24x24.png"),        # 7 弹道穿透
	preload("res://assets/icons/stats/icon_stat_skill_area_24x24.png"),    # 8 技能范围
	preload("res://assets/icons/stats/icon_stat_shield_24x24.png"),        # 9 护盾上限
	preload("res://assets/icons/stats/icon_stat_move_speed_24x24.png"),    # 10 移动速度
	preload("res://assets/icons/stats/icon_stat_dodge_24x24.png"),         # 11 闪避率
	preload("res://assets/icons/stats/icon_stat_hp_regen_24x24.png"),      # 12 生命回复
	preload("res://assets/icons/stats/icon_stat_cooldown_24x24.png"),      # 13 冷却缩减
	preload("res://assets/icons/stats/icon_stat_light_radius_24x24.png"),  # 14 光域半径
	preload("res://assets/icons/stats/icon_stat_charge_rate_24x24.png"),   # 15 蓄能效率
	preload("res://assets/icons/stats/icon_stat_magnet_24x24.png"),        # 16 拾取磁吸
	preload("res://assets/icons/stats/icon_stat_xp_gain_24x24.png"),       # 17 星核经验
]

var _mode: StringName = &"pause"
var _weapon_mgr_ref: WeaponManager = null
var _cached_wick_entries: Array[Dictionary] = []
var _active_hover_glow: Control = null

@onready var _title_label: Label = $CenterBox/WindowPanel/RootVBox/TitleLabel
@onready var _stats_tab_btn: Button = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/TabRow/StatsTabBtn
)
@onready var _report_tab_btn: Button = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/TabRow/ReportTabBtn
)
@onready var _stats_scroll: ScrollContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/StatsScroll
)
@onready var _stats_grid: GridContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/StatsScroll/StatsGrid
)
@onready var _report_box: VBoxContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox
)
@onready var _kills_value_lbl: Label = (
	_report_box.get_node("SummaryRow/KillsCard/HBox/KillsValue") as Label
)
@onready var _cores_value_lbl: Label = (
	_report_box.get_node("SummaryRow/CoresCard/HBox/CoresValue") as Label
)
@onready var _midnight_tag: Label = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox/DamageHeaderRow/MidnightTag
)
@onready var _damage_list: VBoxContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox/DamageList
)
@onready var _loot_tray_panel: PanelContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox/LootTrayPanel
)
@onready var _loot_items_lbl: Label = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox/LootTrayPanel/LootVBox/LootItemsLabel
)
@onready var _beryl_note_lbl: Label = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/LeftCol/BoundedFrame/ReportBox/LootTrayPanel/LootVBox/BerylRecipeNote
)
var _loot_tween: Tween = null
@onready var _weapons_list: GridContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/RightCol/BuildFrame/BuildScroll/BuildVBox/WeaponsList
)
@onready var _wicks_title: Label = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/RightCol/BuildFrame/BuildScroll/BuildVBox/WicksTitle
)
@onready var _wicks_list: GridContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/RightCol/BuildFrame/BuildScroll/BuildVBox/WicksList
)
@onready var _mod_rules_title: Label = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/RightCol/BuildFrame/BuildScroll/BuildVBox/ModRulesTitle
)
@onready var _mod_rules_card: PanelContainer = (
	$CenterBox/WindowPanel/RootVBox/BodyRow/RightCol/BuildFrame/BuildScroll/BuildVBox/ModRulesCard
)
@onready var _mod_rules_label: Label = _mod_rules_card.get_node("ModRulesLabel") as Label
@onready var _resume_btn: Button = $CenterBox/WindowPanel/RootVBox/BottomButtons/ResumeBtn
@onready var _return_btn: Button = $CenterBox/WindowPanel/RootVBox/BottomButtons/ReturnBtn
@onready var _confirm_dialog: Control = $ConfirmDialog
@onready var _tooltip: PixelTooltip = $ModalTooltip


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	_set_active_tab(true)


func _input(event: InputEvent) -> void:
	if not visible or _confirm_dialog == null or not _confirm_dialog.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel_return_pressed()


func get_mode() -> StringName:
	return _mode


func is_confirm_dialog_open() -> bool:
	return _confirm_dialog != null and _confirm_dialog.visible


static func format_compact_damage(dmg: int) -> String:
	if dmg >= 100000:
		return "%dk" % int(round(float(dmg) / 1000.0))
	if dmg >= 1000:
		return "%.1fk" % (float(dmg) / 1000.0)
	return "%d" % dmg


func open_modal(
	mode: StringName,
	stats: StatBlock,
	weapon_mgr: WeaponManager,
	summary: Dictionary
) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mode = mode
	_weapon_mgr_ref = weapon_mgr
	_on_badge_unhovered()
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	match _mode:
		&"boss_choice":
			_title_label.text = "击败首领"
		&"victory":
			_title_label.text = "讨伐成功"
		&"extracted":
			_title_label.text = "信标撤离"
		&"recalled":
			_title_label.text = "安全撤离"
		&"defeat":
			_title_label.text = "归港失败"
		_:
			_title_label.text = "游戏暂停"

	_resume_btn.visible = (_mode == &"pause" or _mode == &"boss_choice")
	var loc_resume: String = tr("UI_PAUSE_RESUME")
	_resume_btn.text = loc_resume if loc_resume != "UI_PAUSE_RESUME" else "继续战斗"
	if _return_btn != null:
		var hide_ret: bool = bool(summary.get("hide_return_btn", false))
		_return_btn.visible = not hide_ret
		var loc_ret: String = tr("UI_PAUSE_RETURN_TAVERN")
		_return_btn.text = loc_ret if loc_ret != "UI_PAUSE_RETURN_TAVERN" else "返回酒馆"

	if _mode == &"pause":
		AudioManager.play_sfx_named("pause_open", "SFX_UI", 0.02, -1.0)
		AudioManager.set_pause_muffle(true)
	else:
		AudioManager.set_pause_muffle(false, true)

	_populate_stats(stats)
	_populate_report(weapon_mgr, summary)
	_populate_loot_tray(summary)
	_populate_build(weapon_mgr)
	_set_active_tab(_mode == &"pause")
	visible = true
	FocusLoopHelper.wire_overlay_tree(self, 2, true)


func _populate_loot_tray(summary: Dictionary) -> void:
	if _loot_tray_panel == null:
		return
	var is_summary: bool = _mode != &"pause"
	_loot_tray_panel.visible = is_summary
	if not is_summary:
		return
	var gained: Dictionary = summary.get("materials_gained", {}) as Dictionary
	var parts: PackedStringArray = PackedStringArray()
	for mid_v: Variant in gained.keys():
		var qty: int = int(gained[mid_v])
		if qty <= 0:
			continue
		var mid: StringName = StringName(str(mid_v))
		var mdef: Dictionary = ExpeditionDirector.ACT1_MATERIALS.get(mid, {}) as Dictionary
		parts.append("%s ×%d" % [str(mdef.get("name", String(mid))), qty])
	if _loot_items_lbl != null:
		_loot_items_lbl.text = " · ".join(parts) if not parts.is_empty() else "本次未拾取炼金残材"

	if _beryl_note_lbl != null:
		var craftable_names: PackedStringArray = PackedStringArray()
		for entry: Dictionary in ExpeditionDirector.get_all_craftable_adventure_items():
			if bool(entry.get("can_craft", false)) and not bool(entry.get("owned", false)):
				craftable_names.append(str(entry.get("name", "")))
		if not craftable_names.is_empty():
			_beryl_note_lbl.visible = true
			_beryl_note_lbl.text = "★ 琉璃便签：带回材料已可于酒馆琉璃桌炼制【%s】！" % "、".join(craftable_names)
		else:
			_beryl_note_lbl.visible = false

	# 0.30s wooden-tray ceremonial drop-in (skippable on any click/key)
	if _loot_tween != null and _loot_tween.is_valid():
		_loot_tween.kill()
	_loot_tray_panel.modulate.a = 0.0
	_loot_tween = create_tween().set_ignore_time_scale(true)
	_loot_tween.tween_property(_loot_tray_panel, "modulate:a", 1.0, 0.30)


func close_modal() -> void:
	_on_badge_unhovered()
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	AudioManager.set_pause_muffle(false)
	visible = false


func prepare_for_scene_exit() -> void:
	_on_badge_unhovered()
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func trigger_resume() -> void:
	AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -1.0)
	AudioManager.set_pause_muffle(false)
	resume_pressed.emit()


func _populate_stats(stats: StatBlock) -> void:
	var cells: Array[Node] = _stats_grid.get_children()
	if stats == null:
		for child: Node in cells:
			if child is Control:
				(child as Control).visible = false
		return

	var rows: Array[Dictionary] = stats.get_display_rows()
	for i: int in range(cells.size()):
		var cell: Control = cells[i] as Control
		if cell == null:
			continue
		if i < rows.size():
			var r: Dictionary = rows[i]
			var icon_rect: TextureRect = cell.get_node("HBox/Icon") as TextureRect
			var name_lbl: Label = cell.get_node("HBox/NameLabel") as Label
			var val_lbl: Label = cell.get_node("HBox/ValueLabel") as Label
			icon_rect.texture = STAT_ICONS[i % STAT_ICONS.size()]
			name_lbl.text = str(r["name"])
			val_lbl.text = str(r["value"])
			cell.visible = true
		else:
			cell.visible = false


func _populate_report(weapon_mgr: WeaponManager, summary: Dictionary) -> void:
	_kills_value_lbl.text = format_compact_damage(int(summary.get("kills", 0)))
	_cores_value_lbl.text = "%d" % int(summary.get("kept_cores", summary.get("earned_cores", 0)))
	_midnight_tag.visible = bool(summary.get("beyond_midnight", false))

	var row_nodes: Array[Node] = _damage_list.get_children()
	if weapon_mgr == null:
		for child: Node in row_nodes:
			if child is Control:
				(child as Control).visible = false
		return

	var report: Array[Dictionary] = weapon_mgr.get_damage_report()
	var total_dmg: float = 0.0
	for entry: Dictionary in report:
		total_dmg += float(int(entry.get("damage", 0)))

	for i: int in range(row_nodes.size()):
		var row: Control = row_nodes[i] as Control
		if row == null:
			continue
		if i < report.size():
			var entry: Dictionary = report[i]
			var dmg: int = int(entry.get("damage", 0))
			var share_pct: float = (float(dmg) / total_dmg) * 100.0 if total_dmg > 0.0 else 0.0
			var icon_rect: TextureRect = row.get_node("HBox/IconSlot/Icon") as TextureRect
			var rank_rect: TextureRect = row.get_node("HBox/IconSlot/RankBadge") as TextureRect
			var name_lbl: Label = row.get_node("HBox/NameLabel") as Label
			var bar: ProgressBar = row.get_node("HBox/ShareBar") as ProgressBar
			var val_lbl: Label = row.get_node("HBox/ValueLabel") as Label
			var tex: Texture2D = entry.get("icon") as Texture2D
			var lvl: int = int(entry.get("level", 1))
			var is_awk: bool = bool(entry.get("awakened", false))
			icon_rect.texture = tex if tex != null else ICON_FIREFLY
			_apply_rank_badge(rank_rect, lvl, is_awk)
			name_lbl.text = str(entry.get("name", ""))
			val_lbl.text = "%s (%.0f%%)" % [format_compact_damage(dmg), share_pct]
			bar.value = share_pct
			row.visible = true
		else:
			row.visible = false


func _apply_rank_badge(rank_rect: TextureRect, level: int, awakened: bool) -> void:
	if rank_rect == null:
		return
	if awakened:
		rank_rect.texture = RANK_BADGE_STAR
		rank_rect.visible = true
		return
	var clamped: int = clampi(level, 1, RANK_BADGES.size() - 1)
	rank_rect.texture = RANK_BADGES[clamped]
	rank_rect.visible = rank_rect.texture != null


func _populate_build(weapon_mgr: WeaponManager) -> void:
	var weapon_badges: Array[Node] = _weapons_list.get_children()
	var wick_badges: Array[Node] = _wicks_list.get_children()
	_cached_wick_entries.clear()
	if weapon_mgr == null:
		for child: Node in weapon_badges:
			if child is Control:
				(child as Control).visible = false
		for child: Node in wick_badges:
			if child is Control:
				(child as Control).visible = false
		_wicks_title.visible = false
		_wicks_list.visible = false
		_refresh_mod_rules_section()
		return

	for i: int in range(weapon_badges.size()):
		var badge: Control = weapon_badges[i] as Control
		if badge == null:
			continue
		if i < weapon_mgr.weapon_slots.size():
			var slot: Dictionary = weapon_mgr.weapon_slots[i]
			var wdata: WeaponData = slot["data"] as WeaponData
			var awakened: bool = bool(slot["awakened"])
			var lvl: int = int(slot["level"])
			var icon_rect: TextureRect = badge.get_node("Icon") as TextureRect
			var rank_rect: TextureRect = badge.get_node("RankBadge") as TextureRect
			var glow: Control = badge.get_node("HoverGlow") as Control
			var mod_badge: ModBadge = badge.get_node_or_null("ModBadge") as ModBadge
			icon_rect.texture = wdata.icon if wdata.icon != null else ICON_FIREFLY
			_apply_rank_badge(rank_rect, lvl, awakened)
			if mod_badge != null:
				mod_badge.refresh_provenance(&"weapon", wdata.weapon_id)
			if glow != null:
				glow.visible = false
			badge.visible = true
		else:
			badge.visible = false

	for ace_key: Variant in weapon_mgr.owned_aces.keys():
		var ace_obj: AceSealData = weapon_mgr.owned_aces[ace_key] as AceSealData
		if ace_obj != null:
			_cached_wick_entries.append({"kind": &"ace", "ace": ace_obj})
	for wick_key: Variant in weapon_mgr.owned_wicks.keys():
		var w_entry: Dictionary = weapon_mgr.owned_wicks[wick_key] as Dictionary
		var wk_obj: WickData = w_entry.get("data") as WickData
		if wk_obj != null:
			_cached_wick_entries.append({
				"kind": &"wick",
				"data": wk_obj,
				"level": int(w_entry.get("level", 1)),
			})
	var has_wicks: bool = not _cached_wick_entries.is_empty()
	_wicks_title.visible = has_wicks
	_wicks_list.visible = has_wicks
	for i: int in range(wick_badges.size()):
		var badge: Control = wick_badges[i] as Control
		if badge == null:
			continue
		if has_wicks and i < _cached_wick_entries.size():
			var item_entry: Dictionary = _cached_wick_entries[i]
			var entry_kind: StringName = item_entry.get("kind", &"wick") as StringName
			var icon_rect: TextureRect = badge.get_node("Icon") as TextureRect
			var rank_rect: TextureRect = badge.get_node("RankBadge") as TextureRect
			var glow: Control = badge.get_node("HoverGlow") as Control
			var mod_badge: ModBadge = badge.get_node_or_null("ModBadge") as ModBadge
			if entry_kind == &"ace":
				var ace_d: AceSealData = item_entry["ace"] as AceSealData
				icon_rect.texture = ace_d.icon if ace_d.icon != null else ICON_PASSIVE
				_apply_rank_badge(rank_rect, 1, true)
				if mod_badge != null:
					mod_badge.refresh_provenance(&"ace", ace_d.ace_id)
			else:
				var wick: WickData = item_entry["data"] as WickData
				var lvl: int = int(item_entry["level"])
				icon_rect.texture = wick.icon if wick.icon != null else ICON_PASSIVE
				_apply_rank_badge(rank_rect, lvl, false)
				if mod_badge != null:
					mod_badge.refresh_provenance(&"wick", wick.wick_id)
			if glow != null:
				glow.visible = false
			badge.visible = true
		else:
			badge.visible = false
	_refresh_mod_rules_section()


func _refresh_mod_rules_section() -> void:
	if _mod_rules_title == null or _mod_rules_card == null or _mod_rules_label == null:
		return
	var summaries: Array[Dictionary] = ContentRegistry.get_active_mod_summaries()
	if summaries.is_empty():
		_mod_rules_title.visible = false
		_mod_rules_card.visible = false
		_mod_rules_label.text = ""
		return
	var lines := PackedStringArray()
	for s: Dictionary in summaries:
		var dname: String = str(s.get("display_name", s.get("mod_id", "")))
		var rtxt: String = str(s.get("rule_summary", "")).strip_edges()
		lines.append("· %s%s" % [dname, ("：" + rtxt) if not rtxt.is_empty() else ""])
	_mod_rules_label.text = "\n".join(lines)
	_mod_rules_title.visible = true
	_mod_rules_card.visible = true


func _on_weapon_badge_hovered(idx: int) -> void:
	if _weapon_mgr_ref == null or idx < 0 or idx >= _weapon_mgr_ref.weapon_slots.size():
		return
	var badge: Control = _weapons_list.get_child(idx) as Control
	if badge == null or not badge.visible:
		return
	_set_badge_hover_glow(badge)
	if _tooltip == null:
		return
	var slot: Dictionary = _weapon_mgr_ref.weapon_slots[idx]
	var wdata: WeaponData = slot["data"] as WeaponData
	var awakened: bool = bool(slot["awakened"])
	var marrow: MarrowData = slot.get("marrow") as MarrowData
	var lvl: int = int(slot["level"])
	var w_title: String = _weapon_mgr_ref.get_slot_display_name(slot)
	var is_innate: bool = (wdata.weapon_id == _weapon_mgr_ref.innate_weapon_id)
	var w_sub: String = "%s · Lv.%d / 5" % ["本命武装" if is_innate else "主动武装", lvl]
	var w_body: String = wdata.short_desc
	if awakened:
		w_sub = (
			"★ 星髓淬变 · %s" % marrow.display_name
			if marrow != null
			else "★ 星核觉醒"
		)
		w_body = (
			"%s\n%s" % [wdata.awakened_desc, marrow.short_desc]
			if marrow != null
			else wdata.awakened_desc
		)
	var prov_w: String = ContentRegistry.format_provenance_tooltip_line(&"weapon", wdata.weapon_id)
	_tooltip.show_for_anchor(badge, {
		"icon": wdata.icon,
		"title": w_title,
		"subtitle": w_sub,
		"body": w_body,
		"stats": prov_w,
	})


func _on_wick_badge_hovered(idx: int) -> void:
	if idx < 0 or idx >= _cached_wick_entries.size():
		return
	var badge: Control = _wicks_list.get_child(idx) as Control
	if badge == null or not badge.visible:
		return
	_set_badge_hover_glow(badge)
	if _tooltip == null:
		return
	var w_entry: Dictionary = _cached_wick_entries[idx]
	if (w_entry.get("kind", &"wick") as StringName) == &"ace":
		var ace_d: AceSealData = w_entry["ace"] as AceSealData
		var prov_ace: String = ContentRegistry.format_provenance_tooltip_line(&"ace", ace_d.ace_id)
		_tooltip.show_for_anchor(badge, {
			"icon": ace_d.icon,
			"title": ace_d.display_name,
			"subtitle": "★ 王牌秘印 · 唯一铭刻",
			"body": ace_d.short_desc,
			"stats": prov_ace,
		})
		return
	var wick: WickData = w_entry["data"] as WickData
	var lvl: int = int(w_entry["level"])
	var stat_summary: String = " · ".join(
		UpgradeDirector.format_wick_level_stats(wick, lvl).split("\n", false)
	)
	var stats_out: String = "当前加成：%s" % stat_summary if not stat_summary.is_empty() else ""
	var prov_wk: String = ContentRegistry.format_provenance_tooltip_line(&"wick", wick.wick_id)
	if not prov_wk.is_empty():
		stats_out = (stats_out + "\n" + prov_wk) if not stats_out.is_empty() else prov_wk
	_tooltip.show_for_anchor(badge, {
		"icon": wick.icon,
		"title": wick.display_name,
		"subtitle": "被动加持 · Lv.%d / %d" % [lvl, wick.max_level],
		"body": wick.short_desc,
		"stats": stats_out,
	})


func _set_badge_hover_glow(badge: Control) -> void:
	if _active_hover_glow != null and is_instance_valid(_active_hover_glow):
		_active_hover_glow.visible = false
	var glow: Control = badge.get_node_or_null("HoverGlow") as Control
	if glow != null:
		glow.visible = true
		_active_hover_glow = glow


func _on_badge_unhovered() -> void:
	if _active_hover_glow != null and is_instance_valid(_active_hover_glow):
		_active_hover_glow.visible = false
	_active_hover_glow = null
	if _tooltip != null:
		_tooltip.hide_tooltip()


func _set_active_tab(show_stats: bool) -> void:
	_on_badge_unhovered()
	_stats_scroll.visible = show_stats
	_report_box.visible = not show_stats
	_stats_tab_btn.text = "角色属性"
	_report_tab_btn.text = "本夜战报"
	_stats_tab_btn.theme_type_variation = &"FolderTabActive" if show_stats else &"FolderTabInactive"
	_report_tab_btn.theme_type_variation = &"FolderTabInactive" if show_stats else &"FolderTabActive"
	_stats_tab_btn.z_index = 2 if show_stats else 0
	_report_tab_btn.z_index = 0 if show_stats else 2
	_stats_tab_btn.set_pressed_no_signal(show_stats)
	_report_tab_btn.set_pressed_no_signal(not show_stats)


func _on_stats_tab_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_set_active_tab(true)


func _on_report_tab_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_set_active_tab(false)


func _on_resume_pressed() -> void:
	trigger_resume()


func _on_return_tavern_pressed() -> void:
	if _return_btn != null and not _return_btn.visible:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	if _mode == &"pause" and _confirm_dialog != null:
		_on_badge_unhovered()
		_confirm_dialog.visible = true
		return
	return_tavern_pressed.emit()


func _on_cancel_return_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	if _confirm_dialog != null:
		_confirm_dialog.visible = false


func _on_confirm_return_pressed() -> void:
	AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.0, 0.0)
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	return_tavern_pressed.emit()
