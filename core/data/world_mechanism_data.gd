class_name WorldMechanismData
extends Resource
## Pure-data contract for cross-run dynamic world mechanisms
## (LOCKED -> OPEN -> RESEALED / CORRUPTED -> PURIFIED).

const STATE_LOCKED: StringName = &"locked"
const STATE_OPEN: StringName = &"open"
const STATE_RESEALED: StringName = &"resealed"
const STATE_CORRUPTED: StringName = &"corrupted"
const STATE_PURIFIED: StringName = &"purified"

@export var mechanism_id: StringName = &""
@export var display_name: String = ""
@export var region_id: StringName = &"wisteria_shallows"
@export var map_grid_pos: Vector2 = Vector2(0.5, 0.5)
@export var initial_state: StringName = STATE_LOCKED
@export var reseal_trigger_flag: StringName = &""
@export var corrupt_trigger_flag: StringName = &""
@export var required_item_ids: Array[StringName] = []
@export var on_open_unlocks: Array[StringName] = []
@export var on_purify_unlocks: Array[StringName] = []


static func is_valid_state(state_id: StringName) -> bool:
	return state_id in [
		STATE_LOCKED,
		STATE_OPEN,
		STATE_RESEALED,
		STATE_CORRUPTED,
		STATE_PURIFIED,
	]
