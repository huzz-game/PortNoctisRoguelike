class_name ClueWebOverlay
extends Control
## Scene-First Outer-Wilds-style Truth Star-Map Overlay (H9 Cellar / Shortcut J).
## Left 70%: 40 statically pre-placed clue constellation buttons grouped across 5 clusters.
## Right 30%: fixed-width clue details, 5 vault archive progress & 6 companion bond/oath progress.

signal close_pressed()

const ICON_UNKNOWN: Texture2D = preload("res://ui/story/assets/clue_node_unknown_24x24.png")
const ICON_DISCOVERED: Texture2D = preload("res://ui/story/assets/clue_node_discovered_24x24.png")
const ICON_LINKED: Texture2D = preload("res://ui/story/assets/clue_node_linked_24x24.png")
const ICON_CORE: Texture2D = preload("res://ui/story/assets/clue_node_core_24x24.png")

const CLUSTER_NAMES: Dictionary = {
	"shallows": "浅滩潮迹簇",
	"harbor": "无日港城簇",
	"bay": "雾湾远征簇",
	"crater": "坠坑深域簇",
	"vault": "秘室档案簇",
	"relic": "旧物暗格簇",
}

var _clues: Array[Dictionary] = []
var _selected_index: int = 0
var _node_buttons: Array[Button] = []

@onready var _count_label: Label = $CenterBox/MainPanel/RootVBox/HeaderRow/CountLabel
@onready var _close_btn: Button = $CenterBox/MainPanel/RootVBox/HeaderRow/CloseBtn
@onready var _node_grid: GridContainer = (
	$CenterBox/MainPanel/RootVBox/BodyRow/ConstellationPanel/ConstellationVBox/ClueGrid
)
@onready var _detail_title: Label = (
	$CenterBox/MainPanel/RootVBox/BodyRow/DetailPanel/DetailVBox/DetailTitle
)
@onready var _detail_cluster: Label = (
	$CenterBox/MainPanel/RootVBox/BodyRow/DetailPanel/DetailVBox/DetailCluster
)
@onready var _detail_body: Label = (
	$CenterBox/MainPanel/RootVBox/BodyRow/DetailPanel/DetailVBox/DetailBody
)
@onready var _vault_label: Label = (
	$CenterBox/MainPanel/RootVBox/BodyRow/DetailPanel/DetailVBox/VaultProgressLabel
)
@onready var _oath_label: Label = (
	$CenterBox/MainPanel/RootVBox/BodyRow/DetailPanel/DetailVBox/OathProgressLabel
)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_static_slots()
	if get_tree().current_scene != self:
		visible = false
	else:
		open_overlay()


func _collect_static_slots() -> void:
	_node_buttons.clear()
	if _node_grid == null:
		return
	for idx: int in range(_node_grid.get_child_count()):
		var btn: Button = _node_grid.get_child(idx) as Button
		if btn != null:
			_node_buttons.append(btn)
			var captured: int = idx
			if not btn.pressed.is_connected(_on_node_slot_pressed):
				btn.pressed.connect(_on_node_slot_pressed.bind(captured))


func open_overlay() -> void:
	refresh_view()
	visible = true
	if FocusLoopHelper.wire_overlay_tree(self, 5, true) == 0 and _close_btn != null:
		_close_btn.grab_focus()


func refresh_view() -> void:
	_clues = StoryDirector.get_all_clues()
	var bb: WorldBlackboard = StoryDirector.get_blackboard()
	var discovered_count: int = 0
	for i: int in range(_node_buttons.size()):
		var btn: Button = _node_buttons[i]
		if i < _clues.size():
			btn.visible = true
			var c: Dictionary = _clues[i]
			var cid: String = str(c.get("id", ""))
			var is_found: bool = bool(bb.get_fact("clue." + cid, false))
			if is_found:
				discovered_count += 1
			var cat: String = str(c.get("category", "harbor"))
			var links: Array = c.get("links_to", []) as Array
			var has_discovered_link: bool = false
			for lnk: Variant in links:
				if bool(bb.get_fact("clue." + str(lnk), false)):
					has_discovered_link = true
					break
			if is_found:
				btn.icon = ICON_CORE if cat == "vault" or cat == "relic" else (
					ICON_LINKED if has_discovered_link else ICON_DISCOVERED
				)
				btn.text = str(c.get("title", cid)).left(5)
			else:
				btn.icon = ICON_UNKNOWN
				btn.text = "未查明 #%02d" % (i + 1)
		else:
			btn.visible = false
	if _count_label != null:
		_count_label.text = "已查明 %02d / %02d" % [discovered_count, _clues.size()]
	_render_detail(_selected_index)
	_render_side_progress()


func select_clue_index(index: int) -> void:
	_selected_index = clampi(index, 0, maxi(0, _clues.size() - 1))
	_render_detail(_selected_index)


func get_node_button_count() -> int:
	return _node_buttons.size()


func _render_detail(index: int) -> void:
	if _clues.is_empty() or index < 0 or index >= _clues.size():
		if _detail_title != null:
			_detail_title.text = "星图尚未记录线索"
		return
	var c: Dictionary = _clues[index]
	var cid: String = str(c.get("id", ""))
	var bb: WorldBlackboard = StoryDirector.get_blackboard()
	var is_found: bool = bool(bb.get_fact("clue." + cid, false))
	var cat: String = str(c.get("category", "harbor"))
	var cluster_name: String = str(CLUSTER_NAMES.get(cat, "星海考据"))
	if _detail_cluster != null:
		_detail_cluster.text = "线索簇：%s" % cluster_name
	if is_found:
		if _detail_title != null:
			_detail_title.text = str(c.get("title", cid))
		var links: Array = c.get("links_to", []) as Array
		var link_note: String = (
			"\n\n关联星轨：%d 条" % links.size() if not links.is_empty() else ""
		)
		if _detail_body != null:
			_detail_body.text = str(c.get("summary", "")) + link_note
	else:
		if _detail_title != null:
			_detail_title.text = "未查明线索 #%02d" % (index + 1)
		if _detail_body != null:
			_detail_body.text = "尚未取得实证。继续探索海域密室、古灯桩残碑或与城内联络人交谈以点亮此星标。"


func _render_side_progress() -> void:
	var archives: Array = GameState.meta.get("vault_archives", []) as Array
	if _vault_label != null:
		_vault_label.text = "星髓密室档案：%d / 5 卷" % archives.size()
	var oaths: Array[StringName] = EndgameDirector.get_completed_companion_oaths()
	var bond_parts: PackedStringArray = PackedStringArray()
	for cid: StringName in AssistDirector.PLAYABLE_COMPANIONS:
		var lv: int = AssistDirector.get_bond_level(cid)
		var prof: Dictionary = StoryDirector.get_npc_profile(String(cid))
		var cname: String = str(prof.get("name", String(cid)))
		bond_parts.append("%s Lv.%d" % [cname, lv])
	if _oath_label != null:
		_oath_label.text = "同伴誓约：%d / 6\n%s" % [oaths.size(), " · ".join(bond_parts)]


func _on_node_slot_pressed(index: int) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -6.0)
	select_clue_index(index)


func _on_close_pressed() -> void:
	AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.03, -6.0)
	visible = false
	close_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_clue_web"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
