class_name MacroWorldFSM
extends RefCounted
## Macro 6-Era World State Machine for Port Noctis.
## Governs non-regressive global world tone (sky tint, Star-Core spire condition,
## town security posture, and Era-level narrative gates) while delegating fine-grained
## story, NPC, and skill unlock conditions to StoryRuleEngine.

enum Era {
	ERA_0_PROLOGUE = 0,
	ERA_1_SHALLOWS_AWAKENING = 1,
	ERA_2_MIST_CONSPIRACY = 2,
	ERA_3_CRATER_CRISIS = 3,
	ERA_4_CRIMSON_FRACTURE = 4,
	ERA_5_DAWN_ECHO = 5,
}

const ERA_IDS: Dictionary = {
	Era.ERA_0_PROLOGUE: &"era_0_prologue",
	Era.ERA_1_SHALLOWS_AWAKENING: &"era_1_shallows_awakening",
	Era.ERA_2_MIST_CONSPIRACY: &"era_2_mist_conspiracy",
	Era.ERA_3_CRATER_CRISIS: &"era_3_crater_crisis",
	Era.ERA_4_CRIMSON_FRACTURE: &"era_4_crimson_fracture",
	Era.ERA_5_DAWN_ECHO: &"era_5_dawn_echo",
}

const ERA_SPECS: Dictionary = {
	Era.ERA_0_PROLOGUE: {
		"title": "序幕 · 北门初光",
		"core_stage": 1,
		"ambient_tint": Color(0.95, 0.92, 1.0, 1.0),
		"rewind_to_eve": false,
		"desc": "永夜三百年，23:45。主核黯金微亮，阿曜推开落星酒馆北门。",
	},
	Era.ERA_1_SHALLOWS_AWAKENING: {
		"title": "第一幕 · 浅滩暗潮",
		"core_stage": 1,
		"ambient_tint": Color(0.96, 0.94, 1.0, 1.0),
		"rewind_to_eve": false,
		"desc": "北门灯闸一夜生锈，炼金角亮起炉火。近岸暗潮之下，旧港的旧账露了角。",
	},
	Era.ERA_2_MIST_CONSPIRACY: {
		"title": "第二幕 · 雾海疑云",
		"core_stage": 2,
		"ambient_tint": Color(0.86, 0.92, 1.0, 1.0),
		"rewind_to_eve": false,
		"desc": "海市散去，沉舟雾湾露出退潮水道。十五年前的残船与议会的暗锁，全摆上了明面。",
	},
	Era.ERA_3_CRATER_CRISIS: {
		"title": "第三幕 · 黑曜裂谷",
		"core_stage": 3,
		"ambient_tint": Color(0.94, 0.84, 0.98, 1.0),
		"rewind_to_eve": false,
		"desc": "雾湾破封，议会戒严坠坑航道。黑曜裂谷底下，沉闷的震动一阵紧过一阵。",
	},
	Era.ERA_4_CRIMSON_FRACTURE: {
		"title": "第四幕 · 猩红裂穹",
		"core_stage": 4,
		"ambient_tint": Color(1.0, 0.72, 0.76, 1.0),
		"rewind_to_eve": false,
		"desc": "主核爬满黑红裂纹，旧星盘在砖下隐隐搏动。全城戒严，零点后的深海祭坛亮起了光。",
	},
	Era.ERA_5_DAWN_ECHO: {
		"title": "破晓之后 · 终战前夜",
		"core_stage": 4,
		"ambient_tint": Color(1.0, 0.74, 0.78, 1.0),
		"rewind_to_eve": true,
		"rewind_badge": "当前锚点：终战前夜（破晓已记入港史）",
		"desc": "破晓结局已落档；港口与海图暂停在终战前夜，随时可再赴渊口或挑战无尽潮。",
	},
}


static func evaluate_era(bb: WorldBlackboard) -> int:
	if bb == null:
		return Era.ERA_0_PROLOGUE
	if (
		bool(bb.get_fact("flag.ending_b_done", false))
		or bool(bb.get_fact("flag.ending_c_done", false))
	):
		return Era.ERA_5_DAWN_ECHO
	if bool(bb.get_fact("flag.post_ending_a", false)):
		return Era.ERA_4_CRIMSON_FRACTURE
	if bool(bb.get_fact("flag.cleared.wreckmist_bay", false)):
		return Era.ERA_3_CRATER_CRISIS
	if bool(bb.get_fact("flag.cleared.wisteria_shallows", false)):
		return Era.ERA_2_MIST_CONSPIRACY
	var rank: int = int(bb.get_fact("state.bounty_rank", 10))
	if int(bb.get_fact("stat.night_count", 0)) >= 1 or rank <= 9:
		return Era.ERA_1_SHALLOWS_AWAKENING
	return Era.ERA_0_PROLOGUE


static func get_era_id(era: int) -> StringName:
	return ERA_IDS.get(era, &"era_0_prologue") as StringName


static func get_era_spec(era: int) -> Dictionary:
	return (ERA_SPECS.get(era, ERA_SPECS[Era.ERA_0_PROLOGUE]) as Dictionary).duplicate(true)
