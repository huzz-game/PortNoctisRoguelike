class_name StoryChronicleOverlay
extends Control
## Full-screen animated 16-bit pixel cinema player for Port Noctis story milestones:
## - `"intro_chronicle"`: 5-act animated opening CG with bespoke 1280x720 storyboard plates,
##   dual-buffer dissolve transitions, per-act Ken Burns camera choreography, focal starlight
##   glows, live CPUParticles2D atmosphere, impact flashes, and 4-color cinematic subtitles.
## - `"ending_a"`, `"ending_b"`, `"ending_c"`: Milestone story epilogues & Ending C dual choice.

signal chronicle_finished(sequence_id: StringName, choice_id: StringName)

const CG_ACT1_SOL_ARC: Texture2D = preload("res://ui/story/assets/cg_intro_01_sol_arc.png")
const CG_ACT2A_SHATTER: Texture2D = preload("res://ui/story/assets/cg_intro_02a_daystar_shatter.png")
const CG_ACT2_STARFALL: Texture2D = preload("res://ui/story/assets/cg_intro_02_starfall.png")
const CG_ACT3_OLD_ANCHOR: Texture2D = preload("res://ui/story/assets/cg_intro_03_old_anchor_forge.png")
const CG_ACT4_EXPEDITION: Texture2D = preload("res://ui/story/assets/cg_intro_03_expedition.png")
const CG_ACT5_TRAITOR: Texture2D = preload("res://ui/story/assets/cg_intro_04_traitor_night.png")
const CG_ACT6_RECALL: Texture2D = preload("res://ui/story/assets/cg_intro_06_2345_recall.png")
const CG_ACT7A_COMPASS: Texture2D = preload("res://ui/story/assets/cg_intro_07a_compass_pickup.png")
const CG_ACT7B_GATE_CLOSED: Texture2D = preload("res://ui/story/assets/cg_intro_07b_gate_closed.png")
const CG_ACT7_DEPART: Texture2D = preload("res://ui/story/assets/cg_intro_05_2345_depart.png")

const TEX_HARBOR_COVER: Texture2D = preload(
	"res://ui/menus/main_menu/assets/title_harbor_bg_1280x720.png"
)
const TEX_VISTA_CRATER: Texture2D = preload(
	"res://ui/theme/textures/ui_region_sol_crater_192x96.png"
)
const PORTRAIT_YAO: Texture2D = preload("res://assets/portraits/portrait_yao_128x128.png")
const PORTRAIT_ANCHOR: Texture2D = preload("res://assets/portraits/portrait_old_anchor_128x128.png")
const PORTRAIT_LIN_QI: Texture2D = preload("res://assets/portraits/portrait_lin_qi_128x128.png")
const HOLD_SKIP_DURATION: float = 1.5

var _sequence_id: StringName = &""
var _slides: Array[Dictionary] = []
var _slide_idx: int = 0
var _selected_choice: StringName = &""
var _auto_timer: float = 0.0
var _act_duration: float = 0.0
var _act_elapsed: float = 0.0
var _awaiting_choice: bool = false
var _allow_quick_skip: bool = false
var _hold_skip_sec: float = 0.0
var _storybook_mode: bool = false
var _shake_remaining: float = 0.0
var _shake_strength: float = 0.0
var _glow_base_color: Color = Color(1.0, 0.88, 0.52, 0.34)
var _cam_tween: Tween = null
var _fade_tween: Tween = null
var _flash_tween: Tween = null
var _sub_tween: Tween = null
var _rng := RandomNumberGenerator.new()

@onready var _slide_prev: TextureRect = $CinemaViewport/SlideImagePrev
@onready var _slide_curr: TextureRect = $CinemaViewport/SlideImageCurr
@onready var _glow_overlay: TextureRect = $CinemaViewport/CinemaGlowOverlay
@onready var _particles: CPUParticles2D = $CinemaViewport/CinemaParticles
@onready var _impact_flash: ColorRect = $CinemaViewport/ImpactFlash
@onready var _top_letterbox: PanelContainer = $TopLetterbox
@onready var _chapter_badge: Label = $TopLetterbox/TopMargin/TopRow/ChapterBadge
@onready var _title_label: Label = $TopLetterbox/TopMargin/TopRow/TitleLabel
@onready var _progress_label: Label = $TopLetterbox/TopMargin/TopRow/ProgressLabel
@onready var _skip_btn: Button = $SkipBtn
@onready var _progress_bg: ColorRect = $ActProgressBg
@onready var _progress_fill: ColorRect = $ActProgressBg/ActProgressFill
@onready var _cinema_sub_bar: PanelContainer = $CinemaSubBar
@onready var _cinema_sub_rich: RichTextLabel = $CinemaSubBar/CinemaSubRich
@onready var _hold_skip_box: PanelContainer = $HoldSkipBox
@onready var _hold_skip_bg: ColorRect = $HoldSkipBox/VBox/HoldBarBg
@onready var _hold_skip_fill: ColorRect = $HoldSkipBox/VBox/HoldBarBg/HoldSkipFill
@onready var _bottom_letterbox: PanelContainer = $BottomLetterbox
@onready var _portrait_frame: PanelContainer = $BottomLetterbox/BotMargin/BotHBox/PortraitFrame
@onready var _portrait: TextureRect = $BottomLetterbox/BotMargin/BotHBox/PortraitFrame/Portrait
@onready var _narration_rich: RichTextLabel = $BottomLetterbox/BotMargin/BotHBox/SubCol/NarrationRich
@onready var _choice_row: HBoxContainer = $BottomLetterbox/BotMargin/BotHBox/SubCol/ChoiceRow
@onready var _choice_a_btn: Button = $BottomLetterbox/BotMargin/BotHBox/SubCol/ChoiceRow/ChoiceABtn
@onready var _choice_b_btn: Button = $BottomLetterbox/BotMargin/BotHBox/SubCol/ChoiceRow/ChoiceBBtn
@onready var _next_btn: Button = $BottomLetterbox/BotMargin/BotHBox/NextBtn


func _ready() -> void:
	_rng.seed = 0x504E4347
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene != self:
		visible = false


func _input(event: InputEvent) -> void:
	if not visible or _awaiting_choice:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _allow_quick_skip:
			skip_sequence()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("flare"):
		get_viewport().set_input_as_handled()
		if _allow_quick_skip or _act_elapsed >= 0.85:
			advance_slide()
	elif _storybook_mode and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _skip_btn != null and _skip_btn.visible and _skip_btn.get_global_rect().has_point(mb.position):
				return
			if _allow_quick_skip or _act_elapsed >= 0.85:
				get_viewport().set_input_as_handled()
				advance_slide()


func _process(delta: float) -> void:
	if not visible:
		return
	_act_elapsed += delta

	# First-time Opening CG anti-misclick: hold ESC for 1.5s to skip cleanly
	if not _awaiting_choice and not _allow_quick_skip:
		var holding_esc: bool = Input.is_action_pressed("pause") or Input.is_action_pressed("ui_cancel")
		if holding_esc:
			_hold_skip_sec += delta
			set_hold_skip_preview_ratio(_hold_skip_sec / HOLD_SKIP_DURATION)
			if _hold_skip_sec >= HOLD_SKIP_DURATION:
				_hold_skip_sec = 0.0
				set_hold_skip_preview_ratio(0.0)
				skip_sequence()
				return
		elif _hold_skip_sec > 0.0:
			_hold_skip_sec = maxf(0.0, _hold_skip_sec - delta * 3.5)
			set_hold_skip_preview_ratio(_hold_skip_sec / HOLD_SKIP_DURATION)

	if _slides.is_empty():
		return

	if not _storybook_mode:
		# Breathing focal starlight glow & shake (endings only)
		if _glow_overlay != null and _glow_overlay.visible:
			var breath: float = 0.78 + 0.22 * sin(_act_elapsed * 2.8)
			_glow_overlay.modulate = Color(
				_glow_base_color.r,
				_glow_base_color.g,
				_glow_base_color.b,
				_glow_base_color.a * breath
			)
		if _shake_remaining > 0.0 and _slide_curr != null:
			_shake_remaining = maxf(0.0, _shake_remaining - delta)
			var mag: float = _shake_strength * (_shake_remaining / 0.55)
			_slide_curr.pivot_offset = (size * 0.5) + Vector2(
				_rng.randf_range(-mag, mag),
				_rng.randf_range(-mag, mag)
			)
		elif _slide_curr != null:
			_slide_curr.pivot_offset = size * 0.5
		if _progress_bg != null and _progress_fill != null:
			if _act_duration > 0.05 and not _awaiting_choice:
				var frac: float = clampf(_act_elapsed / _act_duration, 0.0, 1.0)
				_progress_bg.visible = true
				_progress_fill.size.x = roundf(_progress_bg.size.x * frac)
			else:
				_progress_bg.visible = false

	if _awaiting_choice:
		return
	if _auto_timer > 0.0:
		_auto_timer -= delta
		if _auto_timer <= 0.0:
			advance_slide()


func is_storybook_cinema_mode() -> bool:
	return _storybook_mode


func play_sequence(sequence_id: StringName, allow_quick_skip: bool = false) -> void:
	_sequence_id = sequence_id
	_storybook_mode = (sequence_id == &"intro_chronicle")
	_allow_quick_skip = allow_quick_skip or (sequence_id != &"intro_chronicle")
	_hold_skip_sec = 0.0
	_act_elapsed = 0.0
	set_hold_skip_preview_ratio(0.0)
	_selected_choice = &""
	_slide_idx = 0
	_awaiting_choice = false
	_slides = _build_slides(sequence_id)
	visible = true

	if _storybook_mode:
		if _top_letterbox != null:
			_top_letterbox.visible = false
		if _progress_bg != null:
			_progress_bg.visible = false
		if _bottom_letterbox != null:
			_bottom_letterbox.visible = false
		if _glow_overlay != null:
			_glow_overlay.visible = false
		if _particles != null:
			_particles.visible = false
		if _impact_flash != null:
			_impact_flash.visible = false
		if _cinema_sub_bar != null:
			_cinema_sub_bar.visible = true
	else:
		if _cinema_sub_bar != null:
			_cinema_sub_bar.visible = false
		if _top_letterbox != null:
			_top_letterbox.visible = true
		if _bottom_letterbox != null:
			_bottom_letterbox.visible = true
		if _particles != null:
			_particles.visible = true

	if _slide_curr != null:
		_slide_curr.visible = true
	if _slide_prev != null:
		_slide_prev.visible = false
	_render_current_slide(false)


func is_quick_skip_allowed() -> bool:
	return _allow_quick_skip


func set_hold_skip_preview_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if _hold_skip_box == null:
		return
	if clamped <= 0.01:
		_hold_skip_box.visible = false
		if _hold_skip_fill != null:
			_hold_skip_fill.size.x = 0.0
		return
	_hold_skip_box.visible = true
	_hold_skip_box.modulate.a = clampf(clamped * 3.2, 0.45, 1.0)
	if _hold_skip_bg != null and _hold_skip_fill != null:
		var bar_w: float = _hold_skip_bg.size.x if _hold_skip_bg.size.x > 1.0 else 164.0
		_hold_skip_fill.size.x = roundf(bar_w * clamped)


func get_sequence_id() -> StringName:
	return _sequence_id


func get_current_slide_index() -> int:
	return _slide_idx


func get_slide_count() -> int:
	return _slides.size()


func is_awaiting_choice() -> bool:
	return _awaiting_choice


func advance_slide() -> void:
	if not visible or _awaiting_choice:
		return
	if _slide_idx + 1 < _slides.size():
		_slide_idx += 1
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
		_render_current_slide(true)
	else:
		_complete_sequence()


func choose_ending_c_option(choice_id: StringName) -> void:
	if not visible or not _awaiting_choice:
		return
	_selected_choice = choice_id
	_awaiting_choice = false
	AudioManager.play_sfx_named("beacon_bell", "SFX_UI", 0.02, -3.0)
	if choice_id == &"hold_light":
		_slides.append({
			"chapter": "隐藏结局 C · 代师执光",
			"title": "换班",
			"text": "阿曜以旧罗盘与怀表为引留在 23:59，替师父守住主核的微弱平衡；剥离主枢星核、重归凡人的林栖推开落星酒馆木门，对着北门悬崖远远站了很久。悬赏碑 #0 栏位上，刻着『林栖 & 落星小队』。",
			"image": TEX_HARBOR_COVER,
			"tint": Color(1.0, 0.90, 0.72, 1.0),
			"portrait": PORTRAIT_YAO,
			"duration": 0.0,
		})
	else:
		_slides.append({
			"chapter": "隐藏结局 C · 粉碎怀表",
			"title": "表针走起来了",
			"text": "怀表在崖风里摔碎。旧星盘的免死庇护熄了，主核也不再恒温——港口重新有了黑夜、衰老与失手，深海残锁仍在暗处滴答作响。师徒俩没回头，与同伴并肩下崖。悬赏碑 #0 栏位上，刻着『林栖 & 落星小队』。",
			"image": TEX_HARBOR_COVER,
			"tint": Color(1.0, 0.96, 0.80, 1.0),
			"portrait": PORTRAIT_LIN_QI,
			"duration": 0.0,
		})
	_slide_idx = _slides.size() - 1
	_render_current_slide(true)


func skip_sequence() -> void:
	if not visible or _awaiting_choice:
		return
	if _sequence_id == &"ending_c" and _selected_choice == &"":
		_selected_choice = &"shatter_watch"
	_complete_sequence()


func _kill_cinema_tweens() -> void:
	for tw: Tween in [_cam_tween, _fade_tween, _flash_tween, _sub_tween]:
		if tw != null and tw.is_valid():
			tw.kill()


func _complete_sequence() -> void:
	_kill_cinema_tweens()
	_storybook_mode = false
	if _cinema_sub_bar != null:
		_cinema_sub_bar.visible = false
	_hold_skip_sec = 0.0
	set_hold_skip_preview_ratio(0.0)
	visible = false
	match _sequence_id:
		&"intro_chronicle":
			GameState.meta["intro_chronicle_seen"] = true
			GameState.save_meta_profile()
		&"ending_a":
			EndgameDirector.trigger_ending_a()
		&"ending_b":
			EndgameDirector.complete_ending_b()
		&"ending_c":
			var cid: StringName = _selected_choice if _selected_choice != &"" else &"shatter_watch"
			EndgameDirector.complete_ending_c(cid)
	chronicle_finished.emit(_sequence_id, _selected_choice)


func _render_current_slide(use_crossfade: bool = true) -> void:
	if _slide_idx < 0 or _slide_idx >= _slides.size():
		return
	_kill_cinema_tweens()
	var sl: Dictionary = _slides[_slide_idx]
	_act_elapsed = 0.0
	_act_duration = float(sl.get("duration", 0.0))
	_auto_timer = _act_duration

	_chapter_badge.text = str(sl.get("chapter", ""))
	_title_label.text = str(sl.get("title", ""))
	_progress_label.text = "%d / %d" % [_slide_idx + 1, _slides.size()]

	var raw_text: String = str(sl.get("text", ""))
	var formatted: String = DialogueTextFormatter.format_bbcode(raw_text)
	if _storybook_mode:
		if _cinema_sub_rich != null:
			_cinema_sub_rich.text = "[center]%s[/center]" % formatted
			_cinema_sub_rich.modulate.a = 0.0
			_sub_tween = create_tween()
			_sub_tween.set_ignore_time_scale(true)
			_sub_tween.tween_property(_cinema_sub_rich, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		var ptex: Texture2D = sl.get("portrait") as Texture2D
		_portrait_frame.visible = (ptex != null)
		if ptex != null:
			_portrait.texture = ptex
			_narration_rich.text = formatted
		else:
			_narration_rich.text = "[center]%s[/center]" % formatted

	# Clean dual-buffer cross-dissolve between unified 16-bit storybook plates
	var next_tex: Texture2D = sl.get("image", TEX_HARBOR_COVER) as Texture2D
	var next_tint: Color = sl.get("tint", Color.WHITE) as Color
	if use_crossfade and _slide_prev != null and _slide_curr.texture != null:
		_slide_prev.texture = _slide_curr.texture
		_slide_prev.scale = _slide_curr.scale
		_slide_prev.position = _slide_curr.position
		_slide_prev.pivot_offset = _slide_curr.pivot_offset
		_slide_prev.modulate = _slide_curr.modulate
		_slide_prev.visible = true
		_slide_curr.texture = next_tex
		_slide_curr.modulate = Color(next_tint.r, next_tint.g, next_tint.b, 0.0)
		_fade_tween = create_tween()
		_fade_tween.set_ignore_time_scale(true)
		_fade_tween.set_parallel(true)
		_fade_tween.tween_property(_slide_curr, "modulate:a", next_tint.a, 0.55).set_trans(Tween.TRANS_SINE)
		_fade_tween.tween_property(_slide_prev, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
		_fade_tween.chain().tween_callback(func() -> void:
			if _slide_prev != null:
				_slide_prev.visible = false
		)
	else:
		if _slide_prev != null:
			_slide_prev.visible = false
		_slide_curr.texture = next_tex
		_slide_curr.modulate = next_tint

	# In pure silent storybook mode, keep each 1280x720 plate crisp 1:1 (ZERO VO narration, subtle SFX beat cues only!)
	if _storybook_mode:
		_slide_curr.scale = Vector2.ONE
		_slide_curr.position = Vector2.ZERO
		_slide_curr.pivot_offset = size * 0.5
		if _glow_overlay != null:
			_glow_overlay.visible = false
		if _particles != null:
			_particles.visible = false
		var flash_sb: Color = sl.get("flash_color", Color(0, 0, 0, 0)) as Color
		if flash_sb.a > 0.01 and _impact_flash != null:
			_impact_flash.visible = true
			_impact_flash.color = flash_sb
			_flash_tween = create_tween()
			_flash_tween.set_ignore_time_scale(true)
			_flash_tween.tween_property(_impact_flash, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_flash_tween.tween_callback(func() -> void:
				if _impact_flash != null:
					_impact_flash.visible = false
			)
		elif _impact_flash != null:
			_impact_flash.visible = false
		_shake_strength = 0.0
		_shake_remaining = 0.0
		var sfx_id: String = str(sl.get("sfx", ""))
		if not sfx_id.is_empty() and DisplayServer.get_name() != "headless":
			AudioManager.play_sfx_named(sfx_id, "SFX_UI", float(sl.get("sfx_pitch", 0.0)), float(sl.get("sfx_db", -4.0)))
		_awaiting_choice = false
		_skip_btn.visible = _allow_quick_skip
		return

	# Endings camera choreography + atmosphere
	var s_from: float = float(sl.get("scale_from", 1.03))
	var s_to: float = float(sl.get("scale_to", 1.12))
	var p_from: Vector2 = sl.get("pan_from", Vector2(0.0, 6.0)) as Vector2
	var p_to: Vector2 = sl.get("pan_to", Vector2(0.0, -8.0)) as Vector2
	var move_dur: float = maxf(5.5, _act_duration + 1.2)
	_slide_curr.pivot_offset = size * 0.5
	_slide_curr.scale = Vector2(s_from, s_from)
	_slide_curr.position = p_from
	_cam_tween = create_tween()
	_cam_tween.set_ignore_time_scale(true)
	_cam_tween.set_parallel(true)
	_cam_tween.tween_property(
		_slide_curr, "scale", Vector2(s_to, s_to), move_dur
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(
		_slide_curr, "position", p_to, move_dur
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_narration_rich.modulate.a = 0.0
	_sub_tween = create_tween()
	_sub_tween.set_ignore_time_scale(true)
	_sub_tween.tween_property(_narration_rich, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)

	_apply_act_atmosphere(sl)

	# Optional dramatic flash + shake on climax acts (Starfall impact / North Gate departure)
	var flash_col: Color = sl.get("flash_color", Color(0, 0, 0, 0)) as Color
	if flash_col.a > 0.01 and _impact_flash != null:
		_impact_flash.visible = true
		_impact_flash.color = flash_col
		_flash_tween = create_tween()
		_flash_tween.set_ignore_time_scale(true)
		_flash_tween.tween_property(_impact_flash, "color:a", 0.0, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_callback(func() -> void:
			if _impact_flash != null:
				_impact_flash.visible = false
		)
	_shake_strength = float(sl.get("shake", 0.0))
	_shake_remaining = 0.55 if _shake_strength > 0.1 else 0.0
	if _shake_strength > 4.0:
		AudioManager.play_sfx_named("beacon_bell", "SFX_UI", -0.08, -4.0)

	# Controls & choices
	var has_choice: bool = bool(sl.get("is_choice", false))
	_awaiting_choice = has_choice
	_choice_row.visible = has_choice
	_next_btn.visible = not has_choice
	_skip_btn.visible = (not has_choice) and _allow_quick_skip
	if has_choice:
		_choice_a_btn.text = str(sl.get("choice_a_label", "代师执光"))
		_choice_b_btn.text = str(sl.get("choice_b_label", "粉碎怀表"))
	else:
		var is_last: bool = (_slide_idx + 1 >= _slides.size())
		if is_last and _sequence_id == &"intro_chronicle":
			_next_btn.text = "推门出港"
		else:
			_next_btn.text = "继续" if not is_last else "启程"


func _apply_act_atmosphere(sl: Dictionary) -> void:
	var vp: Vector2 = size if size.x > 100.0 else Vector2(1280.0, 720.0)
	var glow_uv: Vector2 = sl.get("glow_uv", Vector2(0.5, 0.35)) as Vector2
	var glow_sz: float = float(sl.get("glow_size", 320.0))
	_glow_base_color = sl.get("glow_color", Color(1.0, 0.88, 0.52, 0.30)) as Color
	if _glow_overlay != null:
		_glow_overlay.visible = (_glow_base_color.a > 0.01)
		_glow_overlay.size = Vector2(glow_sz, glow_sz)
		_glow_overlay.position = Vector2(
			vp.x * glow_uv.x - glow_sz * 0.5,
			vp.y * glow_uv.y - glow_sz * 0.5
		)
		_glow_overlay.modulate = _glow_base_color

	if _particles == null:
		return
	_particles.position = vp * 0.5
	_particles.emission_rect_extents = Vector2(vp.x * 0.48, vp.y * 0.36)
	var fx_mode: StringName = sl.get("fx_mode", &"starlight_rise") as StringName
	match fx_mode:
		&"starfall_meteors":
			_particles.direction = Vector2(0.82, 0.56)
			_particles.spread = 14.0
			_particles.gravity = Vector2(45.0, 35.0)
			_particles.initial_velocity_min = 95.0
			_particles.initial_velocity_max = 185.0
			_particles.color = Color(1.0, 0.82, 0.36, 0.86)
		&"sea_mist":
			_particles.direction = Vector2(1.0, -0.12)
			_particles.spread = 22.0
			_particles.gravity = Vector2(8.0, -4.0)
			_particles.initial_velocity_min = 24.0
			_particles.initial_velocity_max = 58.0
			_particles.color = Color(0.56, 0.92, 0.96, 0.58)
		&"hearth_embers":
			_particles.direction = Vector2(0.18, -1.0)
			_particles.spread = 28.0
			_particles.gravity = Vector2(6.0, -18.0)
			_particles.initial_velocity_min = 18.0
			_particles.initial_velocity_max = 46.0
			_particles.color = Color(1.0, 0.72, 0.32, 0.82)
		&"compass_sparks":
			_particles.position = Vector2(vp.x * 0.62, vp.y * 0.50)
			_particles.emission_rect_extents = Vector2(140.0, 120.0)
			_particles.direction = Vector2(-0.75, -0.25)
			_particles.spread = 55.0
			_particles.gravity = Vector2(-12.0, -8.0)
			_particles.initial_velocity_min = 28.0
			_particles.initial_velocity_max = 76.0
			_particles.color = Color(1.0, 0.90, 0.48, 0.88)
		_:
			_particles.direction = Vector2(0.0, -1.0)
			_particles.spread = 32.0
			_particles.gravity = Vector2(0.0, -10.0)
			_particles.initial_velocity_min = 12.0
			_particles.initial_velocity_max = 36.0
			_particles.color = Color(1.0, 0.92, 0.60, 0.72)


func _get_lead_portrait() -> Texture2D:
	var cid: StringName = GameState.get_active_character_id()
	var cdata: CharacterData = ContentRegistry.get_character(cid)
	if cdata != null and cdata.portrait_texture != null:
		return cdata.portrait_texture
	return PORTRAIT_YAO


func _get_lead_name() -> String:
	var cid: StringName = GameState.get_active_character_id()
	match cid:
		&"wuzhong":
			return "雾钟"
		&"shuoxing":
			return "烁星"
		&"aland":
			return "阿兰德"
		&"klo":
			return "克洛"
		&"beryl":
			return "琉璃"
		_:
			return "阿曜"


func _build_slides(sequence_id: StringName) -> Array[Dictionary]:
	var active_cid: StringName = GameState.get_active_character_id()
	var lead_name: String = _get_lead_name()
	var lead_portrait: Texture2D = _get_lead_portrait()
	var is_yao: bool = (active_cid == &"yao")
	var linqi_greet: String = (
		"崖边的风停在 23:59。林栖转过身，打量了阿曜一会儿，轻轻笑了：『长高了。七年前我把钟按停，只想着拖一分钟是一分钟。现在轮到你们了——这港口往哪走，由你定。』"
		if is_yao
		else "崖边的风停在 23:59。林栖先向护送同行的%s微微颔首，再看向阿曜，轻轻笑了：『长高了。七年前我把钟按停，只想着拖一分钟是一分钟。现在轮到你们了——这港口往哪走，由你定。』"
		% lead_name
	)
	var compass_pop: String = (
		"炉前的旧星盘「咔」地裂开红缝，像有什么活物在砖下撞门。阿曜掌心的旧罗盘跟着一震，暗格弹开了。"
		if is_yao
		else "炉前的旧星盘「咔」地裂开红缝，像有什么活物在砖下撞门。%s与众人猛然回头——阿曜掌心的旧罗盘跟着一震，暗格弹开了。"
		% lead_name
	)
	match sequence_id:
		&"intro_chronicle":
			return [
				{
					"text": "三百年前，白昼星照耀东海。",
					"image": CG_ACT1_SOL_ARC,
					"tint": Color.WHITE,
					"duration": 3.4,
				},
				{
					"text": "可一夜之间，白昼星崩裂。",
					"image": CG_ACT2A_SHATTER,
					"tint": Color.WHITE,
					"duration": 3.4,
					"flash_color": Color(1.0, 0.90, 0.58, 0.55),
					"sfx": "beacon_bell",
					"sfx_pitch": -0.10,
					"sfx_db": -3.0,
				},
				{
					"text": "断核坠崖，撑起最后一座无日港。",
					"image": CG_ACT2_STARFALL,
					"tint": Color.WHITE,
					"duration": 3.5,
				},
				{
					"text": "守门人老锚，独守星核炉火。",
					"image": CG_ACT3_OLD_ANCHOR,
					"tint": Color.WHITE,
					"duration": 3.4,
					"sfx": "lamp_lit",
					"sfx_pitch": -0.04,
					"sfx_db": -6.0,
				},
				{
					"text": "十五年前，远征舰队葬身沉舟雾湾。",
					"image": CG_ACT4_EXPEDITION,
					"tint": Color.WHITE,
					"duration": 3.6,
				},
				{
					"text": "七年前，师父埋下旧星盘后失踪了。",
					"image": CG_ACT5_TRAITOR,
					"tint": Color.WHITE,
					"duration": 3.6,
				},
				{
					"text": "每晚 23:45，旧星盘会拉回濒死者。",
					"image": CG_ACT6_RECALL,
					"tint": Color.WHITE,
					"duration": 3.8,
					"flash_color": Color(0.75, 0.96, 1.0, 0.30),
					"sfx": "lamp_lit",
					"sfx_pitch": 0.04,
					"sfx_db": -4.0,
				},
				{
					"text": "今夜，阿曜握起发烫的旧罗盘。",
					"image": CG_ACT7A_COMPASS,
					"tint": Color.WHITE,
					"duration": 3.4,
					"sfx": "lamp_lit",
					"sfx_pitch": 0.08,
					"sfx_db": -5.0,
				},
				{
					"text": "从未独闯黑潮的少年，停在北门前。",
					"image": CG_ACT7B_GATE_CLOSED,
					"tint": Color.WHITE,
					"duration": 3.4,
				},
				{
					"text": "门开了——踏入紫霜浅滩！",
					"image": CG_ACT7_DEPART,
					"tint": Color.WHITE,
					"duration": 3.8,
					"flash_color": Color(1.0, 0.92, 0.64, 0.35),
					"sfx": "beacon_bell",
					"sfx_pitch": 0.02,
					"sfx_db": -4.0,
				},
			]
		&"ending_a":
			return [
				{
					"chapter": "结局 A · 首席之冠",
					"title": "加冕夜",
					"text": "酒馆炸开了锅。议会送来鎏金嘉奖，老锚把『一阶·无日首席』钉上徽记。七年的骂名，好像真洗干净了。",
					"image": TEX_HARBOR_COVER,
					"tint": Color(1.0, 0.92, 0.72, 1.0),
					"portrait": PORTRAIT_ANCHOR,
					"duration": 0.0,
				},
				{
					"chapter": "结局 A · 猩红裂穹",
					"title": "光柱暗了",
					"text": "酒杯还没落下，圣台主核猛地一暗。暖金光柱爬满黑红裂纹，远海深处，一道裂口无声张开。",
					"image": CG_ACT2_STARFALL,
					"tint": Color(1.0, 0.52, 0.56, 1.0),
					"portrait": null,
					"duration": 0.0,
					"shake": 6.0,
				},
				{
					"chapter": "结局 A · 砖下心跳",
					"title": "咚……咚……",
					"text": compass_pop,
					"image": CG_ACT5_TRAITOR,
					"tint": Color(1.0, 0.68, 0.68, 1.0),
					"portrait": PORTRAIT_YAO,
					"duration": 0.0,
				},
				{
					"chapter": "结局 A · 林栖亲笔遗书",
					"title": "囚星、旧部与三枚火种",
					"text": "『阿曜：见字时你该够强了。白昼星从来不是太阳，是压住深海古骸《玄溟》的囚星；潮兽是当年随我守狱的旧部。别以为停手就能活——三百年残锁已到尽头。唯有三枚未染黑的原初火种沉在三域深底，过零点后大潮才会把祭坛冲出水面。』",
					"image": TEX_VISTA_CRATER,
					"tint": Color(0.90, 0.78, 1.0, 1.0),
					"portrait": PORTRAIT_LIN_QI,
					"duration": 0.0,
				},
			]
		&"ending_b":
			return [
				{
					"chapter": "真结局 B · 逆向注火",
					"title": "残日狱卒复明",
					"text": "三枚原初火种落进残锁，《残日狱卒》身上的黑垢寸寸剥落。最后一名副官单膝点地，让开渊口，把残阳战矛横递到落星小队面前。",
					"image": TEX_VISTA_CRATER,
					"tint": Color(1.0, 0.88, 0.68, 1.0),
					"portrait": lead_portrait,
					"duration": 0.0,
				},
				{
					"chapter": "真结局 B · 全员连光",
					"title": "最后一把老火",
					"text": "黑潮从渊底翻上来。钟声、棱光、战戟、表针、炼金火连成一道岸线。老锚低骂一句，一拳砸碎胸口锁了三百年的死誓铭文——最后一把老火，烧穿了黑潮。",
					"image": CG_ACT4_EXPEDITION,
					"tint": Color(1.0, 0.94, 0.76, 1.0),
					"portrait": PORTRAIT_ANCHOR,
					"duration": 0.0,
				},
				{
					"chapter": "真结局 B · 重铸白昼",
					"title": "#0 化星续封",
					"text": "林栖从 23:59 的时缝里走出来，没回头。他托起三枚火种与最后的主核，径直撞进黑云深处。新星亮起，渊口再度合拢。",
					"image": CG_ACT1_SOL_ARC,
					"tint": Color(0.96, 0.88, 1.0, 1.0),
					"portrait": PORTRAIT_LIN_QI,
					"duration": 0.0,
				},
				{
					"chapter": "真结局 B · 紫金晨曦",
					"title": "天亮了",
					"text": "紫金色的天光头一回照进无日港。悬赏碑顶端的锈被擦净了；酒馆暖炉边，老锚靠着椅背，像终于睡沉了。",
					"image": TEX_HARBOR_COVER,
					"tint": Color(1.0, 0.90, 0.96, 1.0),
					"portrait": PORTRAIT_ANCHOR,
					"duration": 0.0,
				},
			]
		&"ending_c":
			return [
				{
					"chapter": "隐藏结局 C · 第零号契约",
					"title": "收鞘合盖",
					"text": "渊口前，落星小队无人拔武器。《残日狱卒》盯住那枚旧罗盘，枪尾一顿，退开半步。阿曜散尽随身星核，「啪」地合上铜盖——星辉栈道在脚下铺开。",
					"image": TEX_VISTA_CRATER,
					"tint": Color(0.88, 0.95, 1.0, 1.0),
					"portrait": lead_portrait,
					"duration": 0.0,
				},
				{
					"chapter": "隐藏结局 C · 23:59 悬崖时缝",
					"title": "七年后",
					"text": linqi_greet,
					"image": TEX_HARBOR_COVER,
					"tint": Color(0.92, 0.96, 1.0, 1.0),
					"portrait": PORTRAIT_LIN_QI,
					"is_choice": true,
					"choice_a_label": "代师执光 · 换班守望",
					"choice_b_label": "粉碎怀表 · 表针重启",
					"duration": 0.0,
				},
			]
		_:
			return []


func _on_next_pressed() -> void:
	advance_slide()


func _on_skip_pressed() -> void:
	skip_sequence()


func _on_choice_a_pressed() -> void:
	choose_ending_c_option(&"hold_light")


func _on_choice_b_pressed() -> void:
	choose_ending_c_option(&"shatter_watch")
