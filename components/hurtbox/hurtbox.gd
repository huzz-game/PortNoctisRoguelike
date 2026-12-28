class_name HurtboxComponent
extends Area2D
## Torso hurtbox strictly decoupled from foot WorldMover collision.
## Receives combat hits, enforces optional invulnerability frames, and notifies owner.

signal hit_received(damage: float, knockback: Vector2, source: Node)
signal hit_invulnerable(source: Node)

@export var invulnerable_duration: float = 0.0

var _invuln_timer: float = 0.0
var _forced_invulnerable: bool = false


func _ready() -> void:
	set_physics_process(_invuln_timer > 0.0)


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if _invuln_timer <= 0.0:
			set_physics_process(false)
	else:
		set_physics_process(false)


func is_invulnerable() -> bool:
	return _forced_invulnerable or _invuln_timer > 0.0


func set_forced_invulnerable(value: bool) -> void:
	_forced_invulnerable = value


func receive_hit(damage: float, knockback: Vector2 = Vector2.ZERO, source: Node = null) -> bool:
	if is_invulnerable():
		hit_invulnerable.emit(source)
		return false
	if invulnerable_duration > 0.0:
		_invuln_timer = invulnerable_duration
		set_physics_process(true)
	hit_received.emit(damage, knockback, source)
	return true
