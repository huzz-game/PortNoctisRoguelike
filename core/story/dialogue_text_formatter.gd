class_name DialogueTextFormatter
extends RefCounted
## Semantic multi-color BBCode formatter for Port Noctis dialogue bodies.
## Highlights worldbuilding clues, items, places, characters, and time/hazard cues in
## four harmonious Starlight-palette hues on dark navy panels without double-wrapping
## existing BBCode tags or nested substrings (longest-match-first scan).

const COLOR_GOLD: String = "#FFD97D"   # Core items, star-core craft & mechanics
const COLOR_CYAN: String = "#7CE8FF"   # Locations, hubs, sea regions & facilities
const COLOR_AMBER: String = "#FFB067"  # Key people & factions
const COLOR_CRIMSON: String = "#FF7A8A" # Time windows, threats & anomalies

const TAG_COLORS: Dictionary = {
	"gold": COLOR_GOLD,
	"cyan": COLOR_CYAN,
	"amber": COLOR_AMBER,
	"red": COLOR_CRIMSON,
	"crimson": COLOR_CRIMSON,
}

## Ordered longest-first at lookup time via cached sorted list.
const KEYWORD_COLORS: Dictionary = {
	# Gold: items, craft & core mechanics
	"蚀锈星油罐": COLOR_GOLD,
	"固态星核": COLOR_GOLD,
	"仿刻星印": COLOR_GOLD,
	"碎潮圣戟": COLOR_GOLD,
	"星辉附魔": COLOR_GOLD,
	"星核附魔": COLOR_GOLD,
	"定态回路": COLOR_GOLD,
	"双盘怀表": COLOR_GOLD,
	"镇海古钟": COLOR_GOLD,
	"旧星盘": COLOR_GOLD,
	"旧罗盘": COLOR_GOLD,
	"隔光钳": COLOR_GOLD,
	"暗磷粉": COLOR_GOLD,
	"紫藤脂": COLOR_GOLD,
	"白昼星": COLOR_GOLD,
	"燃夜超载": COLOR_GOLD,
	"星核": COLOR_GOLD,
	"主核": COLOR_GOLD,
	"星屑": COLOR_GOLD,
	"星印": COLOR_GOLD,
	"星跃": COLOR_GOLD,
	# Cyan: locations, regions & facilities
	"出征契约铜碑": COLOR_CYAN,
	"琉璃蒸馏桌": COLOR_CYAN,
	"外港木栈桥": COLOR_CYAN,
	"落星酒馆": COLOR_CYAN,
	"紫霜浅滩": COLOR_CYAN,
	"沉舟雾湾": COLOR_CYAN,
	"星核坠坑": COLOR_CYAN,
	"潮汐暗渠": COLOR_CYAN,
	"北防城门": COLOR_CYAN,
	"高崖圣台": COLOR_CYAN,
	"地下密窖": COLOR_CYAN,
	"木栈桥": COLOR_CYAN,
	"南石堤": COLOR_CYAN,
	"无日港": COLOR_CYAN,
	"北门": COLOR_CYAN,
	# Amber: key characters & factions
	"执政议会": COLOR_AMBER,
	"零阶猎手": COLOR_AMBER,
	"西城队长": COLOR_AMBER,
	"苍寂长老": COLOR_AMBER,
	"阿兰德": COLOR_AMBER,
	"老锚": COLOR_AMBER,
	"林栖": COLOR_AMBER,
	"阿曜": COLOR_AMBER,
	"雾钟": COLOR_AMBER,
	"烁星": COLOR_AMBER,
	"克洛": COLOR_AMBER,
	"琉璃": COLOR_AMBER,
	"老木": COLOR_AMBER,
	"老沈": COLOR_AMBER,
	"墨鸦": COLOR_AMBER,
	"叶纸": COLOR_AMBER,
	"海伯": COLOR_AMBER,
	"赤霄": COLOR_AMBER,
	"议会": COLOR_AMBER,
	"#0": COLOR_AMBER,
	# Crimson: time windows, hazards & anomalies
	"暗蚀潮汐": COLOR_CRIMSON,
	"叛徒之夜": COLOR_CRIMSON,
	"退潮窗": COLOR_CRIMSON,
	"退潮钟": COLOR_CRIMSON,
	"23:45": COLOR_CRIMSON,
	"暗潮": COLOR_CRIMSON,
	"黑潮": COLOR_CRIMSON,
	"潮兽": COLOR_CRIMSON,
	"光压": COLOR_CRIMSON,
	"海市": COLOR_CRIMSON,
	"零点": COLOR_CRIMSON,
}

static var _sorted_keywords: Array[String] = []


static func _ensure_sorted_keywords() -> void:
	if not _sorted_keywords.is_empty():
		return
	var keys: Array[String] = []
	for k: Variant in KEYWORD_COLORS.keys():
		keys.append(str(k))
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	_sorted_keywords = keys


static func format_bbcode(raw_text: String) -> String:
	## Converts raw dialogue text into RichTextLabel BBCode with semantic keyword highlighting.
	## Supports explicit `{gold:text}` / `{cyan:text}` / `{amber:text}` / `{red:text}` spans
	## and automatically highlights worldbuilding keywords outside existing `[color=...]` tags.
	if raw_text.is_empty():
		return ""
	_ensure_sorted_keywords()
	var text: String = _expand_inline_shorthand(raw_text)
	var out: String = ""
	var i: int = 0
	var n: int = text.length()
	var in_color_tag: int = 0

	while i < n:
		# Pass existing BBCode tags untouched and track [color=...] nesting
		if text[i] == "[":
			var close_idx: int = text.find("]", i)
			if close_idx > i:
				var tag: String = text.substr(i, close_idx - i + 1)
				if tag.begins_with("[color="):
					in_color_tag += 1
				elif tag == "[/color]" and in_color_tag > 0:
					in_color_tag -= 1
				out += tag
				i = close_idx + 1
				continue

		if in_color_tag == 0:
			var matched_kw: String = ""
			for kw: String in _sorted_keywords:
				var klen: int = kw.length()
				if i + klen <= n and text.substr(i, klen) == kw:
					matched_kw = kw
					break
			if not matched_kw.is_empty():
				var col: String = str(KEYWORD_COLORS[matched_kw])
				out += "[color=%s]%s[/color]" % [col, matched_kw]
				i += matched_kw.length()
				continue

		out += text[i]
		i += 1
	return out


static func _expand_inline_shorthand(raw_text: String) -> String:
	var result: String = raw_text
	for tag_key: Variant in TAG_COLORS.keys():
		var key_str: String = str(tag_key)
		var prefix: String = "{%s:" % key_str
		var col_hex: String = str(TAG_COLORS[key_str])
		var pos: int = result.find(prefix)
		while pos != -1:
			var end_pos: int = result.find("}", pos + prefix.length())
			if end_pos == -1:
				break
			var inner: String = result.substr(pos + prefix.length(), end_pos - (pos + prefix.length()))
			var repl: String = "[color=%s]%s[/color]" % [col_hex, inner]
			result = result.substr(0, pos) + repl + result.substr(end_pos + 1)
			pos = result.find(prefix, pos + repl.length())
	return result
