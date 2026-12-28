class_name WorldCrispTextLayer
extends Control
## Crisp native-resolution UI projection layer for world-space labels & interaction prompts.
## Projects HubNpc nameplates / bark bubbles / quest markers and InteractableZone prompt pills
## out of the low-res NEAREST pixel SubViewport onto CrispUILayer so CJK typography renders
## razor-sharp at every window aspect and HiDPI scale (e.g. 1280x720, 1598x899, 2560x1440)
## without changing any world node's `.visible` state or breaking Scene-First contracts.

const GROUP_CRISP_LAYER: StringName = &"world_crisp_text_layers"
const GROUP_INTERACTABLE: StringName = &"interactable_zones"
const FONT_DEFAULT: Font = preload("res://assets/fonts/font_ui_default.tres")
const TEX_SOFT_GLOW: Texture2D = preload("res://stages/hub/assets/tavern_v3/point_light_soft_256.png")
const TEX_QUEST_EXCL_ANIM: Texture2D = preload("res://ui/theme/textures/ui_quest_exclaim_anim_24x36.png")
const TEX_QUEST_QUES_ANIM: Texture2D = preload("res://ui/theme/textures/ui_quest_question_anim_24x36.png")
const QUEST_ICON_FRAME_W: float = 24.0
const QUEST_ICON_FRAME_H: float = 36.0
const QUEST_ICON_FRAMES: int = 12
const QUEST_ICON_FPS: float = 11.5

const NAME_FONT_SIZE: int = 13
const PROMPT_FONT_SIZE: int = 13
const MARKER_FONT_SIZE: int = 20
const BEACON_FONT_SIZE: int = 20

@export var viewport_container_path: NodePath = NodePath("")
@export var sub_viewport_path: NodePath = NodePath("")

var _vp_container: SubViewportContainer = null
var _sub_viewport: SubViewport = null
var _prompt_style: StyleBoxFlat = null
var _npc_nodes: Array[HubNpc] = []
var _npc_scan_cooldown: float = 0.0
var _anim_time: float = 0.0


func _ready() -> void:
	add_to_group(GROUP_CRISP_LAYER)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_styles()
	_resolve_viewport_refs()
	_refresh_npc_cache()


func _build_styles() -> void:
	_prompt_style = StyleBoxFlat.new()
	_prompt_style.bg_color = Color(0.055, 0.063, 0.145, 0.96)
	_prompt_style.border_width_left = 2
	_prompt_style.border_width_top = 2
	_prompt_style.border_width_right = 2
	_prompt_style.border_width_bottom = 2
	_prompt_style.border_color = Color(0.92, 0.72, 0.28, 0.96)
	_prompt_style.set_corner_radius_all(4)
	_prompt_style.anti_aliasing = false


func _resolve_viewport_refs() -> void:
	if not viewport_container_path.is_empty():
		_vp_container = get_node_or_null(viewport_container_path) as SubViewportContainer
	if not sub_viewport_path.is_empty():
		_sub_viewport = get_node_or_null(sub_viewport_path) as SubViewport
	var scene_root: Node = owner if owner != null else get_tree().current_scene
	if _vp_container == null and scene_root != null:
		_vp_container = scene_root.find_child("WorldViewportContainer", true, false) as SubViewportContainer
	if _sub_viewport == null and _vp_container != null:
		_sub_viewport = _vp_container.find_child("WorldSubViewport", true, false) as SubViewport


func _refresh_npc_cache() -> void:
	_npc_nodes.clear()
	if _sub_viewport == null:
		return
	var found: Array[Node] = _sub_viewport.find_children("*", "CharacterBody2D", true, false)
	for n: Node in found:
		if n is HubNpc:
			_npc_nodes.append(n as HubNpc)


func _process(delta: float) -> void:
	if _vp_container == null or _sub_viewport == null:
		_resolve_viewport_refs()
		if _vp_container == null or _sub_viewport == null:
			return
	_anim_time += delta
	_npc_scan_cooldown -= delta
	if _npc_scan_cooldown <= 0.0:
		_npc_scan_cooldown = 0.5
		_refresh_npc_cache()
	queue_redraw()


func _world_to_local(world_pos: Vector2) -> Vector2:
	var vp_size: Vector2 = Vector2(_sub_viewport.size)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return Vector2(-9999.0, -9999.0)
	var canvas_pt: Vector2 = _sub_viewport.get_canvas_transform() * world_pos
	var rect: Rect2 = _vp_container.get_global_rect()
	var screen_pt := Vector2(
		rect.position.x + (canvas_pt.x / vp_size.x) * rect.size.x,
		rect.position.y + (canvas_pt.y / vp_size.y) * rect.size.y
	)
	return get_global_transform_with_canvas().affine_inverse() * screen_pt


func _get_scale_y() -> float:
	var vp_h: float = float(_sub_viewport.size.y)
	if vp_h <= 1.0:
		return 1.0
	return _vp_container.get_global_rect().size.y / vp_h


func _mute_world_visual(ci: CanvasItem) -> void:
	if ci != null and ci.modulate.a > 0.01:
		ci.modulate.a = 0.0


func _draw() -> void:
	if _vp_container == null or _sub_viewport == null or FONT_DEFAULT == null:
		return
	var clip_rect: Rect2 = Rect2(Vector2.ZERO, size)

	# Pass 1 (Bottom Layer): Project HubNpc nameplates FIRST so [E] prompt pills ALWAYS draw above them!
	for npc: HubNpc in _npc_nodes:
		if npc == null or not is_instance_valid(npc) or not npc.is_visible_in_tree():
			continue
		var name_lbl: Label = npc.get_node_or_null("NameLabel") as Label
		if name_lbl != null:
			_mute_world_visual(name_lbl)
			if name_lbl.visible and not name_lbl.text.is_empty():
				var pos: Vector2 = _world_to_local(npc.global_position + Vector2(0.0, 17.0))
				var half_nw: float = FONT_DEFAULT.get_string_size(
					name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_FONT_SIZE
				).x * 0.5 + 4.0
				if pos.x >= half_nw and pos.x <= size.x - half_nw and pos.y >= 12.0 and pos.y <= size.y - 12.0:
					_draw_centered_outlined_text(
						pos,
						name_lbl.text,
						NAME_FONT_SIZE,
						Color(0.96, 0.95, 0.89, 0.98),
						Color(0.04, 0.05, 0.11, 0.96),
						3
					)

	# Pass 2 (Middle Layer): Draw animated golden quest emblems (! / ? / ★) & collect active [E] prompts
	var tree: SceneTree = get_tree()
	var pending_prompts: Array[Dictionary] = []
	if tree != null:
		for n: Node in tree.get_nodes_in_group(GROUP_INTERACTABLE):
			if not (n is InteractableZone):
				continue
			var zone: InteractableZone = n as InteractableZone
			if not is_instance_valid(zone) or not zone.is_visible_in_tree():
				continue
			if not _sub_viewport.is_ancestor_of(zone):
				continue

			var bubble: PanelContainer = zone.get_node_or_null("PromptBubble") as PanelContainer
			var prompt_visible: bool = false
			if bubble != null:
				_mute_world_visual(bubble)
				if bubble.visible:
					var plbl: Label = bubble.get_node_or_null("PromptLabel") as Label
					if plbl != null and not plbl.text.is_empty():
						prompt_visible = true
						var py: float = bubble.position.y + bubble.size.y * 0.5
						var ppos: Vector2 = _world_to_local(zone.global_position + Vector2(0.0, py))
						ppos.x = clampf(ppos.x, 120.0, maxf(120.0, size.x - 120.0))
						ppos.y = clampf(ppos.y, 72.0, maxf(72.0, size.y - 28.0))
						pending_prompts.append({"pos": ppos, "text": plbl.text})

			var beacon: Label = zone.get_node_or_null("QuestBeacon") as Label
			if beacon != null:
				_mute_world_visual(beacon)
				if beacon.visible and not prompt_visible and not beacon.text.is_empty():
					var by: float = beacon.position.y + beacon.size.y * 0.5
					var bpos: Vector2 = _world_to_local(zone.global_position + Vector2(0.0, by))
					if clip_rect.grow(64.0).has_point(bpos):
						_draw_animated_quest_emblem(bpos, beacon.text, Color(1.0, 0.90, 0.36, 1.0))

	for npc: HubNpc in _npc_nodes:
		if npc == null or not is_instance_valid(npc) or not npc.is_visible_in_tree():
			continue
		var qm: Label = npc.get_node_or_null("QuestMarker") as Label
		if qm != null:
			_mute_world_visual(qm)
			var npc_iz: InteractableZone = npc.get_node_or_null("InteractZone") as InteractableZone
			var npc_prompt_active: bool = npc_iz != null and npc_iz.is_actor_in_range()
			if qm.visible and not npc_prompt_active and not qm.text.is_empty():
				var q_center_y: float = qm.position.y + qm.size.y * 0.5
				var qpos: Vector2 = _world_to_local(npc.global_position + Vector2(0.0, q_center_y))
				if clip_rect.grow(64.0).has_point(qpos):
					var qcol: Color = qm.modulate if qm.modulate.a > 0.1 else Color(1.0, 0.90, 0.36, 1.0)
					_draw_animated_quest_emblem(qpos, qm.text, qcol)

		var bark_panel: PanelContainer = npc.get_node_or_null("BarkBubble") as PanelContainer
		if bark_panel != null:
			_mute_world_visual(bark_panel)

	# Pass 3 (TOP LAYER): Draw [E] interaction prompt pills strictly above ALL nameplates & beacons!
	for entry: Dictionary in pending_prompts:
		var ppos: Vector2 = entry["pos"] as Vector2
		var ptxt: String = str(entry["text"])
		_draw_pill(
			ppos,
			ptxt,
			PROMPT_FONT_SIZE,
			_prompt_style,
			Color(1.0, 0.95, 0.68, 1.0),
			Vector2(10.0, 4.0)
		)


func _draw_animated_quest_emblem(base_pos: Vector2, symbol: String, accent_col: Color) -> void:
	## Lively 12-frame squash-and-stretch 16-bit pixel-art quest icon (zero clunky circle border!).
	var is_question: bool = (symbol == "?" or symbol == "？")
	var sheet: Texture2D = TEX_QUEST_QUES_ANIM if is_question else TEX_QUEST_EXCL_ANIM
	var frame_idx: int = int(floor(_anim_time * QUEST_ICON_FPS)) % QUEST_ICON_FRAMES
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.2)

	# Keep exact 1:1 integer pixel density matched to viewport scale (zero Mixels!)
	var px_scale: float = maxf(1.0, roundf(_get_scale_y()))
	var draw_w: float = QUEST_ICON_FRAME_W * px_scale
	var draw_h: float = QUEST_ICON_FRAME_H * px_scale
	var center := Vector2(roundf(base_pos.x), roundf(base_pos.y - 2.0 * px_scale))

	# Subtle warm starlight aura behind the free-standing pixel icon
	var glow_sz: float = 34.0 * px_scale + pulse * 6.0 * px_scale
	draw_texture_rect(
		TEX_SOFT_GLOW,
		Rect2(center - Vector2(glow_sz * 0.5, glow_sz * 0.5), Vector2(glow_sz, glow_sz)),
		false,
		Color(accent_col.r, accent_col.g, accent_col.b, 0.22 + 0.16 * pulse)
	)

	var src_rect := Rect2(
		float(frame_idx) * QUEST_ICON_FRAME_W,
		0.0,
		QUEST_ICON_FRAME_W,
		QUEST_ICON_FRAME_H
	)
	var dst_rect := Rect2(
		Vector2(roundf(center.x - draw_w * 0.5), roundf(center.y - draw_h * 0.5)),
		Vector2(draw_w, draw_h)
	)
	draw_texture_rect_region(sheet, dst_rect, src_rect, Color.WHITE)


func _draw_centered_outlined_text(
	center: Vector2,
	txt: String,
	fsize: int,
	color: Color,
	outline_color: Color,
	outline_px: int
) -> void:
	var tsize: Vector2 = FONT_DEFAULT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize)
	var ascent: float = FONT_DEFAULT.get_ascent(fsize)
	var baseline := Vector2(
		roundf(center.x - tsize.x * 0.5),
		roundf(center.y - tsize.y * 0.5 + ascent)
	)
	if outline_px > 0:
		draw_string_outline(
			FONT_DEFAULT, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, outline_px, outline_color
		)
	draw_string(FONT_DEFAULT, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, color)


func _draw_pill(
	center: Vector2,
	txt: String,
	fsize: int,
	style: StyleBoxFlat,
	color: Color,
	pad: Vector2
) -> Rect2:
	var tsize: Vector2 = FONT_DEFAULT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize)
	var box_size := Vector2(ceilf(tsize.x + pad.x * 2.0), ceilf(tsize.y + pad.y * 2.0))
	var box_pos := Vector2(roundf(center.x - box_size.x * 0.5), roundf(center.y - box_size.y * 0.5))
	var rect := Rect2(box_pos, box_size)
	draw_style_box(style, rect)
	var ascent: float = FONT_DEFAULT.get_ascent(fsize)
	var baseline := Vector2(
		roundf(center.x - tsize.x * 0.5),
		roundf(center.y - tsize.y * 0.5 + ascent)
	)
	draw_string_outline(
		FONT_DEFAULT, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, 2, Color(0.03, 0.03, 0.08, 0.92)
	)
	draw_string(FONT_DEFAULT, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, color)
	return rect
