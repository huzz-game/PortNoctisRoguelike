extends StageFieldBase
## Region 2 · Wreckmist Bay (沉舟雾湾) functional combat arena controller.
## Shipwreck reef archipelago & fogbound boardwalk causeway using bespoke Wreckmist Bay
## props (shipwreck ribs, broken pier segments, barnacle reefs, sunken anchors).

const TEX_SHIPWRECK_RIB: Texture2D = preload(
	"res://stages/wreckmist_bay/assets/prop_shipwreck_rib_128x96.png"
)
const TEX_BROKEN_PIER: Texture2D = preload(
	"res://stages/wreckmist_bay/assets/prop_broken_pier_128x96.png"
)
const TEX_BARNACLE_REEF: Texture2D = preload(
	"res://stages/wreckmist_bay/assets/prop_barnacle_reef_64x64.png"
)
const TEX_SUNKEN_ANCHOR: Texture2D = preload(
	"res://stages/wreckmist_bay/assets/prop_sunken_anchor_64x64.png"
)
const TEX_WRECK_CRATE: Texture2D = preload(
	"res://stages/wreckmist_bay/assets/prop_wreck_crate_48x48.png"
)

static var _poly_shipwreck_high: PackedVector2Array = PackedVector2Array([
	Vector2(-42.0, -26.0),
	Vector2(42.0, -26.0),
	Vector2(48.0, -18.0),
	Vector2(48.0, -6.0),
	Vector2(40.0, 0.0),
	Vector2(-40.0, 0.0),
	Vector2(-48.0, -6.0),
	Vector2(-48.0, -18.0),
])

static var _poly_shipwreck_rubble: PackedVector2Array = PackedVector2Array([
	Vector2(34.0, -2.0),
	Vector2(26.0, 5.0),
	Vector2(0.0, 8.0),
	Vector2(-26.0, 5.0),
	Vector2(-34.0, -2.0),
	Vector2(-26.0, -9.0),
	Vector2(0.0, -11.0),
	Vector2(26.0, -9.0),
])

static var _poly_reef_low: PackedVector2Array = PackedVector2Array([
	Vector2(22.0, -2.0),
	Vector2(16.0, 6.0),
	Vector2(0.0, 8.0),
	Vector2(-16.0, 6.0),
	Vector2(-22.0, -2.0),
	Vector2(-16.0, -10.0),
	Vector2(0.0, -12.0),
	Vector2(16.0, -10.0),
])

var _edge_cache_cols: int = 0
var _edge_cache_rows: int = 0
var _north_edge_by_col: PackedInt32Array = PackedInt32Array()
var _south_edge_by_col: PackedInt32Array = PackedInt32Array()


func _ensure_contour_edge_cache() -> void:
	if _edge_cache_cols == grid_cols and _edge_cache_rows == grid_rows:
		return
	_edge_cache_cols = grid_cols
	_edge_cache_rows = grid_rows
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	_north_edge_by_col.resize(grid_cols)
	_south_edge_by_col.resize(grid_cols)
	for col: int in range(grid_cols):
		_north_edge_by_col[col] = b_pad + 2 + int(
			round(2.1 * sin(float(col) * 0.14 + 0.8) + 1.0 * cos(float(col) * 0.28))
		)
		_south_edge_by_col[col] = (
			grid_rows - b_pad - 2
			- maxi(0, int(round(1.8 * cos(float(col) * 0.13) + 0.9 * sin(float(col) * 0.25))))
		)


func _is_cell_inside_organic_contour(col: int, row: int) -> bool:
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	if col < b_pad or col >= grid_cols - b_pad or row < b_pad or row >= grid_rows - b_pad:
		return false
	_ensure_contour_edge_cache()
	if row < _north_edge_by_col[col] or row >= _south_edge_by_col[col]:
		return false
	return true


func _is_point_in_protected_corridor(world_pos: Vector2) -> bool:
	if super._is_point_in_protected_corridor(world_pos):
		return true
	var central_shoal := Vector2(1600.0, 1088.0)
	if world_pos.distance_to(central_shoal) < 224.0:
		return true
	# Protect east-west boardwalk causeway across the foggy reef bay
	if absf(world_pos.y - 1088.0) < StageBalance.MAIN_ROAD_SAFE_HALF_WIDTH_PX:
		return true
	return false


func _get_seeded_obstacle_archetypes() -> Array[Dictionary]:
	return [
		{
			"id": &"shipwreck_rib_destructible",
			"kind": ArenaObstacle.Kind.HIGH_DESTRUCTIBLE,
			"footprint_radius": 44.0,
			"intact_tex": TEX_SHIPWRECK_RIB,
			"cracked_tex": TEX_BROKEN_PIER,
			"rubble_tex": TEX_WRECK_CRATE,
			"sprite_offset": Vector2(0.0, -44.0),
			"rubble_sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": true,
			"canopy_size": Vector2(96.0, 64.0),
			"canopy_offset": Vector2(0.0, -52.0),
			"footprint_polygons": [_poly_shipwreck_high],
			"rubble_polygons": [_poly_shipwreck_rubble],
			"sector_weights": {
				&"southwest_ruins": 2.2,
				&"southeast_slope": 1.8,
				&"east_wisteria_woods": 2.0,
				&"west_shallows": 1.4,
				&"central_plaza": 0.4,
			},
		},
		{
			"id": &"barnacle_reef_low",
			"kind": ArenaObstacle.Kind.LOW_COVER,
			"footprint_radius": 24.0,
			"intact_tex": TEX_BARNACLE_REEF,
			"sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": false,
			"footprint_polygons": [_poly_reef_low],
			"sector_weights": {
				&"west_shallows": 2.4,
				&"central_plaza": 1.5,
				&"southwest_ruins": 1.6,
				&"southeast_slope": 2.0,
				&"east_wisteria_woods": 1.8,
			},
		},
		{
			"id": &"sunken_anchor_low",
			"kind": ArenaObstacle.Kind.LOW_COVER,
			"footprint_radius": 22.0,
			"intact_tex": TEX_SUNKEN_ANCHOR,
			"sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": false,
			"footprint_polygons": [_poly_reef_low],
			"sector_weights": {
				&"west_shallows": 1.6,
				&"central_plaza": 1.4,
				&"southwest_ruins": 1.8,
				&"southeast_slope": 1.8,
				&"east_wisteria_woods": 1.6,
			},
		},
	]
