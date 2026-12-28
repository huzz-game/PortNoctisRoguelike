class_name TagRegistry
extends RefCounted
## Open StringName tag interning & multi-word PackedInt64Array bitset operations.
## Bits 0..5 are permanently reserved for the 6 canonical weapon scaling axes
## (`amount`, `area`, `duration`, `cooldown`, `pierce`, `crit`) so legacy 6-bit masks
## round-trip losslessly while supporting >64 arbitrary Mod tags with zero signed-int overflow.

const CANONICAL_SCALING_TAGS: Array[StringName] = [
	&"amount",
	&"area",
	&"duration",
	&"cooldown",
	&"pierce",
	&"crit",
]

const BUILTIN_EXTENDED_TAGS: Array[StringName] = [
	&"speed",
	&"range",
	&"delivery.projectile",
	&"delivery.beam",
	&"delivery.strike",
	&"delivery.zone",
	&"delivery.summon",
	&"delivery.orbit",
	&"delivery.deployable",
	&"delivery.pulse",
	&"delivery.melee",
	&"delivery.ground_runner",
	&"mechanic.starlight_beacon",
	&"mechanic.cuts_orbs",
	&"element.star",
	&"element.flame",
	&"element.frost",
	&"element.thunder",
	&"element.tide",
]

static var _initialized: bool = false
static var _tag_to_id: Dictionary = {}
static var _id_to_tag: Array[StringName] = []


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_tag_to_id.clear()
	_id_to_tag.clear()
	for t: StringName in CANONICAL_SCALING_TAGS:
		_register_raw(t)
	for t: StringName in BUILTIN_EXTENDED_TAGS:
		_register_raw(t)


static func reset_for_reload() -> void:
	_initialized = false
	ensure_initialized()


static func _register_raw(tag: StringName) -> int:
	if tag == &"":
		return -1
	if _tag_to_id.has(tag):
		return int(_tag_to_id[tag])
	var next_id: int = _id_to_tag.size()
	_tag_to_id[tag] = next_id
	_id_to_tag.append(tag)
	return next_id


static func intern(tag: StringName) -> int:
	ensure_initialized()
	return _register_raw(tag)


static func get_tag_count() -> int:
	ensure_initialized()
	return _id_to_tag.size()


static func get_word_count() -> int:
	var n: int = maxi(1, get_tag_count())
	return int(floor(float(n + 63) / 64.0))


static func empty_bitset() -> PackedInt64Array:
	var out := PackedInt64Array()
	out.resize(get_word_count())
	out.fill(0)
	return out


static func _bit_mask_for(bit_index: int) -> int:
	# Safe 64-bit two's-complement bit shift in GDScript (bit 63 is -9223372036854775808).
	var shift: int = bit_index & 63
	return 1 << shift


static func set_bit(bits: PackedInt64Array, tag_id: int) -> PackedInt64Array:
	if tag_id < 0:
		return bits
	var word_idx: int = tag_id >> 6
	var out: PackedInt64Array = bits.duplicate()
	if out.size() <= word_idx:
		var old_sz: int = out.size()
		out.resize(maxi(word_idx + 1, get_word_count()))
		for k: int in range(old_sz, out.size()):
			out[k] = 0
	out[word_idx] = out[word_idx] | _bit_mask_for(tag_id)
	return out


static func make_bitset(tags: Array) -> PackedInt64Array:
	ensure_initialized()
	var ids: Array[int] = []
	var max_word: int = get_word_count() - 1
	for raw_t: Variant in tags:
		var sn: StringName = StringName(str(raw_t))
		if sn == &"":
			continue
		var tid: int = _register_raw(sn)
		if tid >= 0:
			ids.append(tid)
			max_word = maxi(max_word, tid >> 6)
	var out := PackedInt64Array()
	out.resize(maxi(1, max_word + 1))
	out.fill(0)
	for tid: int in ids:
		var w_idx: int = tid >> 6
		out[w_idx] = out[w_idx] | _bit_mask_for(tid)
	return out


static func from_legacy_mask(mask: int) -> PackedInt64Array:
	ensure_initialized()
	var out: PackedInt64Array = empty_bitset()
	out[0] = mask & 63
	return out


static func to_legacy_mask(bits: PackedInt64Array) -> int:
	if bits.is_empty():
		return 0
	return int(bits[0] & 63)


static func bitset_is_empty(bits: PackedInt64Array) -> bool:
	for w: int in bits:
		if w != 0:
			return false
	return true


static func bitset_has_id(bits: PackedInt64Array, tag_id: int) -> bool:
	if tag_id < 0:
		return false
	var w_idx: int = tag_id >> 6
	if w_idx >= bits.size():
		return false
	return (bits[w_idx] & _bit_mask_for(tag_id)) != 0


static func bitset_has(bits: PackedInt64Array, tag: StringName) -> bool:
	ensure_initialized()
	if not _tag_to_id.has(tag):
		return false
	return bitset_has_id(bits, int(_tag_to_id[tag]))


static func bitset_has_any(a: PackedInt64Array, b: PackedInt64Array) -> bool:
	var n: int = mini(a.size(), b.size())
	for i: int in range(n):
		if (a[i] & b[i]) != 0:
			return true
	return false


static func bitset_has_all(a: PackedInt64Array, required: PackedInt64Array) -> bool:
	for i: int in range(required.size()):
		var req_w: int = required[i]
		if req_w == 0:
			continue
		var cur_w: int = a[i] if i < a.size() else 0
		if (cur_w & req_w) != req_w:
			return false
	return true


static func bitset_or(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var sz: int = maxi(maxi(a.size(), b.size()), get_word_count())
	var out := PackedInt64Array()
	out.resize(sz)
	for i: int in range(sz):
		var wa: int = a[i] if i < a.size() else 0
		var wb: int = b[i] if i < b.size() else 0
		out[i] = wa | wb
	return out


static func to_tag_names(bits: PackedInt64Array) -> Array[StringName]:
	ensure_initialized()
	var out: Array[StringName] = []
	for tid: int in range(_id_to_tag.size()):
		if bitset_has_id(bits, tid):
			out.append(_id_to_tag[tid])
	return out
