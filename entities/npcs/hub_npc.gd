class_name HubNpc
extends WorldActor25D
## Universal Living-Harbor Hub NPC entity (4-Dir Low Top-Down + Dual-Idle + Routine Patrol).
## - Anti-deadlock foot physics: collision_layer=0, collision_mask=1 (never traps player in stairs/alleys)
## - Default facing is ALWAYS south (toward camera); turns to face player ONLY during dialogue
## - Supports 4-dir breathing idle (Idle A), on-demand MiniMax secondary idle (Idle B, periodic or on player pass-by),
##   and 4-dir walk animation for patrolling / commuting / routine NPCs
## - Portrait resolution prefers 128x128 HD pixel portraits matched 1:1 to NPC ID or citizen archetype

signal npc_interacted(npc_data: Dictionary, npc_node: HubNpc)

const GROUP_HUB_NPCS: StringName = &"hub_npcs"
const DEFAULT_INTERACT_RADIUS: float = 46.0
const PATROL_SPEED_PX: float = 32.0
const PATROL_PAUSE_MIN: float = 4.0
const PATROL_PAUSE_MAX: float = 6.0
const PROXIMITY_REACT_RADIUS_PX: float = 124.0
const PROXIMITY_REACT_COOLDOWN_SEC: float = 14.0
const ALT_IDLE_INTERVAL_MIN_SEC: float = 8.0
const ALT_IDLE_INTERVAL_MAX_SEC: float = 15.0
const IDLE_FPS: float = 4.5
const WALK_FPS: float = 7.5
const ALT_IDLE_FPS: float = 8.0
const QUEST_MARKER_BASE_Y: float = -78.0
const CARDINAL_DIRS: Array[StringName] = [&"south", &"north", &"east", &"west"]
const TEX_QUEST_EXCLAIM: Texture2D = preload("res://ui/theme/textures/ui_quest_exclaim_anim_24x36.png")
const TEX_QUEST_QUESTION: Texture2D = preload("res://ui/theme/textures/ui_quest_question_anim_24x36.png")

const FALLBACK_PORTRAIT_CITIZEN: Texture2D = preload("res://assets/portraits/portrait_citizen_carpenter_cai_128x128.png")
const FALLBACK_PORTRAIT_FEMALE: Texture2D = preload("res://assets/portraits/portrait_citizen_herb_girl_128x128.png")
const FALLBACK_PORTRAIT_SCHOLAR: Texture2D = preload("res://assets/portraits/portrait_citizen_scribe_chao_128x128.png")
const FALLBACK_PORTRAIT_SAILOR: Texture2D = preload("res://assets/portraits/portrait_citizen_dock_porter_128x128.png")

const PORTRAIT_CITIZEN_ARCHETYPE_IDS: Array[String] = [
	"citizen_nun_jinggu",
	"citizen_oil_merchant_zhou",
	"citizen_painter_old",
	"citizen_locksmith_lei",
	"citizen_dock_porter",
	"citizen_herb_girl",
	"citizen_baker_tan",
	"citizen_carpenter_cai",
	"citizen_scribe_chao",
	"citizen_peddler_xiyan",
	"citizen_chronicler_tide",
	"citizen_cellar_keeper",
]

const CITIZEN_ARCHETYPE_IDS: Array[String] = [
	# Original 12 (with dedicated 128x128 portraits)
	"citizen_nun_jinggu",          # 0
	"citizen_oil_merchant_zhou",   # 1
	"citizen_painter_old",         # 2
	"citizen_locksmith_lei",       # 3
	"citizen_dock_porter",         # 4
	"citizen_herb_girl",           # 5
	"citizen_baker_tan",           # 6
	"citizen_carpenter_cai",       # 7
	"citizen_scribe_chao",         # 8
	"citizen_peddler_xiyan",       # 9
	"citizen_chronicler_tide",     # 10
	"citizen_cellar_keeper",       # 11
	# Batch 4 Port Noctis Core Missing Roles (14)
	"citizen_council_guard",       # 12
	"citizen_harbor_child",        # 13
	"citizen_musician_qinghe",     # 14
	"citizen_elder_woman",         # 15
	"citizen_storyteller_elder",   # 16
	"citizen_veteran_hunter",      # 17
	"citizen_smuggler_shadow",     # 18
	"citizen_council_merchant",    # 19
	"citizen_seamstress_wan",      # 20
	"citizen_stonemason_qiao",     # 21
	"citizen_alchemist_ziyan",     # 22
	"citizen_informant_rat",       # 23
	"citizen_clock_apprentice",    # 24
	"citizen_dock_veteran",        # 25
	# Batch 4 Harbor & Town Life Expansion (12)
	"citizen_flower_girl",         # 26
	"citizen_blacksmith_master",   # 27
	"citizen_fortune_teller",      # 28
	"citizen_fishwife_lin",        # 29
	"citizen_drunk_sailor",        # 30
	"citizen_noble_lady",          # 31
	"citizen_street_acrobat",      # 32
	"citizen_tea_server",          # 33
	"citizen_lighthouse_keeper",   # 34
	"citizen_young_knight",        # 35
	"citizen_harbor_girl_child",   # 36
	"citizen_shrine_priest",       # 37
]

## Multi-biome & quadruped animal packs (loaded via explicit `visual_archetype`)
const BIOME_AND_ANIMAL_ARCHETYPE_IDS: Array[String] = [
	"npc_black_cat_envoy",
	"npc_harbor_hound",
	"citizen_xianxia_disciple",
	"citizen_xianxia_sage",
	"citizen_xianxia_maiden",
	"citizen_ferryman_bamboo",
	"citizen_autumn_traveler",
	"citizen_tea_monk",
	"citizen_lantern_artisan",
	"citizen_foreign_envoy",
]

const BESPOKE_GENERIC_POOL: Array[int] = [
	9, 10, 11, 6, 7, 8, 1, 3, 4, 5,
	26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37,
]

@export var preset_npc_id: String = ""
@export var interact_radius: float = DEFAULT_INTERACT_RADIUS
@export var default_facing: StringName = &"south"

var npc_data: Dictionary = {}
var _slot_index: int = 0
var _visual_archetype_id: String = ""
var _anim_frames: Array[Texture2D] = []
var _dir_idle_frames: Dictionary = {}
var _dir_walk_frames: Dictionary = {}
var _alt_idle_frames: Dictionary = {}
var _is_4dir: bool = false
var _current_facing: StringName = &"south"
var _in_dialogue: bool = false
var _playing_alt_idle: bool = false
var _alt_idle_elapsed: float = 0.0
var _alt_idle_cooldown: float = 9.0
var _proximity_react_cooldown: float = 0.0
var _was_player_nearby: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _crowd_atlas: Texture2D = null
var _atlas_col: int = -1
var _anim_time: float = 0.0
var _quest_marker_type: String = ""

# Living patrol / routine + anti-deadlock yield state
var _patrol_points: Array[Vector2] = []
var _patrol_idx: int = 0
var _patrol_pause_timer: float = 0.0
var _player_yielding: bool = false
var _cached_player: Node2D = null

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _shadow: Sprite2D = $ShadowSprite
@onready var _name_label: Label = $NameLabel
@onready var _foot_col: CollisionShape2D = $FootCollision
@onready var _yield_area: Area2D = $PlayerSenseArea
@onready var _interact_zone: InteractableZone = $InteractZone
@onready var _bark_bubble: PanelContainer = $BarkBubble
@onready var _quest_marker: Sprite2D = $QuestMarker


func _ready() -> void:
	_enforce_actor_ysort_contract()
	add_to_group(GROUP_HUB_NPCS)
	# Hard-lock anti-deadlock collision mask: never blocks player (layer=0), avoids walls (mask=1)
	collision_layer = 0
	collision_mask = 1
	if _interact_zone != null:
		_interact_zone.position = Vector2.ZERO
		_interact_zone.set_interaction_radius(interact_radius)
		if not _interact_zone.interacted.is_connected(_on_zone_interacted):
			_interact_zone.interacted.connect(_on_zone_interacted)
	if _yield_area != null:
		if not _yield_area.body_entered.is_connected(_on_yield_body_entered):
			_yield_area.body_entered.connect(_on_yield_body_entered)
		if not _yield_area.body_exited.is_connected(_on_yield_body_exited):
			_yield_area.body_exited.connect(_on_yield_body_exited)
	if _bark_bubble != null:
		_bark_bubble.visible = false
	if npc_data.is_empty():
		deactivate()


func _physics_process(delta: float) -> void:
	if not visible or npc_data.is_empty():
		return
	if _patrol_points.size() >= 2 and not _player_yielding and not _in_dialogue and (not _is_4dir or not _dir_walk_frames.is_empty()):
		if _patrol_pause_timer > 0.0:
			_patrol_pause_timer = maxf(0.0, _patrol_pause_timer - delta)
			velocity = Vector2.ZERO
			if _is_4dir and _current_facing != default_facing:
				_current_facing = default_facing
		else:
			var target: Vector2 = _patrol_points[_patrol_idx]
			var to_target: Vector2 = target - position
			if to_target.length() <= 6.0:
				position = target
				velocity = Vector2.ZERO
				_patrol_idx = (_patrol_idx + 1) % _patrol_points.size()
				var phase_frac: float = float((_slot_index * 37 + _patrol_idx * 19) % 100) / 100.0
				_patrol_pause_timer = lerpf(PATROL_PAUSE_MIN, PATROL_PAUSE_MAX, phase_frac)
				if _is_4dir:
					_current_facing = default_facing
			else:
				_playing_alt_idle = false
				velocity = to_target.normalized() * PATROL_SPEED_PX
				if _is_4dir:
					_current_facing = vector_to_cardinal(velocity)
					if _sprite != null:
						_sprite.flip_h = false
				elif _sprite != null and absf(velocity.x) > 1.0:
					_sprite.flip_h = velocity.x < 0.0
				move_and_slide()
	else:
		velocity = Vector2.ZERO


func _process(delta: float) -> void:
	if not visible or _sprite == null:
		return
	_anim_time += delta
	_tick_player_proximity_and_alt_idle(delta)

	if _is_4dir:
		_sprite.flip_h = false
		var is_moving: bool = velocity.length_squared() > 1.0
		var active_frames: Array[Texture2D] = []
		var fps: float = IDLE_FPS
		if is_moving and _dir_walk_frames.has(_current_facing):
			active_frames = _dir_walk_frames[_current_facing] as Array[Texture2D]
			fps = WALK_FPS
		elif _playing_alt_idle and _alt_idle_frames.has(_current_facing):
			active_frames = _alt_idle_frames[_current_facing] as Array[Texture2D]
			fps = ALT_IDLE_FPS
		elif _dir_idle_frames.has(_current_facing):
			active_frames = _dir_idle_frames[_current_facing] as Array[Texture2D]
		elif _dir_idle_frames.has(&"south"):
			active_frames = _dir_idle_frames[&"south"] as Array[Texture2D]
		if not active_frames.is_empty():
			var f_idx: int = 0
			if _playing_alt_idle and not is_moving:
				f_idx = int(floor(_alt_idle_elapsed * fps))
				if f_idx >= active_frames.size():
					_playing_alt_idle = false
					_alt_idle_elapsed = 0.0
					_alt_idle_cooldown = _rng.randf_range(ALT_IDLE_INTERVAL_MIN_SEC, ALT_IDLE_INTERVAL_MAX_SEC)
					active_frames = _dir_idle_frames.get(_current_facing, active_frames) as Array[Texture2D]
					f_idx = 0
			else:
				f_idx = int(floor((_anim_time + float(_slot_index) * 0.27) * fps)) % active_frames.size()
			var tex: Texture2D = active_frames[f_idx]
			if tex != null and _sprite.texture != tex:
				_sprite.texture = tex
	elif not _anim_frames.is_empty():
		var f_idx: int = int(floor((_anim_time + float(_slot_index) * 0.27) * IDLE_FPS)) % _anim_frames.size()
		var tex: Texture2D = _anim_frames[f_idx]
		if tex != null and _sprite.texture != tex:
			_sprite.texture = tex
	elif _atlas_col >= 0 and _crowd_atlas != null:
		var row: int = int(floor((_anim_time + float(_slot_index) * 0.35) * 2.5)) % 2
		_sprite.region_rect = Rect2(float(_atlas_col * 64), float(row * 64), 64.0, 64.0)

	if _quest_marker != null and not _quest_marker_type.is_empty():
		var show_marker: bool = true
		if _interact_zone != null and _interact_zone.is_actor_in_range():
			show_marker = false
		_quest_marker.visible = show_marker
		if show_marker:
			_quest_marker.frame = int(floor((_anim_time + float(_slot_index) * 0.17) * 10.0)) % 12
			_quest_marker.position.y = QUEST_MARKER_BASE_Y + round(sin(_anim_time * 4.2 + float(_slot_index)) * 2.5)


func _tick_player_proximity_and_alt_idle(delta: float) -> void:
	if _bark_bubble != null and _bark_bubble.visible:
		_bark_bubble.visible = false
	if _proximity_react_cooldown > 0.0:
		_proximity_react_cooldown = maxf(0.0, _proximity_react_cooldown - delta)
	if _playing_alt_idle:
		_alt_idle_elapsed += delta
		return
	if _in_dialogue or velocity.length_squared() > 1.0:
		return
	if not _is_4dir or not _alt_idle_frames.has(_current_facing):
		return

	# Periodic natural secondary idle trigger (e.g., vendor hawking / artisan tinkering)
	_alt_idle_cooldown -= delta
	if _alt_idle_cooldown <= 0.0:
		_start_alt_idle()
		return

	# Optional pass-by trigger when player strolls past the NPC
	if _cached_player == null or not is_instance_valid(_cached_player):
		var tree: SceneTree = get_tree()
		if tree != null:
			var pnode: Node = tree.get_first_node_in_group("player")
			if pnode is Node2D:
				_cached_player = pnode as Node2D
	if _cached_player == null:
		return
	var dist_sq: float = (_cached_player.global_position - global_position).length_squared()
	var is_near: bool = dist_sq <= PROXIMITY_REACT_RADIUS_PX * PROXIMITY_REACT_RADIUS_PX
	if is_near and not _was_player_nearby and _proximity_react_cooldown <= 0.0:
		_proximity_react_cooldown = PROXIMITY_REACT_COOLDOWN_SEC
		_start_alt_idle()
	_was_player_nearby = is_near


func _start_alt_idle() -> void:
	if not _alt_idle_frames.has(_current_facing):
		return
	_playing_alt_idle = true
	_alt_idle_elapsed = 0.0


func begin_dialogue(listener_world_pos: Vector2) -> void:
	## Turns the NPC to face the talking player (4-way cardinal for 4-dir assets) and pauses patrol / alt-idle.
	_in_dialogue = true
	_playing_alt_idle = false
	_alt_idle_elapsed = 0.0
	var diff: Vector2 = listener_world_pos - global_position
	if _is_4dir:
		_current_facing = vector_to_cardinal(diff)
		if _sprite != null:
			_sprite.flip_h = false
			var dir_arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, []) as Array[Texture2D]
			if not dir_arr.is_empty():
				_sprite.texture = dir_arr[0]
	elif _sprite != null and absf(diff.x) > 4.0:
		_sprite.flip_h = diff.x < 0.0


func end_dialogue() -> void:
	## Restores the NPC to its default camera-facing pose (south) when conversation ends.
	_in_dialogue = false
	_current_facing = default_facing
	if _is_4dir and _sprite != null:
		_sprite.flip_h = false
		var dir_arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, []) as Array[Texture2D]
		if not dir_arr.is_empty():
			_sprite.texture = dir_arr[0]


func get_current_facing() -> StringName:
	return _current_facing


func is_4dir_animated() -> bool:
	return _is_4dir


func has_alt_idle() -> bool:
	return not _alt_idle_frames.is_empty()


func has_walk_animation() -> bool:
	return not _dir_walk_frames.is_empty()


func get_visual_archetype_id() -> String:
	return _visual_archetype_id


static func vector_to_cardinal(v: Vector2) -> StringName:
	if v.length_squared() < 1.0:
		return &"south"
	if absf(v.x) > absf(v.y):
		return &"east" if v.x >= 0.0 else &"west"
	return &"south" if v.y >= 0.0 else &"north"


func is_bark_visible() -> bool:
	return _bark_bubble != null and _bark_bubble.visible


func set_patrol_waypoints(waypoints: Array[Vector2]) -> void:
	_patrol_points = waypoints.duplicate()
	_patrol_idx = 1 if _patrol_points.size() >= 2 else 0
	_patrol_pause_timer = 1.5 + float(_slot_index % 4) * 0.7


func get_patrol_waypoints() -> Array[Vector2]:
	return _patrol_points.duplicate()


func set_quest_marker(marker_type: String) -> void:
	_quest_marker_type = marker_type
	if _quest_marker == null:
		return
	if marker_type.is_empty():
		_quest_marker.visible = false
		return
	if marker_type == "!":
		_quest_marker.texture = TEX_QUEST_EXCLAIM
		_quest_marker.modulate = Color(1.0, 1.0, 1.0, 1.0)
	elif marker_type == "?_gold":
		_quest_marker.texture = TEX_QUEST_QUESTION
		_quest_marker.modulate = Color(1.55, 1.24, 0.42, 1.0)
	else:
		_quest_marker.texture = TEX_QUEST_QUESTION
		_quest_marker.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_quest_marker.visible = visible


func get_npc_id() -> String:
	return str(npc_data.get("id", ""))


func setup_npc(
	data: Dictionary,
	slot_idx: int,
	world_pos: Vector2,
	crowd_atlas: Texture2D = null,
	patrol_pts: Array[Vector2] = []
) -> void:
	npc_data = data.duplicate(true)
	_slot_index = slot_idx
	_crowd_atlas = crowd_atlas
	position = world_pos
	visible = true
	_player_yielding = false
	_in_dialogue = false
	_playing_alt_idle = false
	_alt_idle_elapsed = 0.0
	_was_player_nearby = false
	_current_facing = default_facing
	_rng.seed = int(abs((str(npc_data.get("id", "")) + ":" + str(slot_idx)).hash())) + 1337
	_alt_idle_cooldown = _rng.randf_range(ALT_IDLE_INTERVAL_MIN_SEC * 0.5, ALT_IDLE_INTERVAL_MAX_SEC)
	_proximity_react_cooldown = 0.0
	if _bark_bubble != null:
		_bark_bubble.visible = false
	set_patrol_waypoints(patrol_pts)

	var nid: String = str(npc_data.get("id", ""))
	var display_name: String = str(npc_data.get("name", nid))
	var is_discount: bool = bool(npc_data.get("is_salvaged_stall", false))
	var suffix: String = " [8折]" if is_discount else ""

	set_meta("npc_id", nid)
	set_meta("npc_tier", int(npc_data.get("tier", 3)))
	set_meta("npc_discount_stall", is_discount)

	if _name_label != null:
		_name_label.text = display_name + suffix
	if _shadow != null:
		_shadow.visible = true
	if _foot_col != null:
		_foot_col.set_deferred("disabled", false)
	if _interact_zone != null:
		_interact_zone.zone_id = StringName("npc_" + nid)
		_interact_zone.set_prompt_text("[E] 交谈 · %s" % display_name)
		_interact_zone.set_interaction_radius(interact_radius)
		_interact_zone.set_zone_enabled(true)

	_apply_visual(nid, int(npc_data.get("tier", 3)))
	if not _visual_archetype_id.is_empty():
		npc_data["visual_archetype"] = _visual_archetype_id


func deactivate() -> void:
	npc_data.clear()
	_visual_archetype_id = ""
	_anim_frames.clear()
	_dir_idle_frames.clear()
	_dir_walk_frames.clear()
	_alt_idle_frames.clear()
	_is_4dir = false
	_in_dialogue = false
	_playing_alt_idle = false
	_patrol_points.clear()
	_atlas_col = -1
	visible = false
	_player_yielding = false
	if _bark_bubble != null:
		_bark_bubble.visible = false
	set_meta("npc_id", "")
	set_meta("npc_tier", 3)
	set_meta("npc_discount_stall", false)
	if _foot_col != null:
		_foot_col.set_deferred("disabled", true)
	if _interact_zone != null:
		_interact_zone.set_zone_enabled(false)
	set_quest_marker("")


static func load_4dir_pack(base_dir: String) -> Dictionary:
	## Loads standardized 4-dir low top-down NPC frame pack from base_dir:
	## - idle_<dir>_0..N.png (required at least for south)
	## - walk_<dir>_0..N.png (optional, for mobile/routine NPCs)
	## - idle_alt_<dir>_0..N.png (optional, MiniMax secondary idle)
	var idle_map: Dictionary = {}
	var walk_map: Dictionary = {}
	var alt_map: Dictionary = {}
	for d: StringName in CARDINAL_DIRS:
		var ds: String = String(d)
		var i_frames: Array[Texture2D] = _load_numbered_frames(base_dir, "idle_%s_%%d.png" % ds, 16)
		if not i_frames.is_empty():
			idle_map[d] = i_frames
		var w_frames: Array[Texture2D] = _load_numbered_frames(base_dir, "walk_%s_%%d.png" % ds, 16)
		if not w_frames.is_empty():
			walk_map[d] = w_frames
		var a_frames: Array[Texture2D] = _load_numbered_frames(base_dir, "idle_alt_%s_%%d.png" % ds, 40)
		if not a_frames.is_empty():
			alt_map[d] = a_frames
	return {"idle": idle_map, "walk": walk_map, "alt": alt_map}


static func _load_numbered_frames(base_dir: String, pattern: String, max_frames: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for fi: int in range(max_frames):
		var fp: String = base_dir.path_join(pattern % fi)
		if not ResourceLoader.exists(fp):
			break
		var tex: Texture2D = load(fp) as Texture2D
		if tex != null:
			out.append(tex)
	return out


func _bind_4dir_pack(pack: Dictionary) -> bool:
	var idle_map: Dictionary = pack.get("idle", {}) as Dictionary
	if idle_map.is_empty() or not idle_map.has(&"south"):
		return false
	_dir_idle_frames = idle_map
	_dir_walk_frames = pack.get("walk", {}) as Dictionary
	_alt_idle_frames = pack.get("alt", {}) as Dictionary
	_is_4dir = true
	_current_facing = default_facing
	var init_frames: Array[Texture2D] = _dir_idle_frames.get(_current_facing, _dir_idle_frames[&"south"]) as Array[Texture2D]
	var init_tex: Texture2D = init_frames[0]
	_sprite.region_enabled = false
	_sprite.flip_h = false
	_sprite.texture = init_tex
	_sprite.modulate = Color.WHITE
	_sync_sprite_foot_offset(init_tex)
	return true


func _sync_sprite_foot_offset(tex: Texture2D) -> void:
	if _sprite == null or tex == null:
		return
	var h: int = tex.get_height()
	if h >= 92:
		_sprite.position = Vector2(0.0, -34.0)
	elif h >= 76:
		_sprite.position = Vector2(0.0, -30.0)
	else:
		_sprite.position = Vector2(0.0, -24.0)


func _apply_visual(nid: String, _tier: int) -> void:
	if _sprite == null:
		return
	_anim_frames.clear()
	_dir_idle_frames.clear()
	_dir_walk_frames.clear()
	_alt_idle_frames.clear()
	_is_4dir = false
	_visual_archetype_id = ""
	_atlas_col = -1

	# Priority 0: Explicit data-driven `visual_archetype` (supports any custom region/biome NPC cleanly!)
	var explicit_arch: String = str(npc_data.get("visual_archetype", "")).strip_edges()
	if not explicit_arch.is_empty():
		for cand_dir: String in [
			"res://entities/npcs/%s" % explicit_arch,
			"res://entities/npcs/citizens/%s" % explicit_arch,
		]:
			if ResourceLoader.exists(cand_dir.path_join("idle_south_0.png")):
				_visual_archetype_id = explicit_arch
				if _bind_4dir_pack(load_4dir_pack(cand_dir)):
					return

	# Priority 1: Standardized 4-dir sprite pack for named NPCs (entities/npcs/<id>/idle_south_0.png)
	var named_dir: String = "res://entities/npcs/%s" % nid
	if ResourceLoader.exists(named_dir.path_join("idle_south_0.png")):
		if _bind_4dir_pack(load_4dir_pack(named_dir)):
			return

	# Priority 2: De-cloned bespoke 4-dir citizen archetypes (role-matched + slot-spread)
	var arch_idx: int = resolve_citizen_archetype_index(nid, str(npc_data.get("name", "")), _slot_index)
	_visual_archetype_id = CITIZEN_ARCHETYPE_IDS[arch_idx]
	var arch_dir: String = "res://entities/npcs/citizens/%s" % _visual_archetype_id
	if ResourceLoader.exists(arch_dir.path_join("idle_south_0.png")):
		if _bind_4dir_pack(load_4dir_pack(arch_dir)):
			return


static func resolve_citizen_archetype_index(nid: String, cname: String, slot_idx: int = 0) -> int:
	var low: String = nid.to_lower()
	# Strictly role-locked sprites (NEVER leak nun, guard, musician, or painter onto unrelated citizens!)
	if low.contains("nun") or low.contains("sister") or cname.contains("修女") or cname.contains("静姑"):
		return 0
	if low.contains("priest") or cname.contains("祭司") or cname.contains("司祭"):
		return 37
	if low.contains("paint") or low.contains("art") or cname.contains("画师") or cname.contains("诗"):
		return 2
	if low.contains("guard") or low.contains("sentry") or cname.contains("卫兵") or cname.contains("哨长") or cname.contains("验潮兵") or cname.contains("门卫"):
		return 12
	if low.contains("musician") or low.contains("qinghe") or cname.contains("琴娘") or cname.contains("乐师"):
		return 14
	if low.contains("ziyan") or cname.contains("紫烟") or cname.contains("药贩"):
		return 22
	if low.contains("informant") or low.contains("forger") or cname.contains("阿鼠") or cname.contains("耳报") or cname.contains("伪钞") or cname.contains("老贾"):
		return 23
	if low.contains("smuggler") or cname.contains("灰帆") or cname.contains("独眼雷") or cname.contains("拆船") or cname.contains("疤脸") or cname.contains("偷渡"):
		return 18
	if low.contains("salvaged_stall") or low.contains("veteran_hunter") or cname.contains("阿火") or cname.contains("老杜") or cname.contains("猎手") or cname.contains("获救同行"):
		return 17
	if low.contains("storyteller") or cname.contains("说书") or cname.contains("老翁") or cname.contains("守夜人") or cname.contains("石碑"):
		return 16
	if low.contains("elder_woman") or cname.contains("老妇") or cname.contains("收瓶婆") or cname.contains("喂食婆") or cname.contains("药婆") or cname.contains("翠姑") or cname.contains("老妪"):
		return 15
	if low.contains("merchant") or low.contains("tax") or cname.contains("管事") or cname.contains("税吏") or cname.contains("钱瘦") or cname.contains("买办"):
		return 19
	if low.contains("seamstress") or cname.contains("绣娘") or cname.contains("婉儿") or cname.contains("补网") or cname.contains("燕姐") or cname.contains("哑女"):
		return 20
	if low.contains("stonemason") or low.contains("mason") or cname.contains("石匠") or cname.contains("老乔") or cname.contains("磨刀") or cname.contains("挑水") or cname.contains("阿牛"):
		return 21
	if low.contains("clock_apprentice") or cname.contains("钟楼学徒") or cname.contains("抄经生") or cname.contains("见习生"):
		return 24
	if low.contains("dock_veteran") or cname.contains("巡堤") or cname.contains("阿礁") or cname.contains("阿海") or cname.contains("补缆") or cname.contains("缆绳"):
		return 25
	if low.contains("girl_child") or cname.contains("女童") or cname.contains("小女孩"):
		return 36
	if (
		low.contains("harbor_child") or low.contains("urchin")
		or cname.contains("小灯") or cname.contains("孤童") or cname.contains("学童")
		or cname.contains("小星") or cname.contains("灰雀") or cname.contains("阿铃")
		or cname.contains("望雾童") or cname.contains("少年") or cname.contains("孩童")
	):
		return 13
	if low.contains("peddler") or cname.contains("货郎") or cname.contains("小贩"):
		return 9
	if (
		low.contains("lamp") or low.contains("rat") or low.contains("keeper")
		or low.contains("helm") or cname.contains("守灯") or cname.contains("地窖")
		or cname.contains("舵手") or cname.contains("驳叔")
	):
		return 11
	if low.contains("chronicler") or low.contains("tide_record") or cname.contains("记潮"):
		return 10
	if low.contains("baker") or low.contains("oven") or low.contains("tan") or cname.contains("饼") or cname.contains("炉") or cname.contains("磨粉"):
		return 6
	if low.contains("carpenter") or low.contains("wood") or low.contains("cai") or low.contains("ship") or cname.contains("木匠") or cname.contains("船匠"):
		return 7
	if (
		low.contains("scribe") or low.contains("clerk") or low.contains("scholar")
		or low.contains("council") or low.contains("chao")
		or low.contains("abacus") or low.contains("account")
		or cname.contains("书") or cname.contains("督猎") or cname.contains("议会")
		or cname.contains("算盘") or cname.contains("账")
	):
		return 8
	if low.contains("oil") or low.contains("zhou") or cname.contains("油铺") or cname.contains("婶"):
		return 1
	if low.contains("herb") or low.contains("girl") or cname.contains("药") or cname.contains("女孩") or cname.contains("姑娘") or cname.contains("姑") or cname.contains("姐"):
		return 5
	if low.contains("copper") or low.contains("smith") or low.contains("lock") or cname.contains("铜匠") or cname.contains("铁匠") or cname.contains("锁匠"):
		return 3
	if low.contains("porter") or low.contains("dock") or low.contains("sailor") or low.contains("fish") or cname.contains("水手") or cname.contains("搬运") or cname.contains("脚夫") or cname.contains("渔"):
		return 4
	# Spread remaining unnamed town citizens deterministically across the bespoke harbor pool
	return BESPOKE_GENERIC_POOL[abs(slot_idx + abs(nid.hash())) % BESPOKE_GENERIC_POOL.size()]


static func resolve_citizen_archetype_id(nid: String, cname: String, slot_idx: int = 0) -> String:
	return CITIZEN_ARCHETYPE_IDS[resolve_citizen_archetype_index(nid, cname, slot_idx)]


func _on_yield_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		_player_yielding = true
		_cached_player = body


func _on_yield_body_exited(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		_player_yielding = false


func _on_zone_interacted(_zone_id: StringName, _actor: Node) -> void:
	if not visible or npc_data.is_empty():
		return
	npc_interacted.emit(npc_data.duplicate(true), self)


static func resolve_portrait(
	npc_id: String,
	npc_name: String = "",
	npc_title: String = "",
	visual_archetype_id: String = ""
) -> Texture2D:
	# Priority 1: Dedicated 128x128 HD pixel portrait
	var hd_path: String = "res://assets/portraits/portrait_%s_128x128.png" % npc_id
	if ResourceLoader.exists(hd_path):
		var hd_tex: Texture2D = load(hd_path) as Texture2D
		if hd_tex != null:
			return hd_tex
	var cdata: CharacterData = ContentRegistry.get_character(StringName(npc_id))
	if cdata != null and cdata.portrait_texture != null:
		return cdata.portrait_texture
	# Priority 3: Exact visual-archetype 128x128 HD pixel portrait (matches on-screen citizen sprite 1:1!)
	var arch_id: String = visual_archetype_id
	if arch_id.is_empty():
		arch_id = resolve_citizen_archetype_id(npc_id, npc_name, 0)
	if not arch_id.is_empty():
		var arch_hd: String = "res://assets/portraits/portrait_%s_128x128.png" % arch_id
		if ResourceLoader.exists(arch_hd):
			var atex: Texture2D = load(arch_hd) as Texture2D
			if atex != null:
				return atex
	# Priority 4: Gender / role-safe fallback (never Old Anchor; includes archetype ID keywords too)
	var low: String = (npc_id + " " + npc_name + " " + npc_title + " " + arch_id).to_lower()
	if (
		low.contains("widow") or low.contains("girl") or low.contains("woman")
		or low.contains("lady") or low.contains("wife") or low.contains("sister")
		or low.contains("mei") or low.contains("lan") or low.contains("su")
		or low.contains("qinghe") or low.contains("seamstress") or low.contains("fortune_teller")
		or low.contains("tea_server") or low.contains("maiden") or low.contains("lantern_artisan")
		or cname_or_low_female(low)
	):
		return FALLBACK_PORTRAIT_FEMALE
	if (
		low.contains("scholar") or low.contains("scribe") or low.contains("os_")
		or low.contains("council_merchant") or low.contains("storyteller")
		or low.contains("clock_apprentice") or low.contains("shrine_priest")
		or low.contains("xianxia_") or low.contains("tea_monk") or low.contains("harbor_child")
		or low.contains("孤童") or low.contains("少年")
		or low.contains("学徒") or low.contains("小灯") or low.contains("灰雀")
		or low.contains("孩") or low.contains("child") or low.contains("童")
		or low.contains("学童") or low.contains("鼠")
	):
		return FALLBACK_PORTRAIT_SCHOLAR
	if (
		low.contains("fish") or low.contains("dock") or low.contains("sailor")
		or low.contains("guild") or low.contains("guard") or low.contains("hunter")
		or low.contains("smuggler") or low.contains("lighthouse") or low.contains("knight")
		or low.contains("ferryman") or low.contains("traveler")
		or low.contains("猎手") or low.contains("水手")
		or low.contains("渔") or low.contains("船")
	):
		return FALLBACK_PORTRAIT_SAILOR
	return FALLBACK_PORTRAIT_CITIZEN


static func cname_or_low_female(low: String) -> bool:
	return (
		low.contains("琴娘") or low.contains("姑娘") or low.contains("修女")
		or low.contains("婶") or low.contains("婆") or low.contains("女")
		or low.contains("姐") or low.contains("婉") or low.contains("绣娘")
		or low.contains("妇") or low.contains("妪")
	)


static func build_dialogue_payload(data: Dictionary, hub_id: String = "") -> Dictionary:
	var nid: String = str(data.get("id", ""))
	var display_name: String = str(data.get("name", nid)).strip_edges()
	var title: String = str(data.get("title", "")).strip_edges()
	var arch_id: String = str(data.get("visual_archetype", "")).strip_edges()
	var portrait: Texture2D = resolve_portrait(nid, display_name, title, arch_id)

	# Priority 0: Data-driven custom region/biome NPC dialogues (`dialogues: Array[String]` or `dialogue: String`)
	var custom_lines_v: Variant = data.get("dialogues", null)
	if custom_lines_v is Array and not (custom_lines_v as Array).is_empty():
		var custom_lines: Array = custom_lines_v as Array
		var talk_idx: int = int(data.get("_talk_idx", 0)) % custom_lines.size()
		return {
			"npc_id": nid,
			"speaker": display_name,
			"title": title,
			"text": str(custom_lines[talk_idx]),
			"portrait": portrait,
		}
	var custom_single: String = str(data.get("dialogue", "")).strip_edges()
	if not custom_single.is_empty():
		return {
			"npc_id": nid,
			"speaker": display_name,
			"title": title,
			"text": custom_single,
			"portrait": portrait,
		}

	var pending: Array[Dictionary] = StoryDirector.get_pending_dialogues()
	for qd: Dictionary in pending:
		if str(qd.get("npc", "")) == nid:
			var rid: String = str(qd.get("rule_id", ""))
			if not rid.is_empty():
				StoryDirector.consume_dialogue(rid)
			StoryDirector.emit_event(&"npc_talked", {"npc_id": nid, "hub_id": hub_id})
			return {
				"npc_id": nid,
				"speaker": display_name,
				"title": title,
				"text": str(qd.get("text", "")),
				"portrait": portrait,
			}

	StoryDirector.emit_event(&"npc_talked", {"npc_id": nid, "hub_id": hub_id})
	var body: String = NpcAmbientDialogueDb.pick_dialogue_line(nid, hub_id, data)
	return {
		"npc_id": nid,
		"speaker": display_name,
		"title": title,
		"text": body,
		"portrait": portrait,
	}
