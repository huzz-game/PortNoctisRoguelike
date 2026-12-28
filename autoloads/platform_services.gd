extends Node
## Platform service boundary for Steam, Android/iOS, leaderboards, and achievements.
## Game logic must only call this autoload and never reference Steam/AdMob SDKs directly.

var _steam_available: bool = false
var _mobile_platform: bool = false


func _ready() -> void:
	_steam_available = Engine.has_singleton("Steam") and OS.has_feature("steam")
	_mobile_platform = OS.has_feature("mobile")
	if _steam_available:
		call_deferred("_deferred_backfill_steam_achievements")


func _deferred_backfill_steam_achievements() -> void:
	PlatformBridge.sync_offline_unlocked_medals()


func is_steam_available() -> bool:
	return _steam_available


func is_mobile_platform() -> bool:
	return _mobile_platform


func is_modded_session_active() -> bool:
	if ContentRegistry.has_any_active_mods():
		return true
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("is_modded_session") and bool(gs.call("is_modded_session")):
			return true
	return false


func unlock_achievement(achievement_id: StringName) -> void:
	if is_modded_session_active():
		return
	if _steam_available:
		var steam: Object = Engine.get_singleton("Steam")
		if steam != null and steam.has_method("setAchievement"):
			steam.call("setAchievement", String(achievement_id))
			if steam.has_method("storeStats"):
				steam.call("storeStats")


func submit_leaderboard_score(_board_id: StringName, _score: int) -> void:
	if is_modded_session_active():
		return
	# Graceful no-op fallback until Steam/online backend keys are wired in Phase 4/5.
	pass


func show_rewarded_ad(_placement_id: StringName, on_complete: Callable) -> void:
	if not _mobile_platform:
		if on_complete.is_valid():
			on_complete.call(false)
		return
	if on_complete.is_valid():
		on_complete.call(false)
