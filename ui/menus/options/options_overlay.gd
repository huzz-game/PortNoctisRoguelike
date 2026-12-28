class_name OptionsOverlay
extends Control
## Standalone Settings modal overlay (visible when opened directly in editor or run via F6).

signal closed()

const SUPPORTED_LOCALES: Array[String] = ["zh_CN", "en", "ja"]
const LOCALE_LABELS: Dictionary = {
	"zh_CN": "简体中文",
	"zh": "简体中文",
	"en": "English",
	"ja": "日本語",
}

@onready var _header_lbl: Label = $CenterBox/OptionsPanel/VBox/Header
@onready var _lang_lbl: Label = $CenterBox/OptionsPanel/VBox/LanguageRow/Label
@onready var _lang_btn: Button = $CenterBox/OptionsPanel/VBox/LanguageRow/LanguageBtn
@onready var _master_lbl: Label = $CenterBox/OptionsPanel/VBox/MasterRow/Label
@onready var _music_lbl: Label = $CenterBox/OptionsPanel/VBox/MusicRow/Label
@onready var _sfx_lbl: Label = $CenterBox/OptionsPanel/VBox/SfxRow/Label
@onready var _master_slider: HSlider = $CenterBox/OptionsPanel/VBox/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $CenterBox/OptionsPanel/VBox/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $CenterBox/OptionsPanel/VBox/SfxRow/SfxSlider
@onready var _fullscreen_check: CheckButton = $CenterBox/OptionsPanel/VBox/FullscreenCheck
@onready var _shake_check: CheckButton = $CenterBox/OptionsPanel/VBox/ShakeCheck
@onready var _touch_check: CheckButton = $CenterBox/OptionsPanel/VBox/TouchCheck
@onready var _mod_badge_check: CheckButton = $CenterBox/OptionsPanel/VBox/ModBadgeCheck
@onready var _mods_enable_check: CheckButton = $CenterBox/OptionsPanel/VBox/ModsEnableCheck
@onready var _mod_status_label: Label = $CenterBox/OptionsPanel/VBox/ModStatusLabel
@onready var _close_btn: Button = $CenterBox/OptionsPanel/VBox/CloseButton

var _pending_locale: String = "zh_CN"


func _ready() -> void:
	sync_from_settings()
	FocusLoopHelper.wire_overlay_tree(self, 1, false)
	if get_tree().current_scene != self:
		visible = false


func open_options() -> void:
	sync_from_settings()
	visible = true
	FocusLoopHelper.wire_overlay_tree(self, 1, true)


func sync_from_settings() -> void:
	_pending_locale = Settings.language if not Settings.language.is_empty() else "zh_CN"
	_master_slider.value = Settings.master_volume
	_music_slider.value = Settings.music_volume
	_sfx_slider.value = Settings.sfx_volume
	_fullscreen_check.button_pressed = Settings.fullscreen
	_shake_check.button_pressed = Settings.screen_shake
	_touch_check.button_pressed = Settings.force_touch_controls
	if _mod_badge_check != null:
		_mod_badge_check.button_pressed = Settings.show_mod_badges
	if _mods_enable_check != null:
		_mods_enable_check.button_pressed = Settings.mods_master_enabled
	_refresh_localized_labels()
	_refresh_mod_status_label()


func _refresh_localized_labels() -> void:
	if _header_lbl != null:
		_header_lbl.text = tr("UI_MENU_SETTINGS")
	if _lang_lbl != null:
		_lang_lbl.text = tr("UI_SETTINGS_LANG")
	if _lang_btn != null:
		_lang_btn.text = str(LOCALE_LABELS.get(_pending_locale, _pending_locale))
	if _master_lbl != null:
		_master_lbl.text = tr("UI_SETTINGS_MASTER_VOL")
	if _music_lbl != null:
		_music_lbl.text = tr("UI_SETTINGS_MUSIC_VOL")
	if _sfx_lbl != null:
		_sfx_lbl.text = tr("UI_SETTINGS_SFX_VOL")
	if _fullscreen_check != null:
		_fullscreen_check.text = tr("UI_SETTINGS_FULLSCREEN")
	if _shake_check != null:
		_shake_check.text = tr("UI_SETTINGS_SHAKE")
	if _touch_check != null:
		_touch_check.text = tr("UI_SETTINGS_TOUCH")
	if _mod_badge_check != null:
		_mod_badge_check.text = tr("UI_SETTINGS_MOD_BADGE")
	if _mods_enable_check != null:
		_mods_enable_check.text = tr("UI_SETTINGS_MOD_ENABLE")
	if _close_btn != null:
		_close_btn.text = tr("UI_COMMON_CONFIRM")
	_refresh_mod_status_label()


func _on_language_btn_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var cur_idx: int = SUPPORTED_LOCALES.find(_pending_locale)
	if cur_idx < 0:
		cur_idx = 0
	_pending_locale = SUPPORTED_LOCALES[(cur_idx + 1) % SUPPORTED_LOCALES.size()]
	Settings.language = _pending_locale
	Settings.apply_settings()
	_refresh_localized_labels()


func _refresh_mod_status_label() -> void:
	if _mod_status_label == null:
		return
	var pending_on: bool = (
		_mods_enable_check.button_pressed
		if _mods_enable_check != null
		else Settings.mods_master_enabled
	)
	if pending_on != Settings.mods_master_enabled:
		_mod_status_label.text = (
			"保存后将重新扫描模组并切换隔离存档"
			if pending_on
			else "保存后将卸载模组并切回原版存档"
		)
		return
	var summaries: Array[Dictionary] = ContentRegistry.get_active_mod_summaries()
	if summaries.is_empty():
		_mod_status_label.text = tr("UI_SETTINGS_MOD_VANILLA")
	else:
		_mod_status_label.text = tr("UI_SETTINGS_MOD_LOADED") % summaries.size()


func _on_mods_enable_toggled(_pressed: bool) -> void:
	_refresh_mod_status_label()


func _on_close_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var prev_mods_enabled: bool = Settings.mods_master_enabled
	var next_mods_enabled: bool = (
		_mods_enable_check.button_pressed
		if _mods_enable_check != null
		else prev_mods_enabled
	)
	if prev_mods_enabled != next_mods_enabled:
		# Persist current session's profile into its own save slot BEFORE flipping Mod mode!
		GameState.save_meta_profile()
	Settings.master_volume = float(_master_slider.value)
	Settings.music_volume = float(_music_slider.value)
	Settings.sfx_volume = float(_sfx_slider.value)
	Settings.fullscreen = _fullscreen_check.button_pressed
	Settings.screen_shake = _shake_check.button_pressed
	Settings.force_touch_controls = _touch_check.button_pressed
	Settings.language = _pending_locale
	if _mod_badge_check != null:
		Settings.show_mod_badges = _mod_badge_check.button_pressed
	Settings.mods_master_enabled = next_mods_enabled
	Settings.apply_settings()
	Settings.save_settings()
	if prev_mods_enabled != Settings.mods_master_enabled:
		ModLoader.reload_user_mods()
	_refresh_mod_status_label()
	visible = false
	closed.emit()
