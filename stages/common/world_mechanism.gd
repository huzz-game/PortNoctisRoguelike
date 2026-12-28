class_name WorldMechanism
extends StaticBody2D
## Real physical World Mechanism for Overhaul V2.1 (replaces fake FixedShrine cycling!).
## - StaticBody2D with 1:1 sprite, wax-seal status badge, and 360° InteractableZone
## - Supports single-tool purification, first-night unlock, and 1.5s bare-handed hold force-smash
## - Toggles linked reveal_tile_layer / blocker_tile_layer (BOTH visible AND collision_enabled!)
## - Emits mechanism_state_changed(mech_id, new_state, dirty_rect) so StageFieldBase rebakes flow!

signal mechanism_state_changed(mech_id: StringName, new_state: StringName, dirty_rect: Rect2)
signal mechanism_interacted(mech: WorldMechanism, result: Dictionary)

const WAX_SEALS: Dictionary = {
	&"locked": preload("res://ui/theme/textures/diegetic/ui_wax_seal_locked_24x24.png"),
	&"open": preload("res://ui/theme/textures/diegetic/ui_wax_seal_open_24x24.png"),
	&"resealed": preload("res://ui/theme/textures/diegetic/ui_wax_seal_resealed_24x24.png"),
	&"purified": preload("res://ui/theme/textures/diegetic/ui_wax_seal_purified_24x24.png"),
}

@export var mechanism_id: StringName = &"g1_1_north_lamp_gate"
@export var display_name: String = "北门总灯闸"
@export var hold_smash_sec: float = 1.5
@export var reveal_tile_layer: NodePath = NodePath("")
@export var blocker_tile_layer: NodePath = NodePath("")
@export var dirty_rect_size: Vector2 = Vector2(384.0, 256.0)
@export var sprite_texture: Texture2D = null

var _hold_elapsed: float = 0.0
var _is_holding_smash: bool = false
var _forced_open_this_run: bool = false
var _last_state: StringName = &""

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _seal_badge: Sprite2D = $StateBadge
@onready var _interact_zone: InteractableZone = $InteractZone
@onready var _hold_bar_bg: ColorRect = $HoldBarBg
@onready var _hold_bar_fill: ColorRect = $HoldBarBg/HoldBarFill


func _ready() -> void:
	collision_layer = StageBalance.LAYER_WORLD
	collision_mask = 0
	if _sprite != null and sprite_texture != null:
		_sprite.texture = sprite_texture
	if _hold_bar_bg != null:
		_hold_bar_bg.visible = false
	if _interact_zone != null:
		_interact_zone.zone_id = mechanism_id
		if not _interact_zone.interacted.is_connected(_on_zone_interacted):
			_interact_zone.interacted.connect(_on_zone_interacted)
	sync_from_game_state(false)


func _process(delta: float) -> void:
	if _interact_zone == null or not _interact_zone.is_actor_in_range():
		_reset_hold_smash()
		return
	var cur_state: StringName = GameState.get_mechanism_state(mechanism_id)
	if cur_state != WorldMechanismData.STATE_RESEALED:
		_reset_hold_smash()
		return
	if Input.is_action_pressed("interact"):
		_is_holding_smash = true
		_hold_elapsed += delta
		if _hold_bar_bg != null and _hold_bar_fill != null:
			_hold_bar_bg.visible = true
			var frac: float = clampf(_hold_elapsed / maxf(0.1, hold_smash_sec), 0.0, 1.0)
			_hold_bar_fill.size.x = 64.0 * frac
		if _hold_elapsed >= hold_smash_sec:
			_reset_hold_smash()
			trigger_force_smash()
	else:
		_reset_hold_smash()


func _reset_hold_smash() -> void:
	_hold_elapsed = 0.0
	_is_holding_smash = false
	if _hold_bar_bg != null:
		_hold_bar_bg.visible = false
	if _hold_bar_fill != null:
		_hold_bar_fill.size.x = 0.0


func get_dirty_world_rect() -> Rect2:
	return Rect2(global_position - dirty_rect_size * 0.5, dirty_rect_size)


func is_terrain_opened() -> bool:
	if _forced_open_this_run:
		return true
	var st: StringName = GameState.get_mechanism_state(mechanism_id)
	return st == WorldMechanismData.STATE_OPEN or st == WorldMechanismData.STATE_PURIFIED


func sync_from_game_state(emit_change_signal: bool = true) -> void:
	var st: StringName = GameState.get_mechanism_state(mechanism_id)
	var opened: bool = (
		_forced_open_this_run
		or st == WorldMechanismData.STATE_OPEN
		or st == WorldMechanismData.STATE_PURIFIED
	)
	_apply_linked_tile_layers(opened)
	_apply_visual_state(st)
	var changed: bool = (_last_state != &"" and _last_state != st)
	_last_state = st
	if emit_change_signal and (changed or _forced_open_this_run):
		mechanism_state_changed.emit(mechanism_id, st, get_dirty_world_rect())


func _apply_linked_tile_layers(opened: bool) -> void:
	if not blocker_tile_layer.is_empty():
		var blk: Node = get_node_or_null(blocker_tile_layer)
		if blk is TileMapLayer:
			(blk as TileMapLayer).visible = not opened
			(blk as TileMapLayer).collision_enabled = not opened
		elif blk is StaticBody2D:
			(blk as StaticBody2D).visible = not opened
			for ch: Node in blk.get_children():
				if ch is CollisionShape2D:
					(ch as CollisionShape2D).disabled = opened
	if not reveal_tile_layer.is_empty():
		var rev: Node = get_node_or_null(reveal_tile_layer)
		if rev is TileMapLayer:
			(rev as TileMapLayer).visible = opened
			(rev as TileMapLayer).collision_enabled = opened
		elif rev is Node2D:
			(rev as Node2D).visible = opened


func _apply_visual_state(st: StringName) -> void:
	if _seal_badge != null:
		_seal_badge.texture = WAX_SEALS.get(st, WAX_SEALS[&"locked"]) as Texture2D
	if _sprite != null:
		match st:
			WorldMechanismData.STATE_PURIFIED:
				_sprite.modulate = Color(1.08, 1.02, 0.88, 1.0)
			WorldMechanismData.STATE_OPEN:
				_sprite.modulate = Color(0.96, 1.04, 1.0, 1.0)
			WorldMechanismData.STATE_RESEALED:
				_sprite.modulate = Color(0.86, 0.72, 0.78, 1.0)
			_:
				_sprite.modulate = Color(0.84, 0.88, 0.96, 1.0)
	if _interact_zone != null:
		match st:
			WorldMechanismData.STATE_PURIFIED:
				_interact_zone.set_prompt_text("[已永久净化] %s" % display_name)
			WorldMechanismData.STATE_OPEN:
				_interact_zone.set_prompt_text("[E] 投入工具永久净化 · %s" % display_name)
			WorldMechanismData.STATE_RESEALED:
				_interact_zone.set_prompt_text("[E] 工具净化 / [长按1.5s] 徒手强砸 · %s" % display_name)
			_:
				_interact_zone.set_prompt_text("[E] 启动机关 · %s" % display_name)


func _on_zone_interacted(_zone_id: StringName, _actor: Node) -> void:
	trigger_interact()


func trigger_interact() -> Dictionary:
	var res: Dictionary = ExpeditionDirector.interact_mechanism(mechanism_id)
	sync_from_game_state(true)
	mechanism_interacted.emit(self, res)
	return res


func trigger_force_smash() -> Dictionary:
	var res: Dictionary = ExpeditionDirector.force_smash_mechanism(mechanism_id)
	if bool(res.get("ok", false)) and bool(res.get("temporary_open", false)):
		_forced_open_this_run = true
	sync_from_game_state(true)
	mechanism_interacted.emit(self, res)
	return res
