class_name HubGuideHud
extends PanelContainer
## Compact top-right icon-first Map Entry [M] + Quest Chips for non-combat Hub scenes.
## Replaces the legacy top-center text wall: displays at most 1-2 short icon chips + always-visible
## [M] Map entry button. Hovering any chip shows unified PixelTooltip; clicking opens WorldMapOverlay
## straight onto the Harbor Plan or Sea Map focused on the active target.

signal map_open_requested(preferred_layer: StringName, anchor_id: StringName)

const ICON_BEACON: Texture2D = preload("res://ui/theme/textures/ui_ptr_beacon_24x24.png")
const ICON_RELIQUARY: Texture2D = preload("res://ui/theme/textures/ui_ptr_reliquary_24x24.png")
const ICON_RIFT: Texture2D = preload("res://ui/theme/textures/ui_ptr_rift_24x24.png")
const ICON_BOSS: Texture2D = preload("res://ui/theme/textures/ui_ptr_boss_24x24.png")
const ICON_ALTAR: Texture2D = preload("res://ui/theme/textures/ui_ptr_altar_24x24.png")
const ICON_VIAL: Texture2D = preload("res://ui/theme/textures/diegetic/ui_vial_slot_32x32.png")
const ICON_WAX_OPEN: Texture2D = preload("res://ui/theme/textures/diegetic/ui_wax_seal_open_24x24.png")
const ICON_LANTERN: Texture2D = preload("res://ui/theme/textures/ui_sun_lantern_lit_24x24.png")
const ICON_COMPASS: Texture2D = preload("res://ui/theme/textures/cursor_star_compass_32x32.png")

@export var hub_id: String = "h1_starfall_tavern"

var _tooltip: PixelTooltip = null
var _primary_entry: Dictionary = {}
var _secondary_entry: Dictionary = {}
var _pulse_time: float = 0.0
var _map_pulse_active: bool = true

@onready var _main_chip_btn: Button = $TopRightRow/ChipsCol/MainChipBtn
@onready var _main_icon: TextureRect = $TopRightRow/ChipsCol/MainChipBtn/HBox/Icon
@onready var _goal_label: Label = $TopRightRow/ChipsCol/MainChipBtn/HBox/GoalLabel
@onready var _main_prog_label: Label = $TopRightRow/ChipsCol/MainChipBtn/HBox/ProgressLabel
@onready var _sub_chip_btn: Button = $TopRightRow/ChipsCol/SubChipBtn
@onready var _sub_icon: TextureRect = $TopRightRow/ChipsCol/SubChipBtn/HBox/Icon
@onready var _sub_title_label: Label = $TopRightRow/ChipsCol/SubChipBtn/HBox/TitleLabel
@onready var _sub_prog_label: Label = $TopRightRow/ChipsCol/SubChipBtn/HBox/ProgressLabel
@onready var _hint_label: Label = $TopRightRow/ChipsCol/HintLabel
@onready var _map_btn: Button = $TopRightRow/MapBtn
@onready var _map_pulse: Panel = $TopRightRow/MapBtn/PulseBorder


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _main_chip_btn != null:
		_main_chip_btn.pressed.connect(_on_main_chip_pressed)
		_main_chip_btn.mouse_entered.connect(_on_main_chip_hovered)
		_main_chip_btn.mouse_exited.connect(_hide_tooltip)
	if _sub_chip_btn != null:
		_sub_chip_btn.pressed.connect(_on_sub_chip_pressed)
		_sub_chip_btn.mouse_entered.connect(_on_sub_chip_hovered)
		_sub_chip_btn.mouse_exited.connect(_hide_tooltip)
	if _map_btn != null:
		_map_btn.pressed.connect(_on_map_btn_pressed)
		_map_btn.mouse_entered.connect(_on_map_btn_hovered)
		_map_btn.mouse_exited.connect(_hide_tooltip)
	refresh_guide(hub_id)


func _process(delta: float) -> void:
	if not visible or _map_pulse == null:
		return
	_pulse_time += delta
	if _map_pulse_active:
		var a: float = 0.25 + 0.65 * (0.5 + 0.5 * sin(_pulse_time * 3.6))
		_map_pulse.modulate.a = a
		_map_pulse.visible = true
	else:
		_map_pulse.visible = false


func bind_tooltip(tip: PixelTooltip) -> void:
	_tooltip = tip


func set_objective_text(txt: String) -> void:
	if _goal_label != null:
		_goal_label.text = txt


func set_hint_text(txt: String) -> void:
	if _hint_label != null:
		_hint_label.text = txt
		_hint_label.visible = false


func refresh_guide(target_hub_id: String = "") -> Dictionary:
	if not target_hub_id.is_empty():
		hub_id = target_hub_id
	var obj: Dictionary = HubQuestDirector.get_hub_objective(hub_id)
	var entries: Array[Dictionary] = QuestLedger.get_active_entries(hub_id)
	_primary_entry = entries[0] if entries.size() >= 1 else {}
	_secondary_entry = entries[1] if entries.size() >= 2 else {}

	if not _primary_entry.is_empty():
		var is_gold: bool = (
			bool(_primary_entry.get("is_turn_in_ready", false))
			or (_primary_entry.get("icon_kind", &"") as StringName) == QuestLedger.ICON_EXCLAIM
			or (_primary_entry.get("icon_kind", &"") as StringName) == QuestLedger.ICON_BEACON
		)
		if _main_icon != null:
			_main_icon.texture = _icon_for_kind(_primary_entry.get("icon_kind", QuestLedger.ICON_BEACON) as StringName)
		if _goal_label != null:
			_goal_label.text = str(_primary_entry.get("short_title", "探索港湾"))
			_goal_label.modulate = Color(1.0, 0.94, 0.65, 1.0) if is_gold else Color(0.86, 0.93, 1.0, 1.0)
		if _main_prog_label != null:
			var ptxt: String = str(_primary_entry.get("progress_text", ""))
			_main_prog_label.text = ptxt
			_main_prog_label.visible = not ptxt.is_empty()
			_main_prog_label.modulate = Color(1.0, 0.88, 0.44, 1.0) if is_gold else Color(0.55, 0.88, 0.96, 1.0)
		if _main_chip_btn != null:
			_main_chip_btn.visible = true
		_map_pulse_active = true
	else:
		if _main_chip_btn != null:
			_main_chip_btn.visible = false
		_map_pulse_active = false

	if _sub_chip_btn != null:
		if not _secondary_entry.is_empty():
			_sub_chip_btn.visible = true
			var s_ready: bool = bool(_secondary_entry.get("is_turn_in_ready", false))
			if _sub_icon != null:
				_sub_icon.texture = _icon_for_kind(_secondary_entry.get("icon_kind", QuestLedger.ICON_IN_PROGRESS) as StringName)
			if _sub_title_label != null:
				_sub_title_label.text = str(_secondary_entry.get("short_title", "悬赏考核"))
				_sub_title_label.modulate = Color(1.0, 0.92, 0.56, 1.0) if s_ready else Color(0.82, 0.88, 0.96, 0.96)
			if _sub_prog_label != null:
				_sub_prog_label.text = str(_secondary_entry.get("progress_text", ""))
				_sub_prog_label.modulate = Color(1.0, 0.88, 0.44, 1.0) if s_ready else Color(0.55, 0.88, 0.96, 1.0)
		else:
			_sub_chip_btn.visible = false

	return obj


static func _icon_for_kind(kind: StringName) -> Texture2D:
	match kind:
		QuestLedger.ICON_EXCLAIM:
			return ICON_LANTERN
		QuestLedger.ICON_TURN_IN:
			return ICON_WAX_OPEN
		QuestLedger.ICON_ALCHEMY:
			return ICON_VIAL
		QuestLedger.ICON_WORKSHOP:
			return ICON_RELIQUARY
		QuestLedger.ICON_VAULT:
			return ICON_RIFT
		QuestLedger.ICON_BOSS:
			return ICON_BOSS
		QuestLedger.ICON_MECHANISM:
			return ICON_ALTAR
		QuestLedger.ICON_IN_PROGRESS:
			return ICON_RELIQUARY
		_:
			return ICON_BEACON


func _on_main_chip_pressed() -> void:
	_hide_tooltip()
	var layer: StringName = _primary_entry.get("map_layer", &"world") as StringName
	var anchor: StringName = _primary_entry.get("map_anchor_id", &"port_noctis_tavern") as StringName
	map_open_requested.emit(layer, anchor)


func _on_sub_chip_pressed() -> void:
	_hide_tooltip()
	var layer: StringName = _secondary_entry.get("map_layer", &"world") as StringName
	var anchor: StringName = _secondary_entry.get("map_anchor_id", &"port_noctis_tavern") as StringName
	map_open_requested.emit(layer, anchor)


func _on_map_btn_pressed() -> void:
	_hide_tooltip()
	_map_pulse_active = false
	var anchor: StringName = _primary_entry.get("map_anchor_id", &"port_noctis_tavern") as StringName
	map_open_requested.emit(&"world", anchor)


func _on_main_chip_hovered() -> void:
	_show_entry_tooltip(_main_chip_btn, _primary_entry)


func _on_sub_chip_hovered() -> void:
	_show_entry_tooltip(_sub_chip_btn, _secondary_entry)


func _on_map_btn_hovered() -> void:
	if _tooltip == null:
		return
	_tooltip.show_for_anchor(
		_map_btn,
		{
			"icon": ICON_COMPASS,
			"title": "无日港 · 东海星图",
			"title_color": Color(1.0, 0.92, 0.56, 1.0),
			"subtitle": "快捷键 [M] / [Tab]",
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": "查看已解锁海域、机关状态与探索路径；滚轮或 +/- 缩放，迷雾随游戏进度自动驱散。",
		},
		true
	)


func _show_entry_tooltip(anchor_ctrl: Control, entry: Dictionary) -> void:
	if _tooltip == null or anchor_ctrl == null or entry.is_empty():
		return
	var is_ready: bool = bool(entry.get("is_turn_in_ready", false))
	_tooltip.show_for_anchor(
		anchor_ctrl,
		{
			"icon": _icon_for_kind(entry.get("icon_kind", QuestLedger.ICON_BEACON) as StringName),
			"title": str(entry.get("detail_title", entry.get("short_title", ""))),
			"title_color": Color(1.0, 0.92, 0.56, 1.0) if is_ready else Color(0.88, 0.94, 1.0, 1.0),
			"subtitle": str(entry.get("detail_subtitle", "")),
			"subtitle_color": Color(0.549, 0.878, 0.922, 1.0),
			"body": str(entry.get("detail_body", "")),
			"stats": "点击芯片立即在地图上定位",
			"stats_color": Color(1.0, 0.86, 0.44, 1.0),
		},
		true
	)


func _hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.hide_tooltip()
