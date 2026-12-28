extends StageFieldBase
## Region 3 · Sol Crater (星核坠坑) functional combat arena controller.
## Circular obsidian impact basin & broken seal-chain ring leading to the Abyss Altar
## using bespoke Sol Crater props (giant seal chains, obsidian spires, crater shards).

const TEX_GIANT_CHAIN: Texture2D = preload(
	"res://stages/sol_crater/assets/prop_giant_seal_chain_128x128.png"
)
const TEX_OBSIDIAN_SPIRE: Texture2D = preload(
	"res://stages/sol_crater/assets/prop_obsidian_spire_64x96.png"
)
const TEX_CRATER_SHARD: Texture2D = preload(
	"res://stages/sol_crater/assets/prop_crater_shard_64x64.png"
)
const TEX_GUARD_CAIRN: Texture2D = preload(
	"res://stages/sol_crater/assets/prop_guard_weapon_cairn_64x64.png"
)

static var _poly_spire_high: PackedVector2Array = PackedVector2Array([
	Vector2(-28.0, -24.0),
	Vector2(28.0, -24.0),
	Vector2(34.0, -16.0),
	Vector2(34.0, -4.0),
	Vector2(26.0, 0.0),
	Vector2(-26.0, 0.0),
	Vector2(-34.0, -4.0),
	Vector2(-34.0, -16.0),
])

static var _poly_shard_low: PackedVector2Array = PackedVector2Array([
	Vector2(22.0, -2.0),
	Vector2(16.0, 6.0),
	Vector2(0.0, 8.0),
	Vector2(-16.0, 6.0),
	Vector2(-22.0, -2.0),
	Vector2(-16.0, -10.0),
	Vector2(0.0, -12.0),
	Vector2(16.0, -10.0),
])


func _is_cell_inside_organic_contour(col: int, row: int) -> bool:
	var b_pad: int = StageBalance.BORDER_DEPTH_TILES
	if col < b_pad or col >= grid_cols - b_pad or row < b_pad or row >= grid_rows - b_pad:
		return false
	# Elliptical obsidian impact crater contour
	var cx: float = float(grid_cols) * 0.5
	var cy: float = float(grid_rows) * 0.5
	var rx: float = float(grid_cols) * 0.5 - float(b_pad) - 1.0
	var ry: float = float(grid_rows) * 0.5 - float(b_pad) - 1.0
	var nx: float = (float(col) - cx) / maxf(rx, 1.0)
	var ny: float = (float(row) - cy) / maxf(ry, 1.0)
	var angle: float = atan2(ny, nx)
	var wobble: float = 0.06 * sin(angle * 5.0) + 0.04 * cos(angle * 3.0)
	return (nx * nx + ny * ny) <= (1.02 + wobble)


func _is_point_in_protected_corridor(world_pos: Vector2) -> bool:
	if super._is_point_in_protected_corridor(world_pos):
		return true
	# Protect central Abyss Rim Sanctuary for Dying Sun Jailer & Leviathan finale
	var rim_center := Vector2(1600.0, 1088.0)
	if world_pos.distance_to(rim_center) < 256.0:
		return true
	if absf(world_pos.x - 1600.0) < StageBalance.MAIN_ROAD_SAFE_HALF_WIDTH_PX:
		return true
	return false


func _get_seeded_obstacle_archetypes() -> Array[Dictionary]:
	return [
		{
			"id": &"obsidian_spire_destructible",
			"kind": ArenaObstacle.Kind.HIGH_DESTRUCTIBLE,
			"footprint_radius": 34.0,
			"intact_tex": TEX_OBSIDIAN_SPIRE,
			"cracked_tex": TEX_GIANT_CHAIN,
			"rubble_tex": TEX_CRATER_SHARD,
			"sprite_offset": Vector2(0.0, -44.0),
			"rubble_sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": true,
			"canopy_size": Vector2(72.0, 64.0),
			"canopy_offset": Vector2(0.0, -52.0),
			"footprint_polygons": [_poly_spire_high],
			"rubble_polygons": [_poly_shard_low],
			"sector_weights": {
				&"southwest_ruins": 2.0,
				&"southeast_slope": 2.0,
				&"east_wisteria_woods": 2.0,
				&"west_shallows": 1.8,
				&"central_plaza": 0.0,
			},
		},
		{
			"id": &"crater_shard_low",
			"kind": ArenaObstacle.Kind.LOW_COVER,
			"footprint_radius": 22.0,
			"intact_tex": TEX_CRATER_SHARD,
			"sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": false,
			"footprint_polygons": [_poly_shard_low],
			"sector_weights": {
				&"west_shallows": 2.0,
				&"central_plaza": 1.6,
				&"southwest_ruins": 1.8,
				&"southeast_slope": 1.8,
				&"east_wisteria_woods": 2.0,
			},
		},
		{
			"id": &"guard_cairn_low",
			"kind": ArenaObstacle.Kind.LOW_COVER,
			"footprint_radius": 22.0,
			"intact_tex": TEX_GUARD_CAIRN,
			"sprite_offset": Vector2(0.0, -18.0),
			"blocks_canopy": false,
			"footprint_polygons": [_poly_shard_low],
			"sector_weights": {
				&"west_shallows": 1.4,
				&"central_plaza": 1.2,
				&"southwest_ruins": 1.8,
				&"southeast_slope": 1.8,
				&"east_wisteria_woods": 1.6,
			},
		},
	]
