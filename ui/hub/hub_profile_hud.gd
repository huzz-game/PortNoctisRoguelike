class_name HubProfileHud
extends Control
## Scheme-3 Top-Left Hub Player Profile HUD for Port Noctis.
## Circular forged-brass portrait medallion (no top watch-crown stem) + lower-left inlaid
## 11-tier Rank Emblem (zero digits, Hover shows PixelTooltip) + flush-fused gilded swallowtail
## custom Player Name ribbon + snug lower curved brass Star-Core cradle.

signal rank_crest_hovered(anchor: Control, payload: Dictionary)
signal rank_crest_unhovered()

const PORTRAIT_BY_CHARACTER: Dictionary = {
	"yao": preload("res://assets/portraits/portrait_yao_128x128.png"),
}

const RANK_CREST_TEXTURES: Dictionary = {
	10: preload("res://ui/theme/textures/rank_crests/rank_crest_10.png"),
	9: preload("res://ui/theme/textures/rank_crests/rank_crest_09.png"),
	8: preload("res://ui/theme/textures/rank_crests/rank_crest_08.png"),
	7: preload("res://ui/theme/textures/rank_crests/rank_crest_07.png"),
	6: preload("res://ui/theme/textures/rank_crests/rank_crest_06.png"),
	5: preload("res://ui/theme/textures/rank_crests/rank_crest_05.png"),
	4: preload("res://ui/theme/textures/rank_crests/rank_crest_04.png"),
	3: preload("res://ui/theme/textures/rank_crests/rank_crest_03.png"),
	2: preload("res://ui/theme/textures/rank_crests/rank_crest_02.png"),
	1: preload("res://ui/theme/textures/rank_crests/rank_crest_01.png"),
	0: preload("res://ui/theme/textures/rank_crests/rank_crest_00_broken.png"),
}
const RANK_CREST_ZERO_INTACT: Texture2D = preload(
	"res://ui/theme/textures/rank_crests/rank_crest_00_intact.png"
)
const RANK_CREST_ZERO_BROKEN: Texture2D = preload(
	"res://ui/theme/textures/rank_crests/rank_crest_00_broken.png"
)

var _tooltip: PixelTooltip = null
var _cached_rank: int = 10
var _zero_intact_preview: bool = false

@onready var _portrait_rect: TextureRect = $PortraitRect
@onready var _portrait_seal_ring: ColorRect = $PortraitSealRing
@onready var _name_label: Label = $NameLabel
@onready var _cores_label: Label = $CoresRow/CoresLabel
@onready var _rank_hit: Control = $RankCrestHit
@onready var _rank_icon: TextureRect = $RankCrestHit/RankCrestIcon


func _ready() -> void:
	refresh_from_game_state()


func bind_tooltip(tip: PixelTooltip) -> void:
	_tooltip = tip


func get_crest_texture_for_rank(rank: int, zero_intact: bool = false) -> Texture2D:
	var clamped: int = clampi(rank, 0, 10)
	if clamped == 0:
		return RANK_CREST_ZERO_INTACT if zero_intact else RANK_CREST_ZERO_BROKEN
	return RANK_CREST_TEXTURES.get(clamped, RANK_CREST_TEXTURES[10]) as Texture2D


func set_zero_rank_intact_variant(intact: bool) -> void:
	_zero_intact_preview = intact
	refresh_from_game_state()


func is_zero_rank_intact() -> bool:
	if _zero_intact_preview:
		return true
	var endings: Array = GameState.meta.get("unlocked_endings", []) as Array
	return endings.has("ending_c") or endings.has("true_dawn")


func refresh_from_game_state() -> void:
	if _name_label == null:
		return
	var char_id: String = String(GameState.get_active_character_id())
	var portrait_tex: Texture2D = null
	var reg_char: CharacterData = ContentRegistry.get_character(StringName(char_id))
	if reg_char != null and reg_char.portrait_texture != null:
		portrait_tex = reg_char.portrait_texture
	if portrait_tex == null:
		portrait_tex = PORTRAIT_BY_CHARACTER.get(char_id, PORTRAIT_BY_CHARACTER["yao"]) as Texture2D
	if _portrait_rect != null and portrait_tex != null:
		_portrait_rect.texture = portrait_tex
	_name_label.text = GameState.get_player_name()
	_cores_label.text = str(GameState.get_star_cores())
	if _portrait_seal_ring != null:
		_portrait_seal_ring.visible = GameState.is_imitation_seal_armed()
	_cached_rank = clampi(GameState.get_bounty_rank(), 0, 10)
	var use_intact_zero: bool = (_cached_rank == 0 and is_zero_rank_intact())
	if _rank_icon != null:
		_rank_icon.texture = get_crest_texture_for_rank(_cached_rank, use_intact_zero)
		# Encode rank tier in COLOR.r (0.0 = #0 .. 1.0 = Rank 10) & #0 variant in COLOR.g (0.5 intact /
		# 1.0 broken)
		var g_mode: float = 0.5 if use_intact_zero else 1.0
		_rank_icon.self_modulate = Color(float(_cached_rank) / 10.0, g_mode, 1.0, 1.0)


func hide_rank_tooltip() -> void:
	if _tooltip != null:
		_tooltip.hide_tooltip()


func _build_rank_tooltip_payload() -> Dictionary:
	var info: Dictionary = GameState.get_bounty_rank_tooltip_data(_cached_rank)
	var use_intact_zero: bool = (_cached_rank == 0 and is_zero_rank_intact())
	return {
		"icon": get_crest_texture_for_rank(_cached_rank, use_intact_zero),
		"title": str(info.get("heading", "10阶 · 港边新客")),
		"title_color": Color(1.0, 0.90, 0.56, 1.0),
		"subtitle": str(info.get("subtitle", "潮汐悬赏阶位纹章")),
		"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
		"body": str(info.get("body", "")),
		"stats": str(info.get("stats", "")),
		"stats_color": Color(1.0, 0.843, 0.388, 1.0),
	}


func _on_rank_crest_mouse_entered() -> void:
	var payload: Dictionary = _build_rank_tooltip_payload()
	if _tooltip != null:
		_tooltip.show_for_anchor(_rank_hit, payload, true, -1.0, false)
	rank_crest_hovered.emit(_rank_hit, payload)


func _on_rank_crest_mouse_exited() -> void:
	if _tooltip != null:
		_tooltip.hide_tooltip()
	rank_crest_unhovered.emit()
