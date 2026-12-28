class_name StatusTable
extends RefCounted
## Zero-allocation fixed 4-slot ring-buffer status table per EnemyBase (`MAX_SOURCES_PER_CHANNEL =
## 4`).
## Eliminates the single-slot `Sticky-Max` bug (short strong slow extended by long weak slow):
## each source slot counts down independently, evicting the lowest `(value * remaining_sec)` slot
## only when all 4 slots of a channel are simultaneously occupied by distinct sources.

const MAX_CHANNELS: int = 32
const MAX_SOURCES_PER_CHANNEL: int = 4
const TOTAL_SLOTS: int = MAX_CHANNELS * MAX_SOURCES_PER_CHANNEL
const MIN_DOT_TICK_SEC: float = 0.10
const MAX_DOT_TICKS_PER_FRAME: int = 8

var _slot_source_hash: PackedInt64Array = PackedInt64Array()
var _slot_status_id: Array[StringName] = []
var _slot_weapon_id: Array[StringName] = []
var _slot_value: PackedFloat32Array = PackedFloat32Array()
var _slot_remaining: PackedFloat32Array = PackedFloat32Array()
var _slot_tick_accum: PackedFloat32Array = PackedFloat32Array()
var _slot_tick_sec: PackedFloat32Array = PackedFloat32Array()
var _slot_stacks: PackedInt32Array = PackedInt32Array()
var _slot_flags: PackedInt32Array = PackedInt32Array()
var _active_slot_count: int = 0
var _reapply_icds: Dictionary = {}


func _init() -> void:
	StatusRegistry.ensure_initialized()
	_slot_source_hash.resize(TOTAL_SLOTS)
	_slot_value.resize(TOTAL_SLOTS)
	_slot_remaining.resize(TOTAL_SLOTS)
	_slot_tick_accum.resize(TOTAL_SLOTS)
	_slot_tick_sec.resize(TOTAL_SLOTS)
	_slot_stacks.resize(TOTAL_SLOTS)
	_slot_flags.resize(TOTAL_SLOTS)
	_slot_status_id.resize(TOTAL_SLOTS)
	_slot_weapon_id.resize(TOTAL_SLOTS)
	reset()


func reset() -> void:
	_slot_source_hash.fill(0)
	_slot_value.fill(0.0)
	_slot_remaining.fill(0.0)
	_slot_tick_accum.fill(0.0)
	_slot_tick_sec.fill(0.0)
	_slot_stacks.fill(0)
	_slot_flags.fill(0)
	for i: int in range(TOTAL_SLOTS):
		_slot_status_id[i] = &""
		_slot_weapon_id[i] = &""
	_active_slot_count = 0
	_reapply_icds.clear()


func is_empty() -> bool:
	return _active_slot_count <= 0 and _reapply_icds.is_empty()


func get_reapply_icd(requested_status_id: StringName) -> float:
	return float(_reapply_icds.get(requested_status_id, 0.0))


func set_reapply_icd(requested_status_id: StringName, seconds: float) -> void:
	if seconds > 0.0:
		_reapply_icds[requested_status_id] = maxf(get_reapply_icd(requested_status_id), seconds)


func _channel_base_offset(channel_id: StringName) -> int:
	var ch_idx: int = StatusRegistry.get_channel_index(channel_id)
	if ch_idx < 0 or ch_idx >= MAX_CHANNELS:
		return -1
	return ch_idx * MAX_SOURCES_PER_CHANNEL


func has_active_channel(channel_id: StringName) -> bool:
	var base: int = _channel_base_offset(channel_id)
	if base < 0:
		return false
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		if _slot_remaining[base + s] > 0.0:
			return true
	return false


func has_active_status(status_id: StringName) -> bool:
	var def: Dictionary = StatusRegistry.get_status_def(status_id)
	if def.is_empty():
		return false
	var base: int = int(def["channel_idx"]) * MAX_SOURCES_PER_CHANNEL
	if base < 0 or base >= TOTAL_SLOTS:
		return false
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0 and _slot_status_id[idx] == status_id:
			return true
	return false


func get_status_stacks(status_id: StringName) -> int:
	var def: Dictionary = StatusRegistry.get_status_def(status_id)
	if def.is_empty():
		return 0
	var base: int = int(def["channel_idx"]) * MAX_SOURCES_PER_CHANNEL
	if base < 0 or base >= TOTAL_SLOTS:
		return 0
	var total: int = 0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0 and _slot_status_id[idx] == status_id:
			total += _slot_stacks[idx]
	return total


func get_channel_max(channel_id: StringName, cap: float = 1.0) -> float:
	var base: int = _channel_base_offset(channel_id)
	if base < 0:
		return 0.0
	var best: float = 0.0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0 and _slot_value[idx] > best:
			best = _slot_value[idx]
	return minf(best, cap)


func get_channel_sum(channel_id: StringName, cap: float = 1.0) -> float:
	var base: int = _channel_base_offset(channel_id)
	if base < 0:
		return 0.0
	var acc: float = 0.0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0:
			acc += _slot_value[idx]
	return minf(acc, cap)


func get_channel_max_remaining(channel_id: StringName) -> float:
	var base: int = _channel_base_offset(channel_id)
	if base < 0:
		return 0.0
	var best: float = 0.0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > best:
			best = _slot_remaining[idx]
	return best


func get_status_max_remaining(status_id: StringName) -> float:
	var def: Dictionary = StatusRegistry.get_status_def(status_id)
	if def.is_empty():
		return 0.0
	var base: int = int(def["channel_idx"]) * MAX_SOURCES_PER_CHANNEL
	if base < 0 or base >= TOTAL_SLOTS:
		return 0.0
	var best: float = 0.0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_status_id[idx] == status_id and _slot_remaining[idx] > best:
			best = _slot_remaining[idx]
	return best


func get_status_max_value(status_id: StringName) -> float:
	var def: Dictionary = StatusRegistry.get_status_def(status_id)
	if def.is_empty():
		return 0.0
	var base: int = int(def["channel_idx"]) * MAX_SOURCES_PER_CHANNEL
	if base < 0 or base >= TOTAL_SLOTS:
		return 0.0
	var best: float = 0.0
	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0 and _slot_status_id[idx] == status_id and _slot_value[idx] > best:
			best = _slot_value[idx]
	return best


func has_any_flag(flag_mask: int) -> bool:
	if _active_slot_count <= 0:
		return false
	for i: int in range(TOTAL_SLOTS):
		if _slot_remaining[i] > 0.0 and (_slot_flags[i] & flag_mask) != 0:
			return true
	return false


func put_slot(
	channel_id: StringName,
	status_id: StringName,
	source_key: StringName,
	value: float,
	duration_sec: float,
	weapon_id: StringName = &"",
	max_stacks: int = 1,
	stack2_override_total: float = -1.0,
	tick_sec: float = 0.0,
	flags: int = 0
) -> Dictionary:
	if duration_sec <= 0.0:
		return {"applied": false, "newly_applied": false, "stacks": 0}
	var base: int = _channel_base_offset(channel_id)
	if base < 0:
		return {"applied": false, "newly_applied": false, "stacks": 0}
	var src_hash: int = (String(status_id) + "::" + String(source_key)).hash()
	if src_hash == 0:
		src_hash = 1

	var target_idx: int = -1
	var free_idx: int = -1
	var weakest_idx: int = base
	var weakest_score: float = INF

	for s: int in range(MAX_SOURCES_PER_CHANNEL):
		var idx: int = base + s
		if _slot_remaining[idx] > 0.0:
			if _slot_source_hash[idx] == src_hash:
				target_idx = idx
				break
			var score: float = maxf(0.01, _slot_value[idx]) * _slot_remaining[idx]
			if score < weakest_score:
				weakest_score = score
				weakest_idx = idx
		elif free_idx < 0:
			free_idx = idx

	var was_active: bool = target_idx >= 0
	var prev_stacks: int = _slot_stacks[target_idx] if was_active else 0
	if target_idx < 0:
		if free_idx >= 0:
			target_idx = free_idx
			_active_slot_count += 1
		else:
			target_idx = weakest_idx

	var next_stacks: int = mini(maxi(1, max_stacks), prev_stacks + 1)
	var stored_val: float = value
	if max_stacks > 1 and tick_sec <= 0.0:
		if next_stacks >= 2 and stack2_override_total > 0.0:
			stored_val = stack2_override_total
		else:
			stored_val = value * float(next_stacks)

	_slot_source_hash[target_idx] = src_hash
	_slot_status_id[target_idx] = status_id
	_slot_weapon_id[target_idx] = weapon_id
	_slot_value[target_idx] = stored_val
	_slot_remaining[target_idx] = maxf(
		_slot_remaining[target_idx] if was_active else 0.0, duration_sec
	)
	if not was_active:
		_slot_tick_accum[target_idx] = 0.0
	_slot_tick_sec[target_idx] = tick_sec
	_slot_stacks[target_idx] = next_stacks
	_slot_flags[target_idx] = flags

	return {
		"applied": true,
		"newly_applied": (not was_active) or (next_stacks > prev_stacks),
		"stacks": next_stacks,
	}


func apply_registered_status(
	requested_status_id: StringName,
	enemy_tier: int,
	is_unstoppable: bool,
	source_key: StringName,
	attacker_atk: float = 0.0,
	weapon_id: StringName = &"",
	override_duration: float = -1.0,
	override_magnitude: float = -1.0
) -> Dictionary:
	var def: Dictionary = StatusRegistry.get_status_def(requested_status_id)
	if def.is_empty():
		return {"applied": false, "requested_status_id": requested_status_id, "effective_status_id": &""}

	# Check immunity tags (`unstoppable`, `freeze`, `stun`, etc.)
	var immune_list: Array = def.get("immune_if", []) as Array
	for imm_raw: Variant in immune_list:
		var imm: StringName = StringName(str(imm_raw))
		if imm == &"unstoppable" and is_unstoppable:
			return {"applied": false, "requested_status_id": requested_status_id, "effective_status_id": &""}
		if has_active_channel(imm):
			return {"applied": false, "requested_status_id": requested_status_id, "effective_status_id": &""}

	# Reapply ICD is strictly tracked on requested_status_id (even if tier_override redirects!)
	if get_reapply_icd(requested_status_id) > 0.0:
		return {"applied": false, "requested_status_id": requested_status_id, "effective_status_id": &""}

	var effective_id: StringName = requested_status_id
	if enemy_tier == EnemyData.Tier.BOSS and def.has("boss_override_status"):
		effective_id = def["boss_override_status"] as StringName
	elif enemy_tier == EnemyData.Tier.MINI_BOSS and def.has("miniboss_override_status"):
		effective_id = def["miniboss_override_status"] as StringName

	var eff_def: Dictionary = StatusRegistry.get_status_def(effective_id)
	if eff_def.is_empty():
		return {"applied": false, "requested_status_id": requested_status_id, "effective_status_id": &""}

	# Prevent double-applying non-stacking hard CC while already active
	var flags: int = int(eff_def.get("flags", 0))
	if (flags & StatusRegistry.FLAG_IMMOBILIZE) != 0 and has_active_status(effective_id):
		return {
			"applied": false, "requested_status_id": requested_status_id, "effective_status_id": effective_id
		}

	var dur: float = override_duration if override_duration > 0.0 else float(
		eff_def.get("default_duration", 1.0)
	)
	if (
		enemy_tier == EnemyData.Tier.BOSS
		or enemy_tier == EnemyData.Tier.MINI_BOSS
	) and eff_def.has("boss_duration"):
		var b_dur: float = float(eff_def["boss_duration"])
		dur = minf(dur, b_dur) if override_duration > 0.0 else b_dur
	elif enemy_tier == EnemyData.Tier.ELITE and eff_def.has("elite_duration"):
		var e_dur: float = float(eff_def["elite_duration"])
		dur = minf(dur, e_dur) if override_duration > 0.0 else e_dur

	var mag: float = override_magnitude if override_magnitude >= 0.0 else float(
		eff_def.get("default_magnitude", 0.0)
	)
	if (
		enemy_tier == EnemyData.Tier.BOSS
		or enemy_tier == EnemyData.Tier.MINI_BOSS
	) and eff_def.has("boss_magnitude"):
		mag = float(eff_def["boss_magnitude"])
	elif enemy_tier == EnemyData.Tier.ELITE and eff_def.has("elite_magnitude"):
		mag = float(eff_def["elite_magnitude"])

	var stack_mode: int = int(eff_def.get("stack_mode", StatusRegistry.StackMode.MAX))
	var tick_sec: float = float(eff_def.get("tick_sec", 0.0))
	var slot_val: float = mag
	if stack_mode == StatusRegistry.StackMode.INDEPENDENT_DOT:
		if bool(eff_def.get("is_per_tick_flat", false)):
			slot_val = maxf(1.0, attacker_atk * mag)
		else:
			var min_dps: float = float(eff_def.get("min_dps_per_stack", 1.0))
			slot_val = maxf(min_dps, attacker_atk * mag) * maxf(tick_sec, 0.1)

	var icd_sec: float = float(def.get("reapply_icd", 0.0))
	if (
		enemy_tier == EnemyData.Tier.BOSS
		or enemy_tier == EnemyData.Tier.MINI_BOSS
	) and def.has("boss_reapply_icd"):
		icd_sec = float(def["boss_reapply_icd"])
	elif enemy_tier == EnemyData.Tier.ELITE and def.has("elite_reapply_icd"):
		icd_sec = float(def["elite_reapply_icd"])
	if icd_sec > 0.0:
		var include_dur: bool = (flags & StatusRegistry.FLAG_IMMOBILIZE) != 0
		set_reapply_icd(requested_status_id, (dur if include_dur else 0.0) + icd_sec)

	var put_res: Dictionary = put_slot(
		eff_def["channel"] as StringName,
		effective_id,
		source_key,
		slot_val,
		dur,
		weapon_id,
		int(eff_def.get("max_stacks", 1)),
		float(eff_def.get("stack2_override_total", -1.0)),
		tick_sec,
		flags
	)
	put_res["requested_status_id"] = requested_status_id
	put_res["effective_status_id"] = effective_id
	put_res["label"] = str(eff_def.get("label", ""))
	put_res["duration"] = dur
	return put_res


func tick(delta: float, out_dot_events: Array[Dictionary]) -> bool:
	out_dot_events.clear()
	if is_empty():
		return false

	if not _reapply_icds.is_empty():
		var expired_keys: Array[StringName] = []
		for k: Variant in _reapply_icds.keys():
			var sn: StringName = k as StringName
			var rem_icd: float = float(_reapply_icds[sn]) - delta
			if rem_icd <= 0.0:
				expired_keys.append(sn)
			else:
				_reapply_icds[sn] = rem_icd
		for sn: StringName in expired_keys:
			_reapply_icds.erase(sn)

	if _active_slot_count <= 0:
		return false

	var pause_dot: bool = has_any_flag(StatusRegistry.FLAG_PAUSE_DOT)
	var any_expired: bool = false

	for i: int in range(TOTAL_SLOTS):
		var rem: float = _slot_remaining[i]
		if rem <= 0.0:
			continue
		rem -= delta
		if _slot_tick_sec[i] > 0.0 and not pause_dot:
			var t_acc: float = _slot_tick_accum[i] + delta
			var t_iv: float = maxf(MIN_DOT_TICK_SEC, _slot_tick_sec[i])
			var ticks_this_frame: int = 0
			while t_acc >= t_iv and ticks_this_frame < MAX_DOT_TICKS_PER_FRAME:
				t_acc -= t_iv
				ticks_this_frame += 1
				out_dot_events.append({
					"status_id": _slot_status_id[i],
					"weapon_id": _slot_weapon_id[i],
					"raw_tick_damage": _slot_value[i] * float(maxi(1, _slot_stacks[i])),
				})
			_slot_tick_accum[i] = fmod(t_acc, t_iv) if ticks_this_frame >= MAX_DOT_TICKS_PER_FRAME else t_acc
		if rem <= 0.0:
			_slot_remaining[i] = 0.0
			_slot_value[i] = 0.0
			_slot_stacks[i] = 0
			_slot_flags[i] = 0
			_slot_tick_accum[i] = 0.0
			_slot_source_hash[i] = 0
			_slot_status_id[i] = &""
			_slot_weapon_id[i] = &""
			_active_slot_count = maxi(0, _active_slot_count - 1)
			any_expired = true
		else:
			_slot_remaining[i] = rem

	return any_expired


static func try_apply_named_status(
	enemy: EnemyBase,
	status_id: StringName,
	duration_sec: float = -1.0,
	magnitude: float = -1.0,
	weapon_id: StringName = &"",
	attacker_atk: float = 18.0
) -> bool:
	if enemy == null or not is_instance_valid(enemy) or status_id == &"":
		return false
	var tier: int = enemy.enemy_data.tier if enemy.enemy_data != null else EnemyData.Tier.NORMAL
	var res: Dictionary = enemy.status_table.apply_registered_status(
		status_id,
		tier,
		enemy.is_behavior_unstoppable(),
		weapon_id if weapon_id != &"" else status_id,
		attacker_atk,
		weapon_id,
		duration_sec,
		magnitude
	)
	return bool(res.get("applied", false))
