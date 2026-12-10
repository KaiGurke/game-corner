extends RefCounted
class_name CrosshairProfile
## Crosshair config + compact share codes. Numeric fields are integers.

const EL_DOT := "dot"
const EL_INNER_LINES := "inner_lines"
const EL_OUTER_LINES := "outer_lines"
const EL_INNER_CIRCLE := "inner_circle"
const EL_OUTER_CIRCLE := "outer_circle"
const EL_INNER_SQUARE := "inner_square"
const EL_OUTER_SQUARE := "outer_square"
const EL_INNER_POLYGON := "inner_polygon"
const EL_OUTER_POLYGON := "outer_polygon"
const EL_INNER_BRACKET := "inner_bracket"
const EL_OUTER_BRACKET := "outer_bracket"
const EL_INNER_SQUARE_BRACKET := "inner_square_bracket"
const EL_OUTER_SQUARE_BRACKET := "outer_square_bracket"
const EL_INNER_TRI_BRACKET := "inner_tri_bracket"
const EL_OUTER_TRI_BRACKET := "outer_tri_bracket"

const ELEMENT_KEYS := [
	EL_DOT,
	EL_INNER_LINES, EL_OUTER_LINES,
	EL_INNER_CIRCLE, EL_OUTER_CIRCLE,
	EL_INNER_SQUARE, EL_OUTER_SQUARE,
	EL_INNER_POLYGON, EL_OUTER_POLYGON,
	EL_INNER_BRACKET, EL_OUTER_BRACKET,
	EL_INNER_SQUARE_BRACKET, EL_OUTER_SQUARE_BRACKET,
	EL_INNER_TRI_BRACKET, EL_OUTER_TRI_BRACKET,
]

const ELEMENT_LABELS := {
	EL_DOT: "Center Dot",
	EL_INNER_LINES: "Inner Lines",
	EL_OUTER_LINES: "Outer Lines",
	EL_INNER_CIRCLE: "Inner Circle",
	EL_OUTER_CIRCLE: "Outer Circle",
	EL_INNER_SQUARE: "Inner Square",
	EL_OUTER_SQUARE: "Outer Square",
	EL_INNER_POLYGON: "Inner Polygon",
	EL_OUTER_POLYGON: "Outer Polygon",
	EL_INNER_BRACKET: "Inner Round Bracket",
	EL_OUTER_BRACKET: "Outer Round Bracket",
	EL_INNER_SQUARE_BRACKET: "Inner Square Bracket",
	EL_OUTER_SQUARE_BRACKET: "Outer Square Bracket",
	EL_INNER_TRI_BRACKET: "Inner Triangle Bracket",
	EL_OUTER_TRI_BRACKET: "Outer Triangle Bracket",
}

const _CODE_TAGS := {
	EL_DOT: "d",
	EL_INNER_LINES: "i",
	EL_OUTER_LINES: "o",
	EL_INNER_CIRCLE: "c",
	EL_OUTER_CIRCLE: "r",
	EL_INNER_SQUARE: "s",
	EL_OUTER_SQUARE: "q",
	EL_INNER_POLYGON: "n",
	EL_OUTER_POLYGON: "m",
	EL_INNER_BRACKET: "b",
	EL_OUTER_BRACKET: "e",
	EL_INNER_SQUARE_BRACKET: "j",
	EL_OUTER_SQUARE_BRACKET: "k",
	EL_INNER_TRI_BRACKET: "t",
	EL_OUTER_TRI_BRACKET: "u",
}

const COLOR_TOKENS := {
	"g": Color(0, 1, 0, 1),
	"r": Color(1, 0.15, 0.15, 1),
	"y": Color(1, 1, 0, 1),
	"c": Color(0.2, 0.95, 1, 1),
	"p": Color(1, 0.4, 0.85, 1),
	"w": Color(1, 1, 1, 1),
	"k": Color(0, 0, 0, 1),
}

var elements: Dictionary = {}
var name: String = "Custom"


static func default_element(kind: String) -> Dictionary:
	var e := {
		"enabled": false,
		"color": Color(0.0, 1.0, 0.0, 1.0),
		"opacity": 1.0,
		"thickness": 2,
		"outline_enabled": true,
		"outline_color": Color(0, 0, 0, 1),
		"outline_thickness": 1,
		"size": 2,
		"length": 6,
		"gap": 3,
		"offset": 3,
		"radius": 20,
		"rotation": 0,
		"count": 4,
		"sides": 6,
		"corners_only": false,
		"bracket_arm": 4,
	}
	match kind:
		EL_DOT:
			e["enabled"] = false
			e["size"] = 2
		EL_INNER_LINES:
			e["enabled"] = true
			e["length"] = 4
			e["thickness"] = 2
			e["gap"] = 2
			e["offset"] = 2
			e["count"] = 4
			e["outline_thickness"] = 1
			e["outline_enabled"] = true
		EL_OUTER_LINES:
			e["length"] = 2
			e["thickness"] = 2
			e["gap"] = 10
			e["offset"] = 10
			e["count"] = 4
		EL_INNER_CIRCLE:
			e["radius"] = 12
			e["thickness"] = 2
		EL_OUTER_CIRCLE:
			e["radius"] = 28
			e["thickness"] = 2
		EL_INNER_SQUARE:
			e["radius"] = 14
			e["thickness"] = 2
		EL_OUTER_SQUARE:
			e["radius"] = 30
			e["thickness"] = 2
		EL_INNER_POLYGON:
			e["radius"] = 16
			e["thickness"] = 2
			e["sides"] = 6
		EL_OUTER_POLYGON:
			e["radius"] = 32
			e["thickness"] = 2
			e["sides"] = 6
		EL_INNER_BRACKET:
			e["length"] = 6
			e["gap"] = 8
			e["offset"] = 8
			e["thickness"] = 2
			e["count"] = 4
			e["bracket_arm"] = 4
		EL_OUTER_BRACKET:
			e["length"] = 4
			e["gap"] = 18
			e["thickness"] = 2
			e["count"] = 4
			e["bracket_arm"] = 4
		EL_INNER_SQUARE_BRACKET:
			e["length"] = 6
			e["gap"] = 8
			e["thickness"] = 2
			e["count"] = 4
			e["bracket_arm"] = 4
		EL_OUTER_SQUARE_BRACKET:
			e["length"] = 4
			e["gap"] = 18
			e["thickness"] = 2
			e["count"] = 4
			e["bracket_arm"] = 4
		EL_INNER_TRI_BRACKET:
			e["length"] = 6
			e["gap"] = 8
			e["thickness"] = 2
			e["count"] = 3
			e["bracket_arm"] = 4
		EL_OUTER_TRI_BRACKET:
			e["length"] = 4
			e["gap"] = 18
			e["thickness"] = 2
			e["count"] = 3
			e["bracket_arm"] = 4
	return e


static func make_default() -> CrosshairProfile:
	var p := CrosshairProfile.new()
	p.name = "Default"
	for k in ELEMENT_KEYS:
		p.elements[k] = default_element(k)
	return p


static func _blank_profile(preset_name: String) -> CrosshairProfile:
	## All elements off — build pro presets from a clean slate.
	var p := make_default()
	p.name = preset_name
	for k in ELEMENT_KEYS:
		p.elements[k]["enabled"] = false
	return p


static func _lines_preset(
	preset_name: String,
	col: Color,
	length: int,
	thickness: int,
	offset: int,
	outline: bool = false,
	outline_col: Color = Color.BLACK,
	outline_thick: int = 1,
	outline_opacity: float = 1.0
) -> CrosshairProfile:
	var p := _blank_profile(preset_name)
	var e: Dictionary = p.elements[EL_INNER_LINES]
	e["enabled"] = true
	e["color"] = col
	e["opacity"] = 1.0
	e["length"] = length
	e["thickness"] = thickness
	e["offset"] = offset
	e["gap"] = offset  # legacy alias
	e["count"] = 4
	e["rotation"] = 0
	e["outline_enabled"] = outline
	e["outline_color"] = outline_col
	e["outline_thickness"] = outline_thick
	e["outline_opacity"] = outline_opacity
	return p


static func _dot_preset(
	preset_name: String,
	col: Color,
	size: int,
	outline: bool = true,
	outline_col: Color = Color.BLACK,
	outline_thick: int = 1
) -> CrosshairProfile:
	var p := _blank_profile(preset_name)
	var e: Dictionary = p.elements[EL_DOT]
	e["enabled"] = true
	e["color"] = col
	e["opacity"] = 1.0
	e["size"] = size
	e["outline_enabled"] = outline
	e["outline_color"] = outline_col
	e["outline_thickness"] = outline_thick
	e["outline_opacity"] = 1.0
	return p


static func preset_list() -> Array:
	var out: Array = []
	out.append({"name": "Default", "profile": make_default()})
	var dot := make_default()
	dot.name = "Dot"
	dot.elements[EL_INNER_LINES]["enabled"] = false
	dot.elements[EL_DOT]["enabled"] = true
	dot.elements[EL_DOT]["size"] = 3
	out.append({"name": "Dot", "profile": dot})
	var cross := make_default()
	cross.name = "Cross"
	cross.elements[EL_DOT]["enabled"] = false
	cross.elements[EL_INNER_LINES]["length"] = 10
	cross.elements[EL_INNER_LINES]["gap"] = 2
	out.append({"name": "Cross", "profile": cross})
	var classic := make_default()
	classic.name = "Classic"
	classic.elements[EL_OUTER_LINES]["enabled"] = true
	classic.elements[EL_OUTER_LINES]["gap"] = 12
	classic.elements[EL_OUTER_LINES]["length"] = 3
	out.append({"name": "Classic", "profile": classic})
	var circle := make_default()
	circle.name = "Circle"
	circle.elements[EL_INNER_LINES]["enabled"] = false
	circle.elements[EL_INNER_CIRCLE]["enabled"] = true
	circle.elements[EL_INNER_CIRCLE]["radius"] = 16
	out.append({"name": "Circle", "profile": circle})
	var corners := make_default()
	corners.name = "Corners"
	corners.elements[EL_INNER_LINES]["enabled"] = false
	corners.elements[EL_INNER_SQUARE]["enabled"] = true
	corners.elements[EL_INNER_SQUARE]["corners_only"] = true
	corners.elements[EL_INNER_SQUARE]["radius"] = 18
	out.append({"name": "Corners", "profile": corners})
	var tri := make_default()
	tri.name = "Tri-Brackets"
	tri.elements[EL_INNER_LINES]["enabled"] = false
	tri.elements[EL_INNER_TRI_BRACKET]["enabled"] = true
	out.append({"name": "Tri-Brackets", "profile": tri})

	# --- Valorant pro presets (prosettings.net / public codes) ---
	# TenZ: cyan, length 2, thickness 2, offset 1, outline opacity 0
	var cyan := Color(0.0, 1.0, 1.0, 1.0)
	# VCRDB #67 (7.7M copies): 0;s;1;P;c;5;h;0;m;1;0l;4;0o;2;0a;1;0f;0;1b;0;S;c;4;o;1
	# length 4, offset 2, thickness 2 (Valorant default when 0t omitted), cyan, no outline
	out.append({
		"name": "TenZ",
		"profile": _lines_preset("TenZ", cyan, 4, 2, 2, false)
	})
	# Demon1 (current): white, length 3, thickness 1, offset 2, outline on
	out.append({
		"name": "Demon1",
		"profile": _lines_preset("Demon1", Color.WHITE, 3, 1, 2, true, Color.BLACK, 1, 1.0)
	})
	# nAts: green, length 2, thickness 1, offset 2, outline on
	out.append({
		"name": "nAts",
		"profile": _lines_preset("nAts", Color(0.0, 1.0, 0.0, 1.0), 2, 1, 2, true, Color.BLACK, 1, 1.0)
	})
	# yay (current): white center dot thickness 1 + outline
	out.append({
		"name": "yay",
		"profile": _dot_preset("yay", Color.WHITE, 1, true, Color.BLACK, 1)
	})
	# Asuna (prosettings): white length 2, thickness 1, offset 2, outline on
	# + outer lines length 2 thickness 1 offset 3
	var asuna := _lines_preset("Asuna", Color.WHITE, 2, 1, 2, true, Color.BLACK, 1, 1.0)
	var ao: Dictionary = asuna.elements[EL_OUTER_LINES]
	ao["enabled"] = true
	ao["color"] = Color.WHITE
	ao["opacity"] = 1.0
	ao["length"] = 2
	ao["thickness"] = 1
	ao["offset"] = 3
	ao["gap"] = 3
	ao["count"] = 4
	ao["outline_enabled"] = true
	ao["outline_color"] = Color.BLACK
	ao["outline_thickness"] = 1
	ao["outline_opacity"] = 1.0
	out.append({"name": "Asuna", "profile": asuna})
	return out


func duplicate_profile() -> CrosshairProfile:
	var p := CrosshairProfile.new()
	p.name = name
	p.elements = _deep_copy_elements(elements)
	return p


func _deep_copy_elements(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src.keys():
		var e: Dictionary = src[k]
		var ne := {}
		for pk in e.keys():
			var v = e[pk]
			if v is Color:
				ne[pk] = Color(v)
			else:
				ne[pk] = v
		out[k] = ne
	return out


func get_element(key: String) -> Dictionary:
	if elements.has(key):
		var e: Dictionary = elements[key]
		var d := default_element(key)
		for pk in d.keys():
			if not e.has(pk):
				e[pk] = d[pk]
		return e
	return default_element(key)


static func _i(v: Variant) -> int:
	return int(round(float(v)))


static func _color_hex(c: Color) -> String:
	var r := clampi(int(round(c.r * 255.0)), 0, 255)
	var g := clampi(int(round(c.g * 255.0)), 0, 255)
	var b := clampi(int(round(c.b * 255.0)), 0, 255)
	return "%02X%02X%02X" % [r, g, b]


static func _parse_hex(h: String) -> Color:
	var s: String = h.strip_edges().to_upper()
	if s.begins_with("#"):
		s = s.substr(1)
	if s.length() < 6:
		return Color(0.0, 1.0, 0.0, 1.0)
	var r: float = float(s.substr(0, 2).hex_to_int()) / 255.0
	var g: float = float(s.substr(2, 2).hex_to_int()) / 255.0
	var b: float = float(s.substr(4, 2).hex_to_int()) / 255.0
	var a: float = 1.0
	if s.length() >= 8:
		a = float(s.substr(6, 2).hex_to_int()) / 255.0
	return Color(r, g, b, a)


static func _color_token(c: Color) -> String:
	for tok in COLOR_TOKENS.keys():
		var ref: Color = COLOR_TOKENS[tok]
		if absf(c.r - ref.r) < 0.04 and absf(c.g - ref.g) < 0.04 and absf(c.b - ref.b) < 0.04:
			return tok
	return _color_hex(c)


static func _parse_color_token(s: String) -> Color:
	var t := s.strip_edges().to_lower()
	if COLOR_TOKENS.has(t):
		return COLOR_TOKENS[t]
	return _parse_hex(s)


func export_code() -> String:
	var chunks: PackedStringArray = []
	for k in ELEMENT_KEYS:
		chunks.append(_encode_element(k))
	return ";".join(chunks)


func _encode_element(key: String) -> String:
	var tag: String = _CODE_TAGS[key]
	var e: Dictionary = get_element(key)
	if not bool(e.get("enabled", false)):
		return "%s0" % tag
	var parts: PackedStringArray = []
	match key:
		EL_DOT:
			parts.append(str(_i(e.get("size", 2))))
		EL_INNER_LINES, EL_OUTER_LINES:
			parts.append(str(_i(e.get("length", 6))))
			parts.append(str(_i(e.get("offset", e.get("gap", 3)))))
			parts.append(str(_i(e.get("thickness", 2))))
			parts.append(str(_i(e.get("rotation", 0))))
			parts.append(str(clampi(_i(e.get("count", 4)), 1, 12)))
		EL_INNER_CIRCLE, EL_OUTER_CIRCLE:
			parts.append(str(_i(e.get("radius", 20))))
			parts.append(str(_i(e.get("thickness", 2))))
		EL_INNER_SQUARE, EL_OUTER_SQUARE:
			parts.append(str(_i(e.get("radius", 14))))
			parts.append(str(_i(e.get("thickness", 2))))
			parts.append("1" if bool(e.get("corners_only", false)) else "0")
			parts.append(str(_i(e.get("rotation", 0))))
		EL_INNER_POLYGON, EL_OUTER_POLYGON:
			parts.append(str(_i(e.get("radius", 16))))
			parts.append(str(_i(e.get("thickness", 2))))
			parts.append(str(clampi(_i(e.get("sides", 6)), 3, 16)))
			parts.append(str(_i(e.get("rotation", 0))))
		EL_INNER_BRACKET, EL_OUTER_BRACKET, EL_INNER_SQUARE_BRACKET, EL_OUTER_SQUARE_BRACKET, EL_INNER_TRI_BRACKET, EL_OUTER_TRI_BRACKET:
			parts.append(str(_i(e.get("length", 6))))
			parts.append(str(_i(e.get("offset", e.get("gap", 8)))))
			parts.append(str(_i(e.get("thickness", 2))))
			parts.append(str(_i(e.get("rotation", 0))))
			parts.append(str(clampi(_i(e.get("count", 4)), 1, 16)))
			parts.append(str(_i(e.get("bracket_arm", 4))))
	parts.append(_color_token(e.get("color", Color.GREEN)))
	var op := clampf(float(e.get("opacity", 1.0)), 0.0, 1.0)
	parts.append("a%d" % int(round(op * 100.0)))
	if bool(e.get("outline_enabled", true)):
		var oop := clampf(float(e.get("outline_opacity", 1.0)), 0.0, 1.0)
		parts.append("o%d%s" % [_i(e.get("outline_thickness", 1)), _color_token(e.get("outline_color", Color.BLACK))])
		parts.append("p%d" % int(round(oop * 100.0)))
	return tag + ",".join(parts)


func _decode_element(key: String, payload: String) -> void:
	var e := default_element(key)
	if payload == "0" or payload.is_empty():
		e["enabled"] = false
		elements[key] = e
		return
	e["enabled"] = true
	var parts := payload.split(",")
	var i := 0
	match key:
		EL_DOT:
			if i < parts.size(): e["size"] = _i(parts[i]); i += 1
		EL_INNER_LINES, EL_OUTER_LINES:
			if i < parts.size(): e["length"] = _i(parts[i]); i += 1
			if i < parts.size():
				var ov2 := _i(parts[i]); e["offset"] = ov2; e["gap"] = ov2; i += 1
			if i < parts.size(): e["thickness"] = _i(parts[i]); i += 1
			if i < parts.size(): e["rotation"] = _i(parts[i]); i += 1
			if i < parts.size() and str(parts[i]).is_valid_int(): e["count"] = clampi(_i(parts[i]), 1, 12); i += 1
		EL_INNER_CIRCLE, EL_OUTER_CIRCLE:
			if i < parts.size(): e["radius"] = _i(parts[i]); i += 1
			if i < parts.size(): e["thickness"] = _i(parts[i]); i += 1
		EL_INNER_SQUARE, EL_OUTER_SQUARE:
			if i < parts.size(): e["radius"] = _i(parts[i]); i += 1
			if i < parts.size(): e["thickness"] = _i(parts[i]); i += 1
			if i < parts.size(): e["corners_only"] = str(parts[i]) == "1"; i += 1
			if i < parts.size() and str(parts[i]).is_valid_int(): e["rotation"] = _i(parts[i]); i += 1
		EL_INNER_POLYGON, EL_OUTER_POLYGON:
			if i < parts.size(): e["radius"] = _i(parts[i]); i += 1
			if i < parts.size(): e["thickness"] = _i(parts[i]); i += 1
			if i < parts.size(): e["sides"] = clampi(_i(parts[i]), 3, 16); i += 1
			if i < parts.size() and str(parts[i]).is_valid_int(): e["rotation"] = _i(parts[i]); i += 1
		EL_INNER_BRACKET, EL_OUTER_BRACKET, EL_INNER_SQUARE_BRACKET, EL_OUTER_SQUARE_BRACKET, EL_INNER_TRI_BRACKET, EL_OUTER_TRI_BRACKET:
			if i < parts.size(): e["length"] = _i(parts[i]); i += 1
			if i < parts.size():
				var ov := _i(parts[i]); e["offset"] = ov; e["gap"] = ov; i += 1
			if i < parts.size(): e["thickness"] = _i(parts[i]); i += 1
			if i < parts.size(): e["rotation"] = _i(parts[i]); i += 1
			if i < parts.size() and str(parts[i]).is_valid_int(): e["count"] = clampi(_i(parts[i]), 1, 16); i += 1
			if i < parts.size() and str(parts[i]).is_valid_int(): e["bracket_arm"] = _i(parts[i]); i += 1
	if i < parts.size() and not str(parts[i]).begins_with("a") and not str(parts[i]).begins_with("o") and not str(parts[i]).begins_with("p"):
		e["color"] = _parse_color_token(str(parts[i])); i += 1
	if i < parts.size() and str(parts[i]).begins_with("a"):
		e["opacity"] = clampf(float(str(parts[i]).substr(1)) / 100.0, 0.0, 1.0); i += 1
	e["outline_enabled"] = false
	if i < parts.size() and str(parts[i]).begins_with("o"):
		e["outline_enabled"] = true
		var rest := str(parts[i]).substr(1)
		var j := 0
		while j < rest.length() and ((rest[j] >= "0" and rest[j] <= "9") or rest[j] == "."):
			j += 1
		if j > 0:
			e["outline_thickness"] = _i(rest.substr(0, j))
			rest = rest.substr(j)
		if not rest.is_empty():
			e["outline_color"] = _parse_color_token(rest)
		i += 1
	if i < parts.size() and str(parts[i]).begins_with("p"):
		e["outline_opacity"] = clampf(float(str(parts[i]).substr(1)) / 100.0, 0.0, 1.0)
	elements[key] = e


static func import_code(code: String) -> CrosshairProfile:
	var c := code.strip_edges()
	if c.is_empty():
		return null
	# Valorant native codes look like: 0;s;1;P;c;5;h;0;0l;4;0o;2;...
	if _looks_like_valorant_code(c):
		var vp := _import_valorant_code(c)
		if vp:
			return vp
	for prefix in ["GCX3;", "GCX3", "GCX2;", "GCX2", "GCX1:"]:
		if c.begins_with(prefix):
			c = c.substr(prefix.length()).strip_edges()
			break
	var parts := c.split(";")
	if parts.is_empty():
		return null
	var p := make_default()
	p.name = "Custom"
	var tag_to_key := {}
	for k in _CODE_TAGS.keys():
		tag_to_key[_CODE_TAGS[k]] = k
	for i in range(parts.size()):
		var chunk: String = parts[i]
		if chunk.is_empty():
			continue
		var tag := chunk.substr(0, 1)
		var payload := chunk.substr(1)
		if tag_to_key.has(tag):
			p._decode_element(str(tag_to_key[tag]), payload)
	return p


static func _looks_like_valorant_code(c: String) -> bool:
	# Valorant codes are semicolon tokens, often start with "0;" and contain "P;" section.
	if not c.contains(";"):
		return false
	if c.begins_with("GCX"):
		return false
	# Heuristic: has a P; primary section or classic 0l;/0o; tokens
	return c.contains("P;") or c.contains("0l;") or c.contains("0o;") or c.contains("0t;")


static func _valorant_color(idx: int) -> Color:
	## In-game crosshair colour dropdown indices (matched to pro codes).
	## c;1 = green (nAts), c;5 = cyan (TenZ).
	match idx:
		0:
			return Color(1.0, 1.0, 1.0, 1.0)       # White
		1:
			return Color(0.0, 1.0, 0.0, 1.0)       # Green
		2:
			return Color(0.5, 1.0, 0.0, 1.0)       # Yellow-Green
		3:
			return Color(0.0, 1.0, 0.0, 1.0)       # Green
		4:
			return Color(0.0, 0.85, 1.0, 1.0)      # Cyan (alt)
		5:
			return Color(0.0, 1.0, 1.0, 1.0)       # Cyan
		6:
			return Color(1.0, 0.4, 0.85, 1.0)      # Pink
		7:
			return Color(1.0, 0.15, 0.15, 1.0)     # Red
		8:
			return Color(1.0, 1.0, 1.0, 1.0)       # White (custom slot sometimes)
		_:
			return Color(0.0, 1.0, 0.0, 1.0)


static func _import_valorant_code(code: String) -> CrosshairProfile:
	## Parse Riot Valorant crosshair profile codes.
	## Only the primary section (P; ... until A; or S;) is applied so sniper
	## ADS tokens like S;c;4 cannot overwrite the main colour.
	var tokens: PackedStringArray = code.split(";")
	var map: Dictionary = {}
	const KEYS: Array[String] = [
		"s", "c", "h", "m", "o", "d", "z", "u", "t", "f", "b", "a",
		"0l", "0v", "0t", "0o", "0a", "0f", "0m", "0e", "0b", "0g",
		"1l", "1v", "1t", "1o", "1a", "1f", "1m", "1e", "1b", "1g",
	]
	var i: int = 0
	var in_primary: bool = false
	var seen_primary: bool = false
	while i < tokens.size():
		var t: String = str(tokens[i]).strip_edges()
		if t.is_empty():
			i += 1
			continue
		# Section markers
		if t == "P":
			in_primary = true
			seen_primary = true
			i += 1
			continue
		if t == "A" or t == "S":
			# Ads / Sniper — stop reading primary keys
			if seen_primary:
				in_primary = false
			i += 1
			continue
		# Some codes omit explicit P; treat leading tokens as primary until A/S
		if not seen_primary:
			in_primary = true
		if in_primary and t in KEYS and i + 1 < tokens.size():
			map[t] = str(tokens[i + 1]).strip_edges()
			i += 2
			continue
		i += 1

	var p: CrosshairProfile = _blank_profile("Imported")
	# --- Colour (primary only) ---
	var col: Color = Color(0.0, 1.0, 0.0, 1.0)
	var use_custom: bool = map.has("b") and str(map["b"]) != "0"
	if map.has("u") and (use_custom or not map.has("c")):
		col = _parse_hex(str(map["u"]))
	elif map.has("u") and use_custom:
		col = _parse_hex(str(map["u"]))
	elif map.has("c"):
		col = _valorant_color(int(float(str(map["c"]))))
	elif map.has("u"):
		col = _parse_hex(str(map["u"]))

	# --- Outline ---
	var outline_on: bool = false
	var outline_opacity: float = 1.0
	var outline_thick: int = 1
	if map.has("h"):
		outline_on = str(map["h"]) != "0"
	if map.has("o"):
		var ov: float = float(str(map["o"]))
		outline_opacity = clampf(ov, 0.0, 1.0)
		if outline_opacity > 0.001:
			outline_on = true
		else:
			outline_on = false
	if map.has("t"):
		var ts: String = str(map["t"])
		# bare t; = outline thickness (not 0t / 1t which are separate keys)
		if ts.is_valid_float():
			outline_thick = maxi(int(float(ts)), 0)

	# --- Center dot ---
	var dot_on: bool = map.has("d") and str(map["d"]) != "0"
	var dot_size: int = 2
	if map.has("z"):
		dot_size = maxi(int(float(str(map["z"]))), 1)
	if dot_on:
		var de: Dictionary = p.elements[EL_DOT]
		de["enabled"] = true
		de["color"] = col
		de["opacity"] = 1.0
		de["size"] = dot_size
		de["outline_enabled"] = outline_on
		de["outline_color"] = Color.BLACK
		de["outline_thickness"] = outline_thick
		de["outline_opacity"] = outline_opacity

	# --- Inner lines ---
	var inner_len: int = 4
	var inner_thick: int = 2
	var inner_off: int = 3
	var inner_op: float = 1.0
	var inner_on: bool = true
	if map.has("0b") and str(map["0b"]) == "0":
		inner_on = false
	if map.has("0l"):
		inner_len = maxi(int(float(str(map["0l"]))), 0)
	if map.has("0v"):
		inner_len = maxi(inner_len, maxi(int(float(str(map["0v"]))), 0))
	if map.has("0t"):
		inner_thick = maxi(int(float(str(map["0t"]))), 1)
	if map.has("0o"):
		inner_off = maxi(int(float(str(map["0o"]))), 0)
	if map.has("0a"):
		inner_op = clampf(float(str(map["0a"])), 0.0, 1.0)

	if inner_on and inner_len > 0:
		var ie: Dictionary = p.elements[EL_INNER_LINES]
		ie["enabled"] = true
		ie["color"] = col
		ie["opacity"] = inner_op
		ie["length"] = inner_len
		ie["thickness"] = inner_thick
		ie["offset"] = inner_off
		ie["gap"] = inner_off
		ie["count"] = 4
		ie["rotation"] = 0
		ie["outline_enabled"] = outline_on
		ie["outline_color"] = Color.BLACK
		ie["outline_thickness"] = outline_thick
		ie["outline_opacity"] = outline_opacity

	# --- Outer lines ---
	var outer_on: bool = false
	if map.has("1b"):
		outer_on = str(map["1b"]) != "0"
	if map.has("1l") or map.has("1o") or map.has("1t"):
		outer_on = true
	if map.has("1b") and str(map["1b"]) == "0":
		outer_on = false
	if outer_on:
		var ol: int = 2
		var ot: int = 2
		var oo: int = 10
		var opa: float = 1.0
		if map.has("1l"):
			ol = maxi(int(float(str(map["1l"]))), 0)
		if map.has("1t"):
			ot = maxi(int(float(str(map["1t"]))), 1)
		if map.has("1o"):
			oo = maxi(int(float(str(map["1o"]))), 0)
		if map.has("1a"):
			opa = clampf(float(str(map["1a"])), 0.0, 1.0)
		var oe: Dictionary = p.elements[EL_OUTER_LINES]
		oe["enabled"] = ol > 0
		oe["color"] = col
		oe["opacity"] = opa
		oe["length"] = ol
		oe["thickness"] = ot
		oe["offset"] = oo
		oe["gap"] = oo
		oe["count"] = 4
		oe["outline_enabled"] = outline_on
		oe["outline_color"] = Color.BLACK
		oe["outline_thickness"] = outline_thick
		oe["outline_opacity"] = outline_opacity

	p.name = "Valorant Import"
	return p



func to_dict() -> Dictionary:
	var els := {}
	for k in elements.keys():
		var e: Dictionary = elements[k]
		var ne := {}
		for pk in e.keys():
			var v = e[pk]
			if v is Color:
				ne[pk] = [v.r, v.g, v.b, v.a]
			else:
				ne[pk] = v
		els[k] = ne
	return {"name": name, "elements": els}


static func from_dict(d: Dictionary) -> CrosshairProfile:
	var p := make_default()
	p.name = str(d.get("name", "Custom"))
	var els = d.get("elements", {})
	if typeof(els) != TYPE_DICTIONARY:
		return p
	for k in ELEMENT_KEYS:
		if not els.has(k):
			continue
		var src: Dictionary = els[k]
		var dst: Dictionary = p.elements[k]
		for pk in dst.keys():
			if not src.has(pk):
				continue
			var v = src[pk]
			if pk == "color" or pk == "outline_color":
				if v is Array and v.size() >= 3:
					dst[pk] = Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if v.size() > 3 else 1.0)
				elif v is Color:
					dst[pk] = v
			else:
				dst[pk] = v
		p.elements[k] = dst
	return p
