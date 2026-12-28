class_name AceSealData
extends Resource
## T3 single-level Ace Seal (亲授王牌秘印) definition (A01~A08 + Mod Ace Seals).
## Supports prerequisite tag gates (preventing zero-crit builds from drawing pure-crit seals),
## affinity tags, declarative stat modifiers, and precompiled event-action hooks.

@export var ace_id: StringName = &"a01_refract_mirror"
@export var display_name: String = "折跃星镜"
@export var mentor_label: String = "烁星亲授"
@export var min_level: int = 6
@export var icon: Texture2D = null
@export_multiline var short_desc: String = ""
@export_multiline var delta_summary: String = ""

@export var required_any_open_tags: Array[StringName] = []
@export var affinity_open_tags: Array[StringName] = []
@export var influenced_stat_ids: Array[StringName] = []
@export var stat_modifiers: Array[Dictionary] = []
@export var granted_flags: Array[StringName] = []
@export var affinity_when_shielded: bool = false
@export var action_graph_spec: Dictionary = {}
var compiled_graph: CompiledActionGraph = null


func get_compiled_graph() -> CompiledActionGraph:
	if compiled_graph == null:
		compiled_graph = ActionGraphCompiler.compile_graph(ace_id, action_graph_spec)
	return compiled_graph


func get_required_any_tag_bitset() -> PackedInt64Array:
	if required_any_open_tags.is_empty():
		return TagRegistry.empty_bitset()
	return TagRegistry.make_bitset(required_any_open_tags)


func get_affinity_tag_bitset() -> PackedInt64Array:
	if affinity_open_tags.is_empty():
		return TagRegistry.empty_bitset()
	return TagRegistry.make_bitset(affinity_open_tags)


func get_influenced_stat_ids() -> Array[StringName]:
	if not influenced_stat_ids.is_empty():
		return influenced_stat_ids
	var out: Array[StringName] = []
	for m: Dictionary in stat_modifiers:
		var sid: StringName = StringName(str(m.get("stat_id", "")))
		if sid != &"" and not out.has(sid):
			out.append(sid)
	return out
