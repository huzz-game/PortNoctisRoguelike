extends Control
## Clean Title Screen for Port Noctis.
## Retains ONLY the Summit Star-Core spire glow and ambient pixel fireflies; all other cover
## elements remain static.

const TAVERN_SCENE: String = "res://stages/hub/starfall_tavern.tscn"
const RUN_SCENE: String = "res://game/run.tscn"
const TEMP_DISABLE_INTRO_CG_AND_COLD_OPEN: bool = true
const MENU_LABELS: PackedStringArray = ["入潮出发", "星核附魔", "重温序章", "设置", "退出"]
const MENU_LOC_KEYS: PackedStringArray = [
	"UI_MENU_DEPART", "UI_MENU_ENCHANT", "UI_MENU_REPLAY_PROLOGUE", "UI_MENU_OPT_SHORT", "UI_MENU_QUIT_SHORT"
]

var _elapsed: float = 0.0
var _active_index: int = 0
var _cover_variant: StringName = &"default"
var _cat_whisper_timer: float = 0.0
var _zero_click_count: int = 0
var _whisper_timer: float = 0.0
var _is_transitioning: bool = false
var _force_replay_prologue: bool = false

@onready var _harbor_bg: TextureRect = $HarborBg
@onready var _fireflies: CPUParticles2D = $PixelFireflies
@onready var _cat_whisper: Label = $CatWhisper
@onready var _whisper_hint: Label = $WhisperHint
@onready var _depart_btn: Button = $RightColumn/MenuList/DepartButton
@onready var _enchant_btn: Button = $RightColumn/MenuList/EnchantButton
@onready var _replay_prologue_btn: Button = $RightColumn/MenuList/ReplayPrologueButton
@onready var _options_btn: Button = $RightColumn/MenuList/OptionsButton
@onready var _quit_btn: Button = $RightColumn/MenuList/QuitButton
@onready var _options_overlay: OptionsOverlay = $OptionsOverlay
@onready var _story_overlay: StoryChronicleOverlay = $StoryChronicleOverlay
@onready var _transition_fade: ColorRect = $TransitionFade

var _menu_buttons: Array[Button] = []
var _harbor_mat: ShaderMaterial = null


func _ready() -> void:
	_options_overlay.visible = false
	if _story_overlay != null:
		_story_overlay.visible = false
		if not _story_overlay.chronicle_finished.is_connected(_on_story_chronicle_finished):
			_story_overlay.chronicle_finished.connect(_on_story_chronicle_finished)
	_cat_whisper.visible = false
	_whisper_hint.visible = false
	_menu_buttons = [_depart_btn, _enchant_btn, _replay_prologue_btn, _options_btn, _quit_btn]
	_harbor_mat = _harbor_bg.material as ShaderMaterial
	if not Settings.settings_changed.is_connected(_on_settings_changed):
		Settings.settings_changed.connect(_on_settings_changed)
	_refresh_menu_highlight(0)
	FocusLoopHelper.wire_overlay_tree(self, 1, false)
	set_cover_variant(_resolve_cover_variant())
	AudioManager.play_bgm_named("title", -5.0, 0.9)
	if GameState.consume_curtain_controls_reveal():
		GameState.consume_pending_screen_reveal()
		if _transition_fade != null:
			_transition_fade.visible = false
	elif GameState.consume_pending_screen_reveal():
		_play_menu_reveal_fade()
	else:
		if _transition_fade != null:
			_transition_fade.visible = false


func _process(delta: float) -> void:
	_elapsed += delta
	if _harbor_mat != null:
		_harbor_mat.set_shader_parameter("u_time", _elapsed)
	_update_easter_egg_timers(delta)


func set_cover_variant(variant: StringName) -> void:
	_cover_variant = variant
	var mode_id: int = 0
	match _cover_variant:
		&"ending_a":
			mode_id = 1
		&"ending_b":
			mode_id = 2
		&"ending_c_dawn":
			mode_id = 3
		_:
			mode_id = 0
	if _harbor_mat != null:
		_harbor_mat.set_shader_parameter("u_ending_mode", mode_id)


func _update_easter_egg_timers(delta: float) -> void:
	if _cat_whisper_timer > 0.0:
		_cat_whisper_timer = maxf(0.0, _cat_whisper_timer - delta)
		if _cat_whisper_timer <= 0.0:
			_cat_whisper.visible = false
	if _whisper_timer > 0.0:
		_whisper_timer = maxf(0.0, _whisper_timer - delta)
		_whisper_hint.modulate.a = clampf(_whisper_timer / 0.8, 0.0, 1.0)
		if _whisper_timer <= 0.0:
			_whisper_hint.visible = false


func _on_settings_changed() -> void:
	_refresh_menu_highlight(_active_index)


func _refresh_menu_highlight(index: int) -> void:
	_active_index = clampi(index, 0, _menu_buttons.size() - 1)
	for i: int in range(_menu_buttons.size()):
		var btn: Button = _menu_buttons[i]
		var is_active: bool = (i == _active_index)
		var loc_key: String = MENU_LOC_KEYS[i]
		var localized: String = tr(loc_key)
		btn.text = localized if localized != loc_key else MENU_LABELS[i]
		btn.theme_type_variation = (
			&"TitleMenuButtonSelected" if is_active else &"TitleMenuButton"
		)


func _on_menu_item_hovered(index: int) -> void:
	if index != _active_index:
		_refresh_menu_highlight(index)
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.06, -9.0)


func _on_cat_clicked() -> void:
	_cat_whisper_timer = 0.9
	_cat_whisper.visible = true
	AudioManager.play_sfx_named("beacon_bell", "SFX_UI", 0.08, -12.0)


func _on_zero_mark_clicked() -> void:
	_zero_click_count += 1
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.05, -8.0)
	if _zero_click_count >= 5:
		_zero_click_count = 0
		_whisper_hint.text = "「莫取其锁，方见真昼」"
		_whisper_hint.visible = true
		_whisper_hint.modulate.a = 1.0
		_whisper_timer = 4.2
		_fireflies.emitting = true
		AudioManager.play_sfx_named("beacon_bell", "SFX_UI", 0.02, -4.0)


func _resolve_cover_variant() -> StringName:
	if Settings.selected_title_cover != &"default":
		return Settings.selected_title_cover
	var endings: Array = GameState.meta.get("unlocked_endings", []) as Array
	if endings.has("ending_c"):
		return &"ending_c_dawn"
	if endings.has("ending_b"):
		return &"ending_b"
	if bool(GameState.meta.get("post_ending_a", false)) or endings.has("ending_a"):
		return &"ending_a"
	return &"default"


func _on_depart_pressed() -> void:
	_force_replay_prologue = false
	if (
		not TEMP_DISABLE_INTRO_CG_AND_COLD_OPEN
		and _story_overlay != null
		and not bool(GameState.meta.get("intro_chronicle_seen", false))
		and DisplayServer.get_name() != "headless"
	):
		_story_overlay.play_sequence(&"intro_chronicle", false)
		return
	_transition_to_tavern()


func _on_replay_prologue_pressed() -> void:
	if _is_transitioning:
		return
	_force_replay_prologue = true
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -3.0)
	if _story_overlay != null:
		_story_overlay.play_sequence(&"intro_chronicle", true)
	else:
		_transition_to_tavern()


func _on_story_chronicle_finished(_sequence_id: StringName, _choice_id: StringName) -> void:
	_transition_to_tavern()


func _on_enchant_pressed() -> void:
	_force_replay_prologue = false
	GameState.pending_open_forge_in_tavern = true
	_transition_to_tavern()


func _transition_to_tavern() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	AudioManager.play_sfx_named("game_start", "SFX_UI", 0.0, -2.5)
	AudioManager.fade_out_bgm(0.55)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var is_fresh_cold_open: bool = _force_replay_prologue or (
		not TEMP_DISABLE_INTRO_CG_AND_COLD_OPEN
		and int(GameState.meta.get("total_runs", 0)) == 0
		and int(GameState.meta.get("night_count", 0)) == 0
		and not bool(GameState.meta.get("cold_open_completed", false))
		and not GameState.pending_open_forge_in_tavern
	)
	_force_replay_prologue = false
	if is_fresh_cold_open:
		GameState.pending_cold_open_run = true
		GameState.start_new_run(&"wisteria_shallows", &"glimmer")
		GameState.transition_to_scene_adaptive(RUN_SCENE, &"battle", 0.36, 0.38)
		return
	GameState.transition_to_scene_adaptive(TAVERN_SCENE, &"tavern", 0.36, 0.38)


func _play_menu_reveal_fade() -> void:
	if _transition_fade == null:
		return
	_transition_fade.visible = true
	_transition_fade.modulate.a = 1.0
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("mode", GameState.transition_screen_mode)
		tmat.set_shader_parameter("invert_dir", 1.0)
		tmat.set_shader_parameter("progress", 1.0)
		tmat.set_shader_parameter("center_uv", Vector2(0.5, 0.5))
	_run_menu_reveal_after_settle()


func _run_menu_reveal_after_settle() -> void:
	await GameState.await_frames_settled(2, 10, 0.035)
	if not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_method(
		_set_transition_progress, 1.0, 0.0, 0.40
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_hide_transition_fade)


func _set_transition_progress(val: float) -> void:
	if _transition_fade == null:
		return
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("progress", val)


func _hide_transition_fade() -> void:
	if _transition_fade != null:
		_transition_fade.visible = false


func _on_options_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_options_overlay.open_options()


func _on_quit_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.save_meta_profile()
	Settings.save_settings()
	get_tree().quit()
