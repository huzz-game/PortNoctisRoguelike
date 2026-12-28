class_name AnimSpec
extends RefCounted
## Precompiled integer frame-event table for official & Mod sprite animations (Stage S2).
## Compiles JSON clip definitions (`frame_count`, `fps`, `loop`, `events: {frame_idx: opcode}`)
## once at load time so combat hitboxes and animation frames never drift.

const EVENT_NONE: int = 0
const EVENT_HIT_FRAME: int = 1
const EVENT_CAST_RELEASE: int = 2
const EVENT_SFX_TRIGGER: int = 3
const EVENT_FOOTSTEP_DUST: int = 4

var clips: Dictionary = {}


static func _opcode_for_name(event_name: String) -> int:
	match event_name:
		"hit", "hit_frame":
			return EVENT_HIT_FRAME
		"cast", "cast_release":
			return EVENT_CAST_RELEASE
		"sfx", "sfx_frame":
			return EVENT_SFX_TRIGGER
		"dust", "footstep_dust":
			return EVENT_FOOTSTEP_DUST
		_:
			return EVENT_NONE


static func compile_from_dict(raw_clips: Dictionary) -> AnimSpec:
	var spec := AnimSpec.new()
	for raw_name: Variant in raw_clips.keys():
		var clip_name: StringName = StringName(str(raw_name))
		var cfg: Dictionary = raw_clips[raw_name] as Dictionary
		var frame_cnt: int = clampi(int(cfg.get("frames", 4)), 1, 64)
		var fps_val: float = clampf(float(cfg.get("fps", 8.0)), 1.0, 60.0)
		var is_loop: bool = bool(cfg.get("loop", true))
		var event_opcodes := PackedInt32Array()
		event_opcodes.resize(frame_cnt)
		event_opcodes.fill(EVENT_NONE)
		if cfg.has("hit_frame"):
			var hf: int = clampi(int(cfg["hit_frame"]), 0, frame_cnt - 1)
			event_opcodes[hf] = EVENT_HIT_FRAME
		if cfg.has("events") and typeof(cfg["events"]) == TYPE_DICTIONARY:
			var ev_map: Dictionary = cfg["events"] as Dictionary
			for k_var: Variant in ev_map.keys():
				var f_idx: int = clampi(int(str(k_var)), 0, frame_cnt - 1)
				event_opcodes[f_idx] = _opcode_for_name(str(ev_map[k_var]))
		spec.clips[clip_name] = {
			"frames": frame_cnt,
			"fps": fps_val,
			"loop": is_loop,
			"event_opcodes": event_opcodes,
		}
	return spec


func get_frame_event(clip_name: StringName, frame_idx: int) -> int:
	if not clips.has(clip_name):
		return EVENT_NONE
	var c: Dictionary = clips[clip_name] as Dictionary
	var ops: PackedInt32Array = c["event_opcodes"] as PackedInt32Array
	if frame_idx < 0 or frame_idx >= ops.size():
		return EVENT_NONE
	return ops[frame_idx]
