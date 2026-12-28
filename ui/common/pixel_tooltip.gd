class_name PixelTooltip
extends PanelContainer
## Unified forged-brass & night-indigo hover tooltip used across Port Noctis HUD & modals.
## Auto-positions above or below an anchor Control, clamps inside the viewport, and animates cleanly
## even while paused.

const SCREEN_MARGIN: float = 12.0
const ANCHOR_GAP: float = 10.0

var _fade_tween: Tween = null
var _last_anchor: Control = null

@onready var _icon_frame: PanelContainer = $VBox/HeaderRow/IconFrame
@onready var _icon_rect: TextureRect = $VBox/HeaderRow/IconFrame/Icon
@onready var _title_label: Label = $VBox/HeaderRow/TitleCol/TitleLabel
@onready var _subtitle_label: Label = $VBox/HeaderRow/TitleCol/SubtitleLabel
@onready var _divider: ColorRect = $VBox/Divider
@onready var _body_label: Label = $VBox/BodyLabel
@onready var _stats_label: Label = $VBox/StatsLabel


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false


func show_for_anchor(
	anchor: Control, payload: Dictionary, prefer_below: bool = false, top_clearance_y: float = -1.0,
	prefer_right: bool = false
) -> void:
	if anchor == null or payload.is_empty():
		hide_tooltip()
		return

	var icon_tex: Texture2D = payload.get("icon") as Texture2D
	_icon_frame.visible = icon_tex != null
	if icon_tex != null:
		_icon_rect.texture = icon_tex

	_title_label.text = str(payload.get("title", ""))
	var title_col: Color = payload.get("title_color", Color(1.0, 0.941, 0.659, 1.0)) as Color
	_title_label.modulate = title_col

	var subtitle: String = str(payload.get("subtitle", ""))
	_subtitle_label.text = subtitle
	_subtitle_label.visible = not subtitle.is_empty()
	var sub_col: Color = payload.get("subtitle_color", Color(0.549, 0.878, 0.922, 1.0)) as Color
	_subtitle_label.modulate = sub_col

	var body: String = str(payload.get("body", ""))
	_body_label.text = body
	_body_label.visible = not body.is_empty()

	var stats_text: String = str(payload.get("stats", ""))
	_stats_label.text = stats_text
	_stats_label.visible = not stats_text.is_empty()
	var stats_col: Color = payload.get("stats_color", Color(1.0, 0.843, 0.388, 1.0)) as Color
	_stats_label.modulate = stats_col

	_divider.visible = _body_label.visible or _stats_label.visible

	var already_open_for_anchor: bool = visible and _last_anchor == anchor
	_last_anchor = anchor
	visible = true
	reset_size()
	var tip_size: Vector2 = get_combined_minimum_size()
	size = tip_size

	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)

	var anchor_rect: Rect2 = anchor.get_global_rect()
	var target_x: float = 0.0
	var target_y: float = 0.0
	if prefer_right:
		target_x = anchor_rect.end.x + ANCHOR_GAP
		if target_x + tip_size.x > vp_size.x - SCREEN_MARGIN:
			target_x = anchor_rect.position.x - tip_size.x - ANCHOR_GAP
		target_x = clampf(target_x, SCREEN_MARGIN, vp_size.x - tip_size.x - SCREEN_MARGIN)
		target_y = anchor_rect.position.y + (anchor_rect.size.y - tip_size.y) * 0.5
		target_y = clampf(target_y, SCREEN_MARGIN, vp_size.y - tip_size.y - SCREEN_MARGIN)
	else:
		target_x = anchor_rect.position.x + (anchor_rect.size.x - tip_size.x) * 0.5
		target_x = clampf(target_x, SCREEN_MARGIN, vp_size.x - tip_size.x - SCREEN_MARGIN)
		if prefer_below:
			target_y = anchor_rect.end.y + ANCHOR_GAP
			if target_y + tip_size.y > vp_size.y - SCREEN_MARGIN:
				target_y = anchor_rect.position.y - tip_size.y - ANCHOR_GAP
		else:
			var ceiling_y: float = top_clearance_y if top_clearance_y >= 0.0 else anchor_rect.position.y
			target_y = ceiling_y - tip_size.y - ANCHOR_GAP
			if target_y < SCREEN_MARGIN:
				target_y = anchor_rect.end.y + ANCHOR_GAP
		target_y = clampf(target_y, SCREEN_MARGIN, vp_size.y - tip_size.y - SCREEN_MARGIN)

	global_position = Vector2(roundf(target_x), roundf(target_y))

	if not already_open_for_anchor:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		modulate = Color(1.0, 1.0, 1.0, 0.0)
		_fade_tween = create_tween().set_ignore_time_scale(true)
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.09).set_ease(Tween.EASE_OUT)


func hide_tooltip() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_last_anchor = null
	visible = false
