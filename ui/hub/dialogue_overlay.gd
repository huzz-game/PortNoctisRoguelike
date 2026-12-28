class_name TavernDialogueOverlay
extends Control
## Standalone 128x128 HD pixel-portrait dialogue box for Starfall Tavern & Port Noctis NPCs.
## Paginated sentence-by-sentence typewriter presentation: long speeches automatically split
## into 1-2 line spoken beats. Left-click / Space / E completes the active sentence or flips
## to the next page; action options appear on the final page (or immediately on 1-page prompts).

signal next_pressed()
signal forge_choice_pressed()
signal seal_choice_pressed()
signal close_pressed()

const CHARS_PER_SEC: float = 36.0
const MAX_LINES_PER_PAGE: int = 2
const MAX_DIALOGUE_PANEL_WIDTH_PX: float = 880.0
const MIN_DIALOGUE_PANEL_WIDTH_PX: float = 480.0
const MIN_PANEL_SIDE_MARGIN_PX: float = 40.0
const DEFAULT_BODY_WRAP_WIDTH_PX: float = 610.0

var _pages: Array[String] = []
var _page_idx: int = 0
var _typing_progress: float = 0.0
var _typing_done: bool = true
var _last_tick_char: int = 0
var _open_guard_sec: float = 0.0
var _anim_sec: float = 0.0
var _pending_mode: StringName = &"entry"
var _pending_show_next: bool = false
var _pending_seal_armed: bool = false
var _pending_seal_cost: int = 0

@onready var _dialogue_panel: PanelContainer = $DialoguePanel
@onready var _portrait: TextureRect = $DialoguePanel/HBox/AvatarCol/PortraitFrame/Portrait
@onready var _speaker_label: Label = $DialoguePanel/HBox/AvatarCol/SpeakerLabel
@onready var _title_label: Label = $DialoguePanel/HBox/TextCol/TitleLabel
@onready var _body_label: RichTextLabel = $DialoguePanel/HBox/TextCol/BodyLabel
@onready var _continue_row: HBoxContainer = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/ContinueHintRow
@onready var _page_badge: Label = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/ContinueHintRow/PageBadge
@onready var _continue_arrow: TextureRect = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/ContinueHintRow/ContinueArrow
@onready var _close_row: HBoxContainer = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/CloseRow
@onready var _end_page_badge: Label = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/CloseRow/EndPageBadge
@onready var _close_hint_label: Label = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/CloseRow/CloseHintLabel
@onready var _action_col: VBoxContainer = $DialoguePanel/HBox/TextCol/FooterRow/ActionCol
@onready var _forge_choice_btn: Button = $DialoguePanel/HBox/TextCol/FooterRow/ActionCol/ForgeChoiceBtn
@onready var _seal_choice_btn: Button = $DialoguePanel/HBox/TextCol/FooterRow/ActionCol/SealChoiceBtn
@onready var _next_btn: Button = $DialoguePanel/HBox/TextCol/FooterRow/ActionCol/NextBtn
@onready var _close_btn: Button = $DialoguePanel/HBox/TextCol/FooterRow/RightFooter/CloseRow/CloseBtn


func _ready() -> void:
	_sync_panel_layout()
	if get_tree().current_scene != self:
		visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_sync_panel_layout()


func _sync_panel_layout() -> void:
	if _dialogue_panel == null:
		return
	var vp_w: float = size.x
	if vp_w < 64.0 and get_viewport() != null:
		vp_w = get_viewport().get_visible_rect().size.x
	if vp_w < 64.0:
		vp_w = 1280.0
	var target_w: float = minf(
		MAX_DIALOGUE_PANEL_WIDTH_PX,
		maxf(MIN_DIALOGUE_PANEL_WIDTH_PX, vp_w - 2.0 * MIN_PANEL_SIDE_MARGIN_PX)
	)
	var half_w: float = roundf(target_w * 0.5)
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.offset_left = -half_w
	_dialogue_panel.offset_right = half_w

	if _body_label != null:
		var font: Font = _body_label.get_theme_font("normal_font")
		var font_sz: int = _body_label.get_theme_font_size("normal_font_size")
		var line_sep: int = _body_label.get_theme_constant("line_separation")
		var line_h: float = font.get_height(font_sz) if font != null else float(font_sz) * 1.35
		var slot_h: float = ceilf(line_h * float(MAX_LINES_PER_PAGE) + float(maxi(0, line_sep) * (MAX_LINES_PER_PAGE - 1)) + 4.0)
		_body_label.custom_minimum_size.y = maxf(slot_h, 32.0)


func _process(delta: float) -> void:
	if not visible:
		return
	if _open_guard_sec > 0.0:
		_open_guard_sec = maxf(0.0, _open_guard_sec - delta)
	_anim_sec += delta

	if not _typing_done:
		var total_chars: int = _body_label.get_total_character_count()
		if total_chars <= 0:
			_finish_current_page_typing()
		else:
			_typing_progress += delta * CHARS_PER_SEC
			var shown: int = mini(total_chars, int(floor(_typing_progress)))
			if shown != _body_label.visible_characters:
				_body_label.visible_characters = shown
				if shown - _last_tick_char >= 3:
					_last_tick_char = shown
					AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.14, -15.0)
			if shown >= total_chars:
				_finish_current_page_typing()

	if _continue_row != null and _continue_row.visible and _continue_arrow != null:
		var bob: float = sin(_anim_sec * 6.0) * 2.5
		var base_y: float = (_continue_row.size.y - _continue_arrow.size.y) * 0.5
		_continue_arrow.modulate.a = 0.70 + 0.30 * (0.5 + 0.5 * sin(_anim_sec * 6.0))
		_continue_arrow.position.y = roundf(base_y + bob)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
		close_pressed.emit()
		return
	if _open_guard_sec > 0.0:
		if (
			event.is_action_pressed("flare")
			or event.is_action_pressed("ui_accept")
			or event.is_action_pressed("interact")
		):
			get_viewport().set_input_as_handled()
		return
	if (
		event.is_action_pressed("flare")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("interact")
	):
		if advance_dialogue():
			get_viewport().set_input_as_handled()
			return
		# On pure-dialogue final page (no left-side options), Space/Enter/E cleanly closes as advertised by CloseHintLabel
		if not has_other_choices():
			get_viewport().set_input_as_handled()
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			close_pressed.emit()
			return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _dialogue_panel != null and _dialogue_panel.get_global_rect().has_point(mb.position):
				# Never swallow clicks on the top-right close button or footer buttons
				var close_top: Control = _dialogue_panel.get_node_or_null("HBox/TopCloseBtn") as Control
				if close_top != null and close_top.get_global_rect().has_point(mb.position):
					return
				if not _typing_done or has_more_pages():
					if advance_dialogue():
						get_viewport().set_input_as_handled()
						return
				elif not has_other_choices():
					if _close_btn != null and _close_btn.get_global_rect().has_point(mb.position):
						return
					get_viewport().set_input_as_handled()
					AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
					close_pressed.emit()


func advance_dialogue() -> bool:
	## Completes active typewriter sentence, or flips to the next page.
	## Returns true if dialogue state changed; false if already finished on the last page.
	if not _typing_done:
		_finish_current_page_typing()
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -10.0)
		return true
	if _page_idx + 1 < _pages.size():
		_page_idx += 1
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.06, -8.0)
		_start_current_page()
		return true
	return false


func get_page_count() -> int:
	return _pages.size()


func get_current_page_index() -> int:
	return _page_idx


func is_typing_complete() -> bool:
	return _typing_done


func has_more_pages() -> bool:
	return _page_idx + 1 < _pages.size()


func has_other_choices() -> bool:
	if _pending_mode == &"anchor_choices":
		return true
	return _pending_show_next


func _get_body_wrap_width_px() -> float:
	if _body_label != null and _body_label.size.x >= 120.0:
		return _body_label.size.x - 4.0
	if _dialogue_panel != null:
		var panel_w: float = _dialogue_panel.offset_right - _dialogue_panel.offset_left
		if panel_w >= 320.0:
			# Subtract panel padding (48), AvatarCol (140), TopCloseBtn (28), and two HBox separations (44)
			return maxf(220.0, panel_w - 264.0)
	return DEFAULT_BODY_WRAP_WIDTH_PX


func _measure_text_lines(text_s: String, font: Font, font_sz: int, wrap_w: float) -> float:
	if font == null or text_s.is_empty():
		return 1.0
	var line_h: float = maxf(font.get_height(font_sz), 1.0)
	var measured: Vector2 = font.get_multiline_string_size(
		text_s,
		HORIZONTAL_ALIGNMENT_LEFT,
		wrap_w,
		font_sz,
		-1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
	)
	return measured.y / line_h


func _split_long_sentence_to_pages(sentence: String, font: Font, font_sz: int, wrap_w: float) -> Array[String]:
	if font == null or _measure_text_lines(sentence, font, font_sz, wrap_w) <= float(MAX_LINES_PER_PAGE) + 0.35:
		return [sentence]
	var chunks: Array[String] = []
	var rem: String = sentence.strip_edges()
	var guard: int = 0
	while not rem.is_empty() and guard < 32:
		guard += 1
		if _measure_text_lines(rem, font, font_sz, wrap_w) <= float(MAX_LINES_PER_PAGE) + 0.35:
			chunks.append(rem)
			break
		# Binary search longest prefix that fits cleanly within MAX_LINES_PER_PAGE
		var lo: int = 1
		var hi: int = rem.length()
		var best: int = 1
		while lo <= hi:
			var mid: int = (lo + hi) >> 1
			var cand: String = rem.substr(0, mid)
			if _measure_text_lines(cand, font, font_sz, wrap_w) <= float(MAX_LINES_PER_PAGE) + 0.35:
				best = mid
				lo = mid + 1
			else:
				hi = mid - 1
		# Prefer breaking cleanly at clause punctuation or whitespace when near the boundary
		var cut: int = best
		var min_back: int = maxi(1, int(float(best) * 0.55))
		for k: int in range(best, min_back - 1, -1):
			var c_prev: String = rem.substr(k - 1, 1)
			if c_prev == " " or c_prev == "," or c_prev == ";" or c_prev == "，" or c_prev == "、" or c_prev == "；" or c_prev == "—" or c_prev == "：":
				cut = k
				break
		var piece: String = rem.substr(0, cut).strip_edges()
		if piece.is_empty():
			piece = rem.substr(0, maxi(1, best))
			cut = maxi(1, best)
		chunks.append(piece)
		rem = rem.substr(cut).strip_edges()
	return chunks if not chunks.is_empty() else [sentence]


func _tokenize_sentences(paragraph: String) -> Array[String]:
	var sentences: Array[String] = []
	var buf: String = ""
	var n: int = paragraph.length()
	var i: int = 0
	while i < n:
		var ch: String = paragraph.substr(i, 1)
		buf += ch
		var is_cjk_end: bool = (ch == "。" or ch == "！" or ch == "？")
		var is_latin_end: bool = (ch == "." or ch == "!" or ch == "?")
		var is_end_punct: bool = is_cjk_end
		if is_latin_end:
			# Avoid splitting decimals (1.5), ellipses (...), or mid-token dots; require trailing space/quote/end
			var next_ch: String = paragraph.substr(i + 1, 1) if i + 1 < n else ""
			var prev_ch: String = paragraph.substr(i - 1, 1) if i > 0 else ""
			if next_ch.is_empty() or next_ch == " " or next_ch == "\t" or next_ch == "\"" or next_ch == "'" or next_ch == ")" or next_ch == "」" or next_ch == "』":
				if not (ch == "." and (prev_ch == "." or next_ch == ".")):
					is_end_punct = true
		if is_end_punct:
			while i + 1 < n:
				var trail: String = paragraph.substr(i + 1, 1)
				if trail == "」" or trail == "』" or trail == "”" or trail == "’" or trail == "\"" or trail == "'" or trail == ")":
					i += 1
					buf += trail
				else:
					break
			var piece: String = buf.strip_edges()
			if not piece.is_empty():
				sentences.append(piece)
			buf = ""
		i += 1
	var tail: String = buf.strip_edges()
	if not tail.is_empty():
		sentences.append(tail)
	return sentences


func _split_dialogue_pages(raw_text: String) -> Array[String]:
	var cleaned: String = raw_text.strip_edges()
	if cleaned.is_empty():
		return [""]
	_sync_panel_layout()
	var font: Font = _body_label.get_theme_font("normal_font") if _body_label != null else null
	var font_sz: int = _body_label.get_theme_font_size("normal_font_size") if _body_label != null else 18
	var wrap_w: float = _get_body_wrap_width_px()

	# Respect explicit line breaks (`\n`) as intentional spoken beats; paginate each paragraph using true font metrics.
	var paragraphs: PackedStringArray = cleaned.split("\n", false)
	var pages: Array[String] = []
	for para_raw: String in paragraphs:
		var para: String = para_raw.strip_edges()
		if para.is_empty():
			continue
		var sentences: Array[String] = _tokenize_sentences(para)
		if sentences.is_empty():
			continue
		var cur: String = ""
		for s: String in sentences:
			var s_chunks: Array[String] = _split_long_sentence_to_pages(s, font, font_sz, wrap_w)
			for chunk: String in s_chunks:
				if cur.is_empty():
					cur = chunk
					continue
				# Join with a space only when both boundaries are ASCII/Latin characters (preserves CJK & EN typography!)
				var needs_space: bool = cur.unicode_at(cur.length() - 1) < 128 and chunk.unicode_at(0) < 128
				var sep: String = " " if needs_space else ""
				var merged: String = cur + sep + chunk
				var cur_w: float = font.get_string_size(cur, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_sz).x if font != null else float(cur.length() * font_sz)
				var merged_lines: float = _measure_text_lines(merged, font, font_sz, wrap_w)
				var fits_single_beat: bool = (merged_lines <= 1.35) or (cur_w < wrap_w * 0.55 and merged_lines <= float(MAX_LINES_PER_PAGE) + 0.35)
				if fits_single_beat:
					cur = merged
				else:
					pages.append(cur)
					cur = chunk
		if not cur.is_empty():
			pages.append(cur)
	return pages if not pages.is_empty() else [cleaned]


func _apply_speaker_and_body(speaker: String, body_text: String, title_text: String) -> void:
	var short_name: String = speaker.strip_edges()
	var resolved_title: String = title_text.strip_edges()
	if resolved_title.is_empty() and short_name.contains(" · "):
		var parts: PackedStringArray = short_name.split(" · ", false, 1)
		if parts.size() == 2:
			short_name = parts[0].strip_edges()
			resolved_title = parts[1].strip_edges()
	_speaker_label.text = short_name
	if _title_label != null:
		# Keep TitleLabel always visible with fixed min height so BodyLabel & footer NEVER shift vertically!
		_title_label.text = resolved_title
		_title_label.visible = true
	_pages = _split_dialogue_pages(body_text)
	_page_idx = 0
	_open_guard_sec = 0.14
	_start_current_page()


func _start_current_page() -> void:
	var page_raw: String = _pages[_page_idx] if _page_idx < _pages.size() else ""
	_body_label.text = DialogueTextFormatter.format_bbcode(page_raw)
	_typing_progress = 0.0
	_last_tick_char = 0
	_typing_done = false
	_body_label.visible_characters = 0
	_sync_pagination_and_actions()


func _finish_current_page_typing() -> void:
	_typing_done = true
	_body_label.visible_characters = -1
	_sync_pagination_and_actions()


func _sync_pagination_and_actions() -> void:
	var multi_page: bool = _pages.size() > 1
	var on_last_page: bool = (_page_idx >= _pages.size() - 1)
	var show_final_footer: bool = (not multi_page) or (on_last_page and _typing_done)
	var other_choices: bool = has_other_choices()
	if _continue_row != null:
		_continue_row.visible = not show_final_footer
		if _page_badge != null:
			_page_badge.visible = multi_page
			_page_badge.text = "%d / %d" % [_page_idx + 1, _pages.size()]
	if _close_row != null:
		_close_row.visible = show_final_footer
		if _end_page_badge != null:
			_end_page_badge.visible = multi_page
			_end_page_badge.text = "%d / %d" % [_page_idx + 1, _pages.size()]
		if _close_hint_label != null:
			_close_hint_label.visible = true
			_close_hint_label.text = "ESC" if other_choices else "点击 / Space"
	if _action_col != null:
		_action_col.visible = show_final_footer and other_choices
	if show_final_footer:
		if _pending_mode == &"anchor_choices":
			_next_btn.visible = false
			_forge_choice_btn.visible = true
			_forge_choice_btn.text = "刻录星核附魔"
			_seal_choice_btn.visible = true
			if _pending_seal_armed:
				_seal_choice_btn.text = "『仿刻星印』已拓印"
				_seal_choice_btn.disabled = true
			else:
				_seal_choice_btn.text = "拓制『仿刻星印』（◆%d）" % _pending_seal_cost
				_seal_choice_btn.disabled = false
		else:
			_forge_choice_btn.visible = false
			_seal_choice_btn.visible = false
			_next_btn.visible = _pending_show_next
			_next_btn.text = "下一位同伴"
		_close_btn.visible = true
		_close_btn.text = "离开"
		FocusLoopHelper.wire_overlay_tree(self, 1, false)


func _apply_portrait_texture(
	portrait_tex: Texture2D,
	speaker: String = "",
	title_text: String = "",
	fallback_npc_id: String = ""
) -> void:
	if _portrait == null:
		return
	if portrait_tex != null:
		_portrait.texture = portrait_tex
		_portrait.visible = true
	else:
		# Never leak the previous speaker's portrait when null is passed!
		var resolved: Texture2D = HubNpc.resolve_portrait(fallback_npc_id, speaker, title_text)
		_portrait.texture = resolved
		_portrait.visible = resolved != null


func show_entry(
	speaker: String,
	body_text: String,
	portrait_tex: Texture2D,
	show_next: bool = true,
	title_text: String = ""
) -> void:
	_pending_mode = &"entry"
	_pending_show_next = show_next
	_apply_portrait_texture(portrait_tex, speaker, title_text)
	_apply_speaker_and_body(speaker, body_text, title_text)


func show_anchor_choices(
	speaker: String,
	body_text: String,
	portrait_tex: Texture2D,
	seal_armed: bool,
	seal_cost: int,
	title_text: String = ""
) -> void:
	_pending_mode = &"anchor_choices"
	_pending_seal_armed = seal_armed
	_pending_seal_cost = seal_cost
	_apply_portrait_texture(portrait_tex, speaker, title_text, "old_anchor")
	_apply_speaker_and_body(speaker, body_text, title_text)


func _on_option_hovered(idx: int) -> void:
	if _action_col == null or idx < 0 or idx >= _action_col.get_child_count():
		return
	var btn: Button = _action_col.get_child(idx) as Button
	if btn != null and btn.visible and not btn.disabled:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.06, -9.0)


func _on_close_hovered() -> void:
	if _close_btn != null and _close_btn.visible and not _close_btn.disabled:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.06, -9.0)


func _on_forge_choice_pressed() -> void:
	forge_choice_pressed.emit()


func _on_seal_choice_pressed() -> void:
	seal_choice_pressed.emit()


func _on_next_pressed() -> void:
	next_pressed.emit()


func _on_close_pressed() -> void:
	close_pressed.emit()
