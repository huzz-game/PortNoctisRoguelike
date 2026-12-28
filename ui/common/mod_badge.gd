class_name ModBadge
extends Control
## System-controlled 20x20 crisp pixel Mod provenance badge (`MOD` solid frame vs `MOD 改` notched
## frame + `+N`).
## Strictly respects `Settings.show_mod_badges`; Mod JSON data can never hide or spoof this node.

const DEFAULT_BADGE_TEX: Texture2D = preload(
	"res://ui/theme/textures/ui_mod_badge_default_16x16.png"
)
const COL_BORDER_ADDED := Color(0.961, 0.678, 0.220, 1.0)
const COL_BORDER_ALTERED := Color(0.549, 0.878, 0.922, 1.0)

var _bound_kind: StringName = &""
var _bound_item_id: StringName = &""

@onready var _outer_border: ColorRect = $OuterBorder
@onready var _notch_cut: ColorRect = $NotchCut
@onready var _badge_icon: TextureRect = $BadgeIcon
@onready var _multi_label: Label = $MultiCountLabel


func _ready() -> void:
	if get_tree().current_scene != self and _bound_item_id == &"":
		visible = false
	if not Settings.settings_changed.is_connected(_on_settings_changed):
		Settings.settings_changed.connect(_on_settings_changed)
	if _bound_item_id != &"":
		_apply_visuals()


func _exit_tree() -> void:
	if Settings.settings_changed.is_connected(_on_settings_changed):
		Settings.settings_changed.disconnect(_on_settings_changed)


func _on_settings_changed() -> void:
	_apply_visuals()


func clear_badge() -> void:
	_bound_kind = &""
	_bound_item_id = &""
	visible = false


func refresh_provenance(kind: StringName, item_id: StringName) -> void:
	_bound_kind = kind
	_bound_item_id = item_id
	_apply_visuals()


func _apply_visuals() -> void:
	if _bound_item_id == &"" or not Settings.show_mod_badges:
		visible = false
		return
	var prov: int = ContentRegistry.get_provenance(_bound_kind, _bound_item_id)
	if prov == ContentRegistry.Provenance.VANILLA:
		visible = false
		return
	var mod_id: StringName = ContentRegistry.get_source_mod_id(_bound_kind, _bound_item_id)
	var custom_tex: Texture2D = ContentRegistry.get_mod_badge_texture(mod_id)
	var is_altered: bool = (prov == ContentRegistry.Provenance.MOD_ALTERED)
	var altering_mods: Array[StringName] = []
	if is_altered:
		altering_mods = ContentRegistry.get_altering_mods(_bound_kind, _bound_item_id)
	if _outer_border != null:
		_outer_border.color = COL_BORDER_ALTERED if is_altered else COL_BORDER_ADDED
	if _notch_cut != null:
		_notch_cut.visible = is_altered
	if _badge_icon != null:
		_badge_icon.texture = custom_tex if custom_tex != null else DEFAULT_BADGE_TEX
	if _multi_label != null:
		if altering_mods.size() > 1:
			_multi_label.text = "+%d" % altering_mods.size()
			_multi_label.visible = true
		else:
			_multi_label.visible = false
	visible = true
