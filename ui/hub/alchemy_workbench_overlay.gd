class_name AlchemyWorkbenchOverlay
extends Control
## Diegetic "Alchemist's Glass Distillation Desk" (Overhaul V2.1 Spec 08 §3.2).
## 100% Scene-First: 10 static adventure tool slots, 8 static tactical potion slots,
## 12 static glass material jars, 3 brass crucible ingredient slots, silk bookmark tabs,
## hover/focus instant paper-note tooltips, and 0.35s interruptible brass ignition lever.

signal close_pressed()
signal item_crafted(item_id: StringName, is_potion: bool)

const TOOL_IDS: Array[StringName] = [
	&"item_rust_oil_can",
	&"item_eternal_wick",
	&"item_tide_whistle",
	&"item_light_pliers",
	&"item_seal_solder",
	&"item_bell_fork",
	&"item_expedition_flare",
	&"item_refract_lens",
	&"item_chrono_spring",
	&"item_council_stamp",
]

const POTION_IDS: Array[StringName] = [
	&"pot_01_resin_balm",
	&"pot_02_fog_flare",
	&"pot_03_star_bomb",
	&"pot_04_calm_dew",
	&"pot_05_greed_incense",
	&"pot_06_ring_elixir",
	&"pot_07_hourglass_tonic",
	&"pot_08_imitation_seal",
]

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

const REGION_ORIGIN_HINTS: Dictionary = {
	&"wisteria_shallows": "紫霜浅滩·潮兽/打捞漩涡",
	&"wreckmist_bay": "沉舟雾湾·船骸潮兽/打捞",
	&"sol_crater": "星核坠坑·裂谷潮兽/打捞",
}
const ICON_STAR_CORE: Texture2D = preload("res://ui/theme/textures/hud_star_core_22x22.png")
const MATERIAL_ICONS: Dictionary = {
	&"m_r1_01_phosphor": preload("res://assets/icons/icon_p04_ember_sachet_64x64.png"),
	&"m_r1_02_wisteria_resin": preload("res://assets/icons/icon_p08_flammable_resin_64x64.png"),
	&"m_r1_03_bronze_shard": preload("res://assets/icons/icon_p11_dawn_shard_64x64.png"),
	&"m_r1_04_bell_ash": preload("res://assets/icons/icon_m02_bell_crack_64x64.png"),
	&"m_r2_01_wreck_tar": preload("res://assets/icons/icon_p06_amber_oil_64x64.png"),
	&"m_r2_02_mithril_rivet": preload("res://assets/icons/icon_p16_expedition_crest_64x64.png"),
	&"m_r2_03_bell_sand": preload("res://assets/icons/icon_p15_harbor_bell_64x64.png"),
	&"m_r2_04_whale_oil_core": preload("res://assets/icons/icon_m04_cold_amber_64x64.png"),
	&"m_r3_01_chrono_sand": preload("res://assets/icons/icon_p13_fine_hairspring_64x64.png"),
	&"m_r3_02_obsidian_prism": preload("res://assets/icons/icon_p03_focus_lens_64x64.png"),
	&"m_r3_03_siphon_coil": preload("res://assets/icons/icon_m05_thunder_arc_64x64.png"),
	&"m_r3_04_dying_sun_ash": preload("res://assets/icons/icon_m03_crimson_resin_64x64.png"),
}
const TOOL_ICONS: Dictionary = {
	&"item_rust_oil_can": preload("res://assets/icons/icon_a03_eternal_oil_64x64.png"),
	&"item_eternal_wick": preload("res://assets/icons/icon_p05_gold_filament_64x64.png"),
	&"item_tide_whistle": preload("res://assets/icons/icon_a02_harbor_bell_heart_64x64.png"),
	&"item_light_pliers": preload("res://assets/icons/icon_p21_shield_breaker_64x64.png"),
	&"item_seal_solder": preload("res://assets/icons/icon_p09_alchemy_cauldron_64x64.png"),
	&"item_bell_fork": preload("res://assets/icons/icon_w15_echo_bell_64x64.png"),
	&"item_expedition_flare": preload("res://assets/icons/icon_a04_expedition_oath_64x64.png"),
	&"item_refract_lens": preload("res://assets/icons/icon_a01_refract_mirror_64x64.png"),
	&"item_chrono_spring": preload("res://assets/icons/icon_a05_twin_hairspring_64x64.png"),
	&"item_council_stamp": preload("res://assets/icons/icon_a08_midnight_pact_64x64.png"),
}
const POTION_ICONS: Dictionary = {
	&"pot_01_resin_balm": preload("res://assets/icons/icon_p02_wide_hood_64x64.png"),
	&"pot_02_fog_flare": preload("res://assets/icons/icon_p23_light_pulse_64x64.png"),
	&"pot_03_star_bomb": preload("res://assets/icons/icon_w08_star_oil_flask_64x64.png"),
	&"pot_04_calm_dew": preload("res://assets/icons/icon_m01_frost_dew_64x64.png"),
	&"pot_05_greed_incense": preload("res://assets/icons/icon_p20_greed_scale_64x64.png"),
	&"pot_06_ring_elixir": preload("res://assets/icons/icon_p22_full_charge_ring_64x64.png"),
	&"pot_07_hourglass_tonic": preload("res://assets/icons/icon_w13_timesand_saw_64x64.png"),
	&"pot_08_imitation_seal": preload("res://assets/icons/icon_a06_zero_star_seal_64x64.png"),
}


static func get_material_icon(mat_id: StringName) -> Texture2D:
	return MATERIAL_ICONS.get(mat_id, MATERIAL_ICONS[&"m_r1_01_phosphor"]) as Texture2D

var _active_page: int = 0 # 0 = 10 Tools, 1 = 8 Potions
var _selected_idx: int = 0
var _is_brewing: bool = false
var _brew_tween: Tween = null
var _pending_brew_id: StringName = &""
var _pending_brew_is_potion: bool = false

var _tool_slots: Array[Button] = []
var _potion_slots: Array[Button] = []
var _jar_slots: Array[Button] = []
var _crucible_slots: Array[PanelContainer] = []
var _crucible_icons: Array[TextureRect] = []
var _crucible_labels: Array[Label] = []

@onready var _ribbon_tools: Button = $DeskCenter/OakDeskPanel/DeskVBox/TopHeader/RibbonRow/RibbonToolsBtn
@onready var _ribbon_potions: Button = $DeskCenter/OakDeskPanel/DeskVBox/TopHeader/RibbonRow/RibbonPotionsBtn
@onready var _close_btn: Button = $DeskCenter/OakDeskPanel/DeskVBox/TopHeader/CloseBtn
@onready var _tools_grid: GridContainer = $DeskCenter/OakDeskPanel/DeskVBox/LedgerScrollPanel/LedgerVBox/ToolsGrid
@onready var _potions_grid: GridContainer = $DeskCenter/OakDeskPanel/DeskVBox/LedgerScrollPanel/LedgerVBox/PotionsGrid
@onready var _recipe_title: Label = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/RecipeTitle
@onready var _recipe_desc: Label = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/RecipeDesc
@onready var _crucible_icon: TextureRect = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/CrucibleRow/CrucibleIcon
@onready var _crucible_slots_box: HBoxContainer = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/CrucibleRow/IngredientsRow
@onready var _ignite_btn: Button = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/CrucibleRow/IgniteLeverBtn
@onready var _status_label: Label = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/CrucibleCol/StatusLabel
@onready var _jars_grid: GridContainer = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/JarsCol/JarsGrid
@onready var _paper_note_title: Label = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/JarsCol/PaperNotePanel/NoteVBox/NoteTitle
@onready var _paper_note_body: Label = $DeskCenter/OakDeskPanel/DeskVBox/BottomDeskRow/JarsCol/PaperNotePanel/NoteVBox/NoteBody


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind_static_slots()
	if _ribbon_tools != null:
		_ribbon_tools.pressed.connect(func() -> void: set_ledger_page(0))
	if _ribbon_potions != null:
		_ribbon_potions.pressed.connect(func() -> void: set_ledger_page(1))
	if _ignite_btn != null:
		_ignite_btn.pressed.connect(_on_ignite_lever_pressed)
	if _close_btn != null:
		_close_btn.pressed.connect(_on_close_pressed)
	refresh_view()


func _bind_static_slots() -> void:
	_tool_slots.clear()
	if _tools_grid != null:
		for i: int in range(TOOL_IDS.size()):
			var b: Button = _tools_grid.get_node_or_null("ToolSlot%d" % i) as Button
			if b != null:
				_tool_slots.append(b)
				var idx: int = i
				b.pressed.connect(func() -> void: select_recipe(0, idx))
				b.mouse_entered.connect(func() -> void: _preview_recipe_note(0, idx))
				b.focus_entered.connect(func() -> void: _preview_recipe_note(0, idx))
	_potion_slots.clear()
	if _potions_grid != null:
		for i: int in range(POTION_IDS.size()):
			var b2: Button = _potions_grid.get_node_or_null("PotionSlot%d" % i) as Button
			if b2 != null:
				_potion_slots.append(b2)
				var idx2: int = i
				b2.pressed.connect(func() -> void: select_recipe(1, idx2))
				b2.mouse_entered.connect(func() -> void: _preview_recipe_note(1, idx2))
				b2.focus_entered.connect(func() -> void: _preview_recipe_note(1, idx2))
	_jar_slots.clear()
	if _jars_grid != null:
		for i: int in range(MATERIAL_IDS.size()):
			var jb: Button = _jars_grid.get_node_or_null("MatJar%d" % i) as Button
			if jb != null:
				_jar_slots.append(jb)
				var jidx: int = i
				jb.mouse_entered.connect(func() -> void: _preview_material_jar_note(jidx))
				jb.focus_entered.connect(func() -> void: _preview_material_jar_note(jidx))
				jb.pressed.connect(func() -> void: _preview_material_jar_note(jidx))
	_crucible_slots.clear()
	_crucible_icons.clear()
	_crucible_labels.clear()
	if _crucible_slots_box != null:
		for i: int in range(3):
			var pc: PanelContainer = _crucible_slots_box.get_node_or_null("IngSlot%d" % i) as PanelContainer
			if pc != null:
				_crucible_slots.append(pc)
				var ic: TextureRect = pc.get_node_or_null("IngVBox/IngIcon") as TextureRect
				_crucible_icons.append(ic)
				var lbl: Label = pc.get_node_or_null("IngVBox/IngLabel") as Label
				if lbl == null:
					lbl = pc.get_node_or_null("IngLabel") as Label
				if lbl != null:
					_crucible_labels.append(lbl)


func open_overlay() -> void:
	visible = true
	_is_brewing = false
	# Auto-flip to urgent resealed mechanism tool (e.g. Rust Oil Can when G1-1 is resealed)
	var urgent_idx: int = _find_urgent_tool_index()
	if urgent_idx >= 0:
		_active_page = 0
		_selected_idx = urgent_idx
	else:
		_active_page = 0
		_selected_idx = 0
	refresh_view()
	FocusLoopHelper.wire_overlay_tree(self, 2, false)
	if not _tool_slots.is_empty() and _selected_idx < _tool_slots.size():
		_tool_slots[_selected_idx].grab_focus()


func set_ledger_page(page: int) -> void:
	_active_page = clampi(page, 0, 1)
	_selected_idx = 0
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -5.0)
	refresh_view()


func select_recipe(page: int, idx: int) -> void:
	_active_page = clampi(page, 0, 1)
	var max_n: int = TOOL_IDS.size() if _active_page == 0 else POTION_IDS.size()
	_selected_idx = clampi(idx, 0, maxi(0, max_n - 1))
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	refresh_view()


func get_static_slot_counts() -> Dictionary:
	return {
		"tools": _tool_slots.size(),
		"potions": _potion_slots.size(),
		"material_jars": _jar_slots.size(),
		"crucible_slots": _crucible_slots.size(),
	}


func _find_urgent_tool_index() -> int:
	for i: int in range(TOOL_IDS.size()):
		var iid: StringName = TOOL_IDS[i]
		if GameState.has_adventure_item(iid):
			continue
		if iid == &"item_rust_oil_can":
			var st: StringName = GameState.get_mechanism_state(&"g1_1_north_lamp_gate")
			if st == WorldMechanismData.STATE_RESEALED or st == WorldMechanismData.STATE_OPEN:
				return i
	return -1


func refresh_view() -> void:
	if _tools_grid != null:
		_tools_grid.visible = (_active_page == 0)
	if _potions_grid != null:
		_potions_grid.visible = (_active_page == 1)
	if _ribbon_tools != null:
		_ribbon_tools.modulate = Color(1.0, 0.94, 0.72, 1.0) if _active_page == 0 else Color(0.68, 0.65, 0.62, 1.0)
	if _ribbon_potions != null:
		_ribbon_potions.modulate = Color(0.75, 0.98, 1.0, 1.0) if _active_page == 1 else Color(0.68, 0.65, 0.62, 1.0)

	var urgent_idx: int = _find_urgent_tool_index()
	for i: int in range(_tool_slots.size()):
		var tid: StringName = TOOL_IDS[i]
		var rec: Dictionary = ExpeditionDirector.ADVENTURE_ITEM_RECIPES.get(tid, {}) as Dictionary
		var owned: bool = GameState.has_adventure_item(tid)
		var can_make: bool = (not owned) and _can_afford_dict(rec)
		var prefix: String = "✓ " if owned else ("★ " if i == urgent_idx else "")
		var tname: String = str(rec.get("name", String(tid)))
		_tool_slots[i].icon = TOOL_ICONS.get(tid) as Texture2D
		_tool_slots[i].expand_icon = true
		_tool_slots[i].texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tool_slots[i].text = "%s%s" % [prefix, tname]
		if _active_page == 0 and i == _selected_idx:
			_tool_slots[i].modulate = Color(1.0, 0.96, 0.78, 1.0)
		elif owned:
			_tool_slots[i].modulate = Color(0.68, 0.92, 0.78, 1.0)
		elif can_make or i == urgent_idx:
			_tool_slots[i].modulate = Color(1.0, 0.92, 0.62, 1.0)
		else:
			_tool_slots[i].modulate = Color(0.56, 0.58, 0.64, 0.82)

	var pot_inv: Dictionary = GameState.meta.get("potion_inventory", {}) as Dictionary
	for i: int in range(_potion_slots.size()):
		var pid: StringName = POTION_IDS[i]
		var rec_p: Dictionary = ExpeditionDirector.TACTICAL_POTIONS.get(pid, {}) as Dictionary
		var cnt: int = int(pot_inv.get(String(pid), 0))
		var can_p: bool = _can_afford_dict(rec_p)
		var pname: String = str(rec_p.get("name", String(pid)))
		_potion_slots[i].icon = POTION_ICONS.get(pid) as Texture2D
		_potion_slots[i].expand_icon = true
		_potion_slots[i].texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_potion_slots[i].text = "%s ×%d" % [pname, cnt]
		if _active_page == 1 and i == _selected_idx:
			_potion_slots[i].modulate = Color(0.84, 0.98, 1.0, 1.0)
		elif can_p:
			_potion_slots[i].modulate = Color(0.96, 0.94, 0.84, 1.0)
		else:
			_potion_slots[i].modulate = Color(0.56, 0.58, 0.64, 0.82)

	# 12 static Material Glass Jars (real pixel icons; bright when owned, clean muted grey when 0)
	for i: int in range(_jar_slots.size()):
		var mid: StringName = MATERIAL_IDS[i]
		var have: int = GameState.get_material_count(mid)
		var short_name: String = ExpeditionDirector.get_material_display_name(mid).left(3)
		_jar_slots[i].icon = get_material_icon(mid)
		_jar_slots[i].expand_icon = true
		_jar_slots[i].texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_jar_slots[i].text = "%s ×%d" % [short_name, have]
		_jar_slots[i].modulate = Color(1.0, 0.98, 0.90, 1.0) if have > 0 else Color(0.52, 0.54, 0.60, 0.72)

	_refresh_crucible_panel()


func _refresh_crucible_panel() -> void:
	var is_pot: bool = (_active_page == 1)
	var id_list: Array[StringName] = POTION_IDS if is_pot else TOOL_IDS
	if _selected_idx < 0 or _selected_idx >= id_list.size():
		return
	var rid: StringName = id_list[_selected_idx]
	var rec: Dictionary = (
		ExpeditionDirector.TACTICAL_POTIONS.get(rid, {})
		if is_pot
		else ExpeditionDirector.ADVENTURE_ITEM_RECIPES.get(rid, {})
	) as Dictionary
	var owned: bool = (not is_pot) and GameState.has_adventure_item(rid)
	var can_craft: bool = (not owned) and _can_afford_dict(rec)

	if _recipe_title != null:
		_recipe_title.text = str(rec.get("name", String(rid))) + ("（已持于行囊）" if owned else "")
	if _recipe_desc != null:
		_recipe_desc.text = str(rec.get("desc", ""))

	# Fill 3 static crucible ingredient slots: owned glows bright, missing shows chalk-outline + red origin!
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	var req_entries: Array[Dictionary] = []
	for mk_v: Variant in mats.keys():
		var mid: StringName = StringName(str(mk_v))
		req_entries.append({"kind": "mat", "id": mid, "need": int(mats[mk_v])})
	var core_cost: int = int(rec.get("star_cores", 0))
	if core_cost > 0:
		req_entries.append({"kind": "core", "id": &"star_cores", "need": core_cost})

	for s_idx: int in range(_crucible_slots.size()):
		var pc: PanelContainer = _crucible_slots[s_idx]
		var ic: TextureRect = _crucible_icons[s_idx] if s_idx < _crucible_icons.size() else null
		var lbl: Label = _crucible_labels[s_idx] if s_idx < _crucible_labels.size() else null
		if s_idx >= req_entries.size():
			pc.visible = false
			continue
		pc.visible = true
		var ent: Dictionary = req_entries[s_idx]
		if str(ent["kind"]) == "core":
			var have_c: int = GameState.get_star_cores()
			var need_c: int = int(ent["need"])
			var ok_c: bool = have_c >= need_c
			if ic != null:
				ic.texture = ICON_STAR_CORE
			if lbl != null:
				lbl.text = "%d / %d" % [have_c, need_c]
			pc.modulate = Color(1.0, 0.96, 0.76, 1.0) if ok_c else Color(0.54, 0.56, 0.62, 0.76)
		else:
			var mid: StringName = ent["id"] as StringName
			var need_m: int = int(ent["need"])
			var have_m: int = GameState.get_material_count(mid)
			var ok_m: bool = have_m >= need_m
			var mname: String = ExpeditionDirector.get_material_display_name(mid)
			if ic != null:
				ic.texture = get_material_icon(mid)
			if lbl != null:
				lbl.text = "%s %d/%d" % [mname.left(4), have_m, need_m]
			# Clean bright vs natural muted grey (zero ugly red warning stickers)
			pc.modulate = Color(0.96, 1.0, 0.96, 1.0) if ok_m else Color(0.54, 0.56, 0.62, 0.76)

	if _ignite_btn != null:
		if owned:
			_ignite_btn.text = "已炼成"
			_ignite_btn.disabled = true
		elif can_craft:
			_ignite_btn.text = "点燃酒精灯"
			_ignite_btn.disabled = false
		else:
			_ignite_btn.text = "料尚不足"
			_ignite_btn.disabled = true

	_preview_recipe_note(_active_page, _selected_idx)


func _preview_recipe_note(page: int, idx: int) -> void:
	var id_list: Array[StringName] = POTION_IDS if page == 1 else TOOL_IDS
	if idx < 0 or idx >= id_list.size():
		return
	var rid: StringName = id_list[idx]
	var rec: Dictionary = (
		ExpeditionDirector.TACTICAL_POTIONS.get(rid, {})
		if page == 1
		else ExpeditionDirector.ADVENTURE_ITEM_RECIPES.get(rid, {})
	) as Dictionary
	if _paper_note_title != null:
		_paper_note_title.text = "手札批注 · %s" % str(rec.get("name", String(rid)))
	if _paper_note_body != null:
		var crafter: String = str(rec.get("crafter", "琉璃"))
		_paper_note_body.text = "%s\n（协制：%s）" % [str(rec.get("desc", "")), crafter]


func _preview_material_jar_note(jar_idx: int) -> void:
	if jar_idx < 0 or jar_idx >= MATERIAL_IDS.size():
		return
	var mid: StringName = MATERIAL_IDS[jar_idx]
	var mcfg: Dictionary = ExpeditionDirector.ACT1_MATERIALS.get(mid, {}) as Dictionary
	var mname: String = ExpeditionDirector.get_material_display_name(mid)
	var origin: String = str(REGION_ORIGIN_HINTS.get(mcfg.get("region", &"wisteria_shallows"), "东海夜域"))
	var lore: String = ExpeditionDirector.get_material_lore(mid)
	if _paper_note_title != null:
		_paper_note_title.text = "料罐便签 · %s（×%d）" % [mname, GameState.get_material_count(mid)]
	if _paper_note_body != null:
		_paper_note_body.text = "产地：%s\n%s" % [origin, lore]


func _can_afford_dict(rec: Dictionary) -> bool:
	var cc: int = int(rec.get("star_cores", 0))
	if cc > 0 and GameState.get_star_cores() < cc:
		return false
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	for mk_v: Variant in mats.keys():
		if GameState.get_material_count(StringName(str(mk_v))) < int(mats[mk_v]):
			return false
	return true


func _on_ignite_lever_pressed() -> void:
	# Support instant repeat-click skip of the 0.35s distillation animation (Spec 08 §2.3!)
	if _is_brewing:
		_finish_pending_brew_immediately()
		return
	var is_pot: bool = (_active_page == 1)
	var id_list: Array[StringName] = POTION_IDS if is_pot else TOOL_IDS
	if _selected_idx < 0 or _selected_idx >= id_list.size():
		return
	_pending_brew_id = id_list[_selected_idx]
	_pending_brew_is_potion = is_pot
	_is_brewing = true
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -3.0)
	if _status_label != null:
		_status_label.text = "酒精灯点燃 · 正在蒸馏成色……"
	if _brew_tween != null and _brew_tween.is_valid():
		_brew_tween.kill()
	_brew_tween = create_tween()
	_brew_tween.set_ignore_time_scale(true)
	if _crucible_icon != null:
		_brew_tween.tween_property(_crucible_icon, "modulate", Color(1.35, 1.15, 0.72, 1.0), 0.18)
		_brew_tween.tween_property(_crucible_icon, "modulate", Color.WHITE, 0.17)
	else:
		_brew_tween.tween_interval(0.35)
	_brew_tween.tween_callback(_finish_pending_brew_immediately)


func _finish_pending_brew_immediately() -> void:
	if not _is_brewing:
		return
	_is_brewing = false
	if _brew_tween != null and _brew_tween.is_valid():
		_brew_tween.kill()
	if _crucible_icon != null:
		_crucible_icon.modulate = Color.WHITE
	var res: Dictionary = (
		ExpeditionDirector.craft_tactical_potion(_pending_brew_id)
		if _pending_brew_is_potion
		else ExpeditionDirector.craft_adventure_item(_pending_brew_id)
	)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.03, -2.0)
		if _status_label != null:
			_status_label.text = "★ 炼成《%s》！已收入随身行囊。" % str(res.get("name", String(_pending_brew_id)))
		item_crafted.emit(_pending_brew_id, _pending_brew_is_potion)
	else:
		if _status_label != null:
			_status_label.text = "材料不足，请先查看红字产地采集。"
	refresh_view()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()


func _on_close_pressed() -> void:
	if _is_brewing:
		_finish_pending_brew_immediately()
	visible = false
	close_pressed.emit()
