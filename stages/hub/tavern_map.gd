class_name TavernMap
extends Node2D
## Modular TileMapLayer-backed Starfall Tavern shell (1600x720 1x native expandable hall).
## Open left/right wings (no side walls), continuous doorless south front trim,
## and modular North Wall supporting arbitrary doorway cutouts and wall fixtures.

@export var world_width_px: int = 1600
@export var world_height_px: int = 720


func get_world_bounds() -> Rect2i:
	return Rect2i(0, 0, world_width_px, world_height_px)
