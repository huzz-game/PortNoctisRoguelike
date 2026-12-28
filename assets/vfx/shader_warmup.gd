class_name ShaderWarmup
extends Control
## Grouped Scene-First GPU shader pre-warmer for gl_compatibility / opengl3_angle.
## Supports per-room warmup groups (&"boot", &"tavern", &"battle") and either automatic
## per-frame progression (`auto_run = true`) or explicit curtain-driven stepping (`step_swatch()`).

signal warmup_completed

static var _warmed_groups: Dictionary = {}
static var _group_cursors: Dictionary = {}
static var _group_totals: Dictionary = {}
static var _paused_for_transition: bool = false
static var _extra_group_materials: Dictionary = {}
static var _extra_group_cursors: Dictionary = {}

@export var warmup_group: StringName = &"boot"
@export var initial_wait_frames: int = 0
@export var auto_run: bool = true

var _swatches: Array[CanvasItem] = []
var _swatch_materials: Array[Material] = []
var _sub_swatch_materials: Dictionary = {}
var _wait_frames: int = 0
var _active_swatch_idx: int = -1


static func set_paused(paused: bool) -> void:
	_paused_for_transition = paused


static func is_paused() -> bool:
	return _paused_for_transition


static func is_group_warmed(group_id: StringName) -> bool:
	return bool(_warmed_groups.get(group_id, false))


static func is_warmed() -> bool:
	return is_group_warmed(&"boot")


static func get_group_cursor(group_id: StringName) -> int:
	return int(_group_cursors.get(group_id, 0))


static func get_warmed_cursor(group_id: StringName = &"boot") -> int:
	return get_group_cursor(group_id)


static func get_group_progress_ratio(group_id: StringName) -> float:
	if is_group_warmed(group_id):
		return 1.0
	var total: int = int(_group_totals.get(group_id, 0))
	if total <= 0:
		return 0.0
	return clampf(float(get_group_cursor(group_id)) / float(total), 0.0, 1.0)


func get_current_group_progress() -> float:
	return get_group_progress_ratio(warmup_group)


static func get_progress_ratio() -> float:
	return get_group_progress_ratio(&"boot")


static func reset_state_for_tests() -> void:
	_warmed_groups.clear()
	_group_cursors.clear()
	_group_totals.clear()
	_paused_for_transition = false
	_extra_group_materials.clear()
	_extra_group_cursors.clear()


static func clear_extra_materials() -> void:
	_extra_group_materials.clear()
	_extra_group_cursors.clear()


static func register_extra_material(group_id: StringName, mat: Material) -> void:
	## Registers active Mod / VisualSpec shared materials so `RoomTransitionCurtain` compiles
	## them frame-by-frame during curtain hold and releases references afterward (0 hitch, 0 Node.new()
	## ).
	if group_id == &"" or mat == null:
		return
	if not _extra_group_materials.has(group_id):
		_extra_group_materials[group_id] = []
	var arr: Array = _extra_group_materials[group_id] as Array
	if not arr.has(mat):
		arr.append(mat)
		_warmed_groups.erase(group_id)


static func get_extra_material_count(group_id: StringName) -> int:
	if not _extra_group_materials.has(group_id):
		return 0
	return (_extra_group_materials[group_id] as Array).size()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wait_frames = maxi(0, initial_wait_frames)
	for child: Node in get_children():
		if child is CanvasItem:
			var item: CanvasItem = child as CanvasItem
			item.visible = false
			_swatches.append(item)
			_swatch_materials.append(item.material)
			item.material = null
			for sub: Node in item.get_children():
				if sub is CanvasItem:
					var sub_ci: CanvasItem = sub as CanvasItem
					if sub_ci.material != null:
						_sub_swatch_materials[sub_ci.get_instance_id()] = sub_ci.material
						sub_ci.material = null
	if _swatches.size() > 0:
		_group_totals[warmup_group] = _swatches.size()
	if is_group_warmed(warmup_group) or _swatches.is_empty():
		_release_all_swatch_materials()
		visible = false
		set_process(false)
		return
	if get_group_cursor(warmup_group) >= _swatches.size():
		_warmed_groups[warmup_group] = true
		_release_all_swatch_materials()
		visible = false
		set_process(false)
		return
	var run_auto: bool = auto_run and DisplayServer.get_name() != "headless"
	visible = run_auto
	set_process(run_auto)


func _configure_swatch_at(idx: int) -> void:
	if idx < 0 or idx >= _swatches.size():
		return
	var item: CanvasItem = _swatches[idx]
	if idx < _swatch_materials.size() and _swatch_materials[idx] != null:
		item.material = _swatch_materials[idx]
	for sub: Node in item.get_children():
		if sub is CanvasItem:
			var sub_ci: CanvasItem = sub as CanvasItem
			var saved_mat: Material = _sub_swatch_materials.get(sub_ci.get_instance_id(), null) as Material
			if saved_mat != null:
				sub_ci.material = saved_mat
	if item is TileMapLayer:
		var tm: TileMapLayer = item as TileMapLayer
		if tm.tile_set != null and tm.tile_set.get_source_count() > 0:
			tm.set_cell(Vector2i(0, 0), tm.tile_set.get_source_id(0), Vector2i(0, 0))
		return
	match String(item.name):
		"SwTeleportCircle":
			item.set_instance_shader_parameter(&"appear_progress", 0.8)
			item.set_instance_shader_parameter(&"charge_progress", 0.5)
			item.set_instance_shader_parameter(&"burst_flash", 0.2)
		"SwPixelDissolve":
			item.set_instance_shader_parameter(&"dissolve_progress", 0.35)
			item.set_instance_shader_parameter(&"flash_amount", 0.4)
			item.set_instance_shader_parameter(&"emerge_hide", 0.0)
		"SwPlayerHit", "SwEnemyReadable":
			item.set_instance_shader_parameter(&"hit_flash", 0.5)
		"SwTavernNormalLit":
			for sub: Node in item.get_children():
				if sub is CanvasItem and String(sub.name) == "LitPlayerHit":
					(sub as CanvasItem).set_instance_shader_parameter(&"hit_flash", 0.5)


func get_total_swatch_count() -> int:
	return _swatches.size()


func step_swatch() -> bool:
	if is_group_warmed(warmup_group) or _swatches.is_empty():
		_commit_active_swatch()
		_warmed_groups[warmup_group] = true
		_release_all_swatch_materials()
		visible = false
		return true
	visible = true
	_commit_active_swatch()
	var cursor: int = get_group_cursor(warmup_group)
	if cursor >= _swatches.size():
		var extra_list: Array = _extra_group_materials.get(warmup_group, []) as Array
		var extra_cur: int = int(_extra_group_cursors.get(warmup_group, 0))
		var host_sw: CanvasItem = _find_reusable_sprite_swatch()
		if extra_cur < extra_list.size() and host_sw != null:
			host_sw.material = extra_list[extra_cur] as Material
			host_sw.visible = true
			_extra_group_cursors[warmup_group] = extra_cur + 1
			_active_swatch_idx = _swatches.find(host_sw)
			return false
		_warmed_groups[warmup_group] = true
		_release_all_swatch_materials()
		visible = false
		warmup_completed.emit()
		return true
	_configure_swatch_at(cursor)
	_swatches[cursor].visible = true
	_active_swatch_idx = cursor
	return false


func _find_reusable_sprite_swatch() -> CanvasItem:
	for sw: CanvasItem in _swatches:
		if sw is Sprite2D:
			return sw
	return _swatches[0] if not _swatches.is_empty() else null


func finish_and_hide() -> void:
	_commit_active_swatch()
	if is_group_warmed(warmup_group):
		_release_all_swatch_materials()
	visible = false


func _release_all_swatch_materials() -> void:
	for sw: CanvasItem in _swatches:
		if sw != null:
			sw.visible = false
			sw.material = null
			for sub: Node in sw.get_children():
				if sub is CanvasItem:
					(sub as CanvasItem).material = null


func _commit_active_swatch() -> void:
	if _active_swatch_idx >= 0 and _active_swatch_idx < _swatches.size():
		var done_sw: CanvasItem = _swatches[_active_swatch_idx]
		done_sw.visible = false
		done_sw.material = null
		for sub: Node in done_sw.get_children():
			if sub is CanvasItem:
				(sub as CanvasItem).material = null
		var next_cur: int = maxi(get_group_cursor(warmup_group), _active_swatch_idx + 1)
		_group_cursors[warmup_group] = next_cur
	_active_swatch_idx = -1


func _process(_delta: float) -> void:
	if _paused_for_transition:
		_commit_active_swatch()
		return
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	var done: bool = step_swatch()
	if done:
		set_process(false)


func _exit_tree() -> void:
	_commit_active_swatch()
