class_name PactBanDrawer
extends Control
## Diegetic Underchannel Night-Pact Candle Stele ("暗渠祈夜烛碑", Overhaul V2.1 Spec 08).
## - Wet bluestone stele 9-slice frame with 24 purple-flame short candles (animated lit flame)
## - Full non-truncated Chinese pact name & effect revealed instantly on hover or gamepad focus
## - 3 Black-Wax Star-Ban seal slots showing localized Chinese weapon/passive names (ZERO English IDs!)
## - 6 Companion bronze assist badges with zero-sibling-shift fixed custom_minimum_size.

signal close_pressed()
signal loadout_changed()

const TEX_CANDLE_OFF: Texture2D = preload("res://ui/theme/textures/diegetic/ui_candle_off_24x40.png")
const TEX_CANDLE_LIT_F0: Texture2D = preload("res://ui/theme/textures/diegetic/ui_candle_lit_f0_24x40.png")
const TEX_CANDLE_LIT_F1: Texture2D = preload("res://ui/theme/textures/diegetic/ui_candle_lit_f1_24x40.png")
const TEX_BLACK_WAX_SEAL: Texture2D = preload("res://ui/theme/textures/diegetic/ui_black_wax_seal_36x36.png")

const ASSIST_ICONS: Dictionary = {
	&"yao": preload("res://ui/hud/assets/assist_yao_32x32.png"),
	&"wuzhong": preload("res://ui/hud/assets/assist_wuzhong_32x32.png"),
	&"shuoxing": preload("res://ui/hud/assets/assist_shuoxing_32x32.png"),
	&"aland": preload("res://ui/hud/assets/assist_aland_32x32.png"),
	&"klo": preload("res://ui/hud/assets/assist_klo_32x32.png"),
	&"beryl": preload("res://ui/hud/assets/assist_beryl_32x32.png"),
}

const BAN_CANDIDATE_IDS: Array[StringName] = [
	&"w02_star_scatter",
	&"w03_meteor_rain",
	&"w04_soul_butterfly",
	&"w05_thunder_spire",
	&"w06_orbit_fire",
	&"w07_lamp_post",
	&"w08_star_oil_flask",
	&"w09_hearth_pulse",
	&"w10_molten_mine",
	&"p04_ember_sachet",
	&"p07_moon_veil",
	&"p12_gale_feather",
	&"p20_greed_scale",
]

const FALLBACK_UPGRADE_NAMES: Dictionary = {
	&"w01_firefly_bolt": "萤火星矢",
	&"w02_star_scatter": "散星连珠",
	&"w03_meteor_rain": "陨星骤雨",
	&"w04_soul_butterfly": "缚魂星蝶",
	&"w05_thunder_spire": "避雷尖塔",
	&"w06_orbit_fire": "绕身星火",
	&"w07_lamp_post": "引路灯柱",
	&"w08_star_oil_flask": "燃星油瓶",
	&"w09_hearth_pulse": "炉心震波",
	&"w10_molten_mine": "熔星雷囊",
	&"w11_prism_beam": "折光棱束",
	&"w12_tidal_boomerang": "潮汐回旋刃",
	&"p04_ember_sachet": "余烬香囊",
	&"p07_moon_veil": "晦月轻纱",
	&"p12_gale_feather": "朔风渡羽",
	&"p20_greed_scale": "贪潮铜秤",
}

var _pact_buttons: Array[Button] = []
var _ban_buttons: Array[Button] = []
var _assist_buttons: Array[Button] = []
var _candle_anim_t: float = 0.0
var _candle_frame: int = 0

@onready var _heat_chip: Label = $CenterBox/DrawerPanel/RootVBox/HeaderRow/HeatChip
@onready var _mult_chip: Label = $CenterBox/DrawerPanel/RootVBox/HeaderRow/MultChip
@onready var _pact_grid: GridContainer = $CenterBox/DrawerPanel/RootVBox/PactGrid
@onready var _pact_desc: Label = $CenterBox/DrawerPanel/RootVBox/PactDescLabel
@onready var _ban_row: HBoxContainer = $CenterBox/DrawerPanel/RootVBox/BanRow
@onready var _assist_row: HBoxContainer = $CenterBox/DrawerPanel/RootVBox/AssistRow
@onready var _assist_info: Label = $CenterBox/DrawerPanel/RootVBox/AssistInfoLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_static_slots()
	if get_tree().current_scene != self:
		visible = false
	else:
		open_drawer()


func _process(delta: float) -> void:
	if not visible:
		return
	_candle_anim_t += delta
	if _candle_anim_t >= 0.28:
		_candle_anim_t = fmod(_candle_anim_t, 0.28)
		_candle_frame = 1 - _candle_frame
		_refresh_candle_flame_frames()


func _collect_static_slots() -> void:
	_pact_buttons.clear()
	if _pact_grid != null:
		for i: int in range(_pact_grid.get_child_count()):
			var btn: Button = _pact_grid.get_child(i) as Button
			if btn != null:
				btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				btn.expand_icon = true
				_pact_buttons.append(btn)
				var captured: int = i
				if not btn.pressed.is_connected(_on_pact_slot_pressed):
					btn.pressed.connect(_on_pact_slot_pressed.bind(captured))
				if not btn.mouse_entered.is_connected(_on_pact_slot_inspected):
					btn.mouse_entered.connect(_on_pact_slot_inspected.bind(captured))
				if not btn.focus_entered.is_connected(_on_pact_slot_inspected):
					btn.focus_entered.connect(_on_pact_slot_inspected.bind(captured))
	_ban_buttons.clear()
	if _ban_row != null:
		for i: int in range(_ban_row.get_child_count()):
			var bbtn: Button = _ban_row.get_child(i) as Button
			if bbtn != null:
				bbtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_ban_buttons.append(bbtn)
				var captured_b: int = i
				if not bbtn.pressed.is_connected(_on_ban_slot_pressed):
					bbtn.pressed.connect(_on_ban_slot_pressed.bind(captured_b))
	_assist_buttons.clear()
	if _assist_row != null:
		for i: int in range(_assist_row.get_child_count()):
			var abtn: Button = _assist_row.get_child(i) as Button
			if abtn != null:
				abtn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_assist_buttons.append(abtn)
				var captured_a: int = i
				if not abtn.pressed.is_connected(_on_assist_slot_pressed):
					abtn.pressed.connect(_on_assist_slot_pressed.bind(captured_a))


static func resolve_upgrade_display_name(uid: StringName) -> String:
	var w: WeaponData = ContentRegistry.get_weapon(uid)
	if w != null and not w.display_name.is_empty():
		return w.display_name
	var p: WickData = ContentRegistry.get_wick(uid)
	if p != null and not p.display_name.is_empty():
		return p.display_name
	if FALLBACK_UPGRADE_NAMES.has(uid):
		return str(FALLBACK_UPGRADE_NAMES[uid])
	return "秘印武装"


static func resolve_upgrade_icon(uid: StringName) -> Texture2D:
	var w: WeaponData = ContentRegistry.get_weapon(uid)
	if w != null and w.icon != null:
		return w.icon
	var p: WickData = ContentRegistry.get_wick(uid)
	if p != null and p.icon != null:
		return p.icon
	return TEX_BLACK_WAX_SEAL


func open_drawer() -> void:
	refresh_view()
	visible = true
	FocusLoopHelper.wire_overlay_tree(self, 4, true)


func get_pact_button_count() -> int:
	return _pact_buttons.size()


func get_ban_button_count() -> int:
	return _ban_buttons.size()


func get_assist_button_count() -> int:
	return _assist_buttons.size()


func _refresh_candle_flame_frames() -> void:
	var active_pacts: Array[StringName] = EndgameDirector.get_active_pact_ids()
	var lit_tex: Texture2D = TEX_CANDLE_LIT_F0 if _candle_frame == 0 else TEX_CANDLE_LIT_F1
	for i: int in range(mini(_pact_buttons.size(), EndgameDirector.NIGHT_PACTS.size())):
		var p: Dictionary = EndgameDirector.NIGHT_PACTS[i]
		var pid: StringName = p["id"] as StringName
		if active_pacts.has(pid):
			_pact_buttons[i].icon = lit_tex


func refresh_view() -> void:
	var pacts_unlocked: bool = EndgameDirector.are_night_pacts_unlocked()
	var active_pacts: Array[StringName] = EndgameDirector.get_active_pact_ids()
	var pact_mods: Dictionary = EndgameDirector.get_active_pact_modifiers()
	if _heat_chip != null:
		_heat_chip.text = "热度 %02d" % int(pact_mods.get("heat", 0))
	if _mult_chip != null:
		_mult_chip.text = "×%.2f" % float(pact_mods.get("core_reward_mult", 1.0))

	var lit_tex: Texture2D = TEX_CANDLE_LIT_F0 if _candle_frame == 0 else TEX_CANDLE_LIT_F1
	for i: int in range(_pact_buttons.size()):
		var btn: Button = _pact_buttons[i]
		if i < EndgameDirector.NIGHT_PACTS.size():
			var p: Dictionary = EndgameDirector.NIGHT_PACTS[i]
			var pid: StringName = p["id"] as StringName
			var is_on: bool = active_pacts.has(pid)
			btn.disabled = not pacts_unlocked
			btn.icon = lit_tex if is_on else TEX_CANDLE_OFF
			btn.text = "%02d %s (+%d)" % [
				i + 1,
				str(p.get("name", "")).left(5),
				int(p.get("heat", 1)),
			]
			btn.modulate = Color(1.0, 0.90, 0.64, 1.0) if is_on else Color(0.84, 0.88, 0.94, 0.90)

	var ban_cap: int = GameState.get_ban_slot_capacity()
	var banned: Array[StringName] = GameState.get_banned_upgrade_ids()
	for i: int in range(_ban_buttons.size()):
		var bbtn: Button = _ban_buttons[i]
		if i >= ban_cap:
			bbtn.disabled = true
			bbtn.icon = null
			bbtn.text = "封星蜡槽 %d（未解锁）" % (i + 1)
		elif i < banned.size():
			var uid: StringName = banned[i]
			var cn_name: String = resolve_upgrade_display_name(uid)
			bbtn.disabled = false
			bbtn.icon = TEX_BLACK_WAX_SEAL
			bbtn.text = "已封星：%s（点击解封）" % cn_name
		else:
			bbtn.disabled = false
			bbtn.icon = null
			bbtn.text = "封星蜡槽 %d（点击封锁武装/被动）" % (i + 1)

	var lead_cid: StringName = GameState.get_active_character_id()
	var sel_aid: StringName = GameState.get_selected_assist_id()
	for i: int in range(mini(_assist_buttons.size(), AssistDirector.PLAYABLE_COMPANIONS.size())):
		var cid: StringName = AssistDirector.PLAYABLE_COMPANIONS[i]
		var abtn: Button = _assist_buttons[i]
		var unlocked: bool = GameState.is_character_unlocked(cid)
		var is_lead: bool = (cid == lead_cid)
		var is_sel: bool = (cid == sel_aid)
		var lv: int = AssistDirector.get_bond_level(cid)
		var prof: Dictionary = StoryDirector.get_npc_profile(String(cid))
		abtn.icon = ASSIST_ICONS.get(cid) as Texture2D
		abtn.disabled = (not unlocked) or is_lead
		abtn.text = "%s\n%s" % [
			str(prof.get("name", String(cid))),
			"主控" if is_lead else ("★副手 Lv.%d" % lv if is_sel else ("Lv.%d" % lv if unlocked else "未解锁")),
		]

	if _assist_info != null:
		if sel_aid == &"":
			_assist_info.text = "副手助战（F / RB）：未编队（点击已解锁同伴任命副手）"
		else:
			var spec: Dictionary = AssistDirector.get_assist_spec(sel_aid)
			var lv: int = AssistDirector.get_bond_level(sel_aid)
			_assist_info.text = "副手【%s】Lv.%d · 助战技：%s · Lv.2 光环：%s" % [
				str(StoryDirector.get_npc_profile(String(sel_aid)).get("name", String(sel_aid))),
				lv,
				str(spec.get("name", "")),
				str(spec.get("lv2_aura_desc", "")),
			]


func _on_pact_slot_inspected(idx: int) -> void:
	if idx < 0 or idx >= EndgameDirector.NIGHT_PACTS.size() or _pact_desc == null:
		return
	var p: Dictionary = EndgameDirector.NIGHT_PACTS[idx]
	var active_pacts: Array[StringName] = EndgameDirector.get_active_pact_ids()
	var state_str: String = "【紫焰已燃】" if active_pacts.has(p["id"] as StringName) else "【未点燃】"
	_pact_desc.text = "#%02d %s %s（+%d 热度）：%s" % [
		idx + 1,
		str(p.get("name", "")),
		state_str,
		int(p.get("heat", 1)),
		str(p.get("desc", "")),
	]


func _on_pact_slot_pressed(idx: int) -> void:
	if idx < 0 or idx >= EndgameDirector.NIGHT_PACTS.size():
		return
	var p: Dictionary = EndgameDirector.NIGHT_PACTS[idx]
	var pid: StringName = p["id"] as StringName
	EndgameDirector.toggle_night_pact(pid)
	_on_pact_slot_inspected(idx)
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -6.0)
	refresh_view()
	loadout_changed.emit()


func _on_ban_slot_pressed(slot_idx: int) -> void:
	var banned: Array[StringName] = GameState.get_banned_upgrade_ids()
	if slot_idx < banned.size():
		GameState.toggle_banned_upgrade(banned[slot_idx])
	else:
		for cand: StringName in BAN_CANDIDATE_IDS:
			if not banned.has(cand) and GameState.can_ban_upgrade(cand):
				GameState.toggle_banned_upgrade(cand)
				break
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	refresh_view()
	loadout_changed.emit()


func _on_assist_slot_pressed(idx: int) -> void:
	if idx < 0 or idx >= AssistDirector.PLAYABLE_COMPANIONS.size():
		return
	var cid: StringName = AssistDirector.PLAYABLE_COMPANIONS[idx]
	if GameState.get_selected_assist_id() == cid:
		GameState.set_selected_assist_id(&"")
	else:
		GameState.set_selected_assist_id(cid)
	GameState.save_meta_profile()
	AudioManager.play_sfx_named("card_confirm", "SFX_UI", 0.03, -5.0)
	refresh_view()
	loadout_changed.emit()


func _on_close_pressed() -> void:
	AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.03, -6.0)
	visible = false
	close_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
