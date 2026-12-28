class_name StaticNpcVisualController
extends Node2D
## Reusable 4-dir low top-down + Dual-Idle (breathing + MiniMax alt-idle) controller
## for scene-mounted stationary NPCs like Old Anchor behind Starfall Tavern's bar.

@export var npc_id: String = "old_anchor"
@export var default_facing: StringName = &"south"
@export var sprite_path: NodePath = NodePath("OldAnchorSprite")
@export var proximity_react_radius_px: float = 144.0

var _dir_idle_frames: Dictionary = {}
var _alt_idle_frames: Dictionary = {}
var _is_4dir: bool = false
var _current_facing: StringName = &"south"
var _in_dialogue: bool = false
var _playing_alt_idle: bool = false
var _anim_time: float = 0.0
var _alt_idle_elapsed: float = 0.0
var _alt_idle_cooldown: float = 7.5
var _proximity_cooldown: float = 0.0
var _was_player_nearby: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sprite: Sprite2D = null
var _cached_player: Node2D = null


func _ready() -> void:
	_rng.seed = int(abs(npc_id.hash())) + 4099
	_alt_idle_cooldown = _rng.randf_range(6.0, 11.0)
	_sprite = get_node_or_null(sprite_path) as Sprite2D
	_load_visual_pack()


func _load_visual_pack() -> void:
	if _sprite == null or npc_id.is_empty():
		return
	var base_dir: String = "res://entities/npcs/%s" % npc_id
	if not ResourceLoader.exists(base_dir.path_join("idle_south_0.png")):
		return
	var pack: Dictionary = HubNpc.load_4dir_pack(base_dir)
	var idle_map: Dictionary = pack.get("idle", {}) as Dictionary
	if idle_map.is_empty() or not idle_map.has(&"south"):
		return
	_dir_idle_frames = idle_map
	_alt_idle_frames = pack.get("alt", {}) as Dictionary
	_is_4dir = true
	_current_facing = default_facing
	var init_arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, _dir_idle_frames[&"south"]) as Array[Texture2D]
	if not init_arr.is_empty():
		_sprite.texture = init_arr[0]
		_sprite.flip_h = false


func _process(delta: float) -> void:
	if not _is_4dir or _sprite == null or not visible:
		return
	_anim_time += delta
	if _proximity_cooldown > 0.0:
		_proximity_cooldown = maxf(0.0, _proximity_cooldown - delta)

	if _playing_alt_idle:
		_alt_idle_elapsed += delta
		var alt_arr: Array[Texture2D] = _alt_idle_frames.get(_current_facing, []) as Array[Texture2D]
		var idx: int = int(floor(_alt_idle_elapsed * HubNpc.ALT_IDLE_FPS))
		if idx >= alt_arr.size():
			_playing_alt_idle = false
			_alt_idle_elapsed = 0.0
			_alt_idle_cooldown = _rng.randf_range(HubNpc.ALT_IDLE_INTERVAL_MIN_SEC, HubNpc.ALT_IDLE_INTERVAL_MAX_SEC)
		else:
			if _sprite.texture != alt_arr[idx]:
				_sprite.texture = alt_arr[idx]
			return
	elif not _in_dialogue and _alt_idle_frames.has(_current_facing):
		_alt_idle_cooldown -= delta
		if _alt_idle_cooldown <= 0.0:
			_playing_alt_idle = true
			_alt_idle_elapsed = 0.0
		else:
			_check_player_pass_by()

	var idle_arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, _dir_idle_frames.get(&"south", [])) as Array[Texture2D]
	if not idle_arr.is_empty():
		var f_idx: int = int(floor(_anim_time * HubNpc.IDLE_FPS)) % idle_arr.size()
		if _sprite.texture != idle_arr[f_idx]:
			_sprite.texture = idle_arr[f_idx]


func _check_player_pass_by() -> void:
	if _cached_player == null or not is_instance_valid(_cached_player):
		var tree: SceneTree = get_tree()
		if tree != null:
			var pnode: Node = tree.get_first_node_in_group("player")
			if pnode is Node2D:
				_cached_player = pnode as Node2D
	if _cached_player == null:
		return
	var is_near: bool = (_cached_player.global_position - global_position).length_squared() <= proximity_react_radius_px * proximity_react_radius_px
	if is_near and not _was_player_nearby and _proximity_cooldown <= 0.0:
		_proximity_cooldown = HubNpc.PROXIMITY_REACT_COOLDOWN_SEC
		_playing_alt_idle = true
		_alt_idle_elapsed = 0.0
	_was_player_nearby = is_near


func begin_dialogue(listener_world_pos: Vector2) -> void:
	_in_dialogue = true
	_playing_alt_idle = false
	_alt_idle_elapsed = 0.0
	if _is_4dir:
		_current_facing = HubNpc.vector_to_cardinal(listener_world_pos - global_position)
		if _sprite != null:
			_sprite.flip_h = false
			var arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, []) as Array[Texture2D]
			if not arr.is_empty():
				_sprite.texture = arr[0]


func end_dialogue() -> void:
	_in_dialogue = false
	_current_facing = default_facing
	if _is_4dir and _sprite != null:
		_sprite.flip_h = false
		var arr: Array[Texture2D] = _dir_idle_frames.get(_current_facing, []) as Array[Texture2D]
		if not arr.is_empty():
			_sprite.texture = arr[0]


func get_current_facing() -> StringName:
	return _current_facing


func is_4dir_animated() -> bool:
	return _is_4dir


func has_alt_idle() -> bool:
	return not _alt_idle_frames.is_empty()
