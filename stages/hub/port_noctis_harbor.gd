class_name PortNoctisHarbor
extends Control
## Unified Seamless Outdoor Port Noctis Harbor (2560 x 1664, 80 x 52 tiles · Overhaul V2.1).
## Combines all 6 outdoor harbor zones (Z1 Tavern Courtyard, Z2 East Bazaar & Workshop,
## Z3 NW High Cliff Sanctum Terrace, Z4 North Defense Gate & Outer Pier, Z5 South Seawall
## & Pettable Cat "煤球", Z6 East Seawall Underchannel Grate) into one zero-loading world.
## Lighting: ZERO CanvasModulate; single-pass dynamic_night_light.gdshader (12 frustum lights)
## + <=4 static Hero PointLight2D (shadow_enabled=false). ZERO non-integer dynamic scaling!

const RUN_SCENE: String = "res://game/run.tscn"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const MAX_SHADER_LIGHTS: int = 12

var _active_dialogue_npc: HubNpc = null
var _active_overlay: Control = null
var _is_departing: bool = false
var _anim_time: float = 0.0
var _cat_heart_timer: float = 0.0
var _skiff_base_y: float = 128.0
var _south_boat_base_y: float = 1528.0
var _deep_shadow_triggered: bool = false
# Unified outdoor Port Noctis Harbor theme across Z1-Z6 (zero jarring track jumps outdoors;
# dedicated indoor themes play strictly upon crossing interior portals H1/H9/H5).
const HARBOR_ZONE_BGM: Dictionary = {
	"Z1": "town",
	"Z2": "town",
	"Z3": "town",
	"Z4": "town",
	"Z5": "town",
	"Z6": "town",
}

var _current_zone_id: String = "Z1"
var _lamp_world_positions: Array[Vector2] = []

@warning_ignore("unused_private_class_variable")
@onready var _world_viewport: SubViewport = $WorldViewportContainer/WorldSubViewport
@onready var _harbor_root: Node2D = $WorldViewportContainer/WorldSubViewport/PortNoctisHarbor
@onready var _camera_bounds: ReferenceRect = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/CameraBounds
)
@onready var _ysort: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld
)
@onready var _spawn_anchors: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/PlayerSpawnAnchors
)
@onready var _npc_roster: HubNpcSpawner = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/HubNpcPool
)
@onready var _player: PlayerController = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/PlayerMount/Player
)
@onready var _light_rect: ColorRect = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/DynamicLightLayer/DynamicLightOverlay
)
@warning_ignore("unused_private_class_variable")
@onready var _world_light_ctrl: WorldLighting3DController = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLighting3DController
)
@onready var _skiff_node: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/HarborSkiff
)
@onready var _south_boat_node: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/SouthMooredBoat
)
@warning_ignore("unused_private_class_variable")
@onready var _cat_node: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/BlackCatMeiqiu
)
@onready var _cat_heart: Sprite2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/BlackCatMeiqiu/HeartSprite
)
@onready var _sanctum_seal_strip: Sprite2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/SanctumBountyStele/SealStripSprite
)
@onready var _pier_pact_stele: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/PierPactStele
)
@onready var _deep_shadow_area: Area2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/DeepSeaShadowHook
)
@onready var _deep_shadow_visual: ColorRect = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/DeepSeaShadowHook/ShadowSilhouette
)
@onready var _faction_props_root: Node2D = (
	$WorldViewportContainer/WorldSubViewport/PortNoctisHarbor/WorldLayers/YSortWorld/InteractiveProps/FactionEvolutionProps
)

# Crisp 1280x720 UI Layer
@onready var _profile_hud: HubProfileHud = $CrispUILayer/HubProfileHud
@onready var _guide_hud: HubGuideHud = $CrispUILayer/HubGuideHud
@onready var _back_menu_btn: Button = $CrispUILayer/BackMenuBtn
@onready var _rank_tooltip: PixelTooltip = $CrispUILayer/PixelTooltip
@onready var _arrival_banner: AreaArrivalBanner = $CrispUILayer/AreaArrivalBanner
@warning_ignore("unused_private_class_variable")
@onready var _satchel_overlay: BeltSatchelOverlay = $CrispUILayer/BeltSatchelOverlay
@onready var _dialogue_overlay: TavernDialogueOverlay = $CrispUILayer/DialogueOverlay
@onready var _bounty_overlay: TavernBountyOverlay = $CrispUILayer/BountyOverlay
@onready var _gate_overlay: TavernGateOverlay = $CrispUILayer/GateOverlay
@onready var _world_map_overlay: WorldMapOverlay = $CrispUILayer/WorldMapOverlay
@onready var _faction_bounty_overlay: FactionBountyOverlay = $CrispUILayer/FactionBountyOverlay
@onready var _pact_ban_drawer: PactBanDrawer = $CrispUILayer/PactBanDrawer
@onready var _transition_fade: ColorRect = $CrispUILayer/TransitionFade

var _pending_curtain_arrival: bool = false


func _ready() -> void:
	GameState.meta["last_hub_id"] = "port_noctis_harbor"
	_record_zone_visited("Z1")
	_player.apply_hub_mode(true)
	_sync_active_character_to_player()

	var spawn_tag: StringName = GameState.consume_pending_town_spawn_tag()
	if spawn_tag == &"":
		spawn_tag = GameState.consume_pending_harbor_spawn_tag()
	var arrival_facing: StringName = GameState.consume_pending_spawn_facing()
	_place_player_at_spawn_anchor(spawn_tag, arrival_facing)
	if arrival_facing != &"":
		_player.set_facing_cardinal_name(arrival_facing)
	elif spawn_tag == &"from_underchannel":
		_player.set_facing_cardinal_name(&"west")
	else:
		_player.set_facing_cardinal_name(&"south")

	var bounds_w: int = int(_camera_bounds.size.x) if _camera_bounds != null else 2560
	var bounds_h: int = int(_camera_bounds.size.y) if _camera_bounds != null else 1664
	_player.set_camera_limits(0, 0, bounds_w, bounds_h)

	if _skiff_node != null:
		_skiff_base_y = _skiff_node.position.y
	if _south_boat_node != null:
		_south_boat_base_y = _south_boat_node.position.y
	if _cat_heart != null:
		_cat_heart.visible = false
	if _deep_shadow_visual != null:
		_deep_shadow_visual.visible = false

	_collect_streetlamp_positions()
	_wire_portals_and_props()
	_wire_overlays()
	_refresh_world_state_props()
	_refresh_quest_and_beacons()

	StoryDirector.emit_event(&"hub_entered", {"hub_id": "port_noctis_harbor"})
	_update_current_harbor_zone(true)
	if _back_menu_btn != null and not _back_menu_btn.pressed.is_connected(_on_back_menu_pressed):
		_back_menu_btn.pressed.connect(_on_back_menu_pressed)
	if _rank_tooltip != null:
		_rank_tooltip.visible = false
	if GameState.curtain_controls_reveal:
		_pending_curtain_arrival = true
		if _arrival_banner != null:
			_arrival_banner.visible = false
	elif _arrival_banner != null:
		_arrival_banner.play_arrival("无日港", "PORT NOCTIS HARBOR")

	if _transition_fade != null:
		_transition_fade.visible = true
		_transition_fade.modulate.a = 1.0
		var tw: Tween = create_tween()
		tw.tween_property(_transition_fade, "modulate:a", 0.0, 0.24)
		tw.tween_callback(func() -> void: _transition_fade.visible = false)


func _place_player_at_spawn_anchor(spawn_tag: StringName, arrival_facing: StringName = &"") -> void:
	var target_name: String = String(spawn_tag)
	if target_name.is_empty() or target_name == "from_town":
		target_name = "from_tavern"
	elif target_name == "from_star_disk":
		target_name = "star_disk_dock"
	var fallback_pos: Vector2 = Vector2(1064.0, 1032.0)
	if _spawn_anchors != null:
		var marker: Marker2D = _spawn_anchors.get_node_or_null(target_name) as Marker2D
		if marker == null:
			marker = _spawn_anchors.get_node_or_null("from_tavern") as Marker2D
		if marker != null:
			fallback_pos = marker.position
	# Dynamic arrow-relative arrival: read live return portal arrow position and step 1 body-step forward!
	var return_portal_id: StringName = &""
	var eff_facing: StringName = arrival_facing
	if target_name == "from_tavern":
		return_portal_id = &"harbor_to_tavern"
		if eff_facing == &"":
			eff_facing = &"south"
	elif target_name == "from_underchannel":
		return_portal_id = &"harbor_to_underchannel"
		if eff_facing == &"":
			eff_facing = &"west"
	if return_portal_id != &"":
		_player.position = SeamlessPortal.resolve_dynamic_arrival_for_scene(
			_harbor_root, return_portal_id, eff_facing, fallback_pos
		)
	else:
		_player.position = fallback_pos


func _sync_active_character_to_player() -> void:
	if _player == null:
		return
	var cid: StringName = GameState.get_active_character_id()
	var cdata: CharacterData = ContentRegistry.get_character(cid)
	if cdata != null and _player.character_data != cdata:
		_player.character_data = cdata
		if _player.has_method("reload_meta_stats"):
			_player.reload_meta_stats()


func on_room_curtain_revealed() -> void:
	_on_curtain_reveal_finished()


func _collect_streetlamp_positions() -> void:
	_lamp_world_positions.clear()
	var props_root: Node = _ysort.get_node_or_null("InteractiveProps")
	if props_root != null:
		for ch: Node in props_root.get_children():
			if ch is Node2D and str(ch.name).begins_with("Streetlamp"):
				_lamp_world_positions.append((ch as Node2D).global_position + Vector2(0.0, -72.0))


func _wire_portals_and_props() -> void:
	var portals_root: Node = _harbor_root.get_node_or_null("Portals")
	if portals_root != null:
		for ch: Node in portals_root.get_children():
			if ch is SeamlessPortal:
				var sp: SeamlessPortal = ch as SeamlessPortal
				if not sp.portal_triggered.is_connected(_on_portal_triggered):
					sp.portal_triggered.connect(_on_portal_triggered)

	if _deep_shadow_area != null:
		if not _deep_shadow_area.body_entered.is_connected(_on_deep_shadow_body_entered):
			_deep_shadow_area.body_entered.connect(_on_deep_shadow_body_entered)

	var props_root: Node = _ysort.get_node_or_null("InteractiveProps")
	if props_root != null:
		_connect_zone(props_root, "BlackCatMeiqiu/CatInteract", _on_cat_interacted)
		_connect_zone(props_root, "HarborSkiff/EmbarkInteract", _on_embark_skiff_interacted)
		_connect_zone(props_root, "PierPactStele/PactSteleInteract", _on_pier_pact_stele_interacted)
		_connect_zone(props_root, "SanctumBountyStele/SanctumSteleInteract", _on_sanctum_stele_interacted)
		_connect_zone(props_root, "WorkshopInteract", _on_workshop_interacted)
		_connect_zone(props_root, "CourtyardNoticeBoard/NoticeInteract", _on_courtyard_notice_interacted)

	if _npc_roster != null:
		if not _npc_roster.npc_interacted.is_connected(_on_hub_npc_interacted):
			_npc_roster.npc_interacted.connect(_on_hub_npc_interacted)


func _connect_zone(parent: Node, rel_path: String, cb: Callable) -> void:
	var iz: InteractableZone = parent.get_node_or_null(rel_path) as InteractableZone
	if iz != null and not iz.interacted.is_connected(cb):
		iz.interacted.connect(cb)


func _wire_overlays() -> void:
	if _dialogue_overlay != null:
		_dialogue_overlay.close_pressed.connect(_on_close_overlay_pressed)
	if _bounty_overlay != null:
		_bounty_overlay.close_pressed.connect(_on_close_overlay_pressed)
	if _gate_overlay != null:
		_gate_overlay.close_pressed.connect(_on_close_overlay_pressed)
		_gate_overlay.region_selected.connect(_on_gate_region_selected)
		_gate_overlay.difficulty_selected.connect(_on_gate_difficulty_selected)
		_gate_overlay.depart_pressed.connect(_on_gate_depart_pressed)
	if _world_map_overlay != null:
		_world_map_overlay.close_pressed.connect(_on_close_overlay_pressed)
		_world_map_overlay.hub_travel_requested.connect(_on_star_disk_travel_requested)
	if _guide_hud != null:
		if _rank_tooltip != null:
			_guide_hud.bind_tooltip(_rank_tooltip)
		if not _guide_hud.map_open_requested.is_connected(_on_guide_map_open_requested):
			_guide_hud.map_open_requested.connect(_on_guide_map_open_requested)
	if _faction_bounty_overlay != null:
		_faction_bounty_overlay.close_pressed.connect(_on_close_overlay_pressed)
	if _pact_ban_drawer != null:
		_pact_ban_drawer.close_pressed.connect(_on_close_overlay_pressed)


func _process(delta: float) -> void:
	_anim_time += delta
	# Integer-rounded gentle bobbing for moored skiff & south boat (ZERO non-integer scale!)
	if _skiff_node != null:
		_skiff_node.position.y = _skiff_base_y + round(sin(_anim_time * 1.9) * 2.0)
	if _south_boat_node != null:
		_south_boat_node.position.y = _south_boat_base_y + round(sin(_anim_time * 1.6 + 1.1) * 2.0)
	if _cat_heart_timer > 0.0:
		_cat_heart_timer = maxf(0.0, _cat_heart_timer - delta)
		if _cat_heart != null:
			_cat_heart.position.y = -28.0 - round((1.2 - _cat_heart_timer) * 14.0)
			if _cat_heart_timer <= 0.0:
				_cat_heart.visible = false
	_update_current_harbor_zone()
	if _light_rect != null and _light_rect.visible:
		_update_dynamic_night_shader()


func _update_current_harbor_zone(force_bgm: bool = false) -> void:
	if _player == null:
		return
	var p: Vector2 = _player.position
	var z: String = "Z1"
	if p.y < 560.0 and p.x >= 1248.0 and p.x <= 1568.0:
		z = "Z4"
	elif p.x < 896.0 and p.y < 768.0:
		z = "Z3"
	elif p.x >= 2080.0 and p.y >= 1200.0:
		z = "Z6"
	elif p.y >= 1232.0:
		z = "Z5"
	elif p.x >= 1552.0:
		z = "Z2"
	if z != _current_zone_id or force_bgm:
		_current_zone_id = z
		_record_zone_visited(z)
		var bgm_key: String = str(HARBOR_ZONE_BGM.get(z, "tavern"))
		if force_bgm or AudioManager.get_current_bgm_key() != bgm_key:
			AudioManager.play_bgm_named(bgm_key, -4.0, 1.15)


func _record_zone_visited(zone_id: String) -> void:
	var v_raw: Variant = GameState.meta.get("visited_harbor_zones", [])
	var arr: Array = (v_raw as Array).duplicate() if typeof(v_raw) == TYPE_ARRAY else []
	if not arr.has(zone_id):
		arr.append(zone_id)
		GameState.meta["visited_harbor_zones"] = arr


func _update_dynamic_night_shader() -> void:
	if _light_rect == null or _player == null:
		return
	var mat: ShaderMaterial = _light_rect.material as ShaderMaterial
	if mat == null:
		return
	var cam: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
	var vp_size: Vector2 = Vector2(1280.0, 720.0)
	var cam_center: Vector2 = cam.get_screen_center_position() if cam != null else _player.global_position
	var cam_tl: Vector2 = cam_center - vp_size * 0.5
	var packed: PackedVector4Array = PackedVector4Array()
	var colors: PackedColorArray = PackedColorArray()

	# Light 0: Player warm personal star-lantern
	var p_uv: Vector2 = (_player.global_position + Vector2(0.0, -24.0) - cam_tl) / vp_size
	packed.append(Vector4(p_uv.x, p_uv.y, 0.16, 1.0))
	colors.append(Color(1.0, 0.88, 0.56, 1.0))

	# Up to 11 nearest in-frustum streetlamps (total 12 single-pass shader lights!)
	var pulse: float = 0.96 + 0.04 * sin(_anim_time * 3.1)
	for lp: Vector2 in _lamp_world_positions:
		if packed.size() >= MAX_SHADER_LIGHTS:
			break
		var uv: Vector2 = (lp - cam_tl) / vp_size
		if uv.x < -0.22 or uv.x > 1.22 or uv.y < -0.22 or uv.y > 1.22:
			continue
		packed.append(Vector4(uv.x, uv.y, 0.145 * pulse, 0.92))
		colors.append(Color(1.0, 0.80, 0.42, 1.0))

	mat.set_shader_parameter("light_count", packed.size())
	mat.set_shader_parameter("lights", packed)
	mat.set_shader_parameter("light_colors", colors)


func _refresh_world_state_props() -> void:
	# High-tier Sanctum Council wax seal: intact on Night 1, removed once Rank <= 2 or Haishi defeated
	var high_council_open: bool = (
		GameState.get_bounty_rank() <= 2 or bool(GameState.meta.get("haishi_defeated", false))
	)
	if _sanctum_seal_strip != null:
		_sanctum_seal_strip.visible = not high_council_open

	# Pier Expedition Night-Pact Bronze Stele: activates once player has visited H5 Underchannel
	var visited_h5: bool = (
		bool(GameState.meta.get("underchannel_visited", false))
		or (GameState.meta.get("visited_harbor_zones", []) as Array).has("H5")
		or FactionDirector.get_reputation(&"black_market") >= 60
		or EndgameDirector.are_night_pacts_unlocked()
	)
	if _pier_pact_stele != null:
		_pier_pact_stele.modulate = Color.WHITE if visited_h5 else Color(0.55, 0.58, 0.65, 0.82)

	# Full 6-Faction (+25 Trusted / +60 Allied) visible harbor evolution across Z1..Z6
	if _faction_props_root != null:
		var rep_rules: Dictionary = {
			"StarfallTrustedBanner": FactionDirector.get_reputation(&"starfall") >= 25,
			"StarfallAlliedLanterns": FactionDirector.get_reputation(&"starfall") >= 60,
			"CouncilTrustedPennants": FactionDirector.get_reputation(&"council") >= 25,
			"CouncilAlliedTorches": FactionDirector.get_reputation(&"council") >= 60,
			"OldSchoolsTrustedWheel": FactionDirector.get_reputation(&"old_schools") >= 25,
			"OldSchoolsAlliedPrism": FactionDirector.get_reputation(&"old_schools") >= 60,
			"ExpeditionTrustedShrine": FactionDirector.get_reputation(&"expedition_kin") >= 25,
			"ExpeditionAlliedBeacon": FactionDirector.get_reputation(&"expedition_kin") >= 60,
			"GuildTrustedLanterns": FactionDirector.get_reputation(&"harbor_guild") >= 25,
			"GuildAlliedCargo": FactionDirector.get_reputation(&"harbor_guild") >= 60,
			"BlackMarketTrustedMarks": FactionDirector.get_reputation(&"black_market") >= 25,
			"BlackMarketAlliedLantern": FactionDirector.get_reputation(&"black_market") >= 60,
			# Legacy alias nodes kept compatible
			"WatchersBanner": FactionDirector.get_reputation(&"starfall") >= 25,
			"FishermenTrustedLanterns": FactionDirector.get_reputation(&"harbor_guild") >= 25,
			"WorkshopStarWheel": FactionDirector.get_reputation(&"old_schools") >= 25,
		}
		for node_name: String in rep_rules.keys():
			var n: Node2D = _faction_props_root.get_node_or_null(node_name) as Node2D
			if n != null:
				n.visible = bool(rep_rules[node_name])


func _refresh_quest_and_beacons() -> void:
	var obj: Dictionary = HubQuestDirector.get_hub_objective("port_noctis_harbor")
	var primary: Dictionary = QuestLedger.get_primary_entry("port_noctis_harbor")
	if _guide_hud != null:
		_guide_hud.refresh_guide("port_noctis_harbor")
	if _npc_roster != null:
		var pend_v: Variant = obj.get("pending_npc_ids", [])
		var pend: Array[String] = []
		if pend_v is Array:
			for s: Variant in (pend_v as Array):
				pend.append(str(s))
		var turn_in_npc: String = str(primary.get("turn_in_npc_id", ""))
		_npc_roster.refresh_quest_markers(pend, str(obj.get("target_npc_id", "")), turn_in_npc)
	HubQuestDirector.apply_hub_quest_beacons(_harbor_root, obj.get("target_zone_id", &"") as StringName)


func _on_guide_map_open_requested(preferred_layer: StringName, anchor_id: StringName) -> void:
	_open_harbor_world_map(preferred_layer, anchor_id)


func _open_harbor_world_map(_preferred_layer: StringName, anchor_id: StringName) -> void:
	if _world_map_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	var saved_fog: String = GameState.get_map_fog_b64("east_sea")
	if not saved_fog.is_empty():
		_world_map_overlay.import_fog_base64(saved_fog)
	_world_map_overlay.sync_mechanism_states(GameState.get_all_mechanism_states())
	var bw: float = float(_camera_bounds.size.x) if _camera_bounds != null else 3440.0
	var bh: float = float(_camera_bounds.size.y) if _camera_bounds != null else 1920.0
	var p_uv: Vector2 = Vector2(0.525, 0.465)
	if _player != null:
		_world_map_overlay._player_region_id = &"port_noctis"
		p_uv = _world_map_overlay.compute_world_to_map_uv(
			_player.position,
			Rect2(Vector2.ZERO, Vector2(maxf(1.0, bw), maxf(1.0, bh)))
		)
	_world_map_overlay.open_map(&"port_noctis", p_uv, false, [], anchor_id)
	_open_overlay(_world_map_overlay)


func _on_deep_shadow_body_entered(body: Node2D) -> void:
	## First-45-min Viral Hook #1: Deep-Sea Compass Shudder + 1s Giant Silhouette + Low Bell Toll!
	if _deep_shadow_triggered or body == null or not body.is_in_group("player"):
		return
	var hooks_raw: Variant = GameState.meta.get("harbor_hooks_seen", [])
	var hooks: Array = (hooks_raw as Array).duplicate() if typeof(hooks_raw) == TYPE_ARRAY else []
	if hooks.has("pier_deep_shadow"):
		_deep_shadow_triggered = true
		return
	_deep_shadow_triggered = true
	hooks.append("pier_deep_shadow")
	GameState.meta["harbor_hooks_seen"] = hooks
	AudioManager.play_sfx_named("beacon_bell", "SFX_Priority", 0.02, -1.0)
	if _deep_shadow_visual != null:
		_deep_shadow_visual.visible = true
		_deep_shadow_visual.modulate = Color(0.04, 0.06, 0.14, 0.0)
		var tw: Tween = create_tween()
		tw.tween_property(_deep_shadow_visual, "modulate:a", 0.72, 0.25)
		tw.tween_interval(0.75)
		tw.tween_property(_deep_shadow_visual, "modulate:a", 0.0, 0.35)
		tw.tween_callback(func() -> void: _deep_shadow_visual.visible = false)
	if _guide_hud != null:
		_guide_hud.set_hint_text("掌中旧罗盘骤然颤鸣指向深海——水下掠过一道庞然巨影与沉闷钟声……")


func _on_cat_interacted(_zone_id: StringName, _actor: Node) -> void:
	AudioManager.play_sfx_named("salvage_perfect", "SFX_UI", 0.08, -6.0)
	if _cat_heart != null:
		_cat_heart.visible = true
		_cat_heart.position = Vector2(0.0, -28.0)
		_cat_heart_timer = 1.2
	if _guide_hud != null:
		_guide_hud.set_hint_text("黑猫「煤球」发出暖呼噜声，蹭了蹭你的靴边。")


func _on_embark_skiff_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _gate_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
	_gate_overlay.open_for_state(
		GameState.get_selected_region_id(),
		GameState.get_selected_difficulty_id(),
		GameState.get_upcoming_night_number()
	)
	_open_overlay(_gate_overlay)


func _on_gate_region_selected(region_id: StringName) -> void:
	GameState.set_selected_region_id(region_id)
	if _gate_overlay != null:
		_gate_overlay.refresh_view(
			GameState.get_selected_region_id(),
			GameState.get_selected_difficulty_id(),
			GameState.get_upcoming_night_number(),
			false
		)


func _on_gate_difficulty_selected(diff_id: StringName) -> void:
	GameState.set_selected_difficulty_id(diff_id)
	if _gate_overlay != null:
		_gate_overlay.refresh_view(
			GameState.get_selected_region_id(),
			GameState.get_selected_difficulty_id(),
			GameState.get_upcoming_night_number(),
			false
		)


func _on_pier_pact_stele_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing:
		return
	var visited_h5: bool = (
		(GameState.meta.get("visited_harbor_zones", []) as Array).has("H5")
		or FactionDirector.get_reputation(&"black_market") >= 60
		or EndgameDirector.are_night_pacts_unlocked()
	)
	if not visited_h5:
		if _dialogue_overlay != null:
			_dialogue_overlay.show_entry(
				"出征契约铜碑",
				"铜碑尚覆海盐暗霜。先前往 Z6 东海堤铁栅踏访一次【潮汐暗渠】，此处的出征契约铜碑便会同步点亮。",
				HubNpc.resolve_portrait("queen_moya"),
				false
			)
			_open_overlay(_dialogue_overlay)
		return
	if _pact_ban_drawer != null:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
		_pact_ban_drawer.open_drawer()
		_open_overlay(_pact_ban_drawer)


func _on_sanctum_stele_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _faction_bounty_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
	_faction_bounty_overlay.open_overlay()
	_open_overlay(_faction_bounty_overlay)


func _on_workshop_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _faction_bounty_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
	_faction_bounty_overlay.open_overlay()
	_faction_bounty_overlay.set_active_tab(2)
	_open_overlay(_faction_bounty_overlay)


func _on_courtyard_notice_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _bounty_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
	var rank: int = GameState.get_bounty_rank()
	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def()
	var qtitle: String = str(qdef.get("title", "巡夜悬赏"))
	var qbrief: String = str(qdef.get("brief", "穿北防城门登船出海，带回星核与材料。"))
	_bounty_overlay.refresh_view(
		"当前悬赏：%d 阶" % rank,
		"《%s》" % qtitle,
		qbrief,
		"北门航道畅通",
		Color(1.0, 0.88, 0.48, 1.0)
	)
	_open_overlay(_bounty_overlay)


func _on_hub_npc_interacted(npc_data: Dictionary, npc_node: HubNpc) -> void:
	if _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -4.0)
	if npc_node != null and _player != null:
		npc_node.begin_dialogue(_player.global_position)
		_active_dialogue_npc = npc_node
	var payload: Dictionary = HubNpc.build_dialogue_payload(npc_data, "port_noctis_harbor")
	_dialogue_overlay.show_entry(
		str(payload.get("speaker", "港民")),
		str(payload.get("text", "")),
		payload.get("portrait") as Texture2D,
		false,
		str(payload.get("title", ""))
	)
	_open_overlay(_dialogue_overlay)
	_refresh_quest_and_beacons()


func _on_portal_triggered(
	portal_id: StringName, target_scene: String, target_spawn_tag: StringName, _actor: Node
) -> void:
	if _is_departing:
		return
	if portal_id == &"harbor_embark_skiff":
		_on_embark_skiff_interacted(portal_id, _actor)
		return
	if target_scene.is_empty():
		return
	_is_departing = true
	if _player != null:
		_player.movement_locked = true
	if portal_id == &"harbor_to_tavern":
		GameState.pending_tavern_spawn_tag = target_spawn_tag
	elif portal_id == &"harbor_to_underchannel":
		_record_zone_visited("H5")
	_transition_to_scene(target_scene)


func _on_star_disk_travel_requested(scene_path: String) -> void:
	if _is_departing or scene_path.is_empty():
		return
	_on_close_overlay_pressed()
	_is_departing = true
	if _player != null:
		_player.movement_locked = true
	_transition_to_scene(scene_path)


func _on_gate_depart_pressed() -> void:
	if _is_departing or _gate_overlay == null:
		return
	_is_departing = true
	var reg_id: StringName = GameState.get_selected_region_id()
	var diff_id: StringName = GameState.get_selected_difficulty_id()
	_on_close_overlay_pressed()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("north_gate_depart", "SFX", 0.0, -3.0)
	AudioManager.fade_out_bgm(0.62)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	GameState.transition_to_battle_with_gallery(RUN_SCENE, reg_id, diff_id, Vector2(0.5, 0.5))


func _transition_to_scene(scene_path: String) -> void:
	if _transition_fade != null:
		_transition_fade.visible = true
		_transition_fade.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(_transition_fade, "modulate:a", 1.0, 0.22)
		tw.tween_callback(func() -> void: get_tree().change_scene_to_file(scene_path))
	else:
		get_tree().change_scene_to_file(scene_path)


func _on_curtain_reveal_finished() -> void:
	if _pending_curtain_arrival:
		_pending_curtain_arrival = false
		if _arrival_banner != null and _active_overlay == null:
			_arrival_banner.play_arrival("无日港", "PORT NOCTIS HARBOR")


func _on_back_menu_pressed() -> void:
	if _is_departing:
		return
	_is_departing = true
	if _player != null:
		_player.movement_locked = true
	_transition_to_scene(MAIN_MENU_SCENE)


func _open_overlay(ov: Control) -> void:
	if _active_overlay != null and _active_overlay != ov:
		_active_overlay.visible = false
	_active_overlay = ov
	_active_overlay.visible = true
	if _profile_hud != null:
		_profile_hud.visible = false
	if _back_menu_btn != null:
		_back_menu_btn.visible = false
	if _arrival_banner != null:
		_arrival_banner.cancel_immediate()
	if _player != null:
		_player.movement_locked = true
	FocusLoopHelper.wire_overlay_tree(_active_overlay, 2, false)


func _close_all_overlays() -> void:
	for ov: Control in [
		_dialogue_overlay,
		_bounty_overlay,
		_gate_overlay,
		_world_map_overlay,
		_faction_bounty_overlay,
		_pact_ban_drawer,
	]:
		if ov != null:
			ov.visible = false
	_on_close_overlay_pressed()


func _on_close_overlay_pressed() -> void:
	if _active_dialogue_npc != null and is_instance_valid(_active_dialogue_npc):
		_active_dialogue_npc.end_dialogue()
	_active_dialogue_npc = null
	if _active_overlay != null:
		_active_overlay.visible = false
		_active_overlay = null
	if _profile_hud != null:
		_profile_hud.visible = true
	if _back_menu_btn != null:
		_back_menu_btn.visible = true
	if _player != null and not _is_departing:
		_player.movement_locked = false
	_refresh_world_state_props()
	_refresh_quest_and_beacons()


func _unhandled_input(event: InputEvent) -> void:
	if _is_departing:
		return
	if event.is_action_pressed("toggle_world_map"):
		get_viewport().set_input_as_handled()
		if _active_overlay == _world_map_overlay:
			_on_close_overlay_pressed()
		else:
			_open_harbor_world_map(&"harbor", &"")
	elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if _active_overlay != null:
			get_viewport().set_input_as_handled()
			_on_close_overlay_pressed()


func get_npc_roster() -> HubNpcSpawner:
	return _npc_roster


func get_world_bounds() -> Rect2i:
	if _camera_bounds != null:
		return Rect2i(0, 0, int(_camera_bounds.size.x), int(_camera_bounds.size.y))
	return Rect2i(0, 0, 2560, 1664)
