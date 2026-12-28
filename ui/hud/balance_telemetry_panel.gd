class_name BalanceTelemetryPanel
extends Control
## Real-time in-client combat & balance telemetry overlay (Scene-First).
## Displays live Normal TTK vs phase target, one-shot ratio, 10s spawn vs kill rate,
## active enemies, live DPS, and a 16-bar rolling enemy-pressure sparkline.

const BAR_TRACK_WIDTH: float = 280.0
const RATE_BAR_WIDTH: float = 248.0
const SPARK_MAX_HEIGHT: float = 32.0
const SPARK_MIN_HEIGHT: float = 3.0

const COLOR_OK: Color = Color(0.424, 0.898, 0.604, 1.0)
const COLOR_WARN: Color = Color(1.0, 0.361, 0.424, 1.0)
const COLOR_HIGH: Color = Color(1.0, 0.745, 0.322, 1.0)
const COLOR_WARMUP: Color = Color(0.549, 0.902, 0.961, 1.0)
const COLOR_GOLD: Color = Color(0.949, 0.788, 0.467, 1.0)
const COLOR_SILVER: Color = Color(0.910, 0.918, 0.949, 1.0)
const COLOR_MUTED: Color = Color(0.620, 0.659, 0.761, 1.0)

@onready var _phase_label: Label = $Panel/Margin/VBox/HeaderRow/PhaseLabel
@onready var _status_bg: ColorRect = $Panel/Margin/VBox/StatusRow/StatusBg
@onready var _status_dot: ColorRect = $Panel/Margin/VBox/StatusRow/StatusHBox/StatusDot
@onready var _status_label: Label = $Panel/Margin/VBox/StatusRow/StatusHBox/StatusLabel

@onready var _ttk_value_label: Label = $Panel/Margin/VBox/TtkHeader/TtkValueLabel
@onready var _ttk_fill: ColorRect = $Panel/Margin/VBox/TtkTrack/TtkFill
@onready var _ttk_target_tick: ColorRect = $Panel/Margin/VBox/TtkTrack/TtkTargetTick
@onready var _one_shot_label: Label = $Panel/Margin/VBox/OneShotRow/OneShotValue

@onready var _rate_value_label: Label = $Panel/Margin/VBox/RateHeader/RateValueLabel
@onready var _spawn_fill: ColorRect = $Panel/Margin/VBox/SpawnRateRow/SpawnTrack/SpawnFill
@onready var _kill_fill: ColorRect = $Panel/Margin/VBox/KillRateRow/KillTrack/KillFill

@onready var _active_label: Label = $Panel/Margin/VBox/SummaryRow/ActiveLabel
@onready var _dps_label: Label = $Panel/Margin/VBox/SummaryRow/DpsLabel
@onready var _spark_bars: Array[ColorRect] = [
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar0 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar1 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar2 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar3 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar4 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar5 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar6 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar7 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar8 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar9 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar10 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar11 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar12 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar13 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar14 as ColorRect,
	$Panel/Margin/VBox/SparkFrame/SparkBars/Bar15 as ColorRect,
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var phase_name: String = str(snap.get("phase_name", "P1 初潮起势"))
	var target_ttk: float = maxf(0.2, float(snap.get("target_ttk", 1.30)))
	var ttk_avg: float = float(snap.get("normal_ttk_avg", -1.0))
	var one_shot_pct: float = float(snap.get("one_shot_pct", 0.0))
	var spawn_rate: float = float(snap.get("spawn_rate", 0.0))
	var kill_rate: float = float(snap.get("kill_rate", 0.0))
	var dps_10s: float = float(snap.get("dps_10s", 0.0))
	var active_n: int = int(snap.get("active_enemies", 0))
	var active_cap: int = maxi(1, int(snap.get("active_cap", 22)))
	var status_code: StringName = StringName(str(snap.get("status_code", "warmup")))
	var status_text: String = str(snap.get("status_text", "采样中 · 等待接战"))

	_phase_label.text = phase_name
	var status_color: Color = _color_for_status(status_code)
	_status_dot.color = status_color
	_status_label.text = status_text
	_status_label.self_modulate = status_color
	_status_bg.color = Color(status_color.r, status_color.g, status_color.b, 0.14)

	var max_ttk_scale: float = maxf(2.0, target_ttk * 1.8)
	var target_ratio: float = clampf(target_ttk / max_ttk_scale, 0.05, 0.96)
	_ttk_target_tick.position.x = roundf(target_ratio * BAR_TRACK_WIDTH)
	if ttk_avg < 0.0:
		_ttk_value_label.text = "-- / 目标 %.2fs" % target_ttk
		_ttk_value_label.self_modulate = COLOR_MUTED
		_ttk_fill.size.x = 0.0
	else:
		_ttk_value_label.text = "%.2fs / 目标 %.2fs" % [ttk_avg, target_ttk]
		var ttk_ratio: float = clampf(ttk_avg / max_ttk_scale, 0.02, 1.0)
		_ttk_fill.size.x = roundf(ttk_ratio * BAR_TRACK_WIDTH)
		var ttk_bad: bool = ttk_avg < target_ttk * 0.35
		_ttk_fill.color = COLOR_WARN if ttk_bad else COLOR_OK
		_ttk_value_label.self_modulate = COLOR_WARN if ttk_bad else COLOR_SILVER

	_one_shot_label.text = "%d%%" % int(round(one_shot_pct))
	_one_shot_label.self_modulate = COLOR_WARN if one_shot_pct >= 50.0 else COLOR_GOLD

	_rate_value_label.text = "刷 %.1f/s · 杀 %.1f/s" % [spawn_rate, kill_rate]
	var rate_scale: float = maxf(3.0, maxf(spawn_rate, kill_rate) * 1.2)
	_spawn_fill.size.x = roundf(clampf(spawn_rate / rate_scale, 0.0, 1.0) * RATE_BAR_WIDTH)
	_kill_fill.size.x = roundf(clampf(kill_rate / rate_scale, 0.0, 1.0) * RATE_BAR_WIDTH)
	var empty_warn: bool = status_code == &"warn_empty"
	_kill_fill.color = COLOR_WARN if empty_warn else COLOR_GOLD

	_active_label.text = "同屏 %d / %d" % [active_n, active_cap]
	_active_label.self_modulate = COLOR_WARN if (
		active_n <= 4
		and status_code != &"warmup"
	) else COLOR_SILVER
	_dps_label.text = "DPS %d" % int(round(dps_10s))

	var history: Array = snap.get("history_bars", []) as Array
	var bar_max: int = maxi(8, active_cap)
	for i: int in range(_spark_bars.size()):
		var bar: ColorRect = _spark_bars[i]
		var val: int = int(history[i]) if i < history.size() else -1
		if val < 0:
			bar.custom_minimum_size = Vector2(12.0, 2.0)
			bar.color = Color(0.22, 0.27, 0.38, 0.45)
			continue
		var ratio: float = clampf(float(val) / float(bar_max), 0.0, 1.0)
		var h: float = maxf(SPARK_MIN_HEIGHT, roundf(ratio * SPARK_MAX_HEIGHT))
		bar.custom_minimum_size = Vector2(12.0, h)
		if val <= 3:
			bar.color = Color(COLOR_WARN.r, COLOR_WARN.g, COLOR_WARN.b, 0.85)
		elif val >= int(round(float(active_cap) * 0.85)):
			bar.color = Color(COLOR_HIGH.r, COLOR_HIGH.g, COLOR_HIGH.b, 0.92)
		else:
			bar.color = Color(COLOR_OK.r, COLOR_OK.g, COLOR_OK.b, 0.88)


func _color_for_status(code: StringName) -> Color:
	match code:
		&"warn_oneshot", &"warn_empty":
			return COLOR_WARN
		&"warn_overwhelm":
			return COLOR_HIGH
		&"ok":
			return COLOR_OK
		_:
			return COLOR_WARMUP
