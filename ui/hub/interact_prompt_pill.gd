class_name InteractPromptPill
extends PanelContainer
## Reusable Scene-First overhead interaction prompt pill (styled via main_theme.tres InteractPromptPill).

@onready var _label: Label = $PromptLabel


func set_prompt_text(new_text: String) -> void:
	if _label != null:
		_label.text = new_text
	reset_size()


func get_prompt_text() -> String:
	return _label.text if _label != null else ""
