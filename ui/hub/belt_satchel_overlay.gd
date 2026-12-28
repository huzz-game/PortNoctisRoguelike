class_name BeltSatchelOverlay
extends Control
## Plan B — Bottom-Center 1-to-3-Row Expandable Star-Core Reliquary Bar ("星匣", [B]).
## - Always docked cleanly at the bottom edge during Hub / Exploration (1 row of 8 hotkeyed 1-8 slots
##   + glowing Star-Core Expand Toggle on the right; ZERO screen dimming, ZERO blocking movement!).
## - Pressing [B] or clicking ▲ expands upward in-place from 1 row (8 slots) into 3 rows (26 slots total)
##   with 4 horizontal category tabs (全部 / 任务秘钥 / 探索遗器 / 炼金材料) inside the unified obsidian-iron
##   & antique brass Star-Core Reliquary 9-slice bezel crowned by the radiant 8-point Star-Core Keystone gem.
## - Floating ItemPopoverCard rises directly ABOVE any hovered/clicked slot (NO permanent side panel!):
##   * Hover -> crisp info tooltip (icon, name, stackability, origin, description).
##   * Click usable item -> pins popover & reveals ★ UseItemBtn inside the popover.
##   * Non-usable items (Quest Keys, Materials) -> clean info-only popover with NO button.
## - Automatically hides in Combat arenas (`set_combat_hidden(true)` or auto-detected combat scene).
## - 100% Scene-First (zero Node.new(), zero runtime add_theme_*_override).

signal item_used(item_id: StringName, action_id: StringName, remaining: int)
signal portable_sigil_requested(item_id: StringName)
signal recall_port_requested(item_id: StringName)

const HOTBAR_SLOTS: int = 8
const SLOT_CAPACITY: int = 26
const MATERIAL_IDS: Array[StringName] = [
	&"m_r1_01_phosphor",
	&"m_r1_02_wisteria_resin",
	&"m_r1_03_bronze_shard",
	&"m_r1_04_bell_ash",
	&"m_r2_01_wreck_tar",
	&"m_r2_02_mithril_rivet",
	&"m_r2_03_bell_sand",
	&"m_r2_04_whale_oil_core",
	&"m_r3_01_chrono_sand",
	&"m_r3_02_obsidian_prism",
	&"m_r3_03_siphon_coil",
	&"m_r3_04_dying_sun_ash",
]
const TAB_ORDER: Array[StringName] = [&"all", &"quest", &"tools", &"materials"]

const MATERIAL_FALLBACK_NAMES: Dictionary = {
	&"m_r1_01_phosphor": "浅滩暗磷粉",
	&"m_r1_02_wisteria_resin": "荧光紫藤脂",
	&"m_r1_03_bronze_shard": "旧港青铜片",
	&"m_r1_04_bell_ash": "摇铃蚀铁灰",
	&"m_r2_01_wreck_tar": "沉船焦油块",
	&"m_r2_02_mithril_rivet": "船坞秘银铆",
	&"m_r2_03_bell_sand": "潮汐钟鸣砂",
	&"m_r2_04_whale_oil_core": "深海鲸脂油",
	&"m_r3_01_chrono_sand": "星核逆时砂",
	&"m_r3_02_obsidian_prism": "黑曜棱晶碎",
	&"m_r3_03_siphon_coil": "铜金导雷芯",
	&"m_r3_04_dying_sun_ash": "余烬炽金灰",
}

const REGION_ORIGIN_HINTS: Dictionary = {
	&"wisteria_shallows": "紫霜浅滩·潮兽/打捞漩涡",
	&"wreckmist_bay": "沉舟雾湾·船骸潮兽/打捞",
	&"sol_crater": "星核坠坑·裂谷潮兽/打捞",
}

const CATEGORY_LABEL_ZH: Dictionary = {
	&"quest": "任务秘钥",
	&"tools": "探索遗器",
	&"materials": "炼金材料",
}

@export var satchel_bar_enabled: bool = false

var _is_open: bool = false
var _combat_hidden: bool = false
var _active_tab: StringName = &"all"
var _hovered_idx: int = -1
var _selected_idx: int = -1
var _active_slots: Array[Dictionary] = []
var _persist_inventory: bool = true
var _material_overrides: Dictionary = {}
var _icon_cache: Dictionary = {}

var _slot_btns: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_counts: Array[Label] = []
var _tab_btns: Dictionary = {}
var _pickup_pops: Array[PanelContainer] = []
var _pickup_labels: Array[Label] = []
var _pickup_timers: Array[float] = [0.0, 0.0, 0.0, 0.0]

@onready var _bottom_dock: VBoxContainer = $BottomDock
@onready var _satchel_drawer: PanelContainer = $BottomDock/SatchelDrawer
@onready var _expanded_header: HBoxContainer = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader
@onready var _capacity_lbl: Label = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/CapacityLabel
@onready var _tab_all_btn: Button = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/TabAllBtn
@onready var _tab_quest_btn: Button = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/TabQuestBtn
@onready var _tab_tools_btn: Button = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/TabToolsBtn
@onready var _tab_materials_btn: Button = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/TabMaterialsBtn
@onready var _close_btn: Button = $BottomDock/SatchelDrawer/BarVBox/ExpandedHeader/CloseBtn
@onready var _upper_rows_grid: GridContainer = $BottomDock/SatchelDrawer/BarVBox/UpperRowsGrid
@onready var _hotbar_row: HBoxContainer = $BottomDock/SatchelDrawer/BarVBox/HotbarRow
@onready var _expand_btn: Button = $BottomDock/SatchelDrawer/BarVBox/HotbarRow/ExpandBtn
@onready var _expand_hint: Label = $BottomDock/SatchelDrawer/BarVBox/HotbarRow/ExpandBtn/ExpandHint
@onready var _pouch_icon: TextureRect = $BottomDock/SatchelDrawer/BarVBox/HotbarRow/ExpandBtn/PouchIcon

@onready var _popover_card: PanelContainer = $ItemPopoverCard
@onready var _preview_icon: TextureRect = $ItemPopoverCard/PopVBox/TopRow/PreviewFrame/PreviewIcon
@onready var _note_title: Label = $ItemPopoverCard/PopVBox/TopRow/TitleCol/NoteTitle
@onready var _note_meta: Label = $ItemPopoverCard/PopVBox/TopRow/TitleCol/NoteMeta
@onready var _note_origin: Label = $ItemPopoverCard/PopVBox/TopRow/TitleCol/NoteOrigin
@onready var _note_body: Label = $ItemPopoverCard/PopVBox/NoteBody
@onready var _action_hint_lbl: Label = $ItemPopoverCard/PopVBox/ActionHintLabel
@onready var _use_item_btn: Button = $ItemPopoverCard/PopVBox/UseItemBtn

@onready var _pickup_pool_box: VBoxContainer = $BottomRightAnchor/PickupBouncePool


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	BackpackInventory.ensure_loaded()
	if _persist_inventory:
		BackpackInventory.ensure_save_loaded()
	_bind_static_nodes()
	if _popover_card != null:
		_popover_card.visible = false
	if _close_btn != null:
		_close_btn.pressed.connect(close_satchel)
	if _expand_btn != null:
		_expand_btn.pressed.connect(toggle_satchel)
	if _use_item_btn != null:
		_use_item_btn.pressed.connect(_on_use_item_pressed)
	var eb: Node = _get_event_bus()
	if eb != null and eb.has_signal("meta_profile_changed"):
		if not eb.is_connected("meta_profile_changed", refresh_slots):
			eb.connect("meta_profile_changed", refresh_slots)
	_apply_expanded_state(false)
	select_tab(_active_tab, false)
	_sync_combat_visibility_auto()
	set_satchel_bar_enabled(satchel_bar_enabled)


func _get_event_bus() -> Node:
	return get_node_or_null("/root/EventBus")


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _get_material_count_safe(mid: StringName) -> int:
	if _material_overrides.has(mid):
		return maxi(0, int(_material_overrides[mid]))
	var gs: Node = _get_game_state()
	if gs != null and gs.has_method("get_material_count"):
		return int(gs.call("get_material_count", mid))
	return 0


func set_material_count_override(mid: StringName, count: int) -> void:
	_material_overrides[mid] = maxi(0, count)
	refresh_slots()


func _play_ui_sfx(sfx_name: String, pitch_var: float = 0.04, db: float = -6.0) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx_named"):
		am.call("play_sfx_named", sfx_name, "SFX_UI", pitch_var, db)


func _load_icon_cached(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _icon_cache.has(res_path):
		return _icon_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var tex: Texture2D = load(res_path) as Texture2D
		_icon_cache[res_path] = tex
		return tex
	return null


func _bind_static_nodes() -> void:
	_tab_btns = {
		&"all": _tab_all_btn,
		&"quest": _tab_quest_btn,
		&"tools": _tab_tools_btn,
		&"materials": _tab_materials_btn,
	}
	for tab_id: StringName in TAB_ORDER:
		var tb: Button = _tab_btns.get(tab_id, null) as Button
		if tb != null:
			var tid: StringName = tab_id
			tb.pressed.connect(func() -> void: select_tab(tid, true))

	_slot_btns.clear()
	_slot_icons.clear()
	_slot_counts.clear()
	# Slots 0..7 live in permanent bottom HotbarRow; Slots 8..25 live in upward-expanding UpperRowsGrid!
	for i: int in range(SLOT_CAPACITY):
		var container: Node = _hotbar_row
		if i >= HOTBAR_SLOTS:
			container = _upper_rows_grid
		var b: Button = container.get_node_or_null("Slot%d" % i) as Button if container != null else null
		if b != null:
			_slot_btns.append(b)
			_slot_icons.append(b.get_node_or_null("IconRect") as TextureRect)
			_slot_counts.append(b.get_node_or_null("CountLabel") as Label)
			var idx: int = i
			b.mouse_entered.connect(func() -> void: _on_slot_hover(idx, true))
			b.mouse_exited.connect(func() -> void: _on_slot_hover(idx, false))
			b.focus_entered.connect(func() -> void: _on_slot_hover(idx, true))
			b.focus_exited.connect(func() -> void: _on_slot_hover(idx, false))
			b.pressed.connect(func() -> void: _on_slot_pressed(idx))

	_pickup_pops.clear()
	_pickup_labels.clear()
	if _pickup_pool_box != null:
		for i: int in range(4):
			var p: PanelContainer = _pickup_pool_box.get_node_or_null("PickupPop%d" % i) as PanelContainer
			if p != null:
				p.visible = false
				_pickup_pops.append(p)
				var l: Label = p.get_node_or_null("PopLabel") as Label
				if l != null:
					_pickup_labels.append(l)


func _process(delta: float) -> void:
	for i: int in range(mini(_pickup_pops.size(), _pickup_timers.size())):
		if _pickup_timers[i] > 0.0:
			_pickup_timers[i] = maxf(0.0, _pickup_timers[i] - delta)
			if _pickup_timers[i] <= 0.0:
				_pickup_pops[i].visible = false


func _sync_combat_visibility_auto() -> void:
	var in_combat: bool = false
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var spath: String = tree.current_scene.scene_file_path.to_lower()
		var sname: String = tree.current_scene.name.to_lower()
		if spath.ends_with("/run.tscn") or sname == "run" or spath.contains("/combat/") or spath.contains("/arena"):
			in_combat = true
	if in_combat:
		set_combat_hidden(true)


func set_satchel_bar_enabled(enabled: bool) -> void:
	## Feature switch: paused/hidden by default until producer enables backpack display.
	satchel_bar_enabled = enabled
	if not enabled:
		close_satchel()
	if _bottom_dock != null:
		_bottom_dock.visible = satchel_bar_enabled and (not _combat_hidden)


func is_satchel_bar_enabled() -> bool:
	return satchel_bar_enabled


func set_combat_hidden(is_hidden: bool) -> void:
	## Automatically hides the entire bottom inventory bar in combat regions & restores on hub return!
	_combat_hidden = is_hidden
	if is_hidden:
		_is_open = false
		_hovered_idx = -1
		_selected_idx = -1
		_apply_expanded_state(false)
		if _popover_card != null:
			_popover_card.visible = false
	if _bottom_dock != null:
		_bottom_dock.visible = satchel_bar_enabled and (not _combat_hidden)


func is_combat_hidden() -> bool:
	return _combat_hidden


func get_static_counts() -> Dictionary:
	return {
		"satchel_slots": _slot_btns.size(),
		"hotbar_slots": HOTBAR_SLOTS,
		"pickup_pool_slots": _pickup_pops.size(),
		"tabs_count": _tab_btns.size(),
	}


func get_active_tab() -> StringName:
	return _active_tab


func get_occupied_slot_count() -> int:
	return _active_slots.size()


func is_popover_visible() -> bool:
	return _popover_card != null and _popover_card.visible


func select_tab(tab_id: StringName, play_sfx: bool = true) -> void:
	if not TAB_ORDER.has(tab_id):
		return
	_active_tab = tab_id
	_hovered_idx = -1
	_selected_idx = -1
	_update_tab_visuals()
	refresh_slots()
	if play_sfx:
		_play_ui_sfx("ui_click", 0.04, -7.0)


func _update_tab_visuals() -> void:
	for tid: StringName in TAB_ORDER:
		var tb: Button = _tab_btns.get(tid, null) as Button
		if tb != null:
			tb.set_pressed_no_signal(tid == _active_tab)


func _apply_expanded_state(expanded: bool) -> void:
	if _expanded_header != null:
		_expanded_header.visible = expanded
	if _upper_rows_grid != null:
		_upper_rows_grid.visible = expanded
	if _expand_btn != null:
		_expand_btn.set_pressed_no_signal(expanded)
	if _expand_hint != null:
		_expand_hint.text = "▼ [B]" if expanded else "▲ [B]"


func toggle_satchel() -> void:
	if not satchel_bar_enabled or _combat_hidden:
		return
	if _is_open:
		close_satchel()
	else:
		open_satchel()


func open_satchel(initial_tab: StringName = &"") -> void:
	if not satchel_bar_enabled or _combat_hidden:
		return
	_is_open = true
	if initial_tab != &"" and TAB_ORDER.has(initial_tab):
		_active_tab = initial_tab
	_hovered_idx = -1
	_selected_idx = -1
	_update_tab_visuals()
	_apply_expanded_state(true)
	refresh_slots()
	_play_ui_sfx("ui_click", 0.04, -6.0)


func close_satchel() -> void:
	_is_open = false
	_hovered_idx = -1
	_selected_idx = -1
	_apply_expanded_state(false)
	_sync_slot_selection_visuals()
	if _popover_card != null:
		_popover_card.visible = false


func is_satchel_open() -> bool:
	return _is_open


func _get_material_display_name_safe(mid: StringName) -> String:
	var ed: Node = get_node_or_null("/root/ExpeditionDirector")
	if ed != null and ed.has_method("get_material_display_name"):
		return str(ed.call("get_material_display_name", mid))
	return str(MATERIAL_FALLBACK_NAMES.get(mid, String(mid)))


func _get_material_lore_safe(mid: StringName) -> String:
	var ed: Node = get_node_or_null("/root/ExpeditionDirector")
	if ed != null and ed.has_method("get_material_lore"):
		return str(ed.call("get_material_lore", mid))
	return "可用于无日港炼金工坊调配药剂与探索工具。"


func _get_material_region_safe(mid: StringName) -> StringName:
	var ed: Node = get_node_or_null("/root/ExpeditionDirector")
	if ed != null:
		var act1: Variant = ed.get("ACT1_MATERIALS")
		if act1 is Dictionary:
			var cfg: Dictionary = (act1 as Dictionary).get(mid, {}) as Dictionary
			return cfg.get("region", &"wisteria_shallows") as StringName
	return &"wisteria_shallows"


func push_material_pickup(mat_id: StringName, amount: int = 1) -> void:
	var mname: String = _get_material_display_name_safe(mat_id)
	_push_pickup_toast("%s +%d" % [mname, amount])
	refresh_slots()


func push_item_pickup(item_id: StringName, amount: int = 1) -> void:
	BackpackInventory.ensure_loaded()
	var def: Dictionary = BackpackInventory.get_item_def(item_id)
	var iname: String = str(def.get("name_zh", item_id))
	_push_pickup_toast("%s +%d" % [iname, amount])
	refresh_slots()


func _push_pickup_toast(text_line: String) -> void:
	var chosen: int = 0
	for i: int in range(_pickup_pops.size()):
		if _pickup_timers[i] <= 0.0:
			chosen = i
			break
	if chosen < _pickup_pops.size():
		_pickup_pops[chosen].visible = true
		if chosen < _pickup_labels.size():
			_pickup_labels[chosen].text = text_line
		_pickup_timers[chosen] = 2.4
	if _pouch_icon != null:
		var tw: Tween = create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(_pouch_icon, "modulate", Color(1.3, 1.15, 0.85, 1.0), 0.10)
		tw.tween_property(_pouch_icon, "modulate", Color.WHITE, 0.14)


func _build_slots_for_active_tab() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []

	if _active_tab == &"all" or _active_tab == &"quest" or _active_tab == &"tools":
		var cat_query: StringName = &"all" if _active_tab == &"all" else _active_tab
		var defs: Array[Dictionary] = BackpackInventory.get_items_by_category(cat_query)
		for def: Dictionary in defs:
			var iid: StringName = StringName(str(def.get("item_id", "")))
			var cnt: int = BackpackInventory.get_item_count(iid)
			if cnt <= 0:
				continue
			var entry: Dictionary = {
				"item_id": iid,
				"category": StringName(str(def.get("category", "tools"))),
				"name_zh": str(def.get("name_zh", iid)),
				"icon_res": str(def.get("icon_res", "")),
				"total_count": cnt,
				"stackable": bool(def.get("stackable", false)),
				"max_stack": int(def.get("max_stack", 1)),
				"origin_zh": str(def.get("origin_zh", "无日港")),
				"desc_zh": str(def.get("desc_zh", "")),
				"usable": bool(def.get("usable", false)),
				"use_label": str(def.get("use_label", "使用")),
				"action_id": StringName(str(def.get("action_id", ""))),
			}
			BackpackInventory.expand_entry_into_slots(entry, slots, SLOT_CAPACITY)

	if _active_tab == &"all" or _active_tab == &"materials":
		for mid: StringName in MATERIAL_IDS:
			var cnt: int = _get_material_count_safe(mid)
			if cnt <= 0:
				continue
			var mname: String = _get_material_display_name_safe(mid)
			var origin: String = str(REGION_ORIGIN_HINTS.get(_get_material_region_safe(mid), "东海海域"))
			var lore: String = _get_material_lore_safe(mid)
			var entry: Dictionary = {
				"item_id": mid,
				"category": &"materials",
				"name_zh": mname,
				"icon_res": "res://assets/icons/backpack/icon_%s_48x48.png" % String(mid),
				"total_count": cnt,
				"stackable": true,
				"max_stack": BackpackInventory.MATERIAL_MAX_STACK,
				"origin_zh": origin,
				"desc_zh": lore,
				"usable": false,
				"use_label": "",
				"action_id": &"",
			}
			BackpackInventory.expand_entry_into_slots(entry, slots, SLOT_CAPACITY)

	return slots


func refresh_slots() -> void:
	_active_slots = _build_slots_for_active_tab()
	if _capacity_lbl != null:
		_capacity_lbl.text = "%d / %d" % [_active_slots.size(), SLOT_CAPACITY]

	if _selected_idx >= _active_slots.size():
		_selected_idx = -1
	if _hovered_idx >= _active_slots.size():
		_hovered_idx = -1

	for i: int in range(_slot_btns.size()):
		var btn: Button = _slot_btns[i]
		var ic: TextureRect = _slot_icons[i] if i < _slot_icons.size() else null
		var cl: Label = _slot_counts[i] if i < _slot_counts.size() else null
		if i < _active_slots.size():
			var s: Dictionary = _active_slots[i]
			var tex: Texture2D = _load_icon_cached(str(s.get("icon_res", "")))
			if ic != null:
				ic.texture = tex
				ic.visible = (tex != null)
			var show_cnt: bool = bool(s.get("show_count", false))
			if cl != null:
				cl.visible = show_cnt
				if show_cnt:
					cl.text = str(int(s.get("stack_count", 1)))
			btn.set_pressed_no_signal(i == _selected_idx)
		else:
			if ic != null:
				ic.texture = null
				ic.visible = false
			if cl != null:
				cl.visible = false
			btn.set_pressed_no_signal(false)

	_update_popover()


func _on_slot_hover(idx: int, entered: bool) -> void:
	if _combat_hidden:
		return
	if entered:
		if idx >= 0 and idx < _active_slots.size():
			_hovered_idx = idx
		else:
			_hovered_idx = -1
	elif _hovered_idx == idx:
		_hovered_idx = -1
	_update_popover()


func _on_slot_pressed(idx: int) -> void:
	if _combat_hidden:
		return
	if idx < 0 or idx >= _active_slots.size():
		_selected_idx = -1
		_hovered_idx = -1
		_sync_slot_selection_visuals()
		_update_popover()
		return
	if _selected_idx == idx:
		_selected_idx = -1
	else:
		_selected_idx = idx
		_play_ui_sfx("ui_click", 0.05, -8.0)
	_sync_slot_selection_visuals()
	_update_popover()


func _sync_slot_selection_visuals() -> void:
	for i: int in range(_slot_btns.size()):
		_slot_btns[i].set_pressed_no_signal(i == _selected_idx)


func preview_slot_hover(idx: int) -> void:
	_selected_idx = -1
	_hovered_idx = idx if (idx >= 0 and idx < _active_slots.size()) else -1
	_sync_slot_selection_visuals()
	_update_popover()


func preview_slot_select(idx: int) -> void:
	_selected_idx = idx if (idx >= 0 and idx < _active_slots.size()) else -1
	_hovered_idx = _selected_idx
	_sync_slot_selection_visuals()
	_update_popover()


func _update_popover() -> void:
	if _popover_card == null:
		return
	if not satchel_bar_enabled or _combat_hidden:
		_popover_card.visible = false
		return

	var active_idx: int = _selected_idx if _selected_idx >= 0 else _hovered_idx
	if active_idx < 0 or active_idx >= _active_slots.size():
		_popover_card.visible = false
		_popover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if not _is_open and active_idx >= HOTBAR_SLOTS:
		_popover_card.visible = false
		_popover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	var is_pinned: bool = (active_idx == _selected_idx)
	var s: Dictionary = _active_slots[active_idx]
	var tex: Texture2D = _load_icon_cached(str(s.get("icon_res", "")))
	if _preview_icon != null:
		_preview_icon.texture = tex

	var iname: String = str(s.get("name_zh", ""))
	var cat: StringName = s.get("category", &"tools") as StringName
	var cat_zh: String = str(CATEGORY_LABEL_ZH.get(cat, "藏物"))
	var stackable: bool = bool(s.get("stackable", false))
	var st_cnt: int = int(s.get("stack_count", 1))
	var max_st: int = int(s.get("max_stack", 1))
	var origin: String = str(s.get("origin_zh", "无日港"))
	var desc: String = str(s.get("desc_zh", ""))
	var usable: bool = bool(s.get("usable", false)) and st_cnt > 0

	if _note_title != null:
		_note_title.text = iname
	if _note_meta != null:
		_note_meta.text = (
			"%s · 可叠加 (%d/%d)" % [cat_zh, st_cnt, max_st]
			if stackable
			else "%s · 不可叠加" % cat_zh
		)
	if _note_origin != null:
		_note_origin.text = "来源：%s" % origin
	if _note_body != null:
		_note_body.text = desc

	var show_action_btn: bool = is_pinned and usable
	if _use_item_btn != null:
		_use_item_btn.visible = show_action_btn
		if show_action_btn:
			_use_item_btn.text = "★ %s" % str(s.get("use_label", "使用道具"))
	if _action_hint_lbl != null:
		_action_hint_lbl.visible = (not is_pinned) and usable

	_popover_card.mouse_filter = Control.MOUSE_FILTER_STOP if show_action_btn else Control.MOUSE_FILTER_IGNORE
	_position_popover_above(_slot_btns[active_idx])


func _position_popover_above(slot_btn: Button) -> void:
	_popover_card.visible = true
	_popover_card.size = Vector2(278.0, 0.0)
	_popover_card.reset_size()
	var card_sz: Vector2 = _popover_card.get_combined_minimum_size()
	card_sz.x = maxf(card_sz.x, 278.0)
	_popover_card.size = card_sz

	var vp_sz: Vector2 = size if (size.x > 4.0 and size.y > 4.0) else Vector2(1280.0, 720.0)
	var s_rect: Rect2 = slot_btn.get_global_rect()
	var bar_rect: Rect2 = _satchel_drawer.get_global_rect() if _satchel_drawer != null else s_rect
	var margin: float = 14.0

	# Anchor cleanly ABOVE the slot and clear of the top KeystoneGem emblem
	var top_clearance_y: float = minf(s_rect.position.y, bar_rect.position.y - 14.0)
	var px: float = s_rect.position.x + s_rect.size.x * 0.5 - card_sz.x * 0.5
	px = clampf(px, margin, vp_sz.x - card_sz.x - margin)
	var py: float = top_clearance_y - card_sz.y - 8.0
	py = clampf(py, margin, vp_sz.y - card_sz.y - margin)
	_popover_card.position = Vector2(roundf(px), roundf(py))


func use_selected_item() -> Dictionary:
	if _selected_idx < 0 or _selected_idx >= _active_slots.size():
		return {"ok": false, "reason": "no_selection"}
	var s: Dictionary = _active_slots[_selected_idx]
	if s.get("category", &"") == &"materials":
		return {"ok": false, "reason": "material_not_directly_usable"}
	var iid: StringName = s.get("item_id", &"") as StringName
	var res: Dictionary = BackpackInventory.use_item(iid, _persist_inventory)
	if not bool(res.get("ok", false)):
		return res
	var act: StringName = res.get("action", &"") as StringName
	var rem: int = int(res.get("remaining", 0))
	_play_ui_sfx("ui_click", 0.02, -3.0)
	refresh_slots()
	item_used.emit(iid, act, rem)
	if act == &"open_portable_sigil":
		close_satchel()
		portable_sigil_requested.emit(iid)
	elif act == &"recall_to_port_noctis":
		close_satchel()
		recall_port_requested.emit(iid)
	return res


func _on_use_item_pressed() -> void:
	use_selected_item()


func _unhandled_input(event: InputEvent) -> void:
	if not satchel_bar_enabled or _combat_hidden:
		return
	if event.is_action_pressed("toggle_satchel"):
		get_viewport().set_input_as_handled()
		toggle_satchel()
		return
	for slot_i: int in range(HOTBAR_SLOTS):
		var act_name: StringName = StringName("satchel_slot_%d" % (slot_i + 1))
		if InputMap.has_action(act_name) and event.is_action_pressed(act_name):
			if slot_i < _active_slots.size():
				get_viewport().set_input_as_handled()
				_on_slot_pressed(slot_i)
				return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _selected_idx >= 0:
			var in_bar: bool = _satchel_drawer != null and _satchel_drawer.get_global_rect().has_point(mb.position)
			var in_pop: bool = _popover_card != null and _popover_card.visible and _popover_card.get_global_rect().has_point(mb.position)
			if not in_bar and not in_pop:
				_selected_idx = -1
				_hovered_idx = -1
				_sync_slot_selection_visuals()
				_update_popover()
	if (_is_open or _selected_idx >= 0) and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		if _selected_idx >= 0:
			_selected_idx = -1
			_hovered_idx = -1
			_sync_slot_selection_visuals()
			_update_popover()
		else:
			close_satchel()
