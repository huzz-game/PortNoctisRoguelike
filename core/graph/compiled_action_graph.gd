class_name CompiledActionGraph
extends RefCounted
## Flat, static-typed precompiled integer instruction table for Event-Action Graphs.
## Compiled once at load time (`BalanceSync` / `ModLoader`) — zero runtime JSON/String parsing,
## zero `GDScript.new()` dynamic compilation (100% iOS App Store 2.5.2 compliant).

enum EventType {
	ON_ACQUIRE = 0,
	ON_FIRE = 1,
	ON_HIT = 2,
	ON_HIT_BLOCKED = 3,
	ON_DOT_TICK = 4,
	ON_CRIT = 5,
	ON_KILL = 6,
	ON_ELITE_KILL = 7,
	ON_ORB_CUT = 8,
	ON_EXPIRE = 9,
	ON_DASH = 10,
	ON_OVERLOAD_START = 11,
	ON_OVERLOAD_END = 12,
	ON_SHIELD_BREAK = 13,
	ON_LEVEL_UP = 14,
	ON_STATUS_APPLIED = 15,
	ON_BOSS_PHASE = 16,
	ON_TIMER = 17,
	ON_MIDNIGHT = 18,
	ON_COUNTER_SYNC = 19,
	COUNT = 20,
}

enum OpCode {
	NOP = 0,
	SPAWN_SPLIT_PROJECTILES = 1,
	GRANT_SHIELD = 2,
	SPAWN_COUNTER_PROJECTILE = 3,
	APPLY_STATUS = 4,
	DEAL_AREA_DAMAGE = 5,
	STACK_ON_COUNTER = 6,
	REDUCE_WEAPON_COOLDOWNS = 7,
	REFUND_ENERGY = 8,
	GRANT_REROLLS = 9,
	HEAL_PLAYER = 10,
	PLAY_VFX = 11,
	PLAY_SFX = 12,
	SCREEN_SHAKE = 13,
}

var owner_id: StringName = &""
var node_count: int = 0

# Parallel flat arrays indexed by `node_idx` in `[0, node_count)`
var node_event: PackedInt32Array = PackedInt32Array()
var node_op: PackedInt32Array = PackedInt32Array()
var node_icd_sec: PackedFloat32Array = PackedFloat32Array()
var node_flags: PackedInt32Array = PackedInt32Array()
var node_f0: PackedFloat32Array = PackedFloat32Array()
var node_f1: PackedFloat32Array = PackedFloat32Array()
var node_f2: PackedFloat32Array = PackedFloat32Array()
var node_f3: PackedFloat32Array = PackedFloat32Array()
var node_i0: PackedInt32Array = PackedInt32Array()
var node_i1: PackedInt32Array = PackedInt32Array()
var node_s0: Array[StringName] = []
var node_s1: Array[StringName] = []
var node_text: PackedStringArray = PackedStringArray()
var node_tint: PackedColorArray = PackedColorArray()
var node_grants_normal: Array = []
var node_grants_midnight: Array = []

const FLAG_REQUIRE_SPLIT_ELIGIBLE: int = 1 << 0
const FLAG_EXCLUDE_SELF_OWNER: int = 1 << 1
const FLAG_SCALE_MIDNIGHT_SUSTAIN: int = 1 << 2
const FLAG_HOMING_MOTION: int = 1 << 3
const FLAG_ALLOW_OVERSHIELD: int = 1 << 4


func has_event_handlers(event_type: int) -> bool:
	for i: int in range(node_count):
		if node_event[i] == event_type:
			return true
	return false
