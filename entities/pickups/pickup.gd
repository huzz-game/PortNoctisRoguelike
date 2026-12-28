class_name PickupItem
extends Sprite2D
## Zero-physics Sprite2D pickup for Stardust (XP + Tri-Star Ring energy) and Star-Cores.
## Batches into 1 Draw Call via TYPE_RECT and preserves merged packet floor under Midnight decay.

signal collected(pickup: PickupItem, kind: int, value: int)

enum Kind {
	STARDUST,
	STAR_CORE,
}

const TEX_STARDUST: Texture2D = preload("res://entities/pickups/assets/pickup_stardust_16x16.png")
const TEX_STAR_CORE: Texture2D = preload("res://entities/pickups/assets/pickup_star_core_16x16.png")

static var tutorial_stardust_highlight: bool = false

var kind: int = Kind.STARDUST
var value: int = 1
var merged_count: int = 1
var managed_by_batch: bool = false
var _magnet_target: Node2D = null
var _pull_speed: float = 0.0
var _bob_phase: float = 0.0


func enable_batch_mode() -> void:
	managed_by_batch = true
	set_physics_process(false)


func on_pool_set_process_active(enabled: bool) -> void:
	if not enabled:
		set_physics_process(false)
		set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	else:
		set_physics_process(not managed_by_batch)
		set_deferred("process_mode", Node.PROCESS_MODE_INHERIT)


func on_pool_acquire() -> void:
	if managed_by_batch:
		set_physics_process(false)


func setup(
	world_pos: Vector2, pickup_kind: int, pickup_value: int, phase_seed: float = 0.0
) -> void:
	global_position = world_pos
	reset_physics_interpolation()
	kind = pickup_kind
	value = maxi(1, pickup_value)
	merged_count = 1
	_magnet_target = null
	_pull_speed = 0.0
	_bob_phase = phase_seed
	texture = TEX_STAR_CORE if kind == Kind.STAR_CORE else TEX_STARDUST
	offset = Vector2.ZERO
	scale = Vector2.ONE
	modulate = Color.WHITE


func merge_stardust(extra_value: int) -> void:
	value += maxi(1, extra_value)
	merged_count += 1


func start_magnet(target: Node2D) -> void:
	_magnet_target = target
	if _pull_speed < 220.0:
		_pull_speed = 220.0


func is_magnetized() -> bool:
	return _magnet_target != null


func _physics_process(delta: float) -> void:
	if not managed_by_batch:
		step_pickup(delta)


func step_pickup(delta: float) -> bool:
	_bob_phase += delta * 5.0
	if kind == Kind.STARDUST and tutorial_stardust_highlight:
		var pulse: float = 0.5 + 0.5 * sin(_bob_phase * 2.5)
		var sc: float = 1.15 + 0.45 * pulse
		scale = Vector2(sc, sc)
		modulate = Color(1.0 + 0.72 * pulse, 1.0 + 0.62 * pulse, 0.75 + 0.55 * pulse, 1.0)
	elif scale != Vector2.ONE or modulate != Color.WHITE:
		scale = Vector2.ONE
		modulate = Color.WHITE
	if _magnet_target != null and is_instance_valid(_magnet_target):
		_pull_speed = minf(_pull_speed + 780.0 * delta, 680.0)
		var to_target: Vector2 = _magnet_target.global_position - global_position
		var dist: float = to_target.length()
		if dist <= 20.0:
			offset = Vector2.ZERO
			collected.emit(self, kind, value)
			return true
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		global_position += (to_target / maxf(dist, 0.001)) * _pull_speed * delta
	else:
		var ny: float = round(sin(_bob_phase) * 2.0)
		if offset.y != ny:
			offset.y = ny
	return false
