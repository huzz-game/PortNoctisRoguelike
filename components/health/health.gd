class_name HealthComponent
extends Node
## Reusable health & shield component for players and enemies.
## Emits explicit signals for damage, shield absorption (no silent blocks), healing, and death.

signal health_changed(current_hp: float, max_hp: float, current_shield: float)
signal damaged(amount: float, absorbed_by_shield: float, remaining_hp: float)
signal shield_absorbed(amount: float, remaining_shield: float)
signal healed(amount: float, current_hp: float)
signal lethal_guard_triggered()
signal died()

@export var max_hp: float = 100.0
@export var max_shield: float = 0.0

var current_hp: float = 100.0
var current_shield: float = 0.0
var lethal_guard_charges: int = 0
var is_dead: bool = false


func _ready() -> void:
	reset(max_hp, max_shield)


func reset(new_max_hp: float, new_max_shield: float = 0.0) -> void:
	max_hp = maxf(new_max_hp, 1.0)
	max_shield = maxf(new_max_shield, 0.0)
	current_hp = max_hp
	current_shield = max_shield
	is_dead = false
	health_changed.emit(current_hp, max_hp, current_shield)


func apply_damage(raw_amount: float) -> Dictionary:
	if is_dead or raw_amount <= 0.0:
		return {"hp_damage": 0.0, "shield_absorbed": 0.0, "killed": false}

	var absorbed: float = 0.0
	var remaining: float = raw_amount
	if current_shield > 0.0:
		absorbed = minf(current_shield, remaining)
		current_shield -= absorbed
		remaining -= absorbed
		shield_absorbed.emit(absorbed, current_shield)

	var hp_loss: float = minf(current_hp, remaining)
	current_hp -= hp_loss
	damaged.emit(hp_loss, absorbed, current_hp)
	health_changed.emit(current_hp, max_hp, current_shield)

	var killed: bool = false
	if current_hp <= 0.0 and not is_dead:
		if lethal_guard_charges > 0:
			lethal_guard_charges -= 1
			current_hp = max_hp * DraftEconomyBalance.LETHAL_GUARD_HEAL_RATIO
			health_changed.emit(current_hp, max_hp, current_shield)
			lethal_guard_triggered.emit()
			return {"hp_damage": hp_loss, "shield_absorbed": absorbed, "killed": false}
		is_dead = true
		killed = true
		died.emit()

	return {"hp_damage": hp_loss, "shield_absorbed": absorbed, "killed": killed}


func apply_damage_fast(raw_amount: float) -> void:
	if is_dead or raw_amount <= 0.0:
		return
	var absorbed: float = 0.0
	var remaining: float = raw_amount
	if current_shield > 0.0:
		absorbed = minf(current_shield, remaining)
		current_shield -= absorbed
		remaining -= absorbed
		shield_absorbed.emit(absorbed, current_shield)
	var hp_loss: float = minf(current_hp, remaining)
	current_hp -= hp_loss
	damaged.emit(hp_loss, absorbed, current_hp)
	health_changed.emit(current_hp, max_hp, current_shield)
	if current_hp <= 0.0 and not is_dead:
		if lethal_guard_charges > 0:
			lethal_guard_charges -= 1
			current_hp = max_hp * DraftEconomyBalance.LETHAL_GUARD_HEAL_RATIO
			health_changed.emit(current_hp, max_hp, current_shield)
			lethal_guard_triggered.emit()
			return
		is_dead = true
		died.emit()


func heal(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var prev: float = current_hp
	current_hp = minf(max_hp, current_hp + amount)
	var gained: float = current_hp - prev
	if gained > 0.0:
		healed.emit(gained, current_hp)
		health_changed.emit(current_hp, max_hp, current_shield)
	return gained


func add_shield(
	amount: float, allow_overshield: bool = false, overshield_cap: float = 0.0
) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var hard_cap: float = max_shield
	if allow_overshield:
		hard_cap = maxf(max_shield, overshield_cap) if overshield_cap > 0.0 else max_shield + amount
	if hard_cap <= 0.0:
		return 0.0
	var prev: float = current_shield
	current_shield = minf(hard_cap, current_shield + amount)
	var gained: float = current_shield - prev
	if gained > 0.0:
		health_changed.emit(current_hp, max_hp, current_shield)
	return gained
