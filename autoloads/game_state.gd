extends Node
## Strict separation between permanent MetaProfile (saved to disk) and per-run RunState (volatile).
## All run randomness uses local seeded RandomNumberGenerator instances, never global randi()
## /randf().

const RUN_BASE_DURATION_SEC: float = TimelineBalance.RUN_BASE_DURATION_SEC
const BOSS_SPAWN_REMAINING_SEC: float = TimelineBalance.BOSS_SPAWN_REMAINING_SEC
const IMITATION_SEAL_COST: int = DraftEconomyBalance.IMITATION_SEAL_COST
const VANILLA_SAVE_PATH: String = "user://meta_profile.json"
const MODDED_SAVE_PATH: String = "user://modded_meta_profile.json"
const LEGACY_REMOVED_ENCHANT_COSTS: Dictionary = {
	"star_armor": [55, 100, 160, 235, 330],
	"star_light": [55, 100, 160, 235, 330],
	"star_pierce": [320, 720],
	"star_proj": [1100],
}

const ARRIVE_STYLE_POOL: Array[StringName] = [
	&"beam_descend",
	&"circle_rise",
	&"star_flash",
]
const ROOM_CURTAIN_SCENE: PackedScene = preload(
	"res://ui/menus/loading/room_transition_curtain.tscn"
)
const REGION_DISPLAY_NAMES: Dictionary = {
	"wisteria_shallows": "紫霜浅滩",
	"wreckmist_bay": "沉舟雾湾",
	"sol_crater": "星核坠坑",
}
const DIFFICULTY_DISPLAY_NAMES: Dictionary = {
	"glimmer": "微光",
	"tide": "暗潮",
	"eternal": "永夜",
	"eclipse": "永夜",
}
const DIFFICULTY_UNLOCK_RANKS: Dictionary = {
	"glimmer": 10,
	"tide": 7,
	"eternal": 3,
	"eclipse": 3,
}

var meta: Dictionary = {}
var run: Dictionary = {}
var last_run_outcome: StringName = &""
var save_path_override: String = ""
var modded_save_path_override: String = ""
var force_modded_profile: bool = false
var _run_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _transition_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_random_arrive_style: StringName = &""
## Runtime transition preview preferences (0=Star-Iris, 1=Clock Wipe, 2=Diamond Grid, 3=Tide
## Dissolve).
var transition_screen_mode: int = 2
## Runtime arrival style preference (&"random", &"beam_descend", &"circle_rise", &"star_flash").
var transition_arrive_style: StringName = &"random"
## One-shot handoff flags across scene changes (never relies on BGM fade duration alone).
var pending_gate_transition: bool = false
var pending_screen_reveal: bool = false
var curtain_controls_reveal: bool = false
var pending_auto_depart_from_tavern: bool = false
var pending_open_forge_in_tavern: bool = false
var pending_depart_target_scene: String = ""
var pending_town_spawn_tag: StringName = &""
var pending_harbor_spawn_tag: StringName = &""
var pending_tavern_spawn_tag: StringName = &""
var pending_spawn_facing: StringName = &""
var pending_cold_open_run: bool = false
var pending_cold_open_debrief: bool = false
var _preloaded_scenes: Dictionary = {}
var _active_scene_switch_path: String = ""
var _room_curtain: RoomTransitionCurtain = null
var _is_curtain_transitioning: bool = false
var _battle_gallery_shown_count: int = 0
var _gallery_skip_requested: bool = false


func resolve_arrive_style(override_style: StringName = &"") -> StringName:
	var chosen: StringName = override_style if override_style != &"" else transition_arrive_style
	if chosen != &"random" and ARRIVE_STYLE_POOL.has(chosen):
		return chosen
	var pool: Array[StringName] = []
	for s: StringName in ARRIVE_STYLE_POOL:
		if s != _last_random_arrive_style:
			pool.append(s)
	if pool.is_empty():
		pool = ARRIVE_STYLE_POOL.duplicate()
	var idx: int = _transition_rng.randi_range(0, pool.size() - 1)
	var picked: StringName = pool[idx]
	_last_random_arrive_style = picked
	return picked


func consume_pending_gate_transition() -> bool:
	var val: bool = pending_gate_transition
	pending_gate_transition = false
	return val


func consume_pending_screen_reveal() -> bool:
	var val: bool = pending_screen_reveal
	pending_screen_reveal = false
	return val


func consume_curtain_controls_reveal() -> bool:
	var val: bool = curtain_controls_reveal
	curtain_controls_reveal = false
	return val


func get_room_curtain() -> RoomTransitionCurtain:
	return _room_curtain


func consume_pending_auto_depart_from_tavern() -> bool:
	var val: bool = pending_auto_depart_from_tavern
	pending_auto_depart_from_tavern = false
	return val


func consume_pending_open_forge_in_tavern() -> bool:
	var val: bool = pending_open_forge_in_tavern
	pending_open_forge_in_tavern = false
	return val


func consume_pending_cold_open_debrief() -> bool:
	var val: bool = pending_cold_open_debrief
	pending_cold_open_debrief = false
	return val


func consume_pending_town_spawn_tag() -> StringName:
	var val: StringName = pending_town_spawn_tag
	pending_town_spawn_tag = &""
	return val


func consume_pending_harbor_spawn_tag() -> StringName:
	var val: StringName = pending_harbor_spawn_tag
	pending_harbor_spawn_tag = &""
	return val


func consume_pending_tavern_spawn_tag() -> StringName:
	var val: StringName = pending_tavern_spawn_tag
	pending_tavern_spawn_tag = &""
	return val


func consume_pending_spawn_facing() -> StringName:
	var val: StringName = pending_spawn_facing
	pending_spawn_facing = &""
	return val


func get_upcoming_night_number() -> int:
	return maxi(1, int(meta.get("night_count", 0)) + 1)


func peek_depart_target_scene(default_scene: String) -> String:
	return pending_depart_target_scene if not pending_depart_target_scene.is_empty() else default_scene


func consume_pending_depart_target_scene(default_scene: String) -> String:
	var val: String = pending_depart_target_scene
	pending_depart_target_scene = ""
	return val if not val.is_empty() else default_scene


func request_scene_preload(scene_path: String) -> void:
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	if _preloaded_scenes.has(scene_path):
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed: PackedScene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
		if packed != null:
			_preloaded_scenes[scene_path] = packed
		return
	if (
		status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		or status == ResourceLoader.THREAD_LOAD_FAILED
	):
		# Keep use_sub_threads=false to avoid Godot 4.x nested TileSet/subresource load races on
		# transitions.
		ResourceLoader.load_threaded_request(scene_path, "", false)


func is_scene_preload_ready(scene_path: String) -> bool:
	if scene_path.is_empty():
		return false
	if _preloaded_scenes.has(scene_path):
		return true
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed: PackedScene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
		if packed != null:
			_preloaded_scenes[scene_path] = packed
			return true
	return false


func change_to_scene(scene_path: String) -> void:
	if scene_path.is_empty():
		return
	if _preloaded_scenes.has(scene_path):
		var cached: PackedScene = _preloaded_scenes[scene_path] as PackedScene
		_preloaded_scenes.erase(scene_path)
		if cached != null:
			get_tree().change_scene_to_packed(cached)
			return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
	if (
		status == ResourceLoader.THREAD_LOAD_LOADED
		or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS
	):
		var packed: PackedScene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
		if packed != null:
			get_tree().change_scene_to_packed(packed)
			return
	get_tree().change_scene_to_file(scene_path)


func await_and_change_to_scene(scene_path: String) -> void:
	if scene_path.is_empty() or _active_scene_switch_path == scene_path:
		return
	_active_scene_switch_path = scene_path
	request_scene_preload(scene_path)
	var waited_frames: int = 0
	while not is_scene_preload_ready(scene_path) and waited_frames < 600:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path)
		if (
			status == ResourceLoader.THREAD_LOAD_FAILED
			or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		):
			break
		if not is_inside_tree():
			_active_scene_switch_path = ""
			return
		await get_tree().process_frame
		waited_frames += 1
	_active_scene_switch_path = ""
	if is_inside_tree():
		change_to_scene(scene_path)


func await_frames_settled(
	min_frames: int = 2,
	max_frames: int = 10,
	max_delta_sec: float = 0.035
) -> void:
	if not is_inside_tree():
		return
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var calm_streak: int = 0
	var last_usec: int = Time.get_ticks_usec()
	for frame_i: int in range(maxi(min_frames, max_frames)):
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var now_usec: int = Time.get_ticks_usec()
		var wall_sec: float = float(now_usec - last_usec) / 1000000.0
		last_usec = now_usec
		if is_headless:
			if frame_i + 1 >= min_frames:
				return
			continue
		if wall_sec <= max_delta_sec:
			calm_streak += 1
		else:
			calm_streak = 0
		if frame_i + 1 >= min_frames and calm_streak >= 2:
			return


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		BalanceSync.ensure_synced()
	else:
		BalanceSync.ensure_boot_synced()
	_transition_rng.seed = int(Time.get_ticks_usec()) ^ 0x5A17C3
	meta = _create_default_meta()
	run = _create_empty_run()
	ModLoader.ensure_user_mods_dir()
	if Settings.mods_master_enabled and ModLoader.has_any_candidate_folders([ModLoader.USER_MODS_DIR]):
		ModLoader.reload_from_roots(
			[ModLoader.USER_MODS_DIR], PackedStringArray(), Settings.disabled_mod_ids, false
		)
	load_meta_profile()
	_room_curtain = ROOM_CURTAIN_SCENE.instantiate() as RoomTransitionCurtain
	add_child(_room_curtain)
	if not _room_curtain.skip_requested.is_connected(_on_gallery_skip_requested):
		_room_curtain.skip_requested.connect(_on_gallery_skip_requested)


func _on_gallery_skip_requested() -> void:
	_gallery_skip_requested = true


func _mount_scene_and_settle(scene_path: String, min_frames: int = 2) -> void:
	change_to_scene(scene_path)
	var attach_guard: int = 0
	while get_tree().current_scene == null and attach_guard < 12:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		attach_guard += 1
	await await_frames_settled(min_frames, 12, 0.035)


func transition_to_scene_adaptive(
	scene_path: String,
	warmup_group: StringName = &"",
	close_dur: float = 0.36,
	reveal_dur: float = 0.38,
	center_uv: Vector2 = Vector2(0.5, 0.5)
) -> void:
	if scene_path.is_empty() or _is_curtain_transitioning:
		return
	if _room_curtain == null:
		get_tree().paused = false
		pending_screen_reveal = true
		await await_and_change_to_scene(scene_path)
		return
	_is_curtain_transitioning = true
	var is_headless: bool = DisplayServer.get_name() == "headless"
	await _room_curtain.begin_curtain_close(transition_screen_mode, center_uv, close_dur)
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return

	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
	_preloaded_scenes.clear()
	await get_tree().process_frame
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return
	get_tree().paused = false

	var start_msec: int = Time.get_ticks_msec()
	request_scene_preload(scene_path)
	var warmup_node: ShaderWarmup = (
		_room_curtain.get_tavern_warmup() if warmup_group == &"tavern" else null
	)
	var guard_frames: int = 0
	var adaptive_prog_buf: Array = []
	while guard_frames < 600:
		var step_start_us: int = Time.get_ticks_usec()
		var wu_done: bool = (warmup_node == null) or warmup_node.step_swatch()
		var sc_ready: bool = is_scene_preload_ready(scene_path)
		adaptive_prog_buf.clear()
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			scene_path, adaptive_prog_buf
		)
		if (
			st == ResourceLoader.THREAD_LOAD_FAILED
			or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		):
			sc_ready = true
		if not is_headless and (Time.get_ticks_msec() - start_msec) >= 400:
			_room_curtain.show_adaptive_spinner()
			var wu_prog: float = (
				warmup_node.get_current_group_progress() if warmup_node != null else 1.0
			)
			var sc_prog: float = 1.0 if sc_ready else (
				clampf(float(adaptive_prog_buf[0]), 0.1, 0.98) if not adaptive_prog_buf.is_empty() else 0.35
			)
			_room_curtain.set_loading_progress(sc_prog * 0.5 + wu_prog * 0.5)
		if wu_done and sc_ready:
			break
		if not is_inside_tree():
			_is_curtain_transitioning = false
			return
		await get_tree().process_frame
		# Give UI animation 1 calm breathing frame after any heavy cold-cache shader compile (>22ms)
		if not is_headless and (Time.get_ticks_usec() - step_start_us) > 22000:
			if not is_inside_tree():
				_is_curtain_transitioning = false
				return
			await get_tree().process_frame
		guard_frames += 1

	pending_screen_reveal = false
	curtain_controls_reveal = true
	await _mount_scene_and_settle(scene_path, 2)
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return
	await _room_curtain.play_curtain_reveal(transition_screen_mode, Vector2(0.5, 0.5), reveal_dur)
	_is_curtain_transitioning = false
	if is_inside_tree():
		var mounted: Node = get_tree().current_scene
		if mounted != null and mounted.has_method("on_room_curtain_revealed"):
			mounted.call("on_room_curtain_revealed")


func transition_to_battle_with_gallery(
	target_scene: String,
	region_id: StringName,
	diff_id: StringName,
	center_uv: Vector2 = Vector2(0.5, 0.5)
) -> void:
	if target_scene.is_empty() or _is_curtain_transitioning:
		return
	if _room_curtain == null:
		get_tree().paused = false
		pending_gate_transition = true
		start_new_run(region_id, diff_id)
		await await_and_change_to_scene(target_scene)
		return
	_is_curtain_transitioning = true
	var is_headless: bool = DisplayServer.get_name() == "headless"
	await _room_curtain.begin_curtain_close(transition_screen_mode, center_uv, 0.36)
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return

	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
	_preloaded_scenes.clear()
	await get_tree().process_frame
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return
	get_tree().paused = false

	_gallery_skip_requested = false
	var reg_obj: RegionData = ContentRegistry.get_region(region_id)
	var region_title: String = reg_obj.display_name if (
		reg_obj != null
		and not reg_obj.display_name.is_empty()
	) else str(REGION_DISPLAY_NAMES.get(String(region_id), "紫霜浅滩"))
	var dest_header: String = "正驶向 · %s · 第 %d 夜" % [region_title, get_upcoming_night_number()]
	var is_first_gallery: bool = (_battle_gallery_shown_count == 0)
	_battle_gallery_shown_count += 1
	# Start threaded scene load in background while gallery + full Beat 1 text fade in cleanly at 60fps
	request_scene_preload(target_scene)
	await _room_curtain.open_lore_gallery(dest_header)
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return
	var gallery_start_msec: int = Time.get_ticks_msec()

	# Stage 1 (0.05 -> 0.24): Incremental BalanceSync & seeded RunState initialization
	if not BalanceSync.is_fully_synced():
		for step_idx: int in range(4):
			BalanceSync.run_sync_step(step_idx)
			_room_curtain.set_loading_progress(
				0.06 + float(step_idx + 1) * 0.04, "校准定态星核回路…"
			)
			if not is_inside_tree():
				_is_curtain_transitioning = false
				return
			await get_tree().process_frame
	start_new_run(region_id, diff_id)
	_room_curtain.set_loading_progress(0.24, "凝结夜域航道地形…")

	# Stage 2 (0.24 -> 0.56): Threaded combat scene load with real sub-thread progress reporting
	var load_waited: int = 0
	var load_prog_buf: Array = []
	while not is_scene_preload_ready(target_scene) and load_waited < 600:
		load_prog_buf.clear()
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			target_scene, load_prog_buf
		)
		if (
			st == ResourceLoader.THREAD_LOAD_FAILED
			or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		):
			break
		var threaded_ratio: float = (
			clampf(float(load_prog_buf[0]), 0.0, 0.99) if not load_prog_buf.is_empty() else 0.0
		)
		var fallback_ratio: float = clampf(float(load_waited) * 0.03, 0.0, 0.92)
		_room_curtain.set_loading_progress(
			0.24 + maxf(threaded_ratio, fallback_ratio * 0.35) * 0.32, "凝结夜域航道地形…"
		)
		if not is_inside_tree():
			_is_curtain_transitioning = false
			return
		await get_tree().process_frame
		load_waited += 1
	_room_curtain.set_loading_progress(0.56, "唤醒借火武装图元…")

	# Stage 3 (0.56 -> 0.94): 1:1 primitive-matched combat & 6-weapon shader warmup with UI breathing
	# budget
	var battle_wu: ShaderWarmup = _room_curtain.get_battle_warmup()
	if battle_wu != null:
		var wu_guard: int = 0
		while not battle_wu.step_swatch() and wu_guard < 120:
			var step_start_us: int = Time.get_ticks_usec()
			var wu_ratio: float = battle_wu.get_current_group_progress()
			_room_curtain.set_loading_progress(0.56 + wu_ratio * 0.38, "唤醒借火武装图元…")
			if not is_inside_tree():
				_is_curtain_transitioning = false
				return
			await get_tree().process_frame
			# After any cold shader compile (>22ms), yield 1 calm frame so top-right icon & bar stay silky
			if not is_headless and (Time.get_ticks_usec() - step_start_us) > 22000:
				if not is_inside_tree():
					_is_curtain_transitioning = false
					return
				await get_tree().process_frame
			wu_guard += 1

	# Stage 4 (0.94 -> 1.00): Lore gallery reading hold with instant skip once ready
	_room_curtain.set_loading_progress(1.0, "退潮窗已开启")
	_room_curtain.mark_ready_to_skip()
	if not is_headless:
		var target_hold_ms: int = 2700 if is_first_gallery else 1750
		while (Time.get_ticks_msec() - gallery_start_msec) < target_hold_ms:
			if _gallery_skip_requested and (Time.get_ticks_msec() - gallery_start_msec) >= 550:
				break
			if not is_inside_tree():
				_is_curtain_transitioning = false
				return
			await get_tree().process_frame

	# Dissolve gallery into veil, mount Run underneath for >=2 settled frames, then reveal arrival!
	await _room_curtain.close_lore_gallery_to_veil(0.18)
	pending_gate_transition = true
	pending_screen_reveal = false
	curtain_controls_reveal = true
	await _mount_scene_and_settle(target_scene, 2)
	if not is_inside_tree():
		_is_curtain_transitioning = false
		return

	var arrival_cb: Callable = Callable()
	var mounted: Node = get_tree().current_scene
	if mounted != null:
		if mounted.has_method("_start_player_arrival_warp_in"):
			arrival_cb = Callable(mounted, "_start_player_arrival_warp_in")
		elif (
			mounted.has_node("Run")
			and mounted.get_node("Run").has_method("_start_player_arrival_warp_in")
		):
			arrival_cb = Callable(mounted.get_node("Run"), "_start_player_arrival_warp_in")
	await _room_curtain.play_curtain_reveal(
		transition_screen_mode, Vector2(0.5, 0.5), 0.42, arrival_cb, 0.20
	)
	_is_curtain_transitioning = false


func is_modded_session() -> bool:
	return force_modded_profile or ContentRegistry.has_any_active_mods()


func get_vanilla_save_path() -> String:
	return save_path_override if not save_path_override.is_empty() else VANILLA_SAVE_PATH


func get_modded_save_path() -> String:
	return modded_save_path_override if not modded_save_path_override.is_empty() else MODDED_SAVE_PATH


func resolve_active_save_path(explicit_path: String = "") -> String:
	if not explicit_path.is_empty():
		return explicit_path
	return get_modded_save_path() if is_modded_session() else get_vanilla_save_path()


func sync_profile_for_mod_state() -> bool:
	return load_meta_profile()


func load_meta_profile(save_path: String = "") -> bool:
	var use_modded: bool = save_path.is_empty() and is_modded_session()
	var resolved_path: String = resolve_active_save_path(save_path)
	if use_modded and not FileAccess.file_exists(resolved_path):
		var van_path: String = get_vanilla_save_path()
		if FileAccess.file_exists(van_path):
			var van_res: Dictionary = SaveService.load_dict(van_path)
			if bool(van_res.get("ok", false)):
				var cloned: Dictionary = (van_res.get("data", {}) as Dictionary).duplicate(true)
				meta = _merge_with_default_meta(cloned)
				SaveService.save_dict(meta, resolved_path)
				StoryDirector.sync_from_game_state(true)
				EventBus.meta_profile_changed.emit()
				return true
		meta = _create_default_meta()
		SaveService.save_dict(meta, resolved_path)
		StoryDirector.sync_from_game_state(true)
		EventBus.meta_profile_changed.emit()
		return true

	var result: Dictionary = SaveService.load_dict(resolved_path)
	if not bool(result.get("ok", false)):
		meta = _create_default_meta()
		StoryDirector.sync_from_game_state(true)
		EventBus.meta_profile_changed.emit()
		return false
	var loaded: Dictionary = result.get("data", {}) as Dictionary
	meta = _merge_with_default_meta(loaded)
	_sanitize_dangling_mod_selections(meta)
	StoryDirector.sync_from_game_state(true)
	EventBus.meta_profile_changed.emit()
	return true


func _sanitize_dangling_mod_selections(target_meta: Dictionary) -> void:
	var cid := StringName(str(target_meta.get("active_character_id", "yao")))
	var unlocked: Array = target_meta.get("unlocked_characters", ["yao"]) as Array
	if cid != &"yao" and (
		ContentRegistry.get_character(cid) == null
		or not is_character_playable(cid)
		or not unlocked.has(String(cid))
	):
		target_meta["active_character_id"] = "yao"
	var rid := StringName(str(target_meta.get("selected_region_id", "wisteria_shallows")))
	if not REGION_DISPLAY_NAMES.has(String(rid)) and ContentRegistry.get_region(rid) == null:
		target_meta["selected_region_id"] = "wisteria_shallows"


func save_meta_profile(save_path: String = "") -> bool:
	var resolved_path: String = resolve_active_save_path(save_path)
	return SaveService.save_dict(meta, resolved_path)


func get_star_cores() -> int:
	return int(meta.get("star_cores", 0))


func add_star_cores(amount: int) -> void:
	if amount <= 0:
		return
	meta["star_cores"] = get_star_cores() + amount
	EventBus.meta_profile_changed.emit()


func spend_star_cores(amount: int) -> bool:
	if amount <= 0:
		return true
	var current: int = get_star_cores()
	if current < amount:
		return false
	meta["star_cores"] = current - amount
	EventBus.meta_profile_changed.emit()
	return true


const PLAYER_NAME_DEFAULT: String = "阿曜"
const PLAYER_NAME_MAX_WEIGHT: int = 12


func get_bounty_rank() -> int:
	return int(meta.get("bounty_rank", 10))


func get_bounty_rank_title(rank_override: int = -1) -> String:
	var rank: int = rank_override if rank_override >= 0 else get_bounty_rank()
	match clampi(rank, 0, 10):
		0:
			return "执时者"
		1:
			return "无日首席"
		2:
			return "无日准首席"
		3:
			return "坠坑拓荒者"
		4:
			return "逆时校勘者"
		5:
			return "契约行者"
		6:
			return "雾湾引航者"
		7:
			return "破潮猎手"
		8:
			return "破雾行者"
		9:
			return "浅滩拾星者"
		_:
			return "港边新客"


func get_bounty_rank_tooltip_data(rank_override: int = -1) -> Dictionary:
	var rank: int = clampi(rank_override if rank_override >= 0 else get_bounty_rank(), 0, 10)
	var title: String = get_bounty_rank_title(rank)
	var heading: String = "零阶 · %s" % title if rank == 0 else "%d阶 · %s" % [rank, title]
	var trial_text: String = ""
	var unlock_text: String = ""
	match rank:
		10:
			trial_text = "进阶试炼：累计带回 500 星核，或单局存活满 6 分钟"
			unlock_text = "晋升「浅滩拾星者」：解锁试招潮兽偶 · 每局升级重随 ×1"
		9:
			trial_text = "进阶试炼：单局重燃 3 座旧港星火台并击杀 1 只精英"
			unlock_text = "晋升「破雾行者」：解锁技能禁用池（Ban 槽 ×2）"
		8:
			trial_text = "进阶试炼：击败地域一首领《深潮拟态·海市》"
			unlock_text = "晋升「破潮猎手」：解锁地域二「沉舟雾湾」与暗潮难度"
		7:
			trial_text = "进阶试炼：累计完成任意 2 次星核觉醒"
			unlock_text = "晋升「雾湾引航者」：解锁附魔树高阶回路与 Ban 槽 ×4"
		6:
			trial_text = "进阶试炼：击败地域二首领《黄金船骸·贪婪号》并稳固浮桥"
			unlock_text = "晋升「契约行者」：解锁地域三「星核坠坑」与夜行契约高热挑战"
		5:
			trial_text = "进阶试炼：完成 1 次跨午夜「零号归港信标」撤离（或 ≥3 热度通关）"
			unlock_text = "晋升「逆时校勘者」：解锁祈星仪与克洛招募线"
		4:
			trial_text = "进阶试炼：在地域三完成拓荒考核并稳固断链悬桥"
			unlock_text = "晋升「坠坑拓荒者」：解锁全地域「永夜」难度与三域天平碑互动"
		3:
			trial_text = "进阶试炼：停摆地域三议会抽核总桩并击败《第十三声敲钟人》"
			unlock_text = "晋升「无日准首席」：解锁升级锁定槽、高热定种榜与 #0 刮痕显字"
		2:
			trial_text = "进阶试炼：在星核坠坑渊口击溃《残日狱卒》"
			unlock_text = "晋升「无日首席」：启封旧罗盘暗格与深层真相"
		1:
			trial_text = "终末秘录：探寻隐藏结局《第零号契约》"
			unlock_text = "最高凡人阶位 · 可于潮汐悬赏碑查阅荣誉墙"
		_:
			trial_text = "已铭刻于潮汐悬赏碑顶格 · 林栖 & 落星小队"
			unlock_text = "无日港最高传奇印记已永久点亮"
	return {
		"rank": rank,
		"heading": heading,
		"subtitle": "潮汐悬赏阶位纹章",
		"body": trial_text,
		"stats": unlock_text,
	}


func sanitize_player_name(raw: String) -> String:
	var out: String = ""
	var weight: int = 0
	for i: int in range(raw.length()):
		var code: int = raw.unicode_at(i)
		var is_cjk: bool = (code >= 0x4E00 and code <= 0x9FFF)
		var is_ascii_alnum: bool = (
			(code >= 48 and code <= 57)
			or (code >= 65 and code <= 90)
			or (code >= 97 and code <= 122)
		)
		if not is_cjk and not is_ascii_alnum:
			continue
		var char_w: int = 2 if is_cjk else 1
		if weight + char_w > PLAYER_NAME_MAX_WEIGHT:
			break
		out += raw.substr(i, 1)
		weight += char_w
	return out


func get_player_name() -> String:
	var clean: String = sanitize_player_name(str(meta.get("player_name", PLAYER_NAME_DEFAULT)))
	return clean if not clean.is_empty() else PLAYER_NAME_DEFAULT


func set_player_name(raw_name: String) -> String:
	var clean: String = sanitize_player_name(raw_name)
	if clean.is_empty():
		clean = PLAYER_NAME_DEFAULT
	meta["player_name"] = clean
	EventBus.meta_profile_changed.emit()
	return clean


func get_rerolls_per_run() -> int:
	var base_rerolls: int = (
		DraftEconomyBalance.REROLLS_RANK9_OR_BETTER
		if get_bounty_rank() <= 9
		else DraftEconomyBalance.REROLLS_DEFAULT
	)
	var cfg: Dictionary = DraftEconomyBalance.META_ENCHANTS.get("star_reroll", {}) as Dictionary
	var bonus_rerolls: int = get_enchant_level(&"star_reroll") * int(
		round(float(cfg.get("per_lvl", 1.0)))
	)
	return base_rerolls + bonus_rerolls


func record_haishi_victory() -> void:
	meta["haishi_defeated"] = true
	record_region_victory(&"wisteria_shallows", get_selected_difficulty_id(), false)
	check_and_promote_rank()
	save_meta_profile()
	EventBus.meta_profile_changed.emit()


func record_region_victory(
	region_id: StringName, difficulty_id: StringName = &"glimmer", save_now: bool = true
) -> void:
	var r_key: String = String(region_id)
	var d_key: String = String(difficulty_id)
	if r_key.is_empty():
		r_key = "wisteria_shallows"
	if d_key.is_empty():
		d_key = "glimmer"
	var clears_var: Variant = meta.get("region_clears", {})
	var clears: Dictionary = (
		(clears_var as Dictionary).duplicate(true) if typeof(clears_var) == TYPE_DICTIONARY else {}
	)
	var diffs_var: Variant = clears.get(r_key, [])
	var diffs: Array = (diffs_var as Array).duplicate() if typeof(diffs_var) == TYPE_ARRAY else []
	if not diffs.has(d_key):
		diffs.append(d_key)
	clears[r_key] = diffs
	meta["region_clears"] = clears
	if r_key == "wisteria_shallows":
		meta["haishi_defeated"] = true
	evaluate_character_unlocks()
	if save_now:
		check_and_promote_rank()
		save_meta_profile()
		EventBus.meta_profile_changed.emit()


func get_region_cleared_difficulties(region_id: StringName) -> Array[StringName]:
	var r_key: String = String(region_id)
	var out: Array[StringName] = []
	var clears_var: Variant = meta.get("region_clears", {})
	if typeof(clears_var) == TYPE_DICTIONARY:
		var diffs_var: Variant = (clears_var as Dictionary).get(r_key, [])
		if typeof(diffs_var) == TYPE_ARRAY:
			for d: Variant in (diffs_var as Array):
				var dn: StringName = StringName(str(d))
				if dn != &"" and not out.has(dn):
					out.append(dn)
	if r_key == "wisteria_shallows" and bool(meta.get("haishi_defeated", false)) and out.is_empty():
		out.append(&"glimmer")
	return out


func is_region_difficulty_cleared(region_id: StringName, difficulty_id: StringName) -> bool:
	return get_region_cleared_difficulties(region_id).has(difficulty_id)


func is_region_cleared(region_id: StringName) -> bool:
	return not get_region_cleared_difficulties(region_id).is_empty()


func get_mechanism_state(mechanism_id: StringName) -> StringName:
	var mechs_var: Variant = meta.get("world_mechanisms", {})
	if typeof(mechs_var) == TYPE_DICTIONARY:
		var raw: String = str((mechs_var as Dictionary).get(String(mechanism_id), "locked"))
		if not raw.is_empty():
			return StringName(raw)
	return WorldMechanismData.STATE_LOCKED


func set_mechanism_state(mechanism_id: StringName, new_state: StringName) -> void:
	if mechanism_id == &"" or not WorldMechanismData.is_valid_state(new_state):
		return
	var mechs_var: Variant = meta.get("world_mechanisms", {})
	var mechs: Dictionary = (
		(mechs_var as Dictionary).duplicate(true)
		if typeof(mechs_var) == TYPE_DICTIONARY
		else {}
	)
	mechs[String(mechanism_id)] = String(new_state)
	meta["world_mechanisms"] = mechs
	EventBus.meta_profile_changed.emit()


func get_all_mechanism_states() -> Dictionary:
	var mechs_var: Variant = meta.get("world_mechanisms", {})
	if typeof(mechs_var) == TYPE_DICTIONARY:
		return (mechs_var as Dictionary).duplicate(true)
	return {}


func get_material_count(item_id: StringName) -> int:
	var mats_var: Variant = meta.get("materials", {})
	if typeof(mats_var) == TYPE_DICTIONARY:
		return maxi(0, int((mats_var as Dictionary).get(String(item_id), 0)))
	return 0


func add_material(item_id: StringName, amount: int) -> int:
	if item_id == &"" or amount <= 0:
		return get_material_count(item_id)
	var mats_var: Variant = meta.get("materials", {})
	var mats: Dictionary = (
		(mats_var as Dictionary).duplicate(true)
		if typeof(mats_var) == TYPE_DICTIONARY
		else {}
	)
	var key: String = String(item_id)
	var next_val: int = maxi(0, int(mats.get(key, 0))) + amount
	mats[key] = next_val
	meta["materials"] = mats
	EventBus.meta_profile_changed.emit()
	return next_val


func spend_materials(cost: Dictionary) -> bool:
	var mats_var: Variant = meta.get("materials", {})
	var mats: Dictionary = (
		(mats_var as Dictionary).duplicate(true)
		if typeof(mats_var) == TYPE_DICTIONARY
		else {}
	)
	for raw_k: Variant in cost.keys():
		var k: String = str(raw_k)
		var req: int = maxi(0, int(cost.get(raw_k, 0)))
		if int(mats.get(k, 0)) < req:
			return false
	for raw_k: Variant in cost.keys():
		var k: String = str(raw_k)
		var req: int = maxi(0, int(cost.get(raw_k, 0)))
		mats[k] = maxi(0, int(mats.get(k, 0)) - req)
	meta["materials"] = mats
	EventBus.meta_profile_changed.emit()
	return true


func has_adventure_item(item_id: StringName) -> bool:
	var items_var: Variant = meta.get("adventure_items", [])
	if typeof(items_var) == TYPE_ARRAY:
		return (items_var as Array).has(String(item_id))
	return false


func grant_adventure_item(item_id: StringName) -> bool:
	if item_id == &"":
		return false
	var items_var: Variant = meta.get("adventure_items", [])
	var items: Array = (
		(items_var as Array).duplicate() if typeof(items_var) == TYPE_ARRAY else []
	)
	var key: String = String(item_id)
	if items.has(key):
		return false
	items.append(key)
	meta["adventure_items"] = items
	EventBus.meta_profile_changed.emit()
	return true


func has_easter_egg(egg_id: StringName) -> bool:
	var eggs_var: Variant = meta.get("unlocked_easter_eggs", [])
	if typeof(eggs_var) == TYPE_ARRAY:
		return (eggs_var as Array).has(String(egg_id))
	return false


func unlock_easter_egg(egg_id: StringName) -> bool:
	if egg_id == &"":
		return false
	var eggs_var: Variant = meta.get("unlocked_easter_eggs", [])
	var eggs: Array = (
		(eggs_var as Array).duplicate() if typeof(eggs_var) == TYPE_ARRAY else []
	)
	var key: String = String(egg_id)
	if eggs.has(key):
		return false
	eggs.append(key)
	meta["unlocked_easter_eggs"] = eggs
	EventBus.meta_profile_changed.emit()
	return true


func get_map_fog_b64(map_key: String = "east_sea") -> String:
	var fog_var: Variant = meta.get("map_fog_explored", {})
	if typeof(fog_var) == TYPE_DICTIONARY:
		return str((fog_var as Dictionary).get(map_key, ""))
	return ""


func set_map_fog_b64(b64: String, map_key: String = "east_sea") -> void:
	var fog_var: Variant = meta.get("map_fog_explored", {})
	var fog: Dictionary = (
		(fog_var as Dictionary).duplicate(true) if typeof(fog_var) == TYPE_DICTIONARY else {}
	)
	if str(fog.get(map_key, "")) == b64:
		return
	fog[map_key] = b64
	meta["map_fog_explored"] = fog
	EventBus.meta_profile_changed.emit()


func is_region_unlocked(region_data: RegionData) -> bool:
	if region_data == null:
		return false
	if region_data.region_id == &"wisteria_shallows" or region_data.prerequisite_region_id == &"":
		return true
	if is_region_cleared(region_data.prerequisite_region_id):
		return true
	return get_bounty_rank() <= region_data.required_bounty_rank


func record_dummy_hit() -> Dictionary:
	var hits: int = int(meta.get("dummy_hits", 0)) + 1
	meta["dummy_hits"] = hits
	var just_unlocked_hat: bool = false
	if hits >= 100 and not bool(meta.get("dummy_hat_unlocked", false)):
		meta["dummy_hat_unlocked"] = true
		just_unlocked_hat = true
		save_meta_profile()
		EventBus.meta_profile_changed.emit()
	elif hits % 25 == 0:
		save_meta_profile()
	return {"hits": hits, "just_unlocked_hat": just_unlocked_hat}


func unlock_relic(relic_id: StringName) -> bool:
	var relics: Array = (meta.get("relics_found", []) as Array).duplicate()
	var key_str: String = String(relic_id)
	if key_str == "scratched_emblem":
		key_str = "relic_scratched_emblem"
	if relics.has(key_str):
		return false
	relics.append(key_str)
	meta["relics_found"] = relics
	save_meta_profile()
	StoryDirector.emit_event(&"relic_found", {"relic_id": key_str})
	EventBus.meta_profile_changed.emit()
	return true


func check_and_promote_rank() -> void:
	var rank: int = get_bounty_rank()
	var new_rank: int = rank
	var total_cores: int = int(meta.get("total_cores_brought", 0))
	var best_surv: float = float(meta.get("best_survival_sec", 0.0))
	var lamps3_elite: bool = bool(meta.get("ever_lamps3_and_elite", false))
	var haishi_down: bool = bool(meta.get("haishi_defeated", false))
	var total_awk: int = int(meta.get("total_awakenings", 0))

	if new_rank == 10 and (total_cores >= 500 or best_surv >= 360.0):
		new_rank = 9
	if new_rank == 9 and lamps3_elite:
		new_rank = 8
	if new_rank == 8 and haishi_down:
		new_rank = 7
	if new_rank == 7 and total_awk >= 2:
		new_rank = 6

	if new_rank < rank:
		meta["bounty_rank"] = new_rank
		for crossed_rank: int in range(rank, new_rank, -1):
			var qdef: Dictionary = ExpeditionDirector.RANK_QUEST_CHAIN.get(crossed_rank, {}) as Dictionary
			for egg_v: Variant in (qdef.get("egg_unlocks", []) as Array):
				unlock_easter_egg(StringName(str(egg_v)))
		StoryDirector.emit_event(&"rank_promoted", {"bounty_rank": new_rank})


func is_character_playable(character_id: StringName) -> bool:
	var cdata: CharacterData = ContentRegistry.get_character(character_id)
	if cdata != null:
		return cdata.is_playable
	return character_id in [&"yao", &"aland", &"beryl", &"shuoxing"]


func get_active_character_id() -> StringName:
	var cid: StringName = StringName(str(meta.get("active_character_id", "yao")))
	if not is_character_playable(cid):
		return &"yao"
	return cid


func set_active_character_id(character_id: StringName) -> void:
	var safe_id: StringName = character_id if is_character_playable(character_id) else &"yao"
	meta["active_character_id"] = String(safe_id)
	EventBus.active_character_changed.emit(safe_id)
	EventBus.meta_profile_changed.emit()
	if DisplayServer.get_name() != "headless":
		save_meta_profile()


func is_character_unlocked(character_id: StringName) -> bool:
	if character_id == &"yao":
		return true
	var unlocked: Array = meta.get("unlocked_characters", ["yao"]) as Array
	if unlocked.has(String(character_id)):
		return true
	# Mod-added characters are immediately selectable once loaded
	var cdata: CharacterData = ContentRegistry.get_character(character_id)
	if cdata != null and not ContentRegistry.is_official_id(&"character", character_id):
		return true
	return false


func unlock_character(character_id: StringName) -> bool:
	var unlocked: Array = meta.get("unlocked_characters", ["yao"]) as Array
	var key: String = String(character_id)
	if unlocked.has(key):
		return false
	unlocked.append(key)
	meta["unlocked_characters"] = unlocked
	EventBus.meta_profile_changed.emit()
	return true


func get_character_unlock_hint(character_id: StringName) -> String:
	match character_id:
		&"wuzhong":
			return "通关地域一·紫霜浅滩（击败海市）解锁"
		&"shuoxing":
			return "累计驱散 500 只潮兽解锁"
		&"aland":
			return "通关地域二·沉舟雾湾（击败贪婪号）解锁"
		&"klo":
			return "达 4 阶并完成 1 次跨午夜零号归港信标撤离解锁"
		&"beryl":
			return "累计完成 3 次 Lv.5 星核觉醒解锁"
		_:
			return "初始可用"


func evaluate_character_unlocks() -> Array[StringName]:
	var newly_unlocked: Array[StringName] = []
	if is_region_cleared(&"wisteria_shallows") or bool(meta.get("haishi_defeated", false)):
		if unlock_character(&"wuzhong"):
			newly_unlocked.append(&"wuzhong")
	if int(meta.get("total_kills", 0)) >= 500:
		if unlock_character(&"shuoxing"):
			newly_unlocked.append(&"shuoxing")
	if is_region_cleared(&"wreckmist_bay"):
		if unlock_character(&"aland"):
			newly_unlocked.append(&"aland")
	if get_bounty_rank() <= 4 and int(meta.get("midnight_extractions", 0)) >= 1:
		if unlock_character(&"klo"):
			newly_unlocked.append(&"klo")
	var awak_arr: Array = meta.get("unlocked_awakenings", []) as Array
	if awak_arr.size() >= 3 or int(meta.get("total_awakenings", 0)) >= 3:
		if unlock_character(&"beryl"):
			newly_unlocked.append(&"beryl")
	return newly_unlocked


func get_selected_region_id() -> StringName:
	return StringName(str(meta.get("selected_region_id", "wisteria_shallows")))


func set_selected_region_id(region_id: StringName) -> void:
	meta["selected_region_id"] = String(region_id)
	EventBus.meta_profile_changed.emit()


func normalize_difficulty_id(difficulty_id: StringName) -> StringName:
	if difficulty_id == &"eclipse":
		return &"eternal"
	if difficulty_id == &"tide" or difficulty_id == &"eternal":
		return difficulty_id
	return &"glimmer"


func get_difficulty_display_name(difficulty_id: StringName) -> String:
	return str(DIFFICULTY_DISPLAY_NAMES.get(String(difficulty_id), "微光"))


func is_difficulty_unlocked(difficulty_id: StringName) -> bool:
	if Settings.unlock_all_difficulties:
		return true
	var norm: StringName = normalize_difficulty_id(difficulty_id)
	var req_rank: int = int(DIFFICULTY_UNLOCK_RANKS.get(String(norm), 10))
	return get_bounty_rank() <= req_rank


func get_selected_difficulty_id() -> StringName:
	return normalize_difficulty_id(StringName(str(meta.get("selected_difficulty_id", "glimmer"))))


func set_selected_difficulty_id(difficulty_id: StringName) -> void:
	meta["selected_difficulty_id"] = String(normalize_difficulty_id(difficulty_id))
	EventBus.meta_profile_changed.emit()


func get_selected_assist_id() -> StringName:
	var aid: StringName = StringName(str(meta.get("selected_assist_id", "")))
	if aid == &"" or aid == get_active_character_id() or not is_character_unlocked(aid):
		return &""
	return aid


func set_selected_assist_id(assist_id: StringName) -> bool:
	if assist_id == &"":
		meta["selected_assist_id"] = ""
		EventBus.meta_profile_changed.emit()
		return true
	if assist_id == get_active_character_id() or not is_character_unlocked(assist_id):
		return false
	meta["selected_assist_id"] = String(assist_id)
	EventBus.meta_profile_changed.emit()
	return true


func get_ban_slot_capacity() -> int:
	return clampi(get_enchant_level(&"star_ban"), 0, 3)


func get_banned_upgrade_ids() -> Array[StringName]:
	var raw: Variant = meta.get("banned_upgrade_ids", [])
	var out: Array[StringName] = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in (raw as Array):
			var sid: StringName = StringName(str(item))
			if sid != &"" and not out.has(sid):
				out.append(sid)
	return out


func can_ban_upgrade(upgrade_id: StringName) -> bool:
	if upgrade_id == &"":
		return false
	var active_cid: StringName = get_active_character_id()
	var cdata: CharacterData = ContentRegistry.get_character(active_cid)
	if cdata != null and cdata.innate_weapon_id == upgrade_id:
		return false
	if active_cid == &"yao" and upgrade_id == &"w01_firefly_bolt":
		return false
	var current: Array[StringName] = get_banned_upgrade_ids()
	if current.has(upgrade_id):
		return true
	if current.size() >= get_ban_slot_capacity():
		return false
	var all_weapons: Array[WeaponData] = ContentRegistry.get_all_weapons()
	if all_weapons.is_empty():
		all_weapons = UpgradeDirector.ALL_WEAPONS
	var is_weapon: bool = false
	for w: WeaponData in all_weapons:
		if w != null and w.weapon_id == upgrade_id:
			is_weapon = true
			break
	if is_weapon:
		var rem_w: int = 0
		for w: WeaponData in all_weapons:
			if w != null and w.weapon_id != upgrade_id and not current.has(w.weapon_id):
				rem_w += 1
		return rem_w >= 6
	var all_wicks: Array[WickData] = ContentRegistry.get_all_wicks()
	if all_wicks.is_empty():
		all_wicks = UpgradeDirector.ALL_WICKS
	var is_wick: bool = false
	for wk: WickData in all_wicks:
		if wk != null and wk.wick_id == upgrade_id:
			is_wick = true
			break
	if is_wick:
		var rem_wk: int = 0
		for wk: WickData in all_wicks:
			if wk != null and wk.wick_id != upgrade_id and not current.has(wk.wick_id):
				rem_wk += 1
		return rem_wk >= 6
	return false


func toggle_banned_upgrade(upgrade_id: StringName) -> Dictionary:
	var current: Array[StringName] = get_banned_upgrade_ids()
	if current.has(upgrade_id):
		current.erase(upgrade_id)
		var out_rm: Array[String] = []
		for sid: StringName in current:
			out_rm.append(String(sid))
		meta["banned_upgrade_ids"] = out_rm
		save_meta_profile()
		EventBus.meta_profile_changed.emit()
		return {"ok": true, "banned": false, "count": out_rm.size()}
	if not can_ban_upgrade(upgrade_id):
		return {"ok": false, "banned": false, "reason": "cannot_ban"}
	current.append(upgrade_id)
	var out_add: Array[String] = []
	for sid: StringName in current:
		out_add.append(String(sid))
	meta["banned_upgrade_ids"] = out_add
	save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "banned": true, "count": out_add.size()}


func get_outpost_level(outpost_id: StringName) -> int:
	var out_var: Variant = meta.get("outpost_levels", {})
	if typeof(out_var) == TYPE_DICTIONARY:
		return clampi(int((out_var as Dictionary).get(String(outpost_id), 0)), 0, 3)
	return 0


func set_outpost_level(outpost_id: StringName, new_level: int) -> void:
	if outpost_id == &"":
		return
	var out_var: Variant = meta.get("outpost_levels", {})
	var out_map: Dictionary = (
		(out_var as Dictionary).duplicate(true) if typeof(out_var) == TYPE_DICTIONARY else {}
	)
	out_map[String(outpost_id)] = clampi(new_level, 0, 3)
	meta["outpost_levels"] = out_map
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	EventBus.meta_profile_changed.emit()


func is_branch_route_unlocked(route_id: StringName) -> bool:
	var raw: Variant = meta.get("unlocked_branch_routes", [])
	if typeof(raw) == TYPE_ARRAY:
		return (raw as Array).has(String(route_id))
	return false


func unlock_branch_route(route_id: StringName) -> bool:
	if route_id == &"":
		return false
	var raw: Variant = meta.get("unlocked_branch_routes", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(route_id)
	if arr.has(key):
		return false
	arr.append(key)
	meta["unlocked_branch_routes"] = arr
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	EventBus.meta_profile_changed.emit()
	return true


func record_minivault_cleared(vault_id: StringName) -> bool:
	if vault_id == &"":
		return false
	var raw: Variant = meta.get("minivaults_cleared", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(vault_id)
	var first_clear: bool = not arr.has(key)
	if first_clear:
		arr.append(key)
		meta["minivaults_cleared"] = arr
		StoryDirector.sync_from_game_state(false)
		StoryDirector.persist_to_game_state()
		EventBus.meta_profile_changed.emit()
	return first_clear


func get_cleared_minivault_count() -> int:
	var raw: Variant = meta.get("minivaults_cleared", [])
	return (raw as Array).size() if typeof(raw) == TYPE_ARRAY else 0


func is_vault_cleared(vault_id: StringName) -> bool:
	if vault_id == &"":
		return false
	var raw: Variant = meta.get("vault_archives", [])
	if typeof(raw) != TYPE_ARRAY:
		return false
	var key: String = String(vault_id)
	for entry: Variant in (raw as Array):
		if str(entry) == key:
			return true
		if entry is Dictionary and str((entry as Dictionary).get("vault_id", "")) == key:
			return true
	return false


func record_vault_cleared(vault_id: StringName, choice_id: StringName = &"") -> bool:
	if vault_id == &"":
		return false
	var raw: Variant = meta.get("vault_archives", [])
	var arr: Array = (raw as Array).duplicate() if typeof(raw) == TYPE_ARRAY else []
	var key: String = String(vault_id)
	var first_clear: bool = not is_vault_cleared(vault_id)
	if first_clear:
		arr.append(key)
		meta["vault_archives"] = arr
		if choice_id != &"":
			var choices_raw: Variant = meta.get("vault_choices", {})
			var choices: Dictionary = (
				(choices_raw as Dictionary).duplicate() if typeof(choices_raw) == TYPE_DICTIONARY else {}
			)
			choices[key] = String(choice_id)
			meta["vault_choices"] = choices
		StoryDirector.emit_event(&"vault_cleared", {"vault_id": key, "choice_id": String(choice_id)})
		StoryDirector.sync_from_game_state(false)
		StoryDirector.persist_to_game_state()
		EventBus.meta_profile_changed.emit()
	return first_clear


func record_rival_result(player_won: bool) -> void:
	var wmem_var: Variant = meta.get("world_memory", {})
	var wmem: Dictionary = (
		(wmem_var as Dictionary).duplicate(true) if typeof(wmem_var) == TYPE_DICTIONARY else {}
	)
	if player_won:
		wmem["rival_wins"] = int(wmem.get("rival_wins", 0)) + 1
	else:
		wmem["rival_losses"] = int(wmem.get("rival_losses", 0)) + 1
	meta["world_memory"] = wmem
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	EventBus.meta_profile_changed.emit()


func record_salvaged_npc(npc_id: StringName) -> bool:
	if npc_id == &"":
		return false
	var wmem_var: Variant = meta.get("world_memory", {})
	var wmem: Dictionary = (
		(wmem_var as Dictionary).duplicate(true) if typeof(wmem_var) == TYPE_DICTIONARY else {}
	)
	var salv_var: Variant = wmem.get("salvaged_npc_ids", [])
	var salv: Array = (salv_var as Array).duplicate() if typeof(salv_var) == TYPE_ARRAY else []
	var key: String = String(npc_id)
	if salv.has(key):
		return false
	salv.append(key)
	wmem["salvaged_npc_ids"] = salv
	meta["world_memory"] = wmem
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	EventBus.meta_profile_changed.emit()
	return true


func get_enchant_level(node_id: StringName) -> int:
	var enchants: Dictionary = meta.get("enchant_levels", {}) as Dictionary
	return int(enchants.get(String(node_id), 0))


func is_meta_enchant_unlocked(node_id: StringName) -> bool:
	var node_str: String = String(node_id)
	var rank: int = get_bounty_rank()
	if DraftEconomyBalance.META_ENCHANTS.has(node_str):
		return DraftEconomyBalance.is_enchant_unlocked(node_str, rank)
	var mod_spec: Dictionary = ContentRegistry.get_meta_upgrade(node_id)
	if mod_spec.is_empty():
		return false
	var unlock_rank: int = int(mod_spec.get("unlock_rank", 10))
	var sys_ready: bool = bool(mod_spec.get("system_ready", true))
	return rank <= unlock_rank and sys_ready


func get_enchant_next_cost(node_id: StringName) -> int:
	var node_str: String = String(node_id)
	var cur_lvl: int = get_enchant_level(node_id)
	if DraftEconomyBalance.META_ENCHANTS.has(node_str):
		return DraftEconomyBalance.get_enchant_cost(node_str, cur_lvl)
	var mod_spec: Dictionary = ContentRegistry.get_meta_upgrade(node_id)
	if mod_spec.is_empty():
		return 0
	var max_l: int = clampi(int(mod_spec.get("max_lvl", 5)), 1, 20)
	if cur_lvl < 0 or cur_lvl >= max_l:
		return 0
	if mod_spec.has("costs") and typeof(mod_spec["costs"]) == TYPE_ARRAY:
		var costs: Array = mod_spec["costs"] as Array
		if cur_lvl < costs.size():
			return maxi(1, int(costs[cur_lvl]))
		if not costs.is_empty():
			return maxi(1, int(costs[costs.size() - 1]))
	var base_c: int = maxi(1, int(mod_spec.get("base_cost", 30)))
	var step_c: int = maxi(0, int(mod_spec.get("cost_step", 15)))
	return base_c + cur_lvl * step_c


func get_total_enchant_refund() -> int:
	var spent_map: Dictionary = meta.get("enchant_spent", {}) as Dictionary
	var refund: int = 0
	for raw_key: Variant in spent_map.keys():
		refund += maxi(0, int(spent_map.get(raw_key, 0)))
	return refund


func compute_eternal_meta_pressure_mult() -> float:
	var spent_total: float = float(get_total_enchant_refund())
	return clampf(
		1.0 + (spent_total / 1000.0) * TimelineBalance.ETERNAL_META_HP_SCALE_PER_1K_CORES,
		1.0,
		TimelineBalance.ETERNAL_META_HP_SCALE_CAP
	)


func upgrade_enchant(node_id: StringName, cost: int = -1, max_level: int = -1) -> bool:
	var node_str: String = String(node_id)
	if not is_meta_enchant_unlocked(node_id):
		return false
	var current_level: int = get_enchant_level(node_id)
	var resolved_max: int = max_level
	if resolved_max < 0:
		if DraftEconomyBalance.META_ENCHANTS.has(node_str):
			var cfg: Dictionary = DraftEconomyBalance.META_ENCHANTS[node_str] as Dictionary
			resolved_max = int(cfg.get("max_lvl", 0))
		else:
			var mod_spec: Dictionary = ContentRegistry.get_meta_upgrade(node_id)
			resolved_max = clampi(int(mod_spec.get("max_lvl", 0)), 0, 20)
	if current_level >= resolved_max:
		return false
	var resolved_cost: int = cost if cost >= 0 else get_enchant_next_cost(node_id)
	if not spend_star_cores(resolved_cost):
		return false
	var enchants: Dictionary = (meta.get("enchant_levels", {}) as Dictionary).duplicate()
	enchants[node_str] = current_level + 1
	meta["enchant_levels"] = enchants
	var spent_map: Dictionary = (meta.get("enchant_spent", {}) as Dictionary).duplicate()
	spent_map[node_str] = maxi(0, int(spent_map.get(node_str, 0))) + resolved_cost
	meta["enchant_spent"] = spent_map
	save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return true


func respec_all_enchants() -> int:
	var refund: int = get_total_enchant_refund()
	var enchants: Dictionary = meta.get("enchant_levels", {}) as Dictionary
	var spent_map: Dictionary = meta.get("enchant_spent", {}) as Dictionary
	if refund <= 0 and enchants.is_empty() and spent_map.is_empty():
		return 0
	meta["enchant_levels"] = {}
	meta["enchant_spent"] = {}
	if refund > 0:
		meta["star_cores"] = get_star_cores() + refund
	save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return refund


func arm_imitation_seal() -> bool:
	if bool(meta.get("imitation_seal_armed", false)):
		return false
	if not spend_star_cores(IMITATION_SEAL_COST):
		return false
	meta["imitation_seal_armed"] = true
	save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return true


func is_imitation_seal_armed() -> bool:
	return bool(meta.get("imitation_seal_armed", false))


func record_zero_rank_inspect() -> int:
	var count: int = int(meta.get("zero_rank_inspect_count", 0)) + 1
	meta["zero_rank_inspect_count"] = count
	save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return count


func get_zero_rank_inspect_count() -> int:
	return int(meta.get("zero_rank_inspect_count", 0))


func start_new_run(
	region_id: StringName, difficulty_id: StringName, explicit_seed: int = -1
) -> int:
	BalanceSync.ensure_core_synced()
	var reg_check: RegionData = ContentRegistry.get_region(region_id)
	if reg_check != null and not is_region_unlocked(reg_check):
		region_id = &"wisteria_shallows"
	var seed_value: int = explicit_seed
	if seed_value < 0:
		var env_seed: String = OS.get_environment("DEVLOG_SEED").strip_edges()
		if env_seed.is_valid_int():
			seed_value = absi(env_seed.to_int())
		else:
			var time_seed: int = int(Time.get_unix_time_from_system())
			seed_value = abs((time_seed * 1103515245 + 12345) & 0x7fffffff)
	_run_rng = RandomNumberGenerator.new()
	_run_rng.seed = seed_value

	var seal_consumed: bool = bool(meta.get("imitation_seal_armed", false))
	if seal_consumed:
		meta["imitation_seal_armed"] = false
		save_meta_profile()

	var active_cid: StringName = get_active_character_id()
	var selected_aid: StringName = get_selected_assist_id()
	if selected_aid == active_cid:
		meta["selected_assist_id"] = ""
		selected_aid = &""
	var norm_diff: StringName = normalize_difficulty_id(difficulty_id)
	var meta_pressure_mult: float = (
		compute_eternal_meta_pressure_mult() if norm_diff == &"eternal" else 1.0
	)

	run = {
		"active": true,
		"night_number": get_upcoming_night_number(),
		"region_id": String(region_id),
		"difficulty_id": String(norm_diff),
		"character_id": String(active_cid),
		"assist_id": String(selected_aid),
		"forecast_id": str(meta.get("tonight_forecast_id", "calm_ebbtide")),
		"is_daily_seed": false,
		"daily_seed_date": "",
		"run_seed": seed_value,
		"remaining_time": RUN_BASE_DURATION_SEC,
		"beyond_midnight": false,
		"midnight_elapsed": 0.0,
		"midnight_cycle": 0,
		"completed_midnight_cycles": 0,
		"kills": 0,
		"level": 1,
		"stardust": 0,
		"collected_star_cores": 0,
		"collected_keys": [],
		"imitation_seal_active": seal_consumed,
		"revive_disabled": false,
		"meta_pressure_mult": meta_pressure_mult,
		"lamps_lit": 0,
		"elites_killed": 0,
		"awakenings": 0,
		"salvage_count": 0,
		"potions_used": 0,
		"miniboss_kill_sec": -1.0,
		"kills_by_tag": {},
		"encounter_triggered": false,
	}
	EventBus.run_started.emit(region_id, norm_diff, seed_value)
	return seed_value


func create_sub_rng(salt: StringName) -> RandomNumberGenerator:
	var sub := RandomNumberGenerator.new()
	var base_seed: int = int(run.get("run_seed", 1))
	sub.seed = hash(str(base_seed) + ":" + String(salt))
	return sub


func get_run_rng() -> RandomNumberGenerator:
	return _run_rng


func end_current_run(outcome: StringName) -> Dictionary:
	var earned_cores: int = int(run.get("collected_star_cores", 0))
	var beyond_midnight: bool = bool(run.get("beyond_midnight", false))
	var has_imitation: bool = bool(run.get("imitation_seal_active", false))
	var kept_cores: int = earned_cores
	var kept_keys: Array = (run.get("collected_keys", []) as Array).duplicate()

	if outcome == &"defeat" and beyond_midnight:
		if has_imitation:
			kept_cores = int(
				round(float(earned_cores) * DraftEconomyBalance.MIDNIGHT_DEFEAT_SEAL_KEEP_CORES_RATIO)
			)
			if kept_keys.size() > 1:
				kept_keys = [kept_keys[0]]
		else:
			kept_cores = int(
				round(float(earned_cores) * DraftEconomyBalance.MIDNIGHT_DEFEAT_KEEP_CORES_RATIO)
			)
			kept_keys.clear()

	var pact_mods: Dictionary = EndgameDirector.get_active_pact_modifiers()
	var pact_heat: int = int(pact_mods.get("heat", 0))
	if pact_heat > 0 and kept_cores > 0:
		kept_cores = int(round(float(kept_cores) * float(pact_mods.get("core_reward_mult", 1.0))))
	if outcome == &"victory" or outcome == &"extracted":
		meta["max_heat_cleared"] = maxi(int(meta.get("max_heat_cleared", 0)), pact_heat)

	add_star_cores(kept_cores)
	var finished_night: int = maxi(get_upcoming_night_number(), int(run.get("night_number", 1)))
	meta["night_count"] = maxi(int(meta.get("night_count", 0)), finished_night)
	meta["total_kills"] = int(meta.get("total_kills", 0)) + int(run.get("kills", 0))
	meta["total_cores_brought"] = int(meta.get("total_cores_brought", 0)) + maxi(0, kept_cores)
	var pre_midnight_sec: float = maxf(
		0.0, RUN_BASE_DURATION_SEC - float(run.get("remaining_time", RUN_BASE_DURATION_SEC))
	)
	var survival_sec: float = pre_midnight_sec + maxf(0.0, float(run.get("midnight_elapsed", 0.0)))
	meta["best_survival_sec"] = maxf(float(meta.get("best_survival_sec", 0.0)), survival_sec)
	var completed_cycles: int = maxi(0, int(run.get("completed_midnight_cycles", 0)))
	if outcome == &"extracted" and beyond_midnight:
		completed_cycles = maxi(completed_cycles, int(run.get("midnight_cycle", 1)))
		meta["midnight_extractions"] = int(meta.get("midnight_extractions", 0)) + 1
		ExpeditionDirector.grant_quest_token(&"token_halted_second")
		EndgameDirector.unlock_ace_seal(&"a08_midnight_pact")
	meta["best_midnight_cycle"] = maxi(int(meta.get("best_midnight_cycle", 0)), completed_cycles)
	meta["total_awakenings"] = int(meta.get("total_awakenings", 0)) + maxi(
		0, int(run.get("awakenings", 0))
	)
	if int(run.get("lamps_lit", 0)) >= 3 and int(run.get("elites_killed", 0)) >= 1:
		meta["ever_lamps3_and_elite"] = true
	if not kept_keys.is_empty():
		for k: Variant in kept_keys:
			var k_str: String = str(k)
			if k_str.begins_with("ember_"):
				EndgameDirector.grant_primordial_ember(StringName(k_str))
			elif k_str.begins_with("relic_"):
				EndgameDirector.grant_hidden_relic(StringName(k_str))
			else:
				var embers: Array = (meta.get("primal_embers", []) as Array).duplicate()
				if not embers.has(k_str):
					embers.append(k_str)
					meta["primal_embers"] = embers
	check_and_promote_rank()
	evaluate_character_unlocks()
	last_run_outcome = outcome
	ExpeditionDirector.advance_world_mechanisms_on_night_end()

	# Wave 1 end-of-run progression: Companion Bond XP, Daily Bounties, Daily Seed & Next Forecast
	var bond_eligible: bool = (
		outcome == &"victory" or outcome == &"extracted" or survival_sec >= 300.0
	)
	if bond_eligible:
		var lead_cid: StringName = StringName(str(run.get("character_id", "")))
		var assist_cid: StringName = StringName(str(run.get("assist_id", "")))
		if lead_cid != &"":
			AssistDirector.add_bond_xp(lead_cid, AssistDirector.RUN_COMPLETE_BOND_XP, false)
		if assist_cid != &"" and assist_cid != lead_cid:
			AssistDirector.add_bond_xp(assist_cid, AssistDirector.RUN_COMPLETE_BOND_XP, false)

	var bounty_summary: Dictionary = {
		"outcome": String(outcome),
		"kills": int(run.get("kills", 0)),
		"lamps_lit": int(run.get("lamps_lit", 0)),
		"salvage_count": int(run.get("salvage_count", 0)),
		"potions_used": int(run.get("potions_used", 0)),
		"miniboss_kill_sec": float(run.get("miniboss_kill_sec", -1.0)),
		"survival_sec": survival_sec,
		"beyond_midnight": beyond_midnight,
	}
	var completed_bounties: Array[Dictionary] = FactionDirector.evaluate_run_bounties(bounty_summary)
	if bool(run.get("is_daily_seed", false)):
		var d_key: String = str(run.get("daily_seed_date", ""))
		var d_score: int = int(run.get("kills", 0)) * 2 + kept_cores * 5 + int(survival_sec)
		FactionDirector.record_daily_seed_finish(
			d_key, d_score, outcome == &"victory" or outcome == &"extracted"
		)
	ForecastDirector.advance_tonight_forecast(false)
	FactionDirector.refresh_daily_bounties(true)

	StoryDirector.emit_event(&"night_ended", {"outcome": String(outcome)})
	EndgameDirector.evaluate_medals()
	meta["spire_pressure_stage"] = EndgameDirector.get_main_core_crisis_stage()
	save_meta_profile()

	var result: Dictionary = {
		"outcome": String(outcome),
		"night_number": finished_night,
		"region_id": str(run.get("region_id", "")),
		"difficulty_id": str(run.get("difficulty_id", "")),
		"beyond_midnight": beyond_midnight,
		"midnight_cycle": int(run.get("midnight_cycle", 0)),
		"completed_midnight_cycles": completed_cycles,
		"kills": int(run.get("kills", 0)),
		"earned_cores": earned_cores,
		"kept_cores": kept_cores,
		"kept_keys": kept_keys,
		"completed_bounties": completed_bounties.size(),
	}
	run = _create_empty_run()
	EventBus.run_ended.emit(result)
	return result


func _create_default_meta() -> Dictionary:
	return {
		"player_name": PLAYER_NAME_DEFAULT,
		"star_cores": DraftEconomyBalance.STARTING_META_STAR_CORES,
		"bounty_rank": 10,
		"night_count": 0,
		"unlocked_characters": ["yao"],
		"active_character_id": "yao",
		"selected_region_id": "wisteria_shallows",
		"selected_difficulty_id": "glimmer",
		"enchant_levels": {},
		"enchant_spent": {},
		"migration_notice": "",
		"unlocked_endings": [],
		"zero_rank_inspect_count": 0,
		"imitation_seal_armed": false,
		"post_ending_a": false,
		"total_kills": 0,
		"total_cores_brought": 0,
		"best_survival_sec": 0.0,
		"best_midnight_cycle": 0,
		"total_awakenings": 0,
		"ever_lamps3_and_elite": false,
		"haishi_defeated": false,
		"region_clears": {},
		"dummy_hits": 0,
		"dummy_hat_unlocked": false,
		"relics_found": [],
		"primal_embers": [],
		"story_act": 0,
		"story_flags": [],
		"spire_pressure_stage": 1,
		"active_rank_quest": {
			"quest_id": "rank_10_to_9",
			"accepted": false,
			"kill_progress": {},
			"token_acquired": false,
		},
		"unlocked_easter_eggs": [],
		"materials": {},
		"adventure_items": ["old_compass"],
		"potion_inventory": {},
		"equipped_potions": [],
		"active_night_pacts": [],
		"companion_oaths": [],
		"tide_scale_returns": [],
		"unlocked_aces": [],
		"unlocked_medals": [],
		"vault_archives": [],
		"midnight_extractions": 0,
		"max_heat_cleared": 0,
		"intro_chronicle_seen": false,
		"total_runs": 0,
		"ending_c_choice": "",
		"endless_midnight_unlocked": false,
		"zero_trial_unlocked": false,
		"world_mechanisms": {
			"g1_1_north_lamp_gate": "locked",
		},
		"map_fog_explored": {
			"wisteria_shallows": "",
		},
		"active_objective_id": "act0_light_first_lamp",
		"story_blackboard": {},
		"mod_custom_data": {},
		# Save v6 Overhaul V2.1 schema keys
		"save_version": 6,
		"last_hub_id": "h1_starfall_tavern",
		"last_hub_spawn_tag": "",
		"visited_harbor_zones": ["Z1"],
		"harbor_hooks_seen": [],
		"cold_open_completed": false,
		"archived_branch_routes": [],
		"companion_bonds": {},
		"selected_assist_id": "",
		"faction_rep": {
			"starfall": 10,
			"council": 0,
			"old_schools": 0,
			"expedition_kin": 0,
			"harbor_guild": 0,
			"black_market": 0,
		},
		"faction_donated_night": {},
		"faction_perks_purchased": [],
		"tonight_forecast_id": "calm_ebbtide",
		"last_forecast_risk": 0,
		"banned_upgrade_ids": [],
		"daily_bounties": {"night": 0, "slots": []},
		"daily_seed_records": {},
		"outpost_levels": {
			"h6_wisteria_lighthouse": 0,
			"h7_driftwood_flotilla": 0,
			"h8_starwatch_spire": 0,
		},
		"unlocked_branch_routes": [],
		"minivaults_cleared": [],
		"world_memory": {
			"salvaged_npc_ids": [],
			"region_elite_heat": {},
			"rival_wins": 0,
			"rival_losses": 0,
		},
	}


func _merge_with_default_meta(loaded: Dictionary) -> Dictionary:
	var merged: Dictionary = _create_default_meta()
	for key: Variant in loaded.keys():
		if merged.has(key):
			if (
				typeof(merged[key]) == TYPE_DICTIONARY
				and typeof(loaded[key]) == TYPE_DICTIONARY
				and (
					String(key) == "faction_rep"
					or String(key) == "outpost_levels"
					or String(key) == "world_memory"
				)
			):
				var base_dict: Dictionary = (merged[key] as Dictionary).duplicate(true)
				for sub_k: Variant in (loaded[key] as Dictionary).keys():
					base_dict[sub_k] = (loaded[key] as Dictionary)[sub_k]
				merged[key] = base_dict
			else:
				merged[key] = loaded[key]
	merged["save_version"] = 6
	# Experienced profiles (night_count > 0 or total_runs > 0) must never loop back into Opening CG or Cold Open
	if int(merged.get("night_count", 0)) > 0 or int(merged.get("total_runs", 0)) > 0:
		merged["intro_chronicle_seen"] = true
		merged["cold_open_completed"] = true
	_refund_and_strip_removed_enchants(merged)
	_normalize_legacy_relic_ids(merged)
	return merged


func _normalize_legacy_relic_ids(target_meta: Dictionary) -> void:
	var raw_var: Variant = target_meta.get("relics_found", [])
	if typeof(raw_var) != TYPE_ARRAY:
		return
	var normalized: Array = []
	for item: Variant in (raw_var as Array):
		var key: String = str(item)
		if key == "scratched_emblem":
			key = "relic_scratched_emblem"
		if not normalized.has(key):
			normalized.append(key)
	target_meta["relics_found"] = normalized


func _refund_and_strip_removed_enchants(target_meta: Dictionary) -> void:
	var levels_var: Variant = target_meta.get("enchant_levels", {})
	var spent_var: Variant = target_meta.get("enchant_spent", {})
	var levels: Dictionary = (
		(levels_var as Dictionary).duplicate() if typeof(levels_var) == TYPE_DICTIONARY else {}
	)
	var spent: Dictionary = (
		(spent_var as Dictionary).duplicate() if typeof(spent_var) == TYPE_DICTIONARY else {}
	)
	var all_keys: Dictionary = {}
	for k: Variant in levels.keys():
		all_keys[str(k)] = true
	for k: Variant in spent.keys():
		all_keys[str(k)] = true
	var refund: int = 0
	for key_var: Variant in all_keys.keys():
		var node_id: String = str(key_var)
		if DraftEconomyBalance.META_ENCHANTS.has(node_id) and node_id != "imitation_seal":
			continue
		if is_modded_session() and not ContentRegistry.get_meta_upgrade(StringName(node_id)).is_empty():
			continue
		var recorded_spent: int = maxi(0, int(spent.get(node_id, 0)))
		if recorded_spent <= 0 and levels.has(node_id) and LEGACY_REMOVED_ENCHANT_COSTS.has(node_id):
			var ladder: Array = LEGACY_REMOVED_ENCHANT_COSTS[node_id] as Array
			var lvl: int = clampi(int(levels.get(node_id, 0)), 0, ladder.size())
			for idx: int in range(lvl):
				recorded_spent += int(ladder[idx])
		refund += recorded_spent
		levels.erase(node_id)
		spent.erase(node_id)
	target_meta["enchant_levels"] = levels
	target_meta["enchant_spent"] = spent
	if refund > 0:
		target_meta["star_cores"] = int(target_meta.get("star_cores", 0)) + refund


func _create_empty_run() -> Dictionary:
	return {
		"active": false,
		"night_number": 1,
		"region_id": "",
		"difficulty_id": "",
		"character_id": "yao",
		"assist_id": "",
		"forecast_id": "calm_ebbtide",
		"is_daily_seed": false,
		"daily_seed_date": "",
		"run_seed": 0,
		"remaining_time": RUN_BASE_DURATION_SEC,
		"beyond_midnight": false,
		"midnight_elapsed": 0.0,
		"midnight_cycle": 0,
		"completed_midnight_cycles": 0,
		"kills": 0,
		"level": 1,
		"stardust": 0,
		"collected_star_cores": 0,
		"collected_keys": [],
		"imitation_seal_active": false,
		"revive_disabled": false,
		"meta_pressure_mult": 1.0,
		"lamps_lit": 0,
		"elites_killed": 0,
		"awakenings": 0,
		"salvage_count": 0,
		"potions_used": 0,
		"miniboss_kill_sec": -1.0,
		"kills_by_tag": {},
		"encounter_triggered": false,
	}
