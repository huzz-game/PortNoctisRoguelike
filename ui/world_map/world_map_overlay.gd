class_name WorldMapOverlay
extends Control
## Multi-Layer Tiled 10240x10240 World Atlas [M] / [Tab] Overlay (v4.0 · <0.6 MB on disk).
## Producer-directed commercial UX:
## - Layer 1: GPU-splatted 6x seamless 256x256 128-color pixel base textures + 2x 512x512 control maps.
## - Layer 2 & 3: WorldDetailsCanvas drawing 20 connected roads/sea-lanes + 228 dense cartographic stamps.
## - Layer 4: Icon-first map facilities (Ferry, Carriage, Sigil, Combat, Vault, Beacon, Boss) + Zero-Prose
##   tactical InfoCard (Exploration %, icon progress counters, Pin toggle).
## - Layer 5: True opaque rolling pixel-art World Fog of War (99% opaque over unexplored frontiers).
## - Opens centered on Yao at 0.88x local viewport (drag across 10240x10240 + mouse wheel & macOS pinch zoom!).
## - Strict dual-mode isolation: MODE_BROWSE ([M]) NEVER teleports; MODE_TRANSPORT is entity-only with confirm.

enum MapMode {
	MODE_BROWSE = 0,
	MODE_TRANSPORT = 1,
}

signal close_pressed()
signal waypoint_changed(region_id: StringName, uv: Vector2, label: String)
signal transport_selected(
	transport_type: StringName,
	station_id: StringName,
	target_region_id: StringName,
	target_scene: String,
	spawn_tag: StringName
)
# Retained for parse-time compatibility; NEVER emitted in MODE_BROWSE.
@warning_ignore("unused_signal")
signal travel_requested(region_id: StringName, anchor_id: StringName)
@warning_ignore("unused_signal")
signal hub_travel_requested(scene_path: String)

const REGION_ENTRY_UVS: Dictionary = {
	&"port_noctis": Vector2(0.525, 0.460),
	&"wisteria_shallows": Vector2(0.655, 0.335),
	&"wreckmist_bay": Vector2(0.655, 0.690),
	&"sol_crater": Vector2(0.855, 0.535),
}

const REGION_ID_TO_CANONICAL: Dictionary = {
	"L6_port_noctis_headland": &"port_noctis",
	"S1_wisteria_shallows": &"wisteria_shallows",
	"S2_wreckmist_strait": &"wreckmist_bay",
	"S3_star_core_crater": &"sol_crater",
}

const REGION_PROGRESS_QUOTAS: Dictionary = {
	"L6_port_noctis_headland": {"beacons": 3, "vaults": 0, "boss": ""},
	"S1_wisteria_shallows": {"beacons": 3, "vaults": 2, "boss": "旧港灯塔守卫"},
	"S2_wreckmist_strait": {"beacons": 3, "vaults": 2, "boss": "沉舟巨舰残骸"},
	"S3_star_core_crater": {"beacons": 3, "vaults": 1, "boss": "星核守渊者"},
}

const FACILITY_KIND_ZH: Dictionary = {
	"ferry": "渡口",
	"carriage": "驿站",
	"sigil": "星盘",
	"combat": "战区入口",
	"vault": "星髓密室",
	"beacon": "观测圣台",
	"boss": "首领巢穴",
}

const TRANSPORT_TYPE_HEADERS: Dictionary = {
	&"ferry": "渡口船夫 · 选择停靠码头",
	&"carriage": "驿站马车 · 选择陆路驿站",
	&"sigil": "古老星盘 · 选择已点亮阵眼",
}

const TRANSPORT_TYPE_BTN_LABELS: Dictionary = {
	&"ferry": "登船启程",
	&"carriage": "乘车出发",
	&"sigil": "启动星盘",
}

const MAX_BANNER_SLOTS: int = 12
const MAX_FACILITY_SLOTS: int = 32
const FOG_GRID_W: int = 256
const FOG_GRID_H: int = 256
const DEFAULT_OPEN_ZOOM: float = 0.58
const MAX_ZOOM: float = 1.50
const ABSOLUTE_MIN_ZOOM: float = 0.125

const DEFAULT_ATLAS_MANIFEST: String = "res://data/world/world_tiled_atlas_v4.json"
const DEFAULT_MANIFEST_PATH: String = DEFAULT_ATLAS_MANIFEST

var _manifest: Dictionary = {}
var _atlas_v4_mode: bool = false
var _loaded_manifest_path: String = ""
var _full_size: Vector2 = Vector2(10240.0, 10240.0)
var _regions_by_id: Dictionary = {}
var _major_regions: Array[Dictionary] = []
var _facilities: Array[Dictionary] = []
var _icon_textures: Dictionary = {}
var _stamp_textures: Dictionary = {}

var _mode: MapMode = MapMode.MODE_BROWSE
var _transport_type: StringName = &""
var _transport_origin_id: StringName = &""
var _transport_stations: Array[Dictionary] = []

var _hovered_banner_idx: int = -1
var _hovered_fac_idx: int = -1
var _selected_banner_idx: int = -1
var _selected_fac_idx: int = -1

var _zoom: float = DEFAULT_OPEN_ZOOM
var _pan_offset: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _drag_moved: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_last_pos: Vector2 = Vector2.ZERO

var _fog_image: Image = null
var _fog_texture: ImageTexture = null
var _fog_revealed: PackedByteArray = PackedByteArray()
var _revealed_uv_bounds: Rect2 = Rect2(0.42, 0.30, 0.28, 0.28)
var _fog_anim_time: float = 0.0

var _player_uv: Vector2 = Vector2(0.525, 0.460)
var _player_region_id: StringName = &"port_noctis"
var _footprint_uvs: Array[Vector2] = []

var _has_pin: bool = false
var _pin_uv: Vector2 = Vector2.ZERO
var _pin_label: String = ""
var _pin_region_id: StringName = &""

@onready var _map_clip: Control = $MapClip
@onready var _map_canvas: Control = $MapClip/MapCanvas
@onready var _terrain_splat_rect: ColorRect = $MapClip/MapCanvas/TerrainSplatLayer
@onready var _details_canvas: WorldDetailsCanvas = $MapClip/MapCanvas/WorldDetailsCanvas
@onready var _footprint_line: Line2D = $MapClip/MapCanvas/FootprintLine
@onready var _fog_rect: TextureRect = $MapClip/MapCanvas/FogLayer
@onready var _facilities_layer: Control = $MapClip/ScreenMarkersLayer/FacilitiesLayer
@onready var _banners_layer: Control = $MapClip/ScreenMarkersLayer/BannersLayer
@onready var _player_avatar: TextureRect = $MapClip/ScreenMarkersLayer/PlayerAvatar
@onready var _pin_marker: Control = $MapClip/ScreenMarkersLayer/PinMarker
@onready var _pin_badge: PanelContainer = $MapClip/ScreenMarkersLayer/PinMarker/PinBadge
@onready var _pin_badge_label: Label = $MapClip/ScreenMarkersLayer/PinMarker/PinBadge/PinText
@onready var _esc_hint_btn: Button = $EscHintBtn
@onready var _transport_mode_pill: PanelContainer = $TransportModePill
@onready var _transport_mode_label: Label = $TransportModePill/TransportModeLabel
@onready var _hover_card: PanelContainer = $HoverCard
@onready var _card_title: Label = $HoverCard/CardVBox/HeaderRow/CardTitle
@onready var _card_badge: Label = $HoverCard/CardVBox/HeaderRow/CardBadge
@onready var _stats_row: HBoxContainer = $HoverCard/CardVBox/StatsRow
@onready var _beacon_stat: HBoxContainer = $HoverCard/CardVBox/StatsRow/BeaconStat
@onready var _beacon_lbl: Label = $HoverCard/CardVBox/StatsRow/BeaconStat/BeaconVal
@onready var _vault_stat: HBoxContainer = $HoverCard/CardVBox/StatsRow/VaultStat
@onready var _vault_lbl: Label = $HoverCard/CardVBox/StatsRow/VaultStat/VaultVal
@onready var _boss_stat: HBoxContainer = $HoverCard/CardVBox/StatsRow/BossStat
@onready var _boss_lbl: Label = $HoverCard/CardVBox/StatsRow/BossStat/BossVal
@onready var _objective_lbl: Label = $HoverCard/CardVBox/ObjectiveLabel
@onready var _pin_action_btn: Button = $HoverCard/CardVBox/PinActionBtn
@onready var _confirm_travel_btn: Button = $HoverCard/CardVBox/ConfirmTravelBtn

var _banner_nodes: Array[Button] = []
var _facility_nodes: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cache_static_slots()
	_init_fog_buffer()
	if _map_clip != null and not _map_clip.resized.is_connected(_on_map_clip_resized):
		_map_clip.resized.connect(_on_map_clip_resized)
	if FileAccess.file_exists(DEFAULT_ATLAS_MANIFEST):
		load_manifest(DEFAULT_ATLAS_MANIFEST)
	if get_tree().current_scene == self:
		open_map(&"port_noctis", Vector2(0.520, 0.456), false)
	else:
		visible = false


func _process(delta: float) -> void:
	if not visible or _fog_rect == null:
		return
	_fog_anim_time += delta
	var fmat: ShaderMaterial = _fog_rect.material as ShaderMaterial
	if fmat != null:
		fmat.set_shader_parameter("fog_time", _fog_anim_time)


func set_fog_anim_time(t: float) -> void:
	## Deterministic animation time helper for live visual verification of procedural fog motion.
	_fog_anim_time = t
	if _fog_rect != null:
		var fmat: ShaderMaterial = _fog_rect.material as ShaderMaterial
		if fmat != null:
			fmat.set_shader_parameter("fog_time", _fog_anim_time)


func _on_map_clip_resized() -> void:
	if not visible:
		return
	_clamp_pan_offset()
	_apply_canvas_transform()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("toggle_world_map") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_pressed.emit()
		return
	var clip_rect: Rect2 = _map_clip.get_global_rect()
	# 1. Native macOS Trackpad Pinch-to-Zoom (InputEventMagnifyGesture)
	if event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if clip_rect.has_point(mg.position):
			var local_pt: Vector2 = mg.position - clip_rect.position
			zoom_by_wheel(clampf(mg.factor, 0.72, 1.38), local_pt)
			get_viewport().set_input_as_handled()
			return
	# 2. Native macOS Trackpad Two-Finger Pan / Modifier-Zoom (InputEventPanGesture)
	if event is InputEventPanGesture:
		var pg: InputEventPanGesture = event as InputEventPanGesture
		if clip_rect.has_point(pg.position):
			var local_pt: Vector2 = pg.position - clip_rect.position
			if pg.ctrl_pressed or pg.meta_pressed:
				var factor: float = clampf(1.0 - pg.delta.y * 0.08, 0.78, 1.25)
				zoom_by_wheel(factor, local_pt)
			else:
				_pan_offset -= pg.delta * 28.0
				_clamp_pan_offset()
				_apply_canvas_transform()
			get_viewport().set_input_as_handled()
			return
	# 3. Mouse Wheel Continuous Zoom anywhere over the map (even when hovering buttons/icons!)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if clip_rect.has_point(mb.position):
				var local_pt: Vector2 = mb.position - clip_rect.position
				var factor: float = 1.18 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 / 1.18)
				zoom_by_wheel(factor, local_pt)
				get_viewport().set_input_as_handled()


func _cache_static_slots() -> void:
	_banner_nodes.clear()
	for i: int in range(MAX_BANNER_SLOTS):
		var bn: Button = _banners_layer.get_node_or_null("Banner%d" % i) as Button
		if bn != null:
			bn.visible = false
			bn.focus_mode = Control.FOCUS_ALL
			var idx: int = i
			if not bn.pressed.is_connected(_on_banner_pressed.bind(idx)):
				bn.pressed.connect(_on_banner_pressed.bind(idx))
			if not bn.mouse_entered.is_connected(_on_banner_hovered.bind(idx, true)):
				bn.mouse_entered.connect(_on_banner_hovered.bind(idx, true))
			if not bn.mouse_exited.is_connected(_on_banner_hovered.bind(idx, false)):
				bn.mouse_exited.connect(_on_banner_hovered.bind(idx, false))
			if not bn.focus_entered.is_connected(_on_banner_hovered.bind(idx, true)):
				bn.focus_entered.connect(_on_banner_hovered.bind(idx, true))
			if not bn.focus_exited.is_connected(_on_banner_hovered.bind(idx, false)):
				bn.focus_exited.connect(_on_banner_hovered.bind(idx, false))
			_banner_nodes.append(bn)

	_facility_nodes.clear()
	if _facilities_layer != null:
		for i: int in range(MAX_FACILITY_SLOTS):
			var fn: Button = _facilities_layer.get_node_or_null("Facility%d" % i) as Button
			if fn != null:
				fn.visible = false
				fn.focus_mode = Control.FOCUS_ALL
				var f_idx: int = i
				if not fn.pressed.is_connected(_on_facility_pressed.bind(f_idx)):
					fn.pressed.connect(_on_facility_pressed.bind(f_idx))
				if not fn.mouse_entered.is_connected(_on_facility_hovered.bind(f_idx, true)):
					fn.mouse_entered.connect(_on_facility_hovered.bind(f_idx, true))
				if not fn.mouse_exited.is_connected(_on_facility_hovered.bind(f_idx, false)):
					fn.mouse_exited.connect(_on_facility_hovered.bind(f_idx, false))
				if not fn.focus_entered.is_connected(_on_facility_hovered.bind(f_idx, true)):
					fn.focus_entered.connect(_on_facility_hovered.bind(f_idx, true))
				if not fn.focus_exited.is_connected(_on_facility_hovered.bind(f_idx, false)):
					fn.focus_exited.connect(_on_facility_hovered.bind(f_idx, false))
				_facility_nodes.append(fn)

	if _pin_action_btn != null and not _pin_action_btn.pressed.is_connected(_on_pin_action_pressed):
		_pin_action_btn.pressed.connect(_on_pin_action_pressed)
	if _confirm_travel_btn != null and not _confirm_travel_btn.pressed.is_connected(_on_confirm_travel_pressed):
		_confirm_travel_btn.pressed.connect(_on_confirm_travel_pressed)


func _init_fog_buffer() -> void:
	_fog_revealed.resize(FOG_GRID_W * FOG_GRID_H)
	_fog_revealed.fill(0)
	_fog_image = Image.create(FOG_GRID_W, FOG_GRID_H, false, Image.FORMAT_RGBA8)
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	if _fog_rect != null:
		_fog_rect.texture = _fog_texture
		_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fog_rect.visible = true


func load_manifest(manifest_path: String) -> bool:
	if not FileAccess.file_exists(manifest_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(manifest_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return false
	_manifest = parsed as Dictionary
	_loaded_manifest_path = manifest_path
	var schema_str: String = str(_manifest.get("schema", ""))
	_atlas_v4_mode = schema_str.begins_with("port-noctis-world-atlas/4")

	var ws_arr: Array = _manifest.get("world_size_px", [10240, 10240]) as Array
	if ws_arr.size() >= 2:
		_full_size = Vector2(float(ws_arr[0]), float(ws_arr[1]))
	else:
		_full_size = Vector2(10240.0, 10240.0)

	# 1. Bind GPU Multi-Layer Splat Shader Textures (<0.6 MB total!)
	if _atlas_v4_mode:
		_bind_v4_terrain_shader()
		_load_v4_stamps_and_icons()
		var paths_arr: Array[Dictionary] = []
		for pv: Variant in (_manifest.get("paths", []) as Array):
			if pv is Dictionary:
				paths_arr.append(pv as Dictionary)
		var stamps_arr: Array[Dictionary] = []
		for sv: Variant in (_manifest.get("stamps", []) as Array):
			if sv is Dictionary:
				stamps_arr.append(sv as Dictionary)
		if _details_canvas != null:
			_details_canvas.configure(_full_size, paths_arr, stamps_arr, _stamp_textures, Callable(self, "is_uv_revealed"))

	# 2. Index 54 regions + direct map facilities
	_regions_by_id.clear()
	_major_regions.clear()
	for rv: Variant in (_manifest.get("regions", []) as Array):
		if rv is Dictionary:
			var rd: Dictionary = rv as Dictionary
			var rid: String = str(rd.get("id", ""))
			_regions_by_id[rid] = rd
			if str(rd.get("tier", "")) == "major":
				_major_regions.append(rd)

	_facilities.clear()
	for fv: Variant in (_manifest.get("facilities", []) as Array):
		if fv is Dictionary:
			_facilities.append(fv as Dictionary)

	_apply_canvas_dimensions()
	_bind_active_banners()
	_bind_facility_icons()
	sync_fog_from_game_progression()
	return true


func _bind_v4_terrain_shader() -> void:
	if _terrain_splat_rect == null:
		return
	var mat: ShaderMaterial = _terrain_splat_rect.material as ShaderMaterial
	if mat == null:
		return
	var ctrl: Dictionary = _manifest.get("control_maps", {}) as Dictionary
	var btex: Dictionary = _manifest.get("base_textures", {}) as Dictionary
	_set_shader_tex(mat, "biome_map", str(ctrl.get("biome_weights_res", "")))
	_set_shader_tex(mat, "elev_map", str(ctrl.get("elevation_coast_res", "")))
	_set_shader_tex(mat, "road_plaza_sdf", str(ctrl.get("road_plaza_sdf_res", "")))
	_set_shader_tex(mat, "tex_deep_ocean", str(btex.get("deep_ocean", "")))
	_set_shader_tex(mat, "tex_shallow_reef", str(btex.get("shallow_reef", "")))
	_set_shader_tex(mat, "tex_meadow", str(btex.get("meadow", "")))
	_set_shader_tex(mat, "tex_redrock", str(btex.get("redrock", "")))
	_set_shader_tex(mat, "tex_frost", str(btex.get("frost", "")))
	_set_shader_tex(mat, "tex_basalt", str(btex.get("basalt", "")))
	_set_shader_tex(mat, "tex_road_cobble", str(btex.get("road_cobble", "")))
	mat.set_shader_parameter("world_size_px", _full_size)
	mat.set_shader_parameter("tile_px", float(_manifest.get("tile_px", 256.0)))
	# Bind 2.5D Height Crest Map & Road SDF onto Pure-Algorithmic Animated Volumetric Fog Shader (zero cloud tile textures!)
	if _fog_rect != null:
		var fmat: ShaderMaterial = _fog_rect.material as ShaderMaterial
		if fmat != null:
			_set_shader_tex(fmat, "crest_map", str(ctrl.get("landmark_crest_res", "")))
			_set_shader_tex(fmat, "road_plaza_sdf", str(ctrl.get("road_plaza_sdf_res", "")))
			fmat.set_shader_parameter("world_size_px", _full_size)
			fmat.set_shader_parameter("fog_time", _fog_anim_time)


func _set_shader_tex(mat: ShaderMaterial, param_name: String, res_path: String) -> void:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return
	var tex: Texture2D = load(res_path) as Texture2D
	if tex != null:
		mat.set_shader_parameter(param_name, tex)


func _load_v4_stamps_and_icons() -> void:
	_stamp_textures.clear()
	var st_map: Dictionary = _manifest.get("stamp_textures", {}) as Dictionary
	for k: Variant in st_map.keys():
		var rp: String = str(st_map[k])
		if not rp.is_empty() and ResourceLoader.exists(rp):
			var t: Texture2D = load(rp) as Texture2D
			if t != null:
				_stamp_textures[str(k)] = t

	_icon_textures.clear()
	var ic_map: Dictionary = _manifest.get("icon_textures", {}) as Dictionary
	for k: Variant in ic_map.keys():
		var rp: String = str(ic_map[k])
		if not rp.is_empty() and ResourceLoader.exists(rp):
			var t: Texture2D = load(rp) as Texture2D
			if t != null:
				_icon_textures[str(k)] = t


func _apply_canvas_dimensions() -> void:
	if _map_canvas != null:
		_map_canvas.size = _full_size
	if _terrain_splat_rect != null:
		_terrain_splat_rect.position = Vector2.ZERO
		_terrain_splat_rect.size = _full_size
	if _details_canvas != null:
		_details_canvas.position = Vector2.ZERO
		_details_canvas.size = _full_size
	if _fog_rect != null:
		_fog_rect.position = Vector2.ZERO
		_fog_rect.size = _full_size
		var fmat: ShaderMaterial = _fog_rect.material as ShaderMaterial
		if fmat != null:
			fmat.set_shader_parameter("world_size_px", _full_size)


func _strip_dev_prefix(raw_name: String) -> String:
	var s: String = raw_name.strip_edges()
	var sp: int = s.find(" ")
	if sp > 0 and sp <= 5:
		var prefix: String = s.substr(0, sp)
		var is_code: bool = true
		for ch_idx: int in range(prefix.length()):
			var c: int = prefix.unicode_at(ch_idx)
			var ok_char: bool = (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or c == 45
			if not ok_char:
				is_code = false
				break
		if is_code:
			return s.substr(sp + 1).strip_edges()
	return s


func _is_major_region_unlocked(reg: Dictionary) -> bool:
	var rid: String = str(reg.get("id", ""))
	var unlock_st: String = str(reg.get("unlock_state", "uncharted_expansion"))
	if not unlock_st.begins_with("playable_"):
		return false
	var canon: StringName = REGION_ID_TO_CANONICAL.get(rid, &"port_noctis") as StringName
	return _is_region_unlocked_safe(canon)


func _bind_active_banners() -> void:
	if _mode == MapMode.MODE_TRANSPORT:
		for i: int in range(_banner_nodes.size()):
			var bn: Button = _banner_nodes[i]
			if i >= _transport_stations.size():
				bn.visible = false
				continue
			var st: Dictionary = _transport_stations[i]
			var st_id: StringName = StringName(str(st.get("station_id", "")))
			var unlocked: bool = bool(st.get("unlocked", true))
			var is_origin: bool = (st_id == _transport_origin_id and _transport_origin_id != &"")
			var base_name: String = _strip_dev_prefix(str(st.get("name_zh", st.get("station_id", ""))))
			if is_origin:
				bn.text = "● " + base_name
			elif unlocked:
				bn.text = "★ " + base_name
			else:
				bn.text = "· " + base_name
			bn.tooltip_text = ""
			bn.modulate = Color(1.0, 1.0, 1.0, 1.0) if (unlocked or is_origin) else Color(0.64, 0.72, 0.86, 0.74)
			bn.reset_size()
			bn.visible = true
		return

	# MODE_BROWSE: bind Major regions (actual visibility strictly gated by World Fog discovery!)
	for i: int in range(_banner_nodes.size()):
		var bn: Button = _banner_nodes[i]
		if i >= _major_regions.size():
			bn.visible = false
			continue
		var reg: Dictionary = _major_regions[i]
		var base_name: String = _strip_dev_prefix(str(reg.get("name_zh", reg.get("id", ""))))
		bn.text = base_name
		bn.tooltip_text = ""
		bn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		bn.reset_size()
		bn.visible = true


func _bind_facility_icons() -> void:
	for i: int in range(_facility_nodes.size()):
		var fn: Button = _facility_nodes[i]
		if i >= _facilities.size():
			fn.visible = false
			continue
		var fac: Dictionary = _facilities[i]
		var kind: String = str(fac.get("kind", "beacon"))
		fn.icon = _icon_textures.get(kind, null) as Texture2D
		fn.text = ""
		fn.tooltip_text = ""
		fn.visible = false


func _get_clip_size_safe() -> Vector2:
	if _map_clip != null and _map_clip.size.x > 4.0 and _map_clip.size.y > 4.0:
		return _map_clip.size
	return Vector2(1280.0, 720.0)


func _get_min_zoom() -> float:
	## Dynamic min-zoom grows wider as the player peels back more of the 10240x10240 World Fog!
	var clip_sz: Vector2 = _get_clip_size_safe()
	var full_fit: float = maxf(clip_sz.x / maxf(1.0, _full_size.x), clip_sz.y / maxf(1.0, _full_size.y))
	if _mode == MapMode.MODE_TRANSPORT:
		return maxf(ABSOLUTE_MIN_ZOOM, full_fit)
	var span_u: float = maxf(0.24, _revealed_uv_bounds.size.x * 2.1)
	var span_v: float = maxf(0.24, _revealed_uv_bounds.size.y * 2.1)
	var dyn_x: float = clip_sz.x / maxf(1.0, span_u * _full_size.x)
	var dyn_y: float = clip_sz.y / maxf(1.0, span_v * _full_size.y)
	return clampf(minf(dyn_x, dyn_y), maxf(ABSOLUTE_MIN_ZOOM, full_fit), 0.34)


func _uv_to_screen(uv: Vector2) -> Vector2:
	var map_px: Vector2 = Vector2(uv.x * _full_size.x, uv.y * _full_size.y)
	return _pan_offset + map_px * _zoom


func _screen_to_uv(local_pt: Vector2) -> Vector2:
	var map_px: Vector2 = (local_pt - _pan_offset) / maxf(0.001, _zoom)
	return Vector2(
		clampf(map_px.x / maxf(1.0, _full_size.x), 0.0, 1.0),
		clampf(map_px.y / maxf(1.0, _full_size.y), 0.0, 1.0)
	)


func _layout_screen_markers() -> void:
	var clip_sz: Vector2 = _get_clip_size_safe()
	var occupied: Array[Rect2] = []

	# 1. Circular Yao Portrait Medallion (100% zoom-invariant edge-locking: ZERO slide/drift at any zoom!)
	if _player_avatar != null:
		var av_d: float = roundf(clampf(36.0 + (_zoom - 0.30) * 18.0, 36.0, 48.0))
		_player_avatar.size = Vector2(av_d, av_d)
		var av_sz: Vector2 = _player_avatar.size
		var p_screen: Vector2 = _uv_to_screen(_player_uv)
		var av_pos: Vector2 = Vector2(
			roundf(p_screen.x - av_sz.x * 0.5),
			roundf(p_screen.y - av_sz.y * 0.5)
		)
		if _player_region_id == &"port_noctis" and _mode == MapMode.MODE_BROWSE:
			var pn_reg: Dictionary = _regions_by_id.get("L6_port_noctis_headland", {}) as Dictionary
			var c_arr: Array = pn_reg.get("hero_center_uv", [0.520, 0.456]) as Array
			var r_arr: Array = pn_reg.get("right_edge_uv", [0.5288, 0.4576]) as Array
			var hero_c: Vector2 = Vector2(float(c_arr[0]), float(c_arr[1]))
			var hero_r: Vector2 = Vector2(float(r_arr[0]), float(r_arr[1]))
			# When Yao is inside Port Noctis town/tavern, lock avatar's LEFT edge exactly 8px right of citadel's eastern wall!
			if _player_uv.distance_to(hero_c) < 0.025:
				var edge_sc: Vector2 = _uv_to_screen(hero_r)
				p_screen = edge_sc
				av_pos = Vector2(roundf(edge_sc.x + 8.0), roundf(edge_sc.y - av_sz.y * 0.5))
		_player_avatar.position = av_pos
		var av_in: bool = (
			av_pos.x + av_sz.x >= 0.0
			and av_pos.x <= clip_sz.x
			and av_pos.y + av_sz.y >= 0.0
			and av_pos.y <= clip_sz.y
		)
		_player_avatar.visible = av_in
		if av_in:
			occupied.append(Rect2(av_pos - Vector2(4.0, 4.0), av_sz + Vector2(8.0, 8.0)))

	# 2. Starlight Waypoint Pin (bottom pin-tip locked to exact world pixel at every zoom!)
	if _pin_marker != null:
		if _mode == MapMode.MODE_TRANSPORT and _selected_banner_idx >= 0 and _selected_banner_idx < _transport_stations.size():
			var sel_st: Dictionary = _transport_stations[_selected_banner_idx]
			var s_uv_a: Array = sel_st.get("anchor_uv", [0.5, 0.5]) as Array
			var s_sc: Vector2 = _uv_to_screen(Vector2(float(s_uv_a[0]), float(s_uv_a[1])))
			_pin_marker.position = Vector2(roundf(s_sc.x - 13.0), roundf(s_sc.y - 25.0))
			if _pin_badge != null:
				_pin_badge.visible = false
			_pin_marker.visible = true
		elif _has_pin and _mode == MapMode.MODE_BROWSE:
			var pin_sc: Vector2 = _uv_to_screen(_pin_uv)
			var pin_in: bool = (
				pin_sc.x >= -40.0
				and pin_sc.x <= clip_sz.x + 40.0
				and pin_sc.y >= -40.0
				and pin_sc.y <= clip_sz.y + 40.0
			)
			_pin_marker.position = Vector2(roundf(pin_sc.x - 13.0), roundf(pin_sc.y - 25.0))
			if _pin_badge != null:
				_pin_badge.visible = true
			if _pin_badge_label != null:
				_pin_badge_label.text = "★ " + (_pin_label if not _pin_label.is_empty() else "追踪点")
			_pin_marker.visible = pin_in
			if pin_in:
				occupied.append(Rect2(_pin_marker.position - Vector2(4.0, 4.0), Vector2(130.0, 34.0)))
		else:
			_pin_marker.visible = false

	# 3. Primary Region Banners (100% zoom-invariant: TOP edge locked 6px directly beneath each hero landmark's stone base!)
	var active_count: int = _transport_stations.size() if _mode == MapMode.MODE_TRANSPORT else _major_regions.size()
	var card_banner_idx: int = -1
	if _mode == MapMode.MODE_TRANSPORT:
		card_banner_idx = _selected_banner_idx if _selected_banner_idx >= 0 else _hovered_banner_idx
	elif _hovered_fac_idx < 0 and _selected_fac_idx < 0:
		card_banner_idx = _hovered_banner_idx if _hovered_banner_idx >= 0 else _selected_banner_idx

	for i: int in range(_banner_nodes.size()):
		var bn: Button = _banner_nodes[i]
		if i >= active_count:
			bn.visible = false
			continue
		var uv_arr: Array = [0.5, 0.5]
		var anchor_arr: Array = [0.5, 0.5]
		if _mode == MapMode.MODE_TRANSPORT:
			var st: Dictionary = _transport_stations[i]
			var st_id: StringName = StringName(str(st.get("station_id", "")))
			var st_unlocked: bool = bool(st.get("unlocked", true))
			uv_arr = st.get("banner_uv", st.get("anchor_uv", [0.5, 0.5])) as Array
			anchor_arr = st.get("anchor_uv", uv_arr) as Array
			var st_uv: Vector2 = Vector2(float(anchor_arr[0]), float(anchor_arr[1]))
			if not st_unlocked and st_id != _transport_origin_id and not is_uv_revealed(st_uv):
				bn.visible = false
				continue
		else:
			var reg: Dictionary = _major_regions[i]
			anchor_arr = reg.get("hero_center_uv", reg.get("anchor_uv", [0.5, 0.5])) as Array
			uv_arr = reg.get("banner_anchor_uv", anchor_arr) as Array
			var a_uv: Vector2 = Vector2(float(anchor_arr[0]), float(anchor_arr[1]))
			if not is_uv_revealed(a_uv):
				bn.visible = false
				continue
		var b_uv: Vector2 = Vector2(float(uv_arr[0]), float(uv_arr[1]))
		var b_screen: Vector2 = _uv_to_screen(b_uv)
		var b_sz: Vector2 = bn.get_combined_minimum_size()
		bn.size = b_sz
		var highlighted: bool = (i == _hovered_banner_idx or i == _selected_banner_idx)
		var lift: float = 2.0 if highlighted else 0.0
		# Lock TOP edge exactly 6 screen px below landmark's measured bottom foundation -> ZERO drift at any zoom!
		var bx: float = roundf(b_screen.x - b_sz.x * 0.5)
		var by: float = roundf(b_screen.y + 6.0 - lift)
		var in_view: bool = (
			bx + b_sz.x > 0.0
			and bx < clip_sz.x
			and by + b_sz.y > 0.0
			and by < clip_sz.y
		)
		if in_view and _mode == MapMode.MODE_TRANSPORT:
			by = clampf(by, 52.0, clip_sz.y - b_sz.y - 12.0)
		bn.position = Vector2(bx, by)
		bn.z_index = 20 if highlighted else 8
		bn.visible = in_view
		if in_view and i == card_banner_idx and i == _selected_banner_idx:
			bn.modulate.a = 0.0
		else:
			bn.modulate.a = 1.0
		if in_view:
			occupied.append(Rect2(Vector2(bx - 3.0, by - 2.0), b_sz + Vector2(6.0, 4.0)))

	# 4. Direct Crisp Pixel Facility Icons (100% zoom-invariant: BOTTOM edge locked 4px above auto-measured spire/roof peak!)
	for i: int in range(_facility_nodes.size()):
		var fn: Button = _facility_nodes[i]
		if _mode != MapMode.MODE_BROWSE or i >= _facilities.size():
			fn.visible = false
			continue
		var fac: Dictionary = _facilities[i]
		var min_z: float = float(fac.get("min_zoom", 0.42))
		if _zoom < min_z:
			fn.visible = false
			continue
		var uv_a: Array = fac.get("uv", [0.5, 0.5]) as Array
		var f_uv: Vector2 = Vector2(float(uv_a[0]), float(uv_a[1]))
		if not is_uv_revealed(f_uv):
			fn.visible = false
			continue
		var f_sc: Vector2 = _uv_to_screen(f_uv)
		var f_sz: Vector2 = Vector2(28.0, 28.0)
		fn.size = f_sz
		var f_hl: bool = (i == _hovered_fac_idx or i == _selected_fac_idx)
		var fx: float = roundf(f_sc.x - f_sz.x * 0.5)
		var fy: float = roundf(f_sc.y - f_sz.y - 4.0 - (2.0 if f_hl else 0.0))
		var in_bounds: bool = (
			fx >= 8.0
			and fx + f_sz.x <= clip_sz.x - 8.0
			and fy >= 46.0
			and fy + f_sz.y <= clip_sz.y - 8.0
		)
		if not in_bounds:
			fn.visible = false
			continue
		var f_rect: Rect2 = Rect2(Vector2(fx - 1.0, fy - 1.0), f_sz + Vector2(2.0, 2.0))
		var collides: bool = false
		if not f_hl:
			for occ: Rect2 in occupied:
				if occ.intersects(f_rect):
					collides = true
					break
		if collides:
			fn.visible = false
			continue
		fn.position = Vector2(fx, fy)
		fn.z_index = 18 if f_hl else 6
		fn.visible = true
		occupied.append(f_rect)

	_update_hover_card()


func _update_hover_card() -> void:
	if _hover_card == null:
		return

	if _mode == MapMode.MODE_TRANSPORT:
		_update_transport_card()
		return

	# MODE_BROWSE: Zero-prose tactical icon card!
	var show_fac: int = _hovered_fac_idx if _hovered_fac_idx >= 0 else (_selected_fac_idx if _hovered_banner_idx < 0 else -1)
	var show_ban: int = _hovered_banner_idx if _hovered_banner_idx >= 0 else (_selected_banner_idx if show_fac < 0 else -1)
	if _confirm_travel_btn != null:
		_confirm_travel_btn.visible = false

	if show_fac >= 0 and show_fac < _facilities.size():
		var fn: Button = _facility_nodes[show_fac]
		if not fn.visible:
			_hover_card.visible = false
			return
		var fac: Dictionary = _facilities[show_fac]
		var fid: StringName = StringName(str(fac.get("id", "")))
		var kind: String = str(fac.get("kind", "beacon"))
		_card_title.text = _strip_dev_prefix(str(fac.get("name_zh", fid)))
		_card_badge.text = str(FACILITY_KIND_ZH.get(kind, "地标"))
		_stats_row.visible = false
		_objective_lbl.visible = false
		var show_pin_btn: bool = (show_fac == _selected_fac_idx)
		if _pin_action_btn != null:
			_pin_action_btn.visible = show_pin_btn
			var pinned_here: bool = (_has_pin and _pin_region_id == fid)
			_pin_action_btn.text = "× 取消追踪标" if pinned_here else "★ 设为追踪标"
		_hover_card.mouse_filter = Control.MOUSE_FILTER_STOP if show_pin_btn else Control.MOUSE_FILTER_IGNORE
		_position_hover_card_beside(fn)
		return

	if show_ban >= 0 and show_ban < _major_regions.size():
		var bn: Button = _banner_nodes[show_ban]
		if not bn.visible:
			_hover_card.visible = false
			return
		var reg: Dictionary = _major_regions[show_ban]
		var rid: String = str(reg.get("id", ""))
		var canon: StringName = REGION_ID_TO_CANONICAL.get(rid, &"") as StringName
		var stats: Dictionary = _compute_region_tactical_stats(rid, canon)
		_card_title.text = _strip_dev_prefix(str(reg.get("name_zh", rid)))
		_card_badge.text = "探索 %d%%" % int(stats.get("explore_pct", 0))

		# Pure icon + number progress strip (zero prose walls!)
		var b_tot: int = int(stats.get("beacons_total", 0))
		var v_tot: int = int(stats.get("vaults_total", 0))
		var has_boss: bool = not str(stats.get("boss_label", "")).is_empty()
		_stats_row.visible = (b_tot > 0 or v_tot > 0 or has_boss)
		_beacon_stat.visible = b_tot > 0
		_beacon_lbl.text = "%d/%d" % [int(stats.get("beacons_done", 0)), b_tot]
		_vault_stat.visible = v_tot > 0
		_vault_lbl.text = "%d/%d" % [int(stats.get("vaults_done", 0)), v_tot]
		_boss_stat.visible = has_boss
		_boss_lbl.text = str(stats.get("boss_label", ""))

		var is_here: bool = (canon != &"" and canon == _player_region_id)
		_objective_lbl.visible = is_here
		if is_here:
			_objective_lbl.text = "● 当前所在"

		var show_pin_btn: bool = (show_ban == _selected_banner_idx)
		if _pin_action_btn != null:
			_pin_action_btn.visible = show_pin_btn
			var pinned_here: bool = (_has_pin and _pin_region_id == StringName(rid))
			_pin_action_btn.text = "× 取消追踪标" if pinned_here else "★ 设为追踪标"
		_hover_card.mouse_filter = Control.MOUSE_FILTER_STOP if show_pin_btn else Control.MOUSE_FILTER_IGNORE
		_position_hover_card_beside(bn)
		return

	_hover_card.visible = false
	_hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _compute_region_tactical_stats(rid: String, canon: StringName) -> Dictionary:
	var quota: Dictionary = REGION_PROGRESS_QUOTAS.get(rid, {"beacons": 3, "vaults": 1, "boss": "未知首领"}) as Dictionary
	var b_tot: int = int(quota.get("beacons", 0))
	var v_tot: int = int(quota.get("vaults", 0))
	var boss_name: String = str(quota.get("boss", ""))
	var b_done: int = 0
	var v_done: int = 0
	var boss_cleared: bool = false
	var gs: Node = _get_game_state()
	if gs != null:
		if canon != &"" and gs.has_method("is_region_cleared") and bool(gs.call("is_region_cleared", canon)):
			boss_cleared = true
			b_done = b_tot
		if gs.has_method("get_all_mechanism_states"):
			var ms: Dictionary = gs.call("get_all_mechanism_states") as Dictionary
			for mk: Variant in ms.keys():
				var mks: String = str(mk)
				var st_val: String = str(ms[mk])
				if st_val == "purified" or st_val == "cleared" or st_val == "active":
					if rid == "S1_wisteria_shallows" and mks.begins_with("G1"):
						b_done = mini(b_tot, b_done + 1)
					elif rid == "S2_wreckmist_strait" and mks.begins_with("G2"):
						b_done = mini(b_tot, b_done + 1)
					elif rid == "S3_star_core_crater" and mks.begins_with("G3"):
						b_done = mini(b_tot, b_done + 1)
	if rid == "L6_port_noctis_headland":
		b_done = maxi(1, b_done)
	var total_pts: int = maxi(1, b_tot + v_tot + (1 if not boss_name.is_empty() else 0))
	var done_pts: int = b_done + v_done + (1 if boss_cleared else 0)
	var pct: int = clampi(int(round(float(done_pts) * 100.0 / float(total_pts))), 0, 100)
	var boss_lbl: String = ""
	if not boss_name.is_empty():
		boss_lbl = "已肃清" if boss_cleared else "未讨伐"
	return {
		"explore_pct": pct,
		"beacons_done": b_done,
		"beacons_total": b_tot,
		"vaults_done": v_done,
		"vaults_total": v_tot,
		"boss_label": boss_lbl,
	}


func _update_transport_card() -> void:
	var idx: int = _selected_banner_idx if _selected_banner_idx >= 0 else _hovered_banner_idx
	if _pin_action_btn != null:
		_pin_action_btn.visible = false
	if idx < 0 or idx >= _transport_stations.size():
		_hover_card.visible = false
		if _confirm_travel_btn != null:
			_confirm_travel_btn.visible = false
		_hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var bn: Button = _banner_nodes[idx]
	if not bn.visible:
		_hover_card.visible = false
		return

	var st: Dictionary = _transport_stations[idx]
	var st_id: StringName = StringName(str(st.get("station_id", "")))
	var is_origin: bool = (st_id == _transport_origin_id and _transport_origin_id != &"")
	var unlocked: bool = bool(st.get("unlocked", true))
	var st_name: String = _strip_dev_prefix(str(st.get("name_zh", st.get("station_id", ""))))
	var cost_lbl: String = str(st.get("cost_label", "可直达"))

	_card_title.text = st_name
	_card_badge.text = "当前停靠" if is_origin else (cost_lbl if unlocked else "未通航")
	_stats_row.visible = false

	var arrival_txt: String = str(st.get("arrival_hint", ""))
	_objective_lbl.visible = not arrival_txt.is_empty()
	_objective_lbl.text = arrival_txt

	var can_confirm: bool = (idx == _selected_banner_idx and unlocked and not is_origin)
	if _confirm_travel_btn != null:
		_confirm_travel_btn.visible = can_confirm
		_confirm_travel_btn.text = str(TRANSPORT_TYPE_BTN_LABELS.get(_transport_type, "确认出发"))
	_hover_card.mouse_filter = Control.MOUSE_FILTER_STOP if can_confirm else Control.MOUSE_FILTER_IGNORE
	_position_hover_card_beside(bn)


func _position_hover_card_beside(anchor_btn: Button) -> void:
	_hover_card.visible = true
	_hover_card.reset_size()
	var card_sz: Vector2 = _hover_card.get_combined_minimum_size()
	card_sz.x = maxf(card_sz.x, 224.0)
	_hover_card.size = card_sz

	var clip_sz: Vector2 = _get_clip_size_safe()
	var margin: float = 14.0
	var b_pos: Vector2 = anchor_btn.position
	var b_sz: Vector2 = anchor_btn.size
	var cx: float
	var cy: float
	if _mode == MapMode.MODE_TRANSPORT:
		# Place Ferry/Carriage confirm card cleanly in the clear bottom-right ocean margin so destination island stays visible!
		cx = clip_sz.x - card_sz.x - 24.0
		cy = clip_sz.y - card_sz.y - 24.0
	else:
		cx = b_pos.x + b_sz.x + 10.0
		if cx + card_sz.x > clip_sz.x - margin:
			cx = b_pos.x - card_sz.x - 10.0
		cx = clampf(cx, margin, clip_sz.x - card_sz.x - margin)
		cy = b_pos.y + b_sz.y * 0.5 - card_sz.y * 0.5
		cy = clampf(cy, 54.0, clip_sz.y - card_sz.y - margin)
	_hover_card.position = Vector2(roundf(cx), roundf(cy))


func _on_banner_hovered(idx: int, entered: bool) -> void:
	if entered:
		_hovered_banner_idx = idx
		_hovered_fac_idx = -1
	elif _hovered_banner_idx == idx:
		_hovered_banner_idx = -1
	_layout_screen_markers()


func _on_banner_pressed(idx: int) -> void:
	if _mode == MapMode.MODE_TRANSPORT:
		if idx < 0 or idx >= _transport_stations.size():
			return
		_play_ui_sfx("ui_click", 0.04, -2.0)
		_selected_banner_idx = idx
		_hovered_banner_idx = idx
		_layout_screen_markers()
		return

	# MODE_BROWSE: NEVER teleports! Selects region tactical card (with 1-click Pin toggle).
	if idx < 0 or idx >= _major_regions.size():
		return
	_play_ui_sfx("ui_click", 0.04, -3.0)
	_selected_banner_idx = idx
	_selected_fac_idx = -1
	_layout_screen_markers()


func _on_facility_hovered(idx: int, entered: bool) -> void:
	if entered:
		_hovered_fac_idx = idx
		_hovered_banner_idx = -1
	elif _hovered_fac_idx == idx:
		_hovered_fac_idx = -1
	_layout_screen_markers()


func _on_facility_pressed(idx: int) -> void:
	if _mode != MapMode.MODE_BROWSE or idx < 0 or idx >= _facilities.size():
		return
	_play_ui_sfx("ui_click", 0.04, -3.0)
	_selected_fac_idx = idx
	_selected_banner_idx = -1
	_layout_screen_markers()


func _on_pin_action_pressed() -> void:
	if _mode != MapMode.MODE_BROWSE:
		return
	_play_ui_sfx("ui_click", 0.04, -2.0)
	if _selected_fac_idx >= 0 and _selected_fac_idx < _facilities.size():
		var fac: Dictionary = _facilities[_selected_fac_idx]
		var fid: StringName = StringName(str(fac.get("id", "")))
		var uv_a: Array = fac.get("uv", [0.5, 0.5]) as Array
		var clean_name: String = _strip_dev_prefix(str(fac.get("name_zh", fid)))
		if _has_pin and _pin_region_id == fid:
			clear_waypoint_pin()
		else:
			set_waypoint_pin(Vector2(float(uv_a[0]), float(uv_a[1])), clean_name, fid)
		return
	if _selected_banner_idx >= 0 and _selected_banner_idx < _major_regions.size():
		var reg: Dictionary = _major_regions[_selected_banner_idx]
		var rid: StringName = StringName(str(reg.get("id", "")))
		var uv_a: Array = reg.get("anchor_uv", [0.525, 0.460]) as Array
		var clean_name: String = _strip_dev_prefix(str(reg.get("name_zh", rid)))
		if _has_pin and _pin_region_id == rid:
			clear_waypoint_pin()
		else:
			set_waypoint_pin(Vector2(float(uv_a[0]), float(uv_a[1])), clean_name, rid)


func _on_confirm_travel_pressed() -> void:
	if _mode != MapMode.MODE_TRANSPORT:
		return
	if _selected_banner_idx < 0 or _selected_banner_idx >= _transport_stations.size():
		return
	var st: Dictionary = _transport_stations[_selected_banner_idx]
	var st_id: StringName = StringName(str(st.get("station_id", "")))
	if st_id == _transport_origin_id or not bool(st.get("unlocked", true)):
		return
	_play_ui_sfx("ui_click", 0.02, -1.0)
	var target_reg: StringName = StringName(str(st.get("canonical_region", st.get("region_id", ""))))
	var target_scene: String = str(st.get("target_scene", ""))
	var spawn_tag: StringName = StringName(str(st.get("spawn_tag", "")))
	_selected_banner_idx = -1
	_hover_card.visible = false
	transport_selected.emit(_transport_type, st_id, target_reg, target_scene, spawn_tag)


func set_waypoint_pin(uv: Vector2, label: String, region_id: StringName = &"") -> void:
	_has_pin = true
	_pin_uv = Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0))
	_pin_label = label.strip_edges()
	_pin_region_id = region_id
	_layout_screen_markers()
	waypoint_changed.emit(_pin_region_id, _pin_uv, _pin_label)


func clear_waypoint_pin() -> void:
	var had: bool = _has_pin
	_has_pin = false
	_pin_uv = Vector2.ZERO
	_pin_label = ""
	_pin_region_id = &""
	_layout_screen_markers()
	if had:
		waypoint_changed.emit(&"", Vector2.ZERO, "")


func has_waypoint_pin() -> bool:
	return _has_pin


func get_waypoint_pin() -> Dictionary:
	return {
		"active": _has_pin,
		"region_id": _pin_region_id,
		"uv": _pin_uv,
		"label": _pin_label,
	}


func get_map_mode() -> MapMode:
	return _mode


func set_atlas_preview(target_zoom: float, focus_uv: Vector2, select_id: String = "") -> void:
	## Deterministic preview helper for automated 1x 1280x720 OpenGL3 verification.
	_hovered_banner_idx = -1
	_hovered_fac_idx = -1
	_selected_banner_idx = -1
	_selected_fac_idx = -1
	_center_on_uv(focus_uv, target_zoom)
	if select_id != "":
		if _mode == MapMode.MODE_TRANSPORT:
			for i: int in range(_transport_stations.size()):
				if str(_transport_stations[i].get("station_id", "")) == select_id:
					_selected_banner_idx = i
					_hovered_banner_idx = i
					break
		else:
			for i: int in range(_major_regions.size()):
				if str(_major_regions[i].get("id", "")) == select_id:
					_selected_banner_idx = i
					_hovered_banner_idx = i
					break
			if _selected_banner_idx < 0:
				for j: int in range(_facilities.size()):
					if str(_facilities[j].get("id", "")) == select_id:
						_selected_fac_idx = j
						_hovered_fac_idx = j
						break
	_layout_screen_markers()


func is_uv_revealed(uv: Vector2) -> bool:
	if _fog_revealed.size() != FOG_GRID_W * FOG_GRID_H:
		return false
	var gx: int = clampi(int(uv.x * float(FOG_GRID_W)), 0, FOG_GRID_W - 1)
	var gy: int = clampi(int(uv.y * float(FOG_GRID_H)), 0, FOG_GRID_H - 1)
	return _fog_revealed[gy * FOG_GRID_W + gx] > 64


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _is_region_unlocked_safe(reg_id: StringName) -> bool:
	if reg_id == &"" or reg_id == &"port_noctis":
		return true
	var gs: Node = _get_game_state()
	if gs == null:
		return reg_id == &"wisteria_shallows"
	var rdata: RegionData = ContentRegistry.get_region(reg_id)
	if rdata == null:
		return reg_id == &"wisteria_shallows"
	return bool(gs.call("is_region_unlocked", rdata))


func open_map(
	region_id: StringName,
	player_uv: Vector2,
	_allow_travel_ignored: bool = false,
	footprints: Array[Vector2] = [],
	focus_anchor_id: StringName = &""
) -> void:
	## Always opens in pure MODE_BROWSE centered on Yao at 0.88x local viewport (drag across 10240x10240!).
	if _loaded_manifest_path == "" and FileAccess.file_exists(DEFAULT_ATLAS_MANIFEST):
		load_manifest(DEFAULT_ATLAS_MANIFEST)
	_mode = MapMode.MODE_BROWSE
	_transport_type = &""
	_transport_origin_id = &""
	_transport_stations.clear()
	_player_region_id = region_id
	_player_uv = Vector2(clampf(player_uv.x, 0.0, 1.0), clampf(player_uv.y, 0.0, 1.0))
	_footprint_uvs = footprints.duplicate()
	_hovered_banner_idx = -1
	_hovered_fac_idx = -1
	_selected_banner_idx = -1
	_selected_fac_idx = -1
	_hover_card.visible = false
	if _transport_mode_pill != null:
		_transport_mode_pill.visible = false
	if _confirm_travel_btn != null:
		_confirm_travel_btn.visible = false
	if _esc_hint_btn != null:
		_esc_hint_btn.text = "[ESC] 关闭地图"
	_bind_active_banners()
	_bind_facility_icons()
	sync_fog_from_game_progression()
	visible = true
	_map_canvas.visible = true
	_map_canvas.size = _full_size
	_fog_rect.visible = true
	_footprint_line.visible = true
	# Open at local 0.88x viewport centered right on Yao (player drags & zooms freely across 10240x10240!)
	var open_z: float = float(_manifest.get("default_open_zoom", DEFAULT_OPEN_ZOOM))
	_center_on_uv(_player_uv, open_z)
	_update_footprints()

	if focus_anchor_id != &"":
		for i: int in range(_major_regions.size()):
			if StringName(str(_major_regions[i].get("id", ""))) == focus_anchor_id:
				_selected_banner_idx = i
				_layout_screen_markers()
				break
	FocusLoopHelper.wire_overlay_tree(self, 3, false)


func open_transport_picker(
	transport_type: StringName,
	origin_station_id: StringName,
	stations: Array[Dictionary],
	player_uv: Vector2,
	current_region_id: StringName = &"port_noctis"
) -> void:
	## Opened ONLY by in-world physical NPC/vehicle/sigil (Ferry, Carriage, Ancient Star-Disk).
	if _loaded_manifest_path == "" and FileAccess.file_exists(DEFAULT_ATLAS_MANIFEST):
		load_manifest(DEFAULT_ATLAS_MANIFEST)
	_mode = MapMode.MODE_TRANSPORT
	_transport_type = transport_type
	_transport_origin_id = origin_station_id
	_transport_stations = stations.duplicate(true)
	_player_region_id = current_region_id
	_player_uv = Vector2(clampf(player_uv.x, 0.0, 1.0), clampf(player_uv.y, 0.0, 1.0))
	_footprint_uvs.clear()
	_hovered_banner_idx = -1
	_hovered_fac_idx = -1
	_selected_banner_idx = -1
	_selected_fac_idx = -1
	_hover_card.visible = false
	if _transport_mode_pill != null:
		_transport_mode_pill.visible = true
	if _transport_mode_label != null:
		_transport_mode_label.text = str(TRANSPORT_TYPE_HEADERS.get(transport_type, "实体交通 · 请选择目的地"))
	if _esc_hint_btn != null:
		_esc_hint_btn.text = "[ESC] 取消出发"
	_bind_active_banners()
	sync_fog_from_game_progression()
	visible = true
	_map_canvas.visible = true
	_map_canvas.size = _full_size
	_fog_rect.visible = true
	_footprint_line.visible = false
	_center_on_transport_stations()
	FocusLoopHelper.wire_overlay_tree(self, 3, false)


func _center_on_transport_stations() -> void:
	## Frame ONLY reachable/unlocked/discovered stations cleanly so camera never zooms out into empty fog!
	var min_u: float = _player_uv.x
	var max_u: float = _player_uv.x
	var min_v: float = _player_uv.y
	var max_v: float = _player_uv.y
	for st: Dictionary in _transport_stations:
		var st_id: StringName = StringName(str(st.get("station_id", "")))
		var st_unlocked: bool = bool(st.get("unlocked", true))
		var uv_a: Array = st.get("banner_uv", st.get("anchor_uv", [0.5, 0.5])) as Array
		if uv_a.size() < 2:
			continue
		var st_uv: Vector2 = Vector2(float(uv_a[0]), float(uv_a[1]))
		if not st_unlocked and st_id != _transport_origin_id and not is_uv_revealed(st_uv):
			continue
		min_u = minf(min_u, st_uv.x)
		max_u = maxf(max_u, st_uv.x)
		min_v = minf(min_v, st_uv.y)
		max_v = maxf(max_v, st_uv.y)
	var clip_sz: Vector2 = _get_clip_size_safe()
	var span_px_x: float = maxf(540.0, (max_u - min_u) * _full_size.x)
	var span_px_y: float = maxf(360.0, (max_v - min_v) * _full_size.y)
	var fit_z_x: float = (clip_sz.x * 0.52) / span_px_x
	var fit_z_y: float = (clip_sz.y * 0.52) / span_px_y
	var target_z: float = clampf(minf(fit_z_x, fit_z_y), _get_min_zoom(), 0.72)
	_center_on_uv(Vector2((min_u + max_u) * 0.5, (min_v + max_v) * 0.5), target_z)


func compute_world_to_map_uv(
	world_pos: Vector2,
	stage_bounds: Rect2,
	region_anchors: Array[Dictionary] = []
) -> Vector2:
	if region_anchors.size() >= 3:
		var weighted_uv: Vector2 = Vector2.ZERO
		var total_w: float = 0.0
		for a: Dictionary in region_anchors:
			var wp_v: Variant = a.get("world_pos", Vector2.ZERO)
			var uv_v: Variant = a.get("uv", Vector2(0.5, 0.5))
			var wp: Vector2 = wp_v as Vector2 if wp_v is Vector2 else Vector2.ZERO
			var uv: Vector2 = uv_v as Vector2 if uv_v is Vector2 else Vector2(0.5, 0.5)
			var d: float = world_pos.distance_to(wp)
			if d < 4.0:
				return uv
			var w: float = 1.0 / (d * d)
			weighted_uv += uv * w
			total_w += w
		if total_w > 0.0:
			return Vector2(
				clampf(weighted_uv.x / total_w, 0.0, 1.0),
				clampf(weighted_uv.y / total_w, 0.0, 1.0)
			)

	var nx: float = clampf(
		(world_pos.x - stage_bounds.position.x) / maxf(1.0, stage_bounds.size.x), 0.0, 1.0
	)
	var ny: float = clampf(
		(world_pos.y - stage_bounds.position.y) / maxf(1.0, stage_bounds.size.y), 0.0, 1.0
	)
	var sub_rect: Rect2 = _get_region_uv_rect(_player_region_id)
	return Vector2(sub_rect.position.x + nx * sub_rect.size.x, sub_rect.position.y + ny * sub_rect.size.y)


func _get_region_uv_rect(region_id: StringName) -> Rect2:
	if region_id == &"port_noctis":
		return Rect2(0.475, 0.395, 0.130, 0.175)
	if region_id == &"wreckmist_bay":
		return Rect2(0.56, 0.56, 0.21, 0.29)
	if region_id == &"sol_crater":
		return Rect2(0.74, 0.38, 0.24, 0.31)
	return Rect2(0.58, 0.24, 0.17, 0.18)


func _mark_fog_circle_raw(center_uv: Vector2, radius_uv: float) -> void:
	if _fog_revealed.size() != FOG_GRID_W * FOG_GRID_H:
		return
	var cx: float = center_uv.x * float(FOG_GRID_W)
	var cy: float = center_uv.y * float(FOG_GRID_H)
	var rx: float = maxf(4.0, radius_uv * float(FOG_GRID_W))
	var ry: float = maxf(4.0, radius_uv * float(FOG_GRID_H))
	for gy: int in range(FOG_GRID_H):
		var dy: float = (float(gy) + 0.5 - cy) / ry
		for gx: int in range(FOG_GRID_W):
			var dx: float = (float(gx) + 0.5 - cx) / rx
			var r2: float = dx * dx + dy * dy
			if r2 <= 1.0:
				var u_lin: float = clampf((1.0 - sqrt(r2)) / 0.62, 0.0, 1.0)
				# C2 smoothstep falloff -> silky distance gradient with ZERO 256x256 polygonal facets at high zoom!
				var u_smooth: float = u_lin * u_lin * (3.0 - 2.0 * u_lin)
				var strength: int = clampi(int(round(u_smooth * 255.0)), 0, 255)
				var idx: int = gy * FOG_GRID_W + gx
				if strength > _fog_revealed[idx]:
					_fog_revealed[idx] = strength


func _mark_fog_rect_raw(uv_rect: Rect2) -> void:
	if _fog_revealed.size() != FOG_GRID_W * FOG_GRID_H:
		return
	var x0: int = clampi(int(floor(uv_rect.position.x * float(FOG_GRID_W))), 0, FOG_GRID_W - 1)
	var x1: int = clampi(
		int(ceil((uv_rect.position.x + uv_rect.size.x) * float(FOG_GRID_W))), 0, FOG_GRID_W
	)
	var y0: int = clampi(int(floor(uv_rect.position.y * float(FOG_GRID_H))), 0, FOG_GRID_H - 1)
	var y1: int = clampi(
		int(ceil((uv_rect.position.y + uv_rect.size.y) * float(FOG_GRID_H))), 0, FOG_GRID_H
	)
	for gy: int in range(y0, y1):
		for gx: int in range(x0, x1):
			_fog_revealed[gy * FOG_GRID_W + gx] = 255


func reveal_fog_circle(center_uv: Vector2, radius_uv: float) -> void:
	if _fog_image == null:
		return
	_mark_fog_circle_raw(center_uv, radius_uv)
	_rebuild_fog_texture()


func sync_fog_from_game_progression() -> void:
	if _fog_image == null:
		return
	# Organic multi-lobe reveal fully clearing Port Noctis crescent peninsula + NW Sanctum + immediate roads!
	_mark_fog_circle_raw(Vector2(0.520, 0.460), 0.095)
	_mark_fog_circle_raw(Vector2(0.465, 0.480), 0.072)
	_mark_fog_circle_raw(Vector2(0.488, 0.398), 0.068)
	_mark_fog_circle_raw(Vector2(0.586, 0.432), 0.068)
	_mark_fog_circle_raw(Vector2(0.534, 0.554), 0.070)
	var gs: Node = _get_game_state()
	for rid: StringName in [&"wisteria_shallows", &"wreckmist_bay", &"sol_crater"]:
		if not _is_region_unlocked_safe(rid):
			continue
		var cleared: bool = (
			gs != null and gs.has_method("is_region_cleared") and bool(gs.call("is_region_cleared", rid))
		)
		if cleared:
			_mark_fog_rect_raw(_get_region_uv_rect(rid))
		elif rid == &"wisteria_shallows":
			_mark_fog_circle_raw(Vector2(0.625, 0.365), 0.068)
			_mark_fog_circle_raw(Vector2(0.675, 0.335), 0.072)
			_mark_fog_circle_raw(Vector2(0.708, 0.292), 0.056)
		else:
			var entry_uv: Vector2 = REGION_ENTRY_UVS.get(rid, Vector2(0.655, 0.335)) as Vector2
			_mark_fog_circle_raw(entry_uv, 0.095)
	_mark_fog_circle_raw(_player_uv, 0.072)
	for f_uv: Vector2 in _footprint_uvs:
		_mark_fog_circle_raw(f_uv, 0.050)
	_rebuild_fog_texture()


func export_fog_base64() -> String:
	var expected: int = FOG_GRID_W * FOG_GRID_H
	if _fog_revealed.size() != expected:
		return ""
	var packed_len: int = int(ceil(float(expected) / 8.0))
	var bits := PackedByteArray()
	bits.resize(packed_len)
	bits.fill(0)
	for i: int in range(expected):
		if _fog_revealed[i] > 64:
			bits[i >> 3] = bits[i >> 3] | (1 << (i & 7))
	return Marshalls.raw_to_base64(bits)


func import_fog_base64(b64: String) -> bool:
	if b64.is_empty():
		return false
	var bits: PackedByteArray = Marshalls.base64_to_raw(b64)
	var expected: int = FOG_GRID_W * FOG_GRID_H
	var packed_len: int = int(ceil(float(expected) / 8.0))
	if bits.size() < packed_len:
		return false
	_fog_revealed.resize(expected)
	for i: int in range(expected):
		_fog_revealed[i] = 255 if (bits[i >> 3] & (1 << (i & 7))) != 0 else 0
	_rebuild_fog_texture()
	return true


func sync_mechanism_states(_states: Dictionary) -> void:
	sync_fog_from_game_progression()


func _rebuild_fog_texture() -> void:
	if _fog_image == null or _fog_texture == null:
		return
	var min_x: int = FOG_GRID_W
	var max_x: int = 0
	var min_y: int = FOG_GRID_H
	var max_y: int = 0
	for gy: int in range(FOG_GRID_H):
		for gx: int in range(FOG_GRID_W):
			var raw_v: int = _fog_revealed[gy * FOG_GRID_W + gx]
			var rev: float = float(raw_v) / 255.0
			# Store pure discovery strength in R channel; world_fog_of_war.gdshader renders opaque clouds!
			_fog_image.set_pixel(gx, gy, Color(rev, rev, rev, 1.0))
			if raw_v > 64:
				min_x = mini(min_x, gx)
				max_x = maxi(max_x, gx)
				min_y = mini(min_y, gy)
				max_y = maxi(max_y, gy)
	if max_x >= min_x and max_y >= min_y:
		_revealed_uv_bounds = Rect2(
			float(min_x) / float(FOG_GRID_W),
			float(min_y) / float(FOG_GRID_H),
			maxf(0.12, float(max_x - min_x + 1) / float(FOG_GRID_W)),
			maxf(0.12, float(max_y - min_y + 1) / float(FOG_GRID_H))
		)
	_fog_texture.update(_fog_image)
	if _fog_rect != null:
		_fog_rect.visible = true
	if _details_canvas != null:
		_details_canvas.refresh_fog_mask()


func _center_on_uv(uv: Vector2, target_zoom: float) -> void:
	var clip_sz: Vector2 = _get_clip_size_safe()
	var min_z: float = _get_min_zoom()
	_zoom = clampf(target_zoom, min_z, MAX_ZOOM)
	var p_px: Vector2 = Vector2(uv.x * _full_size.x, uv.y * _full_size.y)
	_pan_offset = clip_sz * 0.5 - p_px * _zoom
	_clamp_pan_offset()
	_apply_canvas_transform()


func _clamp_pan_offset() -> void:
	var clip_sz: Vector2 = _get_clip_size_safe()
	var scaled: Vector2 = _full_size * _zoom
	if scaled.x <= clip_sz.x:
		_pan_offset.x = (clip_sz.x - scaled.x) * 0.5
	else:
		_pan_offset.x = clampf(_pan_offset.x, clip_sz.x - scaled.x, 0.0)
	if scaled.y <= clip_sz.y:
		_pan_offset.y = (clip_sz.y - scaled.y) * 0.5
	else:
		_pan_offset.y = clampf(_pan_offset.y, clip_sz.y - scaled.y, 0.0)


func _apply_canvas_transform() -> void:
	_map_canvas.scale = Vector2(_zoom, _zoom)
	_map_canvas.position = _pan_offset
	_layout_screen_markers()


func _update_footprints() -> void:
	var p_px: Vector2 = Vector2(_player_uv.x * _full_size.x, _player_uv.y * _full_size.y)
	_footprint_line.clear_points()
	for f_uv: Vector2 in _footprint_uvs:
		_footprint_line.add_point(Vector2(f_uv.x * _full_size.x, f_uv.y * _full_size.y))
	if _footprint_uvs.size() > 0:
		_footprint_line.add_point(p_px)


func _find_nearest_region_label(uv: Vector2) -> Dictionary:
	var best_dist: float = 999.0
	var best_name: String = "追踪点"
	var best_id: StringName = &""
	for reg: Dictionary in _major_regions:
		var a: Array = reg.get("anchor_uv", [0.5, 0.5]) as Array
		var d: float = uv.distance_to(Vector2(float(a[0]), float(a[1])))
		if d < best_dist:
			best_dist = d
			best_name = _strip_dev_prefix(str(reg.get("name_zh", "")))
			best_id = StringName(str(reg.get("id", "")))
	return {"label": best_name, "region_id": best_id}


func _on_map_clip_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_moved = false
				_drag_start_pos = mb.position
				_drag_last_pos = mb.position
			else:
				_is_dragging = false
				if not _drag_moved:
					_selected_banner_idx = -1
					_selected_fac_idx = -1
					_layout_screen_markers()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and _mode == MapMode.MODE_BROWSE:
			_play_ui_sfx("ui_click", 0.05, -4.0)
			if _has_pin:
				var pin_sc: Vector2 = _uv_to_screen(_pin_uv)
				if pin_sc.distance_to(mb.position) <= 28.0:
					clear_waypoint_pin()
					return
			var click_uv: Vector2 = _screen_to_uv(mb.position)
			var info: Dictionary = _find_nearest_region_label(click_uv)
			set_waypoint_pin(click_uv, str(info.get("label", "追踪点")), info.get("region_id", &"") as StringName)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by_wheel(1.18, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by_wheel(1.0 / 1.18, mb.position)
	elif event is InputEventMouseMotion and _is_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.position.distance_to(_drag_start_pos) > 4.0:
			_drag_moved = true
		_pan_offset += mm.position - _drag_last_pos
		_drag_last_pos = mm.position
		_clamp_pan_offset()
		_apply_canvas_transform()


func zoom_by_wheel(factor: float, local_pt: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var pt: Vector2 = local_pt
	if pt.x < 0.0 or pt.y < 0.0:
		pt = _get_clip_size_safe() * 0.5
	var old_zoom: float = _zoom
	var new_zoom: float = clampf(_zoom * factor, _get_min_zoom(), MAX_ZOOM)
	if absf(new_zoom - old_zoom) < 0.0005:
		return
	var map_pt: Vector2 = (pt - _pan_offset) / old_zoom
	_zoom = new_zoom
	_pan_offset = pt - map_pt * _zoom
	_clamp_pan_offset()
	_apply_canvas_transform()


func _play_ui_sfx(sfx_name: String, pitch_var: float = 0.04, db: float = -2.0) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx_named"):
		am.call("play_sfx_named", sfx_name, "SFX_UI", pitch_var, db)


func _on_close_pressed() -> void:
	close_pressed.emit()
