class_name LevelUpOverlay
extends Control
## Pure-pixel 3-card Level-Up selection overlay.
## Keeps the live Battle HUD stationary at the bottom.
## Uses ornate pixel tarot card art (Weapon / Wick / Awakening) with unified zero-lift highlight
## border on hover.

signal choice_selected(choice: Dictionary)
signal reroll_requested()

const FRAME_WEAPON: Texture2D = preload("res://ui/theme/textures/ui_card_weapon_112x160.png")
const FRAME_WICK: Texture2D = preload("res://ui/theme/textures/ui_card_wick_112x160.png")
const FRAME_AWAKENING: Texture2D = preload("res://ui/theme/textures/ui_card_awakening_112x160.png")

var _choices: Array[Dictionary] = []
var _is_confirming: bool = false
var _is_rerolling: bool = false
var _pending_reroll_reveal: bool = false
var _previewed_card_idx: int = -1
var _weapon_mgr_ref: WeaponManager = null
var _last_pointer_was_touch: bool = true
## -1 = auto (`DisplayServer.is_touchscreen_available() or Settings.should_show_touch_controls()`),
## 0 = desktop, 1 = touch.
var force_touch_preview_for_test: int = -1
var _deal_tween: Tween = null
var _confirm_tween: Tween = null
var _reroll_tween: Tween = null
var _dice_tween: Tween = null

@onready var _dimmer: ColorRect = $Dimmer
@onready var _header: Label = $CenterBox/VBox/Header
@onready var _cards_row: HBoxContainer = $CenterBox/VBox/CardsRow
@onready var _reroll_btn: Button = $CenterBox/VBox/RerollSlot/RerollButton
@onready var _reroll_dice: TextureRect = (
	$CenterBox/VBox/RerollSlot/RerollButton/ContentRow/DiceHolder/DiceIcon
)
@onready var _reroll_count_lbl: Label = (
	$CenterBox/VBox/RerollSlot/RerollButton/ContentRow/CountLabel
)
@onready var _side_detail_panel: PanelContainer = $SideDetailPanel
@onready var _side_detail_title: Label = $SideDetailPanel/DetailVBox/DetailTitle
@onready var _side_prov_label: Label = $SideDetailPanel/DetailVBox/ProvenanceLabel
@onready var _side_inf_header: Label = $SideDetailPanel/DetailVBox/InfluenceHeader
@onready var _side_inf_row: HBoxContainer = $SideDetailPanel/DetailVBox/InfluenceIconsRow
@onready var _side_env_label: Label = $SideDetailPanel/DetailVBox/EnvelopeNoteLabel
@onready var _side_touch_hint: Label = $SideDetailPanel/DetailVBox/TouchConfirmHint


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_pointer_was_touch = true
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_last_pointer_was_touch = false


func is_touch_two_step_mode() -> bool:
	if force_touch_preview_for_test >= 0:
		return force_touch_preview_for_test > 0
	if Settings.should_show_touch_controls():
		return true
	return (
		DisplayServer.get_name() != "headless"
		and DisplayServer.is_touchscreen_available()
		and _last_pointer_was_touch
	)


func get_previewed_card_index() -> int:
	return _previewed_card_idx


static func _resolve_provenance_kind(card_kind: StringName) -> StringName:
	if card_kind == &"awakening" or card_kind == &"weapon":
		return &"weapon"
	if card_kind == &"ace":
		return &"ace"
	return &"wick"


func open_with_choices(
	choices: Array[Dictionary],
	rerolls_left: int,
	header_text: String = "星辉共鸣 · 点击择一强化",
	weapon_mgr: WeaponManager = null
) -> void:
	var is_reroll_redeal: bool = _pending_reroll_reveal
	_pending_reroll_reveal = false
	_is_rerolling = false
	_previewed_card_idx = -1
	_weapon_mgr_ref = weapon_mgr
	_hide_side_detail()
	_kill_active_tweens(is_reroll_redeal)
	_is_confirming = false
	_choices = choices
	if _header != null:
		var post_a: bool = bool(GameState.meta.get("post_ending_a", false))
		_header.text = (
			header_text + "（主核裂纹共鸣）"
			if post_a and not header_text.contains("裂纹")
			else header_text
		)
		_header.modulate = Color(1.0, 0.72, 0.76, 1.0) if post_a else Color.WHITE
	var card_nodes: Array[Node] = _cards_row.get_children()
	for i: int in range(card_nodes.size()):
		var card: Control = card_nodes[i] as Control
		if i < _choices.size():
			card.visible = true
			var entry: Dictionary = _choices[i]
			var visual: Control = card.get_node("Visual") as Control
			visual.position = Vector2.ZERO
			visual.pivot_offset = Vector2(112.0, 160.0)
			visual.scale = Vector2.ONE
			visual.modulate = Color.WHITE
			var frame_rect: TextureRect = card.get_node("Visual/Frame") as TextureRect
			var hover_hi: Control = card.get_node("Visual/HoverHighlight") as Control
			var icon_rect: TextureRect = card.get_node("Visual/Icon") as TextureRect
			var title_lbl: Label = card.get_node("Visual/TextBox/TitleRow/TitleLabel") as Label
			var badge_pill: PanelContainer = card.get_node(
				"Visual/TextBox/TitleRow/BadgePill"
			) as PanelContainer
			var badge_lbl: Label = card.get_node("Visual/TextBox/TitleRow/BadgePill/BadgeLabel") as Label
			var desc_lbl: Label = card.get_node("Visual/TextBox/DescLabel") as Label
			var delta_lbl: Label = card.get_node("Visual/TextBox/DeltaLabel") as Label

			hover_hi.visible = false
			var kind: StringName = entry.get("kind", &"wick") as StringName
			var is_new: bool = bool(entry.get("is_new", false))
			# Unified typography & colors across all card kinds; card frame color distinguishes type.
			title_lbl.modulate = Color.WHITE
			desc_lbl.modulate = Color.WHITE
			delta_lbl.modulate = Color.WHITE
			if kind == &"awakening":
				frame_rect.texture = FRAME_AWAKENING
				badge_pill.theme_type_variation = &"AwakeBadgePill"
				badge_lbl.text = "觉醒"
				badge_pill.visible = true
			elif kind == &"ace":
				frame_rect.texture = FRAME_AWAKENING
				badge_pill.theme_type_variation = &"AwakeBadgePill"
				badge_lbl.text = "秘印"
				badge_pill.visible = true
			elif kind == &"weapon":
				frame_rect.texture = FRAME_WEAPON
				badge_pill.theme_type_variation = &"NewBadgePill"
				badge_lbl.text = "新"
				badge_pill.visible = is_new
			else:
				frame_rect.texture = FRAME_WICK
				badge_pill.theme_type_variation = &"NewBadgePill"
				badge_lbl.text = "新"
				badge_pill.visible = is_new

			icon_rect.texture = entry.get("icon") as Texture2D
			var title_text: String = str(entry.get("title", ""))
			if is_new and title_text.ends_with(" Lv.1"):
				title_text = title_text.trim_suffix(" Lv.1")
			title_lbl.text = title_text
			desc_lbl.text = str(entry.get("desc", ""))
			delta_lbl.text = str(entry.get("delta", ""))
			delta_lbl.visible = not delta_lbl.text.is_empty()
			var mod_badge: ModBadge = card.get_node_or_null("Visual/ModBadge") as ModBadge
			if mod_badge != null:
				var entry_id: StringName = entry.get("id", &"") as StringName
				var prov_kind: StringName = _resolve_provenance_kind(kind)
				if (
					kind == &"awakening"
					and ContentRegistry.get_provenance(prov_kind, entry_id) == ContentRegistry.Provenance.VANILLA
					and entry.get("marrow") is MarrowData
				):
					prov_kind = &"marrow"
					entry_id = (entry.get("marrow") as MarrowData).marrow_id
				mod_badge.refresh_provenance(prov_kind, entry_id)
		else:
			card.visible = false

	_update_reroll_button(rerolls_left, is_reroll_redeal)
	visible = true
	FocusLoopHelper.wire_overlay_tree(self, 3, false)
	_play_deal_in_animation(is_reroll_redeal)


func _update_reroll_button(rerolls_left: int, is_reroll_redeal: bool) -> void:
	if _reroll_btn == null:
		return
	_reroll_btn.text = ""
	if _reroll_count_lbl != null:
		_reroll_count_lbl.text = "×%d" % maxi(0, rerolls_left)
		_reroll_count_lbl.pivot_offset = _reroll_count_lbl.size * 0.5
	if not is_reroll_redeal:
		_reroll_btn.disabled = (rerolls_left <= 0)
		_reroll_btn.visible = (rerolls_left > 0)
		_reroll_btn.modulate = Color.WHITE
		if _reroll_dice != null:
			_reroll_dice.rotation = 0.0
			_reroll_dice.scale = Vector2.ONE
			_reroll_dice.modulate = Color.WHITE
		return
	# During reroll re-deal: keep button steady; if last charge spent, let dice finish rolling then
	# fade out!
	if rerolls_left > 0:
		_reroll_btn.disabled = false
		_reroll_btn.visible = true
		_reroll_btn.modulate = Color.WHITE
		if _reroll_count_lbl != null:
			var pop_tw: Tween = create_tween()
			pop_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			pop_tw.set_ignore_time_scale(true)
			_reroll_count_lbl.scale = Vector2(1.28, 1.28)
			pop_tw.tween_property(
				_reroll_count_lbl, "scale", Vector2.ONE, 0.16
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_reroll_btn.disabled = true
		_reroll_btn.visible = true
		var fade_tw: Tween = create_tween()
		fade_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_tw.set_ignore_time_scale(true)
		fade_tw.tween_property(_reroll_btn, "modulate:a", 0.0, 0.16).set_delay(0.16)
		fade_tw.tween_callback(func() -> void:
			if is_instance_valid(_reroll_btn) and _reroll_btn.disabled:
				_reroll_btn.visible = false
		)


func close() -> void:
	_kill_active_tweens()
	_is_confirming = false
	_is_rerolling = false
	_pending_reroll_reveal = false
	_previewed_card_idx = -1
	_hide_side_detail()
	visible = false


func _kill_active_tweens(keep_dice: bool = false) -> void:
	if _deal_tween != null and _deal_tween.is_valid():
		_deal_tween.kill()
	_deal_tween = null
	if _confirm_tween != null and _confirm_tween.is_valid():
		_confirm_tween.kill()
	_confirm_tween = null
	if _reroll_tween != null and _reroll_tween.is_valid():
		_reroll_tween.kill()
	_reroll_tween = null
	if not keep_dice:
		if _dice_tween != null and _dice_tween.is_valid():
			_dice_tween.kill()
		_dice_tween = null


func _play_deal_in_animation(is_reroll_redeal: bool = false) -> void:
	# Simultaneous 3-card reveal with per-card type-tinted shader VFX (diagonal foil sheen +
	# perimeter ignition glow + icon medallion ring pulse) + unified resonant reveal chime!
	AudioManager.play_sfx_named("card_deal", "SFX_UI", 0.015, 0.0, 1.0)
	_deal_tween = create_tween()
	_deal_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_deal_tween.set_ignore_time_scale(true)
	_deal_tween.set_parallel(true)

	if not is_reroll_redeal:
		if _dimmer != null:
			_dimmer.color = Color(0.031, 0.027, 0.063, 0.0)
			_deal_tween.tween_property(
				_dimmer, "color:a", 0.64, 0.18
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if _header != null:
			_header.pivot_offset = Vector2(_header.size.x * 0.5, _header.size.y * 0.5)
			_header.modulate = Color(1.0, 1.0, 1.0, 0.0)
			_header.scale = Vector2(0.90, 0.90)
			_deal_tween.tween_property(
				_header, "modulate:a", 1.0, 0.16
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_deal_tween.tween_property(
				_header, "scale", Vector2.ONE, 0.22
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		if _dimmer != null:
			_dimmer.color = Color(0.031, 0.027, 0.063, 0.64)
		if _header != null:
			_header.modulate = Color.WHITE
			_header.scale = Vector2.ONE

	var card_nodes: Array[Node] = _cards_row.get_children()
	for i: int in range(mini(card_nodes.size(), _choices.size())):
		var card: Control = card_nodes[i] as Control
		var visual: Control = card.get_node("Visual") as Control
		var fx_rect: ColorRect = card.get_node_or_null("Visual/CardFxOverlay") as ColorRect
		var kind: StringName = _choices[i].get("kind", &"wick") as StringName

		# All 3 cards appear SIMULTANEOUSLY (delay = 0.0), zero position shift!
		visual.position = Vector2.ZERO
		visual.pivot_offset = Vector2(112.0, 160.0)
		visual.scale = Vector2(0.84, 0.88)
		visual.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_deal_tween.tween_property(
			visual, "modulate:a", 1.0, 0.14
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_deal_tween.tween_property(
			visual, "scale", Vector2.ONE, 0.22
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		if fx_rect != null:
			var tint_v: Vector3 = _get_card_fx_tint(kind)
			fx_rect.visible = true
			fx_rect.set_instance_shader_parameter(&"tint_rgb", tint_v)
			fx_rect.set_instance_shader_parameter(&"confirm_progress", 0.0)
			fx_rect.set_instance_shader_parameter(&"reveal_progress", 0.0)
			_deal_tween.tween_method(
				func(val: float) -> void:
					if is_instance_valid(fx_rect):
						fx_rect.set_instance_shader_parameter(&"reveal_progress", val)
						if val >= 0.999:
							fx_rect.visible = false,
				0.0,
				1.0,
				0.46
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if not is_reroll_redeal and _reroll_btn != null and _reroll_btn.visible:
		_reroll_btn.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_deal_tween.tween_property(_reroll_btn, "modulate:a", 1.0, 0.18).set_delay(0.08)


func _get_card_fx_tint(kind: StringName) -> Vector3:
	if kind == &"awakening" or kind == &"ace":
		return Vector3(0.98, 0.68, 1.0)
	if kind == &"weapon":
		return Vector3(1.0, 0.86, 0.42)
	return Vector3(0.55, 0.92, 0.98)


func _pick(idx: int) -> void:
	if _is_confirming or _is_rerolling or idx < 0 or idx >= _choices.size():
		return
	_is_confirming = true
	_kill_active_tweens()
	var chosen: Dictionary = _choices[idx]
	var kind: StringName = chosen.get("kind", &"wick") as StringName
	var is_awake: bool = (kind == &"awakening")
	AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.015, 1.0, 1.08 if is_awake else 1.0)

	_confirm_tween = create_tween()
	_confirm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_confirm_tween.set_ignore_time_scale(true)
	_confirm_tween.set_parallel(true)

	var card_nodes: Array[Node] = _cards_row.get_children()
	for i: int in range(mini(card_nodes.size(), _choices.size())):
		var card: Control = card_nodes[i] as Control
		var visual: Control = card.get_node("Visual") as Control
		var hover_hi: Control = card.get_node("Visual/HoverHighlight") as Control
		var fx_rect: ColorRect = card.get_node_or_null("Visual/CardFxOverlay") as ColorRect
		visual.pivot_offset = Vector2(112.0, 160.0)
		if i == idx:
			hover_hi.visible = true
			if fx_rect != null:
				fx_rect.visible = true
				fx_rect.set_instance_shader_parameter(&"tint_rgb", _get_card_fx_tint(kind))
				fx_rect.set_instance_shader_parameter(&"reveal_progress", 1.0)
				fx_rect.set_instance_shader_parameter(&"confirm_progress", 0.0)
				_confirm_tween.tween_method(
					func(val: float) -> void:
						if is_instance_valid(fx_rect):
							fx_rect.set_instance_shader_parameter(&"confirm_progress", val),
					0.0,
					1.0,
					0.34
				).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			# Beat 1 (0..0.12s): Crisp lock-in punch & golden brighten
			_confirm_tween.tween_property(
				visual, "scale", Vector2(1.09, 1.09), 0.12
			).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_confirm_tween.tween_property(
				visual, "modulate", Color(1.32, 1.28, 1.15, 1.0), 0.11
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			# Beat 2 (0.14..0.34s): Ascend & compress into a rising beam of pure starlight!
			_confirm_tween.tween_property(
				visual, "scale", Vector2(0.42, 1.28), 0.20
			).set_delay(0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			_confirm_tween.tween_property(
				visual, "modulate", Color(1.5, 1.45, 1.25, 0.0), 0.19
			).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		else:
			hover_hi.visible = false
			if fx_rect != null:
				fx_rect.visible = false
			_confirm_tween.tween_property(
				visual, "scale", Vector2(0.86, 0.86), 0.13
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_confirm_tween.tween_property(visual, "modulate:a", 0.0, 0.11)

	if _header != null:
		_confirm_tween.tween_property(_header, "modulate:a", 0.0, 0.14)
	if _reroll_btn != null and _reroll_btn.visible:
		_confirm_tween.tween_property(_reroll_btn, "modulate:a", 0.0, 0.12)
	if _dimmer != null:
		_confirm_tween.tween_property(_dimmer, "color:a", 0.0, 0.26).set_delay(0.08)

	_confirm_tween.chain().tween_callback(func() -> void:
		_is_confirming = false
		visible = false
		choice_selected.emit(chosen)
	)


func _hide_side_detail() -> void:
	if _side_detail_panel != null:
		_side_detail_panel.visible = false


func _show_side_detail_for_card(idx: int, is_touch_preview: bool) -> void:
	if _side_detail_panel == null or idx < 0 or idx >= _choices.size():
		_hide_side_detail()
		return
	var entry: Dictionary = _choices[idx]
	var kind: StringName = entry.get("kind", &"wick") as StringName
	var entry_id: StringName = entry.get("id", &"") as StringName
	var prov_line: String = ContentRegistry.format_provenance_tooltip_line(
		_resolve_provenance_kind(kind), entry_id
	)
	if kind == &"awakening" and entry.get("marrow") is MarrowData:
		var m_prov: String = ContentRegistry.format_provenance_tooltip_line(
			&"marrow", (entry.get("marrow") as MarrowData).marrow_id
		)
		if not m_prov.is_empty():
			prov_line = (prov_line + "\n" + m_prov) if not prov_line.is_empty() else m_prov

	var inf_items: Array[Dictionary] = []
	var env_notes := PackedStringArray()
	var w_slots: Array[Dictionary] = []
	if _weapon_mgr_ref != null:
		w_slots = _weapon_mgr_ref.weapon_slots
	var p_stats: StatBlock = (
		_weapon_mgr_ref.player.stats
		if (_weapon_mgr_ref != null and _weapon_mgr_ref.player != null)
		else null
	)
	if kind == &"wick":
		var wk: WickData = entry.get("wick") as WickData
		if wk == null and entry_id != &"":
			wk = ContentRegistry.get_wick(entry_id)
		if wk != null and not w_slots.is_empty():
			inf_items = InfluenceIndex.query_wick_influence(wk, w_slots, p_stats)
	elif kind == &"ace":
		var ace_d: AceSealData = entry.get("ace") as AceSealData
		if ace_d == null and entry_id != &"":
			ace_d = ContentRegistry.get_ace(entry_id)
		if ace_d != null and not w_slots.is_empty():
			inf_items = InfluenceIndex.query_ace_influence(ace_d, w_slots, p_stats)
			if not inf_items.is_empty():
				env_notes.append("按标准激活态预估收益")

	if entry.has("step_progress_text"):
		var sp_txt: String = str(entry.get("step_progress_text", ""))
		if not sp_txt.is_empty():
			env_notes.append("阶梯阈值进度：%s" % sp_txt)

	var any_saturated: bool = false
	var any_awaken_unlock: bool = false
	var slot_nodes: Array[Node] = _side_inf_row.get_children()
	for s_i: int in range(slot_nodes.size()):
		var inf_slot: Control = slot_nodes[s_i] as Control
		if inf_slot == null:
			continue
		if s_i < inf_items.size():
			var item: Dictionary = inf_items[s_i]
			var ic: TextureRect = inf_slot.get_node("Icon") as TextureRect
			var cap_lbl: Label = inf_slot.get_node("CapLabel") as Label
			var is_sat: bool = bool(item.get("is_saturated", false))
			var on_awk: bool = bool(item.get("unlocks_on_awaken", false))
			ic.texture = item.get("icon") as Texture2D
			ic.modulate = (
				Color(0.42, 0.45, 0.54, 0.76)
				if is_sat
				else (Color(0.84, 0.78, 1.0, 0.90) if on_awk else Color.WHITE)
			)
			cap_lbl.visible = is_sat
			inf_slot.visible = ic.texture != null
			if is_sat:
				any_saturated = true
			if on_awk:
				any_awaken_unlock = true
		else:
			inf_slot.visible = false

	if any_saturated:
		env_notes.append("置灰武装已触及该属性上限")
	if any_awaken_unlock:
		env_notes.append("含觉醒后解锁加成的武装")

	var has_inf: bool = not inf_items.is_empty()
	var has_prov: bool = not prov_line.is_empty()
	var has_env: bool = not env_notes.is_empty()
	if not is_touch_preview and not has_inf and not has_prov and not has_env:
		_hide_side_detail()
		return

	_side_detail_title.text = str(entry.get("title", "强化详情"))
	_side_prov_label.text = prov_line
	_side_prov_label.visible = has_prov
	_side_inf_header.visible = has_inf
	_side_inf_row.visible = has_inf
	_side_env_label.text = "\n".join(env_notes)
	_side_env_label.visible = has_env
	_side_touch_hint.visible = is_touch_preview
	_side_detail_panel.visible = true


func _handle_card_activated(idx: int) -> void:
	if _is_confirming or _is_rerolling or idx < 0 or idx >= _choices.size():
		return
	if is_touch_two_step_mode() and _previewed_card_idx != idx:
		_previewed_card_idx = idx
		var card_nodes: Array[Node] = _cards_row.get_children()
		for i: int in range(card_nodes.size()):
			var c_node: Control = card_nodes[i] as Control
			var hi: Control = c_node.get_node_or_null("Visual/HoverHighlight") as Control
			if hi != null:
				hi.visible = (i == idx)
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0, 1.14)
		_show_side_detail_for_card(idx, true)
		return
	_previewed_card_idx = -1
	_hide_side_detail()
	_pick(idx)


func _set_card_hover(idx: int, hovered: bool) -> void:
	if _is_confirming or _is_rerolling:
		return
	if is_touch_two_step_mode():
		return
	var card_nodes: Array[Node] = _cards_row.get_children()
	if idx < 0 or idx >= card_nodes.size():
		return
	var card: Control = card_nodes[idx] as Control
	var hover_hi: Control = card.get_node_or_null("Visual/HoverHighlight") as Control
	if hover_hi != null:
		hover_hi.visible = hovered
	if hovered:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -10.0, 1.18)
		_show_side_detail_for_card(idx, false)
	else:
		_hide_side_detail()


func _on_card_0_pressed() -> void:
	_handle_card_activated(0)


func _on_card_1_pressed() -> void:
	_handle_card_activated(1)


func _on_card_2_pressed() -> void:
	_handle_card_activated(2)


func _on_card_0_hover() -> void:
	_set_card_hover(0, true)


func _on_card_0_unhover() -> void:
	_set_card_hover(0, false)


func _on_card_1_hover() -> void:
	_set_card_hover(1, true)


func _on_card_1_unhover() -> void:
	_set_card_hover(1, false)


func _on_card_2_hover() -> void:
	_set_card_hover(2, true)


func _on_card_2_unhover() -> void:
	_set_card_hover(2, false)


func _on_reroll_hover() -> void:
	if _is_confirming or _is_rerolling or _reroll_dice == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -10.0, 1.24)
	if _dice_tween != null and _dice_tween.is_valid():
		_dice_tween.kill()
	_dice_tween = create_tween()
	_dice_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dice_tween.set_ignore_time_scale(true)
	_dice_tween.set_parallel(true)
	_dice_tween.tween_property(
		_reroll_dice, "rotation", -0.22, 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dice_tween.tween_property(
		_reroll_dice, "scale", Vector2(1.12, 1.12), 0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dice_tween.tween_property(_reroll_dice, "modulate", Color(1.15, 1.12, 1.0, 1.0), 0.10)


func _on_reroll_unhover() -> void:
	if _is_confirming or _is_rerolling or _reroll_dice == null:
		return
	if _dice_tween != null and _dice_tween.is_valid():
		_dice_tween.kill()
	_dice_tween = create_tween()
	_dice_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dice_tween.set_ignore_time_scale(true)
	_dice_tween.set_parallel(true)
	_dice_tween.tween_property(
		_reroll_dice, "rotation", 0.0, 0.12
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dice_tween.tween_property(
		_reroll_dice, "scale", Vector2.ONE, 0.12
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dice_tween.tween_property(_reroll_dice, "modulate", Color.WHITE, 0.10)


func _on_reroll_pressed() -> void:
	if _is_confirming or _is_rerolling:
		return
	_is_rerolling = true
	_pending_reroll_reveal = true
	_previewed_card_idx = -1
	_hide_side_detail()
	_kill_active_tweens(false)
	AudioManager.play_sfx_named("card_reroll", "SFX_UI", 0.03, -0.5)

	# 1. Tactile dice tumble click animation (zero button box displacement!)
	if _reroll_dice != null:
		_reroll_dice.pivot_offset = Vector2(12.0, 12.0)
		_reroll_dice.rotation = 0.0
		_reroll_dice.scale = Vector2.ONE
		_reroll_dice.modulate = Color(1.45, 1.36, 1.05, 1.0)
		_dice_tween = create_tween()
		_dice_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_dice_tween.set_ignore_time_scale(true)
		_dice_tween.set_parallel(true)
		_dice_tween.tween_property(
			_reroll_dice, "rotation", TAU, 0.28
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_dice_tween.tween_property(
			_reroll_dice, "scale", Vector2(1.36, 1.36), 0.10
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_dice_tween.tween_property(
			_reroll_dice, "scale", Vector2.ONE, 0.18
		).set_delay(0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_dice_tween.tween_property(
			_reroll_dice, "modulate", Color.WHITE, 0.24
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_dice_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(_reroll_dice):
				_reroll_dice.rotation = 0.0
		)

	# 2. Reuse the exact unselected-card dismiss animation (shrink 0.86x + crisp fade-out)
	_reroll_tween = create_tween()
	_reroll_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_reroll_tween.set_ignore_time_scale(true)
	_reroll_tween.set_parallel(true)
	var card_nodes: Array[Node] = _cards_row.get_children()
	for i: int in range(mini(card_nodes.size(), _choices.size())):
		var card: Control = card_nodes[i] as Control
		var visual: Control = card.get_node("Visual") as Control
		var hover_hi: Control = card.get_node("Visual/HoverHighlight") as Control
		var fx_rect: ColorRect = card.get_node_or_null("Visual/CardFxOverlay") as ColorRect
		hover_hi.visible = false
		if fx_rect != null:
			fx_rect.visible = false
		visual.pivot_offset = Vector2(112.0, 160.0)
		_reroll_tween.tween_property(
			visual, "scale", Vector2(0.86, 0.86), 0.13
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_reroll_tween.tween_property(visual, "modulate:a", 0.0, 0.11)

	_reroll_tween.chain().tween_callback(func() -> void:
		reroll_requested.emit()
		# If no external listener triggered open_with_choices, unlock cleanly
		if _pending_reroll_reveal:
			_pending_reroll_reveal = false
			_is_rerolling = false
	)
