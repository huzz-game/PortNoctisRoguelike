class_name EnemyAtlasPacker
extends RefCounted
## Packs active-region EnemyData sprite frames (idle/move/death/action) into a single shared
## RGBA8 ImageTexture with 2px gutter padding so multi-species Y-sorted hordes batch into
## minimal draw calls with zero Mixels and zero UV bleeding.

const SHEET_W_PX: int = 2048
const SHEET_H_PX: int = 1024
const GUTTER_PX: int = 2
const MAX_FRAME_SIDE_PX: int = 160

static var _region_sheets: Dictionary = {}


static func clear_cache() -> void:
	_region_sheets.clear()


static func pack_region_enemies(
	region_key: String,
	enemy_list: Array[EnemyData],
	force_headless: bool = false
) -> ImageTexture:
	if region_key.is_empty() or enemy_list.is_empty():
		return null
	if not force_headless and DisplayServer.get_name() == "headless":
		return null
	if _region_sheets.has(region_key):
		return _region_sheets[region_key] as ImageTexture

	var unique_texs: Array[Texture2D] = []
	var seen_ids: Dictionary = {}
	for ed: EnemyData in enemy_list:
		if ed == null or ed.tier >= EnemyData.Tier.MINI_BOSS:
			continue
		if ed.anim_frames.is_empty():
			_collect_tex(ed.sprite_texture, unique_texs, seen_ids)
		for ft: Texture2D in ed.anim_frames:
			_collect_tex(ft, unique_texs, seen_ids)
		for ift: Texture2D in ed.idle_frames:
			_collect_tex(ift, unique_texs, seen_ids)
		for clip_key: Variant in ed.action_clips.keys():
			var clip_arr: Variant = ed.action_clips[clip_key]
			if clip_arr is Array:
				for at_v: Variant in (clip_arr as Array):
					if at_v is Texture2D:
						_collect_tex(at_v as Texture2D, unique_texs, seen_ids)

	if unique_texs.is_empty():
		return null

	var sheet_img: Image = Image.create(SHEET_W_PX, SHEET_H_PX, false, Image.FORMAT_RGBA8)
	sheet_img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var cursor_x: int = GUTTER_PX
	var cursor_y: int = GUTTER_PX
	var row_h: int = 0
	var rect_by_id: Dictionary = {}
	var margin_by_id: Dictionary = {}

	for tex: Texture2D in unique_texs:
		var img: Image = tex.get_image()
		if img == null or img.is_empty():
			continue
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width()
		var h: int = img.get_height()
		if w <= 0 or h <= 0 or w > MAX_FRAME_SIDE_PX or h > MAX_FRAME_SIDE_PX:
			continue
		if cursor_x + w + GUTTER_PX > SHEET_W_PX:
			cursor_x = GUTTER_PX
			cursor_y += row_h + GUTTER_PX
			row_h = 0
		if cursor_y + h + GUTTER_PX > SHEET_H_PX:
			break
		sheet_img.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(cursor_x, cursor_y))
		var tid: int = tex.get_instance_id()
		rect_by_id[tid] = Rect2(float(cursor_x), float(cursor_y), float(w), float(h))
		if tex is AtlasTexture:
			margin_by_id[tid] = (tex as AtlasTexture).margin
		cursor_x += w + GUTTER_PX
		if h > row_h:
			row_h = h

	if rect_by_id.is_empty():
		return null

	var shared_tex: ImageTexture = ImageTexture.create_from_image(sheet_img)
	var slice_by_id: Dictionary = {}
	for tid_v: Variant in rect_by_id.keys():
		var tid_i: int = int(tid_v)
		var at := AtlasTexture.new()
		at.atlas = shared_tex
		at.region = rect_by_id[tid_i] as Rect2
		if margin_by_id.has(tid_i):
			at.margin = margin_by_id[tid_i] as Rect2
		at.filter_clip = true
		slice_by_id[tid_i] = at

	for ed: EnemyData in enemy_list:
		if ed == null or ed.tier >= EnemyData.Tier.MINI_BOSS:
			continue
		if ed.sprite_texture != null and slice_by_id.has(ed.sprite_texture.get_instance_id()):
			ed.sprite_texture = slice_by_id[ed.sprite_texture.get_instance_id()] as Texture2D
		for i: int in range(ed.anim_frames.size()):
			var f_tex: Texture2D = ed.anim_frames[i]
			if f_tex != null and slice_by_id.has(f_tex.get_instance_id()):
				ed.anim_frames[i] = slice_by_id[f_tex.get_instance_id()] as Texture2D
		for j: int in range(ed.idle_frames.size()):
			var if_tex: Texture2D = ed.idle_frames[j]
			if if_tex != null and slice_by_id.has(if_tex.get_instance_id()):
				ed.idle_frames[j] = slice_by_id[if_tex.get_instance_id()] as Texture2D
		for clip_key2: Variant in ed.action_clips.keys():
			var clip_arr2: Variant = ed.action_clips[clip_key2]
			if clip_arr2 is Array:
				var arr: Array = clip_arr2 as Array
				for k: int in range(arr.size()):
					var a_v: Variant = arr[k]
					if a_v is Texture2D:
						var a_id: int = (a_v as Texture2D).get_instance_id()
						if slice_by_id.has(a_id):
							arr[k] = slice_by_id[a_id] as Texture2D

	_region_sheets[region_key] = shared_tex
	return shared_tex


static func _collect_tex(tex: Texture2D, out_list: Array[Texture2D], seen_ids: Dictionary) -> void:
	if tex == null:
		return
	var tid: int = tex.get_instance_id()
	if seen_ids.has(tid):
		return
	var sz: Vector2 = tex.get_size()
	if (
		sz.x <= 0.0
		or sz.y <= 0.0
		or sz.x > float(MAX_FRAME_SIDE_PX)
		or sz.y > float(MAX_FRAME_SIDE_PX)
	):
		return
	seen_ids[tid] = true
	out_list.append(tex)
