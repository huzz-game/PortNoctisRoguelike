class_name TransportStation
extends Node2D
## Plug-and-play Scene-First Physical Transport Station (Ferry Pier / Carriage Post / Ancient Star-Disk).
## Drop into any future regional scene, set `station_id` + `network_type`, and bind a WorldMapOverlay:
## - Walking up & pressing [E] auto-attunes the station into TransportNetworkRegistry (if unattuned)
##   and opens WorldMapOverlay in strict entity-only MODE_TRANSPORT.
## - Never teleports on map browse; requires explicit destination selection + confirmation validated
##   by TransportNetworkRegistry.can_travel().

signal station_activated(station_id: StringName, network_type: StringName)
signal picker_requested(
	network_type: StringName,
	origin_station_id: StringName,
	stations_payload: Array[Dictionary],
	origin_uv: Vector2,
	origin_region: StringName
)
signal departure_confirmed(
	network_type: StringName,
	origin_station_id: StringName,
	dest_station_id: StringName,
	target_region: StringName,
	target_scene: String,
	spawn_tag: StringName
)
signal departure_rejected(origin_station_id: StringName, dest_station_id: StringName, reason: String)

@export var station_id: StringName = &"pier_port_east"
@export var network_type: StringName = &"ferry"
@export var prompt_override: String = ""
@export var auto_unlock_on_interact: bool = true
@export var persist_unlock: bool = true
@export var interaction_radius: float = 56.0
@export var world_map_overlay_path: NodePath = NodePath("")

var _bound_overlay: WorldMapOverlay = null
var _awaiting_selection: bool = false

@onready var _interact_zone: InteractableZone = $InteractZone


func _ready() -> void:
	TransportNetworkRegistry.ensure_loaded()
	if persist_unlock:
		TransportNetworkRegistry.ensure_save_loaded()
	_sync_zone_config()
	if _interact_zone != null and not _interact_zone.interacted.is_connected(_on_zone_interacted):
		_interact_zone.interacted.connect(_on_zone_interacted)
	if not world_map_overlay_path.is_empty():
		var ov: WorldMapOverlay = get_node_or_null(world_map_overlay_path) as WorldMapOverlay
		if ov != null:
			bind_world_map_overlay(ov)


func bind_world_map_overlay(overlay: WorldMapOverlay) -> void:
	if _bound_overlay != null and is_instance_valid(_bound_overlay):
		if _bound_overlay.transport_selected.is_connected(_on_overlay_transport_selected):
			_bound_overlay.transport_selected.disconnect(_on_overlay_transport_selected)
		if _bound_overlay.close_pressed.is_connected(_on_overlay_closed):
			_bound_overlay.close_pressed.disconnect(_on_overlay_closed)
	_bound_overlay = overlay
	if _bound_overlay != null:
		if not _bound_overlay.transport_selected.is_connected(_on_overlay_transport_selected):
			_bound_overlay.transport_selected.connect(_on_overlay_transport_selected)
		if not _bound_overlay.close_pressed.is_connected(_on_overlay_closed):
			_bound_overlay.close_pressed.connect(_on_overlay_closed)


func configure_station(new_station_id: StringName, new_network_type: StringName = &"") -> void:
	station_id = new_station_id
	if new_network_type != &"":
		network_type = new_network_type
	else:
		var st: Dictionary = TransportNetworkRegistry.get_station(station_id)
		var nt: String = str(st.get("network_type", ""))
		if not nt.is_empty():
			network_type = StringName(nt)
	_sync_zone_config()


func _sync_zone_config() -> void:
	if _interact_zone == null:
		return
	_interact_zone.zone_id = station_id
	_interact_zone.set_interaction_radius(interaction_radius)
	var prompt: String = prompt_override.strip_edges()
	if prompt.is_empty():
		var st: Dictionary = TransportNetworkRegistry.get_station(station_id)
		var meta: Dictionary = TransportNetworkRegistry.get_network_meta(network_type)
		var verb: String = str(meta.get("verb_zh", "出行"))
		var st_name: String = str(st.get("name_zh", station_id))
		prompt = "[E] %s · %s" % [verb, st_name]
	_interact_zone.set_prompt_text(prompt)


func trigger_interact(actor: Node = null) -> void:
	_on_zone_interacted(station_id, actor)


func _on_zone_interacted(_zone_id: StringName, _actor: Node) -> void:
	TransportNetworkRegistry.ensure_loaded()
	var st: Dictionary = TransportNetworkRegistry.get_station(station_id)
	if st.is_empty():
		return
	var nt_str: String = str(st.get("network_type", String(network_type)))
	network_type = StringName(nt_str)

	if auto_unlock_on_interact:
		var newly_unlocked: bool = TransportNetworkRegistry.unlock_station(station_id, persist_unlock)
		if newly_unlocked:
			station_activated.emit(station_id, network_type)

	var tree: SceneTree = get_tree()
	var payload: Array[Dictionary] = TransportNetworkRegistry.build_picker_payload(
		network_type, station_id, tree
	)
	var uv_arr: Array = st.get("anchor_uv", [0.5, 0.5]) as Array
	var origin_uv: Vector2 = Vector2(float(uv_arr[0]), float(uv_arr[1]))
	var origin_region: StringName = StringName(str(st.get("canonical_region", "port_noctis")))

	picker_requested.emit(network_type, station_id, payload, origin_uv, origin_region)

	if _bound_overlay != null and is_instance_valid(_bound_overlay):
		_awaiting_selection = true
		_bound_overlay.open_transport_picker(
			network_type, station_id, payload, origin_uv, origin_region
		)


func _on_overlay_closed() -> void:
	_awaiting_selection = false


func _on_overlay_transport_selected(
	sel_type: StringName,
	dest_station_id: StringName,
	target_region_id: StringName,
	target_scene: String,
	spawn_tag: StringName
) -> void:
	if not _awaiting_selection or sel_type != network_type:
		return
	_awaiting_selection = false

	var tree: SceneTree = get_tree()
	var check: Dictionary = TransportNetworkRegistry.can_travel(station_id, dest_station_id, tree)
	if not bool(check.get("ok", false)):
		departure_rejected.emit(station_id, dest_station_id, str(check.get("reason", "rejected")))
		return

	var cost: int = int(check.get("cost_star_cores", 0))
	if cost > 0 and tree != null:
		var gs: Node = tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("spend_star_cores"):
			if not bool(gs.call("spend_star_cores", cost)):
				departure_rejected.emit(station_id, dest_station_id, "insufficient_currency")
				return

	departure_confirmed.emit(
		network_type,
		station_id,
		dest_station_id,
		target_region_id,
		target_scene,
		spawn_tag
	)
