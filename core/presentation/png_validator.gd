class_name PngValidator
extends RefCounted
## Pure-GDScript PNG `IHDR` pre-validator & anti-enemy-signature texture guard (Stage S2).
## Enforces fixed pixel dimensions (`16x16` badge, `48x48` icon), 8-bit depth, `<= 16 KB` cap,
## zero SVG/WebP/JPEG vector decompression OOM, local `[0,1] UV` PoT/grid rules, and
## friendly projectile anti-enemy-signature color-domain isolation (`#080710` black core + crimson).

const MAX_ICON_BYTES: int = 16384
const MAX_SPRITE_SHEET_BYTES: int = 524288
const MAX_MOD_SPRITE_DIM: int = 1024
const MAX_MOD_TOTAL_TEXELS: int = 4194304
const MIN_PNG_BYTES: int = 33

const PNG_SIGNATURE: PackedByteArray = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]


static func read_u32_be(buf: PackedByteArray, offset: int) -> int:
	return (
		(int(buf[offset]) << 24)
		| (int(buf[offset + 1]) << 16)
		| (int(buf[offset + 2]) << 8)
		| int(buf[offset + 3])
	)


static func inspect_ihdr(
	raw_bytes: PackedByteArray,
	max_bytes: int = MAX_ICON_BYTES,
	max_dim: int = 4096
) -> Dictionary:
	if raw_bytes.size() < MIN_PNG_BYTES:
		return {
			"ok": false,
			"reason": "too_small",
			"error": "PNG buffer is smaller than 33-byte header minimum (%d bytes)." % raw_bytes.size(),
		}
	if max_bytes > 0 and raw_bytes.size() > max_bytes:
		return {
			"ok": false,
			"reason": "file_too_large",
			"error": "PNG exceeds %d-byte limit (%d bytes)." % [max_bytes, raw_bytes.size()],
		}
	for i: int in range(8):
		if raw_bytes[i] != PNG_SIGNATURE[i]:
			return {
				"ok": false,
				"reason": "not_png",
				"error": "Invalid 8-byte PNG signature (SVG/JPEG/WebP are forbidden).",
			}
	var ihdr_len: int = read_u32_be(raw_bytes, 8)
	if (
		ihdr_len != 13
		or raw_bytes[12] != 0x49
		or raw_bytes[13] != 0x48
		or raw_bytes[14] != 0x44
		or raw_bytes[15] != 0x52
	):
		return {
			"ok": false,
			"reason": "bad_ihdr",
			"error": "First PNG chunk must be a 13-byte IHDR header.",
		}
	var width: int = read_u32_be(raw_bytes, 16)
	var height: int = read_u32_be(raw_bytes, 20)
	var bit_depth: int = int(raw_bytes[24])
	var color_type: int = int(raw_bytes[25])
	var interlace: int = int(raw_bytes[28])
	if width <= 0 or height <= 0 or width > max_dim or height > max_dim:
		return {
			"ok": false,
			"reason": "invalid_dimensions",
			"error": "PNG IHDR dimensions (%dx%d) out of bounds (max %d)." % [width, height, max_dim],
		}
	if bit_depth != 8:
		return {
			"ok": false,
			"reason": "bit_depth_not_8",
			"error": "PNG bit depth must be 8-bit (got %d-bit)." % bit_depth,
		}
	if interlace != 0:
		return {
			"ok": false,
			"reason": "interlaced_png",
			"error": "Interlaced Adam7 PNGs are forbidden; export standard non-interlaced 8-bit PNG.",
		}
	return {
		"ok": true,
		"reason": "ok",
		"width": width,
		"height": height,
		"bit_depth": bit_depth,
		"color_type": color_type,
	}


static func validate_and_load_fixed_png(
	raw_bytes: PackedByteArray,
	expected_width: int,
	expected_height: int,
	max_bytes: int = MAX_ICON_BYTES,
	max_dim: int = 4096
) -> Dictionary:
	var ihdr: Dictionary = inspect_ihdr(raw_bytes, max_bytes, max_dim)
	if not bool(ihdr.get("ok", false)):
		return ihdr
	var w: int = int(ihdr["width"])
	var h: int = int(ihdr["height"])
	if (expected_width > 0 and w != expected_width) or (expected_height > 0 and h != expected_height):
		return {
			"ok": false,
			"reason": "dimension_mismatch",
			"error": (
				"Expected exact %dx%d PNG in IHDR, got %dx%d."
				% [expected_width, expected_height, w, h]
			),
			"width": w,
			"height": h,
		}
	var img := Image.new()
	var err: int = img.load_png_from_buffer(raw_bytes)
	if err != OK or img.is_empty():
		return {
			"ok": false,
			"reason": "decode_failed",
			"error": "Image.load_png_from_buffer failed with error %d." % err,
		}
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	return {
		"ok": true,
		"reason": "ok",
		"width": w,
		"height": h,
		"image": img,
		"texture": tex,
	}


static func is_power_of_two(val: int) -> bool:
	return val > 0 and (val & (val - 1)) == 0


static func validate_uv_layout(
	tex: Texture2D,
	requires_local_uv: bool,
	grid_cols: int = 1,
	grid_rows: int = 1
) -> Dictionary:
	if tex == null:
		return {"ok": false, "reason": "null_texture", "error": "Texture is null."}
	if requires_local_uv and tex is AtlasTexture:
		return {
			"ok": false,
			"reason": "atlas_forbidden_on_local_uv",
			"error": (
					"Local [0,1] UV shaders forbid packed AtlasTexture; use standalone PoT PNG or uniform "
					+ "frame grid."
			),
		}
	var w: int = tex.get_width()
	var h: int = tex.get_height()
	var cols: int = maxi(1, grid_cols)
	var rows: int = maxi(1, grid_rows)
	if (w % cols) != 0 or (h % rows) != 0:
		return {
			"ok": false,
			"reason": "non_uniform_grid",
			"error": "Texture %dx%d is not evenly divisible by %dx%d frame grid." % [w, h, cols, rows],
		}
	if requires_local_uv and cols == 1 and rows == 1:
		if not is_power_of_two(w) or not is_power_of_two(h):
			return {
				"ok": false,
				"reason": "local_uv_requires_pot",
				"error": "Standalone local-UV VFX texture (%dx%d) must use power-of-two dimensions." % [w, h],
			}
	return {
		"ok": true, "reason": "ok", "frame_width": int(float(w) / float(cols)),
		"frame_height": int(float(h) / float(rows))
	}


static func validate_friendly_vfx_signature(img: Image, blend_mode: StringName) -> Dictionary:
	## Blocks friendly projectiles/VFX from impersonating enemy lethal orbs (`#080710` pure black core
	## + crimson `blend_mix`).
	if img == null or img.is_empty():
		return {"ok": false, "reason": "empty_image", "error": "Friendly VFX image is empty."}
	if blend_mode == &"blend_add":
		return {"ok": true, "reason": "ok"}
	var w: int = img.get_width()
	var h: int = img.get_height()
	var opaque_count: int = 0
	var void_black_count: int = 0
	var danger_crimson_count: int = 0
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.20:
				continue
			opaque_count += 1
			var max_rgb: float = maxf(c.r, maxf(c.g, c.b))
			if max_rgb <= 0.085:
				void_black_count += 1
			elif c.r >= 0.50 and c.r > c.g * 2.1 and c.b < c.r * 0.68:
				danger_crimson_count += 1
	if opaque_count <= 0:
		return {
			"ok": false, "reason": "fully_transparent",
			"error": "Friendly VFX image has zero visible pixels."
		}
	var black_ratio: float = float(void_black_count) / float(opaque_count)
	var crimson_ratio: float = float(danger_crimson_count) / float(opaque_count)
	if black_ratio >= 0.10 and crimson_ratio >= 0.08:
		return {
			"ok": false,
			"reason": "enemy_orb_signature",
			"error": (
				(
					"Friendly blend_mix VFX contains enemy orb signature "
					+ "(#080710 void core %.0f%% + crimson %.0f%%)."
				) % [black_ratio * 100.0, crimson_ratio * 100.0]
			),
		}
	return {"ok": true, "reason": "ok"}
