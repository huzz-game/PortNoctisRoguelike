extends Control
## Lightweight Boot Splash for Port Noctis.
## Only warms the 3 lightweight Title-Screen swatches (~50ms) and preloads MainMenu
## so initial game launch reaches the Title Screen in < 1s even on cold shader cache.

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const MIN_DISPLAY_SEC: float = 1.25
const BAR_FILL_PACE_SEC: float = 0.82
const MIN_SKIP_SEC: float = 0.20
const MAX_WAIT_SEC: float = 3.20
const BAR_INNER_WIDTH_PX: float = 232.0

var _elapsed: float = 0.0
var _skip_requested: bool = false
var _is_exiting: bool = false
var _is_main_entry: bool = false
var _displayed_progress: float = 0.0
var _complete_glow: float = 0.0
var _load_progress_buf: Array = []

@onready var _emblem_box: VBoxContainer = $CenterStage/EmblemBox
@onready var _progress_fill: ColorRect = $CenterStage/EmblemBox/ProgressSlot/Fill


func _ready() -> void:
	_is_main_entry = (get_tree().current_scene == self)
	_apply_bar_fill(0.0, 0.0)
	if not _is_main_entry or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	ShaderWarmup.set_paused(false)
	GameState.request_scene_preload(MAIN_MENU_SCENE)
	if _emblem_box != null:
		_emblem_box.modulate.a = 0.0
		var fade_in: Tween = create_tween()
		fade_in.tween_property(
			_emblem_box, "modulate:a", 1.0, 0.28
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if _is_exiting or not _is_main_entry:
		return
	if (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
		or (
			event is InputEventKey
			and (event as InputEventKey).pressed
			and not (event as InputEventKey).echo
		)
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	):
		_skip_requested = true


func _process(delta: float) -> void:
	if _is_exiting or not _is_main_entry:
		return
	var dt: float = minf(delta, 0.05)
	_elapsed += dt
	var warmup_ratio: float = ShaderWarmup.get_group_progress_ratio(&"boot")
	var preload_ready: bool = GameState.is_scene_preload_ready(MAIN_MENU_SCENE)
	var preload_ratio: float = 1.0 if preload_ready else _sample_preload_ratio()
	var real_ratio: float = clampf(warmup_ratio * 0.5 + preload_ratio * 0.5, 0.0, 1.0)
	# Pace visual fill smoothly over BAR_FILL_PACE_SEC so fast SSDs don't flash-skip the brand intro;
	# never exceed actual preload/warmup progress and snap immediately when the user skips.
	var pace_t: float = clampf(_elapsed / BAR_FILL_PACE_SEC, 0.0, 1.0)
	var paced_cap: float = 1.0 if _skip_requested else (1.0 - pow(1.0 - pace_t, 2.2))
	var target_ratio: float = minf(real_ratio, paced_cap)
	var catchup_step: float = maxf(dt * (6.0 if _skip_requested else 3.2), 0.02)
	_displayed_progress = move_toward(_displayed_progress, target_ratio, catchup_step)
	var glow_target: float = 1.0 if _displayed_progress >= 0.995 else 0.0
	_complete_glow = move_toward(_complete_glow, glow_target, dt * 3.4)
	_apply_bar_fill(_displayed_progress, _complete_glow)
	var work_ready: bool = ShaderWarmup.is_group_warmed(&"boot") and preload_ready
	var min_time_met: bool = _elapsed >= (MIN_SKIP_SEC if _skip_requested else MIN_DISPLAY_SEC)
	var timed_out: bool = _elapsed >= MAX_WAIT_SEC
	if (work_ready and min_time_met) or timed_out:
		_begin_enter_main_menu()


func _sample_preload_ratio() -> float:
	_load_progress_buf.clear()
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
		MAIN_MENU_SCENE,
		_load_progress_buf
	)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		return 1.0
	if not _load_progress_buf.is_empty():
		return clampf(float(_load_progress_buf[0]), 0.0, 0.99)
	return 0.0


func _begin_enter_main_menu() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_apply_bar_fill(1.0, 1.0)
	if _emblem_box != null:
		var fade_out: Tween = create_tween()
		fade_out.tween_property(
			_emblem_box, "modulate:a", 0.0, 0.22
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		fade_out.tween_callback(_complete_enter_main_menu)
	else:
		_complete_enter_main_menu()


func _apply_bar_fill(ratio: float, complete_glow: float) -> void:
	if _progress_fill != null:
		_progress_fill.color = Color(
			clampf(ratio, 0.0, 1.0),
			clampf(complete_glow, 0.0, 1.0),
			BAR_INNER_WIDTH_PX / 1000.0,
			1.0
		)


func _complete_enter_main_menu() -> void:
	GameState.pending_screen_reveal = true
	GameState.await_and_change_to_scene(MAIN_MENU_SCENE)
