class_name MarrowData
extends Resource
## Data-driven definition for an event-exclusive Tempered Marrow (淬火星髓).
## Binds to `StatusRegistry` via `registered_status_id` (supporting both M01..M05 and Mod Marrows).

enum StatusKind {
	SLOW = 0,
	VULN = 1,
	BURN = 2,
	FREEZE = 3,
	STUN = 4,
	CUSTOM = 5,
}

@export var marrow_id: StringName = &"m01_frost_dew"
@export var display_name: String = "紫霜髓"
@export var awaken_suffix: String = "霜露"
@export var status_kind: StatusKind = StatusKind.SLOW
@export var trial_title: String = "寒雾浮桥"
@export var short_desc: String = "附着紫霜缓速，大幅降低敌方移速"
@export var card_delta_line: String = "星髓淬变：附着【霜露缓速】(-35%移速)"
@export var icon: Texture2D = null
@export var accent_color: Color = Color(0.68, 0.88, 1.0, 1.0)
@export var base_proc_chance: float = 0.45
@export var duration_sec: float = 2.6
@export var magnitude: float = 0.35
@export var purity: int = 1
@export var flawless_desc: String = ""

var registered_status_id: StringName = &""
var bonus_arc_atk_mult: float = 0.0


func create_flawless_copy() -> MarrowData:
	var copy: MarrowData = duplicate(true) as MarrowData
	copy.purity = 2
	copy.bonus_arc_atk_mult = maxf(copy.bonus_arc_atk_mult, 0.65)
	if not copy.display_name.ends_with("·无瑕"):
		copy.display_name = "%s·无瑕" % copy.display_name
	if not copy.flawless_desc.is_empty():
		copy.card_delta_line = copy.flawless_desc
	elif not copy.card_delta_line.contains("无瑕"):
		copy.card_delta_line = "%s [无瑕II强化]" % copy.card_delta_line
	return copy


func get_effective_status_id() -> StringName:
	if registered_status_id != &"":
		return registered_status_id
	match status_kind:
		StatusKind.SLOW:
			return &"marrow_slow"
		StatusKind.VULN:
			return &"marrow_vuln"
		StatusKind.BURN:
			return &"marrow_burn"
		StatusKind.FREEZE:
			return &"marrow_freeze"
		StatusKind.STUN:
			return &"marrow_stun"
	return &""
