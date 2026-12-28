class_name TavernGateOverlay
extends Control
## Enchanted Star-Chart Scroll overlay for North Gate region & difficulty selection.
## Seamless gilded filigree scroll frame, live pixel-grid animated hero vista (plus SpriteFrames
## support), `< >` flip navigation for arbitrary RegionData catalogs, region-specific semantic
## frameless icons, title-side clear credential voucher, and strict zero-sibling-shift layout.

signal region_selected(region_id: StringName)
signal difficulty_selected(diff_id: StringName)
signal depart_pressed()
signal close_pressed()

const DIFF_ORDER: Array[StringName] = [&"glimmer", &"tide", &"eternal"]
const DIFF_NAMES: Dictionary = {
	&"glimmer": "微光",
	&"tide": "暗潮",
	&"eternal": "永夜",
}
const REGION_ANIM_MODES: Dictionary = {
	&"wisteria_shallows": 0,
	&"wreckmist_bay": 1,
	&"sol_crater": 2,
}
const BOSS_ICON_MAP: Dictionary = {
	&"haishi": preload("res://ui/theme/textures/gate_scroll/ui_gate_boss_haishi_36x36.png"),
	&"galleon": preload("res://ui/theme/textures/gate_scroll/ui_gate_boss_galleon_36x36.png"),
	&"warden": preload("res://ui/theme/textures/gate_scroll/ui_gate_boss_warden_36x36.png"),
}
const TRAIT_ICON_MAP: Dictionary = {
	&"lantern": preload("res://ui/theme/textures/gate_scroll/ui_gate_trait_lantern_36x36.png"),
	&"fog": preload("res://ui/theme/textures/gate_scroll/ui_gate_trait_fog_36x36.png"),
	&"chain": preload("res://ui/theme/textures/gate_scroll/ui_gate_trait_chain_36x36.png"),
}
const ICON_CLEAR_SEAL: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_icon_clear_36x36.png"
)
const ICON_LOCK: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_icon_lock_44x44.png"
)
const ICON_SKULL: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_icon_skull_22x22.png"
)
const ICON_CROWN: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_icon_crown_22x22.png"
)
const ICON_HOURGLASS: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_icon_hourglass_22x22.png"
)
const ICON_DIFF_MAP: Dictionary = {
	&"glimmer": preload("res://ui/theme/textures/gate_scroll/ui_diff_glimmer_64x64.png"),
	&"tide": preload("res://ui/theme/textures/gate_scroll/ui_diff_tide_64x64.png"),
	&"eternal": preload("res://ui/theme/textures/gate_scroll/ui_diff_eternal_64x64.png"),
}
const DOT_ACTIVE: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_dot_active_20x20.png"
)
const DOT_IDLE: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_dot_idle_20x20.png"
)
const DOT_LOCKED: Texture2D = preload(
	"res://ui/theme/textures/gate_scroll/ui_gate_dot_locked_20x20.png"
)
const WAX_SEAL_MAP: Dictionary = {
	&"locked": preload("res://ui/theme/textures/diegetic/ui_wax_seal_locked_24x24.png"),
	&"open": preload("res://ui/theme/textures/diegetic/ui_wax_seal_open_24x24.png"),
	&"resealed": preload("res://ui/theme/textures/diegetic/ui_wax_seal_resealed_24x24.png"),
	&"purified": preload("res://ui/theme/textures/diegetic/ui_wax_seal_purified_24x24.png"),
}
const ARCHIVED_BRANCH_REGION_IDS: Array[StringName] = [
	&"withered_saltmarsh", &"ruined_beacon_cliff",
	&"whalebone_oilpool", &"mute_bell_sunken_city",
	&"mirror_frost_gallery", &"council_siphon_ruins",
]
const REGION_CHART_INTEL: Dictionary = {
	&"wisteria_shallows": {
		"boss_name": "海蚀主母 · 海侍",
		"beasts": "紫霜蝠 · 寄居蟹 · 钟鸣怪",
		"mechs": [&"g1_1_north_lamp_gate", &"g1_2_tide_sluice", &"g1_3_abyss_wellhead"],
		"vaults": [&"v1_tidal_calibrator", &"v5_core_shaft"],
		"outpost": &"h6_wisteria_lighthouse",
		"drops": [&"m_r1_01_phosphor", &"m_r1_02_wisteria_resin", &"m_r1_03_bronze_shard", &"m_r1_04_bell_ash"],
	},
	&"wreckmist_bay": {
		"boss_name": "沉船贪舟 · 吞海巨舰",
		"beasts": "油污蠹 · 绞盘守卫 · 雾瞳哨",
		"mechs": [&"g2_1_pontoon_bridge", &"g2_2_bell_towers", &"g2_3_flagship_bulkhead"],
		"vaults": [&"v2_bell_well", &"v3_oil_atelier"],
		"outpost": &"h7_driftwood_flotilla",
		"drops": [&"m_r2_01_wreck_tar", &"m_r2_02_mithril_rivet", &"m_r2_03_bell_sand", &"m_r2_04_whale_oil_core"],
	},
	&"sol_crater": {
		"boss_name": "残日守望者 · 断楔镇魂",
		"beasts": "蚀甲残卫 · 折光星蛾 · 虹吸灵",
		"mechs": [&"g3_1_chain_bridge", &"g3_2_star_mirrors", &"g3_3_siphon_array"],
		"vaults": [&"v4_armillary_dome"],
		"outpost": &"h8_starwatch_spire",
		"drops": [&"m_r3_01_chrono_sand", &"m_r3_02_obsidian_prism", &"m_r3_03_siphon_coil", &"m_r3_04_dying_sun_ash"],
	},
}

@export var region_catalog: Array[Resource] = []

var _browse_index: int = 0
var _selected_diff_id: StringName = &"glimmer"
var _night_number: int = 1
var _wipe_tween: Tween = null
var _shader_time: float = 0.0
var _vista_anim_time: float = 0.0
var _vista_anim_frame: int = 0
var _prev_hub_bgm_key: String = ""
var _prev_hub_bgm_volume_db: float = -4.0
var _preview_bgm_active: bool = false
var _is_departing_handoff: bool = false

@onready var _filigree_vbox: VBoxContainer = (
	$ScrollCenter/ScrollStage/ParchmentPanel/FiligreeFrame/FiligreeVBox
)
@onready var _region_title: Label = (
	_filigree_vbox.get_node("HeaderRow/TitleCluster/RegionTitle") as Label
)
@onready var _clear_voucher: TextureRect = (
	_filigree_vbox.get_node("HeaderRow/TitleCluster/ClearVoucher") as TextureRect
)
@onready var _region_mod_badge: ModBadge = (
	_filigree_vbox.get_node("HeaderRow/TitleCluster/RegionModBadge") as ModBadge
)
@onready var _night_label: Label = (
	_filigree_vbox.get_node("HeaderRow/RightHeaderBox/NightLabel") as Label
)
@onready var _page_dots_box: HBoxContainer = (
	_filigree_vbox.get_node("HeaderRow/PageDotsBox") as HBoxContainer
)
@onready var _page_counter: Label = (
	_filigree_vbox.get_node("HeaderRow/PageDotsBox/PageCounterLabel") as Label
)
@onready var _vista_image: TextureRect = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/VistaImage") as TextureRect
)
@onready var _boss_tag: TextureRect = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/TopRightTags/BossTag") as TextureRect
)
@onready var _boss_icon: TextureRect = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/TopRightTags/BossTag/Icon") as TextureRect
)
@onready var _trait_tag: TextureRect = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/TopRightTags/TraitTag") as TextureRect
)
@onready var _trait_icon: TextureRect = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/TopRightTags/TraitTag/Icon") as TextureRect
)
@onready var _char_switch_pill: PanelContainer = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/CharSwitchPill") as PanelContainer
)
@onready var _char_label: Label = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/CharSwitchPill/HBox/CharLabel") as Label
)
@onready var _char_mod_badge: ModBadge = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/CharSwitchPill/HBox/CharModBadge") as ModBadge
)
@onready var _locked_overlay: CenterContainer = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/LockedOverlay") as CenterContainer
)
@onready var _lock_badge: PanelContainer = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/LockedOverlay/LockBadge") as PanelContainer
)

@onready var _glimmer_ring: TextureRect = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/GlimmerSlot/SelectRing
)
@onready var _glimmer_btn: TextureButton = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/GlimmerSlot/Btn
)
@onready var _tide_ring: TextureRect = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/TideSlot/SelectRing
)
@onready var _tide_btn: TextureButton = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/TideSlot/Btn
)
@onready var _eternal_ring: TextureRect = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/EternalSlot/SelectRing
)
@onready var _eternal_btn: TextureButton = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DiffMedallions/EternalSlot/Btn
)

@onready var _scale_tag: PanelContainer = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/ScaleTag
)
@onready var _scale_val: Label = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/ScaleTag/HBox/Value
)
@onready var _time_tag: PanelContainer = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/TimeTag
)
@onready var _time_val: Label = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/TimeTag/HBox/Value
)
@onready var _progress_tag: PanelContainer = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/ProgressTag
)
@onready var _progress_val: Label = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/MicroTagsRow/ProgressTag/HBox/Value
)
@onready var _depart_btn: Button = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DepartNightBtn
)
@onready var _depart_star: TextureRect = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DepartNightBtn/ContentHBox/StarIcon
)
@onready var _depart_label: Label = (
	$ScrollCenter/ScrollStage/ParchmentPanel/BottomDock/DepartNightBtn/ContentHBox/TextLabel
)
@onready var _prev_btn: TextureButton = $ScrollCenter/ScrollStage/PrevBtn
@onready var _next_btn: TextureButton = $ScrollCenter/ScrollStage/NextBtn
@onready var _left_roller: TextureRect = $ScrollCenter/ScrollStage/LeftRoller
@onready var _right_roller: TextureRect = $ScrollCenter/ScrollStage/RightRoller
@onready var _tooltip: PixelTooltip = $Tooltip
@onready var _boss_wanted_lbl: Label = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/ChartIntelBar/IntelHBox/WantedCol/BossWantedLabel") as Label
)
@onready var _tidebeasts_lbl: Label = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/ChartIntelBar/IntelHBox/WantedCol/TidebeastsLabel") as Label
)
@onready var _seal_row: HBoxContainer = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/ChartIntelBar/IntelHBox/MechanismCol/SealRow") as HBoxContainer
)
@onready var _vault_outpost_lbl: Label = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/ChartIntelBar/IntelHBox/MechanismCol/VaultOutpostLabel") as Label
)
@onready var _vials_row: HBoxContainer = (
	_filigree_vbox.get_node("VistaFrame/VistaStage/ChartIntelBar/IntelHBox/VialsRow") as HBoxContainer
)

var _dot_buttons: Array[TextureButton] = []


func _ready() -> void:
	_collect_static_dots()
	_wire_hover_signals()
	visibility_changed.connect(_on_visibility_changed)
	if get_tree().current_scene != self:
		visible = false
	else:
		refresh_view(
			GameState.get_selected_region_id(), GameState.get_selected_difficulty_id(),
			GameState.get_upcoming_night_number(), true
		)


func _process(delta: float) -> void:
	if not visible:
		return
	_shader_time += delta
	var vmat: ShaderMaterial = _vista_image.material as ShaderMaterial
	if vmat != null:
		vmat.set_shader_parameter("u_time", _shader_time)

	var reg: RegionData = get_browsed_region()
	if reg == null or reg.vista_frames == null:
		return
	var anim_name: StringName = &"default"
	if not reg.vista_frames.has_animation(anim_name):
		var names: PackedStringArray = reg.vista_frames.get_animation_names()
		if names.is_empty():
			return
		anim_name = StringName(names[0])
	var frame_count: int = reg.vista_frames.get_frame_count(anim_name)
	if frame_count <= 1:
		return
	var fps: float = maxf(1.0, reg.vista_frames.get_animation_speed(anim_name))
	_vista_anim_time += delta
	var frame_dur: float = 1.0 / fps
	if _vista_anim_time >= frame_dur:
		_vista_anim_time = fmod(_vista_anim_time, frame_dur)
		_vista_anim_frame = (_vista_anim_frame + 1) % frame_count
		var next_tex: Texture2D = reg.vista_frames.get_frame_texture(anim_name, _vista_anim_frame)
		if next_tex != null and _vista_image != null:
			_vista_image.texture = next_tex


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		get_viewport().set_input_as_handled()
		_step_region(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		get_viewport().set_input_as_handled()
		_step_region(1)


func get_region_count() -> int:
	return _get_regions().size()


func get_browsed_region() -> RegionData:
	var regs: Array[RegionData] = _get_regions()
	if regs.is_empty():
		return null
	return regs[clampi(_browse_index, 0, regs.size() - 1)]


func is_browsed_region_unlocked() -> bool:
	var reg: RegionData = get_browsed_region()
	return reg != null and GameState.is_region_unlocked(reg)


func get_depart_button_label() -> String:
	return _depart_label.text if _depart_label != null else ""


func open_for_state(region_id: StringName, diff_id: StringName, night_number: int = 1) -> void:
	_is_departing_handoff = false
	refresh_view(region_id, diff_id, night_number, true)
	if visible:
		_sync_region_preview_bgm(true)
		FocusLoopHelper.wire_overlay_tree(self, 3, false)


func refresh_difficulty(diff_id: StringName, night_number: int = 1) -> void:
	refresh_view(GameState.get_selected_region_id(), diff_id, night_number, false)


func refresh_view(
	region_id: StringName,
	diff_id: StringName,
	night_number: int = 1,
	sync_browse_to_selected: bool = false
) -> void:
	_selected_diff_id = diff_id if DIFF_ORDER.has(diff_id) else &"glimmer"
	_night_number = maxi(1, night_number)
	var regs: Array[RegionData] = _get_regions()
	if regs.is_empty():
		return
	if sync_browse_to_selected:
		var found: int = _find_region_index(region_id)
		_browse_index = found if found >= 0 else 0
	else:
		_browse_index = clampi(_browse_index, 0, regs.size() - 1)
	_apply_view_to_nodes(false, 1.0)


func step_region_by(delta: int) -> void:
	_step_region(delta)


func jump_to_region_index(idx: int) -> void:
	var regs: Array[RegionData] = _get_regions()
	if regs.is_empty():
		return
	var target: int = clampi(idx, 0, regs.size() - 1)
	if target == _browse_index:
		return
	var dir: float = 1.0 if target > _browse_index else -1.0
	_browse_index = target
	_commit_browsed_region(dir)


func _collect_static_dots() -> void:
	_dot_buttons.clear()
	for i: int in range(7):
		var dot: TextureButton = _page_dots_box.get_node_or_null("Dot%d" % i) as TextureButton
		if dot != null:
			_dot_buttons.append(dot)
			var idx: int = i
			dot.pressed.connect(func() -> void: jump_to_region_index(idx))
			dot.mouse_entered.connect(func() -> void: _on_dot_hovered(idx))
			dot.mouse_exited.connect(_hide_tooltip)


func _wire_hover_signals() -> void:
	_clear_voucher.mouse_entered.connect(_on_clear_voucher_hovered)
	_clear_voucher.mouse_exited.connect(_on_clear_voucher_unhovered)
	_boss_tag.mouse_entered.connect(_on_boss_tag_hovered)
	_boss_tag.mouse_exited.connect(_on_top_badge_unhovered)
	_trait_tag.mouse_entered.connect(_on_trait_tag_hovered)
	_trait_tag.mouse_exited.connect(_on_top_badge_unhovered)
	_lock_badge.mouse_entered.connect(_on_lock_badge_hovered)
	_lock_badge.mouse_exited.connect(_hide_tooltip)

	_glimmer_btn.mouse_entered.connect(func() -> void: _on_diff_hovered(&"glimmer", _glimmer_btn))
	_glimmer_btn.mouse_exited.connect(func() -> void: _on_diff_unhovered(_glimmer_btn, &"glimmer"))
	_tide_btn.mouse_entered.connect(func() -> void: _on_diff_hovered(&"tide", _tide_btn))
	_tide_btn.mouse_exited.connect(func() -> void: _on_diff_unhovered(_tide_btn, &"tide"))
	_eternal_btn.mouse_entered.connect(func() -> void: _on_diff_hovered(&"eternal", _eternal_btn))
	_eternal_btn.mouse_exited.connect(func() -> void: _on_diff_unhovered(_eternal_btn, &"eternal"))

	_scale_tag.mouse_entered.connect(_on_scale_tag_hovered)
	_scale_tag.mouse_exited.connect(_hide_tooltip)
	_time_tag.mouse_entered.connect(_on_time_tag_hovered)
	_time_tag.mouse_exited.connect(_hide_tooltip)
	_progress_tag.mouse_entered.connect(_on_progress_tag_hovered)
	_progress_tag.mouse_exited.connect(_hide_tooltip)

	_depart_btn.mouse_entered.connect(_on_depart_btn_hovered)
	_depart_btn.mouse_exited.connect(_hide_tooltip)

	_prev_btn.mouse_entered.connect(func() -> void: _prev_btn.modulate = Color(1.22, 1.16, 0.98, 1.0))
	_prev_btn.mouse_exited.connect(func() -> void: _prev_btn.modulate = Color(1.0, 1.0, 1.0, 1.0))
	_next_btn.mouse_entered.connect(func() -> void: _next_btn.modulate = Color(1.22, 1.16, 0.98, 1.0))
	_next_btn.mouse_exited.connect(func() -> void: _next_btn.modulate = Color(1.0, 1.0, 1.0, 1.0))
	if _char_switch_pill != null:
		_char_switch_pill.mouse_entered.connect(_on_char_pill_hovered)
		_char_switch_pill.mouse_exited.connect(_hide_tooltip)
	_wire_chart_intel_hovers()


func _wire_chart_intel_hovers() -> void:
	if _boss_wanted_lbl != null:
		_boss_wanted_lbl.mouse_entered.connect(_on_boss_tag_hovered)
		_boss_wanted_lbl.mouse_exited.connect(_hide_tooltip)
	if _seal_row != null:
		for i: int in range(_seal_row.get_child_count()):
			var sn: Control = _seal_row.get_child(i) as Control
			if sn != null:
				var idx: int = i
				sn.mouse_entered.connect(func() -> void: _on_mech_seal_hovered(idx, sn))
				sn.mouse_exited.connect(_hide_tooltip)
	if _vials_row != null:
		for i: int in range(_vials_row.get_child_count()):
			var vn: Control = _vials_row.get_child(i) as Control
			if vn != null:
				var idx: int = i
				vn.mouse_entered.connect(func() -> void: _on_drop_vial_hovered(idx, vn))
				vn.mouse_exited.connect(_hide_tooltip)


func _get_regions() -> Array[RegionData]:
	var out: Array[RegionData] = []
	var seen: Dictionary = {}
	for item: Resource in region_catalog:
		if item is RegionData:
			var rd: RegionData = item as RegionData
			if not ARCHIVED_BRANCH_REGION_IDS.has(rd.region_id):
				out.append(rd)
				seen[rd.region_id] = true
	for reg_item: RegionData in ContentRegistry.get_all_regions():
		if (
			reg_item != null
			and reg_item.region_id != &"abyss_finale"
			and not ARCHIVED_BRANCH_REGION_IDS.has(reg_item.region_id)
			and not seen.has(reg_item.region_id)
		):
			out.append(reg_item)
			seen[reg_item.region_id] = true
	return out


func _find_region_index(region_id: StringName) -> int:
	var regs: Array[RegionData] = _get_regions()
	for i: int in range(regs.size()):
		if regs[i].region_id == region_id:
			return i
	return -1


func _step_region(delta: int) -> void:
	var regs: Array[RegionData] = _get_regions()
	if regs.size() <= 1:
		return
	_browse_index = posmod(_browse_index + delta, regs.size())
	_commit_browsed_region(1.0 if delta >= 0 else -1.0)


func _commit_browsed_region(wipe_dir: float) -> void:
	_hide_tooltip()
	var reg: RegionData = get_browsed_region()
	if reg != null and GameState.is_region_unlocked(reg):
		region_selected.emit(reg.region_id)
	else:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -1.0)
	_apply_view_to_nodes(true, wipe_dir)
	if visible:
		_sync_region_preview_bgm(false)


func _apply_view_to_nodes(animate_wipe: bool, wipe_dir: float) -> void:
	var regs: Array[RegionData] = _get_regions()
	if regs.is_empty():
		return
	var reg: RegionData = regs[clampi(_browse_index, 0, regs.size() - 1)]
	var unlocked: bool = GameState.is_region_unlocked(reg)
	var cleared_diffs: Array[StringName] = GameState.get_region_cleared_difficulties(reg.region_id)
	var region_cleared: bool = not cleared_diffs.is_empty()
	var cur_diff_cleared: bool = cleared_diffs.has(_selected_diff_id)

	_region_title.text = "%s · %s" % [reg.roman_numeral, reg.display_name]
	_region_title.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.66, 0.70, 0.80, 0.90)
	if _region_mod_badge != null:
		_region_mod_badge.refresh_provenance(&"region", reg.region_id)
	_night_label.text = "第 %d 夜" % _night_number
	_refresh_character_pill()

	# Title-side clear credential voucher (radiant gold if selected difficulty cleared, antique bronze
	# if another tier cleared)
	_clear_voucher.visible = region_cleared
	if region_cleared:
		_clear_voucher.modulate = (
			Color(1.08, 1.04, 0.96, 1.0) if cur_diff_cleared else Color(0.74, 0.78, 0.88, 0.84)
		)

	# Page dots (1..7 static diamonds) or compact numeric counter (>7 infinite regions)
	var use_dots: bool = regs.size() <= _dot_buttons.size()
	_page_counter.visible = not use_dots
	if not use_dots:
		_page_counter.text = "%02d / %02d" % [_browse_index + 1, regs.size()]
	for i: int in range(_dot_buttons.size()):
		var dot: TextureButton = _dot_buttons[i]
		dot.visible = use_dots and i < regs.size()
		if dot.visible:
			var r_item: RegionData = regs[i]
			if i == _browse_index:
				dot.texture_normal = DOT_ACTIVE
			elif GameState.is_region_unlocked(r_item):
				dot.texture_normal = DOT_IDLE
			else:
				dot.texture_normal = DOT_LOCKED

	var multi: bool = regs.size() > 1
	_prev_btn.visible = multi
	_next_btn.visible = multi

	# Hero Vista (SpriteFrames loop takes priority; falls back to live pixel-grid shader animation)
	_vista_anim_time = 0.0
	_vista_anim_frame = 0
	var has_vista_frames: bool = false
	if reg.vista_frames != null and reg.vista_frames.get_animation_names().size() > 0:
		var anim_name: StringName = StringName(reg.vista_frames.get_animation_names()[0])
		if reg.vista_frames.get_frame_count(anim_name) > 0:
			_vista_image.texture = reg.vista_frames.get_frame_texture(anim_name, 0)
			has_vista_frames = reg.vista_frames.get_frame_count(anim_name) > 1
	elif reg.vista_texture != null:
		_vista_image.texture = reg.vista_texture

	var vmat: ShaderMaterial = _vista_image.material as ShaderMaterial
	if vmat != null:
		vmat.set_shader_parameter("locked_amount", 0.0 if unlocked else 0.72)
		vmat.set_shader_parameter(
			"vista_anim_mode", -1 if has_vista_frames else int(REGION_ANIM_MODES.get(reg.region_id, 0))
		)
		if animate_wipe:
			_play_scroll_wipe(vmat, wipe_dir)
		else:
			vmat.set_shader_parameter("wipe_progress", 1.0)

	# Region-specific semantic frameless icons (Boss + Trait)
	var boss_tex: Texture2D = BOSS_ICON_MAP.get(
		reg.boss_icon_id, BOSS_ICON_MAP[&"haishi"]
	) as Texture2D
	_boss_icon.texture = boss_tex
	var trait_tex: Texture2D = TRAIT_ICON_MAP.get(
		reg.trait_icon_id, TRAIT_ICON_MAP[&"lantern"]
	) as Texture2D
	_trait_icon.texture = trait_tex
	_locked_overlay.visible = not unlocked

	# 3 difficulty medallions (clean circular silhouette, zero-shift selection ring)
	_update_diff_slot(_glimmer_ring, _glimmer_btn, &"glimmer")
	_update_diff_slot(_tide_ring, _tide_btn, &"tide")
	_update_diff_slot(_eternal_ring, _eternal_btn, &"eternal")

	# Minimalist SSOT micro-tags (fixed-width chips guarantee 0px sibling displacement)
	var scale_mult: float = float(
		TimelineBalance.DIFFICULTY_SCALES.get(String(_selected_diff_id), 1.0)
	)
	_scale_val.text = "×%.2f" % scale_mult
	var run_mins: int = int(round(TimelineBalance.RUN_BASE_DURATION_SEC / 60.0))
	_time_val.text = "%02d:00" % run_mins
	_progress_val.text = "%d/%d" % [cleared_diffs.size(), DIFF_ORDER.size()]

	# Minimalist royal-blue forged-brass CTA button ("✦ 入潮" / locked "未解锁")
	_depart_btn.disabled = not unlocked
	_depart_star.visible = unlocked
	_depart_label.text = "入潮" if unlocked else "未解锁"
	_depart_label.modulate = Color(1.0, 1.0, 1.0, 1.0) if unlocked else Color(0.68, 0.72, 0.82, 0.90)
	_refresh_chart_intel(reg)


func _refresh_chart_intel(reg: RegionData) -> void:
	var intel: Dictionary = REGION_CHART_INTEL.get(reg.region_id, {}) as Dictionary
	if _boss_wanted_lbl != null:
		var fallback_b: String = reg.boss_name if not reg.boss_name.is_empty() else "海域主宰"
		var bname: String = str(intel.get("boss_name", fallback_b))
		_boss_wanted_lbl.text = "通缉首领：%s" % bname
	if _tidebeasts_lbl != null:
		_tidebeasts_lbl.text = "潮兽：%s" % str(intel.get("beasts", "未知潮群"))

	var mechs: Array = intel.get("mechs", []) as Array
	if _seal_row != null:
		for i: int in range(_seal_row.get_child_count()):
			var seal_tex: TextureRect = _seal_row.get_child(i) as TextureRect
			if seal_tex == null:
				continue
			if i < mechs.size():
				var mid: StringName = mechs[i] as StringName
				var st: StringName = GameState.get_mechanism_state(mid)
				seal_tex.visible = true
				seal_tex.texture = WAX_SEAL_MAP.get(st, WAX_SEAL_MAP[&"locked"]) as Texture2D
			else:
				seal_tex.visible = false

	if _vault_outpost_lbl != null:
		var vaults: Array = intel.get("vaults", []) as Array
		var cleared_v: int = 0
		for v_id: Variant in vaults:
			if GameState.is_vault_cleared(v_id as StringName):
				cleared_v += 1
		var oid: StringName = intel.get("outpost", &"") as StringName
		var olv: int = OutpostDirector.get_level(oid) if oid != &"" else 0
		_vault_outpost_lbl.text = "密室 %d/%d · 前哨 Lv.%d" % [cleared_v, vaults.size(), olv]

	var drops: Array = intel.get("drops", []) as Array
	if _vials_row != null:
		for i: int in range(_vials_row.get_child_count()):
			var slot: Control = _vials_row.get_child(i) as Control
			if slot == null:
				continue
			if i < drops.size():
				var mat_id: StringName = drops[i] as StringName
				var owned_cnt: int = GameState.get_material_count(mat_id)
				slot.visible = true
				var vial_tex: TextureRect = slot.get_node_or_null("VialTex") as TextureRect
				if vial_tex != null:
					vial_tex.texture = AlchemyWorkbenchOverlay.get_material_icon(mat_id)
					vial_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					vial_tex.modulate = Color(1.0, 1.0, 1.0, 1.0) if owned_cnt > 0 else Color(0.52, 0.55, 0.62, 0.72)
				var red_tag: TextureRect = slot.get_node_or_null("RedTag") as TextureRect
				if red_tag != null:
					red_tag.visible = false
			else:
				slot.visible = false


func _on_mech_seal_hovered(idx: int, ctrl: Control) -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var intel: Dictionary = REGION_CHART_INTEL.get(reg.region_id, {}) as Dictionary
	var mechs: Array = intel.get("mechs", []) as Array
	if idx < 0 or idx >= mechs.size():
		return
	var mid: StringName = mechs[idx] as StringName
	var mdef: Dictionary = ExpeditionDirector.MECHANISM_SPECS.get(mid, {}) as Dictionary
	var st: StringName = GameState.get_mechanism_state(mid)
	var st_zh: String = str(
		{
			&"locked": "未破封",
			&"open": "已开启",
			&"resealed": "次夜复封（需工具/强砸）",
			&"purified": "已永久净化",
		}.get(st, String(st))
	)
	var st_col: Color = (
		{
			&"locked": Color(0.76, 0.80, 0.90, 0.92),
			&"open": Color(1.0, 0.88, 0.48, 1.0),
			&"resealed": Color(1.0, 0.56, 0.62, 1.0),
			&"purified": Color(0.549, 0.878, 0.922, 1.0),
		}.get(st, Color(0.76, 0.80, 0.90, 0.92)) as Color
	)
	var body_text: String = str(mdef.get("desc", ""))
	if body_text.is_empty():
		if st == &"purified":
			body_text = str(mdef.get("purify_msg", "该机关已被永久净化稳固。"))
		elif st == &"resealed":
			body_text = str(mdef.get("reopen_missing_msg", "次夜复封，需携带对应探险工具净化。"))
		elif st == &"open":
			body_text = str(mdef.get("open_msg", "已破封开启。"))
		else:
			body_text = "尚待入潮探索并初启此海域机关。"
	_tooltip.show_for_anchor(
		ctrl,
		{
			"icon": WAX_SEAL_MAP.get(st, WAX_SEAL_MAP[&"locked"]) as Texture2D,
			"title": str(mdef.get("name", String(mid))),
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": "机关状态：%s" % st_zh,
			"subtitle_color": st_col,
			"body": body_text,
		},
		false
	)


func _on_drop_vial_hovered(idx: int, ctrl: Control) -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var intel: Dictionary = REGION_CHART_INTEL.get(reg.region_id, {}) as Dictionary
	var drops: Array = intel.get("drops", []) as Array
	if idx < 0 or idx >= drops.size():
		return
	var mat_id: StringName = drops[idx] as StringName
	var owned: int = GameState.get_material_count(mat_id)
	var missing_mats: Array[StringName] = ExpeditionDirector.get_missing_alchemy_material_ids()
	var is_missing: bool = missing_mats.has(mat_id)
	var lore: String = ExpeditionDirector.get_material_lore(mat_id)
	var vial_rect: TextureRect = ctrl.get_node_or_null("VialTex") as TextureRect
	_tooltip.show_for_anchor(
		ctrl,
		{
			"icon": vial_rect.texture if vial_rect != null else null,
			"title": ExpeditionDirector.get_material_display_name(mat_id),
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": "海域特产 · 持有 %d" % owned,
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": lore if not lore.is_empty() else "本海域特产材料。",
			"stats": "琉璃蒸馏桌当前炼制需要此料" if is_missing else "",
			"stats_color": Color(0.76, 0.86, 0.98, 1.0),
		},
		false
	)


func _update_diff_slot(ring: TextureRect, btn: TextureButton, diff_id: StringName) -> void:
	var is_sel: bool = _selected_diff_id == diff_id
	ring.visible = is_sel
	btn.modulate = Color(1.08, 1.04, 0.98, 1.0) if is_sel else Color(0.78, 0.80, 0.88, 0.92)


func _play_scroll_wipe(vmat: ShaderMaterial, wipe_dir: float) -> void:
	if _wipe_tween != null and _wipe_tween.is_valid():
		_wipe_tween.kill()
	vmat.set_shader_parameter("wipe_dir", wipe_dir)
	vmat.set_shader_parameter("wipe_progress", 0.08)
	_wipe_tween = create_tween().set_ignore_time_scale(true)
	_wipe_tween.set_parallel(true)
	_wipe_tween.tween_method(
		func(v: float) -> void: vmat.set_shader_parameter("wipe_progress", v),
		0.08,
		1.0,
		0.18
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var roller: TextureRect = _right_roller if wipe_dir >= 0.0 else _left_roller
	if roller != null:
		roller.modulate = Color(1.16, 1.12, 0.98, 1.0)
		_wipe_tween.tween_property(roller, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.18)


func _hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.hide_tooltip()


func _on_top_badge_unhovered() -> void:
	_boss_tag.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_trait_tag.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_hide_tooltip()


func _on_clear_voucher_unhovered() -> void:
	var reg: RegionData = get_browsed_region()
	var cur_cleared: bool = reg != null and GameState.is_region_difficulty_cleared(
		reg.region_id, _selected_diff_id
	)
	_clear_voucher.modulate = Color(1.08, 1.04, 0.96, 1.0) if cur_cleared else Color(
		0.74, 0.78, 0.88, 0.84
	)
	_hide_tooltip()


func _on_visibility_changed() -> void:
	if visible:
		_is_departing_handoff = false
		_sync_region_preview_bgm(true)
	else:
		_hide_tooltip()
		_restore_hub_bgm_if_needed()


func _sync_region_preview_bgm(is_opening: bool) -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or reg.preview_bgm == null:
		return
	if not _preview_bgm_active:
		var cur_key: String = AudioManager.get_current_bgm_key()
		if not cur_key.is_empty():
			_prev_hub_bgm_key = cur_key
			_prev_hub_bgm_volume_db = AudioManager.get_current_bgm_volume_db()
		_preview_bgm_active = true
	if reg.preview_bgm is AudioStreamMP3:
		(reg.preview_bgm as AudioStreamMP3).loop = true
	AudioManager.play_bgm(reg.preview_bgm, -5.5, 0.55 if is_opening else 0.42)


func _restore_hub_bgm_if_needed() -> void:
	if not _preview_bgm_active:
		return
	_preview_bgm_active = false
	if _is_departing_handoff or AudioManager.is_bgm_fading_out():
		return
	if not _prev_hub_bgm_key.is_empty():
		AudioManager.play_bgm_named(_prev_hub_bgm_key, _prev_hub_bgm_volume_db, 0.55)


func _on_boss_tag_hovered() -> void:
	_boss_tag.modulate = Color(1.18, 1.14, 1.04, 1.0)
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var cleared: bool = GameState.is_region_cleared(reg.region_id)
	var boss_tex: Texture2D = BOSS_ICON_MAP.get(
		reg.boss_icon_id, BOSS_ICON_MAP[&"haishi"]
	) as Texture2D
	_tooltip.show_for_anchor(
		_boss_tag,
		{
			"icon": boss_tex,
			"title": reg.boss_name,
			"title_color": Color(1.0, 0.52, 0.58, 1.0),
			"subtitle": "镇域首领 · %s" % ("已击溃" if cleared else "未击溃"),
			"subtitle_color": Color(1.0, 0.88, 0.48, 1.0) if cleared else Color(0.76, 0.80, 0.90, 0.92),
			"body": reg.boss_hint,
			"stats": "归零前击溃可凯旋返港，或留战跨过 00:00",
			"stats_color": Color(0.549, 0.878, 0.922, 1.0),
		},
		true
	)


func _on_trait_tag_hovered() -> void:
	_trait_tag.modulate = Color(1.18, 1.14, 1.04, 1.0)
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var icon_tex: Texture2D = TRAIT_ICON_MAP.get(
		reg.trait_icon_id, TRAIT_ICON_MAP[&"lantern"]
	) as Texture2D
	var prov_reg: String = ContentRegistry.format_provenance_tooltip_line(&"region", reg.region_id)
	_tooltip.show_for_anchor(
		_trait_tag,
		{
			"icon": icon_tex,
			"title": reg.trait_title,
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": "%s · 地域特性" % reg.display_name,
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": reg.trait_desc,
			"stats": prov_reg,
		},
		true
	)


func _on_clear_voucher_hovered() -> void:
	_clear_voucher.modulate = Color(1.22, 1.16, 0.98, 1.0)
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var cleared_list: Array[StringName] = GameState.get_region_cleared_difficulties(reg.region_id)
	var cur_cleared: bool = cleared_list.has(_selected_diff_id)
	var cur_name: String = str(DIFF_NAMES.get(_selected_diff_id, "微光"))
	var parts: PackedStringArray = PackedStringArray()
	for d: StringName in DIFF_ORDER:
		var dn: String = str(DIFF_NAMES.get(d, String(d)))
		parts.append("%s %s" % ["✓" if cleared_list.has(d) else "◇", dn])
	_tooltip.show_for_anchor(
		_clear_voucher,
		{
			"icon": ICON_CLEAR_SEAL,
			"title": "通关凭据 · %s" % reg.display_name,
			"title_color": Color(1.0, 0.92, 0.52, 1.0),
			"subtitle": ("当前难度「%s」已破" % cur_name) if cur_cleared else ("当前难度「%s」待破" % cur_name),
			"subtitle_color": (
				Color(0.549, 0.878, 0.922, 1.0)
				if cur_cleared
				else Color(0.76, 0.80, 0.90, 0.92)
			),
			"body": "   ".join(parts),
			"stats": "本地域已破 %d / %d 档夜潮难度" % [cleared_list.size(), DIFF_ORDER.size()],
			"stats_color": Color(1.0, 0.86, 0.42, 1.0),
		},
		true
	)


func _on_lock_badge_hovered() -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var hint: String = (
		reg.unlock_hint if not reg.unlock_hint.is_empty() else "需提升潮汐悬赏阶位至 %d 阶解锁"
		% reg.required_bounty_rank
	)
	_tooltip.show_for_anchor(
		_lock_badge,
		{
			"icon": ICON_LOCK,
			"title": "%s · 航道未启" % reg.display_name,
			"title_color": Color(1.0, 0.84, 0.45, 1.0),
			"subtitle": "解锁条件",
			"subtitle_color": Color(1.0, 0.52, 0.58, 1.0),
			"body": hint,
		},
		false
	)


func _on_diff_hovered(diff_id: StringName, btn: TextureButton) -> void:
	btn.modulate = Color(1.22, 1.16, 0.98, 1.0)
	if _tooltip == null:
		return
	var reg: RegionData = get_browsed_region()
	var cleared: bool = reg != null and GameState.is_region_difficulty_cleared(reg.region_id, diff_id)
	var mult: float = float(TimelineBalance.DIFFICULTY_SCALES.get(String(diff_id), 1.0))
	var title: String = str(DIFF_NAMES.get(diff_id, String(diff_id)))
	var desc: String = ""
	var title_col: Color = Color(1.0, 0.92, 0.56, 1.0)
	if diff_id == &"tide":
		desc = "潮汐加剧 · 潮兽生命与同屏密度 ×%.2f" % mult
		title_col = Color(0.86, 0.72, 1.0, 1.0)
	elif diff_id == &"eternal":
		desc = "极高密度深潮考验 · 潮兽生命与同屏密度 ×%.2f" % mult
		title_col = Color(1.0, 0.48, 0.56, 1.0)
	else:
		desc = "标准 15:00 夜航 · 潮兽生命 ×%.2f" % mult
	var status_line: String = (
		"✓ 本地域已通关" if cleared else "00:00 前星印无损回溯 · 跨午夜星核 ×%.2f 起"
		% TimelineBalance.MIDNIGHT_CYCLE_REWARD_BASE
	)
	_tooltip.show_for_anchor(
		btn,
		{
			"icon": ICON_DIFF_MAP.get(diff_id) as Texture2D,
			"title": title,
			"title_color": title_col,
			"subtitle": "夜潮难度 · %s" % ("已破" if cleared else "点击切换"),
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": desc,
			"stats": status_line,
			"stats_color": Color(1.0, 0.86, 0.42, 1.0),
		},
		false
	)


func _on_diff_unhovered(btn: TextureButton, diff_id: StringName) -> void:
	var is_sel: bool = _selected_diff_id == diff_id
	btn.modulate = Color(1.08, 1.04, 0.98, 1.0) if is_sel else Color(0.78, 0.80, 0.88, 0.92)
	_hide_tooltip()


func _on_scale_tag_hovered() -> void:
	if _tooltip == null:
		return
	var mult: float = float(TimelineBalance.DIFFICULTY_SCALES.get(String(_selected_diff_id), 1.0))
	var d_name: String = str(DIFF_NAMES.get(_selected_diff_id, "微光"))
	_tooltip.show_for_anchor(
		_scale_tag,
		{
			"icon": ICON_SKULL,
			"title": "敌群强度 ×%.2f" % mult,
			"title_color": Color(1.0, 0.56, 0.62, 1.0),
			"subtitle": "当前难度：%s" % d_name,
			"subtitle_color": Color(0.76, 0.80, 0.90, 0.92),
			"body": (
				"开局前 %d 秒平滑渐入至 ×%.2f，同步影响潮兽生命与同屏刷怪上限。"
				% [int(round(TimelineBalance.DIFFICULTY_RAMP_SEC)), mult]
			),
		},
		false
	)


func _on_time_tag_hovered() -> void:
	if _tooltip == null:
		return
	var run_mins: int = int(round(TimelineBalance.RUN_BASE_DURATION_SEC / 60.0))
	var boss_mins: int = int(round(TimelineBalance.BOSS_SPAWN_REMAINING_SEC / 60.0))
	_tooltip.show_for_anchor(
		_time_tag,
		{
			"icon": ICON_HOURGLASS,
			"title": "极低退潮窗 · %02d:00" % run_mins,
			"title_color": Color(0.549, 0.878, 0.922, 1.0),
			"subtitle": "23:45 → 00:00 零刻回溯",
			"subtitle_color": Color(1.0, 0.90, 0.56, 1.0),
			"body": "归零前濒死由星印无损送返酒馆；剩余 %02d:00 镇域首领降临。" % boss_mins,
			"stats": "跨过 00:00 步入午夜暗潮 · 星核收益 ×%.2f 起阶梯递增" % TimelineBalance.MIDNIGHT_CYCLE_REWARD_BASE,
			"stats_color": Color(1.0, 0.86, 0.42, 1.0),
		},
		false
	)


func _on_progress_tag_hovered() -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	var cleared_list: Array[StringName] = GameState.get_region_cleared_difficulties(reg.region_id)
	var parts: PackedStringArray = PackedStringArray()
	for d: StringName in DIFF_ORDER:
		var dn: String = str(DIFF_NAMES.get(d, String(d)))
		parts.append("%s %s" % ["✓" if cleared_list.has(d) else "◇", dn])
	_tooltip.show_for_anchor(
		_progress_tag,
		{
			"icon": ICON_CROWN,
			"title": "地域通关印记 %d/%d" % [cleared_list.size(), DIFF_ORDER.size()],
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": reg.display_name,
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": "   ".join(parts),
		},
		false
	)


func _on_dot_hovered(idx: int) -> void:
	var regs: Array[RegionData] = _get_regions()
	if idx < 0 or idx >= regs.size() or _tooltip == null or idx >= _dot_buttons.size():
		return
	var r: RegionData = regs[idx]
	var unlocked: bool = GameState.is_region_unlocked(r)
	var cleared_cnt: int = GameState.get_region_cleared_difficulties(r.region_id).size()
	_tooltip.show_for_anchor(
		_dot_buttons[idx],
		{
			"title": "%s · %s" % [r.roman_numeral, r.display_name],
			"title_color": Color(1.0, 0.92, 0.56, 1.0) if unlocked else Color(0.70, 0.74, 0.84, 1.0),
			"subtitle": ("已破 %d/%d 难度" % [cleared_cnt, DIFF_ORDER.size()]) if unlocked else "未解锁（点击可预览）",
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0) if unlocked else Color(1.0, 0.52, 0.58, 1.0),
		},
		true
	)


func _on_depart_btn_hovered() -> void:
	var reg: RegionData = get_browsed_region()
	if reg == null or _tooltip == null:
		return
	if not GameState.is_region_unlocked(reg):
		_on_lock_badge_hovered()


func _on_prev_region_pressed() -> void:
	_step_region(-1)


func _on_next_region_pressed() -> void:
	_step_region(1)


func _on_glimmer_pressed() -> void:
	_selected_diff_id = &"glimmer"
	difficulty_selected.emit(&"glimmer")
	_apply_view_to_nodes(false, 1.0)


func _on_tide_pressed() -> void:
	_selected_diff_id = &"tide"
	difficulty_selected.emit(&"tide")
	_apply_view_to_nodes(false, 1.0)


func _on_eternal_pressed() -> void:
	_selected_diff_id = &"eternal"
	difficulty_selected.emit(&"eternal")
	_apply_view_to_nodes(false, 1.0)


func _on_depart_pressed() -> void:
	var reg: RegionData = get_browsed_region()
	if (
		reg == null
		or not GameState.is_region_unlocked(reg)
		or not GameState.is_difficulty_unlocked(_selected_diff_id)
	):
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
		return
	if GameState.get_selected_region_id() != reg.region_id:
		region_selected.emit(reg.region_id)
	_is_departing_handoff = true
	_hide_tooltip()
	depart_pressed.emit()


func _on_close_pressed() -> void:
	_hide_tooltip()
	close_pressed.emit()


func _get_selectable_characters() -> Array[CharacterData]:
	var all_chars: Array[CharacterData] = ContentRegistry.get_playable_characters()
	var unlocked: Array[CharacterData] = []
	for c: CharacterData in all_chars:
		if c != null and GameState.is_character_unlocked(c.character_id):
			unlocked.append(c)
	return unlocked if not unlocked.is_empty() else all_chars


func _refresh_character_pill() -> void:
	if _char_switch_pill == null:
		return
	var chars: Array[CharacterData] = _get_selectable_characters()
	if chars.is_empty():
		_char_switch_pill.visible = false
		return
	var cur_id: StringName = GameState.get_active_character_id()
	var active_c: CharacterData = ContentRegistry.get_character(cur_id)
	if active_c == null or not GameState.is_character_unlocked(active_c.character_id):
		active_c = chars[0]
		GameState.set_active_character_id(active_c.character_id)
	if chars.size() <= 1:
		_char_switch_pill.visible = false
		return
	_char_switch_pill.visible = true
	if _char_label != null:
		_char_label.text = "出战：%s" % active_c.display_name
	if _char_mod_badge != null:
		_char_mod_badge.refresh_provenance(&"character", active_c.character_id)


func step_character_by(delta: int) -> void:
	var chars: Array[CharacterData] = _get_selectable_characters()
	if chars.size() <= 1:
		return
	var cur_id: StringName = GameState.get_active_character_id()
	var cur_idx: int = 0
	for i: int in range(chars.size()):
		if chars[i].character_id == cur_id:
			cur_idx = i
			break
	var next_idx: int = posmod(cur_idx + delta, chars.size())
	var next_c: CharacterData = chars[next_idx]
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.set_active_character_id(next_c.character_id)
	_refresh_character_pill()
	if _tooltip != null and _tooltip.visible:
		_on_char_pill_hovered()


func _on_prev_char_pressed() -> void:
	step_character_by(-1)


func _on_next_char_pressed() -> void:
	step_character_by(1)


func _on_char_pill_hovered() -> void:
	if _tooltip == null or _char_switch_pill == null or not _char_switch_pill.visible:
		return
	var active_c: CharacterData = ContentRegistry.get_character(GameState.get_active_character_id())
	if active_c == null:
		return
	var prov_c: String = ContentRegistry.format_provenance_tooltip_line(
		&"character", active_c.character_id
	)
	var extra_body: String = ""
	if not active_c.passive_name.is_empty():
		extra_body += "\n被动·%s：%s" % [active_c.passive_name, active_c.passive_desc]
	if not active_c.overload_name.is_empty():
		extra_body += "\n超载·%s：%s" % [active_c.overload_name, active_c.overload_desc]
	_tooltip.show_for_anchor(
		_char_switch_pill,
		{
			"icon": active_c.portrait_texture,
			"title": (
				"%s · %s"
				% [
					active_c.display_name, active_c.title
				] if not active_c.title.is_empty() else active_c.display_name
			),
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": "出战守夜人 · 本命：%s" % active_c.signature_weapon_name,
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": extra_body.strip_edges() if not extra_body.is_empty() else active_c.bio_quote,
			"stats": prov_c,
		},
		true
	)
