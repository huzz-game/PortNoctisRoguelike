class_name RunTelemetry
extends RefCounted
## Debug-only per-run combat & economy telemetry recorder (T-12).
## Strictly isolated from meta_profile.json; writes schema-v1 JSON to user://telemetry/ at run end.

const SCHEMA_VERSION: int = 1
const DEFAULT_TELEMETRY_DIR: String = "user://telemetry"
const ACTIVE_ENEMY_SAMPLE_INTERVAL_SEC: float = 10.0
const LIVE_WINDOW_SEC: float = 10.0
const LIVE_SPARK_INTERVAL_SEC: float = 1.0
const LIVE_SPARK_BARS: int = 16
const LIVE_TTK_WINDOW_COUNT: int = 16
const ONE_SHOT_TTK_THRESHOLD_SEC: float = 0.15

const PACING_PHASES: Array[Dictionary] = [
	{"name": "P1 初潮起势", "t_end": 120.0, "target_ttk": 1.30, "target_power": 1.25},
	{"name": "P2 精英施压", "t_end": 300.0, "target_ttk": 1.00, "target_power": 1.05},
	{"name": "P3 母蛤紧绷", "t_end": 450.0, "target_ttk": 0.85, "target_power": 0.92},
	{"name": "P4 觉醒爆发", "t_end": 660.0, "target_ttk": 0.45, "target_power": 1.45},
	{"name": "P5 终末预热", "t_end": 780.0, "target_ttk": 0.40, "target_power": 1.25},
	{"name": "P6 海市决战", "t_end": 99999.0, "target_ttk": 0.40, "target_power": 1.10},
]

var _started_unix: int = 0
var _difficulty_id: String = "glimmer"
var _region_id: String = "wisteria_shallows"
var _character_id: String = "yao"
var _run_seed: int = 0
var _bounty_rank: int = 10
var _meta_pressure_mult: float = 1.0
var _meta_enchant_levels: Dictionary = {}
var _meta_enchant_spent: Dictionary = {}

var _level_up_timestamps_sec: Array[float] = []
var _minute_buckets: Array[Dictionary] = []
var _elite_spawn_by_id: Dictionary = {}
var _elite_lifetimes: Array[Dictionary] = []
var _reliquary_logs: Array[Dictionary] = []
var _first_awakening_sec: float = -1.0
var _awakening_logs: Array[Dictionary] = []
var _event_index_by_id: Dictionary = {}
var _world_event_logs: Array[Dictionary] = []
var _active_enemy_samples: Array[Dictionary] = []
var _next_sample_sec: float = 0.0

var _live_spawn_times: Array[float] = []
var _live_kill_times: Array[float] = []
var _live_dmg_times: PackedFloat32Array = PackedFloat32Array()
var _live_dmg_amounts: PackedFloat32Array = PackedFloat32Array()
var _spawn_head: int = 0
var _kill_head: int = 0
var _dmg_head: int = 0
var _live_first_hit_by_id: Dictionary = {}
var _live_normal_ttks: Array[float] = []
var _live_spark_history: Array[int] = []
var _next_spark_sec: float = 0.0
var _live_total_kills: int = 0


func start_session(run_state: Dictionary, meta_state: Dictionary) -> void:
	_started_unix = int(Time.get_unix_time_from_system())
	_difficulty_id = str(run_state.get("difficulty_id", "glimmer"))
	_region_id = str(run_state.get("region_id", "wisteria_shallows"))
	_character_id = str(run_state.get("character_id", "yao"))
	_run_seed = int(run_state.get("run_seed", 0))
	_bounty_rank = int(meta_state.get("bounty_rank", 10))
	_meta_pressure_mult = float(run_state.get("meta_pressure_mult", 1.0))
	_meta_enchant_levels = (meta_state.get("enchant_levels", {}) as Dictionary).duplicate(true)
	_meta_enchant_spent = (meta_state.get("enchant_spent", {}) as Dictionary).duplicate(true)

	_level_up_timestamps_sec.clear()
	_minute_buckets.clear()
	_elite_spawn_by_id.clear()
	_elite_lifetimes.clear()
	_reliquary_logs.clear()
	_first_awakening_sec = -1.0
	_awakening_logs.clear()
	_event_index_by_id.clear()
	_world_event_logs.clear()
	_active_enemy_samples.clear()
	_next_sample_sec = 0.0
	_live_spawn_times.clear()
	_live_kill_times.clear()
	_live_dmg_times.clear()
	_live_dmg_amounts.clear()
	_spawn_head = 0
	_kill_head = 0
	_dmg_head = 0
	_live_first_hit_by_id.clear()
	_live_normal_ttks.clear()
	_live_spark_history.clear()
	for _i: int in range(LIVE_SPARK_BARS):
		_live_spark_history.append(-1)
	_next_spark_sec = 0.0
	_live_total_kills = 0
	_ensure_minute_bucket(0)


func record_enemy_spawned(instance_id: int, _tier: int, elapsed_sec: float) -> void:
	var now_t: float = maxf(0.0, elapsed_sec)
	_live_spawn_times.append(now_t)
	_live_first_hit_by_id.erase(instance_id)


func record_enemy_damaged(
	instance_id: int,
	tier: int,
	amount: float,
	elapsed_sec: float
) -> void:
	var now_t: float = maxf(0.0, elapsed_sec)
	if amount > 0.0:
		var last_idx: int = _live_dmg_times.size() - 1
		if (
			last_idx >= _dmg_head
			and now_t >= _live_dmg_times[last_idx]
			and (now_t - _live_dmg_times[last_idx]) < 0.10
		):
			_live_dmg_amounts[last_idx] += amount
		else:
			_live_dmg_times.append(now_t)
			_live_dmg_amounts.append(amount)
	if tier == EnemyData.Tier.NORMAL and not _live_first_hit_by_id.has(instance_id):
		_live_first_hit_by_id[instance_id] = now_t


func record_enemy_died_live(instance_id: int, tier: int, elapsed_sec: float) -> void:
	var now_t: float = maxf(0.0, elapsed_sec)
	_live_kill_times.append(now_t)
	_live_total_kills += 1
	if tier == EnemyData.Tier.NORMAL:
		var first_hit_t: float = float(_live_first_hit_by_id.get(instance_id, now_t))
		var ttk_sec: float = maxf(0.0, now_t - first_hit_t)
		_live_normal_ttks.append(ttk_sec)
		while _live_normal_ttks.size() > LIVE_TTK_WINDOW_COUNT:
			_live_normal_ttks.pop_front()
	_live_first_hit_by_id.erase(instance_id)


func _prune_live_windows(now_t: float, force_compact: bool = false) -> void:
	var cutoff_t: float = now_t - LIVE_WINDOW_SEC
	while _spawn_head < _live_spawn_times.size() and _live_spawn_times[_spawn_head] < cutoff_t:
		_spawn_head += 1
	if (
		_spawn_head > 0
		and (force_compact or (_spawn_head >= 128 and _spawn_head * 2 >= _live_spawn_times.size()))
	):
		_live_spawn_times = _live_spawn_times.slice(_spawn_head)
		_spawn_head = 0

	while _kill_head < _live_kill_times.size() and _live_kill_times[_kill_head] < cutoff_t:
		_kill_head += 1
	if (
		_kill_head > 0
		and (force_compact or (_kill_head >= 128 and _kill_head * 2 >= _live_kill_times.size()))
	):
		_live_kill_times = _live_kill_times.slice(_kill_head)
		_kill_head = 0

	while _dmg_head < _live_dmg_times.size() and _live_dmg_times[_dmg_head] < cutoff_t:
		_dmg_head += 1
	if (
		_dmg_head > 0
		and (force_compact or (_dmg_head >= 256 and _dmg_head * 2 >= _live_dmg_times.size()))
	):
		_live_dmg_times = _live_dmg_times.slice(_dmg_head)
		_live_dmg_amounts = _live_dmg_amounts.slice(_dmg_head)
		_dmg_head = 0


func get_live_snapshot(elapsed_sec: float, active_enemies: int, active_cap: int) -> Dictionary:
	var now_t: float = maxf(0.0, elapsed_sec)
	_prune_live_windows(now_t, false)

	while now_t + 0.0001 >= _next_spark_sec:
		_live_spark_history.append(maxi(0, active_enemies))
		if _live_spark_history.size() > LIVE_SPARK_BARS:
			_live_spark_history.pop_front()
		_next_spark_sec += LIVE_SPARK_INTERVAL_SEC

	var win_denom: float = clampf(now_t, 1.0, LIVE_WINDOW_SEC)
	var spawn_rate: float = float(_live_spawn_times.size() - _spawn_head) / win_denom
	var kill_rate: float = float(_live_kill_times.size() - _kill_head) / win_denom
	var dmg_sum: float = 0.0
	for d_i: int in range(_dmg_head, _live_dmg_amounts.size()):
		dmg_sum += _live_dmg_amounts[d_i]
	var dps_10s: float = dmg_sum / win_denom

	var ttk_avg: float = -1.0
	var one_shot_pct: float = 0.0
	if not _live_normal_ttks.is_empty():
		var ttk_sum: float = 0.0
		var one_shot_cnt: int = 0
		for v: float in _live_normal_ttks:
			ttk_sum += v
			if v <= ONE_SHOT_TTK_THRESHOLD_SEC:
				one_shot_cnt += 1
		ttk_avg = ttk_sum / float(_live_normal_ttks.size())
		one_shot_pct = 100.0 * float(one_shot_cnt) / float(_live_normal_ttks.size())

	var phase: Dictionary = PACING_PHASES[PACING_PHASES.size() - 1]
	for p: Dictionary in PACING_PHASES:
		if now_t < float(p.get("t_end", 99999.0)):
			phase = p
			break
	var target_ttk: float = float(phase.get("target_ttk", 1.0))
	var safe_cap: int = maxi(1, active_cap)

	var status_code: StringName = &"ok"
	var status_text: String = "正常 · 压迫在带"
	if _live_total_kills < 2 or now_t < 2.0:
		status_code = &"warmup"
		status_text = "采样中 · 等待接战"
	elif now_t < 300.0 and (one_shot_pct >= 60.0 or (ttk_avg >= 0.0 and ttk_avg < target_ttk * 0.35)):
		status_code = &"warn_oneshot"
		status_text = "告警 · 过快秒怪!"
	elif kill_rate > spawn_rate * 1.15 and active_enemies <= 4 and now_t >= 4.0:
		status_code = &"warn_empty"
		status_text = "告警 · 刷怪空窗!"
	elif active_enemies >= int(round(float(safe_cap) * 0.88)):
		status_code = &"warn_overwhelm"
		status_text = "高压 · 怪潮积压"

	return {
		"elapsed_sec": now_t,
		"phase_name": str(phase.get("name", "P1 初潮起势")),
		"target_ttk": target_ttk,
		"target_power": float(phase.get("target_power", 1.25)),
		"normal_ttk_avg": ttk_avg,
		"one_shot_pct": one_shot_pct,
		"spawn_rate": spawn_rate,
		"kill_rate": kill_rate,
		"dps_10s": dps_10s,
		"active_enemies": maxi(0, active_enemies),
		"active_cap": safe_cap,
		"total_kills": _live_total_kills,
		"status_code": status_code,
		"status_text": status_text,
		"history_bars": _live_spark_history.duplicate(),
	}


func tick_periodic_sample(elapsed_sec: float, active_enemies: int) -> void:
	var clamped_t: float = maxf(0.0, elapsed_sec)
	var sampled: bool = false
	while clamped_t + 0.0001 >= _next_sample_sec:
		_active_enemy_samples.append({
			"t_sec": _round2(_next_sample_sec),
			"active_enemies": maxi(0, active_enemies),
		})
		_next_sample_sec += ACTIVE_ENEMY_SAMPLE_INTERVAL_SEC
		sampled = true
	if sampled:
		_prune_live_windows(clamped_t, true)


func record_level_up(elapsed_sec: float, _new_level: int) -> void:
	_level_up_timestamps_sec.append(_round2(maxf(0.0, elapsed_sec)))


func record_kill(elapsed_sec: float) -> void:
	var bucket: Dictionary = _get_bucket_for_time(elapsed_sec)
	bucket["kills"] = int(bucket.get("kills", 0)) + 1


func record_player_damaged(
	elapsed_sec: float,
	hp_damage: float,
	shield_absorbed: float
) -> void:
	var bucket: Dictionary = _get_bucket_for_time(elapsed_sec)
	if shield_absorbed > 0.0:
		bucket["shield_damage_taken"] = _round2(
			float(bucket.get("shield_damage_taken", 0.0)) + shield_absorbed
		)
	if hp_damage > 0.0:
		bucket["hp_damage_taken"] = _round2(
			float(bucket.get("hp_damage_taken", 0.0)) + hp_damage
		)


func record_player_healed(elapsed_sec: float, amount: float) -> void:
	if amount <= 0.0:
		return
	var bucket: Dictionary = _get_bucket_for_time(elapsed_sec)
	bucket["healing_done"] = _round2(float(bucket.get("healing_done", 0.0)) + amount)


func record_elite_spawned(instance_id: int, enemy_id: StringName, elapsed_sec: float) -> void:
	_elite_spawn_by_id[instance_id] = {
		"enemy_id": String(enemy_id),
		"spawn_sec": maxf(0.0, elapsed_sec),
	}


func record_elite_died(instance_id: int, enemy_id: StringName, elapsed_sec: float) -> void:
	var now_t: float = maxf(0.0, elapsed_sec)
	var spawn_t: float = now_t
	var eid_str: String = String(enemy_id)
	if _elite_spawn_by_id.has(instance_id):
		var rec: Dictionary = _elite_spawn_by_id[instance_id] as Dictionary
		spawn_t = float(rec.get("spawn_sec", now_t))
		eid_str = str(rec.get("enemy_id", eid_str))
		_elite_spawn_by_id.erase(instance_id)
	_elite_lifetimes.append({
		"enemy_id": eid_str,
		"spawn_sec": _round2(spawn_t),
		"death_sec": _round2(now_t),
		"alive_sec": _round2(maxf(0.0, now_t - spawn_t)),
	})


func record_reliquary_opened(elapsed_sec: float, offered_awakening: bool) -> void:
	_reliquary_logs.append({
		"open_sec": _round2(maxf(0.0, elapsed_sec)),
		"offered_awakening": offered_awakening,
	})


func update_last_reliquary_awakening_offer(offered_awakening: bool) -> void:
	if _reliquary_logs.is_empty() or not offered_awakening:
		return
	var last_idx: int = _reliquary_logs.size() - 1
	var entry: Dictionary = _reliquary_logs[last_idx]
	entry["offered_awakening"] = true


func record_awakening(elapsed_sec: float, weapon_id: StringName) -> void:
	var t_val: float = _round2(maxf(0.0, elapsed_sec))
	if _first_awakening_sec < 0.0:
		_first_awakening_sec = t_val
	_awakening_logs.append({
		"t_sec": t_val,
		"weapon_id": String(weapon_id),
	})


func record_world_event_spawned(
	instance_id: int,
	kind_name: String,
	elapsed_sec: float
) -> void:
	var idx: int = _world_event_logs.size()
	_world_event_logs.append({
		"kind": kind_name,
		"spawn_sec": _round2(maxf(0.0, elapsed_sec)),
		"participated": false,
		"completed": false,
		"complete_sec": null,
	})
	_event_index_by_id[instance_id] = idx


func record_world_event_participated(instance_id: int) -> void:
	if not _event_index_by_id.has(instance_id):
		return
	var idx: int = int(_event_index_by_id[instance_id])
	if idx >= 0 and idx < _world_event_logs.size():
		var entry: Dictionary = _world_event_logs[idx]
		entry["participated"] = true


func record_world_event_completed(instance_id: int, elapsed_sec: float) -> void:
	if not _event_index_by_id.has(instance_id):
		return
	var idx: int = int(_event_index_by_id[instance_id])
	if idx >= 0 and idx < _world_event_logs.size():
		var entry: Dictionary = _world_event_logs[idx]
		entry["participated"] = true
		entry["completed"] = true
		entry["complete_sec"] = _round2(maxf(0.0, elapsed_sec))


func build_payload(
	outcome: StringName,
	elapsed_sec: float,
	final_level: int,
	summary: Dictionary
) -> Dictionary:
	var first_awk_val: Variant = null
	if _first_awakening_sec >= 0.0:
		first_awk_val = _first_awakening_sec
	return {
		"schema": SCHEMA_VERSION,
		"recorded_at_unix": int(Time.get_unix_time_from_system()),
		"started_at_unix": _started_unix,
		"difficulty_id": _difficulty_id,
		"region_id": _region_id,
		"character_id": _character_id,
		"run_seed": _run_seed,
		"bounty_rank": _bounty_rank,
		"meta_pressure_mult": _round2(_meta_pressure_mult),
		"meta_enchant_levels": _meta_enchant_levels.duplicate(true),
		"meta_enchant_spent": _meta_enchant_spent.duplicate(true),
		"outcome": String(outcome),
		"duration_sec": _round2(maxf(0.0, elapsed_sec)),
		"final_level": maxi(1, final_level),
		"kills_total": int(summary.get("kills", 0)),
		"earned_star_cores": int(summary.get("earned_cores", 0)),
		"kept_star_cores": int(summary.get("kept_cores", 0)),
		"beyond_midnight": bool(summary.get("beyond_midnight", false)),
		"completed_midnight_cycles": int(summary.get("completed_midnight_cycles", 0)),
		"first_awakening_sec": first_awk_val,
		"awakenings": _awakening_logs.duplicate(true),
		"level_up_timestamps_sec": _level_up_timestamps_sec.duplicate(),
		"per_minute": _minute_buckets.duplicate(true),
		"elite_lifetimes": _elite_lifetimes.duplicate(true),
		"reliquaries": _reliquary_logs.duplicate(true),
		"world_events": _world_event_logs.duplicate(true),
		"active_enemy_samples": _active_enemy_samples.duplicate(true),
	}


func write_to_dir(payload: Dictionary, target_dir: String = DEFAULT_TELEMETRY_DIR) -> String:
	var abs_dir: String = ProjectSettings.globalize_path(target_dir)
	var mk_err: int = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		push_warning("RunTelemetry: failed to create telemetry directory: %s" % abs_dir)
		return ""
	var unix_ts: int = int(payload.get("recorded_at_unix", int(Time.get_unix_time_from_system())))
	var seed_val: int = int(payload.get("run_seed", _run_seed))
	var file_path: String = target_dir.path_join("run_%d_%d.json" % [seed_val, unix_ts])
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		push_warning("RunTelemetry: failed to open telemetry file: %s" % file_path)
		return ""
	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.flush()
	file.close()
	return file_path


func _get_bucket_for_time(elapsed_sec: float) -> Dictionary:
	var minute_idx: int = maxi(0, int(floorf(maxf(0.0, elapsed_sec) / 60.0)))
	_ensure_minute_bucket(minute_idx)
	return _minute_buckets[minute_idx]


func _ensure_minute_bucket(minute_idx: int) -> void:
	while _minute_buckets.size() <= minute_idx:
		var idx: int = _minute_buckets.size()
		_minute_buckets.append({
			"minute": idx,
			"kills": 0,
			"shield_damage_taken": 0.0,
			"hp_damage_taken": 0.0,
			"healing_done": 0.0,
		})


func _round2(val: float) -> float:
	return round(val * 100.0) * 0.01
