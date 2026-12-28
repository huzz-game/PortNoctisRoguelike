class_name StageFieldBase
extends Node2D
## Universal combat arena base for all 3 night regions.
## Owns:
## - Dual bounds (`camera_bounds` 2880x2112 zero-black-bar frame + organic `walkable_bounds`
## ~2560x1792)
## - 90x66 (`32px`) navigation grids: `walkable_grid`, `high_wall_grid`, signed `clearance_grid`
## - Dual 8-neighbor player `flow_field` + large-body `large_flow_field` (4.5 Hz incremental
## refresh)
## - `resolve_aoe_drop_position` (hard-base zero-clip + <=0.45R pullback + PhysicsShapeQuery2D
## fallback)
## - `find_clear_point` & `pick_valid_spawn_position` (connected component + iso-flow fallback)
## - Seeded Poisson-disk obstacle layout (`>=192px` corridor guarantee + BFS landmark reachability)

const OBSTACLE_SCENE: PackedScene = preload("res://stages/common/arena_obstacle.tscn")
const FLOW_INF: float = 999999.0
const FLOW_INT_INF: int = 99999999
const FLOW_DIAL_BUCKETS: int = 16
const FLOW_CARD_UNIT: int = 10
const FLOW_DIAG_UNIT: int = 14
const FLOW_UNIT_TO_PX: float = 3.2
const FLOW_POPS_PER_PHYSICS_TICK: int = 960
const DIAG_INV: float = 0.70710678

@export var region_data: RegionData = null
@export var camera_bounds: Rect2 = Rect2(
	0.0, 0.0, StageBalance.CAMERA_BOUNDS_W, StageBalance.CAMERA_BOUNDS_H
)
@export var walkable_bounds: Rect2 = Rect2(
	StageBalance.BORDER_DEPTH_PX,
	StageBalance.BORDER_DEPTH_PX,
	StageBalance.WALKABLE_EQUIV_W,
	StageBalance.WALKABLE_EQUIV_H
)
@export var streetlamp_light_radius: float = 220.0
@export var auto_generate_seeded_props: bool = true

var grid_cols: int = StageBalance.MAP_COLS
var grid_rows: int = StageBalance.MAP_ROWS
var walkable_grid: PackedByteArray = PackedByteArray()
var large_walkable_grid: PackedByteArray = PackedByteArray()
var high_wall_grid: PackedByteArray = PackedByteArray()
var shore_clearance_grid: PackedFloat32Array = PackedFloat32Array()
var clearance_grid: PackedFloat32Array = PackedFloat32Array()
var flow_dist_grid: PackedFloat32Array = PackedFloat32Array()
var flow_dir_grid: PackedVector2Array = PackedVector2Array()
var large_flow_dist_grid: PackedFloat32Array = PackedFloat32Array()
var large_flow_dir_grid: PackedVector2Array = PackedVector2Array()

var sight_revision: int = 0
var last_layout_bake_usec: int = 0

var _bfs_queue: PackedInt32Array = PackedInt32Array()
var _base_walkable_grid: PackedByteArray = PackedByteArray()
var _base_high_wall_grid: PackedByteArray = PackedByteArray()
var _sdf_d_out: PackedFloat32Array = PackedFloat32Array()
var _sdf_d_in: PackedFloat32Array = PackedFloat32Array()
var _shore_physics_owner_ids: PackedInt32Array = PackedInt32Array()
var _base_contour_baked: bool = false
var _flow_refresh_accum: float = 0.0
var _last_flow_player_pos: Vector2 = Vector2(-99999.0, -99999.0)
var _last_large_flow_player_pos: Vector2 = Vector2(-99999.0, -99999.0)
var _last_seed_normal: Vector2i = Vector2i(-999, -999)
var _last_seed_large: Vector2i = Vector2i(-999, -999)
var _flow_dirty: bool = true
var _flow_dir_stamp: PackedInt32Array = PackedInt32Array()
var _large_flow_dir_stamp: PackedInt32Array = PackedInt32Array()
var _flow_normal_rev: int = 1
var _flow_large_rev: int = 1
var _dial_buckets: Array[Array] = []
var _dial_work_idist: PackedInt32Array = PackedInt32Array()
var _dial_work_fdist: PackedFloat32Array = PackedFloat32Array()
var _dial_active: bool = false
var _dial_is_large: bool = false
var _dial_in_flight: int = 0
var _dial_cur_cost: int = 0
var _dial_pending_large: bool = false
var _dial_target_pos: Vector2 = Vector2.ZERO
var _dial_queued_pos: Vector2 = Vector2(-99999.0, -99999.0)
var _dial_has_queued_refresh: bool = false
var _aoe_query_shape: CircleShape2D = CircleShape2D.new()
var _aoe_query_params: PhysicsShapeQueryParameters2D = null
var _spawn_sector_cursor: int = 0
var _spawned_random_obstacles: Array[ArenaObstacle] = []
var _spawned_decor_props: Array[ArenaObstacle] = []

@onready var _spawn_point: Marker2D = get_node_or_null("PlayerSpawn") as Marker2D
@onready var _cover_cliff_anchor: Marker2D = get_node_or_null("CoverCliffAnchor") as Marker2D
@onready var _lights_group: Node2D = get_node_or_null("Streetlamps") as Node2D
@onready var _props_group: Node2D = get_node_or_null("Props") as Node2D
@onready var _dynamic_props_group: Node2D = get_node_or_null("DynamicProps") as Node2D
@onready var _shrines_group: Node2D = get_node_or_null("FixedShrines") as Node2D
@onready var _mechanisms_group: Node2D = get_node_or_null("WorldMechanisms") as Node2D
@onready var _vortices_group: Node2D = get_node_or_null("SalvageVortices") as Node2D
@onready var _vault_portals_group: Node2D = get_node_or_null("TideVaultPortals") as Node2D
@onready var _ground_base_layer: TileMapLayer = get_node_or_null(
	"GroundBaseLayer"
) as TileMapLayer
@onready var _boundary_ground_layer: TileMapLayer = get_node_or_null(
	"BoundaryGroundLayer"
) as TileMapLayer
@onready var _boundary_wall_layer: TileMapLayer = get_node_or_null(
	"BoundaryWallFacades"
) as TileMapLayer
@onready var _world_bounds: StaticBody2D = get_node_or_null("WorldBounds") as StaticBody2D


func _ready() -> void:
	_init_grid_buffers()
	_connect_static_obstacles()
	_connect_world_mechanisms()
	if not auto_generate_seeded_props:
		bake_navigation_grids()
		update_flow_fields(get_spawn_position(), true)


func _physics_process(delta: float) -> void:
	if _dial_active:
		_step_flow_job(FLOW_POPS_PER_PHYSICS_TICK)
	_flow_refresh_accum += delta
	if _flow_refresh_accum >= StageBalance.FLOW_REFRESH_INTERVAL_SEC:
		_flow_refresh_accum = 0.0
		var p_node: Node2D = _find_active_player()
		if p_node != null:
			_request_incremental_flow_refresh(p_node.global_position, _flow_dirty)


func _find_active_player() -> Node2D:
	if get_tree() == null:
		return null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for n: Node in players:
		if n is Node2D and is_instance_valid(n):
			return n as Node2D
	return null


func _init_grid_buffers() -> void:
	grid_cols = maxi(16, int(round(camera_bounds.size.x / float(StageBalance.TILE_SIZE_PX))))
	grid_rows = maxi(16, int(round(camera_bounds.size.y / float(StageBalance.TILE_SIZE_PX))))
	var total: int = grid_cols * grid_rows
	walkable_grid.resize(total)
	large_walkable_grid.resize(total)
	high_wall_grid.resize(total)
	shore_clearance_grid.resize(total)
	clearance_grid.resize(total)
	flow_dist_grid.resize(total)
	flow_dir_grid.resize(total)
	large_flow_dist_grid.resize(total)
	large_flow_dir_grid.resize(total)
	_flow_dir_stamp.resize(total)
	_large_flow_dir_stamp.resize(total)
	_flow_dir_stamp.fill(0)
	_large_flow_dir_stamp.fill(0)
	_dial_work_idist.resize(total)
	_dial_work_fdist.resize(total)
	_dial_buckets.clear()
	for _b: int in range(FLOW_DIAL_BUCKETS):
		_dial_buckets.append([])
	_dial_active = false
	_dial_pending_large = false
	_dial_has_queued_refresh = false
	_last_seed_normal = Vector2i(-999, -999)
	_last_seed_large = Vector2i(-999, -999)
	_bfs_queue.resize(total)
	_sdf_d_out.resize(total)
	_sdf_d_in.resize(total)
	_base_contour_baked = false
	flow_dist_grid.fill(FLOW_INF)
	large_flow_dist_grid.fill(FLOW_INF)


func _connect_static_obstacles() -> void:
	for obs: ArenaObstacle in get_arena_obstacles():
		if not obs.wall_collapsed.is_connected(_on_obstacle_wall_collapsed):
			obs.wall_collapsed.connect(_on_obstacle_wall_collapsed)


func _connect_world_mechanisms() -> void:
	for mech: WorldMechanism in get_world_mechanisms():
		if not mech.mechanism_state_changed.is_connected(_on_world_mechanism_state_changed):
			mech.mechanism_state_changed.connect(_on_world_mechanism_state_changed)


func _on_world_mechanism_state_changed(
	_mech_id: StringName, _new_state: StringName, dirty_rect: Rect2
) -> void:
	rebake_flow_region(dirty_rect)


func rebake_flow_region(_dirty_rect: Rect2 = Rect2()) -> void:
	_base_contour_baked = false
	bake_navigation_grids()
	var p_node: Node2D = _find_active_player()
	var anchor: Vector2 = p_node.global_position if p_node != null else get_spawn_position()
	update_flow_fields(anchor, true)


func get_world_mechanisms() -> Array[WorldMechanism]:
	var result: Array[WorldMechanism] = []
	if _mechanisms_group != null:
		for child: Node in _mechanisms_group.get_children():
			if child is WorldMechanism and is_instance_valid(child):
				result.append(child as WorldMechanism)
	return result


func get_mechanism_by_id(mech_id: StringName) -> WorldMechanism:
	for mech: WorldMechanism in get_world_mechanisms():
		if mech.mechanism_id == mech_id:
			return mech
	return null


func get_salvage_vortices() -> Array[SalvageVortex]:
	var result: Array[SalvageVortex] = []
	if _vortices_group != null:
		for child: Node in _vortices_group.get_children():
			if child is SalvageVortex and is_instance_valid(child):
				result.append(child as SalvageVortex)
	return result


func get_tide_vault_portals() -> Array[TideVaultPortal]:
	var result: Array[TideVaultPortal] = []
	if _vault_portals_group != null:
		for child: Node in _vault_portals_group.get_children():
			if child is TideVaultPortal and is_instance_valid(child):
				result.append(child as TideVaultPortal)
	return result


func get_spawn_position() -> Vector2:
	if _spawn_point != null:
		return _spawn_point.global_position
	return Vector2(
		camera_bounds.position.x + camera_bounds.size.x * 0.5,
		camera_bounds.position.y + camera_bounds.size.y * 0.54
	)


func get_cover_cliff_position() -> Vector2:
	if _cover_cliff_anchor != null:
		return _cover_cliff_anchor.global_position
	return Vector2(camera_bounds.end.x - 352.0, camera_bounds.position.y + 304.0)


func get_map_bounds() -> Rect2:
	return camera_bounds


func get_walkable_bounds() -> Rect2:
	return walkable_bounds


func get_fixed_shrines() -> Array[FixedShrine]:
	var result: Array[FixedShrine] = []
	if _shrines_group != null:
		for child: Node in _shrines_group.get_children():
			if child is FixedShrine and is_instance_valid(child):
				result.append(child as FixedShrine)
	return result


func get_arena_obstacles() -> Array[ArenaObstacle]:
	var result: Array[ArenaObstacle] = []
	for container: Node2D in [_props_group, _dynamic_props_group]:
		if container == null:
			continue
		for child: Node in container.get_children():
			if child is ArenaObstacle and is_instance_valid(child):
				result.append(child as ArenaObstacle)
	return result


func get_dynamic_lights() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _shrines_group != null:
		for shrine: FixedShrine in get_fixed_shrines():
			var s_light: Dictionary = shrine.get_light_entry()
			if not s_light.is_empty():
				result.append(s_light)
	if _lights_group != null:
		for child: Node in _lights_group.get_children():
			if child is Node2D:
				var lamp: Node2D = child as Node2D
				result.append({
					"position": lamp.global_position + Vector2(8.0, -54.0),
					"radius": streetlamp_light_radius,
					"strength": 0.90,
				})
	return result


func world_to_cell(world_pos: Vector2) -> Vector2i:
	var local: Vector2 = world_pos - camera_bounds.position
	var cx: int = clampi(int(floor(local.x / float(StageBalance.TILE_SIZE_PX))), 0, grid_cols - 1)
	var cy: int = clampi(int(floor(local.y / float(StageBalance.TILE_SIZE_PX))), 0, grid_rows - 1)
	return Vector2i(cx, cy)


func cell_to_world(col: int, row: int) -> Vector2:
	return camera_bounds.position + Vector2(
		(float(col) + 0.5) * float(StageBalance.TILE_SIZE_PX),
		(float(row) + 0.5) * float(StageBalance.TILE_SIZE_PX)
	)


func _cell_idx(col: int, row: int) -> int:
	return row * grid_cols + col


func is_cell_walkable(col: int, row: int) -> bool:
	if col < 0 or col >= grid_cols or row < 0 or row >= grid_rows:
		return false
	return walkable_grid[_cell_idx(col, row)] == 1


func is_world_walkable(world_pos: Vector2) -> bool:
	if not camera_bounds.has_point(world_pos):
		return false
	var c: Vector2i = world_to_cell(world_pos)
	return is_cell_walkable(c.x, c.y)


func is_cell_high_wall(col: int, row: int) -> bool:
	if col < 0 or col >= grid_cols or row < 0 or row >= grid_rows:
		return true
	return high_wall_grid[_cell_idx(col, row)] == 1


func has_high_wall_near_segment(p0: Vector2, p1: Vector2, pad_px: float = 0.0) -> bool:
	if high_wall_grid.is_empty() or not camera_bounds.has_point(p0) or not camera_bounds.has_point(p1):
		return true
	var inv_tile: float = 1.0 / float(StageBalance.TILE_SIZE_PX)
	var c0x: int = clampi(int(floor((p0.x - camera_bounds.position.x) * inv_tile)), 0, grid_cols - 1)
	var c0y: int = clampi(int(floor((p0.y - camera_bounds.position.y) * inv_tile)), 0, grid_rows - 1)
	if pad_px <= 0.01 and not clearance_grid.is_empty():
		var seg_d2: float = (p1.x - p0.x) * (p1.x - p0.x) + (p1.y - p0.y) * (p1.y - p0.y)
		if seg_d2 <= 900.0 and clearance_grid[c0y * grid_cols + c0x] > 64.0:
			return false
	var pad_cells: int = 1 + maxi(0, int(ceil(pad_px * inv_tile)))
	var c1x: int = clampi(int(floor((p1.x - camera_bounds.position.x) * inv_tile)), 0, grid_cols - 1)
	var c1y: int = clampi(int(floor((p1.y - camera_bounds.position.y) * inv_tile)), 0, grid_rows - 1)
	var x_lo: int = maxi(0, mini(c0x, c1x) - pad_cells)
	var x_hi: int = mini(grid_cols - 1, maxi(c0x, c1x) + pad_cells)
	var y_lo: int = maxi(0, mini(c0y, c1y) - pad_cells)
	var y_hi: int = mini(grid_rows - 1, maxi(c0y, c1y) + pad_cells)
	for r: int in range(y_lo, y_hi + 1):
		var row_off: int = r * grid_cols
		for c: int in range(x_lo, x_hi + 1):
			if high_wall_grid[row_off + c] == 1:
				return true
	return false


func get_clearance_at(world_pos: Vector2) -> float:
	if clearance_grid.is_empty():
		return 0.0
	var inv_tile: float = 1.0 / float(StageBalance.TILE_SIZE_PX)
	var lx: float = (world_pos.x - camera_bounds.position.x) * inv_tile - 0.5
	var ly: float = (world_pos.y - camera_bounds.position.y) * inv_tile - 0.5
	var x0: int = clampi(int(floor(lx)), 0, grid_cols - 1)
	var y0: int = clampi(int(floor(ly)), 0, grid_rows - 1)
	var c00: float = clearance_grid[y0 * grid_cols + x0]
	if c00 > 72.0:
		return c00
	var x1: int = mini(x0 + 1, grid_cols - 1)
	var y1: int = mini(y0 + 1, grid_rows - 1)
	var fx: float = clampf(lx - float(x0), 0.0, 1.0)
	var fy: float = clampf(ly - float(y0), 0.0, 1.0)
	var c10: float = clearance_grid[y0 * grid_cols + x1]
	var c01: float = clearance_grid[y1 * grid_cols + x0]
	var c11: float = clearance_grid[y1 * grid_cols + x1]
	return lerpf(lerpf(c00, c10, fx), lerpf(c01, c11, fx), fy)


func get_shore_clearance_at(world_pos: Vector2) -> float:
	if shore_clearance_grid.is_empty():
		return 0.0
	var c: Vector2i = world_to_cell(world_pos)
	return shore_clearance_grid[_cell_idx(c.x, c.y)]


func get_clearance_gradient(world_pos: Vector2) -> Vector2:
	var step_px: float = 24.0
	var dx: float = (
		get_clearance_at(world_pos + Vector2(step_px, 0.0))
		- get_clearance_at(world_pos - Vector2(step_px, 0.0))
	)
	var dy: float = (
		get_clearance_at(world_pos + Vector2(0.0, step_px))
		- get_clearance_at(world_pos - Vector2(0.0, step_px))
	)
	var g := Vector2(dx, dy)
	if g.length_squared() > 0.0001:
		return g.normalized()
	var to_center: Vector2 = get_spawn_position() - world_pos
	return to_center.normalized() if to_center.length_squared() > 0.001 else Vector2.DOWN


## Override in region subclasses to define custom organic coastal/cliff contour on the 90x66 grid.
func _is_cell_inside_organic_contour(col: int, row: int) -> bool:
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	if col < b_pad or col >= grid_cols - b_pad or row < b_pad or row >= grid_rows - b_pad:
		return false
	# Gentle organic undulation even on generic base stage (zero rigid straight edges)
	var wave_n: int = int(round(1.4 * sin(float(col) * 0.21) + 0.8 * cos(float(col) * 0.37)))
	var wave_s: int = int(round(1.3 * cos(float(col) * 0.19) + 0.7 * sin(float(col) * 0.33)))
	var wave_w: int = int(round(1.6 * sin(float(row) * 0.23) + 0.9 * cos(float(row) * 0.41)))
	var wave_e: int = int(round(1.4 * cos(float(row) * 0.22) + 0.8 * sin(float(row) * 0.35)))
	if row < b_pad + maxi(0, wave_n):
		return false
	if row >= grid_rows - b_pad - maxi(0, wave_s):
		return false
	if col < b_pad + maxi(0, wave_w):
		return false
	if col >= grid_cols - b_pad - maxi(0, wave_e):
		return false
	return true


func bake_navigation_grids() -> void:
	var t0: int = Time.get_ticks_usec()
	if walkable_grid.size() != grid_cols * grid_rows:
		_init_grid_buffers()

	# 1. Static organic contour + TileMap physics layers (baked once and cached)
	if not _base_contour_baked:
		for r: int in range(grid_rows):
			for c: int in range(grid_cols):
				var idx: int = _cell_idx(c, r)
				var inside: bool = _is_cell_inside_organic_contour(c, r)
				walkable_grid[idx] = 1 if inside else 0
				high_wall_grid[idx] = 0 if inside else 1
		_stamp_tilemap_collision(_ground_base_layer, false)
		_stamp_tilemap_collision(_boundary_ground_layer, false)
		_stamp_tilemap_collision(_boundary_wall_layer, true)
		_sync_contour_shore_physics()
		for mech: WorldMechanism in get_world_mechanisms():
			if not mech.blocker_tile_layer.is_empty():
				var blk_layer: TileMapLayer = mech.get_node_or_null(mech.blocker_tile_layer) as TileMapLayer
				if blk_layer != null and blk_layer.collision_enabled:
					_stamp_tilemap_collision(blk_layer, false)
		_compute_signed_distance_field(walkable_grid, shore_clearance_grid)
		_base_walkable_grid = walkable_grid.duplicate()
		_base_high_wall_grid = high_wall_grid.duplicate()
		_base_contour_baked = true
	else:
		walkable_grid = _base_walkable_grid.duplicate()
		high_wall_grid = _base_high_wall_grid.duplicate()

	# 2. Stamp FixedShrines and ArenaObstacles onto walkable_grid & high_wall_grid
	var blockers: Array[Dictionary] = []
	for shrine: FixedShrine in get_fixed_shrines():
		blockers.append({
			"pos": shrine.global_position + shrine.get_footprint_center_offset(),
			"radius": shrine.get_footprint_radius(),
			"half_ext": shrine.get_footprint_half_extents(),
			"high": true,
		})
	for mech: WorldMechanism in get_world_mechanisms():
		blockers.append({
			"pos": mech.global_position + Vector2(0.0, -8.0),
			"radius": 34.0,
			"half_ext": Vector2(30.0, 18.0),
			"high": true,
		})
	for obs: ArenaObstacle in get_arena_obstacles():
		if not obs.is_walkable_blocker():
			continue
		blockers.append({
			"pos": obs.global_position + obs.get_footprint_center_offset(),
			"radius": obs.footprint_radius,
			"half_ext": obs.get_footprint_half_extents(),
			"high": obs.is_high_blocker(),
		})

	var tile_f: float = float(StageBalance.TILE_SIZE_PX)
	for blk: Dictionary in blockers:
		var b_pos: Vector2 = blk["pos"] as Vector2
		var b_rad: float = float(blk["radius"])
		var b_half: Vector2 = blk["half_ext"] as Vector2
		var b_high: bool = bool(blk["high"])
		var cell_c: Vector2i = world_to_cell(b_pos)
		var span: int = int(ceil((b_rad + tile_f) / tile_f)) + 1
		for r: int in range(maxi(0, cell_c.y - span), mini(grid_rows, cell_c.y + span + 1)):
			for c: int in range(maxi(0, cell_c.x - span), mini(grid_cols, cell_c.x + span + 1)):
				var wpos: Vector2 = cell_to_world(c, r)
				var sd: float = _blocker_signed_dist(wpos, b_pos, b_rad, b_half)
				if sd <= 10.0:
					var idx: int = _cell_idx(c, r)
					walkable_grid[idx] = 0
					if b_high:
						high_wall_grid[idx] = 1

	# 3. Signed distance field: exact shore SDF + analytical box/circle SDF per blocker!
	clearance_grid = shore_clearance_grid.duplicate()
	for blk: Dictionary in blockers:
		var b_pos: Vector2 = blk["pos"] as Vector2
		var b_rad: float = float(blk["radius"])
		var b_half: Vector2 = blk["half_ext"] as Vector2
		var cell_c: Vector2i = world_to_cell(b_pos)
		var span_r: int = int(ceil((b_rad + 256.0) / tile_f))
		for r: int in range(maxi(0, cell_c.y - span_r), mini(grid_rows, cell_c.y + span_r + 1)):
			for c: int in range(maxi(0, cell_c.x - span_r), mini(grid_cols, cell_c.x + span_r + 1)):
				var idx: int = _cell_idx(c, r)
				var exact_d: float = _blocker_signed_dist(cell_to_world(c, r), b_pos, b_rad, b_half)
				if exact_d < clearance_grid[idx]:
					clearance_grid[idx] = exact_d

	_bake_large_walkable_mask()
	_dial_active = false
	_dial_pending_large = false
	_dial_has_queued_refresh = false
	sight_revision += 1
	_flow_dirty = true
	last_layout_bake_usec = Time.get_ticks_usec() - t0


func _blocker_signed_dist(
	world_pos: Vector2, center: Vector2, radius: float, half_ext: Vector2
) -> float:
	if half_ext.x > 0.5 and half_ext.y > 0.5:
		var q: Vector2 = (world_pos - center).abs() - half_ext
		return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
	return world_pos.distance_to(center) - radius


func _bake_large_walkable_mask() -> void:
	var total: int = grid_cols * grid_rows
	if large_walkable_grid.size() != total:
		large_walkable_grid.resize(total)
	var large_thresh: float = StageBalance.LARGE_BODY_RADIUS_THRESHOLD_PX
	for i: int in range(total):
		large_walkable_grid[i] = 1 if (walkable_grid[i] == 1 and clearance_grid[i] >= large_thresh) else 0


func _stamp_tilemap_collision(layer: TileMapLayer, force_high: bool) -> void:
	if layer == null or layer.tile_set == null or not layer.collision_enabled:
		return
	var ts: TileSet = layer.tile_set
	var phys_layers: int = ts.get_physics_layers_count()
	if phys_layers <= 0:
		return
	var tile_col_cache: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		if cell.x < 0 or cell.x >= grid_cols or cell.y < 0 or cell.y >= grid_rows:
			continue
		var src_id: int = layer.get_cell_source_id(cell)
		if src_id < 0:
			continue
		var ac: Vector2i = layer.get_cell_atlas_coords(cell)
		var alt: int = layer.get_cell_alternative_tile(cell)
		var key: int = (src_id << 20) | ((ac.x & 0xFF) << 12) | ((ac.y & 0xFF) << 4) | (alt & 0xF)
		var cached_flag: int = int(tile_col_cache.get(key, -1))
		if cached_flag == -1:
			cached_flag = 0
			var src: TileSetAtlasSource = ts.get_source(src_id) as TileSetAtlasSource
			if src != null:
				var tdata: TileData = src.get_tile_data(ac, alt)
				if tdata != null:
					for pl_idx: int in range(phys_layers):
						if tdata.get_collision_polygons_count(pl_idx) > 0:
							cached_flag = 2 if (
								force_high
								or (ts.get_physics_layer_collision_layer(pl_idx) & StageBalance.LAYER_WORLD) != 0
							) else 1
							break
			tile_col_cache[key] = cached_flag
		if cached_flag > 0:
			var idx: int = _cell_idx(cell.x, cell.y)
			walkable_grid[idx] = 0
			if cached_flag == 2:
				high_wall_grid[idx] = 1


func _sync_contour_shore_physics() -> void:
	## Seal organic shoreline contour gaps onto existing Scene-First WorldBounds (zero extra nodes)
	## so players/bosses cannot walk or dash into water/void on any region (R1/R2/R3).
	if _world_bounds == null:
		return
	var total: int = grid_cols * grid_rows
	var covered: PackedByteArray = PackedByteArray()
	covered.resize(total)
	for layer: TileMapLayer in [_ground_base_layer, _boundary_ground_layer, _boundary_wall_layer]:
		if layer == null or not layer.collision_enabled or layer.tile_set == null:
			continue
		if layer.tile_set.get_physics_layers_count() <= 0:
			continue
		for cell: Vector2i in layer.get_used_cells():
			if cell.x < 0 or cell.x >= grid_cols or cell.y < 0 or cell.y >= grid_rows:
				continue
			var td: TileData = layer.get_cell_tile_data(cell)
			if td != null and td.get_collision_polygons_count(0) > 0:
				covered[_cell_idx(cell.x, cell.y)] = 1

	for old_id: int in _shore_physics_owner_ids:
		_world_bounds.remove_shape_owner(old_id)
	_shore_physics_owner_ids.clear()

	var tile_f: float = float(StageBalance.TILE_SIZE_PX)
	var half_t: float = tile_f * 0.5
	for r: int in range(grid_rows):
		var run_start: int = -1
		for c: int in range(grid_cols + 1):
			var need_seal: bool = false
			if c < grid_cols:
				var idx: int = _cell_idx(c, r)
				if walkable_grid[idx] == 0 and covered[idx] == 0:
					if (
						(c > 0 and walkable_grid[idx - 1] == 1)
						or (c + 1 < grid_cols and walkable_grid[idx + 1] == 1)
						or (r > 0 and walkable_grid[idx - grid_cols] == 1)
						or (r + 1 < grid_rows and walkable_grid[idx + grid_cols] == 1)
					):
						need_seal = true
			if need_seal:
				if run_start < 0:
					run_start = c
			elif run_start >= 0:
				var run_len: int = c - run_start
				var rect := RectangleShape2D.new()
				rect.size = Vector2(float(run_len) * tile_f, tile_f)
				var cx: float = (float(run_start) + float(run_len) * 0.5) * tile_f
				var cy: float = float(r) * tile_f + half_t
				var ow_id: int = _world_bounds.create_shape_owner(self)
				_world_bounds.shape_owner_set_transform(ow_id, Transform2D(0.0, Vector2(cx, cy)))
				_world_bounds.shape_owner_add_shape(ow_id, rect)
				_shore_physics_owner_ids.append(ow_id)
				run_start = -1


func _compute_signed_distance_field(mask: PackedByteArray, out_sdf: PackedFloat32Array) -> void:
	var total: int = grid_cols * grid_rows
	if _sdf_d_out.size() != total:
		_sdf_d_out.resize(total)
		_sdf_d_in.resize(total)
	var d_out: PackedFloat32Array = _sdf_d_out
	var d_in: PackedFloat32Array = _sdf_d_in
	var inf_v: float = 99999.0
	var card: float = float(StageBalance.TILE_SIZE_PX)
	var diag: float = card * 1.41421356

	for i: int in range(total):
		if mask[i] == 1:
			d_out[i] = inf_v
			d_in[i] = 0.0
		else:
			d_out[i] = 0.0
			d_in[i] = inf_v

	# Forward chamfer pass
	for r: int in range(grid_rows):
		var row_off: int = r * grid_cols
		for c: int in range(grid_cols):
			var idx: int = row_off + c
			if c > 0:
				d_out[idx] = minf(d_out[idx], d_out[idx - 1] + card)
				d_in[idx] = minf(d_in[idx], d_in[idx - 1] + card)
			if r > 0:
				var up: int = idx - grid_cols
				d_out[idx] = minf(d_out[idx], d_out[up] + card)
				d_in[idx] = minf(d_in[idx], d_in[up] + card)
				if c > 0:
					d_out[idx] = minf(d_out[idx], d_out[up - 1] + diag)
					d_in[idx] = minf(d_in[idx], d_in[up - 1] + diag)
				if c + 1 < grid_cols:
					d_out[idx] = minf(d_out[idx], d_out[up + 1] + diag)
					d_in[idx] = minf(d_in[idx], d_in[up + 1] + diag)

	# Backward chamfer pass
	for r: int in range(grid_rows - 1, -1, -1):
		var row_off: int = r * grid_cols
		for c: int in range(grid_cols - 1, -1, -1):
			var idx: int = row_off + c
			if c + 1 < grid_cols:
				d_out[idx] = minf(d_out[idx], d_out[idx + 1] + card)
				d_in[idx] = minf(d_in[idx], d_in[idx + 1] + card)
			if r + 1 < grid_rows:
				var dn: int = idx + grid_cols
				d_out[idx] = minf(d_out[idx], d_out[dn] + card)
				d_in[idx] = minf(d_in[idx], d_in[dn] + card)
				if c > 0:
					d_out[idx] = minf(d_out[idx], d_out[dn - 1] + diag)
					d_in[idx] = minf(d_in[idx], d_in[dn - 1] + diag)
				if c + 1 < grid_cols:
					d_out[idx] = minf(d_out[idx], d_out[dn + 1] + diag)
					d_in[idx] = minf(d_in[idx], d_in[dn + 1] + diag)

	var half_tile: float = card * 0.5
	for i: int in range(total):
		if mask[i] == 1:
			out_sdf[i] = maxf(0.0, d_out[i] - half_tile)
		else:
			out_sdf[i] = -maxf(2.0, d_in[i] - half_tile)


func _on_obstacle_wall_collapsed(obs: ArenaObstacle, _world_pos: Vector2) -> void:
	# Walkable grid stays unchanged (rubble is still world_low non-walkable),
	# while high_wall_grid restores static cliff/facade base + fixed shrines + active high walls,
	# and marks flow fields dirty on the exact collapse frame!
	if obs == null:
		return
	var cell_c: Vector2i = world_to_cell(obs.global_position)
	var span: int = int(ceil((obs.footprint_radius + 32.0) / float(StageBalance.TILE_SIZE_PX))) + 1
	var r0: int = maxi(0, cell_c.y - span)
	var r1: int = mini(grid_rows, cell_c.y + span + 1)
	var c0: int = maxi(0, cell_c.x - span)
	var c1: int = mini(grid_cols, cell_c.x + span + 1)
	for r: int in range(r0, r1):
		for c: int in range(c0, c1):
			var idx: int = _cell_idx(c, r)
			high_wall_grid[idx] = (
				_base_high_wall_grid[idx]
				if _base_high_wall_grid.size() == high_wall_grid.size()
				else (0 if _is_cell_inside_organic_contour(c, r) else 1)
			)

	# Re-assert any fixed shrines and remaining intact high obstacles near the collapsed cell
	for shrine: FixedShrine in get_fixed_shrines():
		var sc: Vector2i = world_to_cell(shrine.global_position)
		if abs(sc.x - cell_c.x) <= span * 2 and abs(sc.y - cell_c.y) <= span * 2:
			var sspan: int = int(
				ceil(StageBalance.SHRINE_FOOTPRINT_RADIUS_PX / float(StageBalance.TILE_SIZE_PX))
			) + 1
			for r2: int in range(maxi(0, sc.y - sspan), mini(grid_rows, sc.y + sspan + 1)):
				for c2: int in range(maxi(0, sc.x - sspan), mini(grid_cols, sc.x + sspan + 1)):
					if (
						cell_to_world(c2, r2).distance_to(
							shrine.global_position
						) <= StageBalance.SHRINE_FOOTPRINT_RADIUS_PX
						+ 10.0
					):
						high_wall_grid[_cell_idx(c2, r2)] = 1

	for other: ArenaObstacle in get_arena_obstacles():
		if other != obs and other.is_high_blocker():
			var oc: Vector2i = world_to_cell(other.global_position)
			if abs(oc.x - cell_c.x) <= span * 2 and abs(oc.y - cell_c.y) <= span * 2:
				var ospan: int = int(ceil(other.footprint_radius / float(StageBalance.TILE_SIZE_PX))) + 1
				for r2: int in range(maxi(0, oc.y - ospan), mini(grid_rows, oc.y + ospan + 1)):
					for c2: int in range(maxi(0, oc.x - ospan), mini(grid_cols, oc.x + ospan + 1)):
						if cell_to_world(c2, r2).distance_to(other.global_position) <= other.footprint_radius + 10.0:
							high_wall_grid[_cell_idx(c2, r2)] = 1
	_flow_dirty = true
	sight_revision += 1


# ==============================================================================
# Flow Field Pathfinding (Normal Ground + Large-Body Filtered)
# Incremental 8-neighbor Dial bucketed Dijkstra + lazy per-cell gradient cache.
# ==============================================================================

func update_flow_fields(player_world_pos: Vector2, force: bool = false) -> void:
	if walkable_grid.is_empty():
		return
	if large_walkable_grid.size() != walkable_grid.size():
		_bake_large_walkable_mask()
	if not force:
		_request_incremental_flow_refresh(player_world_pos, _flow_dirty)
		return

	# Synchronous exact build for startup, wall layout bakes, and contract tests
	if (
		not _flow_dirty
		and not _dial_active
		and _last_flow_player_pos.distance_squared_to(player_world_pos) < 4.0
	):
		return
	_dial_active = false
	_dial_pending_large = false
	_dial_has_queued_refresh = false
	_last_flow_player_pos = player_world_pos
	_last_large_flow_player_pos = player_world_pos
	_flow_dirty = false

	var seed_normal: Vector2i = _find_nearest_eligible_cell(player_world_pos, 0.0)
	_last_seed_normal = seed_normal
	_start_flow_job(seed_normal, false)
	_step_flow_job(999999)

	var seed_large: Vector2i = _find_nearest_eligible_cell(
		player_world_pos, StageBalance.LARGE_BODY_RADIUS_THRESHOLD_PX
	)
	_last_seed_large = seed_large
	_start_flow_job(seed_large, true)
	_step_flow_job(999999)


func _request_incremental_flow_refresh(player_world_pos: Vector2, force_dirty: bool) -> void:
	if walkable_grid.is_empty():
		return
	if not force_dirty and player_world_pos.distance_squared_to(_last_flow_player_pos) < 784.0:
		return
	if large_walkable_grid.size() != walkable_grid.size():
		_bake_large_walkable_mask()
	if _dial_active:
		_dial_queued_pos = player_world_pos
		_dial_has_queued_refresh = true
		return
	var seed_normal: Vector2i = _find_nearest_eligible_cell(player_world_pos, 0.0)
	if not force_dirty and seed_normal == _last_seed_normal:
		_last_flow_player_pos = player_world_pos
		return
	_last_flow_player_pos = player_world_pos
	_last_seed_normal = seed_normal
	_flow_dirty = false
	_dial_target_pos = player_world_pos
	_dial_pending_large = (
		force_dirty or player_world_pos.distance_squared_to(_last_large_flow_player_pos) >= 3600.0
	)
	_start_flow_job(seed_normal, false)
	_step_flow_job(FLOW_POPS_PER_PHYSICS_TICK)


func _start_flow_job(seed_cell: Vector2i, is_large: bool) -> void:
	var total: int = grid_cols * grid_rows
	if _dial_work_idist.size() != total:
		_dial_work_idist.resize(total)
	if _dial_work_fdist.size() != total:
		_dial_work_fdist.resize(total)
	if _dial_buckets.size() != FLOW_DIAL_BUCKETS:
		_dial_buckets.clear()
		for _b: int in range(FLOW_DIAL_BUCKETS):
			_dial_buckets.append([])
	for b: int in range(FLOW_DIAL_BUCKETS):
		_dial_buckets[b].clear()
	_dial_work_idist.fill(FLOW_INT_INF)
	_dial_work_fdist.fill(FLOW_INF)
	var seed_idx: int = seed_cell.y * grid_cols + seed_cell.x
	_dial_work_idist[seed_idx] = 0
	_dial_work_fdist[seed_idx] = 0.0
	_dial_buckets[0].append(seed_idx)
	_dial_is_large = is_large
	_dial_in_flight = 1
	_dial_cur_cost = 0
	_dial_active = true


func _step_flow_job(max_pops: int) -> void:
	if not _dial_active:
		return
	var cols: int = grid_cols
	var rows: int = grid_rows
	var walk: PackedByteArray = large_walkable_grid if _dial_is_large else walkable_grid
	var idist: PackedInt32Array = _dial_work_idist
	var fdist: PackedFloat32Array = _dial_work_fdist
	var buckets: Array[Array] = _dial_buckets
	var in_flight: int = _dial_in_flight
	var cur_cost: int = _dial_cur_cost
	var pops: int = 0

	while in_flight > 0 and pops < max_pops:
		var bi: int = cur_cost & 15
		var bkt: Array = buckets[bi]
		if bkt.is_empty():
			cur_cost += 1
			continue
		var n_bkt: int = bkt.size()
		var idx_b: int = 0
		var c10: int = cur_cost + FLOW_CARD_UNIT
		var c14: int = cur_cost + FLOW_DIAG_UNIT
		var fc10: float = float(c10) * FLOW_UNIT_TO_PX
		var fc14: float = float(c14) * FLOW_UNIT_TO_PX
		var bkt10: Array = buckets[c10 & 15]
		var bkt14: Array = buckets[c14 & 15]
		while idx_b < n_bkt:
			var cur: int = int(bkt[idx_b])
			idx_b += 1
			in_flight -= 1
			if idist[cur] != cur_cost:
				continue
			pops += 1
			var cx: int = cur % cols
			@warning_ignore("integer_division")
			var cy: int = cur / cols
			var w_l: bool = cx > 0 and walk[cur - 1] == 1
			var w_r: bool = cx + 1 < cols and walk[cur + 1] == 1
			var w_u: bool = cy > 0 and walk[cur - cols] == 1
			var w_d: bool = cy + 1 < rows and walk[cur + cols] == 1
			if w_l and c10 < idist[cur - 1]:
				idist[cur - 1] = c10
				fdist[cur - 1] = fc10
				bkt10.append(cur - 1)
				in_flight += 1
			if w_r and c10 < idist[cur + 1]:
				idist[cur + 1] = c10
				fdist[cur + 1] = fc10
				bkt10.append(cur + 1)
				in_flight += 1
			if w_u and c10 < idist[cur - cols]:
				idist[cur - cols] = c10
				fdist[cur - cols] = fc10
				bkt10.append(cur - cols)
				in_flight += 1
			if w_d and c10 < idist[cur + cols]:
				idist[cur + cols] = c10
				fdist[cur + cols] = fc10
				bkt10.append(cur + cols)
				in_flight += 1
			if w_u and w_l:
				var ul: int = cur - cols - 1
				if walk[ul] == 1 and c14 < idist[ul]:
					idist[ul] = c14
					fdist[ul] = fc14
					bkt14.append(ul)
					in_flight += 1
			if w_u and w_r:
				var ur: int = cur - cols + 1
				if walk[ur] == 1 and c14 < idist[ur]:
					idist[ur] = c14
					fdist[ur] = fc14
					bkt14.append(ur)
					in_flight += 1
			if w_d and w_l:
				var dl: int = cur + cols - 1
				if walk[dl] == 1 and c14 < idist[dl]:
					idist[dl] = c14
					fdist[dl] = fc14
					bkt14.append(dl)
					in_flight += 1
			if w_d and w_r:
				var dr: int = cur + cols + 1
				if walk[dr] == 1 and c14 < idist[dr]:
					idist[dr] = c14
					fdist[dr] = fc14
					bkt14.append(dr)
					in_flight += 1
		bkt.clear()
		cur_cost += 1

	_dial_in_flight = in_flight
	_dial_cur_cost = cur_cost
	if in_flight > 0:
		return

	# O(1) double-buffer swap (zero 5,940-cell GDScript copy loop spike!)
	if _dial_is_large:
		var prev_large: PackedFloat32Array = large_flow_dist_grid
		large_flow_dist_grid = _dial_work_fdist
		_dial_work_fdist = prev_large
		_flow_large_rev += 1
	else:
		var prev_norm: PackedFloat32Array = flow_dist_grid
		flow_dist_grid = _dial_work_fdist
		_dial_work_fdist = prev_norm
		_flow_normal_rev += 1

	_dial_active = false
	if not _dial_is_large and _dial_pending_large:
		_dial_pending_large = false
		var seed_large: Vector2i = _find_nearest_eligible_cell(
			_dial_target_pos, StageBalance.LARGE_BODY_RADIUS_THRESHOLD_PX
		)
		if seed_large != _last_seed_large:
			_last_seed_large = seed_large
			_last_large_flow_player_pos = _dial_target_pos
			_start_flow_job(seed_large, true)
		elif _dial_has_queued_refresh:
			_dial_has_queued_refresh = false
			_request_incremental_flow_refresh(_dial_queued_pos, _flow_dirty)
	elif _dial_has_queued_refresh:
		_dial_has_queued_refresh = false
		_request_incremental_flow_refresh(_dial_queued_pos, _flow_dirty)


func _find_nearest_eligible_cell(world_pos: Vector2, min_clear: float) -> Vector2i:
	var start: Vector2i = world_to_cell(world_pos)
	var s_idx: int = _cell_idx(start.x, start.y)
	if walkable_grid[s_idx] == 1 and clearance_grid[s_idx] >= min_clear:
		return start
	for rad: int in range(1, 18):
		var best_cell: Vector2i = Vector2i(-1, -1)
		var best_d2: float = 1e12
		for dy: int in range(-rad, rad + 1):
			for dx: int in range(-rad, rad + 1):
				if absi(dx) != rad and absi(dy) != rad:
					continue
				var cx: int = start.x + dx
				var cy: int = start.y + dy
				if cx < 0 or cx >= grid_cols or cy < 0 or cy >= grid_rows:
					continue
				var idx: int = _cell_idx(cx, cy)
				if walkable_grid[idx] == 1 and clearance_grid[idx] >= min_clear:
					var d2: float = cell_to_world(cx, cy).distance_squared_to(world_pos)
					if d2 < best_d2:
						best_d2 = d2
						best_cell = Vector2i(cx, cy)
		if best_cell.x >= 0:
			return best_cell
	return world_to_cell(get_spawn_position())


func _compute_cell_flow_dir(
	c: int,
	r: int,
	idx: int,
	dist_buf: PackedFloat32Array,
	walk: PackedByteArray
) -> Vector2:
	var my_d: float = dist_buf[idx]
	if my_d >= FLOW_INF * 0.5:
		return Vector2.ZERO
	var cols: int = grid_cols
	var rows: int = grid_rows
	var best_d: float = my_d
	var best_v: Vector2 = Vector2.ZERO
	var has_l: bool = c > 0
	var has_r: bool = c + 1 < cols
	var has_u: bool = r > 0
	var has_d: bool = r + 1 < rows
	var wl: bool = has_l and walk[idx - 1] == 1
	var wr: bool = has_r and walk[idx + 1] == 1
	var wu: bool = has_u and walk[idx - cols] == 1
	var wd: bool = has_d and walk[idx + cols] == 1
	if has_l:
		var d_l: float = dist_buf[idx - 1]
		if d_l < best_d:
			best_d = d_l
			best_v = Vector2(-1.0, 0.0)
	if has_r:
		var d_r: float = dist_buf[idx + 1]
		if d_r < best_d:
			best_d = d_r
			best_v = Vector2(1.0, 0.0)
	if has_u:
		var d_u: float = dist_buf[idx - cols]
		if d_u < best_d:
			best_d = d_u
			best_v = Vector2(0.0, -1.0)
	if has_d:
		var d_d: float = dist_buf[idx + cols]
		if d_d < best_d:
			best_d = d_d
			best_v = Vector2(0.0, 1.0)
	if wu and wl:
		var d_ul: float = dist_buf[idx - cols - 1]
		if d_ul < best_d:
			best_d = d_ul
			best_v = Vector2(-DIAG_INV, -DIAG_INV)
	if wu and wr:
		var d_ur: float = dist_buf[idx - cols + 1]
		if d_ur < best_d:
			best_d = d_ur
			best_v = Vector2(DIAG_INV, -DIAG_INV)
	if wd and wl:
		var d_dl: float = dist_buf[idx + cols - 1]
		if d_dl < best_d:
			best_d = d_dl
			best_v = Vector2(-DIAG_INV, DIAG_INV)
	if wd and wr:
		var d_dr: float = dist_buf[idx + cols + 1]
		if d_dr < best_d:
			best_v = Vector2(DIAG_INV, DIAG_INV)
	return best_v


func get_flow_direction(world_pos: Vector2, foot_radius: float = 12.0) -> Vector2:
	var use_large: bool = foot_radius >= StageBalance.LARGE_BODY_RADIUS_THRESHOLD_PX
	var c: Vector2i = world_to_cell(world_pos)
	var idx: int = c.y * grid_cols + c.x
	if use_large:
		if _large_flow_dir_stamp[idx] != _flow_large_rev:
			large_flow_dir_grid[idx] = _compute_cell_flow_dir(
				c.x, c.y, idx, large_flow_dist_grid, large_walkable_grid
			)
			_large_flow_dir_stamp[idx] = _flow_large_rev
		var l_dir: Vector2 = large_flow_dir_grid[idx]
		if l_dir.length_squared() > 0.01:
			return l_dir
	if _flow_dir_stamp[idx] != _flow_normal_rev:
		flow_dir_grid[idx] = _compute_cell_flow_dir(
			c.x, c.y, idx, flow_dist_grid, walkable_grid
		)
		_flow_dir_stamp[idx] = _flow_normal_rev
	var n_dir: Vector2 = flow_dir_grid[idx]
	if n_dir.length_squared() > 0.01:
		return n_dir
	# Fallback if body was knocked slightly onto a blocked boundary cell: point toward clearance
	# gradient
	return get_clearance_gradient(world_pos)


func get_flow_distance_at(world_pos: Vector2, foot_radius: float = 12.0) -> float:
	var c: Vector2i = world_to_cell(world_pos)
	var idx: int = _cell_idx(c.x, c.y)
	if foot_radius >= StageBalance.LARGE_BODY_RADIUS_THRESHOLD_PX:
		var ld: float = large_flow_dist_grid[idx]
		if ld < FLOW_INF * 0.5:
			return ld
	return flow_dist_grid[idx]


# ==============================================================================
# Line-Of-Sight & AoE Drop Anti-Wall-Clip & Clear Point Projection
# ==============================================================================

func _is_segment_far_from_obstacles(
	from_pos: Vector2, to_pos: Vector2, min_clearance: float = 28.0
) -> bool:
	if (
		clearance_grid.is_empty()
		or not camera_bounds.has_point(from_pos)
		or not camera_bounds.has_point(to_pos)
	):
		return false
	var dist: float = from_pos.distance_to(to_pos)
	var steps: int = maxi(1, int(ceil(dist / 24.0)))
	for i: int in range(steps + 1):
		var p: Vector2 = from_pos.lerp(to_pos, float(i) / float(steps))
		var c: Vector2i = world_to_cell(p)
		if clearance_grid[c.y * grid_cols + c.x] < min_clearance:
			return false
	return true


func has_high_wall_line_of_sight(from_pos: Vector2, to_pos: Vector2) -> bool:
	if _is_segment_far_from_obstacles(from_pos, to_pos, 28.0):
		return true
	if is_inside_tree() and get_world_2d() != null:
		var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			from_pos, to_pos, StageBalance.LAYER_WORLD
		)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		return space.intersect_ray(query).is_empty()
	return _grid_raycast_clear(from_pos, to_pos, true)


func has_ground_walk_line_of_sight(from_pos: Vector2, to_pos: Vector2) -> bool:
	if _is_segment_far_from_obstacles(from_pos, to_pos, 28.0):
		return true
	if is_inside_tree() and get_world_2d() != null:
		var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			from_pos, to_pos, StageBalance.MASK_GROUND_WALKER
		)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		return space.intersect_ray(query).is_empty()
	return _grid_raycast_clear(from_pos, to_pos, false)


func _grid_raycast_clear(from_pos: Vector2, to_pos: Vector2, high_only: bool) -> bool:
	var dist: float = from_pos.distance_to(to_pos)
	if dist <= 4.0:
		return true
	var steps: int = maxi(2, int(ceil(dist / 16.0)))
	for i: int in range(1, steps):
		var p: Vector2 = from_pos.lerp(to_pos, float(i) / float(steps))
		var c: Vector2i = world_to_cell(p)
		if high_only:
			if is_cell_high_wall(c.x, c.y):
				return false
		else:
			if not is_cell_walkable(c.x, c.y):
				return false
	return true


func resolve_aoe_drop_position(
	desired_pos: Vector2,
	core_radius: float = StageBalance.AOE_DEFAULT_CORE_RADIUS_PX,
	zone_radius: float = 0.0
) -> Vector2:
	var safe_box: Rect2 = camera_bounds.grow(-96.0)
	var pos := Vector2(
		clampf(desired_pos.x, safe_box.position.x, safe_box.end.x),
		clampf(desired_pos.y, safe_box.position.y, safe_box.end.y)
	)
	var req_core: float = maxf(8.0, core_radius)

	# Step 1: Push hard base out of any high wall, cliff, sea, or low cover
	for _iter: int in range(6):
		var c_now: float = get_clearance_at(pos)
		if c_now >= req_core:
			break
		var g: Vector2 = get_clearance_gradient(pos)
		pos += g * maxf(10.0, (req_core - c_now) + 6.0)
		pos.x = clampf(pos.x, safe_box.position.x, safe_box.end.x)
		pos.y = clampf(pos.y, safe_box.position.y, safe_box.end.y)

	if get_clearance_at(pos) < req_core:
		pos = _find_nearest_world_with_clearance(desired_pos, req_core + 4.0, false)

	# Step 2: Pull persistent zone center gently away from walls without exceeding 0.45 * zone_radius
	# total shift
	var c_after: float = get_clearance_at(pos)
	var already_shifted: float = pos.distance_to(desired_pos)
	var max_zone_shift: float = StageBalance.AOE_PULLBACK_MAX_RATIO * zone_radius
	if zone_radius > req_core and c_after < zone_radius and already_shifted < max_zone_shift:
		var intrusion: float = zone_radius - c_after
		var pull_cap: float = minf(max_zone_shift - already_shifted, intrusion)
		var sub_step: float = pull_cap * 0.25
		if sub_step > 1.0:
			for _k: int in range(4):
				var g_zone: Vector2 = get_clearance_gradient(pos)
				var next_p: Vector2 = pos + g_zone * sub_step
				if get_clearance_at(next_p) > get_clearance_at(pos) + 0.5:
					pos = next_p
				else:
					break

	# Step 3: Exact PhysicsShapeQueryParameters2D verification against world | world_low (quantization
	# guard)
	if is_inside_tree() and get_world_2d() != null and get_clearance_at(pos) < req_core + 26.0:
		pos = _refine_circle_free_via_physics(pos, req_core)

	return pos


func _refine_circle_free_via_physics(pos: Vector2, radius: float) -> Vector2:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	_aoe_query_shape.radius = maxf(4.0, radius)
	if _aoe_query_params == null:
		_aoe_query_params = PhysicsShapeQueryParameters2D.new()
		_aoe_query_params.shape = _aoe_query_shape
		_aoe_query_params.collision_mask = StageBalance.MASK_GROUND_WALKER
		_aoe_query_params.collide_with_bodies = true
		_aoe_query_params.collide_with_areas = false
	var params: PhysicsShapeQueryParameters2D = _aoe_query_params

	var cur: Vector2 = pos
	for _step: int in range(4):
		params.transform = Transform2D(0.0, cur)
		if space.intersect_shape(params, 1).is_empty():
			return cur
		cur += get_clearance_gradient(cur) * 8.0

	params.transform = Transform2D(0.0, cur)
	if space.intersect_shape(params, 1).is_empty():
		return cur

	# Radial 8-direction fallback if gradient hit a narrow saddle
	for ring_d: float in [16.0, 32.0, 48.0]:
		for dir_i: int in range(8):
			var ang: float = float(dir_i) * (TAU / 8.0)
			var test_p: Vector2 = cur + Vector2(cos(ang), sin(ang)) * ring_d
			if get_clearance_at(test_p) < radius * 0.75:
				continue
			params.transform = Transform2D(0.0, test_p)
			if space.intersect_shape(params, 1).is_empty():
				return test_p
	return cur


func find_clear_point(
	desired_pos: Vector2,
	min_clearance: float = StageBalance.PICKUP_MIN_CLEARANCE_PX,
	require_connected: bool = false,
	use_physics_refine: bool = true
) -> Vector2:
	var safe_box: Rect2 = camera_bounds.grow(-72.0)
	var clamped := Vector2(
		clampf(desired_pos.x, safe_box.position.x, safe_box.end.x),
		clampf(desired_pos.y, safe_box.position.y, safe_box.end.y)
	)
	var ok_conn: bool = (not require_connected) or (get_flow_distance_at(clamped) < FLOW_INF * 0.5)
	var clr_clamped: float = get_clearance_at(clamped)
	if is_world_walkable(clamped) and clr_clamped >= min_clearance and ok_conn:
		if (
			use_physics_refine
			and is_inside_tree()
			and get_world_2d() != null
			and clr_clamped < min_clearance + 26.0
		):
			return _refine_circle_free_via_physics(clamped, min_clearance)
		return clamped

	var projected: Vector2 = _find_nearest_world_with_clearance(
		clamped, min_clearance, require_connected
	)
	if (
		use_physics_refine
		and is_inside_tree()
		and get_world_2d() != null
		and get_clearance_at(projected) < min_clearance + 26.0
	):
		return _refine_circle_free_via_physics(projected, min_clearance)
	return projected


func _find_nearest_world_with_clearance(
	origin: Vector2,
	min_clear: float,
	require_connected: bool
) -> Vector2:
	var start: Vector2i = world_to_cell(origin)
	var best_world: Vector2 = get_spawn_position()
	var best_d2: float = 1e15
	for rad: int in range(0, 28):
		var found_in_ring: bool = false
		for dy: int in range(-rad, rad + 1):
			for dx: int in range(-rad, rad + 1):
				if rad > 0 and absi(dx) != rad and absi(dy) != rad:
					continue
				var cx: int = start.x + dx
				var cy: int = start.y + dy
				if cx < 0 or cx >= grid_cols or cy < 0 or cy >= grid_rows:
					continue
				var idx: int = _cell_idx(cx, cy)
				if walkable_grid[idx] == 0 or clearance_grid[idx] < min_clear:
					continue
				if require_connected and flow_dist_grid[idx] >= FLOW_INF * 0.5:
					continue
				var wpos: Vector2 = cell_to_world(cx, cy)
				var d2: float = wpos.distance_squared_to(origin)
				if d2 < best_d2:
					best_d2 = d2
					best_world = wpos
					found_in_ring = true
		if found_in_ring:
			return best_world
	return best_world


func pick_valid_spawn_position(
	player_pos: Vector2,
	view_rect: Rect2,
	rng: RandomNumberGenerator,
	monster_foot_radius: float = 14.0,
	min_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MIN_PX,
	max_margin: float = TimelineBalance.SPAWN_OUTER_MARGIN_MAX_PX
) -> Vector2:
	update_flow_fields(player_pos, false)
	var req_clear: float = monster_foot_radius + 8.0
	var excl_rect: Rect2 = view_rect.grow(24.0)
	var outer_rect: Rect2 = view_rect.grow(maxf(min_margin + 12.0, max_margin))
	var walk_safe: Rect2 = walkable_bounds.grow(-24.0)

	# Up to 8 perimeter ring attempts checked against walkable_grid, clearance, and player connectivity
	for attempt: int in range(8):
		var side: int = (_spawn_sector_cursor + attempt + rng.randi_range(0, 1)) % 4
		if attempt == 0:
			_spawn_sector_cursor = (_spawn_sector_cursor + 1) % 4
		var margin: float = rng.randf_range(min_margin, maxf(min_margin + 8.0, max_margin))
		var cand: Vector2 = player_pos
		var span_x0: float = maxf(walk_safe.position.x, outer_rect.position.x)
		var span_x1: float = minf(walk_safe.end.x, outer_rect.end.x)
		var span_y0: float = maxf(walk_safe.position.y, outer_rect.position.y)
		var span_y1: float = minf(walk_safe.end.y, outer_rect.end.y)
		match side:
			0:
				var x_hi: float = view_rect.position.x - 32.0
				var x_lo: float = view_rect.position.x - margin
				cand = Vector2(
					rng.randf_range(minf(x_lo, x_hi), maxf(x_lo, x_hi)), rng.randf_range(span_y0, span_y1)
				)
			1:
				var x_lo_r: float = view_rect.end.x + 32.0
				var x_hi_r: float = view_rect.end.x + margin
				cand = Vector2(
					rng.randf_range(minf(x_lo_r, x_hi_r), maxf(x_lo_r, x_hi_r)), rng.randf_range(span_y0, span_y1)
				)
			2:
				var y_hi: float = view_rect.position.y - 32.0
				var y_lo: float = view_rect.position.y - margin
				cand = Vector2(
					rng.randf_range(span_x0, span_x1), rng.randf_range(minf(y_lo, y_hi), maxf(y_lo, y_hi))
				)
			_:
				var y_lo_b: float = view_rect.end.y + 32.0
				var y_hi_b: float = view_rect.end.y + margin
				cand = Vector2(
					rng.randf_range(span_x0, span_x1), rng.randf_range(minf(y_lo_b, y_hi_b), maxf(y_lo_b, y_hi_b))
				)

		var fixed: Vector2 = find_clear_point(cand, req_clear, true)
		if (
			not excl_rect.has_point(fixed)
			and is_world_walkable(fixed)
			and get_clearance_at(fixed) >= req_clear
			and get_flow_distance_at(fixed, monster_foot_radius) < FLOW_INF * 0.5
		):
			return fixed

	# Fallback after 8 failed samples: pick along flow-field iso-distance contour outside view_rect
	var iso_candidates: Array[Vector2] = []
	for r: int in range(
		StageBalance.BORDER_DEPTH_TILES, grid_rows - StageBalance.BORDER_DEPTH_TILES, 2
	):
		for c: int in range(
			StageBalance.BORDER_DEPTH_TILES, grid_cols - StageBalance.BORDER_DEPTH_TILES, 2
		):
			var idx: int = _cell_idx(c, r)
			if walkable_grid[idx] == 0 or clearance_grid[idx] < req_clear:
				continue
			var fd: float = flow_dist_grid[idx]
			if fd < 380.0 or fd > 920.0:
				continue
			var wpos: Vector2 = cell_to_world(c, r)
			if not excl_rect.has_point(wpos):
				iso_candidates.append(wpos)
	if not iso_candidates.is_empty():
		return iso_candidates[rng.randi_range(0, iso_candidates.size() - 1)]

	# Ultimate fallback if viewport covers almost entire small test arena
	return find_clear_point(get_spawn_position() + Vector2(220.0, 0.0), req_clear, true)


# ==============================================================================
# Seeded Random Obstacle Layout (Poisson Disk + >=192px Net Corridor + BFS Guard)
# ==============================================================================

## Override in region scripts to provide region-specific obstacle archetypes and ecological sector
## weights.
func _get_seeded_obstacle_archetypes() -> Array[Dictionary]:
	return []


## Override in region scripts to protect main stone roads or plaza clearings from random obstacles.
func _is_point_in_protected_corridor(world_pos: Vector2) -> bool:
	if world_pos.distance_to(get_spawn_position()) < StageBalance.SPAWN_SAFE_RADIUS_PX:
		return true
	if world_pos.distance_to(get_cover_cliff_position()) < StageBalance.CLIFF_SAFE_RADIUS_PX:
		return true
	for shrine: FixedShrine in get_fixed_shrines():
		if world_pos.distance_to(shrine.global_position) < StageBalance.SHRINE_SAFE_RADIUS_PX:
			return true
	return false


func _get_sector_for_point(world_pos: Vector2) -> StringName:
	var rel: Vector2 = (world_pos - walkable_bounds.position) / walkable_bounds.size
	if rel.distance_to(Vector2(0.50, 0.48)) <= 0.19:
		return &"central_plaza"
	if rel.x < 0.34 and rel.y < 0.62:
		return &"west_shallows"
	if rel.x < 0.42 and rel.y >= 0.62:
		return &"southwest_ruins"
	if rel.x >= 0.64 and rel.y < 0.62:
		return &"east_wisteria_woods"
	return &"southeast_slope"


func generate_seeded_layout(rng: RandomNumberGenerator) -> int:
	if _dynamic_props_group == null or rng == null:
		bake_navigation_grids()
		return 0

	# Clear any prior dynamic props cleanly before rebaking base contour
	for old_obs: ArenaObstacle in _spawned_random_obstacles:
		if is_instance_valid(old_obs):
			_dynamic_props_group.remove_child(old_obs)
			old_obs.queue_free()
	_spawned_random_obstacles.clear()
	for old_dec: ArenaObstacle in _spawned_decor_props:
		if is_instance_valid(old_dec):
			_dynamic_props_group.remove_child(old_dec)
			old_dec.queue_free()
	_spawned_decor_props.clear()

	bake_navigation_grids()

	var archetypes: Array[Dictionary] = _get_seeded_obstacle_archetypes()
	if archetypes.is_empty():
		return 0

	var existing_circles: Array[Dictionary] = []
	for shrine: FixedShrine in get_fixed_shrines():
		existing_circles.append({
			"pos": shrine.global_position,
			"radius": StageBalance.SHRINE_FOOTPRINT_RADIUS_PX,
		})
	for mech: WorldMechanism in get_world_mechanisms():
		existing_circles.append({
			"pos": mech.global_position,
			"radius": 64.0,
		})
	for vp: TideVaultPortal in get_tide_vault_portals():
		existing_circles.append({
			"pos": vp.global_position,
			"radius": 56.0,
		})
	if _props_group != null:
		for child: Node in _props_group.get_children():
			if child is ArenaObstacle and (child as ArenaObstacle).is_walkable_blocker():
				existing_circles.append({
					"pos": (child as ArenaObstacle).global_position,
					"radius": (child as ArenaObstacle).footprint_radius,
				})

	var target_count: int = rng.randi_range(
		StageBalance.RANDOM_OBSTACLE_TARGET_MIN,
		StageBalance.RANDOM_OBSTACLE_TARGET_MAX
	)
	var high_wall_count: int = 0
	var placed_count: int = 0
	var max_attempts: int = 220

	for _attempt: int in range(max_attempts):
		if placed_count >= target_count:
			break
		var cand_pos := Vector2(
			rng.randf_range(walkable_bounds.position.x + 96.0, walkable_bounds.end.x - 96.0),
			rng.randf_range(walkable_bounds.position.y + 96.0, walkable_bounds.end.y - 96.0)
		)
		if not is_world_walkable(cand_pos):
			continue
		if _is_point_in_protected_corridor(cand_pos):
			continue

		var sector: StringName = _get_sector_for_point(cand_pos)
		var allow_high: bool = (
			high_wall_count < StageBalance.RANDOM_HIGH_WALL_MAX
		) and (sector != &"central_plaza")
		var arch: Dictionary = _pick_weighted_archetype(archetypes, sector, allow_high, rng)
		if arch.is_empty():
			continue

		var f_rad: float = float(arch.get("footprint_radius", 26.0))
		# 1) Distance from organic shore/cliff >= 96px + footprint_radius
		if get_shore_clearance_at(cand_pos) < f_rad + StageBalance.OBSTACLE_SHORE_MARGIN_PX:
			continue

		# 2) Net corridor clearance >= 192px against ALL placed & static obstacles/shrines
		var too_close: bool = false
		for oc: Dictionary in existing_circles:
			var o_pos: Vector2 = oc["pos"] as Vector2
			var o_rad: float = float(oc["radius"])
			if cand_pos.distance_to(o_pos) < f_rad + o_rad + StageBalance.MIN_CORRIDOR_CLEARANCE_PX:
				too_close = true
				break
		if too_close:
			continue

		var obs_scene: PackedScene = arch.get("scene", OBSTACLE_SCENE) as PackedScene
		var inst: ArenaObstacle = obs_scene.instantiate() as ArenaObstacle
		var kind_val: ArenaObstacle.Kind = int(
			arch.get("kind", ArenaObstacle.Kind.LOW_COVER)
		) as ArenaObstacle.Kind
		_dynamic_props_group.add_child(inst)
		inst.global_position = cand_pos.round()
		var f_polys: Array[PackedVector2Array] = []
		if arch.has("footprint_polygons"):
			for p_arr: Variant in (arch["footprint_polygons"] as Array):
				f_polys.append(p_arr as PackedVector2Array)
		var r_polys: Array[PackedVector2Array] = []
		if arch.has("rubble_polygons"):
			for rp_arr: Variant in (arch["rubble_polygons"] as Array):
				r_polys.append(rp_arr as PackedVector2Array)
		inst.setup_obstacle(
			kind_val,
			f_rad,
			arch.get("intact_tex") as Texture2D,
			arch.get("sprite_offset", Vector2(0.0, -32.0)) as Vector2,
			arch.get("cracked_tex") as Texture2D,
			arch.get("rubble_tex") as Texture2D,
			bool(arch.get("blocks_canopy", kind_val != ArenaObstacle.Kind.LOW_COVER)),
			arch.get("canopy_size", Vector2(76.0, 64.0)) as Vector2,
			arch.get("canopy_offset", Vector2(0.0, -44.0)) as Vector2,
			f_polys,
			r_polys,
			arch.get("rubble_sprite_offset", Vector2.ZERO) as Vector2,
			arch.get("occlude_polygon", PackedVector2Array()) as PackedVector2Array
		)
		if not inst.wall_collapsed.is_connected(_on_obstacle_wall_collapsed):
			inst.wall_collapsed.connect(_on_obstacle_wall_collapsed)

		_spawned_random_obstacles.append(inst)
		existing_circles.append({"pos": inst.global_position, "radius": f_rad})
		placed_count += 1
		if kind_val == ArenaObstacle.Kind.HIGH_SOLID or kind_val == ArenaObstacle.Kind.HIGH_DESTRUCTIBLE:
			high_wall_count += 1

	bake_navigation_grids()

	# 3) Connectivity BFS guard: ensure spawn reaches all FixedShrines & NE Cliff Viewpoint cleanly
	while not verify_landmarks_reachable() and not _spawned_random_obstacles.is_empty():
		var culled: ArenaObstacle = _spawned_random_obstacles.pop_back() as ArenaObstacle
		if is_instance_valid(culled):
			_dynamic_props_group.remove_child(culled)
			culled.queue_free()
			placed_count -= 1
		bake_navigation_grids()

	if _flow_dirty:
		update_flow_fields(get_spawn_position(), true)
	return placed_count


func _pick_weighted_archetype(
	archetypes: Array[Dictionary],
	sector: StringName,
	allow_high: bool,
	rng: RandomNumberGenerator
) -> Dictionary:
	var pool: Array[Dictionary] = []
	var sum_w: float = 0.0
	for entry: Dictionary in archetypes:
		var k: int = int(entry.get("kind", ArenaObstacle.Kind.LOW_COVER))
		if (
			not allow_high
			and (k == ArenaObstacle.Kind.HIGH_SOLID or k == ArenaObstacle.Kind.HIGH_DESTRUCTIBLE)
		):
			continue
		var weights: Dictionary = entry.get("sector_weights", {}) as Dictionary
		var w: float = float(weights.get(sector, entry.get("default_weight", 1.0)))
		if w <= 0.001:
			continue
		pool.append({"entry": entry, "w": w})
		sum_w += w
	if pool.is_empty() or sum_w <= 0.0:
		return {}
	var roll: float = rng.randf() * sum_w
	var acc: float = 0.0
	for item: Dictionary in pool:
		acc += float(item["w"])
		if roll <= acc:
			return item["entry"] as Dictionary
	return pool[pool.size() - 1]["entry"] as Dictionary


func verify_landmarks_reachable() -> bool:
	update_flow_fields(get_spawn_position(), true)
	var cliff_c: Vector2i = _find_nearest_eligible_cell(get_cover_cliff_position(), 16.0)
	if flow_dist_grid[_cell_idx(cliff_c.x, cliff_c.y)] >= FLOW_INF * 0.5:
		return false
	for shrine: FixedShrine in get_fixed_shrines():
		var sc: Vector2i = _find_nearest_eligible_cell(shrine.global_position, 18.0)
		if flow_dist_grid[_cell_idx(sc.x, sc.y)] >= FLOW_INF * 0.5:
			return false
	return true
