class_name SeamlessPortal
extends Node2D
## Unified Scene-First spatial portal composing InteractableZone + HubQuestDirector SSOT.
## Zero hardcoded destination paths in .tscn: resolves scene & spawn Marker2D by portal_id.
## Enforces >=48px exit clearance from opposite portal & 0.50s entry auto-trigger cooldown.

signal portal_triggered(
	portal_id: StringName,
	target_scene: String,
	target_spawn_tag: StringName,
	actor: Node
)

enum TriggerMode {
	AUTO_WALK_IN = 0,
	INTERACT_E = 1,
}

enum ArrowDirection {
	AUTO = 0,
	SOUTH = 1,
	NORTH = 2,
	EAST = 3,
	WEST = 4,
}

@export var portal_id: StringName = &""
@export var trigger_mode: TriggerMode = TriggerMode.AUTO_WALK_IN
@export var prompt_text: String = "[E] 进入"
@export var interaction_radius: float = 48.0
@export var fade_duration: float = 0.22
@export var show_direction_arrow: bool = true
@export var arrow_direction: ArrowDirection = ArrowDirection.AUTO
@export var arrow_rotation_deg: float = 0.0
@export var arrow_offset: Vector2 = Vector2.ZERO
## Dynamic 1-body-step arrival clearance forward from this portal's arrow center along arrival_facing.
@export var arrival_step_px: float = 50.0
## Forward sweep reach along the arrow's travel direction so the entire strip from the arrow
## all the way to/past the entrance boundary triggers seamlessly (zero dead zone behind the arrow!).
@export var forward_reach_px: float = 80.0

const ARROW_PITCH_PX: float = 8.0
const ARROW_IDLE_FPS: float = 14.0
const ARROW_BOOST_FPS: float = 18.0
const ARROW_BOOST_LERP: float = 8.0
## Base single-arrow visual bounds (V2 low top-down pixel arrow):
##   Vertical (NORTH/SOUTH): lateral X = 20px, base depth Y = 22px (rear half = 11px)
##   Horizontal (EAST/WEST): base depth X = 22px (rear half = 11px), lateral Y = 16px
## Detection zone widens +1 arrow width on BOTH lateral sides (3x lateral width) AND sweeps
## forward by `forward_reach_px` along the arrow direction while keeping the rear arrival side
## tight at `ARROW_REAR_DEPTH_PX` (11px):
##   NORTH / SOUTH (lateral X = 60, rear = 11, forward = 80) -> 60 x 91, shifted (0, ±34.5)
##   EAST  / WEST  (lateral Y = 48, rear = 11, forward = 80) -> 91 x 48, shifted (±34.5, 0)
const ARROW_BASE_RECT_VERTICAL: Vector2 = Vector2(20.0, 22.0)
const ARROW_BASE_RECT_HORIZONTAL: Vector2 = Vector2(22.0, 16.0)
const ARROW_REAR_DEPTH_PX: float = 11.0
const DEFAULT_FORWARD_REACH_PX: float = 80.0
const LATERAL_WIDTH_VERTICAL: float = 60.0
const LATERAL_WIDTH_HORIZONTAL: float = 48.0
const TIGHT_RECT_VERTICAL: Vector2 = Vector2(LATERAL_WIDTH_VERTICAL, ARROW_REAR_DEPTH_PX + DEFAULT_FORWARD_REACH_PX)
const TIGHT_RECT_HORIZONTAL: Vector2 = Vector2(ARROW_REAR_DEPTH_PX + DEFAULT_FORWARD_REACH_PX, LATERAL_WIDTH_HORIZONTAL)

var _arrow_highlighted: bool = false
var _boost_smooth: float = 0.0
var _phase_px: float = 0.0
var _dir_mode_code: float = 0.0

@onready var _interact_zone: InteractableZone = $InteractZone
@onready var _direction_arrow: Sprite2D = $DirectionArrow


func _ready() -> void:
	var route: Dictionary = HubQuestDirector.resolve_portal(portal_id)
	_dir_mode_code = _resolve_effective_dir_code(route)
	if _direction_arrow != null:
		_direction_arrow.visible = show_direction_arrow
		# Pipeline standard: unrotated integer grid + ground layer z_index=-1 (below YSortWorld=0, above ground) + visibility_layer=8!
		_direction_arrow.rotation_degrees = 0.0
		_direction_arrow.z_as_relative = false
		_direction_arrow.z_index = -1
		_direction_arrow.visibility_layer = 8
		_direction_arrow.position = arrow_offset
		_boost_smooth = 1.0 if _arrow_highlighted else 0.0
		_apply_arrow_style()
	if _interact_zone == null:
		return
	_interact_zone.zone_id = portal_id
	_interact_zone.position = arrow_offset + get_trigger_center_offset()
	_interact_zone.suppress_text_beacon = true
	var is_walk_in: bool = (trigger_mode == TriggerMode.AUTO_WALK_IN)
	_interact_zone.auto_trigger_on_enter = is_walk_in
	_interact_zone.suppress_prompt_bubble = is_walk_in
	_interact_zone.entry_grace_sec = 0.0 if is_walk_in else InteractableZone.ENTRY_AUTO_GRACE_SEC
	_interact_zone.require_velocity_for_auto_trigger = not is_walk_in
	_interact_zone.set_interaction_rect(get_tight_trigger_rect_size())
	var default_prompt: String = str(route.get("prompt", prompt_text))
	_interact_zone.set_prompt_text(prompt_text if not prompt_text.is_empty() else default_prompt)
	if not _interact_zone.interacted.is_connected(_on_zone_interacted):
		_interact_zone.interacted.connect(_on_zone_interacted)


func _process(delta: float) -> void:
	if _direction_arrow == null or not _direction_arrow.visible:
		return
	var near_player: bool = _interact_zone != null and _interact_zone.is_actor_in_range()
	var target_boost: float = 1.0 if (_arrow_highlighted or near_player) else 0.0
	_boost_smooth = lerpf(_boost_smooth, target_boost, clampf(delta * ARROW_BOOST_LERP, 0.0, 1.0))
	var cur_fps: float = lerpf(ARROW_IDLE_FPS, ARROW_BOOST_FPS, _boost_smooth)
	_phase_px = fposmod(_phase_px + delta * cur_fps, ARROW_PITCH_PX)
	_apply_arrow_style()


func set_quest_arrow_highlighted(highlighted: bool) -> void:
	_arrow_highlighted = highlighted
	if highlighted:
		_boost_smooth = 1.0
	_apply_arrow_style()


func _apply_arrow_style() -> void:
	if _direction_arrow == null:
		return
	# Encode per-instance state into self_modulate (zero ShaderMaterial.duplicate(), 100% batched):
	#   r = dir_mode / 3.0 (0=SOUTH, 1=NORTH, 2=EAST, 3=WEST)
	#   g = smooth highlight boost [0..1]
	#   b = continuous phase in [0.001..0.999] over 1 pitch cycle (zero speed-change phase jump!)
	var phase_norm: float = clampf(_phase_px / ARROW_PITCH_PX, 0.001, 0.999)
	_direction_arrow.self_modulate = Color(_dir_mode_code, _boost_smooth, phase_norm, 1.0)


func _resolve_effective_dir_code(route: Dictionary) -> float:
	## Pipeline SSOT priority:
	## 1. Explicit semantic `arrow_direction` enum (if overridden from AUTO)
	## 2. `HubQuestDirector.PORTAL_ROUTES[portal_id].entry_dir` SSOT ("north"/"south"/"east"/"west")
	## 3. Scene `metadata/portal_side` ("N"/"S"/"E"/"W" emitted by V6 region pipeline)
	## 4. Legacy fallback `arrow_rotation_deg`
	if arrow_direction == ArrowDirection.SOUTH:
		return 0.0
	if arrow_direction == ArrowDirection.NORTH:
		return 1.0 / 3.0
	if arrow_direction == ArrowDirection.EAST:
		return 2.0 / 3.0
	if arrow_direction == ArrowDirection.WEST:
		return 1.0
	var ssot_dir: String = str(route.get("entry_dir", "")).strip_edges().to_lower()
	if not ssot_dir.is_empty():
		return resolve_dir_name_code(ssot_dir)
	if has_meta("portal_side"):
		var side_str: String = str(get_meta("portal_side")).strip_edges().to_lower()
		if not side_str.is_empty():
			return resolve_dir_name_code(side_str)
	return resolve_cardinal_dir_code(arrow_rotation_deg)


static func resolve_dir_name_code(dir_name: String) -> float:
	## Canonical semantic direction string -> shader COLOR.r code.
	var key: String = dir_name.strip_edges().to_lower()
	if key == "south" or key == "s":
		return 0.0
	if key == "north" or key == "n":
		return 1.0 / 3.0
	if key == "east" or key == "e":
		return 2.0 / 3.0
	if key == "west" or key == "w":
		return 1.0
	return 0.0


static func dir_name_to_legacy_deg(dir_name: String) -> float:
	var key: String = dir_name.strip_edges().to_lower()
	if key == "north" or key == "n":
		return 180.0
	if key == "east" or key == "e":
		return -90.0
	if key == "west" or key == "w":
		return 90.0
	return 0.0


static func resolve_cardinal_dir_code(rot_deg: float) -> float:
	## Map legacy arrow_rotation_deg (0=SOUTH, 180=NORTH, -90/270=EAST, +90=WEST) to shader COLOR.r.
	var norm: float = fposmod(rot_deg + 45.0, 360.0)
	var quadrant: int = int(floor(norm / 90.0)) % 4
	# quadrant: 0 -> ~0° (SOUTH=0), 1 -> ~90° (WEST=3), 2 -> ~180° (NORTH=1), 3 -> ~270°/-90° (EAST=2)
	if quadrant == 0:
		return 0.0
	if quadrant == 1:
		return 1.0
	if quadrant == 2:
		return 1.0 / 3.0
	return 2.0 / 3.0


func get_interact_zone() -> InteractableZone:
	return _interact_zone


func set_portal_enabled(enabled: bool) -> void:
	if _interact_zone != null:
		_interact_zone.set_zone_enabled(enabled)


func get_tight_trigger_rect_size() -> Vector2:
	var fwd: float = maxf(ARROW_REAR_DEPTH_PX, forward_reach_px)
	var depth: float = ARROW_REAR_DEPTH_PX + fwd
	return Vector2(LATERAL_WIDTH_VERTICAL, depth) if _dir_mode_code < 0.5 else Vector2(depth, LATERAL_WIDTH_HORIZONTAL)


func get_trigger_center_offset() -> Vector2:
	## Shift trigger box forward along arrow travel direction so rear stays tight (11px)
	## while forward sweeps `forward_reach_px` all the way to/past the entrance boundary.
	var fwd: float = maxf(ARROW_REAR_DEPTH_PX, forward_reach_px)
	var shift: float = (fwd - ARROW_REAR_DEPTH_PX) * 0.5
	return dir_code_to_vector(_dir_mode_code) * shift


func get_arrow_world_position() -> Vector2:
	return global_position + arrow_offset


func get_arrow_local_position() -> Vector2:
	return position + arrow_offset


func get_trigger_rect_world() -> Rect2:
	var sz: Vector2 = get_tight_trigger_rect_size()
	var center: Vector2 = get_arrow_world_position() + get_trigger_center_offset()
	return Rect2(center - sz * 0.5, sz)


func compute_arrival_position(arrival_facing: StringName = &"") -> Vector2:
	## Dynamically compute 1-body-step spawn point directly from this portal's live arrow position!
	## Moving the portal/arrow in the editor automatically moves the arrival point with zero hardcoding.
	var step_dir: Vector2 = dir_name_to_vector(arrival_facing)
	if step_dir == Vector2.ZERO:
		step_dir = -dir_code_to_vector(_dir_mode_code)
	return get_arrow_local_position() + step_dir * maxf(32.0, arrival_step_px)


static func resolve_dynamic_arrival_for_scene(
	world_root: Node,
	return_portal_id: StringName,
	arrival_facing: StringName,
	fallback_pos: Vector2,
) -> Vector2:
	## Find the paired return SeamlessPortal in `world_root` by portal_id and dynamically place the
	## player 1 body-step forward from its live arrow position along `arrival_facing`.
	if world_root == null or return_portal_id == &"":
		return fallback_pos
	for node: Node in world_root.find_children("*", "SeamlessPortal", true, false):
		var sp: SeamlessPortal = node as SeamlessPortal
		if sp != null and sp.portal_id == return_portal_id:
			return sp.compute_arrival_position(arrival_facing)
	return fallback_pos


static func dir_name_to_vector(dir_name: StringName) -> Vector2:
	var key: String = String(dir_name).strip_edges().to_lower()
	if key == "north" or key == "n":
		return Vector2(0.0, -1.0)
	if key == "south" or key == "s":
		return Vector2(0.0, 1.0)
	if key == "east" or key == "e":
		return Vector2(1.0, 0.0)
	if key == "west" or key == "w":
		return Vector2(-1.0, 0.0)
	return Vector2.ZERO


static func dir_code_to_vector(dir_code: float) -> Vector2:
	var idx: int = int(roundf(clampf(dir_code, 0.0, 1.0) * 3.0))
	if idx == 1:
		return Vector2(0.0, -1.0)
	if idx == 2:
		return Vector2(1.0, 0.0)
	if idx == 3:
		return Vector2(-1.0, 0.0)
	return Vector2(0.0, 1.0)


func get_trigger_radius() -> float:
	var sz: Vector2 = get_tight_trigger_rect_size()
	return maxf(sz.x, sz.y) * 0.5


func _on_zone_interacted(_zone_id: StringName, actor: Node) -> void:
	var route: Dictionary = HubQuestDirector.resolve_portal(portal_id)
	var target_scene: String = str(route.get("target_scene", ""))
	var spawn_tag: StringName = route.get("spawn_tag", &"") as StringName
	# Persist arrival facing so Player continues in the natural entry direction in the next scene
	var arrival_facing: StringName = StringName(str(route.get("arrival_facing", "")))
	if arrival_facing == &"" and has_meta("target_facing"):
		arrival_facing = StringName(str(get_meta("target_facing")))
	if arrival_facing == &"" and actor != null and actor.has_method("get_facing_cardinal"):
		arrival_facing = actor.call("get_facing_cardinal") as StringName
	if arrival_facing == &"":
		arrival_facing = StringName(str(route.get("entry_dir", "")))
	if arrival_facing != &"":
		GameState.pending_spawn_facing = arrival_facing
	portal_triggered.emit(portal_id, target_scene, spawn_tag, actor)
