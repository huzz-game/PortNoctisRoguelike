extends Node
## Centralized D-minor music & anti-fatigue SFX audio manager (Scene-First autoload).
## Uses dual BGM players for perceptually smooth linear-gain fade-out/crossfade/fade-in
## and routes weapon/impact/priority/UI SFX to dedicated sub-buses.

const BGM_SILENT_DB: float = -80.0
const BGM_MIN_LINEAR: float = 0.0001
const MUSIC_PAUSE_LPF_IDX: int = 1
const MUSIC_PAUSE_AMP_IDX: int = 2
const MUSIC_PAUSE_LPF_HZ: float = 1650.0
const MUSIC_OPEN_LPF_HZ: float = 16000.0
const MUSIC_PAUSE_DUCK_DB: float = -4.5

const BGM_TRACKS: Dictionary = {
	"title": "res://assets/audio/music/bgm_tavern_pro.mp3",
	"tavern": "res://assets/audio/music/bgm_starfall_tavern_pro.mp3",
	"town": "res://assets/audio/music/bgm_town_pro.mp3",
	"dock": "res://assets/audio/music/bgm_dock_pro.mp3",
	"sanctum_terrace": "res://assets/audio/music/bgm_sanctum_terrace.mp3",
	"underchannel": "res://assets/audio/music/bgm_underchannel.mp3",
	"cellar_mystery": "res://assets/audio/music/bgm_cellar_mystery.mp3",
	"battle": "res://assets/audio/music/bgm_battle_pro.mp3",
	"branch_r1": "res://assets/audio/music/bgm_branch_r1_salt_cliff.mp3",
	"branch_r2": "res://assets/audio/music/bgm_branch_r2_oil_bell.mp3",
	"branch_r3": "res://assets/audio/music/bgm_branch_r3_mirror_siphon.mp3",
	"midnight": "res://assets/audio/music/bgm_midnight_pro.mp3",
	"boss": "res://assets/audio/music/bgm_boss_pro.mp3",
}

const SFX_CLIPS: Dictionary = {
	"fire_bolt": preload("res://assets/audio/sfx/sfx_fire_bolt.wav"),
	"fire_bell": preload("res://assets/audio/sfx/sfx_fire_bell.wav"),
	"echo_bell_awakened": preload("res://assets/audio/sfx/sfx_echo_bell_awakened.wav"),
	"sonic_orb_shatter": preload("res://assets/audio/sfx/sfx_sonic_orb_shatter.wav"),
	"meteor_fall": preload("res://assets/audio/sfx/sfx_meteor_fall.wav"),
	"meteor_impact": preload("res://assets/audio/sfx/sfx_meteor_impact.wav"),
	"butterfly_flutter": preload("res://assets/audio/sfx/sfx_butterfly_flutter.wav"),
	"butterfly_pop": preload("res://assets/audio/sfx/sfx_butterfly_pop.wav"),
	"thunder_drop": preload("res://assets/audio/sfx/sfx_thunder_drop.wav"),
	"thunder_field": preload("res://assets/audio/sfx/sfx_thunder_field.wav"),
	"oil_flask_throw": preload("res://assets/audio/sfx/sfx_oil_flask_throw.wav"),
	"oil_flask_shatter": preload("res://assets/audio/sfx/sfx_oil_flask_shatter.wav"),
	"oil_pool_burn": preload("res://assets/audio/sfx/sfx_oil_pool_burn.wav"),
	"hit_flesh": preload("res://assets/audio/sfx/sfx_hit_flesh.wav"),
	"block_metal": preload("res://assets/audio/sfx/sfx_block_metal.wav"),
	"wall_star_ricochet": preload("res://assets/audio/sfx/sfx_wall_star_ricochet.wav"),
	"rust_guard_windup": preload("res://assets/audio/sfx/sfx_rust_guard_windup.wav"),
	"rust_guard_pressure": preload("res://assets/audio/sfx/sfx_rust_guard_pressure.wav"),
	"rust_guard_rush": preload("res://assets/audio/sfx/sfx_rust_guard_rush.wav"),
	"rust_guard_slam": preload("res://assets/audio/sfx/sfx_rust_guard_slam.wav"),
	"rust_guard_break": preload("res://assets/audio/sfx/sfx_rust_guard_break.wav"),
	"enemy_vortex_cast": preload("res://assets/audio/sfx/sfx_enemy_vortex_cast.wav"),
	"enemy_web_spit": preload("res://assets/audio/sfx/sfx_enemy_web_spit.wav"),
	"enemy_snipe_lock": preload("res://assets/audio/sfx/sfx_enemy_snipe_lock.wav"),
	"enemy_cannon_boom": preload("res://assets/audio/sfx/sfx_enemy_cannon_boom.wav"),
	"enemy_chain_hook": preload("res://assets/audio/sfx/sfx_enemy_chain_hook.wav"),
	"enemy_siren_dirge": preload("res://assets/audio/sfx/sfx_enemy_siren_dirge.wav"),
	"enemy_scissor_snip": preload("res://assets/audio/sfx/sfx_enemy_scissor_snip.wav"),
	"enemy_clock_toll": preload("res://assets/audio/sfx/sfx_enemy_clock_toll.wav"),
	"enemy_sun_spear": preload("res://assets/audio/sfx/sfx_enemy_sun_spear.wav"),
	"enemy_leviathan_roar": preload("res://assets/audio/sfx/sfx_enemy_leviathan_roar.wav"),
	"dash": preload("res://assets/audio/sfx/sfx_dash.wav"),
	"overload": preload("res://assets/audio/sfx/sfx_overload.wav"),
	"levelup": preload("res://assets/audio/sfx/sfx_levelup.wav"),
	"lamp_lit": preload("res://assets/audio/sfx/sfx_lamp_lit.wav"),
	"beacon_bell": preload("res://assets/audio/sfx/sfx_beacon_bell.wav"),
	"game_start": preload("res://assets/audio/sfx/sfx_game_start.wav"),
	"north_gate_depart": preload("res://assets/audio/sfx/sfx_north_gate_depart.wav"),
	"tide_arrive": preload("res://assets/audio/sfx/sfx_tide_arrive.wav"),
	"ui_click": preload("res://assets/audio/sfx/sfx_ui_click.wav"),
	"pause_open": preload("res://assets/audio/sfx/sfx_pause_open.wav"),
	"pause_close": preload("res://assets/audio/sfx/sfx_pause_close.wav"),
	"stardust_soft": preload("res://assets/audio/sfx/sfx_stardust_soft.wav"),
	"card_deal": preload("res://assets/audio/sfx/sfx_card_deal.wav"),
	"card_confirm": preload("res://assets/audio/sfx/sfx_card_confirm.wav"),
	"card_reroll": preload("res://assets/audio/sfx/sfx_card_reroll.wav"),
	"assist_yao": preload("res://assets/audio/sfx/sfx_assist_yao.wav"),
	"assist_wuzhong": preload("res://assets/audio/sfx/sfx_assist_wuzhong.wav"),
	"assist_shuoxing": preload("res://assets/audio/sfx/sfx_assist_shuoxing.wav"),
	"assist_aland": preload("res://assets/audio/sfx/sfx_assist_aland.wav"),
	"assist_klo": preload("res://assets/audio/sfx/sfx_assist_klo.wav"),
	"assist_beryl": preload("res://assets/audio/sfx/sfx_assist_beryl.wav"),
	"salvage_cast": preload("res://assets/audio/sfx/sfx_salvage_cast.wav"),
	"salvage_perfect": preload("res://assets/audio/sfx/sfx_salvage_perfect.wav"),
	"salvage_good": preload("res://assets/audio/sfx/sfx_salvage_good.wav"),
	"rep_stamp": preload("res://assets/audio/sfx/sfx_rep_stamp.wav"),
	"outpost_build": preload("res://assets/audio/sfx/sfx_outpost_build.wav"),
	"mirror_reflect": preload("res://assets/audio/sfx/sfx_mirror_reflect.wav"),
	"oil_ignite": preload("res://assets/audio/sfx/sfx_oil_ignite.wav"),
	"drill_break": preload("res://assets/audio/sfx/sfx_drill_break.wav"),
	"stair_step": preload("res://assets/audio/sfx/sfx_stair_step.wav"),
	"wood_step": preload("res://assets/audio/sfx/sfx_wood_step.wav"),
}

const PICKUP_CHIMES: Array[AudioStream] = [
	preload("res://assets/audio/sfx/sfx_pickup_0.wav"),
	preload("res://assets/audio/sfx/sfx_pickup_1.wav"),
	preload("res://assets/audio/sfx/sfx_pickup_2.wav"),
	preload("res://assets/audio/sfx/sfx_pickup_3.wav"),
	preload("res://assets/audio/sfx/sfx_pickup_4.wav"),
	preload("res://assets/audio/sfx/sfx_pickup_5.wav"),
]

const WORLD_FOOTSTEP_BANKS: Dictionary = {
	&"stone": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_stone_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_stone_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_stone_2.wav"),
	],
	&"wet_stone": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_wet_stone_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_wet_stone_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_wet_stone_2.wav"),
	],
	&"grass": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_grass_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_grass_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_grass_2.wav"),
	],
	&"wood": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_wood_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_wood_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_wood_2.wav"),
	],
	&"snow": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_snow_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_snow_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_snow_2.wav"),
	],
	&"sand": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_sand_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_sand_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_sand_2.wav"),
	],
	&"puddle": [
		preload("res://assets/audio/sfx/world_steps/sfx_step_puddle_0.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_puddle_1.wav"),
		preload("res://assets/audio/sfx/world_steps/sfx_step_puddle_2.wav"),
	],
}

const WEATHER_AMBIENCE_TRACKS: Dictionary = {
	"rain": preload("res://assets/audio/ambience/amb_weather_rain.wav"),
	"wind": preload("res://assets/audio/ambience/amb_weather_wind.wav"),
	"sand": preload("res://assets/audio/ambience/amb_weather_sand.wav"),
}

const WEATHER_AMB_MAX_DB: Dictionary = {
	"rain": -8.5,
	"wind": -10.5,
	"sand": -9.0,
}

const FOOTSTEP_MIN_INTERVAL_SEC: float = 0.14

const STARDUST_MIN_INTERVAL_SEC: float = 0.080
const CORE_CHIME_MIN_INTERVAL_SEC: float = 0.045
const STARDUST_VOLUME_DB: float = -11.5
const STARDUST_PITCH_WAVE: Array[float] = [0.95, 1.00, 1.06, 1.12, 1.06, 1.00]

var _next_sfx_idx: int = 0
var _next_stardust_slot: int = 0
var _pickup_combo: int = 0
var _pickup_reset_timer: float = 0.0
var _core_chime_cd_timer: float = 0.0
var _stardust_cd_timer: float = 0.0
var _stardust_wave_step: int = 0
var _stardust_reset_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _active_bgm_player: AudioStreamPlayer = null
var _fading_out_player: AudioStreamPlayer = null
var _bgm_fade_in_tween: Tween = null
var _bgm_fade_out_tween: Tween = null
var _pause_muffle_tween: Tween = null
var _is_bgm_fading_out: bool = false
var _is_pause_muffled: bool = false
var _current_bgm_key: String = ""
var _current_bgm_volume_db: float = -4.0
var _bgm_stream_cache: Dictionary = {}
var _footstep_cd_timer: float = 0.0
var _last_footstep_var_by_mat: Dictionary = {}
var _amb_target_gains: Dictionary = {"rain": 0.0, "wind": 0.0, "sand": 0.0}
var _amb_current_gains: Dictionary = {"rain": 0.0, "wind": 0.0, "sand": 0.0}
var _amb_players: Dictionary = {}

@onready var _bgm_player_a: AudioStreamPlayer = $BgmPlayer
@onready var _bgm_player_b: AudioStreamPlayer = $BgmPlayerB
@onready var _sfx_container: Node = $SfxPool
@onready var _amb_rain_player: AudioStreamPlayer = get_node_or_null("AmbiencePool/AmbRain") as AudioStreamPlayer
@onready var _amb_wind_player: AudioStreamPlayer = get_node_or_null("AmbiencePool/AmbWind") as AudioStreamPlayer
@onready var _amb_sand_player: AudioStreamPlayer = get_node_or_null("AmbiencePool/AmbSand") as AudioStreamPlayer


func _ready() -> void:
	_rng.seed = 4072345
	var music_bus: StringName = _resolve_bus("Music")
	if _bgm_player_a != null:
		_bgm_player_a.bus = music_bus
	if _bgm_player_b != null:
		_bgm_player_b.bus = music_bus
	_active_bgm_player = _bgm_player_a
	_init_weather_ambience_players()


func _init_weather_ambience_players() -> void:
	_amb_players = {
		"rain": _amb_rain_player,
		"wind": _amb_wind_player,
		"sand": _amb_sand_player,
	}
	var amb_bus: StringName = _resolve_bus("SFX_Ambience")
	for key: String in _amb_players.keys():
		var p: AudioStreamPlayer = _amb_players[key] as AudioStreamPlayer
		if p == null:
			continue
		p.bus = amb_bus
		p.volume_db = BGM_SILENT_DB
		var raw_stream: AudioStream = WEATHER_AMBIENCE_TRACKS.get(key) as AudioStream
		if raw_stream is AudioStreamWAV:
			var wav_stream: AudioStreamWAV = raw_stream as AudioStreamWAV
			var total_frames: int = int(roundf(wav_stream.get_length() * float(maxi(wav_stream.mix_rate, 1))))
			if wav_stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav_stream.loop_begin = 0
				if total_frames > 0:
					wav_stream.loop_end = total_frames
			elif wav_stream.loop_end <= 0 and total_frames > 0:
				wav_stream.loop_end = total_frames
		p.stream = raw_stream


func _exit_tree() -> void:
	_kill_tween(_bgm_fade_in_tween)
	_kill_tween(_bgm_fade_out_tween)
	_kill_tween(_pause_muffle_tween)
	_bgm_fade_in_tween = null
	_bgm_fade_out_tween = null
	_pause_muffle_tween = null
	_apply_pause_muffle_immediate(false)
	_is_bgm_fading_out = false
	_fading_out_player = null
	for player: AudioStreamPlayer in [_bgm_player_a, _bgm_player_b]:
		if player != null:
			player.stop()
			player.stream = null
	_bgm_stream_cache.clear()
	if _sfx_container != null:
		for child: Node in _sfx_container.get_children():
			if child is AudioStreamPlayer:
				var p: AudioStreamPlayer = child as AudioStreamPlayer
				p.stop()
				p.stream = null
	stop_weather_ambience()


func _process(delta: float) -> void:
	if _pickup_reset_timer > 0.0:
		_pickup_reset_timer -= delta
		if _pickup_reset_timer <= 0.0:
			_pickup_combo = 0
	if _core_chime_cd_timer > 0.0:
		_core_chime_cd_timer = maxf(0.0, _core_chime_cd_timer - delta)
	if _stardust_cd_timer > 0.0:
		_stardust_cd_timer = maxf(0.0, _stardust_cd_timer - delta)
	if _stardust_reset_timer > 0.0:
		_stardust_reset_timer -= delta
		if _stardust_reset_timer <= 0.0:
			_stardust_wave_step = 0
	if _footstep_cd_timer > 0.0:
		_footstep_cd_timer = maxf(0.0, _footstep_cd_timer - delta)
	_step_weather_ambience(delta)


func reset_pickup_throttles() -> void:
	_pickup_combo = 0
	_pickup_reset_timer = 0.0
	_core_chime_cd_timer = 0.0
	_stardust_cd_timer = 0.0
	_stardust_wave_step = 0
	_stardust_reset_timer = 0.0


func is_bgm_fading_out() -> bool:
	return _is_bgm_fading_out


func is_pause_muffled() -> bool:
	return _is_pause_muffled


func set_pause_muffle(paused: bool, immediate: bool = false) -> void:
	_is_pause_muffled = paused
	_kill_tween(_pause_muffle_tween)
	_pause_muffle_tween = null
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx < 0 or AudioServer.get_bus_effect_count(music_idx) <= MUSIC_PAUSE_AMP_IDX:
		return
	var lpf: AudioEffectLowPassFilter = (
		AudioServer.get_bus_effect(music_idx, MUSIC_PAUSE_LPF_IDX) as AudioEffectLowPassFilter
	)
	var amp: AudioEffectAmplify = (
		AudioServer.get_bus_effect(music_idx, MUSIC_PAUSE_AMP_IDX) as AudioEffectAmplify
	)
	if lpf == null or amp == null:
		return

	if immediate or not is_inside_tree():
		_apply_pause_muffle_immediate(paused)
		return

	if paused:
		if not AudioServer.is_bus_effect_enabled(music_idx, MUSIC_PAUSE_LPF_IDX):
			lpf.cutoff_hz = MUSIC_OPEN_LPF_HZ
			AudioServer.set_bus_effect_enabled(music_idx, MUSIC_PAUSE_LPF_IDX, true)
		if not AudioServer.is_bus_effect_enabled(music_idx, MUSIC_PAUSE_AMP_IDX):
			amp.volume_db = 0.0
			AudioServer.set_bus_effect_enabled(music_idx, MUSIC_PAUSE_AMP_IDX, true)
		_pause_muffle_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
		_pause_muffle_tween.tween_property(
			lpf, "cutoff_hz", MUSIC_PAUSE_LPF_HZ, 0.16
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_pause_muffle_tween.tween_property(
			amp, "volume_db", MUSIC_PAUSE_DUCK_DB, 0.16
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		if (
			not AudioServer.is_bus_effect_enabled(music_idx, MUSIC_PAUSE_LPF_IDX)
			and not AudioServer.is_bus_effect_enabled(music_idx, MUSIC_PAUSE_AMP_IDX)
		):
			return
		_pause_muffle_tween = create_tween().set_ignore_time_scale(true)
		_pause_muffle_tween.set_parallel(true)
		_pause_muffle_tween.tween_property(
			lpf, "cutoff_hz", MUSIC_OPEN_LPF_HZ, 0.16
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pause_muffle_tween.tween_property(
			amp, "volume_db", 0.0, 0.16
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pause_muffle_tween.chain().tween_callback(_disable_pause_bus_effects)


func _disable_pause_bus_effects() -> void:
	if _is_pause_muffled:
		return
	_apply_pause_muffle_immediate(false)


func _apply_pause_muffle_immediate(paused: bool) -> void:
	_is_pause_muffled = paused
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx < 0 or AudioServer.get_bus_effect_count(music_idx) <= MUSIC_PAUSE_AMP_IDX:
		return
	var lpf: AudioEffectLowPassFilter = (
		AudioServer.get_bus_effect(music_idx, MUSIC_PAUSE_LPF_IDX) as AudioEffectLowPassFilter
	)
	var amp: AudioEffectAmplify = (
		AudioServer.get_bus_effect(music_idx, MUSIC_PAUSE_AMP_IDX) as AudioEffectAmplify
	)
	if lpf != null:
		lpf.cutoff_hz = MUSIC_PAUSE_LPF_HZ if paused else MUSIC_OPEN_LPF_HZ
		AudioServer.set_bus_effect_enabled(music_idx, MUSIC_PAUSE_LPF_IDX, paused)
	if amp != null:
		amp.volume_db = MUSIC_PAUSE_DUCK_DB if paused else 0.0
		AudioServer.set_bus_effect_enabled(music_idx, MUSIC_PAUSE_AMP_IDX, paused)


func get_current_bgm_key() -> String:
	return _current_bgm_key


func get_current_bgm_volume_db() -> float:
	return _current_bgm_volume_db


func get_bgm_stream(track_key: String) -> AudioStream:
	if not BGM_TRACKS.has(track_key):
		return null
	var path: String = str(BGM_TRACKS[track_key])
	if _bgm_stream_cache.has(path):
		return _bgm_stream_cache[path] as AudioStream
	var stream: AudioStream = null
	var th_status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
	if (
		th_status == ResourceLoader.THREAD_LOAD_IN_PROGRESS
		or th_status == ResourceLoader.THREAD_LOAD_LOADED
	):
		stream = ResourceLoader.load_threaded_get(path) as AudioStream
	if stream == null and ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	if stream != null:
		_bgm_stream_cache[path] = stream
	return stream


func prefetch_bgm_threaded(track_key: String) -> void:
	if DisplayServer.get_name() == "headless" or not BGM_TRACKS.has(track_key):
		return
	var path: String = str(BGM_TRACKS[track_key])
	if _bgm_stream_cache.has(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path, "AudioStream", false)


func play_bgm_named(
	track_key: String,
	volume_db: float = -4.0,
	fade_duration: float = 0.9,
	delay_sec: float = 0.0
) -> void:
	if not BGM_TRACKS.has(track_key):
		return
	_current_bgm_key = track_key
	_current_bgm_volume_db = volume_db
	var stream: AudioStream = get_bgm_stream(track_key)
	play_bgm(stream, volume_db, fade_duration, delay_sec)
	match track_key:
		"title":
			prefetch_bgm_threaded("tavern")
		"tavern":
			prefetch_bgm_threaded("town")
			prefetch_bgm_threaded("dock")
		"town":
			prefetch_bgm_threaded("tavern")
			prefetch_bgm_threaded("dock")
		"dock":
			prefetch_bgm_threaded("town")
			prefetch_bgm_threaded("battle")
		"battle":
			prefetch_bgm_threaded("midnight")
			prefetch_bgm_threaded("boss")


func play_bgm(
	stream: AudioStream,
	volume_db: float = -4.0,
	fade_duration: float = 0.9,
	delay_sec: float = 0.0
) -> void:
	if stream == null or _bgm_player_a == null or _bgm_player_b == null:
		return
	set_pause_muffle(false, true)

	var target_gain: float = db_to_linear(volume_db)

	# Same track already playing on active deck (and not fading out): smoothly adjust volume only
	if (
		_active_bgm_player != null
		and _active_bgm_player.stream == stream
		and _active_bgm_player.playing
		and _active_bgm_player != _fading_out_player
	):
		_kill_tween(_bgm_fade_in_tween)
		var current_gain: float = _get_player_linear_gain(_active_bgm_player)
		if fade_duration <= 0.0 or absf(current_gain - target_gain) < 0.002:
			_active_bgm_player.volume_db = volume_db
			return
		var adjust_sec: float = maxf(0.25, fade_duration * 0.5)
		_bgm_fade_in_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(
			Tween.TWEEN_PAUSE_PROCESS
		)
		_bgm_fade_in_tween.tween_method(
			_apply_player_linear_gain.bind(_active_bgm_player),
			current_gain,
			target_gain,
			adjust_sec
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return

	_kill_tween(_bgm_fade_in_tween)
	_bgm_fade_in_tween = null

	var prev_player: AudioStreamPlayer = _active_bgm_player
	var next_player: AudioStreamPlayer = _pick_next_bgm_player()

	# If previous deck is playing and not already mid fade-out, smoothly crossfade it out
	if prev_player != null and prev_player.playing and prev_player != _fading_out_player:
		var out_sec: float = maxf(0.25, fade_duration) if fade_duration > 0.0 else 0.0
		if out_sec <= 0.0:
			prev_player.stop()
		else:
			_start_fade_out_on(prev_player, out_sec)

	# Prepare incoming deck
	next_player.stop()
	next_player.stream = stream
	next_player.bus = _resolve_bus("Music")
	_active_bgm_player = next_player

	if fade_duration <= 0.0 and delay_sec <= 0.0:
		next_player.volume_db = volume_db
		next_player.play()
		return

	next_player.volume_db = BGM_SILENT_DB
	_bgm_fade_in_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)
	if delay_sec > 0.0:
		_bgm_fade_in_tween.tween_interval(delay_sec)
	_bgm_fade_in_tween.tween_callback(_start_bgm_playback.bind(next_player))
	if fade_duration <= 0.0:
		_bgm_fade_in_tween.tween_property(next_player, "volume_db", volume_db, 0.0)
	else:
		_bgm_fade_in_tween.tween_method(
			_apply_player_linear_gain.bind(next_player),
			0.0,
			target_gain,
			fade_duration
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func fade_out_bgm(fade_duration: float = 0.75) -> void:
	set_pause_muffle(false, true)
	_kill_tween(_bgm_fade_in_tween)
	_bgm_fade_in_tween = null

	var outgoing: AudioStreamPlayer = _active_bgm_player
	var other: AudioStreamPlayer = _bgm_player_b if outgoing == _bgm_player_a else _bgm_player_a
	if other != null and other != _fading_out_player and other.playing:
		other.stop()

	if outgoing == null or not outgoing.playing:
		_is_bgm_fading_out = false
		_fading_out_player = null
		return

	if fade_duration <= 0.0:
		outgoing.stop()
		_is_bgm_fading_out = false
		_fading_out_player = null
		return

	_start_fade_out_on(outgoing, fade_duration)


func stop_bgm() -> void:
	set_pause_muffle(false, true)
	_kill_tween(_bgm_fade_in_tween)
	_kill_tween(_bgm_fade_out_tween)
	_bgm_fade_in_tween = null
	_bgm_fade_out_tween = null
	_is_bgm_fading_out = false
	_fading_out_player = null
	if _bgm_player_a != null:
		_bgm_player_a.stop()
	if _bgm_player_b != null:
		_bgm_player_b.stop()


func stop_all_sfx() -> void:
	reset_pickup_throttles()
	stop_weather_ambience()
	if _sfx_container == null:
		return
	for child: Node in _sfx_container.get_children():
		if child is AudioStreamPlayer:
			var p: AudioStreamPlayer = child as AudioStreamPlayer
			p.stop()
			p.stream = null


func stop_gameplay_sfx() -> void:
	reset_pickup_throttles()
	stop_weather_ambience()
	if _sfx_container == null:
		return
	for child: Node in _sfx_container.get_children():
		if child is AudioStreamPlayer:
			var p: AudioStreamPlayer = child as AudioStreamPlayer
			if p.bus != &"SFX_UI":
				p.stop()
				p.stream = null


func play_surface_footstep(
	material_id: StringName,
	volume_db: float = -10.5,
	base_pitch: float = 1.0,
	_foot_parity: int = 0
) -> bool:
	if _footstep_cd_timer > 0.0:
		return false
	var bank_key: StringName = material_id if WORLD_FOOTSTEP_BANKS.has(material_id) else &"stone"
	var bank: Array = WORLD_FOOTSTEP_BANKS.get(bank_key, []) as Array
	if bank.is_empty():
		return false
	_footstep_cd_timer = FOOTSTEP_MIN_INTERVAL_SEC
	var last_idx: int = int(_last_footstep_var_by_mat.get(bank_key, -1))
	var idx: int = _rng.randi_range(0, bank.size() - 1)
	if bank.size() > 1 and idx == last_idx:
		idx = (idx + 1 + _rng.randi_range(0, bank.size() - 2)) % bank.size()
	_last_footstep_var_by_mat[bank_key] = idx
	var stream: AudioStream = bank[idx] as AudioStream
	# Keep footsteps natural & steady: NO artificial left/right pitch alternation ("变奏"),
	# only imperceptible ±1.2% organic micro-variance to prevent robotic phasing.
	play_sfx(stream, 0.012, volume_db, "SFX_Ambience", base_pitch)
	return true


func set_weather_ambience_levels(
	rain_level: float,
	wind_level: float,
	sand_level: float,
	enabled: bool = true
) -> void:
	if not enabled:
		_amb_target_gains["rain"] = 0.0
		_amb_target_gains["wind"] = 0.0
		_amb_target_gains["sand"] = 0.0
		return
	_amb_target_gains["rain"] = clampf(rain_level, 0.0, 1.0)
	_amb_target_gains["wind"] = clampf(wind_level, 0.0, 1.0)
	_amb_target_gains["sand"] = clampf(sand_level, 0.0, 1.0)


func stop_weather_ambience() -> void:
	for key: String in ["rain", "wind", "sand"]:
		_amb_target_gains[key] = 0.0
		_amb_current_gains[key] = 0.0
		var p: AudioStreamPlayer = _amb_players.get(key) as AudioStreamPlayer
		if p != null:
			p.stop()
			p.volume_db = BGM_SILENT_DB


func get_weather_ambience_gains() -> Dictionary:
	return _amb_current_gains.duplicate()


func _step_weather_ambience(delta: float) -> void:
	var rate: float = clampf(delta * 1.45, 0.0, 1.0)
	var pause_att: float = 0.35 if _is_pause_muffled else 1.0
	for key: String in ["rain", "wind", "sand"]:
		var tgt: float = float(_amb_target_gains.get(key, 0.0)) * pause_att
		var cur: float = float(_amb_current_gains.get(key, 0.0))
		cur = move_toward(cur, tgt, rate)
		_amb_current_gains[key] = cur
		var p: AudioStreamPlayer = _amb_players.get(key) as AudioStreamPlayer
		if p == null or p.stream == null:
			continue
		if cur <= 0.002:
			if p.playing:
				p.stop()
			p.volume_db = BGM_SILENT_DB
		else:
			var max_db: float = float(WEATHER_AMB_MAX_DB.get(key, -10.0))
			var lin: float = cur * db_to_linear(max_db)
			p.volume_db = linear_to_db(maxf(lin, BGM_MIN_LINEAR))
			if not p.playing:
				p.play()


func play_sfx_named(
	sfx_key: String,
	bus_name: String = "SFX",
	pitch_variance: float = 0.04,
	volume_db: float = 0.0,
	base_pitch: float = 1.0
) -> void:
	if not SFX_CLIPS.has(sfx_key):
		return
	var stream: AudioStream = SFX_CLIPS[sfx_key] as AudioStream
	play_sfx(stream, pitch_variance, volume_db, bus_name, base_pitch)


func play_pickup_chime() -> bool:
	if PICKUP_CHIMES.is_empty() or _core_chime_cd_timer > 0.0:
		return false
	_core_chime_cd_timer = CORE_CHIME_MIN_INTERVAL_SEC
	var count: int = PICKUP_CHIMES.size()
	var idx: int = clampi(_pickup_combo, 0, count - 1)
	_pickup_combo = (_pickup_combo + 1) % count
	_pickup_reset_timer = 0.85
	play_sfx(PICKUP_CHIMES[idx], 0.0, -4.5, "SFX")
	return true


func play_pickup_chime_step(step_idx: int) -> bool:
	if PICKUP_CHIMES.is_empty():
		return false
	var count: int = PICKUP_CHIMES.size()
	var idx: int = clampi(step_idx, 0, count - 1)
	_core_chime_cd_timer = CORE_CHIME_MIN_INTERVAL_SEC
	_pickup_combo = (idx + 1) % count
	_pickup_reset_timer = 0.85
	play_sfx(PICKUP_CHIMES[idx], 0.0, -4.2, "SFX")
	return true


func play_stardust_pickup() -> bool:
	if _stardust_cd_timer > 0.0 or not SFX_CLIPS.has("stardust_soft"):
		return false
	if _sfx_container == null:
		return false
	var count: int = _sfx_container.get_child_count()
	if count <= 0:
		return false
	_stardust_cd_timer = STARDUST_MIN_INTERVAL_SEC
	var pitch: float = STARDUST_PITCH_WAVE[_stardust_wave_step % STARDUST_PITCH_WAVE.size()]
	_stardust_wave_step = (_stardust_wave_step + 1) % STARDUST_PITCH_WAVE.size()
	_stardust_reset_timer = 0.65
	var stream: AudioStream = SFX_CLIPS["stardust_soft"] as AudioStream
	# Isolate stardust whispers to the tail 2 pool players so XP vacuums never steal combat/UI SFX
	# channels
	var tail_start: int = maxi(0, count - 2)
	var tail_span: int = maxi(1, count - tail_start)
	var slot_idx: int = tail_start + (_next_stardust_slot % tail_span)
	_next_stardust_slot = (_next_stardust_slot + 1) % tail_span
	var candidate: Node = _sfx_container.get_child(slot_idx)
	if candidate is AudioStreamPlayer:
		var player: AudioStreamPlayer = candidate as AudioStreamPlayer
		player.bus = _resolve_bus("SFX_Weapon")
		player.stream = stream
		player.volume_db = STARDUST_VOLUME_DB
		var jitter: float = _rng.randf_range(-0.02, 0.02)
		player.pitch_scale = maxf(0.25, pitch + jitter)
		player.play()
	return true


func play_sfx(
	stream: AudioStream,
	pitch_variance: float = 0.04,
	volume_db: float = 0.0,
	bus_name: String = "SFX",
	base_pitch: float = 1.0
) -> void:
	if stream == null or _sfx_container == null:
		return
	var count: int = _sfx_container.get_child_count()
	if count <= 0:
		return
	var main_pool_count: int = maxi(1, count - 2) if count >= 4 else count
	var candidate: Node = _sfx_container.get_child(_next_sfx_idx % main_pool_count)
	_next_sfx_idx = (_next_sfx_idx + 1) % main_pool_count
	if candidate is AudioStreamPlayer:
		var player: AudioStreamPlayer = candidate as AudioStreamPlayer
		player.bus = _resolve_bus(bus_name)
		player.stream = stream
		player.volume_db = volume_db
		var jitter: float = (
			_rng.randf_range(-pitch_variance, pitch_variance) if pitch_variance > 0.0 else 0.0
		)
		player.pitch_scale = maxf(0.25, base_pitch + jitter)
		player.play()


func _pick_next_bgm_player() -> AudioStreamPlayer:
	return _bgm_player_b if _active_bgm_player == _bgm_player_a else _bgm_player_a


func _start_fade_out_on(player: AudioStreamPlayer, fade_duration: float) -> void:
	_kill_tween(_bgm_fade_out_tween)
	if _fading_out_player != null and _fading_out_player != player:
		_fading_out_player.stop()
	_fading_out_player = player
	_is_bgm_fading_out = true
	var start_gain: float = _get_player_linear_gain(player)
	_bgm_fade_out_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)
	_bgm_fade_out_tween.tween_method(
		_apply_player_linear_gain.bind(player),
		start_gain,
		0.0,
		fade_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bgm_fade_out_tween.tween_callback(_finish_fade_out.bind(player))


func _finish_fade_out(player: AudioStreamPlayer) -> void:
	if player != null and player != _active_bgm_player:
		player.stop()
	elif player != null and _is_bgm_fading_out and _fading_out_player == player:
		player.stop()
	if _fading_out_player == player:
		_fading_out_player = null
		_is_bgm_fading_out = false


func _start_bgm_playback(player: AudioStreamPlayer) -> void:
	if player != null and player.stream != null:
		player.play()


func _get_player_linear_gain(player: AudioStreamPlayer) -> float:
	if player == null or player.volume_db <= BGM_SILENT_DB + 0.5:
		return 0.0
	return db_to_linear(player.volume_db)


func _apply_player_linear_gain(linear_gain: float, player: AudioStreamPlayer) -> void:
	if player == null:
		return
	if linear_gain <= BGM_MIN_LINEAR:
		player.volume_db = BGM_SILENT_DB
	else:
		player.volume_db = linear_to_db(linear_gain)


func _kill_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


func _resolve_bus(preferred_bus: String) -> StringName:
	if AudioServer.get_bus_index(preferred_bus) >= 0:
		return StringName(preferred_bus)
	return &"Master"
