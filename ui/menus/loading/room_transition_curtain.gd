class_name RoomTransitionCurtain
extends CanvasLayer
## Stateless Scene-First Room Transition & Lore-Gallery Curtain (mounted once by GameState).
## Mode A (Adaptive Hub/Menu): <0.40s pure diamond curtain; >0.40s top-right astrolabe & brass bar.
## Mode B (1B+2B Tide Departure Gallery): Widescreen 16-bit Lore/CG Wallpapers (starting with #0's
## battle)
## with progress-decoupled wall-clock subtitles, top-right astrolabe icon, and forged-brass
## star-conduit bar.

signal skip_requested

const WALLPAPER_ZERO_BATTLE: Texture2D = preload(
	"res://ui/menus/loading/assets/cg_zero_battle_640x360.png"
)
const WALLPAPER_THUNDER_PIER: Texture2D = preload(
	"res://ui/menus/loading/assets/cg_thunder_pier_640x360.png"
)
const WALLPAPER_WISTERIA_KEYART: Texture2D = preload(
	"res://ui/menus/main_menu/assets/title_keyart_256x144.png"
)
const WALLPAPER_HARBOR_DOME: Texture2D = preload(
	"res://ui/menus/main_menu/assets/title_harbor_bg_1280x720.png"
)

const ASTROLABE_FRAMES: int = 8
const ASTROLABE_FRAME_PX: int = 32
const ASTROLABE_FPS: float = 10.0
const BEAT_SWAP_WALL_SEC: float = 2.10
const GALLERY_BAR_INNER_WIDTH_PX: float = 592.0
const ADAPTIVE_BAR_INNER_WIDTH_PX: float = 152.0

const LORE_SLIDES: Array[Dictionary] = [
	{
		"chapter": "旧港纪事 · 叛徒之夜",
		"texture": WALLPAPER_ZERO_BATTLE,
		"beat_1": "凡人隔布触核亦会经脉崩裂，唯有那个叫林栖的流浪汉，能赤手握住狂暴的星核，温顺如掌中流萤。",
		"beat_2": "七年前深冬，悬赏榜首「#0」自坠坑归来后与议会决裂，一夜间沦为叛徒，只把半枚旧罗盘留给了阿曜。",
	},
	{
		"chapter": "星核附魔 · 四脉借火",
		"texture": WALLPAPER_THUNDER_PIER,
		"beat_1": "柴火与火药伤不了暗蚀潮汐，唯有老锚切磨固态星核、刻下定态回路的附魔器物，方能撕裂永夜。",
		"beat_2": "入潮旅人以本命主器物作引，汲取战场析出的活性星屑，在周身凝出四大流派的借火武装虚影。",
	},
	{
		"chapter": "极低退潮窗 · 23:45",
		"texture": WALLPAPER_WISTERIA_KEYART,
		"beat_1": "受深海引力牵引，每晚 23:45 至 00:00 暗潮退开唯一的十五分钟窗口，露出撒满退潮星屑的紫藤古道。",
		"beat_2": "踏过落星酒馆的青石旧星盘迈出北门，零点前纵使重伤濒死，器物上的微光星印亦会将人化光拉回港内。",
	},
	{
		"chapter": "无日孤城 · 零点之后",
		"texture": WALLPAPER_HARBOR_DOME,
		"beat_1": "三百年前白昼星崩裂坠海，黑云永封天穹；唯有斜插峭壁的参天主核撑起暖金光穹，护住最后一座孤港。",
		"beat_2": "一旦跨过零点钟声，免费星印当场碎裂——唯有撑到三分钟一轮的归港信标降临，方能带回深海密钥。",
	},
]

var _slide_cursor: int = 0
var _current_slide_idx: int = 0
var _gallery_active: bool = false
var _anim_origin_msec: int = 0
var _gallery_open_msec: int = 0
var _beat_index: int = 0
var _beat_swapping: bool = false
var _beat_tween: Tween = null
var _displayed_progress: float = 0.0
var _target_progress: float = 0.0
var _complete_glow: float = 0.0
var _can_skip_now: bool = false
var _last_astrolabe_frame: int = -1

@onready var _root_ctrl: Control = $RootControl
@onready var _tavern_warmup: ShaderWarmup = $RootControl/TavernWarmup
@onready var _battle_warmup: ShaderWarmup = $RootControl/BattleWarmup
@onready var _diamond_veil: ColorRect = $RootControl/DiamondVeil
@onready var _adaptive_box: Control = $RootControl/AdaptiveCornerBox
@onready var _adaptive_icon: TextureRect = $RootControl/AdaptiveCornerBox/Row/LoadingIcon
@onready var _adaptive_fill: ColorRect = $RootControl/AdaptiveCornerBox/MiniBarSlot/Fill
@onready var _gallery_panel: Control = $RootControl/GalleryPanel
@onready var _wallpaper_rect: TextureRect = $RootControl/GalleryPanel/WallpaperRect
@onready var _dest_label: Label = (
	$RootControl/GalleryPanel/TopLetterbox/HeaderMargin/HeaderRow/DestinationLabel
)
@onready var _chapter_label: Label = (
	$RootControl/GalleryPanel/TopLetterbox/HeaderMargin/HeaderRow/ChapterTagLabel
)
@onready var _gallery_icon: TextureRect = (
	$RootControl/GalleryPanel/TopLetterbox/HeaderMargin/HeaderRow/LoadingIcon
)
@onready var _subtitle_label: Label = (
	$RootControl/GalleryPanel/BottomLetterbox/BottomMargin/BottomVBox/SubtitleLabel
)
@onready var _progress_row: HBoxContainer = (
	$RootControl/GalleryPanel/BottomLetterbox/BottomMargin/BottomVBox/ProgressRow
)
@onready var _status_label: Label = _progress_row.get_node("StageStatusLabel") as Label
@onready var _gallery_fill: ColorRect = (
	_progress_row.get_node("BarCenter/BarSlot/Fill") as ColorRect
)
@onready var _pct_label: Label = _progress_row.get_node("PctLabel") as Label
@onready var _skip_label: Label = _progress_row.get_node("SkipHintSlot/SkipHintLabel") as Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene != self:
		visible = false
		set_process(false)
	_gallery_panel.visible = false
	_adaptive_box.visible = false
	_apply_bar_fill(_adaptive_fill, 0.0, 0.0, ADAPTIVE_BAR_INNER_WIDTH_PX)
	_apply_bar_fill(_gallery_fill, 0.0, 0.0, GALLERY_BAR_INNER_WIDTH_PX)


func get_tavern_warmup() -> ShaderWarmup:
	return _tavern_warmup


func get_battle_warmup() -> ShaderWarmup:
	return _battle_warmup


func begin_curtain_close(mode_id: int, center_uv: Vector2, duration: float) -> void:
	visible = true
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_cancel_beat_tween()
	_gallery_active = false
	_can_skip_now = false
	_gallery_panel.visible = false
	_adaptive_box.visible = false
	_displayed_progress = 0.0
	_target_progress = 0.0
	_complete_glow = 0.0
	_anim_origin_msec = Time.get_ticks_msec()
	_update_astrolabe_frame(0)
	set_process(true)
	_diamond_veil.visible = true
	_diamond_veil.modulate.a = 1.0
	var mat: ShaderMaterial = _diamond_veil.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("mode", mode_id)
		mat.set_shader_parameter("invert_dir", 0.0)
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("center_uv", center_uv)
	if duration <= 0.01 or DisplayServer.get_name() == "headless":
		_set_veil_progress(1.0)
		return
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(
		_set_veil_progress, 0.0, 1.0, duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func show_adaptive_spinner() -> void:
	if _adaptive_box == null or _adaptive_box.visible:
		return
	_anim_origin_msec = Time.get_ticks_msec()
	_update_astrolabe_frame(0)
	_adaptive_box.visible = true
	_adaptive_box.modulate.a = 0.0
	_apply_bar_fill(_adaptive_fill, _displayed_progress, 0.0, ADAPTIVE_BAR_INNER_WIDTH_PX)
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_adaptive_box, "modulate:a", 1.0, 0.18)


func hide_adaptive_spinner() -> void:
	if _adaptive_box != null:
		_adaptive_box.visible = false


func open_lore_gallery(destination_title: String, slide_override: int = -1) -> void:
	_cancel_beat_tween()
	var idx: int = slide_override if slide_override >= 0 else (_slide_cursor % LORE_SLIDES.size())
	if slide_override < 0:
		_slide_cursor += 1
	_current_slide_idx = clampi(idx, 0, LORE_SLIDES.size() - 1)
	var slide: Dictionary = LORE_SLIDES[_current_slide_idx]
	_dest_label.text = destination_title
	_chapter_label.text = str(slide.get("chapter", ""))
	_wallpaper_rect.texture = slide.get("texture") as Texture2D
	# Render complete Beat 1 text upfront (zero mid-sentence typewriter stall during loading!)
	_subtitle_label.text = str(slide.get("beat_1", ""))
	_subtitle_label.visible_ratio = 1.0
	_subtitle_label.modulate.a = 1.0
	_status_label.text = "校准定态星核回路…"
	_pct_label.text = "0%"
	_skip_label.visible = false
	_skip_label.modulate.a = 1.0
	_displayed_progress = 0.0
	_target_progress = 0.05
	_complete_glow = 0.0
	_apply_bar_fill(_gallery_fill, 0.0, 0.0, GALLERY_BAR_INNER_WIDTH_PX)
	var now_msec: int = Time.get_ticks_msec()
	_anim_origin_msec = now_msec
	_gallery_open_msec = now_msec
	_update_astrolabe_frame(0)
	_beat_index = 0
	_beat_swapping = false
	_can_skip_now = false
	_gallery_active = true
	_gallery_panel.visible = true
	_gallery_panel.modulate.a = 0.0
	if DisplayServer.get_name() == "headless":
		_gallery_panel.modulate.a = 1.0
		return
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(
		_gallery_panel, "modulate:a", 1.0, 0.22
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished


func set_loading_progress(ratio: float, status_text: String = "") -> void:
	_target_progress = clampf(ratio, _target_progress, 1.0)
	if not status_text.is_empty() and _status_label != null:
		_status_label.text = status_text


func mark_ready_to_skip() -> void:
	_can_skip_now = true
	_target_progress = 1.0
	if _skip_label != null:
		_skip_label.visible = true


func close_lore_gallery_to_veil(duration: float = 0.20) -> void:
	_cancel_beat_tween()
	_gallery_active = false
	_can_skip_now = false
	if not _gallery_panel.visible:
		return
	if duration <= 0.01 or DisplayServer.get_name() == "headless":
		_gallery_panel.visible = false
		return
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(
		_gallery_panel, "modulate:a", 0.0, duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	_gallery_panel.visible = false


func play_curtain_reveal(
	mode_id: int,
	center_uv: Vector2,
	duration: float,
	mid_reveal_cb: Callable = Callable(),
	mid_delay: float = 0.20
) -> void:
	_cancel_beat_tween()
	hide_adaptive_spinner()
	_gallery_panel.visible = false
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diamond_veil.visible = true
	_diamond_veil.modulate.a = 1.0
	var mat: ShaderMaterial = _diamond_veil.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("mode", mode_id)
		mat.set_shader_parameter("invert_dir", 1.0)
		mat.set_shader_parameter("progress", 1.0)
		mat.set_shader_parameter("center_uv", center_uv)
	if duration <= 0.01 or DisplayServer.get_name() == "headless":
		if mid_reveal_cb.is_valid():
			mid_reveal_cb.call()
		_finish_hide_all()
		return
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_method(
		_set_veil_progress, 1.0, 0.0, duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if mid_reveal_cb.is_valid():
		tw.tween_callback(mid_reveal_cb).set_delay(clampf(mid_delay, 0.0, duration))
	await tw.finished
	_finish_hide_all()


func _finish_hide_all() -> void:
	_cancel_beat_tween()
	_diamond_veil.visible = false
	_gallery_panel.visible = false
	_adaptive_box.visible = false
	_tavern_warmup.finish_and_hide()
	_battle_warmup.finish_and_hide()
	set_process(false)
	visible = false


func _cancel_beat_tween() -> void:
	_beat_swapping = false
	if _beat_tween != null and _beat_tween.is_valid():
		_beat_tween.kill()
	_beat_tween = null


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _can_skip_now:
		return
	if (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("flare")
		or event.is_action_pressed("interact")
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	):
		get_viewport().set_input_as_handled()
		skip_requested.emit()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.08)
	var now_msec: int = Time.get_ticks_msec()
	var anim_wall_sec: float = maxf(0.0, float(now_msec - _anim_origin_msec) * 0.001)

	# 1. Progress bar visual smoothing (decoupled from subtitle & icon timelines)
	_displayed_progress = move_toward(_displayed_progress, _target_progress, maxf(dt * 2.6, 0.025))
	var glow_target: float = 1.0 if (_can_skip_now or _displayed_progress >= 0.995) else 0.0
	_complete_glow = move_toward(_complete_glow, glow_target, dt * 3.0)

	# 2. Top-right Astrolabe Loading icon driven strictly by real wall-clock time (zero pixel-rotation
	# wobble)
	var show_icon: bool = (_adaptive_box != null and _adaptive_box.visible) or _gallery_active
	if show_icon:
		var frame_idx: int = int(floor(anim_wall_sec * ASTROLABE_FPS)) % ASTROLABE_FRAMES
		_update_astrolabe_frame(frame_idx)

	if _adaptive_box != null and _adaptive_box.visible:
		_apply_bar_fill(_adaptive_fill, _displayed_progress, _complete_glow, ADAPTIVE_BAR_INNER_WIDTH_PX)

	if _gallery_active:
		_apply_bar_fill(_gallery_fill, _displayed_progress, _complete_glow, GALLERY_BAR_INNER_WIDTH_PX)
		if _pct_label != null:
			_pct_label.text = "%d%%" % int(round(_displayed_progress * 100.0))
		if _can_skip_now and _skip_label != null and _skip_label.visible:
			_skip_label.modulate.a = 0.72 + 0.28 * (0.5 + 0.5 * sin(anim_wall_sec * 4.4))
		# 3. Lore subtitle Beat 1 -> Beat 2 crossfade runs on independent wall clock on calm frames only
		var gallery_wall_sec: float = maxf(0.0, float(now_msec - _gallery_open_msec) * 0.001)
		if (
			_beat_index == 0
			and not _beat_swapping
			and gallery_wall_sec >= BEAT_SWAP_WALL_SEC
			and delta <= 0.045
		):
			_begin_crossfade_to_beat_two()


func _begin_crossfade_to_beat_two() -> void:
	if _subtitle_label == null:
		return
	var beat2: String = str(LORE_SLIDES[_current_slide_idx].get("beat_2", ""))
	if beat2.is_empty():
		_beat_index = 1
		return
	_beat_index = 1
	if DisplayServer.get_name() == "headless":
		_subtitle_label.text = beat2
		_subtitle_label.visible_ratio = 1.0
		_subtitle_label.modulate.a = 1.0
		return
	_beat_swapping = true
	_beat_tween = create_tween()
	_beat_tween.set_ignore_time_scale(true)
	_beat_tween.tween_property(
		_subtitle_label, "modulate:a", 0.0, 0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_beat_tween.tween_callback(_swap_subtitle_text.bind(beat2))
	_beat_tween.tween_property(
		_subtitle_label, "modulate:a", 1.0, 0.20
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_beat_tween.tween_callback(_finish_beat_swap)


func _swap_subtitle_text(next_text: String) -> void:
	if _subtitle_label != null:
		_subtitle_label.text = next_text
		_subtitle_label.visible_ratio = 1.0


func _finish_beat_swap() -> void:
	_beat_swapping = false


func _update_astrolabe_frame(frame_idx: int) -> void:
	var clamped: int = posmod(frame_idx, ASTROLABE_FRAMES)
	if clamped == _last_astrolabe_frame:
		return
	_last_astrolabe_frame = clamped
	var icon_tex: Texture2D = null
	if _gallery_icon != null and _gallery_icon.texture != null:
		icon_tex = _gallery_icon.texture
	elif _adaptive_icon != null and _adaptive_icon.texture != null:
		icon_tex = _adaptive_icon.texture
	if icon_tex is AtlasTexture:
		(icon_tex as AtlasTexture).region = Rect2(
			float(clamped * ASTROLABE_FRAME_PX),
			0.0,
			float(ASTROLABE_FRAME_PX),
			float(ASTROLABE_FRAME_PX)
		)


func _apply_bar_fill(rect: ColorRect, ratio: float, complete_glow: float, width_px: float) -> void:
	if rect == null:
		return
	rect.color = Color(
		clampf(ratio, 0.0, 1.0),
		clampf(complete_glow, 0.0, 1.0),
		clampf(width_px / 1000.0, 0.064, 1.0),
		1.0
	)


func _set_veil_progress(val: float) -> void:
	var mat: ShaderMaterial = _diamond_veil.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("progress", val)
