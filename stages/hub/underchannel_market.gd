extends Control
## H5 Underchannel Salvage Market ("港底暗渠旧货场") — Connected Hub Scene.
## Iron ladder -> H2 PortNoctisTown. Real physical stations (Moya Intel Desk,
## 24-Pact Altar, Paper Blueprint Stall) + unified Brass-Starlight HUD + Quest Spine.

const TOWN_SCENE: String = "res://stages/hub/port_noctis_harbor.tscn"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const HUB_ID: String = "h5_underchannel_market"
const ROOM_WIDTH_PX: int = 1280
const ROOM_HEIGHT_PX: int = 720

var _is_departing: bool = false
var _active_dialogue_npc: HubNpc = null
var _active_overlay: Control = null
var _drip_timer: float = 2.2
var _ambient_rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _hub_world: Node2D = $WorldViewportContainer/WorldSubViewport/HubWorld
@onready var _player: PlayerController = $WorldViewportContainer/WorldSubViewport/HubWorld/Player
@onready var _npc_roster: HubNpcSpawner = $WorldViewportContainer/WorldSubViewport/HubWorld/HubNpcRoster
@onready var _profile_hud: HubProfileHud = $CrispUILayer/HubProfileHud
@onready var _guide_hud: HubGuideHud = $CrispUILayer/HubGuideHud
@onready var _back_menu_btn: Button = $CrispUILayer/BackMenuBtn
@onready var _arrival_banner: AreaArrivalBanner = $CrispUILayer/AreaArrivalBanner
@onready var _rank_tooltip: PixelTooltip = $CrispUILayer/PixelTooltip
@onready var _pact_drawer: PactBanDrawer = $CrispUILayer/PactBanDrawer
@onready var _dialogue_overlay: TavernDialogueOverlay = $CrispUILayer/DialogueOverlay
@onready var _satchel_overlay: BeltSatchelOverlay = $CrispUILayer/BeltSatchelOverlay
@onready var _transition_fade: ColorRect = $CrispUILayer/TransitionFade


func _ready() -> void:
	_ambient_rng.seed = 5055
	if _player != null:
		_player.apply_hub_mode(true)
		_sync_active_character()
		var spawn_m: Marker2D = _hub_world.get_node_or_null("SpawnAnchors/from_harbor") as Marker2D
		var fallback_pos: Vector2 = spawn_m.position if spawn_m != null else Vector2(174.0, 480.0)
		var arrival_facing: StringName = GameState.consume_pending_spawn_facing()
		var eff_f: StringName = arrival_facing if arrival_facing != &"" else &"east"
		_player.position = SeamlessPortal.resolve_dynamic_arrival_for_scene(
			_hub_world, &"underchannel_to_harbor", eff_f, fallback_pos
		)
		_player.set_facing_cardinal_name(eff_f)
		_player.set_camera_limits(0, 0, ROOM_WIDTH_PX, ROOM_HEIGHT_PX)
	var portals_root: Node = _hub_world.get_node_or_null("Portals")
	if portals_root != null:
		for ch: Node in portals_root.get_children():
			if ch is SeamlessPortal:
				var sp: SeamlessPortal = ch as SeamlessPortal
				if not sp.portal_triggered.is_connected(_on_portal_triggered):
					sp.portal_triggered.connect(_on_portal_triggered)
	if _npc_roster != null:
		_npc_roster.hub_id = HUB_ID
		_npc_roster.refresh_roster()
	if _profile_hud != null and _rank_tooltip != null:
		_profile_hud.bind_tooltip(_rank_tooltip)
	if _guide_hud != null and _rank_tooltip != null:
		_guide_hud.bind_tooltip(_rank_tooltip)
	if _dialogue_overlay != null and not _dialogue_overlay.close_pressed.is_connected(_on_overlay_closed):
		_dialogue_overlay.close_pressed.connect(_on_overlay_closed)
	if _pact_drawer != null and not _pact_drawer.close_pressed.is_connected(_on_overlay_closed):
		_pact_drawer.close_pressed.connect(_on_overlay_closed)
	if _back_menu_btn != null and not _back_menu_btn.pressed.is_connected(_on_back_menu_pressed):
		_back_menu_btn.pressed.connect(_on_back_menu_pressed)
	_on_overlay_closed()
	# Mark H5 Underchannel visited so North Pier Expedition Night-Pact Bronze Stele activates synchronously!
	var was_visited: bool = bool(GameState.meta.get("underchannel_visited", false))
	GameState.meta["underchannel_visited"] = true
	var vz_raw: Variant = GameState.meta.get("visited_harbor_zones", [])
	var vz: Array = (vz_raw as Array).duplicate() if typeof(vz_raw) == TYPE_ARRAY else []
	if not vz.has("H5"):
		vz.append("H5")
		GameState.meta["visited_harbor_zones"] = vz
	if not was_visited:
		GameState.save_meta_profile()
		EventBus.meta_profile_changed.emit()
	StoryDirector.emit_event(&"hub_entered", {"hub_id": HUB_ID})
	_refresh_hud_status()
	AudioManager.play_bgm_named("underchannel", -5.0, 1.0)
	if _transition_fade != null:
		_transition_fade.visible = false
	if _arrival_banner != null and not GameState.curtain_controls_reveal:
		call_deferred("_play_arrival_banner")


func _process(delta: float) -> void:
	## Subtle subterranean canal dripping water acoustic cadence (anti-fatigue low volume).
	_drip_timer -= delta
	if _drip_timer <= 0.0:
		_drip_timer = _ambient_rng.randf_range(3.2, 6.4)
		AudioManager.play_sfx_named("water_step", "SFX_ENV", 0.14, -14.0)


func on_room_curtain_revealed() -> void:
	_play_arrival_banner()


func _close_all_overlays() -> void:
	_on_overlay_closed()


func _on_portal_triggered(
	_portal_id: StringName,
	_target_scene: String,
	_spawn_tag: StringName,
	_actor: Node = null
) -> void:
	_return_to_town()


func _play_arrival_banner() -> void:
	if not is_inside_tree() or _is_departing or _active_overlay != null or _arrival_banner == null:
		return
	_arrival_banner.play_arrival("港 底 暗 渠 旧 货 场", "U N D E R C H A N N E L   M A R K E T")


func _sync_active_character() -> void:
	if _player == null:
		return
	var reg_c: CharacterData = ContentRegistry.get_character(GameState.get_active_character_id())
	if reg_c != null and _player.character_data != reg_c:
		_player.character_data = reg_c
		_player.reload_meta_stats()


func _refresh_hud_status() -> void:
	if _profile_hud != null:
		_profile_hud.refresh_from_game_state()
	var obj: Dictionary = HubQuestDirector.get_hub_objective(HUB_ID)
	if _guide_hud != null:
		_guide_hud.refresh_guide(HUB_ID)
	if _npc_roster != null:
		var pending_ids: Array[String] = obj.get("pending_npc_ids", []) as Array[String]
		var primary: Dictionary = QuestLedger.get_primary_entry(HUB_ID)
		_npc_roster.refresh_quest_markers(pending_ids, str(obj.get("target_npc_id", "")), str(primary.get("turn_in_npc_id", "")))
	var target_zone: StringName = obj.get("target_zone_id", &"") as StringName
	var badge: String = "!" if str(obj.get("step_id", "")).begins_with("pending_dialogue:") else "★"
	HubQuestDirector.apply_hub_quest_beacons(_hub_world, target_zone, badge)


func _unhandled_input(event: InputEvent) -> void:
	if _is_departing:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _active_overlay != null:
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			_on_overlay_closed()
		elif _satchel_overlay != null and _satchel_overlay.is_satchel_open():
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			_satchel_overlay.close_satchel()
		# ESC in Hub strictly closes active overlays/satchel; NEVER exits to main menu!
		return
	if event.is_action_pressed(&"toggle_satchel") and _satchel_overlay != null and _active_overlay == null:
		_satchel_overlay.toggle_satchel()
		get_viewport().set_input_as_handled()


func _on_roster_npc_interacted(npc_data: Dictionary, npc_node: HubNpc) -> void:
	if _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var payload: Dictionary = HubNpc.build_dialogue_payload(npc_data, HUB_ID)
	_dialogue_overlay.show_entry(
		str(payload.get("speaker", "")),
		str(payload.get("text", "")),
		payload.get("portrait", null) as Texture2D,
		false,
		str(payload.get("title", ""))
	)
	_open_overlay(_dialogue_overlay)
	if npc_node != null and _player != null:
		npc_node.begin_dialogue(_player.global_position)
		_active_dialogue_npc = npc_node


func _on_moya_intel_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var fc_id: String = str(GameState.meta.get("tonight_forecast_id", "calm_ebbtide"))
	var spec: Dictionary = ForecastDirector.get_forecast_by_id(fc_id)
	var fc_name: String = str(spec.get("name", fc_id))
	var fc_desc: String = str(spec.get("desc", "海面平稳，适合探索与带回星核。"))
	var peek: String = ""
	if OutpostDirector.get_level(&"h8_starwatch_spire") >= 1:
		var next_fc: Dictionary = ForecastDirector.peek_next_night_forecast()
		peek = "\n明夜预报：「%s」" % str(next_fc.get("name", ""))
	var msg: String = "【墨鸦潮汐情报桌】\n今夜夜况：「%s」\n%s%s" % [fc_name, fc_desc, peek]
	_dialogue_overlay.show_entry("墨鸦", msg, HubNpc.resolve_portrait("queen_moya"), false, "港底暗渠旧货女王 · 情报桌")
	_open_overlay(_dialogue_overlay)


func _on_pact_altar_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _pact_drawer == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_pact_drawer.open_drawer()
	_open_overlay(_pact_drawer)


func _on_paper_blueprints_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var msg: String = (
		"【无核纸谱摊】\n"
		+ "暗渠只流转旧派纸面抄本与双刃符文残页；\n"
		+ "真要把固态星核切磨成随身器物，全港只有落星酒馆吧台后那位老锚手艺够稳。"
	)
	_dialogue_overlay.show_entry("叶纸", msg, HubNpc.resolve_portrait("bm_scribe_ye"), false, "暗渠无核残谱抄录匠")
	_open_overlay(_dialogue_overlay)


func _on_return_exit_interacted(_zone_id: StringName, _actor: Node) -> void:
	_return_to_town()


func _open_overlay(ov: Control) -> void:
	_on_overlay_closed()
	_active_overlay = ov
	_active_overlay.visible = true
	_set_corner_hud_visible(false)
	if _player != null:
		_player.movement_locked = true


func _on_overlay_closed() -> void:
	if _active_dialogue_npc != null and is_instance_valid(_active_dialogue_npc):
		_active_dialogue_npc.end_dialogue()
	_active_dialogue_npc = null
	if _pact_drawer != null:
		_pact_drawer.visible = false
	if _dialogue_overlay != null:
		_dialogue_overlay.visible = false
	_active_overlay = null
	_set_corner_hud_visible(not _is_departing)
	if _player != null:
		_player.movement_locked = false
	_refresh_hud_status()


func _set_corner_hud_visible(show_hud: bool) -> void:
	if _profile_hud != null:
		_profile_hud.visible = show_hud
	if _guide_hud != null:
		_guide_hud.visible = show_hud
	if _back_menu_btn != null:
		_back_menu_btn.visible = show_hud
	if not show_hud and _arrival_banner != null:
		_arrival_banner.cancel_immediate()


func _return_to_town() -> void:
	if _is_departing:
		return
	_is_departing = true
	_on_overlay_closed()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	GameState.pending_town_spawn_tag = &"from_underchannel"
	GameState.transition_to_scene_adaptive(TOWN_SCENE, &"", 0.24, 0.28)


func _on_back_menu_pressed() -> void:
	if _is_departing:
		return
	_is_departing = true
	_on_overlay_closed()
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.transition_to_scene_adaptive(MAIN_MENU_SCENE, &"", 0.34, 0.36)


func get_hub_id() -> String:
	return HUB_ID


func get_npc_roster() -> HubNpcSpawner:
	return _npc_roster
