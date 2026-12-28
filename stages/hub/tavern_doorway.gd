class_name TavernDoorway
extends Node2D
## Reusable North Wall modular doorway for Starfall Tavern (TileMapLayer architecture).
## Encapsulates the stone arch frame, upper z_index=6 player-occlusion arch cap,
## flanking wall torches & PointLight2D flicker, jamb/backstop collisions, and Interactable trigger.

signal doorway_interacted(zone_id: StringName, actor: Node)

@export var zone_id: StringName = &"north_gate"
@export var prompt_text: String = "[E] 踏入夜港 · 航道出港"
@export var prompt_offset_y: float = -124.0
@export var show_torches: bool = true
@export var torch_light_color: Color = Color(1.0, 0.66, 0.28, 1.0)
@export var torch_light_energy: float = 0.84

var _flicker_time: float = 0.0

@onready var _torch_flame_l: AnimatedSprite2D = $TorchFlameLeft
@onready var _torch_flame_r: AnimatedSprite2D = $TorchFlameRight
@onready var _torch_light_l: PointLight2D = $TorchLightLeft
@onready var _torch_light_r: PointLight2D = $TorchLightRight
@onready var _interactable: InteractableZone = $DoorInteract


func _ready() -> void:
	if _interactable != null:
		_interactable.zone_id = zone_id
		_interactable.prompt_text = prompt_text
		_interactable.prompt_offset_y = prompt_offset_y
		var lbl: Label = _interactable.get_node_or_null("PromptBubble/PromptLabel") as Label
		if lbl != null:
			lbl.text = prompt_text
		var bubble: Control = _interactable.get_node_or_null("PromptBubble") as Control
		if bubble != null:
			bubble.position.y = prompt_offset_y
	_apply_torch_config()


func _process(delta: float) -> void:
	if not show_torches:
		return
	_flicker_time += delta
	var flicker: float = sin(_flicker_time * 5.8 + 1.4) * 0.07 + cos(_flicker_time * 11.2) * 0.03
	if _torch_light_l != null:
		_torch_light_l.energy = torch_light_energy + flicker * 0.85
	if _torch_light_r != null:
		_torch_light_r.energy = torch_light_energy - flicker * 0.75


func _apply_torch_config() -> void:
	if _torch_flame_l != null:
		_torch_flame_l.visible = show_torches
	if _torch_flame_r != null:
		_torch_flame_r.visible = show_torches
	if _torch_light_l != null:
		_torch_light_l.visible = show_torches
		_torch_light_l.color = torch_light_color
		_torch_light_l.energy = torch_light_energy
	if _torch_light_r != null:
		_torch_light_r.visible = show_torches
		_torch_light_r.color = torch_light_color
		_torch_light_r.energy = torch_light_energy


func _on_door_interact_interacted(id: StringName, actor: Node) -> void:
	doorway_interacted.emit(id, actor)
