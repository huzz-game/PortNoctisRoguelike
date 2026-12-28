class_name AreaArrivalBanner
extends Control
## Non-blocking Bilingual Area Arrival Banner (~2.38s symmetric palindrome + 0.06s calm lead-in):
## Horizontal rectangular feathered dark band scrim + pure 16-bit pixel forged-brass filigree wings
## + central Twin-Crescent Diamond Jewel + synchronized Chinese & English engraved title.
## Palindrome choreography (exact mirror between entrance & exit):
##   1. Central jewel orb blooms from starlight pinpoint with 2x2 pixel stardust twinkle (0.22s)
##   2. Scrim, forged-brass wings & bilingual title unfurl bilaterally OUT of the central orb
## (0.48s)
##   3. Calm reading hold (1.00s)
##   4. Bilingual title, wings & scrim retract bilaterally BACK INTO the central orb (0.46s)
##   5. Central jewel orb twinkles with 2x2 pixel stardust and dissolves to pinpoint (0.22s)

const LEAD_IN_SEC: float = 0.06
const JEWEL_APPEAR_SEC: float = 0.22
const ENTER_SEC: float = 0.48
const HOLD_SEC: float = 1.00
const RETRACT_SEC: float = 0.46
const JEWEL_POP_SEC: float = 0.22
const WINGS_FULL_WIDTH: float = 400.0
const TEXT_FULL_WIDTH: float = 520.0
const TEXT_BASE_HEIGHT: float = 66.0
const TEXT_RISE_PX: float = 5.0

var _tween: Tween = null
var _wings_reveal_ratio: float = 0.0
var _text_reveal_ratio: float = 0.0

@onready var _scrim: ColorRect = $BannerStage/FeatheredScrim
@onready var _wings_clip: Control = $BannerStage/WingsRow/WingsClip
@onready var _center_jewel: TextureRect = $BannerStage/WingsRow/CenterJewel
@onready var _text_clip: Control = $BannerStage/TextClip
@onready var _text_vbox: VBoxContainer = $BannerStage/TextClip/TextVBox
@onready var _title_zh: Label = $BannerStage/TextClip/TextVBox/TitleZhLabel
@onready var _title_en: Label = $BannerStage/TextClip/TextVBox/TitleEnLabel
@onready var _sparks: CPUParticles2D = $BannerStage/WingsRow/JewelSparks


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if get_tree().current_scene != self:
		visible = false


func play_arrival(zh_title: String, en_title: String) -> void:
	cancel_immediate()
	if zh_title.is_empty():
		return
	_title_zh.text = zh_title
	_title_en.text = en_title
	_title_en.visible = not en_title.is_empty()
	visible = true

	if DisplayServer.get_name() == "headless":
		_scrim.color = Color(1.0, 1.0, 1.0, 1.0)
		_wings_clip.modulate.a = 1.0
		_text_vbox.modulate.a = 1.0
		_apply_text_rise(0.0)
		_center_jewel.scale = Vector2.ONE
		_center_jewel.modulate = Color.WHITE
		_apply_wings_reveal(1.0)
		_apply_text_reveal(1.0)
		return

	_scrim.color = Color(0.06, 1.0, 1.0, 0.0)
	_wings_clip.modulate.a = 0.0
	_text_vbox.modulate.a = 0.0
	_apply_text_rise(TEXT_RISE_PX)
	_center_jewel.scale = Vector2(0.18, 0.18)
	_center_jewel.modulate = Color(1.35, 1.35, 1.25, 0.0)
	_apply_wings_reveal(0.0)
	_apply_text_reveal(0.0)

	_tween = create_tween()
	_tween.set_ignore_time_scale(true)

	# 0. Brief calm breath after room reveal clears
	_tween.tween_interval(LEAD_IN_SEC)

	# 1. Exact Mirror of Exit Step 5 — Central Jewel Orb Blooms from Starlight Pinpoint (0.22s)
	_tween.tween_callback(_trigger_jewel_sparks)
	_tween.tween_property(
		_center_jewel, "scale", Vector2(1.16, 1.16), JEWEL_APPEAR_SEC * 0.58
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(
		_center_jewel, "modulate:a", 1.0, JEWEL_APPEAR_SEC * 0.58
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(
		_center_jewel, "scale", Vector2.ONE, JEWEL_APPEAR_SEC * 0.42
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(
		_center_jewel, "modulate", Color.WHITE, JEWEL_APPEAR_SEC * 0.42
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Exact Mirror of Exit Step 4 — Scrim, Brass Wings & Bilingual Title Unfurl Out of the Orb
	# (0.48s)
	_tween.tween_property(
		_scrim, "color:a", 1.0, 0.34
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(
		_scrim, "color:r", 1.0, 0.44
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(
		_wings_clip, "modulate:a", 1.0, 0.16
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(
		_apply_wings_reveal, 0.0, 1.0, 0.42
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_tween.parallel().tween_property(
		_text_vbox, "modulate:a", 1.0, 0.30
	).set_delay(0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(
		_apply_text_rise, TEXT_RISE_PX, 0.0, 0.34
	).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(
		_apply_text_reveal, 0.0, 1.0, 0.40
	).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 3. Calm Reading Hold (1.00s)
	_tween.tween_interval(HOLD_SEC)

	# 4. Smooth Bilateral Inward Retraction back into central pixel jewel orb (0.46s)
	_tween.tween_property(
		_scrim, "color:a", 0.0, RETRACT_SEC
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(
		_scrim, "color:r", 0.06, 0.44
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(
		_text_vbox, "modulate:a", 0.0, 0.28
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_method(
		_apply_text_reveal, 1.0, 0.0, 0.38
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_method(
		_apply_wings_reveal, 1.0, 0.0, 0.42
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(
		_wings_clip, "modulate:a", 0.0, 0.16
	).set_delay(0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# 5. Crisp Pixel Jewel Twinkle + 2x2 Pixel Stardust Dissolve (0.22s)
	_tween.tween_callback(_trigger_jewel_sparks)
	_tween.tween_property(
		_center_jewel, "scale", Vector2(1.16, 1.16), JEWEL_POP_SEC * 0.42
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(
		_center_jewel, "modulate", Color(1.35, 1.35, 1.25, 1.0), JEWEL_POP_SEC * 0.42
	)
	_tween.tween_property(
		_center_jewel, "scale", Vector2(0.18, 0.18), JEWEL_POP_SEC * 0.58
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_center_jewel, "modulate:a", 0.0, JEWEL_POP_SEC * 0.58)
	_tween.tween_interval(0.35)
	_tween.tween_callback(_finish_hide)


func cancel_immediate() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _sparks != null:
		_sparks.emitting = false
	visible = false


func _apply_wings_reveal(ratio: float) -> void:
	_wings_reveal_ratio = clampf(ratio, 0.0, 1.0)
	if _wings_clip != null:
		var half_w: float = roundf(WINGS_FULL_WIDTH * 0.5 * _wings_reveal_ratio)
		_wings_clip.offset_left = -half_w
		_wings_clip.offset_right = half_w


func _apply_text_reveal(ratio: float) -> void:
	_text_reveal_ratio = clampf(ratio, 0.0, 1.0)
	if _text_clip != null:
		var half_t: float = roundf(TEXT_FULL_WIDTH * 0.5 * _text_reveal_ratio)
		_text_clip.offset_left = -half_t
		_text_clip.offset_right = half_t


func _apply_text_rise(offset_y: float) -> void:
	if _text_vbox != null:
		_text_vbox.offset_top = offset_y
		_text_vbox.offset_bottom = offset_y + TEXT_BASE_HEIGHT


func _trigger_jewel_sparks() -> void:
	if _sparks != null and DisplayServer.get_name() != "headless":
		_sparks.restart()
		_sparks.emitting = true


func _finish_hide() -> void:
	visible = false
