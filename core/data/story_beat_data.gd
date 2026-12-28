class_name StoryBeatData
extends Resource
## Declarative story & Living-Hub dialogue beat contract.
## Replaces hardcoded tavern banter arrays while enforcing bounty-rank & spoiler gates.

@export var beat_id: StringName = &""
@export var chapter: int = 0
@export var min_bounty_rank: int = 10
@export var prerequisite_flags: Array[StringName] = []
@export var forbidden_flags: Array[StringName] = []
@export var hub_dialogues: Array[Dictionary] = []
@export var map_objective_markers: Array[Dictionary] = []
@export var world_state_mutations: Dictionary = {}


func is_eligible(bounty_rank: int, active_flags: Array) -> bool:
	# Lower numerical rank = higher prestige (Rank 10 novice -> Rank 0 legend)
	if bounty_rank > min_bounty_rank:
		return false
	for req: StringName in prerequisite_flags:
		if not active_flags.has(String(req)) and not active_flags.has(req):
			return false
	for forbid: StringName in forbidden_flags:
		if active_flags.has(String(forbid)) or active_flags.has(forbid):
			return false
	return true
