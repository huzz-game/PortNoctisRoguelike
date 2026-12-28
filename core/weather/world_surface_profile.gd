class_name WorldSurfaceProfile
extends Resource
## Object-Oriented Surface Receiver Profile ("可被挂 / 表面物理分类").
## Declares how a world surface class responds to any WeatherDepositProfile (Snow, Sand, Ash...)
## as well as Rain pooling, footsteps, and wind — eliminating ad-hoc RGB heuristics!

enum SurfaceClass {
	GROUND_STONE = 1,
	GROUND_GRASS = 2,
	GROUND_WOOD = 3,
	STAIR = 4,
	CLIFF_ROCK = 5,
	BRICK_WALL = 6,
	BUILDING_ROOF = 7,
	BUILDING_WALL = 8,
	FOLIAGE = 9,
	WATER_BODY = 10,
}

@export var surface_class: SurfaceClass = SurfaceClass.GROUND_STONE
@export_range(0.0, 1.5, 0.01) var top_deposit_affinity: float = 0.62
@export_range(0.0, 1.5, 0.01) var vertical_hang_affinity: float = 0.0
@export_range(0.0, 1.0, 0.01) var puddle_capacity: float = 1.0
@export_range(0.0, 1.0, 0.01) var footprint_receptivity: float = 1.0
@export_range(0.0, 1.0, 0.01) var wind_response: float = 0.0
## Base acoustic material ID resolved when dry & bare (e.g., &"stone", &"grass", &"wood").
## Stairs intentionally share their geological family (&"stone") rather than playing a special stair gimmick.
@export var acoustic_material: StringName = &"stone"
@export var footstep_volume_db: float = -10.5
@export var footstep_pitch_base: float = 1.0
@export var puddle_audio_eligible: bool = false


static func decode_attr_red(r_norm: float) -> SurfaceClass:
	## Decode quantized R-channel bands:
	## Stone=26(0.10), Grass=51(0.20), Wood=77(0.30), Stair=102(0.40), Cliff=128(0.50),
	## BrickWall=153(0.60), Roof=179(0.70), BldgWall=204(0.80), Foliage=230(0.90).
	if r_norm < 0.05:
		return SurfaceClass.GROUND_STONE
	if r_norm < 0.15:
		return SurfaceClass.GROUND_STONE
	if r_norm < 0.25:
		return SurfaceClass.GROUND_GRASS
	if r_norm < 0.35:
		return SurfaceClass.GROUND_WOOD
	if r_norm < 0.45:
		return SurfaceClass.STAIR
	if r_norm < 0.55:
		return SurfaceClass.CLIFF_ROCK
	if r_norm < 0.65:
		return SurfaceClass.BRICK_WALL
	if r_norm < 0.75:
		return SurfaceClass.BUILDING_ROOF
	if r_norm < 0.85:
		return SurfaceClass.BUILDING_WALL
	if r_norm < 0.95:
		return SurfaceClass.FOLIAGE
	return SurfaceClass.WATER_BODY


static func create_for_class(cls: SurfaceClass) -> WorldSurfaceProfile:
	var p := WorldSurfaceProfile.new()
	p.surface_class = cls
	match cls:
		SurfaceClass.GROUND_STONE:
			p.top_deposit_affinity = 0.60
			p.vertical_hang_affinity = 0.0
			p.puddle_capacity = 1.0
			p.footprint_receptivity = 1.0
			p.wind_response = 0.0
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -14.0
			p.footstep_pitch_base = 1.0
			p.puddle_audio_eligible = true
		SurfaceClass.GROUND_GRASS:
			p.top_deposit_affinity = 0.76
			p.vertical_hang_affinity = 0.0
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 1.0
			p.wind_response = 0.65
			p.acoustic_material = &"grass"
			p.footstep_volume_db = -18.5
			p.footstep_pitch_base = 1.0
			p.puddle_audio_eligible = false
		SurfaceClass.GROUND_WOOD:
			p.top_deposit_affinity = 0.34
			p.vertical_hang_affinity = 0.0
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.45
			p.wind_response = 0.0
			p.acoustic_material = &"wood"
			p.footstep_volume_db = -15.5
			p.footstep_pitch_base = 1.0
			p.puddle_audio_eligible = false
		SurfaceClass.STAIR:
			p.top_deposit_affinity = 0.44
			p.vertical_hang_affinity = 0.18
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.85
			p.wind_response = 0.0
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -14.0
			p.footstep_pitch_base = 1.0
			p.puddle_audio_eligible = false
		SurfaceClass.CLIFF_ROCK:
			p.top_deposit_affinity = 0.0
			p.vertical_hang_affinity = 1.0
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 0.0
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -10.5
		SurfaceClass.BRICK_WALL:
			p.top_deposit_affinity = 0.0
			p.vertical_hang_affinity = 0.85
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 0.0
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -10.5
		SurfaceClass.BUILDING_ROOF:
			p.top_deposit_affinity = 0.84
			p.vertical_hang_affinity = 0.75
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 0.05
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -10.5
		SurfaceClass.BUILDING_WALL:
			p.top_deposit_affinity = 0.0
			p.vertical_hang_affinity = 0.72
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 0.0
			p.acoustic_material = &"stone"
			p.footstep_volume_db = -10.5
		SurfaceClass.FOLIAGE:
			p.top_deposit_affinity = 0.64
			p.vertical_hang_affinity = 0.25
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 1.0
			p.acoustic_material = &"grass"
			p.footstep_volume_db = -17.2
		SurfaceClass.WATER_BODY:
			p.top_deposit_affinity = 0.0
			p.vertical_hang_affinity = 0.0
			p.puddle_capacity = 0.0
			p.footprint_receptivity = 0.0
			p.wind_response = 0.85
			p.acoustic_material = &"puddle"
			p.footstep_volume_db = -13.0
	return p
