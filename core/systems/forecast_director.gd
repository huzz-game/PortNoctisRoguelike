class_name ForecastDirector
extends RefCounted
## 12 Dynamic Tidal Night Forecasts SSOT loader, deterministic roller & modifier resolver.
## Data-driven nightly forecast director:
## every modifier dictionary is read directly from data/story/world_locations.json.

const FALLBACK_FORECAST: Dictionary = {
	"id": "calm_ebbtide",
	"name": "平潮微风",
	"risk": 0,
	"effect": "常规退潮窗，星屑与残材掉落均衡。",
	"modifiers": {},
}


static func get_all_forecasts() -> Array[Dictionary]:
	var locs: Dictionary = StoryDirector.get_world_locations()
	var raw: Variant = locs.get("night_forecasts", [])
	var out: Array[Dictionary] = []
	if typeof(raw) == TYPE_ARRAY:
		for item: Variant in (raw as Array):
			if typeof(item) == TYPE_DICTIONARY:
				out.append((item as Dictionary).duplicate(true))
	return out


static func get_forecast_by_id(forecast_id: String) -> Dictionary:
	for fc: Dictionary in get_all_forecasts():
		if str(fc.get("id", "")) == forecast_id:
			return fc
	return FALLBACK_FORECAST.duplicate(true)


static func get_tonight_forecast() -> Dictionary:
	var fid: String = str(GameState.meta.get("tonight_forecast_id", "calm_ebbtide"))
	return get_forecast_by_id(fid)


static func _weight_for_risk(risk: int) -> int:
	match risk:
		0:
			return 20
		1:
			return 12
		2:
			return 7
		3:
			return 4
		_:
			return 8


static func roll_forecast_for_night(
	night_num: int,
	player_name: String,
	last_risk: int,
	bounty_rank: int
) -> Dictionary:
	## Deterministic seeded roll with newbie protection (nights 1-2),
	## anti-chain-danger guarantee (skip risk>=2 if last_risk>=2), and rank<=7 gate for risk==3.
	if night_num <= 2:
		return get_forecast_by_id("calm_ebbtide")
	var all_fc: Array[Dictionary] = get_all_forecasts()
	if all_fc.is_empty():
		return FALLBACK_FORECAST.duplicate(true)
	var candidates: Array[Dictionary] = []
	var weights: Array[int] = []
	var total_w: int = 0
	for fc: Dictionary in all_fc:
		var r: int = int(fc.get("risk", 0))
		if last_risk >= 2 and r >= 2:
			continue
		if r >= 3 and bounty_rank > 7:
			continue
		var w: int = _weight_for_risk(r)
		candidates.append(fc)
		weights.append(w)
		total_w += w
	if candidates.is_empty() or total_w <= 0:
		return get_forecast_by_id("calm_ebbtide")
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash("forecast:%d:%s" % [night_num, player_name]))
	var pick: int = rng.randi_range(0, total_w - 1)
	var acc: int = 0
	for i: int in range(candidates.size()):
		acc += weights[i]
		if pick < acc:
			return candidates[i]
	return candidates[0]


static func advance_tonight_forecast(save_now: bool = false) -> Dictionary:
	var next_night: int = GameState.get_upcoming_night_number()
	var prev_risk: int = int(GameState.meta.get("last_forecast_risk", 0))
	var chosen: Dictionary = roll_forecast_for_night(
		next_night,
		GameState.get_player_name(),
		prev_risk,
		GameState.get_bounty_rank()
	)
	var cid: String = str(chosen.get("id", "calm_ebbtide"))
	var crisk: int = int(chosen.get("risk", 0))
	GameState.meta["tonight_forecast_id"] = cid
	GameState.meta["last_forecast_risk"] = crisk
	StoryDirector.sync_from_game_state(false)
	StoryDirector.persist_to_game_state()
	if save_now:
		GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return chosen


static func peek_next_night_forecast() -> Dictionary:
	## Available when H8 Starwatch Spire Outpost >= Lv.1.
	var upcoming_plus_one: int = GameState.get_upcoming_night_number() + 1
	var cur_risk: int = int(get_tonight_forecast().get("risk", 0))
	return roll_forecast_for_night(
		upcoming_plus_one,
		GameState.get_player_name(),
		cur_risk,
		GameState.get_bounty_rank()
	)


static func get_active_modifiers(override_forecast_id: String = "", pact_force_high_risk: bool = false) -> Dictionary:
	var fid: String = (
		override_forecast_id
		if not override_forecast_id.is_empty()
		else str(GameState.meta.get("tonight_forecast_id", "calm_ebbtide"))
	)
	var fc: Dictionary = get_forecast_by_id(fid)
	var mods_var: Variant = fc.get("modifiers", {})
	var out: Dictionary = (
		(mods_var as Dictionary).duplicate(true) if typeof(mods_var) == TYPE_DICTIONARY else {}
	)
	if pact_force_high_risk and int(fc.get("risk", 0)) < 2:
		var high_risk: Array[Dictionary] = []
		for cand: Dictionary in get_all_forecasts():
			if int(cand.get("risk", 0)) >= 2:
				high_risk.append(cand)
		if not high_risk.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = absi(hash("pact22:%d:%s" % [GameState.get_upcoming_night_number(), fid]))
			var extra: Dictionary = high_risk[rng.randi_range(0, high_risk.size() - 1)]
			var extra_mods: Variant = extra.get("modifiers", {})
			if typeof(extra_mods) == TYPE_DICTIONARY:
				for mk: Variant in (extra_mods as Dictionary).keys():
					var k: String = str(mk)
					var v: Variant = (extra_mods as Dictionary)[mk]
					if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
						if k.ends_with("_add"):
							out[k] = float(out.get(k, 0.0)) + float(v)
						else:
							out[k] = float(out.get(k, 1.0)) * float(v)
					else:
						out[k] = v
	return out
