class_name ExpeditionItemData
extends Resource
## Pure-data contract for alchemy materials, Sea-of-Stars style adventure items,
## and single-use expedition potions (09_story_expedition_and_world_loop.md §5).

enum Category {
	MATERIAL,
	ADVENTURE_ITEM,
	POTION,
}

@export var item_id: StringName = &""
@export var display_name: String = ""
@export var category: Category = Category.MATERIAL
@export var icon: Texture2D = null
@export_multiline var lore_pre_a: String = ""
@export_multiline var lore_post_a: String = ""
@export var craft_cost: Dictionary = {}
@export var world_interaction_tags: Array[StringName] = []
@export var region_source_id: StringName = &""


func get_effective_lore(post_ending_a: bool) -> String:
	if post_ending_a and not lore_post_a.is_empty():
		return lore_post_a
	return lore_pre_a
