extends Node
## Persistent user preferences stored in user://settings.cfg via ConfigFile.

signal settings_changed()

const SETTINGS_PATH: String = "user://settings.cfg"
const CURSOR_COMPASS: Texture2D = preload("res://ui/theme/textures/cursor_star_compass_32x32.png")
const CURSOR_COMPASS_HOVER: Texture2D = preload(
	"res://ui/theme/textures/cursor_star_compass_hover_32x32.png"
)
const CURSOR_HOTSPOT: Vector2 = Vector2(3.0, 3.0)
const WINDOW_PRESETS_16_9: Array[Vector2i] = [
	Vector2i(2560, 1440),
	Vector2i(2240, 1260),
	Vector2i(1920, 1080),
	Vector2i(1600, 900),
	Vector2i(1280, 720),
]

var master_volume: float = 0.85
var music_volume: float = 0.75
var sfx_volume: float = 0.85
var fullscreen: bool = false
var screen_shake: bool = true
var force_touch_controls: bool = false
var show_mod_badges: bool = true
var mods_master_enabled: bool = true
var disabled_mod_ids: PackedStringArray = PackedStringArray()
var selected_title_cover: StringName = &"default"
var unlock_all_difficulties: bool = false
var language: String = "zh_CN"


func _ready() -> void:
	load_settings()
	apply_settings()
	_apply_initial_window_size()
	_apply_custom_cursor()


func _exit_tree() -> void:
	# Skip cursor reset in Godot 4.7 macOS embedded game view (`embedded`):
	# EmbeddedProcessMacOS::reset() already restores all system cursors, whereas passing `null`
	# over the embedded debugger hits Godot's `GameViewDebuggerMacOS::_msg_cursor_set_custom_image`
	# bug (unconditional `image.instantiate()` on empty PNG data -> 0x0 Image -> `imgrep` is null).
	if should_reset_custom_cursor_on_exit(DisplayServer.get_name()):
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)


static func should_reset_custom_cursor_on_exit(display_server_name: String) -> bool:
	return display_server_name != "headless" and display_server_name != "embedded"


static func should_adjust_initial_window(
	display_server_name: String,
	is_movie_mode: bool,
	is_mobile: bool,
	is_fullscreen: bool,
	devlog_autorun_env: String,
	disable_auto_window_env: String,
	current_window_size: Vector2i,
	configured_window_size: Vector2i
) -> bool:
	if display_server_name == "headless" or display_server_name == "embedded":
		return false
	if is_movie_mode or is_mobile or is_fullscreen:
		return false
	if devlog_autorun_env.strip_edges() == "1" or disable_auto_window_env.strip_edges() == "1":
		return false
	# Respect explicit CLI `--resolution WxH` (consumed by Godot before OS.get_cmdline_args()):
	# if the window did not open at project.godot's configured override size, never resize it.
	if configured_window_size.x > 0 and configured_window_size.y > 0:
		if (
			absi(current_window_size.x - configured_window_size.x) > 4
			or absi(current_window_size.y - configured_window_size.y) > 4
		):
			return false
	return true


static func compute_safe_initial_window_size(
	current_size: Vector2i,
	usable_rect: Rect2i,
	screen_scale: float
) -> Vector2i:
	if usable_rect.size.x <= 0 or usable_rect.size.y <= 0:
		return current_size
	var scale_factor: float = maxf(1.0, screen_scale)
	var pad_x: int = int(round(32.0 * scale_factor))
	var pad_y: int = int(round(56.0 * scale_factor))
	var max_w: int = maxi(640, usable_rect.size.x - pad_x)
	var max_h: int = maxi(360, usable_rect.size.y - pad_y)
	var fits_usable: bool = current_size.x <= max_w and current_size.y <= max_h
	var needs_hidpi_upscale: bool = scale_factor >= 1.5 and current_size.x < 2240
	if fits_usable and not needs_hidpi_upscale:
		return current_size
	for preset: Vector2i in WINDOW_PRESETS_16_9:
		if preset.x <= max_w and preset.y <= max_h:
			return preset
	var fit_h: int = mini(max_h, int(floor(float(max_w) * 9.0 / 16.0)))
	var fit_w: int = mini(max_w, int(floor(float(fit_h) * 16.0 / 9.0)))
	return Vector2i(maxi(640, fit_w), maxi(360, fit_h))


func _apply_initial_window_size() -> void:
	var ds_name: String = DisplayServer.get_name()
	var current_size: Vector2i = (
		DisplayServer.window_get_size() if ds_name != "headless" else Vector2i.ZERO
	)
	var configured_size := Vector2i(
		int(ProjectSettings.get_setting_with_override("display/window/size/window_width_override")),
		int(ProjectSettings.get_setting_with_override("display/window/size/window_height_override"))
	)
	if not should_adjust_initial_window(
		ds_name,
		OS.has_feature("movie"),
		OS.has_feature("mobile"),
		fullscreen,
		OS.get_environment("DEVLOG_AUTORUN"),
		OS.get_environment("PN_DISABLE_AUTO_WINDOW"),
		current_size,
		configured_size
	):
		return
	var scr: int = DisplayServer.window_get_current_screen()
	var usable_rect: Rect2i = DisplayServer.screen_get_usable_rect(scr)
	var screen_scale: float = DisplayServer.screen_get_scale(scr)
	var target_size: Vector2i = compute_safe_initial_window_size(
		current_size, usable_rect, screen_scale
	)
	if target_size != current_size:
		DisplayServer.window_set_size(target_size)
		var centered_pos: Vector2i = usable_rect.position + Vector2i(Vector2(usable_rect.size - target_size) * 0.5)
		DisplayServer.window_set_position(centered_pos)


func _apply_custom_cursor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.set_custom_mouse_cursor(CURSOR_COMPASS, Input.CURSOR_ARROW, CURSOR_HOTSPOT)
	Input.set_custom_mouse_cursor(CURSOR_COMPASS_HOVER, Input.CURSOR_POINTING_HAND, CURSOR_HOTSPOT)


func load_settings(path: String = SETTINGS_PATH) -> int:
	var config := ConfigFile.new()
	var err: int = config.load(path)
	if err != OK:
		return err
	master_volume = clampf(float(config.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("audio", "music_volume", 0.75)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	fullscreen = bool(config.get_value("display", "fullscreen", false))
	screen_shake = bool(config.get_value("gameplay", "screen_shake", true))
	force_touch_controls = bool(config.get_value("input", "force_touch_controls", false))
	show_mod_badges = bool(config.get_value("ui", "show_mod_badges", true))
	mods_master_enabled = bool(config.get_value("mods", "mods_master_enabled", true))
	var dis_raw: Variant = config.get_value("mods", "disabled_mod_ids", PackedStringArray())
	disabled_mod_ids = PackedStringArray()
	if typeof(dis_raw) == TYPE_PACKED_STRING_ARRAY:
		disabled_mod_ids = dis_raw as PackedStringArray
	elif typeof(dis_raw) == TYPE_ARRAY:
		for item_v: Variant in dis_raw as Array:
			disabled_mod_ids.append(str(item_v))
	selected_title_cover = StringName(str(config.get_value("ui", "selected_title_cover", "default")))
	unlock_all_difficulties = bool(config.get_value("gameplay", "unlock_all_difficulties", false))
	language = str(config.get_value("ui", "language", "zh_CN"))
	return OK


func save_settings(path: String = SETTINGS_PATH) -> int:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("gameplay", "screen_shake", screen_shake)
	config.set_value("gameplay", "unlock_all_difficulties", unlock_all_difficulties)
	config.set_value("input", "force_touch_controls", force_touch_controls)
	config.set_value("ui", "show_mod_badges", show_mod_badges)
	config.set_value("mods", "mods_master_enabled", mods_master_enabled)
	config.set_value("mods", "disabled_mod_ids", disabled_mod_ids)
	config.set_value("ui", "selected_title_cover", String(selected_title_cover))
	config.set_value("ui", "language", language)
	return config.save(path)


func apply_settings() -> void:
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume("Music", music_volume)
	_apply_bus_volume("SFX", sfx_volume)
	if not language.is_empty():
		TranslationServer.set_locale(language)
	var ds_name: String = DisplayServer.get_name()
	if (
		ds_name != "headless"
		and ds_name != "embedded"
		and not OS.has_feature("movie")
		and OS.get_environment("PN_DISABLE_AUTO_WINDOW").strip_edges() != "1"
		and OS.get_environment("STUDIO_DISABLE_AUTO_WINDOW").strip_edges() != "1"
	):
		var target_mode: int = (
			DisplayServer.WINDOW_MODE_FULLSCREEN
			if fullscreen
			else DisplayServer.WINDOW_MODE_WINDOWED
		)
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
	settings_changed.emit()


func should_show_touch_controls() -> bool:
	return force_touch_controls or OS.has_feature("mobile")


func _apply_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return
	var clamped: float = clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))
