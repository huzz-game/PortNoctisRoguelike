extends StageFieldBase
## Region 1 · Wisteria Shallows (紫霜浅滩) functional combat arena controller.
## Organic sea-cliff / shallow-bay / North-Gate seawall contour with hero-scaled functional
## obstacles only: destructible high seawalls (`world` -> `world_low` rubble) and waist-high
## coastal boulders (`world_low`), each backed by deterministic bottom-footprint polygons.

const TEX_WALL_INTACT: Texture2D = preload(
	"res://stages/wisteria_shallows/assets/prop_seawall_intact_112x96.png"
)
const TEX_WALL_CRACKED: Texture2D = preload(
	"res://stages/wisteria_shallows/assets/prop_seawall_cracked_112x96.png"
)
const TEX_WALL_RUBBLE: Texture2D = preload(
	"res://stages/wisteria_shallows/assets/prop_seawall_rubble_112x64.png"
)
const TEX_BOULDER_LOW: Texture2D = preload(
	"res://stages/wisteria_shallows/assets/prop_boulder_low_80x56.png"
)

# Deterministic bottom-footprint polygons (y=0 at visual ground base)
static var _poly_seawall_high: PackedVector2Array = PackedVector2Array([
	Vector2(-33.0, -28.72),
	Vector2(31.0, -28.72),
	Vector2(37.0, -22.72),
	Vector2(37.0, -6.8),
	Vector2(31.0, -0.8),
	Vector2(-33.0, -0.8),
	Vector2(-39.0, -6.8),
	Vector2(-39.0, -22.72),
])

static var _poly_seawall_rubble: PackedVector2Array = PackedVector2Array([
	Vector2(37.0, -1.68),
	Vector2(32.18, 2.96),
	Vector2(19.0, 6.36),
	Vector2(1.0, 7.6),
	Vector2(-17.0, 6.36),
	Vector2(-30.18, 2.96),
	Vector2(-35.0, -1.68),
	Vector2(-30.18, -6.32),
	Vector2(-17.0, -9.72),
	Vector2(1.0, -10.96),
	Vector2(19.0, -9.72),
	Vector2(32.18, -6.32),
])

static var _poly_seawall_occlude: PackedVector2Array = PackedVector2Array([
	Vector2(-40.0, -81.0),
	Vector2(39.0, -81.0),
	Vector2(42.0, -78.0),
	Vector2(42.0, -48.0),
	Vector2(40.0, -47.0),
	Vector2(40.0, -1.0),
	Vector2(38.0, 1.0),
	Vector2(-39.0, 1.0),
	Vector2(-41.0, -1.0),
	Vector2(-41.0, -47.0),
	Vector2(-43.0, -48.0),
	Vector2(-43.0, -78.0),
])

static var _poly_boulder_low: PackedVector2Array = PackedVector2Array([
	Vector2(23.0, -1.73),
	Vector2(19.92, 3.13),
	Vector2(11.5, 6.7),
	Vector2(0.0, 8.0),
	Vector2(-11.5, 6.7),
	Vector2(-19.92, 3.13),
	Vector2(-23.0, -1.73),
	Vector2(-19.92, -6.6),
	Vector2(-11.5, -10.16),
	Vector2(0.0, -11.46),
	Vector2(11.5, -10.16),
	Vector2(19.92, -6.6),
])


var _edge_cache_cols: int = 0
var _edge_cache_rows: int = 0
var _north_edge_by_col: PackedInt32Array = PackedInt32Array()
var _south_edge_by_col: PackedInt32Array = PackedInt32Array()
var _west_cove_by_row: PackedInt32Array = PackedInt32Array()
var _east_cliff_by_row: PackedInt32Array = PackedInt32Array()


func _ensure_contour_edge_cache() -> void:
	if _edge_cache_cols == grid_cols and _edge_cache_rows == grid_rows:
		return
	_edge_cache_cols = grid_cols
	_edge_cache_rows = grid_rows
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	_north_edge_by_col.resize(grid_cols)
	_south_edge_by_col.resize(grid_cols)
	for col: int in range(grid_cols):
		_north_edge_by_col[col] = b_pad + 1 + int(
			round(1.6 * sin(float(col) * 0.16 + 0.4) + 0.9 * cos(float(col) * 0.31))
		)
		var south_gate_dip: int = -1 if (col >= 39 and col <= 51) else 0
		_south_edge_by_col[col] = (
			grid_rows - b_pad - 1 - south_gate_dip
			- maxi(0, int(round(1.5 * cos(float(col) * 0.15) + 0.8 * sin(float(col) * 0.29))))
		)
	_west_cove_by_row.resize(grid_rows)
	_east_cliff_by_row.resize(grid_rows)
	for row: int in range(grid_rows):
		_west_cove_by_row[row] = b_pad + 2 + maxi(
			0, int(round(2.4 * sin(float(row) * 0.14 - 0.5) + 1.1 * cos(float(row) * 0.27)))
		)
		_east_cliff_by_row[row] = (
			grid_cols - b_pad - 1
			- maxi(0, int(round(1.5 * sin(float(row) * 0.18 + 1.1) + 0.8 * cos(float(row) * 0.34))))
		)


func _is_cell_inside_organic_contour(col: int, row: int) -> bool:
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	if col < b_pad - 2 or col >= grid_cols - b_pad or row < b_pad or row >= grid_rows - b_pad:
		return false

	# 1. Northeast Secret Cliff Viewpoint promontory (col 72..84, row 6..15 -> anchor ~(2512, 320))
	if col >= 72 and col <= 84 and row >= 6 and row <= 15:
		return true

	# 2. West Shallow Tidewater Bay with jutting coastal spit (row 24..29, col 4..12)
	if row >= 24 and row <= 29 and col >= 4 and col <= 12:
		return true

	_ensure_contour_edge_cache()
	if row < _north_edge_by_col[col]:
		return false
	if row >= _south_edge_by_col[col]:
		return false
	if col < _west_cove_by_row[row]:
		return false
	if col >= _east_cliff_by_row[row]:
		return false
	return true


func _is_point_in_protected_corridor(world_pos: Vector2) -> bool:
	if super._is_point_in_protected_corridor(world_pos):
		return true
	# Protect central Star-Disk Plaza core & main curved cobblestone road from South Gate -> Plaza ->
	# North Monolith
	var plaza_center := Vector2(1440.0, 1056.0)
	if world_pos.distance_to(plaza_center) < 196.0:
		return true
	if world_pos.y >= 420.0 and world_pos.y <= 1920.0:
		var road_x: float = 1440.0 + sin((world_pos.y - 1056.0) * 0.0042) * 84.0
		if absf(world_pos.x - road_x) < StageBalance.MAIN_ROAD_SAFE_HALF_WIDTH_PX:
			return true
	return false


func _get_seeded_obstacle_archetypes() -> Array[Dictionary]:
	return [
		{
			"id": &"seawall_destructible",
			"kind": ArenaObstacle.Kind.HIGH_DESTRUCTIBLE,
			"footprint_radius": 38.0,
			"intact_tex": TEX_WALL_INTACT,
			"cracked_tex": TEX_WALL_CRACKED,
			"rubble_tex": TEX_WALL_RUBBLE,
			"sprite_offset": Vector2(0.0, -43.0),
			"rubble_sprite_offset": Vector2(0.0, -17.6),
			"blocks_canopy": true,
			"canopy_size": Vector2(88.0, 62.0),
			"canopy_offset": Vector2(0.0, -54.0),
			"footprint_polygons": [_poly_seawall_high],
			"rubble_polygons": [_poly_seawall_rubble],
			"occlude_polygon": _poly_seawall_occlude,
			"sector_weights": {
				&"southwest_ruins": 2.4,
				&"southeast_slope": 1.6,
				&"east_wisteria_woods": 1.8,
				&"west_shallows": 1.0,
				&"central_plaza": 0.0,
			},
		},
		{
			"id": &"coastal_boulder_low",
			"kind": ArenaObstacle.Kind.LOW_COVER,
			"footprint_radius": 23.0,
			"intact_tex": TEX_BOULDER_LOW,
			"sprite_offset": Vector2(0.0, -13.2),
			"blocks_canopy": false,
			"footprint_polygons": [_poly_boulder_low],
			"sector_weights": {
				&"west_shallows": 2.6,
				&"central_plaza": 1.8,
				&"southwest_ruins": 1.8,
				&"southeast_slope": 2.0,
				&"east_wisteria_woods": 2.0,
			},
		},
	]
