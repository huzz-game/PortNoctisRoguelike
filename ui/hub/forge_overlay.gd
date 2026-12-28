class_name TavernForgeOverlay
extends CenterContainer
## Standalone RPG Rune Socket UI for Old Anchor's Star-Core Alchemy Forge.
## Compact zero-void Left Detail + Compare Card + Craft button; Right 4x4 pure-icon sockets
## (20-level ||||| pips & 1~5 Roman numerals).

signal slot_selected(index: int)
signal craft_pressed()
signal close_pressed()
signal page_changed(page_index: int)

const RANK_BADGES: Array[Texture2D] = [
	null,
	preload("res://ui/theme/textures/ui_rank_1_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_2_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_3_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_4_13x11.png"),
	preload("res://ui/theme/textures/ui_rank_5_13x11.png"),
]

const COL_PIP_LOCKED := Color(0.14, 0.16, 0.25, 0.62)
const COL_PIP_EMPTY := Color(0.22, 0.26, 0.40, 0.92)
const COL_PIP_LIT := Color(0.98, 0.78, 0.24, 1.0)
const COL_PIP_MAX := Color(1.0, 0.92, 0.50, 1.0)

var _selected_idx: int = 0
var _hovered_idx: int = -1
var _current_page: int = 0
var _total_pages: int = 1
var _slot_states: Array[Dictionary] = []

@onready var _cores_label: Label = $ForgePanel/RootVBox/HeaderRow/CoresLabel
@onready var _page_nav_row: HBoxContainer = $ForgePanel/RootVBox/PageNavRow
@onready var _prev_page_btn: Button = $ForgePanel/RootVBox/PageNavRow/PrevPageBtn
@onready var _page_indicator_label: Label = $ForgePanel/RootVBox/PageNavRow/PageIndicatorLabel
@onready var _next_page_btn: Button = $ForgePanel/RootVBox/PageNavRow/NextPageBtn
@onready var _detail_icon: TextureRect = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/TopRow/DetailIconFrame/DetailIcon
)
@onready var _detail_title: Label = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/TopRow/TitleCol/DetailTitle
)
@onready var _detail_lvl: Label = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/TopRow/TitleCol/DetailLvl
)
@onready var _detail_pips_row: HBoxContainer = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/DetailPipsRow
)
@onready var _detail_desc: Label = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/DetailDesc
)
@onready var _compare_vbox: VBoxContainer = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/CompareCard/CompareVBox
)
@onready var _stat_name_label: Label = _compare_vbox.get_node("DeltaRow/StatNameLabel") as Label
@onready var _detail_delta: Label = _compare_vbox.get_node("DeltaRow/DetailDelta") as Label
@onready var _cap_key_label: Label = _compare_vbox.get_node("CapRow/CapKeyLabel") as Label
@onready var _cap_value_label: Label = _compare_vbox.get_node("CapRow/CapValueLabel") as Label
@onready var _craft_btn: Button = (
	$ForgePanel/RootVBox/BodyRow/LeftCol/DetailFrame/DetailVBox/CraftBtn
)
@onready var _right_grid: GridContainer = $ForgePanel/RootVBox/BodyRow/RightGrid


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false


func refresh_view(
	cores: int,
	slot_entries: Array[Dictionary],
	selected_idx: int,
	detail: Dictionary,
	current_page: int = 0,
	total_pages: int = 1
) -> void:
	_selected_idx = selected_idx
	_current_page = clampi(current_page, 0, maxi(0, total_pages - 1))
	_total_pages = maxi(1, total_pages)
	_slot_states = slot_entries
	_cores_label.text = "◆ %d" % cores
	if _page_nav_row != null:
		_page_nav_row.visible = (_total_pages > 1)
		if _total_pages > 1:
			_page_indicator_label.text = "第 %d / %d 页" % [_current_page + 1, _total_pages]
			_prev_page_btn.disabled = (_current_page <= 0)
			_next_page_btn.disabled = (_current_page >= _total_pages - 1)

	var slot_nodes: Array[Node] = _right_grid.get_children()
	for i: int in range(slot_nodes.size()):
		var slot_btn: Button = slot_nodes[i] as Button
		if slot_btn == null:
			continue
		if i < slot_entries.size():
			slot_btn.visible = true
			slot_btn.text = ""
			var entry: Dictionary = slot_entries[i]
			var cur_lvl: int = int(entry.get("cur_lvl", 0))
			var max_lvl: int = maxi(1, int(entry.get("max_lvl", 20)))
			var is_locked: bool = bool(entry.get("is_locked", false))
			var is_maxed: bool = bool(entry.get("is_maxed", false))
			var icon_rect: TextureRect = slot_btn.get_node("Icon") as TextureRect
			var pip_row_20: HBoxContainer = slot_btn.get_node("PipRow") as HBoxContainer
			var rank_rect: TextureRect = slot_btn.get_node("RankBadge") as TextureRect
			var mod_badge: ModBadge = slot_btn.get_node_or_null("ModBadge") as ModBadge
			var entry_id: StringName = entry.get("id", &"") as StringName
			if mod_badge != null:
				mod_badge.refresh_provenance(&"meta_upgrade", entry_id)
			icon_rect.texture = entry.get("icon") as Texture2D
			if is_locked:
				icon_rect.modulate = Color(0.42, 0.45, 0.56, 0.72)
			elif is_maxed:
				icon_rect.modulate = Color(1.06, 1.04, 0.92, 1.0)
			else:
				icon_rect.modulate = Color(0.96, 0.97, 1.0, 1.0)

			if max_lvl <= 5:
				pip_row_20.visible = false
				icon_rect.offset_left = 20.0
				icon_rect.offset_top = 20.0
				icon_rect.offset_right = 56.0
				icon_rect.offset_bottom = 56.0
				if not is_locked and cur_lvl >= 1:
					rank_rect.texture = RANK_BADGES[clampi(cur_lvl, 1, 5)]
					rank_rect.visible = rank_rect.texture != null
				else:
					rank_rect.visible = false
			else:
				pip_row_20.visible = true
				icon_rect.offset_left = 21.0
				icon_rect.offset_top = 13.0
				icon_rect.offset_right = 55.0
				icon_rect.offset_bottom = 47.0
				rank_rect.visible = false
				_update_pip_cells(pip_row_20, cur_lvl, max_lvl, is_locked, is_maxed, 2, 7)

			_apply_slot_visual_state(slot_btn, i)
		else:
			slot_btn.visible = false

	_detail_icon.texture = detail.get("icon") as Texture2D
	_detail_title.text = str(detail.get("title", ""))
	_detail_lvl.text = str(detail.get("level_text", ""))
	var det_cur: int = int(detail.get("cur_lvl", 0))
	var det_max: int = maxi(1, int(detail.get("max_lvl", 20)))
	var det_locked: bool = bool(detail.get("is_locked", false))
	_update_pip_cells(_detail_pips_row, det_cur, det_max, det_locked, det_cur >= det_max, 6, 8)

	_detail_desc.text = str(detail.get("desc", ""))
	_stat_name_label.text = str(detail.get("stat_name", ""))
	_detail_delta.text = str(detail.get("delta_text", ""))
	_cap_key_label.text = str(detail.get("cap_key", "满级总上限"))
	_cap_value_label.text = str(detail.get("cap_value", ""))
	_craft_btn.text = str(detail.get("craft_text", ""))
	_craft_btn.disabled = bool(detail.get("craft_disabled", false))
	FocusLoopHelper.wire_overlay_tree(self, 4, false)


func _update_pip_cells(
	pip_row: HBoxContainer,
	cur_lvl: int,
	max_lvl: int,
	is_locked: bool,
	is_maxed: bool,
	cell_w: int,
	cell_h: int
) -> void:
	if pip_row == null:
		return
	var pips: Array[Node] = pip_row.get_children()
	for j: int in range(pips.size()):
		var pip: ColorRect = pips[j] as ColorRect
		if pip == null:
			continue
		if j < max_lvl:
			pip.visible = true
			pip.custom_minimum_size = Vector2(float(cell_w), float(cell_h))
			if is_locked:
				pip.color = COL_PIP_LOCKED
			elif j < cur_lvl:
				pip.color = COL_PIP_MAX if is_maxed else COL_PIP_LIT
			else:
				pip.color = COL_PIP_EMPTY
		else:
			pip.visible = false


func _apply_slot_visual_state(slot_btn: Button, idx: int) -> void:
	var hi: Control = slot_btn.get_node("HighlightFrame") as Control
	var bg: ColorRect = slot_btn.get_node("InnerBg") as ColorRect
	var is_sel: bool = (idx == _selected_idx)
	var is_hov: bool = (idx == _hovered_idx)
	var is_locked: bool = (
		idx < _slot_states.size() and bool(_slot_states[idx].get("is_locked", false))
	)
	if is_sel:
		hi.visible = true
		hi.modulate = Color(1.0, 0.96, 0.76, 1.0)
		bg.color = Color(0.14, 0.12, 0.18, 0.95)
	elif is_hov:
		hi.visible = true
		hi.modulate = Color(1.0, 0.92, 0.68, 0.66)
		bg.color = Color(0.10, 0.10, 0.19, 0.94)
	else:
		hi.visible = false
		bg.color = Color(0.04, 0.045, 0.11, 0.88) if is_locked else Color(0.06, 0.07, 0.155, 0.92)


func _on_slot_hovered(idx: int) -> void:
	_hovered_idx = idx
	if idx != _selected_idx:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.06, -9.0)
	if idx >= 0 and idx < _right_grid.get_child_count():
		var slot_btn: Button = _right_grid.get_child(idx) as Button
		if slot_btn != null:
			_apply_slot_visual_state(slot_btn, idx)


func _on_slot_unhovered(idx: int) -> void:
	if _hovered_idx == idx:
		_hovered_idx = -1
	if idx >= 0 and idx < _right_grid.get_child_count():
		var slot_btn: Button = _right_grid.get_child(idx) as Button
		if slot_btn != null:
			_apply_slot_visual_state(slot_btn, idx)


func _on_slot_pressed(idx: int) -> void:
	slot_selected.emit(idx)


func _on_craft_pressed() -> void:
	craft_pressed.emit()


func _on_close_pressed() -> void:
	close_pressed.emit()


func _on_prev_page_pressed() -> void:
	if _current_page <= 0:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	page_changed.emit(_current_page - 1)


func _on_next_page_pressed() -> void:
	if _current_page >= _total_pages - 1:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	page_changed.emit(_current_page + 1)
