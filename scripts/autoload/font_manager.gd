extends Node
## Central font loading for UI. Prefer this over per-script load() calls.
## Uses ResourceLoader (PCK-safe). Avoid FontFile.load_dynamic_font on res:// — that fails in exports.

const REGULAR_PATH := "res://assets/fonts/HomeVideo-Regular.ttf"
const BOLD_PATH := "res://assets/fonts/HomeVideo-Bold.ttf"
const MONO_PATH := "res://assets/fonts/VerilySerifMono.otf"

const SIZE_BODY := 20
const SIZE_HEADING := 30
const SIZE_TAB := 45
const SIZE_VALUE := 18
const SIZE_CHAT := 18

var regular: Font = null
var bold: Font = null
var mono: Font = null


func _ready() -> void:
	_load_fonts()


func _load_fonts() -> void:
	regular = _load_one(REGULAR_PATH)
	bold = _load_one(BOLD_PATH)
	mono = _load_one(MONO_PATH)


func _load_one(path: String) -> Font:
	if path.is_empty():
		return null
	# 1) Imported resource (works in editor + exported PCK)
	if ResourceLoader.exists(path):
		var res = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		if res is Font:
			return res as Font
	# 2) Fallback dynamic load (editor / loose files only — often fails in export)
	var ff := FontFile.new()
	var err := ff.load_dynamic_font(path)
	if err == OK:
		return ff
	push_warning("FontManager: failed to load %s" % path)
	return null


func get_regular() -> Font:
	if regular == null:
		_load_fonts()
	return regular


func get_bold() -> Font:
	if bold == null:
		_load_fonts()
	return bold


func get_mono() -> Font:
	if mono == null:
		_load_fonts()
	return mono


func apply_regular(control: Control, size: int = SIZE_BODY) -> void:
	if control == null:
		return
	var f := get_regular()
	if f:
		control.add_theme_font_override("font", f)
	control.add_theme_font_size_override("font_size", size)


func apply_bold(control: Control, size: int = SIZE_HEADING) -> void:
	if control == null:
		return
	var f := get_bold()
	if f:
		control.add_theme_font_override("font", f)
	control.add_theme_font_size_override("font_size", size)


func apply_mono(control: Control, size: int = SIZE_VALUE) -> void:
	if control == null:
		return
	var f := get_mono()
	if f:
		control.add_theme_font_override("font", f)
	control.add_theme_font_size_override("font_size", size)


func apply_tab(control: Control) -> void:
	apply_bold(control, SIZE_TAB)
