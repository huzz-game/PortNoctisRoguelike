class_name AudioSpec
extends RefCounted
## Declarative SFX specification with hard-locked AudioServer bus routing by owner category.
## Prevents Mod weapons from hijacking `SFX_Priority` (BGM ducking) or normal mobs from spamming
## skill SFX.

const OWNER_PLAYER_WEAPON: StringName = &"player_weapon"
const OWNER_COMBAT_IMPACT: StringName = &"combat_impact"
const OWNER_NORMAL_MOB: StringName = &"normal_mob"
const OWNER_ELITE_SKILL: StringName = &"elite_skill"
const OWNER_BOSS_PRIORITY: StringName = &"boss_priority"
const OWNER_UI: StringName = &"ui"

const HERO_RESERVED_SFX_KEYS: Array[String] = [
	"dash",
	"overload",
	"meteor_impact",
	"sonic_orb_shatter",
	"fire_bolt",
	"levelup",
]

const MIN_INTERVAL_FLOOR_SEC: float = 0.045
const MAX_VOLUME_DB: float = 2.0
const MIN_VOLUME_DB: float = -36.0

var audio_id: StringName = &""
var owner_kind: StringName = OWNER_PLAYER_WEAPON
var sfx_key: String = ""
var custom_stream: AudioStream = null
var resolved_bus: StringName = &"SFX_Weapon"
var volume_db: float = -3.0
var pitch_jitter: float = 0.04
var base_pitch: float = 1.0
var min_interval_sec: float = 0.08
var max_polyphony: int = 3
var enabled: bool = true

static var _last_play_sec_by_id: Dictionary = {}


static func reset_throttles() -> void:
	_last_play_sec_by_id.clear()


static func resolve_locked_bus(p_owner_kind: StringName) -> StringName:
	match p_owner_kind:
		OWNER_PLAYER_WEAPON:
			return &"SFX_Weapon"
		OWNER_COMBAT_IMPACT:
			return &"SFX_Impact"
		OWNER_ELITE_SKILL:
			return &"SFX"
		OWNER_BOSS_PRIORITY:
			return &"SFX_Priority"
		OWNER_UI:
			return &"SFX_UI"
		OWNER_NORMAL_MOB:
			return &""
		_:
			return &"SFX_Weapon"


static func compile_from_dict(raw: Dictionary, p_owner_kind: StringName) -> Dictionary:
	var errors: Array[String] = []
	var spec := AudioSpec.new()
	spec.owner_kind = p_owner_kind
	spec.audio_id = StringName(str(raw.get("id", raw.get("sfx_key", "sfx"))))
	spec.sfx_key = str(raw.get("sfx_key", ""))
	spec.volume_db = clampf(float(raw.get("volume_db", -3.0)), MIN_VOLUME_DB, MAX_VOLUME_DB)
	spec.pitch_jitter = clampf(float(raw.get("pitch_jitter", 0.04)), 0.0, 0.20)
	spec.base_pitch = clampf(float(raw.get("base_pitch", 1.0)), 0.50, 1.80)
	spec.min_interval_sec = maxf(MIN_INTERVAL_FLOOR_SEC, float(raw.get("min_interval_sec", 0.08)))
	spec.max_polyphony = clampi(int(raw.get("max_polyphony", 3)), 1, 6)

	if p_owner_kind == OWNER_NORMAL_MOB:
		spec.enabled = false
		spec.resolved_bus = &""
		errors.append(
			"Normal-tier mobs are forbidden from configuring skill SFX (Port Noctis Signal Budget)."
		)
		return {"ok": false, "spec": spec, "errors": errors}

	if raw.has("bus"):
		var requested_bus: String = str(raw.get("bus", ""))
		if requested_bus == "SFX_Priority" and p_owner_kind != OWNER_BOSS_PRIORITY:
			errors.append(
				"Owner '%s' cannot request SFX_Priority (reserved strictly for boss phase & lethal alerts)."
				% String(p_owner_kind)
			)
		elif requested_bus in ["Master", "Music"]:
			errors.append("SFX cannot route directly to '%s' bus." % requested_bus)

	if (
		p_owner_kind in [OWNER_ELITE_SKILL, OWNER_BOSS_PRIORITY]
		and spec.sfx_key in HERO_RESERVED_SFX_KEYS
	):
		errors.append("Enemy skill AudioSpec cannot borrow hero starlight SFX '%s'." % spec.sfx_key)

	spec.resolved_bus = resolve_locked_bus(p_owner_kind)
	if raw.has("stream") and raw["stream"] is AudioStream:
		spec.custom_stream = raw["stream"] as AudioStream

	return {
		"ok": errors.is_empty(),
		"spec": spec,
		"errors": errors,
	}


static func load_external_audio_bytes(raw_bytes: PackedByteArray, ext: String) -> Dictionary:
	## Safe sandboxed WAV/OGG decoder without `ResourceLoader` (blocks `.tres/.gd` injection).
	if raw_bytes.is_empty() or raw_bytes.size() > 2097152:
		return {"ok": false, "error": "Audio buffer empty or exceeds 2 MB SFX cap."}
	var lower_ext: String = ext.to_lower().trim_prefix(".")
	if lower_ext == "wav":
		var wav: AudioStreamWAV = AudioStreamWAV.load_from_buffer(raw_bytes)
		if wav == null:
			return {"ok": false, "error": "Failed to decode WAV buffer."}
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return {"ok": true, "stream": wav}
	if lower_ext == "ogg":
		var ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(raw_bytes)
		if ogg == null:
			return {"ok": false, "error": "Failed to decode OGG Vorbis buffer."}
		ogg.loop = false
		return {"ok": true, "stream": ogg}
	return {
		"ok": false, "error": "Unsupported audio extension '%s' (only .wav / .ogg allowed)." % lower_ext
	}


static func try_play(spec: AudioSpec, audio_mgr: Node, sim_time_sec: float) -> bool:
	if spec == null or not spec.enabled or spec.resolved_bus == &"":
		return false
	var key: StringName = spec.audio_id if spec.audio_id != &"" else StringName(spec.sfx_key)
	var prev_t: float = float(_last_play_sec_by_id.get(key, -999.0))
	if sim_time_sec >= prev_t and (sim_time_sec - prev_t) < spec.min_interval_sec:
		return false
	_last_play_sec_by_id[key] = sim_time_sec
	if audio_mgr == null:
		return true
	if spec.custom_stream != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.call(
			"play_sfx",
			spec.custom_stream,
			spec.pitch_jitter,
			spec.volume_db,
			String(spec.resolved_bus),
			spec.base_pitch
		)
		return true
	if not spec.sfx_key.is_empty() and audio_mgr.has_method("play_sfx_named"):
		audio_mgr.call(
			"play_sfx_named",
			spec.sfx_key,
			String(spec.resolved_bus),
			spec.pitch_jitter,
			spec.volume_db,
			spec.base_pitch
		)
		return true
	return false
