class_name TavernBountyOverlay
extends CenterContainer
## Standalone Diegetic Wanted Board & Trophy Hall overlay (with clickable #0 torn iron slip).

signal zero_slip_pressed()
signal close_pressed()

@onready var _zero_slip_btn: Button = $BountyPanel/RootVBox/ZeroSlipBtn
@onready var _zero_secret_label: Label = $BountyPanel/RootVBox/ZeroSecretLabel
@onready var _rank_card_lbl: Label = $BountyPanel/RootVBox/CardsRow/RankCard/RankCardLabel
@onready var _trophy_card_lbl: Label = $BountyPanel/RootVBox/CardsRow/TrophyCard/TrophyCardLabel


func _ready() -> void:
	if get_tree().current_scene != self:
		visible = false


func refresh_view(
	rank_text: String,
	trophy_text: String,
	zero_slip_text: String,
	zero_secret_text: String,
	zero_secret_color: Color
) -> void:
	_rank_card_lbl.text = rank_text
	_trophy_card_lbl.text = trophy_text
	_zero_slip_btn.text = zero_slip_text
	_zero_secret_label.text = zero_secret_text
	_zero_secret_label.modulate = zero_secret_color
	FocusLoopHelper.wire_overlay_tree(self, 1, false)


func _on_zero_slip_pressed() -> void:
	zero_slip_pressed.emit()


func _on_close_pressed() -> void:
	close_pressed.emit()
