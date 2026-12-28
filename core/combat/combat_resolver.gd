class_name CombatResolver
extends RefCounted
## Single unified combat damage & phase-lock resolution funnel (`resolve_hit`).
## Routes 100% of enemy hits (projectiles, fields, orbits, shrines, status DoTs,
## Marrow lightning arcs, chain explosions, and ActionGraph `deal_damage`) through
## one deterministic sequence, guaranteeing zero phase-callback bypasses.


static func resolve_hit(ctx: HitContext) -> HitResult:
	var res := HitResult.new()
	if ctx == null or ctx.target_enemy == null or not is_instance_valid(ctx.target_enemy):
		return res
	if not (ctx.target_enemy is EnemyBase):
		return res
	var enemy: EnemyBase = ctx.target_enemy as EnemyBase
	return enemy.resolve_combat_hit_context(ctx, res)
