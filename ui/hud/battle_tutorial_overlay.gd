class_name BattleTutorialOverlay
extends Control
## Zero-text visual-first Battle Tutorial & Movie Subtitle Overlay (Scene-First, zero theme overrides).
## Strictly separates 3 spatial screen zones so nothing overlaps or confuses the eye:
## 1) Top StageProgressPill (below clock): 5 star milestones + 4-char stage tag;
## 2) Bottom Movie Subtitle Strip (above dock): crisp single-line character voiceover (auto-shifts up when needed);
## 3) Pure-Visual Skill/Move Prompts: blinking unpressed WASD keycaps (must light all 4!) & compact icon+keycap HUD callouts.

const PORTRAIT_YAO: Texture2D = preload("res://assets/portraits/portrait_yao_128x128.png")
const PORTRAIT_ANCHOR: Texture2D = preload("res://assets/portraits/portrait_old_anchor_128x128.png")
const ICON_STAR_LEAP: Texture2D = preload("res://ui/theme/textures/ui_icon_star_leap_24x24.png")
const ICON_OVERLOAD: Texture2D = preload("res://ui/theme/textures/ui_sun_lantern_lit_24x24.png")
const ICON_STARDUST: Texture2D = preload("res://entities/pickups/assets/pickup_stardust_16x16.png")

var _radio_remaining: float = 0.0
var _toast_remaining: float = 0.0
var _callout_kind: StringName = &""
var _target_rect: Rect2 = Rect2()
var _anim_sec: float = 0.0
var _last_msec: int = 0
var _wasd_hit: Dictionary = {"w": false, "a": false, "s": false, "d": false}

@onready var _confirm_toast: PanelContainer = $ConfirmToast
@onready var _toast_label: Label = $ConfirmToast/ToastLabel

@onready var _radio_card: PanelContainer = $StoryRadioCard
@onready var _radio_portrait: TextureRect = $StoryRadioCard/HBox/PortraitFrame/Portrait
@onready var _radio_speaker: Label = $StoryRadioCard/HBox/TextVBox/HeaderRow/SpeakerLabel
@onready var _radio_body: RichTextLabel = $StoryRadioCard/HBox/TextVBox/BodyRich

@onready var _move_card: PanelContainer = $MoveGuideCard
@onready var _key_w_pulse: Panel = $MoveGuideCard/VBox/TopRow/KeyW/PulseBg
@onready var _key_w_lit: Panel = $MoveGuideCard/VBox/TopRow/KeyW/LitBg
@onready var _key_w_lbl: Label = $MoveGuideCard/VBox/TopRow/KeyW/KeyLabel
@onready var _key_a_pulse: Panel = $MoveGuideCard/VBox/BotRow/KeyA/PulseBg
@onready var _key_a_lit: Panel = $MoveGuideCard/VBox/BotRow/KeyA/LitBg
@onready var _key_a_lbl: Label = $MoveGuideCard/VBox/BotRow/KeyA/KeyLabel
@onready var _key_s_pulse: Panel = $MoveGuideCard/VBox/BotRow/KeyS/PulseBg
@onready var _key_s_lit: Panel = $MoveGuideCard/VBox/BotRow/KeyS/LitBg
@onready var _key_s_lbl: Label = $MoveGuideCard/VBox/BotRow/KeyS/KeyLabel
@onready var _key_d_pulse: Panel = $MoveGuideCard/VBox/BotRow/KeyD/PulseBg
@onready var _key_d_lit: Panel = $MoveGuideCard/VBox/BotRow/KeyD/LitBg
@onready var _key_d_lbl: Label = $MoveGuideCard/VBox/BotRow/KeyD/KeyLabel

@onready var _callout_rig: Control = $SkillCalloutRig
@onready var _hud_focus_frame: NinePatchRect = $SkillCalloutRig/HudFocusFrame
@onready var _callout_card: PanelContainer = $SkillCalloutRig/CalloutCard
@onready var _callout_icon: TextureRect = $SkillCalloutRig/CalloutCard/HBox/SkillIcon
@onready var _key_badge_space: PanelContainer = $SkillCalloutRig/CalloutCard/HBox/KeyBadgeSpace
@onready var _key_badge_q: PanelContainer = $SkillCalloutRig/CalloutCard/HBox/KeyBadgeQ
@onready var _key_badge_xp: PanelContainer = $SkillCalloutRig/CalloutCard/HBox/KeyBadgeXp
@onready var _callout_title: Label = $SkillCalloutRig/CalloutCard/HBox/InfoVBox/TitleLabel
@onready var _callout_sub: Label = $SkillCalloutRig/CalloutCard/HBox/InfoVBox/SubLabel
@onready var _down_arrow: TextureRect = $SkillCalloutRig/DownArrow


func _ready() -> void:
	_last_msec = Time.get_ticks_msec()
	reset_all()


func reset_all() -> void:
	_radio_remaining = 0.0
	_toast_remaining = 0.0
	_callout_kind = &""
	_target_rect = Rect2()
	_wasd_hit = {"w": false, "a": false, "s": false, "d": false}
	if _radio_card != null:
		_radio_card.visible = false
	if _move_card != null:
		_move_card.visible = false
	if _callout_rig != null:
		_callout_rig.visible = false
	if _confirm_toast != null:
		_confirm_toast.visible = false
	_sync_wasd_visuals()


func show_story_radio(
	speaker: String,
	_role: String,
	raw_text: String,
	portrait: Texture2D = null,
	duration_sec: float = 4.6
) -> void:
	## Bottom movie-style single-line voiceover subtitle strip (non-blocking, auto-fades cleanly).
	if _radio_card == null:
		return
	_radio_speaker.text = ("%s：" % speaker) if not speaker.is_empty() else ""
	_radio_speaker.visible = not speaker.is_empty()
	_radio_body.text = DialogueTextFormatter.format_bbcode(raw_text)
	_radio_portrait.texture = portrait if portrait != null else PORTRAIT_YAO
	_radio_card.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_radio_card.visible = true
	_radio_remaining = maxf(1.5, duration_sec)
	_layout_subtitle_vertical()


func hide_story_radio() -> void:
	_radio_remaining = 0.0
	if _radio_card != null:
		_radio_card.visible = false


func show_move_guide() -> void:
	_wasd_hit = {"w": false, "a": false, "s": false, "d": false}
	_sync_wasd_visuals()
	if _move_card != null:
		_move_card.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_move_card.visible = true
	_layout_subtitle_vertical()


func hide_move_guide() -> void:
	if _move_card != null:
		_move_card.visible = false
	_layout_subtitle_vertical()


func get_distinct_wasd_count() -> int:
	var c: int = 0
	for k: String in ["w", "a", "s", "d"]:
		if bool(_wasd_hit.get(k, false)):
			c += 1
	return c


func show_skill_callout(
	kind: StringName,
	target_global_rect: Rect2,
	title_text: String,
	sub_text: String = ""
) -> void:
	## Pure-visual icon + blinking keycap + bouncing arrow directly targeting a live HUD button.
	if _callout_rig == null:
		return
	_callout_kind = kind
	_target_rect = target_global_rect
	_callout_title.text = title_text
	_callout_sub.text = sub_text
	_callout_sub.visible = not sub_text.is_empty()
	var is_space: bool = (kind == &"space")
	var is_q: bool = (kind == &"q")
	var is_xp: bool = (kind == &"xp")
	if is_space:
		_callout_icon.texture = ICON_STAR_LEAP
	elif is_q:
		_callout_icon.texture = ICON_OVERLOAD
	else:
		_callout_icon.texture = ICON_STARDUST
	_key_badge_space.visible = is_space
	_key_badge_q.visible = is_q
	_key_badge_xp.visible = is_xp
	_callout_rig.visible = true
	_layout_skill_callout(0.0)
	_layout_subtitle_vertical()


func update_skill_callout_target(target_global_rect: Rect2) -> void:
	if _callout_kind == &"":
		return
	_target_rect = target_global_rect


func hide_skill_callout() -> void:
	_callout_kind = &""
	if _callout_rig != null:
		_callout_rig.visible = false
	_layout_subtitle_vertical()


func is_skill_callout_active(kind: StringName = &"") -> bool:
	if _callout_rig == null or not _callout_rig.visible:
		return false
	return kind == &"" or _callout_kind == kind


func show_confirm_toast(text_value: String, duration_sec: float = 1.45) -> void:
	if _confirm_toast == null:
		return
	_toast_label.text = text_value
	_confirm_toast.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_confirm_toast.visible = true
	_toast_remaining = maxf(0.6, duration_sec)


func _layout_subtitle_vertical() -> void:
	if _radio_card == null:
		return
	# When a bottom-dock skill callout is visible right above the dock, lift the movie subtitle slightly
	# so the subtitle NEVER collides with Space/Q/XP callout cards!
	var callout_on: bool = (_callout_rig != null and _callout_rig.visible)
	if callout_on:
		_radio_card.offset_top = -244.0
		_radio_card.offset_bottom = -200.0
	else:
		_radio_card.offset_top = -138.0
		_radio_card.offset_bottom = -94.0


func _process(_delta: float) -> void:
	var now_msec: int = Time.get_ticks_msec()
	var real_dt: float = clampf(float(now_msec - _last_msec) / 1000.0, 0.0, 0.08)
	_last_msec = now_msec
	if get_tree().paused:
		return
	_anim_sec += real_dt

	if _move_card != null and _move_card.visible:
		var changed: bool = false
		if Input.is_action_pressed("move_up") and not bool(_wasd_hit["w"]):
			_wasd_hit["w"] = true
			changed = true
		if Input.is_action_pressed("move_left") and not bool(_wasd_hit["a"]):
			_wasd_hit["a"] = true
			changed = true
		if Input.is_action_pressed("move_down") and not bool(_wasd_hit["s"]):
			_wasd_hit["s"] = true
			changed = true
		if Input.is_action_pressed("move_right") and not bool(_wasd_hit["d"]):
			_wasd_hit["d"] = true
			changed = true
		if changed:
			AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.08, -7.0)
			_sync_wasd_visuals()
		_animate_unpressed_wasd_blink(_anim_sec)

	if _radio_card != null and _radio_card.visible and _radio_remaining > 0.0:
		_radio_remaining = maxf(0.0, _radio_remaining - real_dt)
		if _radio_remaining <= 0.45:
			_radio_card.modulate.a = clampf(_radio_remaining / 0.45, 0.0, 1.0)
		else:
			_radio_card.modulate.a = 1.0
		if _radio_remaining <= 0.0:
			_radio_card.visible = false

	if _confirm_toast != null and _confirm_toast.visible and _toast_remaining > 0.0:
		_toast_remaining = maxf(0.0, _toast_remaining - real_dt)
		if _toast_remaining <= 0.35:
			_confirm_toast.modulate.a = clampf(_toast_remaining / 0.35, 0.0, 1.0)
		else:
			_confirm_toast.modulate.a = 1.0
		if _toast_remaining <= 0.0:
			_confirm_toast.visible = false

	if _callout_rig != null and _callout_rig.visible:
		_layout_skill_callout(_anim_sec)


func _animate_unpressed_wasd_blink(t_sec: float) -> void:
	## Expressive staggered blinking on unpressed WASD keys so the player's eye immediately knows to press each one!
	var keys: Array[Array] = [
		["w", _key_w_pulse, 0.0],
		["a", _key_a_pulse, 0.6],
		["s", _key_s_pulse, 1.2],
		["d", _key_d_pulse, 1.8],
	]
	for entry: Array in keys:
		var k: String = str(entry[0])
		var pnl: Panel = entry[1] as Panel
		var phase_off: float = float(entry[2])
		if pnl == null:
			continue
		if bool(_wasd_hit.get(k, false)):
			pnl.visible = false
		else:
			pnl.visible = true
			var blink: float = 0.20 + 0.80 * pow(0.5 + 0.5 * sin(t_sec * 6.5 + phase_off), 1.4)
			pnl.modulate.a = blink


func _sync_wasd_visuals() -> void:
	var lit_col := Color(0.08, 0.06, 0.12, 1.0)
	var idle_col := Color(1.0, 1.0, 1.0, 1.0)
	var w_on: bool = bool(_wasd_hit.get("w", false))
	var a_on: bool = bool(_wasd_hit.get("a", false))
	var s_on: bool = bool(_wasd_hit.get("s", false))
	var d_on: bool = bool(_wasd_hit.get("d", false))
	if _key_w_lit != null:
		_key_w_lit.visible = w_on
	if _key_w_pulse != null:
		_key_w_pulse.visible = not w_on
	if _key_w_lbl != null:
		_key_w_lbl.self_modulate = lit_col if w_on else idle_col
	if _key_a_lit != null:
		_key_a_lit.visible = a_on
	if _key_a_pulse != null:
		_key_a_pulse.visible = not a_on
	if _key_a_lbl != null:
		_key_a_lbl.self_modulate = lit_col if a_on else idle_col
	if _key_s_lit != null:
		_key_s_lit.visible = s_on
	if _key_s_pulse != null:
		_key_s_pulse.visible = not s_on
	if _key_s_lbl != null:
		_key_s_lbl.self_modulate = lit_col if s_on else idle_col
	if _key_d_lit != null:
		_key_d_lit.visible = d_on
	if _key_d_pulse != null:
		_key_d_pulse.visible = not d_on
	if _key_d_lbl != null:
		_key_d_lbl.self_modulate = lit_col if d_on else idle_col


func _layout_skill_callout(t_sec: float) -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var focus_rect: Rect2 = _target_rect
	if focus_rect.size.x <= 2.0 or focus_rect.size.y <= 2.0:
		focus_rect = Rect2(vp_size.x * 0.5 + 110.0, vp_size.y - 72.0, 56.0, 56.0)
	var pulse: float = 0.5 + 0.5 * sin(t_sec * 8.0)
	var pad: float = 6.0 + pulse * 3.0
	_hud_focus_frame.position = focus_rect.position - Vector2(pad, pad)
	_hud_focus_frame.size = focus_rect.size + Vector2(pad * 2.0, pad * 2.0)
	_hud_focus_frame.modulate = Color(1.0, 0.92 + 0.08 * pulse, 0.52 + 0.25 * pulse, 0.78 + 0.22 * pulse)

	# Blinking active keycap inside the compact callout pill
	var key_blink: float = 0.72 + 0.28 * sin(t_sec * 9.5)
	if _key_badge_space != null and _key_badge_space.visible:
		_key_badge_space.modulate = Color(key_blink + 0.15, 1.0, 1.0, 1.0)
	if _key_badge_q != null and _key_badge_q.visible:
		_key_badge_q.modulate = Color(1.0, 0.88 + 0.12 * key_blink, 0.72 + 0.28 * key_blink, 1.0)

	var bob: float = sin(t_sec * 7.5) * 4.5
	var cx: float = focus_rect.position.x + focus_rect.size.x * 0.5
	var arrow_size: Vector2 = _down_arrow.size
	_down_arrow.position = Vector2(
		round(cx - arrow_size.x * 0.5),
		round(focus_rect.position.y - arrow_size.y - 16.0 - bob)
	)

	var card_size: Vector2 = _callout_card.get_combined_minimum_size()
	card_size.x = maxf(card_size.x, 196.0)
	card_size.y = maxf(card_size.y, 48.0)
	var card_x: float = clampf(round(cx - card_size.x * 0.5), 16.0, vp_size.x - card_size.x - 16.0)
	var card_y: float = clampf(
		round(_down_arrow.position.y - card_size.y - 8.0),
		84.0,
		vp_size.y - card_size.y - 114.0
	)
	_callout_card.position = Vector2(card_x, card_y)
	_callout_card.size = card_size
