extends Control

## Settings menu with pending changes → Apply / Save.
## Controls: up to 3 binds per action (primary + 2 extra).

const SETTINGS_PATH := "user://settings.cfg"
const MAX_BINDS := 3

const BIND_SECTIONS := {
	"Movement": [
		{"action": "move_forward", "label": "Move Forward"},
		{"action": "move_backward", "label": "Move Backward"},
		{"action": "move_left", "label": "Move Left"},
		{"action": "move_right", "label": "Move Right"},
		{"action": "jump", "label": "Jump"},
		{"action": "crouch", "label": "Crouch"},
		{"action": "sprint", "label": "Sprint"},
		{"action": "sneak", "label": "Sneak"},
	],
	"Equipment": [
		{"action": "interact", "label": "Interact"},
		{"action": "reload", "label": "Reload"},
	],
	"Other": [
		{"action": "escape_menu", "label": "Menu / Escape"},
		{"action": "noclip", "label": "Noclip"},
	],
	"Misc": [
		{"action": "limbo_console_toggle", "label": "Dev Console"},
		{"action": "limbo_console_search_history", "label": "Console History"},
		{"action": "chat", "label": "Chat"},
		{"action": "scoreboard", "label": "Scoreboard"},
		{"action": "third_person", "label": "Third Person"},
	],
}

const RESOLUTION_CANDIDATES := [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]
const FPS_LIMITS := [30, 60, 120, 165, 300, 0]

@onready var controls_scroll: ScrollContainer = %ScrollContainer
@onready var section_movement: VBoxContainer = %SectionMovement
@onready var section_equipment: VBoxContainer = %SectionEquipment
@onready var section_other: VBoxContainer = %SectionOther
@onready var sensitivity_value_label: Label = %SensitivityValue
@onready var sensitivity_slider: HSlider = $TabContainer/General/ScrollContainer/Content/MouseSection/MouseVBox/SensitivityRow/SensitivitySlider  # may move under RightCol; refreshed in extras

var _invert_check: CheckButton
var _status_label: Label

## Applied (live) values
var mouse_sensitivity: float = 1.0
var invert_mouse: bool = false
var scoped_multiplier: float = 1.0
var raw_input: bool = true
var enemy_highlight: bool = true
var enemy_highlight_color: String = "yellow"
var enemy_highlight_custom: Color = Color(1.0, 0.92, 0.15, 1.0)
var teammate_highlight: bool = false
var teammate_highlight_color: String = "cyan"
var teammate_highlight_custom: Color = Color(0.2, 0.95, 1.0, 1.0)
var hurt_mic_device: String = ""
var master_volume: float = 1.0
var music_volume: float = 1.0
var ui_volume: float = 1.0
var window_mode_index: int = 0
var resolution_index: int = 0
var vsync_on: bool = false
var fps_limit_index: int = 5  ## Unlimited (last entry in FPS_LIMITS)

## Pending (edited in UI, not live until Apply)
var _pending: Dictionary = {}
var _pending_binds: Dictionary = {}  # action -> Array[InputEvent]

var _listening_action: String = ""
var _listening_slot: int = -1
var _bind_buttons: Dictionary = {}  # "action:slot" -> Button

var _supported_resolutions: Array[Vector2i] = []
var _selected_resolution: Vector2i = Vector2i(1920, 1080)

## Crosshair editor state
var _pending_crosshair: CrosshairProfile = null
var _crosshair_preview: CrosshairView = null
var _crosshair_pixel_preview: CrosshairView = null
var _crosshair_code_edit: LineEdit = null
var _crosshair_preset_option: OptionButton = null
var _crosshair_saved_preset_option: OptionButton = null
var _crosshair_saved_preset_meta: Array = []
var _crosshair_save_name_edit: LineEdit = null
## Parallel to OptionButton items: { "kind": "builtin"|"saved", "index": int }
var _crosshair_preset_meta: Array = []
var _crosshair_element_panels: Dictionary = {}  # key -> PanelContainer


const FONT_REGULAR_PATH := "res://assets/fonts/HomeVideo-Regular.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/HomeVideo-Bold.ttf"
const FONT_MONO_PATH := "res://assets/fonts/VerilySerifMono.otf"
const FONT_SIZE_BODY := 20
const FONT_SIZE_HEADING := 30
const FONT_SIZE_TAB := 45
const FONT_SIZE_VALUE := 18
## Minimum width for setting labels so text is not clipped by sliders.
const LABEL_COL_MIN_WIDTH := 200.0
const CONTROL_COL_MIN_WIDTH := 220.0
## Scoreboard panel blue.
const UI_BLUE := Color(0.235, 0.235, 0.67, 0.92)
const UI_BLUE_DIM := Color(0.18, 0.18, 0.52, 0.95)
const UI_BLUE_HOVER := Color(0.30, 0.30, 0.78, 0.95)
const UI_BLUE_SELECTED := Color(0.28, 0.28, 0.82, 1.0)
const UI_BLUE_DROPDOWN := Color(0.10, 0.10, 0.32, 0.98)
const UI_EXIT_RED := Color(0.79, 0.17, 0.14, 1.0)
const UI_TAB_GOLD := Color(1.0, 0.85, 0.3, 1.0)

var _font_regular: Font = null
var _font_bold: Font = null
var _font_mono: Font = null
var _pending_crosshair_enabled: bool = true
var _crosshair_master_toggle: CheckButton = null
var _misalign_tip_panel: PanelContainer = null
var _misalign_info_btn: Button = null


func _ready() -> void:
	visible = false
	set_process(false)
	_load_settings_fonts()
	_ensure_misc_section()
	_ensure_invert_toggle()
	_ensure_general_extras()
	_ensure_apply_save_buttons()
	_ensure_crosshair_tab()
	_ensure_voice_chat_settings()
	_ensure_audio_general_style()
	_load_settings()
	_copy_applied_to_pending()
	_populate_supported_resolutions()
	_sync_ui_from_pending()
	_populate_bind_sections()
	_capture_current_binds_to_pending()
	_refresh_all_bind_labels()
	_sync_crosshair_ui_from_pending()
	call_deferred("_center_settings_panel")
	call_deferred("_place_footer_buttons")
	call_deferred("_apply_settings_style")


func _load_settings_fonts() -> void:
	var fm = get_node_or_null("/root/FontManager")
	if fm:
		_font_regular = fm.get_regular()
		_font_bold = fm.get_bold()
		_font_mono = fm.get_mono()
		return
	if ResourceLoader.exists(FONT_REGULAR_PATH):
		_font_regular = load(FONT_REGULAR_PATH) as Font
	if ResourceLoader.exists(FONT_BOLD_PATH):
		_font_bold = load(FONT_BOLD_PATH) as Font
	if ResourceLoader.exists(FONT_MONO_PATH):
		_font_mono = load(FONT_MONO_PATH) as Font


func _flat(color: Color, expand: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(4)
	if expand > 0.0:
		s.expand_margin_left = expand
		s.expand_margin_right = expand
		s.expand_margin_top = 2.0
		s.expand_margin_bottom = 2.0
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


func _empty_tab_style() -> StyleBoxEmpty:
	var s := StyleBoxEmpty.new()
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	return s


func _apply_tab_container_chrome(tc: TabContainer) -> void:
	if _font_bold:
		tc.add_theme_font_override("font", _font_bold)
	tc.add_theme_font_size_override("font_size", FONT_SIZE_TAB)
	tc.add_theme_constant_override("side_margin", 8)
	tc.add_theme_constant_override("tab_separation", 10)
	# Panel + tab bar share the same blue (no brighter/darker tab strip).
	tc.add_theme_stylebox_override("panel", _flat(UI_BLUE_DIM))
	tc.add_theme_stylebox_override("tabbar_background", _flat(UI_BLUE_DIM))
	# Tab buttons: empty background
	tc.add_theme_stylebox_override("tab_unselected", _empty_tab_style())
	tc.add_theme_stylebox_override("tab_hovered", _empty_tab_style())
	tc.add_theme_stylebox_override("tab_selected", _empty_tab_style())
	tc.add_theme_stylebox_override("tab_disabled", _empty_tab_style())
	# Selected tab title → gold
	tc.add_theme_color_override("font_selected_color", UI_TAB_GOLD)
	tc.add_theme_color_override("font_unselected_color", Color(0.92, 0.92, 1.0, 1.0))
	tc.add_theme_color_override("font_hovered_color", Color(1.0, 0.95, 0.7, 1.0))


func _apply_button_blue(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _flat(UI_BLUE))
	btn.add_theme_stylebox_override("hover", _flat(UI_BLUE_HOVER))
	btn.add_theme_stylebox_override("pressed", _flat(UI_BLUE_SELECTED))
	btn.add_theme_stylebox_override("focus", _flat(UI_BLUE_HOVER))
	if _font_regular:
		btn.add_theme_font_override("font", _font_regular)
	btn.add_theme_font_size_override("font_size", FONT_SIZE_BODY)


func _center_settings_panel() -> void:
	## Keep the settings window vertically centered (symmetric top/bottom).
	var tabs := get_node_or_null("TabContainer") as Control
	if tabs == null:
		return
	var half_h := 473.0
	tabs.anchor_left = 0.5
	tabs.anchor_right = 0.5
	tabs.anchor_top = 0.5
	tabs.anchor_bottom = 0.5
	tabs.offset_left = -732.0
	tabs.offset_right = 732.0
	tabs.offset_top = -half_h
	tabs.offset_bottom = half_h


func _find_typed_child(root: Node, node_name: String, type_name: String) -> Node:
	if root == null:
		return null
	for c in root.get_children():
		if str(c.name) == node_name and c.get_class() == type_name:
			return c
		var found := _find_typed_child(c, node_name, type_name)
		if found:
			return found
	return null


func _apply_settings_style() -> void:
	_apply_settings_fonts()
	_apply_settings_colors()
	_style_all_option_buttons(self)
	_style_all_check_buttons(self)
	_fix_video_tab_layout()
	_bump_content_separations(self)


func _style_check_button(cb: CheckButton) -> void:
	## No gray plate behind the switch — empty backgrounds.
	var empty := StyleBoxEmpty.new()
	cb.add_theme_stylebox_override("normal", empty)
	cb.add_theme_stylebox_override("pressed", empty)
	cb.add_theme_stylebox_override("hover", empty)
	cb.add_theme_stylebox_override("hover_pressed", empty)
	cb.add_theme_stylebox_override("disabled", empty)
	cb.add_theme_stylebox_override("focus", empty)


func _style_all_check_buttons(node: Node) -> void:
	if node is CheckButton:
		_style_check_button(node as CheckButton)
	for c in node.get_children():
		_style_all_check_buttons(c)


func _dropdown_style() -> StyleBoxFlat:
	var s := _flat(UI_BLUE_DROPDOWN)
	s.content_margin_left = 14.0
	s.content_margin_right = 10.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


func _style_option_button(ob: OptionButton) -> void:
	var s := _dropdown_style()
	ob.add_theme_stylebox_override("normal", s)
	ob.add_theme_stylebox_override("hover", _flat(UI_BLUE_HOVER))
	ob.add_theme_stylebox_override("pressed", _flat(UI_BLUE_SELECTED))
	ob.add_theme_stylebox_override("focus", s)
	# Value font = VerilySerifMono
	if _font_mono:
		ob.add_theme_font_override("font", _font_mono)
	ob.add_theme_font_size_override("font_size", FONT_SIZE_VALUE)
	var popup := ob.get_popup()
	if popup:
		popup.add_theme_stylebox_override("panel", _flat(UI_BLUE_DROPDOWN))
		popup.add_theme_stylebox_override("hover", _flat(UI_BLUE_HOVER))
		if _font_mono:
			popup.add_theme_font_override("font", _font_mono)
			popup.add_theme_font_override("font_separator", _font_mono)
		popup.add_theme_font_size_override("font_size", FONT_SIZE_VALUE)
		popup.add_theme_constant_override("item_start_padding", 14)
		popup.add_theme_constant_override("item_end_padding", 10)


func _style_all_option_buttons(node: Node) -> void:
	if node is OptionButton:
		_style_option_button(node as OptionButton)
	for c in node.get_children():
		_style_all_option_buttons(c)


func _fix_video_tab_layout() -> void:
	## Grid 2 columns: each label shares a row with its control (H+V aligned).
	## Left column text right-aligned; right column widgets left-aligned.
	var rows := get_node_or_null("TabContainer/Video/VideoTabs/General/Rows") as HBoxContainer
	if rows == null:
		return
	if rows.get_node_or_null("VideoGrid") != null:
		return

	var pairs: Array = []
	var old_labels := rows.get_node_or_null("Labels") as VBoxContainer
	var old_controls := rows.get_node_or_null("ControlsCol") as VBoxContainer
	var video_cols := rows.get_node_or_null("VideoColumns") as HBoxContainer
	var video_rows := rows.get_node_or_null("VideoRows") as VBoxContainer

	if old_labels and old_controls:
		var ln: Array = old_labels.get_children()
		var cn: Array = old_controls.get_children()
		for i in range(mini(ln.size(), cn.size())):
			pairs.append({"label": ln[i], "control": cn[i]})
		for p in pairs:
			(p.label as Node).get_parent().remove_child(p.label)
			(p.control as Node).get_parent().remove_child(p.control)
		old_labels.queue_free()
		old_controls.queue_free()
	elif video_cols:
		var lc := video_cols.get_node_or_null("Labels") as VBoxContainer
		var cc := video_cols.get_node_or_null("ControlsCol") as VBoxContainer
		if lc and cc:
			var ln2: Array = lc.get_children()
			var cn2: Array = cc.get_children()
			for i in range(mini(ln2.size(), cn2.size())):
				pairs.append({"label": ln2[i], "control": cn2[i]})
			for p in pairs:
				(p.label as Node).get_parent().remove_child(p.label)
				(p.control as Node).get_parent().remove_child(p.control)
		video_cols.queue_free()
	elif video_rows:
		for row in video_rows.get_children():
			if row.get_child_count() < 2:
				continue
			var lab: Node = row.get_child(0)
			var ctl: Node = row.get_child(1)
			row.remove_child(lab)
			row.remove_child(ctl)
			pairs.append({"label": lab, "control": ctl})
		video_rows.queue_free()
	else:
		return
	if pairs.is_empty():
		return

	const ROW_H := 44.0
	const CTRL_W := 160.0

	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.name = "VideoGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(grid)

	for p in pairs:
		var lbl := p.label as Label
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, ROW_H)
		lbl.size_flags_horizontal = Control.SIZE_FILL
		lbl.size_flags_vertical = Control.SIZE_FILL
		if _font_regular:
			lbl.add_theme_font_override("font", _font_regular)
		lbl.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
		grid.add_child(lbl)

		var cell := HBoxContainer.new()
		cell.custom_minimum_size = Vector2(CTRL_W, ROW_H)
		cell.size_flags_horizontal = Control.SIZE_FILL
		cell.size_flags_vertical = Control.SIZE_FILL
		cell.alignment = BoxContainer.ALIGNMENT_BEGIN
		grid.add_child(cell)

		var ctrl: Control = p.control as Control
		ctrl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if ctrl is OptionButton:
			ctrl.custom_minimum_size = Vector2(CTRL_W, ROW_H)
			_style_option_button(ctrl as OptionButton)
			if _font_regular:
				(ctrl as OptionButton).add_theme_font_override("font", _font_regular)
			(ctrl as OptionButton).add_theme_font_size_override("font_size", FONT_SIZE_BODY)
			var popup := (ctrl as OptionButton).get_popup()
			if popup and _font_regular:
				popup.add_theme_font_override("font", _font_regular)
				popup.add_theme_font_size_override("font_size", FONT_SIZE_BODY)
		elif ctrl is CheckButton:
			ctrl.custom_minimum_size = Vector2(0, ROW_H)
			(ctrl as CheckButton).alignment = HORIZONTAL_ALIGNMENT_LEFT
			_style_check_button(ctrl as CheckButton)
		cell.add_child(ctrl)


func _bump_content_separations(node: Node) -> void:
	## More space between headings and body rows.
	if node is VBoxContainer:
		var vb := node as VBoxContainer
		var n := str(vb.name)
		if n == "Content" or n.contains("VBox") or n.contains("Section") or n == "CrosshairEditor":
			var cur := vb.get_theme_constant("separation")
			vb.add_theme_constant_override("separation", maxi(cur, 16))
	for c in node.get_children():
		_bump_content_separations(c)


func _apply_settings_colors() -> void:
	# Main + nested tab containers (subtabs match main tabs).
	_apply_tab_containers_recursive(self)
	# Panel section backgrounds inside content.
	_tint_panel_containers_recursive(self)
	# Standard buttons → blue (Exit stays red).
	_style_buttons_recursive(self)
	var exit_btn := get_node_or_null("ExitSettings") as Button
	if exit_btn:
		_style_exit_button(exit_btn)


func _apply_tab_containers_recursive(node: Node) -> void:
	if node is TabContainer:
		_apply_tab_container_chrome(node as TabContainer)
	for c in node.get_children():
		_apply_tab_containers_recursive(c)


func _tint_panel_containers_recursive(node: Node) -> void:
	if node is PanelContainer and str(node.name) != "CrosshairEditor":
		var pc := node as PanelContainer
		# Don't override the full-screen dim ColorRect parent chain panels too aggressively;
		# only panels that already had a section style.
		if pc.get_theme_stylebox("panel") != null or str(pc.name).contains("Section") \
				or str(pc.name).contains("Mouse") or str(pc.name).contains("Panel"):
			pc.add_theme_stylebox_override("panel", _flat(Color(UI_BLUE.r, UI_BLUE.g, UI_BLUE.b, 0.55)))
	for c in node.get_children():
		_tint_panel_containers_recursive(c)


func _style_buttons_recursive(node: Node) -> void:
	for c in node.get_children():
		if c is Button and not (c is CheckButton) and not (c is OptionButton) and not (c is ColorPickerButton):
			if str(c.name) == "ExitSettings":
				pass
			else:
				_apply_button_blue(c as Button)
		_style_buttons_recursive(c)


func _style_exit_button(btn: Button) -> void:
	## Empty background like tabs; red label; aligned with main tab bar.
	var tabs := get_node_or_null("TabContainer") as Control
	var empty := _empty_tab_style()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.add_theme_color_override("font_color", UI_EXIT_RED)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.35, 0.3, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.75, 0.12, 0.1, 1.0))
	if _font_bold:
		btn.add_theme_font_override("font", _font_bold)
	btn.add_theme_font_size_override("font_size", FONT_SIZE_TAB)
	if tabs:
		btn.anchor_left = 0.5
		btn.anchor_right = 0.5
		btn.anchor_top = 0.5
		btn.anchor_bottom = 0.5
		btn.offset_left = tabs.offset_right - 130.0
		btn.offset_right = tabs.offset_right
		btn.offset_top = tabs.offset_top
		btn.offset_bottom = tabs.offset_top + 58.0


func _apply_settings_fonts() -> void:
	var tabs := get_node_or_null("TabContainer") as TabContainer
	if tabs:
		if _font_bold:
			tabs.add_theme_font_override("font", _font_bold)
		tabs.add_theme_font_size_override("font_size", FONT_SIZE_TAB)
	_apply_fonts_recursive(self)


func _is_heading_label(lbl: Label) -> bool:
	var n := str(lbl.name)
	if n.contains("Header") or n.contains("Title"):
		return true
	if lbl.get_theme_font_size("font_size") >= 26:
		return true
	return false


func _apply_fonts_recursive(node: Node) -> void:
	for c in node.get_children():
		if c is Label:
			var lbl := c as Label
			var n := str(lbl.name)
			if n.ends_with("_val") or n.contains("Value") or n == "StatusLabel":
				if _font_mono:
					lbl.add_theme_font_override("font", _font_mono)
				elif _font_regular:
					lbl.add_theme_font_override("font", _font_regular)
				lbl.add_theme_font_size_override("font_size", FONT_SIZE_VALUE)
			elif _is_heading_label(lbl):
				if _font_regular:
					lbl.add_theme_font_override("font", _font_regular)
				lbl.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
				# Extra space under section titles.
				var sb := StyleBoxEmpty.new()
				sb.content_margin_top = 10.0
				sb.content_margin_bottom = 14.0
				lbl.add_theme_stylebox_override("normal", sb)
			else:
				if _font_regular:
					lbl.add_theme_font_override("font", _font_regular)
				lbl.add_theme_font_size_override("font_size", FONT_SIZE_BODY)
		elif c is Button and not (c is CheckButton) and not (c is OptionButton) and not (c is ColorPickerButton):
			var btn := c as Button
			if str(btn.name) != "ExitSettings":
				if _font_regular:
					btn.add_theme_font_override("font", _font_regular)
				btn.add_theme_font_size_override("font_size", FONT_SIZE_BODY)
		elif c is OptionButton:
			# Dropdown values → mono
			if _font_mono:
				c.add_theme_font_override("font", _font_mono)
			elif _font_regular:
				c.add_theme_font_override("font", _font_regular)
			c.add_theme_font_size_override("font_size", FONT_SIZE_VALUE)
		elif c is CheckButton or c is LineEdit:
			if _font_regular:
				c.add_theme_font_override("font", _font_regular)
			c.add_theme_font_size_override("font_size", FONT_SIZE_BODY)
		_apply_fonts_recursive(c)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Capture rebind
	if not _listening_action.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
				_cancel_listening()
				get_viewport().set_input_as_handled()
				return
			_finish_rebind(event)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed:
			_finish_rebind(event)
			get_viewport().set_input_as_handled()
			return
		return
	if event.is_action_pressed("escape_menu"):
		_close_menu()
		get_viewport().set_input_as_handled()


func _open_menu() -> void:
	visible = true
	_copy_applied_to_pending()
	_capture_current_binds_to_pending()
	_sync_ui_from_pending()
	_refresh_all_bind_labels()
	_set_status("")


func _close_menu() -> void:
	_cancel_listening()
	visible = false


# ---------------------------------------------------------------------------
# UI bootstrap helpers (scene patches without full rewrite)
# ---------------------------------------------------------------------------

func _ensure_invert_toggle() -> void:
	var mouse_vbox := get_node_or_null("TabContainer/General/ScrollContainer/Content/MouseSection/MouseVBox")
	if mouse_vbox == null:
		return
	if mouse_vbox.has_node("InvertRow"):
		_invert_check = mouse_vbox.get_node("InvertRow/InvertMouse") as CheckButton
	else:
		var row := HBoxContainer.new()
		row.name = "InvertRow"
		row.add_theme_constant_override("separation", 16)
		var label := Label.new()
		label.text = "Invert Mouse Y"
		label.custom_minimum_size = Vector2(180, 0)
		label.add_theme_font_size_override("font_size", 22)
		row.add_child(label)
		_invert_check = CheckButton.new()
		_invert_check.name = "InvertMouse"
		_invert_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_invert_check.toggled.connect(_on_invert_toggled)
		row.add_child(_invert_check)
		mouse_vbox.add_child(row)
	_ensure_hurt_sound_placeholder()



func _ensure_general_extras() -> void:
	var content := get_node_or_null("TabContainer/General/ScrollContainer/Content")
	if content == null:
		return

	# --- Accessibility at top ---
	if not content.has_node("AccessibilityHeader"):
		var a_header := Label.new()
		a_header.name = "AccessibilityHeader"
		a_header.text = "Accessibility"
		a_header.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
		content.add_child(a_header)
		content.move_child(a_header, 0)

		var a_section := PanelContainer.new()
		a_section.name = "AccessibilitySection"
		content.add_child(a_section)
		content.move_child(a_section, 1)

		var av := VBoxContainer.new()
		av.add_theme_constant_override("separation", 8)
		a_section.add_child(av)

		# Enemy Highlight | toggle + color + optional custom picker
		var row1: HBoxContainer = HBoxContainer.new()
		row1.add_theme_constant_override("separation", 12)
		av.add_child(row1)
		var hl: Label = Label.new()
		hl.text = "Enemy Highlight"
		hl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row1.add_child(hl)
		var controls: HBoxContainer = HBoxContainer.new()
		controls.add_theme_constant_override("separation", 10)
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_child(controls)
		var hcheck: CheckButton = CheckButton.new()
		hcheck.name = "EnemyHighlightToggle"
		hcheck.text = ""
		hcheck.set_pressed_no_signal(enemy_highlight)
		hcheck.toggled.connect(func(on: bool) -> void:
			_pending["enemy_highlight"] = on
		)
		controls.add_child(hcheck)
		var copt: OptionButton = OptionButton.new()
		copt.name = "EnemyHighlightColor"
		copt.custom_minimum_size = Vector2(120, 0)
		for item in ["Yellow", "Purple", "Red", "Custom"]:
			copt.add_item(item)
		var color_map: Dictionary = {"yellow": 0, "purple": 1, "red": 2, "custom": 3}
		var idx: int = int(color_map.get(enemy_highlight_color, 0))
		copt.select(idx)
		var enemy_picker: ColorPickerButton = ColorPickerButton.new()
		enemy_picker.name = "EnemyHighlightCustom"
		enemy_picker.custom_minimum_size = Vector2(48, 28)
		enemy_picker.color = enemy_highlight_custom
		enemy_picker.visible = enemy_highlight_color == "custom"
		enemy_picker.color_changed.connect(func(c: Color) -> void:
			_pending["enemy_highlight_custom"] = c
		)
		copt.item_selected.connect(func(i: int) -> void:
			var names: Array = ["yellow", "purple", "red", "custom"]
			_pending["enemy_highlight_color"] = names[i]
			enemy_picker.visible = names[i] == "custom"
		)
		controls.add_child(copt)
		controls.add_child(enemy_picker)

		# Teammate Highlight | toggle + cyan/green/custom
		var row2: HBoxContainer = HBoxContainer.new()
		row2.add_theme_constant_override("separation", 12)
		av.add_child(row2)
		var tl: Label = Label.new()
		tl.text = "Teammate Highlight"
		tl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row2.add_child(tl)
		var tcontrols: HBoxContainer = HBoxContainer.new()
		tcontrols.add_theme_constant_override("separation", 10)
		tcontrols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(tcontrols)
		var tcheck: CheckButton = CheckButton.new()
		tcheck.name = "TeammateHighlightToggle"
		tcheck.set_pressed_no_signal(teammate_highlight)
		tcheck.toggled.connect(func(on: bool) -> void:
			_pending["teammate_highlight"] = on
		)
		tcontrols.add_child(tcheck)
		var topt: OptionButton = OptionButton.new()
		topt.name = "TeammateHighlightColor"
		topt.custom_minimum_size = Vector2(120, 0)
		for item2 in ["Cyan", "Green", "Custom"]:
			topt.add_item(item2)
		var tmap: Dictionary = {"cyan": 0, "green": 1, "custom": 2}
		topt.select(int(tmap.get(teammate_highlight_color, 0)))
		var team_picker: ColorPickerButton = ColorPickerButton.new()
		team_picker.name = "TeammateHighlightCustom"
		team_picker.custom_minimum_size = Vector2(48, 28)
		team_picker.color = teammate_highlight_custom
		team_picker.visible = teammate_highlight_color == "custom"
		team_picker.color_changed.connect(func(c: Color) -> void:
			_pending["teammate_highlight_custom"] = c
		)
		topt.item_selected.connect(func(i: int) -> void:
			var names2: Array = ["cyan", "green", "custom"]
			_pending["teammate_highlight_color"] = names2[i]
			team_picker.visible = names2[i] == "custom"
		)
		tcontrols.add_child(topt)
		tcontrols.add_child(team_picker)

	# --- Mouse: Aim Sensitivity (Valorant units) + scoped below it + raw input ---
	var sens_lbl := content.find_child("SensitivityLabel", true, false) as Label
	if sens_lbl:
		sens_lbl.text = "Aim Sensitivity"
		sens_lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	var sens_slider := content.find_child("SensitivitySlider", true, false) as HSlider
	if sens_slider:
		# Valorant-like range (still allows higher for preference)
		sens_slider.min_value = 0.01
		sens_slider.max_value = 5.0
		sens_slider.step = 0.01
	var mouse_vbox := get_node_or_null("TabContainer/General/ScrollContainer/Content/MouseSection/MouseVBox")
	if mouse_vbox:
		# Remove DPI / eDPI if present from older builds
		for dead in ["DpiRow"]:
			var n := mouse_vbox.get_node_or_null(dead)
			if n:
				n.queue_free()
		if not mouse_vbox.has_node("ScopedRow"):
			var srow := HBoxContainer.new()
			srow.name = "ScopedRow"
			srow.add_theme_constant_override("separation", 12)
			var sl := Label.new()
			sl.text = "Scoped Multiplier"
			sl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
			sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			srow.add_child(sl)
			var sslider := HSlider.new()
			sslider.name = "ScopedSlider"
			sslider.min_value = 0.1
			sslider.max_value = 2.0
			sslider.step = 0.01
			sslider.value = scoped_multiplier
			sslider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			srow.add_child(sslider)
			var sval := Label.new()
			sval.name = "ScopedValue"
			sval.custom_minimum_size = Vector2(48, 0)
			sval.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sval.text = "%.2f" % scoped_multiplier
			srow.add_child(sval)
			sslider.value_changed.connect(func(v: float) -> void:
				_pending["scoped_multiplier"] = v
				sval.text = "%.3f" % v
				var sc := find_child("ScopedSpin", true, false) as SpinBox
				if sc:
					sc.set_value_no_signal(v)
			)
			# Insert directly under SensitivityRow
			var sens_row := mouse_vbox.get_node_or_null("SensitivityRow")
			if sens_row:
				var idx2 := sens_row.get_index() + 1
				mouse_vbox.add_child(srow)
				mouse_vbox.move_child(srow, idx2)
			else:
				mouse_vbox.add_child(srow)
		else:
			# Ensure order: SensitivityRow then ScopedRow
			var sens_row2 := mouse_vbox.get_node_or_null("SensitivityRow")
			var scoped := mouse_vbox.get_node_or_null("ScopedRow")
			if sens_row2 and scoped:
				mouse_vbox.move_child(scoped, sens_row2.get_index() + 1)

		if not mouse_vbox.has_node("RawInputRow"):
			var rrow := HBoxContainer.new()
			rrow.name = "RawInputRow"
			rrow.add_theme_constant_override("separation", 16)
			mouse_vbox.add_child(rrow)
			var rl := Label.new()
			rl.text = "Raw Input"
			rl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
			rl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rrow.add_child(rl)
			var rcheck := CheckButton.new()
			rcheck.name = "RawInputToggle"
			rcheck.text = ""
			rcheck.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			rcheck.set_pressed_no_signal(raw_input)
			rcheck.toggled.connect(func(on: bool) -> void:
				_pending["raw_input"] = on
			)
			rrow.add_child(rcheck)
		else:
			var existing_raw := mouse_vbox.get_node_or_null("RawInputRow") as HBoxContainer
			if existing_raw and existing_raw.get_child_count() > 0:
				var el := existing_raw.get_child(0)
				if el is Label:
					(el as Label).custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
					(el as Label).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

		_ensure_sensitivity_spinboxes()
		_fix_mouse_row_alignment(mouse_vbox)
		_align_general_setting_rows(mouse_vbox)
		var found_slider := mouse_vbox.find_child("SensitivitySlider", true, false) as HSlider
		if found_slider:
			sensitivity_slider = found_slider

	# Accessibility rows too
	var asec := content.get_node_or_null("AccessibilitySection")
	if asec:
		var av2 := asec.get_child(0) if asec.get_child_count() > 0 else null
		if av2:
			_align_general_setting_rows(av2)

	# --- Minimap / Map ---
	if not content.has_node("MinimapHeader"):
		var mh := Label.new()
		mh.name = "MinimapHeader"
		mh.text = "Minimap / Map"
		mh.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
		content.add_child(mh)
		var ms := PanelContainer.new()
		ms.name = "MinimapSection"
		content.add_child(ms)
		var mv := VBoxContainer.new()
		ms.add_child(mv)
		var info := Label.new()
		info.text = "Minimap and map options — Coming soon"
		info.modulate = Color(1, 1, 1, 0.6)
		mv.add_child(info)



func _ensure_sensitivity_spinboxes() -> void:
	## Typeable aim / scoped values with 3 decimal places.
	var mouse_vbox := get_node_or_null("TabContainer/General/ScrollContainer/Content/MouseSection/MouseVBox")
	if mouse_vbox == null:
		return
	var sens_row := mouse_vbox.get_node_or_null("SensitivityRow") as HBoxContainer
	if sens_row and not sens_row.has_node("SensitivitySpin"):
		var spin := SpinBox.new()
		spin.name = "SensitivitySpin"
		spin.min_value = 0.001
		spin.max_value = 5.0
		spin.step = 0.001
		spin.custom_minimum_size = Vector2(90, 0)
		spin.rounded = false
		spin.update_on_text_changed = true
		spin.value = float(_pending.get("sensitivity", sensitivity_slider.value if sensitivity_slider else 1.0))
		spin.value_changed.connect(_on_sensitivity_spin_changed)
		# Put spin after slider / before value label if present
		var val_lbl := sens_row.get_node_or_null("SensitivityValue")
		if val_lbl:
			sens_row.add_child(spin)
			sens_row.move_child(spin, val_lbl.get_index())
			val_lbl.visible = false
		else:
			sens_row.add_child(spin)
		if sensitivity_slider:
			sensitivity_slider.step = 0.001
	var scoped_row := mouse_vbox.get_node_or_null("ScopedRow") as HBoxContainer
	if scoped_row and not scoped_row.has_node("ScopedSpin"):
		var sspin := SpinBox.new()
		sspin.name = "ScopedSpin"
		sspin.min_value = 0.001
		sspin.max_value = 2.0
		sspin.step = 0.001
		sspin.custom_minimum_size = Vector2(90, 0)
		sspin.rounded = false
		sspin.update_on_text_changed = true
		sspin.value = float(_pending.get("scoped_multiplier", scoped_multiplier))
		sspin.value_changed.connect(_on_scoped_spin_changed)
		var sval := scoped_row.get_node_or_null("ScopedValue")
		if sval:
			scoped_row.add_child(sspin)
			scoped_row.move_child(sspin, sval.get_index())
			sval.visible = false
		else:
			scoped_row.add_child(sspin)
		var sslider := scoped_row.get_node_or_null("ScopedSlider") as HSlider
		if sslider:
			sslider.step = 0.001


func _on_sensitivity_spin_changed(v: float) -> void:
	_pending["sensitivity"] = v
	if sensitivity_slider:
		sensitivity_slider.set_value_no_signal(v)
	if sensitivity_value_label:
		sensitivity_value_label.text = "%.3f" % v


func _on_scoped_spin_changed(v: float) -> void:
	_pending["scoped_multiplier"] = v
	var mouse_vbox := get_node_or_null("TabContainer/General/ScrollContainer/Content/MouseSection/MouseVBox")
	if mouse_vbox:
		var sslider := mouse_vbox.find_child("ScopedSlider", true, false) as HSlider
		if sslider:
			sslider.set_value_no_signal(v)
		var sval := mouse_vbox.find_child("ScopedValue", true, false) as Label
		if sval:
			sval.text = "%.3f" % v


func _fix_mouse_row_alignment(mouse_vbox: Node) -> void:
	## Do not reparent scene nodes (breaks @onready paths). Only lock column sizes.
	if mouse_vbox == null:
		return
	for row_name in ["SensitivityRow", "ScopedRow", "RawInputRow", "InvertRow"]:
		var row := mouse_vbox.get_node_or_null(row_name) as HBoxContainer
		if row == null:
			continue
		_normalize_settings_row(row)


func _normalize_settings_row(row: HBoxContainer) -> void:
	## Label (fixed width) | everything else on the same row, left edges of controls aligned.
	if row == null:
		return
	row.add_theme_constant_override("separation", 16)
	if row.get_child_count() < 1:
		return
	var first := row.get_child(0)
	if first is Label:
		(first as Label).custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
		(first as Label).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		(first as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(first as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in range(1, row.get_child_count()):
		var c := row.get_child(i)
		if c is HBoxContainer:
			# Nested control group (e.g. mic + meter + buttons)
			(c as HBoxContainer).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(c as HBoxContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for sub in c.get_children():
				_style_control_widget(sub)
		else:
			_style_control_widget(c)


func _style_control_widget(c: Node) -> void:
	if c is CheckButton:
		(c as CheckButton).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		(c as CheckButton).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif c is HSlider:
		(c as HSlider).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(c as HSlider).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(c as HSlider).custom_minimum_size = Vector2(160, 0)
	elif c is OptionButton:
		(c as OptionButton).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(c as OptionButton).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(c as OptionButton).custom_minimum_size = Vector2(140, 28)
	elif c is Button:
		(c as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		(c as Button).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(c as Button).custom_minimum_size.y = 28
	elif c is ProgressBar:
		(c as ProgressBar).custom_minimum_size = Vector2(110, 28)
		(c as ProgressBar).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif c is Label:
		(c as Label).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		(c as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if (c as Label).custom_minimum_size.x < 1.0:
			(c as Label).custom_minimum_size = Vector2(48, 0)
	elif c is Control:
		(c as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _align_general_setting_rows(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		if child is HBoxContainer:
			_normalize_settings_row(child as HBoxContainer)


func _ensure_hurt_sound_placeholder() -> void:
	var content := get_node_or_null("TabContainer/General/ScrollContainer/Content")
	if content == null:
		return
	# Rebuild if old layout
	if content.has_node("HurtSoundSection"):
		var old = content.get_node("HurtSoundSection")
		if old.find_child("HurtMicOption", true, false) != null:
			_refresh_hurt_sound_status()
			return
		old.queue_free()
		if content.has_node("OtherHeader"):
			content.get_node("OtherHeader").queue_free()

	var header := Label.new()
	header.name = "OtherHeader"
	header.text = "Other"
	header.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
	content.add_child(header)

	var section := PanelContainer.new()
	section.name = "HurtSoundSection"
	content.add_child(section)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	section.add_child(vbox)

	# Row: Label | mic, meter, buttons
	var row := HBoxContainer.new()
	row.name = "HurtSoundRow"
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	var lbl := Label.new()
	lbl.name = "HurtSoundLabel"
	lbl.text = "Hurt sound only"
	lbl.tooltip_text = "(max 2s) — played for everyone when you take damage"
	lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(lbl)

	var controls := HBoxContainer.new()
	controls.name = "HurtSoundControls"
	controls.add_theme_constant_override("separation", 8)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(controls)

	var mic := OptionButton.new()
	mic.name = "HurtMicOption"
	mic.custom_minimum_size = Vector2(180, 0)
	mic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mic.tooltip_text = "Input microphone"
	controls.add_child(mic)
	_populate_hurt_mic_option(mic)
	mic.item_selected.connect(_on_hurt_mic_selected)

	var meter := ProgressBar.new()
	meter.name = "HurtVolumeMeter"
	meter.custom_minimum_size = Vector2(110, 28)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.max_value = 1.0
	meter.value = 0.0
	meter.show_percentage = false
	meter.tooltip_text = "Input / playback level"
	controls.add_child(meter)

	var rec := Button.new()
	rec.name = "RecordHurtSound"
	rec.text = "Record"
	rec.custom_minimum_size = Vector2(90, 0)
	rec.tooltip_text = "(max 2s) — played for everyone when you take damage"
	rec.pressed.connect(_on_hurt_record_pressed)
	controls.add_child(rec)

	var play := Button.new()
	play.name = "PlayHurtSound"
	play.text = "Playback"
	play.custom_minimum_size = Vector2(90, 0)
	play.pressed.connect(_on_hurt_play_pressed)
	controls.add_child(play)

	var imp := Button.new()
	imp.name = "ImportHurtSound"
	imp.text = "Import"
	imp.custom_minimum_size = Vector2(90, 0)
	imp.pressed.connect(_on_hurt_import_pressed)
	controls.add_child(imp)

	var status := Label.new()
	status.name = "HurtSoundStatus"
	status.text = "No hurt sound set"
	status.modulate = Color(1, 1, 1, 0.75)
	vbox.add_child(status)

	_align_general_setting_rows(vbox)
	_refresh_hurt_sound_status()
	# Live meter
	if not is_connected("visibility_changed", _on_hurt_settings_vis):
		visibility_changed.connect(_on_hurt_settings_vis)


func _on_hurt_settings_vis() -> void:
	set_process(visible)


func _populate_hurt_mic_option(mic: OptionButton) -> void:
	mic.clear()
	var hs = get_node_or_null("/root/HurtSound")
	if hs == null:
		mic.add_item("No microphones found")
		mic.disabled = true
		return
	if hs.has_method("_capture_system_default_device"):
		hs._capture_system_default_device()
	var devices: PackedStringArray = hs.get_input_devices()
	var labels: PackedStringArray = hs.get_input_device_labels() if hs.has_method("get_input_device_labels") else devices
	if devices.is_empty():
		mic.add_item("No microphones found")
		mic.disabled = true
		return
	mic.disabled = false
	# Always prefer the saved / currently selected mic; (default) is only a label.
	var prefer: String = hurt_mic_device
	if prefer.is_empty():
		prefer = str(hs.selected_device)
	if prefer.is_empty():
		prefer = hs.get_default_input_device()
	var select_i: int = 0
	var found: bool = false
	for i in range(devices.size()):
		var label: String = labels[i] if i < labels.size() else devices[i]
		mic.add_item(label)
		mic.set_item_metadata(i, devices[i])
		if devices[i] == prefer:
			select_i = i
			found = true
	if not found and not prefer.is_empty():
		# Saved device missing (unplugged) — fall back to OS default
		var def_dev: String = hs.get_default_input_device()
		for i2 in range(devices.size()):
			if devices[i2] == def_dev:
				select_i = i2
				break
	mic.select(select_i)
	var chosen: String = str(mic.get_item_metadata(select_i))
	hs.set_input_device(chosen)
	# Do not overwrite saved prefer until Apply — only set runtime device
	if hurt_mic_device.is_empty():
		hurt_mic_device = chosen


func _on_hurt_mic_selected(index: int) -> void:
	var mic := find_child("HurtMicOption", true, false) as OptionButton
	var hs = get_node_or_null("/root/HurtSound")
	if mic == null or hs == null:
		return
	if index < 0 or index >= mic.item_count:
		return
	var device_name: String = str(mic.get_item_metadata(index))
	if device_name.is_empty():
		device_name = mic.get_item_text(index).replace(" (default)", "")
	hs.set_input_device(device_name)
	hurt_mic_device = device_name
	_pending["hurt_mic_device"] = device_name


func _process(delta: float) -> void:
	if not visible:
		return
	var meter := find_child("HurtVolumeMeter", true, false) as ProgressBar
	var hs = get_node_or_null("/root/HurtSound")
	if meter and hs and hs.has_method("get_peak"):
		meter.value = float(hs.get_peak())


func _get_local_hurt_controller():
	return get_node_or_null("/root/HurtSound")


func _refresh_hurt_sound_status() -> void:
	var status := find_child("HurtSoundStatus", true, false) as Label
	if status == null:
		return
	var hs = get_node_or_null("/root/HurtSound")
	if hs and hs.has_method("get_status_text"):
		status.text = hs.get_status_text()
	else:
		status.text = "No hurt sound set"


func _on_hurt_record_pressed() -> void:
	var hs = get_node_or_null("/root/HurtSound")
	var rec := find_child("RecordHurtSound", true, false) as Button
	if hs == null:
		_set_status("HurtSound system missing")
		return
	if hs.is_recording():
		hs.stop_recording()
		if rec:
			rec.text = "Record"
		_refresh_hurt_sound_status()
		_set_status("Recording stopped")
		return
	if hs.start_recording():
		if rec:
			rec.text = "Stop"
		_set_status("Recording… (max 2s)")
		if not hs.recording_finished.is_connected(_on_hurt_recording_finished):
			hs.recording_finished.connect(_on_hurt_recording_finished)
	else:
		_set_status("Could not start recording (check mic / permissions)")


func _on_hurt_recording_finished(ok: bool) -> void:
	var rec := find_child("RecordHurtSound", true, false) as Button
	if rec:
		rec.text = "Record"
	_refresh_hurt_sound_status()
	_set_status("Saved hurt sound" if ok else "Record failed (silent or no mic?)")


func _on_hurt_play_pressed() -> void:
	var hs = get_node_or_null("/root/HurtSound")
	if hs and hs.has_method("play_preview") and hs.play_preview():
		_set_status("Playing hurt sound")
		return
	# Fallback: in-game player node
	for node in get_tree().get_nodes_in_group("player"):
		if node and "is_local_player" in node and node.is_local_player:
			if node.has_method("_play_hurt_sound_local"):
				node._play_hurt_sound_local()
				_set_status("Playing hurt sound")
				return
	_set_status("No hurt sound to play")


func _on_hurt_import_pressed() -> void:
	var dlg := FileDialog.new()
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dlg.title = "Import hurt sound (WAV / OGG / MP3)"
	dlg.add_filter("*.wav,*.ogg,*.oga,*.mp3", "Audio")
	dlg.add_filter("*.wav", "WAV")
	dlg.add_filter("*.ogg,*.oga", "Ogg Vorbis")
	dlg.add_filter("*.mp3", "MP3")
	dlg.unresizable = false
	add_child(dlg)
	dlg.file_selected.connect(func(path: String) -> void:
		var hs = get_node_or_null("/root/HurtSound")
		if hs == null or not hs.has_method("import_from_path"):
			_set_status("HurtSound missing")
			dlg.queue_free()
			return
		var ok: bool = hs.import_from_path(path)
		if not ok:
			_set_status("Unsupported or failed: use WAV, OGG, or MP3")
			dlg.queue_free()
			return
		dlg.queue_free()
		# Deferred so the file dialog is fully gone before the trim window appears
		call_deferred("_open_hurt_trim_dialog")
	)
	dlg.canceled.connect(dlg.queue_free)
	dlg.popup_centered_ratio(0.7)


func _open_hurt_trim_dialog() -> void:
	var hs = get_node_or_null("/root/HurtSound")
	if hs == null:
		_set_status("HurtSound missing")
		return
	var total: float = 0.0
	if hs.has_method("get_import_duration"):
		total = float(hs.get_import_duration())
	var can_slice: bool = hs.get("_import_full_wav") != null

	var win := Window.new()
	win.title = "Trim hurt sound (max %.1fs)" % 2.0
	win.size = Vector2i(520, 260)
	win.unresizable = false
	win.exclusive = true
	win.always_on_top = true
	win.close_requested.connect(func() -> void: win.queue_free())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	win.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if total <= 0.05:
		info.text = "Imported \"%s\". Length unknown — preview and confirm to use the start of the clip (max 2s)." % str(hs.source_label)
	elif not can_slice:
		info.text = "Imported \"%s\" (%.2fs). Drag-trim needs WAV; OGG/MP3 use the first 2.0s. Preview then confirm." % [str(hs.source_label), total]
	else:
		info.text = "Imported \"%s\" (%.2fs). Drag the window start — selection is always 2.0s (or less if the file is shorter)." % [str(hs.source_label), total]
	vbox.add_child(info)

	var max_start: float = maxf(total - 2.0, 0.0) if total > 0.05 else 0.0
	var start_slider := HSlider.new()
	start_slider.min_value = 0.0
	start_slider.max_value = maxf(max_start, 0.01)
	start_slider.step = 0.01
	start_slider.value = 0.0
	start_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_slider.editable = can_slice and total > 0.05
	vbox.add_child(start_slider)

	var range_lbl := Label.new()
	var win_len: float = minf(2.0, total) if total > 0.05 else 2.0
	range_lbl.text = "0.00s → %.2fs" % win_len
	vbox.add_child(range_lbl)

	start_slider.value_changed.connect(func(v: float) -> void:
		var end_t: float = minf(v + 2.0, total if total > 0.05 else v + 2.0)
		range_lbl.text = "%.2fs → %.2fs" % [v, end_t]
	)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var prev_btn := Button.new()
	prev_btn.text = "Preview"
	prev_btn.pressed.connect(func() -> void:
		if can_slice and hs.has_method("apply_trim_window"):
			hs.apply_trim_window(float(start_slider.value), 2.0)
		elif hs.has_method("apply_trim_window") and total > 0.0:
			hs.apply_trim_window(0.0, 2.0)
		if hs.has_method("play_preview"):
			hs.play_preview()
	)
	btn_row.add_child(prev_btn)

	var use_btn := Button.new()
	use_btn.text = "Use selection"
	use_btn.pressed.connect(func() -> void:
		if can_slice and hs.has_method("apply_trim_window"):
			hs.apply_trim_window(float(start_slider.value), 2.0)
		elif hs.has_method("apply_trim_window"):
			hs.apply_trim_window(0.0, 2.0)
		_refresh_hurt_sound_status()
		_set_status("Hurt sound set")
		win.queue_free()
	)
	btn_row.add_child(use_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(func() -> void: win.queue_free())
	btn_row.add_child(cancel_btn)

	add_child(win)
	win.popup_centered()
	_refresh_hurt_sound_status()


func _apply_hurt_mic() -> void:
	var hs = get_node_or_null("/root/HurtSound")
	if hs and not hurt_mic_device.is_empty():
		hs.set_input_device(hurt_mic_device)


func _apply_enemy_highlight() -> void:
	var eh = get_node_or_null("/root/EnemyHighlight")
	if eh == null:
		return
	if eh.has_method("configure_full"):
		eh.configure_full(
			enemy_highlight,
			enemy_highlight_color,
			enemy_highlight_custom,
			teammate_highlight,
			teammate_highlight_color,
			teammate_highlight_custom
		)
	elif eh.has_method("configure"):
		eh.configure(enemy_highlight, enemy_highlight_color, enemy_highlight_custom)


func _ensure_misc_section() -> void:
	var content := get_node_or_null("TabContainer/Controls/HBox/ScrollContainer/Content")
	var nav := get_node_or_null("TabContainer/Controls/HBox/NavPanel/NavButtons")
	if content == null:
		return
	if not content.has_node("SectionMisc"):
		var section := VBoxContainer.new()
		section.name = "SectionMisc"
		section.add_theme_constant_override("separation", 8)
		var header := Label.new()
		header.name = "HeaderMisc"
		header.text = "Misc"
		header.add_theme_font_size_override("font_size", 26)
		section.add_child(header)
		var binds := VBoxContainer.new()
		binds.name = "BindsMisc"
		section.add_child(binds)
		content.add_child(section)
	if nav and not nav.has_node("BtnMisc"):
		var btn := Button.new()
		btn.name = "BtnMisc"
		btn.text = "Misc"
		btn.pressed.connect(_on_nav_misc_pressed)
		nav.add_child(btn)


func _ensure_apply_save_buttons() -> void:
	if has_node("FooterButtons"):
		return
	# VBox so Apply+Save stay centered as a pair; status sits under them.
	var footer := VBoxContainer.new()
	footer.name = "FooterButtons"
	footer.anchor_left = 0.5
	footer.anchor_right = 0.5
	footer.anchor_top = 0.5
	footer.anchor_bottom = 0.5
	footer.offset_left = -200.0
	footer.offset_right = 200.0
	footer.offset_top = 400.0
	footer.offset_bottom = 470.0
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	footer.add_theme_constant_override("separation", 6)
	footer.mouse_filter = Control.MOUSE_FILTER_STOP
	footer.alignment = BoxContainer.ALIGNMENT_CENTER

	var btn_row := HBoxContainer.new()
	btn_row.name = "ButtonRow"
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	btn_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.add_child(btn_row)

	var apply_btn := Button.new()
	apply_btn.name = "ApplyButton"
	apply_btn.text = "Apply"
	apply_btn.custom_minimum_size = Vector2(140, 42)
	apply_btn.pressed.connect(_on_apply_pressed)
	btn_row.add_child(apply_btn)

	var save_btn := Button.new()
	save_btn.name = "SaveButton"
	save_btn.text = "Save"
	save_btn.custom_minimum_size = Vector2(140, 42)
	save_btn.pressed.connect(_on_save_pressed)
	btn_row.add_child(save_btn)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)

	add_child(footer)
	move_child(footer, get_child_count() - 1)


func _place_footer_buttons() -> void:
	## Sit Apply+Save pair on the bottom edge of the settings panel, truly centered.
	var footer := get_node_or_null("FooterButtons") as Control
	var tabs := get_node_or_null("TabContainer") as Control
	if footer == null or tabs == null:
		return
	footer.anchor_left = 0.5
	footer.anchor_right = 0.5
	footer.anchor_top = 0.5
	footer.anchor_bottom = 0.5
	var tab_bottom := tabs.offset_bottom
	var h := 64.0
	var pad := 10.0
	footer.offset_left = -180.0
	footer.offset_right = 180.0
	footer.offset_top = tab_bottom - h - pad
	footer.offset_bottom = tab_bottom - pad
	_pad_tabs_for_footer(h + pad + 8.0)


func _pad_tabs_for_footer(bottom_pad: float) -> void:
	var tabs := get_node_or_null("TabContainer") as TabContainer
	if tabs == null:
		return
	for i in range(tabs.get_tab_count()):
		var page := tabs.get_tab_control(i)
		if page is MarginContainer:
			(page as MarginContainer).add_theme_constant_override("margin_bottom", int(bottom_pad))
		elif page is Control:
			# Nested margin if present
			var m := page.find_child("MarginContainer", true, false)
			if m is MarginContainer:
				(m as MarginContainer).add_theme_constant_override("margin_bottom", int(bottom_pad))


# ---------------------------------------------------------------------------
# Pending / Apply / Save
# ---------------------------------------------------------------------------

func _copy_applied_to_pending() -> void:
	_pending = {
		"sensitivity": mouse_sensitivity,
		"invert_mouse": invert_mouse,
		"scoped_multiplier": scoped_multiplier,
		"raw_input": raw_input,
		"enemy_highlight": enemy_highlight,
		"enemy_highlight_color": enemy_highlight_color,
		"enemy_highlight_custom": enemy_highlight_custom,
		"teammate_highlight": teammate_highlight,
		"teammate_highlight_color": teammate_highlight_color,
		"teammate_highlight_custom": teammate_highlight_custom,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"ui_volume": ui_volume,
		"window_mode": window_mode_index,
		"resolution": resolution_index,
		"vsync": vsync_on,
		"fps_limit": fps_limit_index,
	}
	if CrosshairManager:
		_pending_crosshair = CrosshairManager.profile.duplicate_profile()
		_pending_crosshair_enabled = CrosshairManager.enabled
	if _crosshair_preview or _crosshair_pixel_preview or _crosshair_element_panels.size() > 0:
		_sync_crosshair_ui_from_pending()


func _capture_current_binds_to_pending() -> void:
	_pending_binds.clear()
	for section in BIND_SECTIONS.values():
		for bind in section:
			var action: String = bind["action"]
			if not InputMap.has_action(action):
				InputMap.add_action(action)
			var events: Array = []
			for ev in InputMap.action_get_events(action):
				events.append(ev.duplicate())
			# Cap to MAX_BINDS
			while events.size() > MAX_BINDS:
				events.pop_back()
			_pending_binds[action] = events


func _sync_ui_from_pending() -> void:
	if sensitivity_slider:
		sensitivity_slider.set_value_no_signal(_pending.get("sensitivity", 1.0))
		sensitivity_slider.step = 0.001
	var sspin := find_child("SensitivitySpin", true, false) as SpinBox
	if sspin:
		sspin.set_value_no_signal(float(_pending.get("sensitivity", 1.0)))
	var scspin := find_child("ScopedSpin", true, false) as SpinBox
	if scspin:
		scspin.set_value_no_signal(float(_pending.get("scoped_multiplier", 1.0)))
	_update_sensitivity_label(float(_pending.get("sensitivity", 1.0)))
	if _invert_check:
		_invert_check.set_pressed_no_signal(bool(_pending.get("invert_mouse", false)))
	# Volumes
	var master_s := get_node_or_null("TabContainer/Audio/AudioTabs/General/Volumes/MasterRow/MasterVolumeSlider") as HSlider
	var music_s := get_node_or_null("TabContainer/Audio/AudioTabs/General/Volumes/MusicRow/MusicVolumeSlider") as HSlider
	var ui_s := get_node_or_null("TabContainer/Audio/AudioTabs/General/Volumes/UIRow/UIVolumeSlider") as HSlider
	if master_s:
		master_s.set_value_no_signal(float(_pending.get("master_volume", 1.0)))
	if music_s:
		music_s.set_value_no_signal(float(_pending.get("music_volume", 1.0)))
	if ui_s:
		ui_s.set_value_no_signal(float(_pending.get("ui_volume", 1.0)))
	# Video
	var res_btn := _get_resolution_button()
	if res_btn and resolution_index < res_btn.item_count:
		res_btn.select(int(_pending.get("resolution", 0)))
	var video_root := get_node_or_null("TabContainer/Video") as Node
	var mode_btn: OptionButton = null
	var vsync_btn: CheckButton = null
	var fps_btn: OptionButton = null
	if video_root:
		mode_btn = _find_typed_child(video_root, "WindowMode", "OptionButton") as OptionButton
		vsync_btn = _find_typed_child(video_root, "VSync", "CheckButton") as CheckButton
		fps_btn = _find_typed_child(video_root, "FPSLimit", "OptionButton") as OptionButton
	if mode_btn:
		mode_btn.select(int(_pending.get("window_mode", 0)))
	if vsync_btn:
		vsync_btn.set_pressed_no_signal(bool(_pending.get("vsync", true)))
	if fps_btn:
		fps_btn.select(int(_pending.get("fps_limit", 1)))


func _on_apply_pressed() -> void:
	_apply_pending()
	_set_status("Applied")


func _on_save_pressed() -> void:
	_apply_pending()
	_save_settings()
	_set_status("Saved")


func _apply_pending() -> void:
	mouse_sensitivity = float(_pending.get("sensitivity", 1.0))
	invert_mouse = bool(_pending.get("invert_mouse", false))
	scoped_multiplier = float(_pending.get("scoped_multiplier", 1.0))
	raw_input = bool(_pending.get("raw_input", true))
	enemy_highlight = bool(_pending.get("enemy_highlight", true))
	enemy_highlight_color = str(_pending.get("enemy_highlight_color", "yellow"))
	var eh_c = _pending.get("enemy_highlight_custom", enemy_highlight_custom)
	enemy_highlight_custom = eh_c if eh_c is Color else Color(1.0, 0.92, 0.15, 1.0)
	teammate_highlight = bool(_pending.get("teammate_highlight", false))
	teammate_highlight_color = str(_pending.get("teammate_highlight_color", "cyan"))
	var th_c = _pending.get("teammate_highlight_custom", teammate_highlight_custom)
	teammate_highlight_custom = th_c if th_c is Color else Color(0.2, 0.95, 1.0, 1.0)
	hurt_mic_device = str(_pending.get("hurt_mic_device", hurt_mic_device))
	master_volume = float(_pending.get("master_volume", 1.0))
	music_volume = float(_pending.get("music_volume", 1.0))
	ui_volume = float(_pending.get("ui_volume", 1.0))

	var prev_mode := window_mode_index
	var prev_res := resolution_index
	var prev_vsync := vsync_on
	var prev_fps := fps_limit_index

	window_mode_index = int(_pending.get("window_mode", 0))
	resolution_index = int(_pending.get("resolution", 0))
	vsync_on = bool(_pending.get("vsync", false))
	fps_limit_index = int(_pending.get("fps_limit", 5))

	_apply_mouse_to_players()
	_apply_enemy_highlight()
	_apply_hurt_mic()
	_apply_volumes()
	# Only touch display when video fields actually changed (Apply must not resize the window otherwise)
	var video_changed := (
		window_mode_index != prev_mode
		or resolution_index != prev_res
		or vsync_on != prev_vsync
		or fps_limit_index != prev_fps
	)
	if video_changed:
		_apply_video(window_mode_index != prev_mode or resolution_index != prev_res)
	_apply_binds_from_pending()
	_apply_crosshair_pending()


func _apply_mouse_to_players() -> void:
	Input.use_accumulated_input = not raw_input
	for node in get_tree().get_nodes_in_group("player"):
		if "SENSITIVITY" in node:
			node.SENSITIVITY = mouse_sensitivity
		if "scoped_multiplier" in node:
			node.scoped_multiplier = scoped_multiplier
		if "raw_input" in node:
			node.raw_input = raw_input
		if "invert_mouse_y" in node:
			node.invert_mouse_y = invert_mouse
		elif node.has_method("set_invert_mouse"):
			node.set_invert_mouse(invert_mouse)


func _apply_volumes() -> void:
	var mid := AudioServer.get_bus_index("Master")
	if mid >= 0:
		AudioServer.set_bus_volume_db(mid, linear_to_db(master_volume))
	mid = AudioServer.get_bus_index("Music")
	if mid >= 0:
		AudioServer.set_bus_volume_db(mid, linear_to_db(music_volume))
	mid = AudioServer.get_bus_index("UI")
	if mid >= 0:
		AudioServer.set_bus_volume_db(mid, linear_to_db(ui_volume))


func _apply_video(resize_window: bool = true) -> void:
	if resize_window:
		if resolution_index >= 0 and resolution_index < _supported_resolutions.size():
			_selected_resolution = _supported_resolutions[resolution_index]
		_commit_window_mode(window_mode_index)
	if vsync_on:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if fps_limit_index >= 0 and fps_limit_index < FPS_LIMITS.size():
		Engine.max_fps = FPS_LIMITS[fps_limit_index]


func _apply_binds_from_pending() -> void:
	for action in _pending_binds:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for ev in _pending_binds[action]:
			if ev is InputEvent:
				InputMap.action_add_event(action, ev)
	_refresh_all_bind_labels()


func _set_status(text: String) -> void:
	if _status_label:
		_status_label.text = text


# ---------------------------------------------------------------------------
# Controls – rebinding
# ---------------------------------------------------------------------------

func _populate_bind_sections() -> void:
	_bind_buttons.clear()
	var move_box := section_movement.get_node_or_null("BindsMovement")
	var equip_box := section_equipment.get_node_or_null("BindsEquipment")
	var other_box := section_other.get_node_or_null("BindsOther")
	var misc_section := get_node_or_null("TabContainer/Controls/HBox/ScrollContainer/Content/SectionMisc")
	var misc_box: VBoxContainer = null
	if misc_section:
		misc_box = misc_section.get_node_or_null("BindsMisc") as VBoxContainer
	if move_box:
		_fill_section(move_box, BIND_SECTIONS["Movement"])
	if equip_box:
		_fill_section(equip_box, BIND_SECTIONS["Equipment"])
	if other_box:
		_fill_section(other_box, BIND_SECTIONS["Other"])
	if misc_box:
		_fill_section(misc_box, BIND_SECTIONS["Misc"])


func _fill_section(container: VBoxContainer, binds: Array) -> void:
	for child in container.get_children():
		child.queue_free()
	for bind in binds:
		var action: String = bind["action"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var name_label := Label.new()
		name_label.text = bind["label"]
		name_label.custom_minimum_size = Vector2(200, 0)
		name_label.add_theme_font_size_override("font_size", 18)
		row.add_child(name_label)

		for slot in range(MAX_BINDS):
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(110, 0)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.toggle_mode = false
			var a := action
			var s := slot
			btn.pressed.connect(func(): _start_listening(a, s))
			btn.gui_input.connect(func(ev): _on_bind_btn_gui_input(ev, a, s))
			row.add_child(btn)
			_bind_buttons["%s:%d" % [action, slot]] = btn

		container.add_child(row)


func _refresh_all_bind_labels() -> void:
	for key in _bind_buttons:
		var key_str: String = str(key)
		var parts: PackedStringArray = key_str.split(":")
		if parts.size() != 2:
			continue
		var action: String = parts[0]
		var slot: int = int(parts[1])
		var btn: Button = _bind_buttons[key]
		var events: Array = _pending_binds.get(action, [])
		if slot < events.size() and events[slot] is InputEvent:
			btn.text = _event_to_string(events[slot])
		else:
			btn.text = "—"
		if _listening_action == action and _listening_slot == slot:
			btn.text = "..."


func _event_to_string(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var key_ev := ev as InputEventKey
		var code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
		return OS.get_keycode_string(code)
	if ev is InputEventMouseButton:
		return "Mouse %d" % (ev as InputEventMouseButton).button_index
	return ev.as_text()


func _start_listening(action: String, slot: int) -> void:
	_listening_action = action
	_listening_slot = slot
	_refresh_all_bind_labels()
	_set_status("Press a key (Esc cancel)")


func _cancel_listening() -> void:
	_listening_action = ""
	_listening_slot = -1
	_refresh_all_bind_labels()


func _finish_rebind(event: InputEvent) -> void:
	if _listening_action.is_empty() or _listening_slot < 0:
		return
	var action := _listening_action
	var slot := _listening_slot
	var store := event.duplicate()
	if store is InputEventKey:
		(store as InputEventKey).pressed = true
	if not _pending_binds.has(action):
		_pending_binds[action] = []
	var events: Array = _pending_binds[action]
	# Pad with nulls up to slot
	while events.size() <= slot:
		events.append(null)
	events[slot] = store
	# Compact nulls out but keep order of set slots
	var cleaned: Array = []
	for e in events:
		if e != null:
			cleaned.append(e)
	while cleaned.size() > MAX_BINDS:
		cleaned.pop_back()
	_pending_binds[action] = cleaned
	_listening_action = ""
	_listening_slot = -1
	_refresh_all_bind_labels()
	_set_status("Bind set (Apply to use)")


func _on_bind_btn_gui_input(event: InputEvent, action: String, slot: int) -> void:
	# Right-click clears that slot in pending binds
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		if not _pending_binds.has(action):
			return
		var events: Array = _pending_binds[action]
		if slot < events.size():
			events.remove_at(slot)
			_pending_binds[action] = events
			_refresh_all_bind_labels()
			_set_status("Bind cleared (Apply to use)")


func _scroll_to_section(section: Control) -> void:
	if controls_scroll == null or section == null:
		return
	await get_tree().process_frame
	controls_scroll.scroll_vertical = int(section.position.y)


func _on_nav_movement_pressed() -> void:
	_scroll_to_section(section_movement)


func _on_nav_equipment_pressed() -> void:
	_scroll_to_section(section_equipment)


func _on_nav_other_pressed() -> void:
	_scroll_to_section(section_other)


func _on_nav_misc_pressed() -> void:
	var misc := get_node_or_null("TabContainer/Controls/HBox/ScrollContainer/Content/SectionMisc")
	if misc:
		_scroll_to_section(misc)


# ---------------------------------------------------------------------------
# General – mouse (pending only)
# ---------------------------------------------------------------------------

func _on_sensitivity_slider_value_changed(value: float) -> void:
	var sspin2 := find_child("SensitivitySpin", true, false) as SpinBox
	if sspin2:
		sspin2.set_value_no_signal(value)
	_pending["sensitivity"] = value
	_update_sensitivity_label(value)


func _on_invert_toggled(toggled_on: bool) -> void:
	_pending["invert_mouse"] = toggled_on


func _update_sensitivity_label(value: float) -> void:
	if sensitivity_value_label:
		sensitivity_value_label.text = "%.2f" % value


# ---------------------------------------------------------------------------
# Video (pending only until Apply)
# ---------------------------------------------------------------------------

func _get_resolution_button() -> OptionButton:
	var btn := get_node_or_null("%WindowResolution")
	if btn == null:
		btn = find_child("WindowResolution", true, false)
	return btn as OptionButton


func _populate_supported_resolutions() -> void:
	var btn := _get_resolution_button()
	if btn == null:
		return
	var screen := DisplayServer.window_get_current_screen()
	var monitor := DisplayServer.screen_get_size(screen)
	_supported_resolutions.clear()
	btn.clear()
	for res in RESOLUTION_CANDIDATES:
		if res.x <= monitor.x and res.y <= monitor.y:
			_supported_resolutions.append(res)
			btn.add_item("%dx%d" % [res.x, res.y])
	if _supported_resolutions.is_empty():
		_supported_resolutions.append(monitor)
		btn.add_item("%dx%d" % [monitor.x, monitor.y])
	var prefer := monitor
	var pick := _supported_resolutions.size() - 1
	for i in range(_supported_resolutions.size()):
		if _supported_resolutions[i] == prefer:
			pick = i
			break
	if resolution_index >= 0 and resolution_index < _supported_resolutions.size():
		pick = resolution_index
	btn.select(pick)
	resolution_index = pick
	_pending["resolution"] = pick
	_selected_resolution = _supported_resolutions[pick]


func _commit_window_mode(index: int) -> void:
	_configure_content_scale(_selected_resolution)
	match index:
		0:  # Fullscreen (borderless-style)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:  # Exclusive fullscreen
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:  # Windowed
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			_apply_window_size(_selected_resolution)
		3:  # Borderless windowed
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			_apply_window_size(_selected_resolution)
		4:  # Borderless fullscreen
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_apply_window_size(_selected_resolution)


func _configure_content_scale(res: Vector2i) -> void:
	## Internal render size = chosen resolution; scale to the actual window/screen and keep aspect
	## so 1280x720 on a 1080p monitor letterboxes instead of blowing past the screen.
	if res.x < 1 or res.y < 1:
		return
	var root := get_tree().root
	root.content_scale_size = res
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_factor = 1.0
	# Prefer integer scale when it fits; otherwise KEEP still fits inside the window
	if "content_scale_stretch" in root:
		root.content_scale_stretch = 1  # FRACTIONAL when available


func _apply_window_size(size: Vector2i) -> void:
	_selected_resolution = size
	_configure_content_scale(size)
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		# Clamp window so it never exceeds the monitor
		var screen := DisplayServer.window_get_current_screen()
		var screen_pos := DisplayServer.screen_get_position(screen)
		var screen_size := DisplayServer.screen_get_size(screen)
		var win := Vector2i(mini(size.x, screen_size.x), mini(size.y, screen_size.y))
		DisplayServer.window_set_size(win)
		var origin := screen_pos + (screen_size - win) / 2
		DisplayServer.window_set_position(origin)


func _on_window_resolution_item_selected(index: int) -> void:
	_pending["resolution"] = index
	if index >= 0 and index < _supported_resolutions.size():
		_selected_resolution = _supported_resolutions[index]


func _on_window_mode_item_selected(index: int) -> void:
	_pending["window_mode"] = index


func _on_v_sync_toggled(toggled_on: bool) -> void:
	_pending["vsync"] = toggled_on


func _on_fps_limit_item_selected(index: int) -> void:
	_pending["fps_limit"] = index


# ---------------------------------------------------------------------------
# Audio (pending)
# ---------------------------------------------------------------------------

func _on_master_volume_slider_value_changed(value: float) -> void:
	_pending["master_volume"] = value


func _on_music_volume_slider_value_changed(value: float) -> void:
	_pending["music_volume"] = value


func _on_ui_volume_slider_value_changed(value: float) -> void:
	_pending["ui_volume"] = value


# ---------------------------------------------------------------------------
# Persistence
# ---------------------------------------------------------------------------

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mouse", "sensitivity", mouse_sensitivity)
	cfg.set_value("mouse", "invert", invert_mouse)
	cfg.set_value("mouse", "scoped_multiplier", scoped_multiplier)
	cfg.set_value("mouse", "raw_input", raw_input)
	cfg.set_value("accessibility", "enemy_highlight", enemy_highlight)
	cfg.set_value("accessibility", "enemy_highlight_color", enemy_highlight_color)
	cfg.set_value("accessibility", "enemy_highlight_custom", enemy_highlight_custom.to_html(false))
	cfg.set_value("accessibility", "teammate_highlight", teammate_highlight)
	cfg.set_value("accessibility", "teammate_highlight_color", teammate_highlight_color)
	cfg.set_value("accessibility", "teammate_highlight_custom", teammate_highlight_custom.to_html(false))
	cfg.set_value("audio", "hurt_mic_device", hurt_mic_device)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "ui", ui_volume)
	cfg.set_value("video", "window_mode", window_mode_index)
	cfg.set_value("video", "resolution", resolution_index)
	cfg.set_value("video", "vsync", vsync_on)
	cfg.set_value("video", "fps_limit", fps_limit_index)
	if _pending_crosshair:
		cfg.set_value("crosshair", "code", _pending_crosshair.export_code())
		cfg.set_value("crosshair", "name", _pending_crosshair.name)
	# Binds
	for action in _pending_binds:
		var serialized: Array = []
		for ev in _pending_binds[action]:
			if ev is InputEvent:
				serialized.append(var_to_str(ev))
		cfg.set_value("binds", action, serialized)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("mouse", "sensitivity", 1.0))
	invert_mouse = bool(cfg.get_value("mouse", "invert", false))
	scoped_multiplier = float(cfg.get_value("mouse", "scoped_multiplier", 1.0))
	raw_input = bool(cfg.get_value("mouse", "raw_input", true))
	enemy_highlight = bool(cfg.get_value("accessibility", "enemy_highlight", true))
	enemy_highlight_color = str(cfg.get_value("accessibility", "enemy_highlight_color", "yellow"))
	var eh_hex: String = str(cfg.get_value("accessibility", "enemy_highlight_custom", "ffeb26"))
	enemy_highlight_custom = Color.html("#" + eh_hex) if not eh_hex.begins_with("#") else Color.html(eh_hex)
	teammate_highlight = bool(cfg.get_value("accessibility", "teammate_highlight", false))
	teammate_highlight_color = str(cfg.get_value("accessibility", "teammate_highlight_color", "cyan"))
	var th_hex: String = str(cfg.get_value("accessibility", "teammate_highlight_custom", "33f2ff"))
	teammate_highlight_custom = Color.html("#" + th_hex) if not th_hex.begins_with("#") else Color.html(th_hex)
	hurt_mic_device = str(cfg.get_value("audio", "hurt_mic_device", ""))
	master_volume = float(cfg.get_value("audio", "master", 1.0))
	music_volume = float(cfg.get_value("audio", "music", 1.0))
	ui_volume = float(cfg.get_value("audio", "ui", 1.0))
	window_mode_index = int(cfg.get_value("video", "window_mode", 0))
	resolution_index = int(cfg.get_value("video", "resolution", 0))
	vsync_on = bool(cfg.get_value("video", "vsync", false))
	fps_limit_index = int(cfg.get_value("video", "fps_limit", 5))
	# Binds
	if cfg.has_section("binds"):
		for action in cfg.get_section_keys("binds"):
			if not InputMap.has_action(action):
				InputMap.add_action(action)
			InputMap.action_erase_events(action)
			var serialized: Array = cfg.get_value("binds", action, [])
			for s in serialized:
				var ev = str_to_var(str(s))
				if ev is InputEvent:
					InputMap.action_add_event(action, ev)
	_apply_mouse_to_players()
	_apply_enemy_highlight()
	_apply_hurt_mic()
	_apply_volumes()
	# Crosshair code
	var xcode := str(cfg.get_value("crosshair", "code", ""))
	if not xcode.is_empty():
		var xp := CrosshairProfile.import_code(xcode)
		if xp and CrosshairManager:
			CrosshairManager.set_profile(xp, false)
	# Video applied lightly (don't force fullscreen on every boot if user was windowed)
	if fps_limit_index >= 0 and fps_limit_index < FPS_LIMITS.size():
		Engine.max_fps = FPS_LIMITS[fps_limit_index]
	if vsync_on:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _on_exit_settings_pressed() -> void:
	_cancel_listening()
	visible = false


# ---------------------------------------------------------------------------
# Crosshair editor tab
# ---------------------------------------------------------------------------



func _ensure_audio_general_style() -> void:
	## Style Audio → General like the main General tab: heading, section panel, typeboxes.
	var general := get_node_or_null("TabContainer/Audio/AudioTabs/General") as Control
	if general == null:
		return
	var volumes := general.get_node_or_null("Volumes") as VBoxContainer
	if volumes == null:
		return
	# Heading above volumes
	if not general.has_node("VolumesHeader"):
		var hdr := Label.new()
		hdr.name = "VolumesHeader"
		hdr.text = "Volumes"
		hdr.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
		if _font_regular:
			hdr.add_theme_font_override("font", _font_regular)
		general.add_child(hdr)
		general.move_child(hdr, 0)
	# Wrap volumes in a section panel if not already
	if not general.has_node("VolumesSection"):
		var sec := PanelContainer.new()
		sec.name = "VolumesSection"
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var parent_idx: int = volumes.get_index()
		general.remove_child(volumes)
		sec.add_child(volumes)
		general.add_child(sec)
		general.move_child(sec, mini(parent_idx, general.get_child_count() - 1))
	# Convert each volume row to label | slider | spin typebox
	for row_name in ["MasterRow", "MusicRow", "UIRow"]:
		var row := volumes.get_node_or_null(row_name) as VBoxContainer
		if row == null:
			continue
		# Scene uses VBox with Label + Slider; rebuild as HBox aligned like General
		if row.has_meta("styled"):
			continue
		row.set_meta("styled", true)
		var slider: HSlider = null
		var label_text: String = row_name.replace("Row", " Volume")
		var to_free: Array = []
		for c in row.get_children():
			if c is Label:
				label_text = (c as Label).text
				to_free.append(c)
			elif c is HSlider:
				slider = c as HSlider
			else:
				to_free.append(c)
		if slider == null:
			continue
		for c2 in to_free:
			row.remove_child(c2)
			c2.queue_free()
		if slider.get_parent() == row:
			row.remove_child(slider)
		# Use an inner HBox so VBox structure of scene still holds one child row
		var h := HBoxContainer.new()
		h.name = "H"
		h.add_theme_constant_override("separation", 12)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(h)
		var lab := Label.new()
		lab.text = label_text
		lab.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(lab)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(160, 0)
		h.add_child(slider)
		var spin := SpinBox.new()
		spin.name = slider.name.replace("Slider", "Spin")
		spin.min_value = slider.min_value
		spin.max_value = slider.max_value
		spin.step = 0.01 if slider.step <= 0.0 else slider.step
		spin.value = slider.value
		spin.custom_minimum_size = Vector2(90, 0)
		spin.rounded = false
		spin.update_on_text_changed = true
		spin.value_changed.connect(func(v: float) -> void:
			if absf(slider.value - v) > 0.0001:
				slider.value = v
		)
		slider.value_changed.connect(func(v: float) -> void:
			if absf(spin.value - v) > 0.0001:
				spin.set_value_no_signal(v)
		)
		h.add_child(spin)
	call_deferred("_apply_fonts_recursive", general)


func _ensure_voice_chat_settings() -> void:
	## Put voice chat controls into the existing Audio → Voice Chat sub-tab.
	## UI only for now — no networking / capture logic.
	var audio_tabs := get_node_or_null("TabContainer/Audio/AudioTabs") as TabContainer
	if audio_tabs == null:
		return
	# Remove mistaken top-level "Voice" page if an older run created it
	if audio_tabs.has_node("Voice"):
		var dead: Node = audio_tabs.get_node("Voice")
		audio_tabs.remove_child(dead)
		dead.queue_free()
	var page := get_node_or_null("TabContainer/Audio/AudioTabs/Voice Chat") as Control
	if page == null:
		return
	if page.has_node("VoiceChatScroll"):
		return
	# Clear placeholder
	var ph := page.get_node_or_null("Placeholder")
	if ph:
		ph.queue_free()
	var scroll := ScrollContainer.new()
	scroll.name = "VoiceChatScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var body := _build_voice_chat_panel()
	scroll.add_child(body)
	call_deferred("_voice_refresh_device_lists")
	call_deferred("_apply_fonts_recursive", page)


func _build_voice_chat_panel() -> VBoxContainer:
	var root := VBoxContainer.new()
	root.name = "VoiceChatContent"
	root.add_theme_constant_override("separation", 14)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var note := Label.new()
	note.text = "Settings only for now — voice chat is not active yet."
	note.add_theme_font_size_override("font_size", FONT_SIZE_BODY)
	note.modulate = Color(0.75, 0.75, 0.85, 1.0)
	root.add_child(note)

	# --- Devices ---
	root.add_child(_voice_heading("Devices"))
	var dev_sec := _voice_section("DevicesSection")
	var dev_v := dev_sec.get_child(0) as VBoxContainer
	dev_v.add_child(_voice_row_option("Input Device", "VoiceInputDevice", ["System Default"], 0))
	dev_v.add_child(_voice_row_option("Output Device", "VoiceOutputDevice", ["System Default"], 0))
	root.add_child(dev_sec)

	# --- Activation ---
	root.add_child(_voice_heading("Activation"))
	var act_sec := _voice_section("ActivationSection")
	var act_v := act_sec.get_child(0) as VBoxContainer
	var modes: Array = ["Push to Talk", "Push to Toggle", "Voice Activation"]
	act_v.add_child(_voice_row_option("Mode", "VoiceActivationMode", modes, 0))
	act_v.add_child(_voice_row_slider("Voice threshold", "VoiceThreshold", 0.0, 1.0, 0.01, 0.35, true))
	act_v.add_child(_voice_row_slider("Silence delay (s)", "VoiceSilenceDelay", 0.05, 2.0, 0.05, 0.3, false))
	root.add_child(act_sec)

	# --- Levels ---
	root.add_child(_voice_heading("Levels"))
	var lvl_sec := _voice_section("LevelsSection")
	var lvl_v := lvl_sec.get_child(0) as VBoxContainer
	lvl_v.add_child(_voice_row_slider("Mic volume", "VoiceMicVolume", 0.0, 2.0, 0.01, 1.0, false))
	lvl_v.add_child(_voice_row_check("Mic test (loopback)", "VoiceMicTest", false))
	root.add_child(lvl_sec)

	# --- Playback ---
	root.add_child(_voice_heading("Playback"))
	var pb_sec := _voice_section("PlaybackSection")
	var pb_v := pb_sec.get_child(0) as VBoxContainer
	pb_v.add_child(_voice_row_check("Play voice chat", "VoicePlaybackEnabled", true))
	pb_v.add_child(_voice_row_slider("Other players volume", "VoiceOthersVolume", 0.0, 2.0, 0.01, 1.0, false))
	pb_v.add_child(_voice_row_check("Positional voice (3D)", "VoicePositional", true))
	root.add_child(pb_sec)

	# --- Quality ---
	root.add_child(_voice_heading("Quality"))
	var q_sec := _voice_section("QualitySection")
	var q_v := q_sec.get_child(0) as VBoxContainer
	q_v.add_child(_voice_row_option("Input quality", "VoiceQuality", ["Low", "Medium", "High"], 1))
	q_v.add_child(_voice_row_check("Noise suppression", "VoiceNoiseSuppression", true))
	q_v.add_child(_voice_row_check("Echo cancellation", "VoiceEchoCancel", true))
	root.add_child(q_sec)

	return root


func _voice_section(sec_name: String) -> PanelContainer:
	var sec := PanelContainer.new()
	sec.name = sec_name
	sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	sec.add_child(v)
	return sec


func _voice_heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT_SIZE_HEADING)
	if _font_regular:
		l.add_theme_font_override("font", _font_regular)
	return l


func _voice_row_option(label: String, name: String, items: Array, selected: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	var opt := OptionButton.new()
	opt.name = name
	opt.custom_minimum_size = Vector2(CONTROL_COL_MIN_WIDTH, 0)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in items:
		opt.add_item(str(it))
	opt.select(clampi(selected, 0, maxi(items.size() - 1, 0)))
	opt.item_selected.connect(func(i: int) -> void: _pending[name] = i)
	row.add_child(opt)
	return row


func _voice_row_slider(label: String, name: String, mn: float, mx: float, step: float, value: float, show_when_vad: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = name + "Row"
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	var slider := HSlider.new()
	slider.name = name
	slider.min_value = mn
	slider.max_value = mx
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(160, 0)
	row.add_child(slider)
	# Typeable value box (same idea as aim sensitivity SpinBox)
	var spin := SpinBox.new()
	spin.name = name + "Spin"
	spin.min_value = mn
	spin.max_value = mx
	spin.step = step
	spin.value = value
	spin.custom_minimum_size = Vector2(90, 0)
	spin.rounded = false
	spin.update_on_text_changed = true
	spin.value_changed.connect(func(v: float) -> void:
		if absf(slider.value - v) > 0.0001:
			slider.value = v
		_pending[name] = v
	)
	slider.value_changed.connect(func(v: float) -> void:
		if absf(spin.value - v) > 0.0001:
			spin.set_value_no_signal(v)
		_pending[name] = v
	)
	row.add_child(spin)
	if show_when_vad:
		row.set_meta("vad_only", true)
	return row


func _voice_row_check(label: String, name: String, on: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = name + "Row"
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lab := Label.new()
	lab.text = label
	lab.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	var cb := CheckButton.new()
	cb.name = name
	cb.button_pressed = on
	cb.toggled.connect(func(v: bool) -> void: _pending[name] = v)
	row.add_child(cb)
	return row


func _voice_refresh_device_lists() -> void:
	var in_opt := find_child("VoiceInputDevice", true, false) as OptionButton
	var out_opt := find_child("VoiceOutputDevice", true, false) as OptionButton
	if in_opt:
		in_opt.clear()
		in_opt.add_item("System Default")
		in_opt.set_item_metadata(0, "Default")
		for d in AudioServer.get_input_device_list():
			var n := str(d)
			if n.strip_edges().to_lower() == "default":
				continue
			in_opt.add_item(n)
			in_opt.set_item_metadata(in_opt.item_count - 1, n)
		in_opt.select(0)
	if out_opt:
		out_opt.clear()
		out_opt.add_item("System Default")
		out_opt.set_item_metadata(0, "Default")
		for d in AudioServer.get_output_device_list():
			var n := str(d)
			if n.strip_edges().to_lower() == "default":
				continue
			out_opt.add_item(n)
			out_opt.set_item_metadata(out_opt.item_count - 1, n)
		out_opt.select(0)


func _ensure_crosshair_tab() -> void:
	var tabs := get_node_or_null("TabContainer") as TabContainer
	if tabs == null:
		return

	# Scene already has a "Crosshair" tab with placeholder text — reuse it
	# instead of bailing out (that left only "Crosshair settings coming soon.").
	var root: Control = tabs.get_node_or_null("Crosshair") as Control
	if root == null:
		root = MarginContainer.new()
		root.name = "Crosshair"
		tabs.add_child(root)

	# Clear placeholder / previous build immediately (not queue_free) so the
	# new editor is the only child this frame.
	while root.get_child_count() > 0:
		var old: Node = root.get_child(0)
		root.remove_child(old)
		old.free()

	if root is MarginContainer:
		(root as MarginContainer).add_theme_constant_override("margin_left", 16)
		(root as MarginContainer).add_theme_constant_override("margin_right", 16)
		(root as MarginContainer).add_theme_constant_override("margin_top", 16)
		(root as MarginContainer).add_theme_constant_override("margin_bottom", 16)

	var main_col := VBoxContainer.new()
	main_col.name = "CrosshairEditor"
	main_col.add_theme_constant_override("separation", 12)
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(main_col)

	# --- Top: live preview + zoomed pixel grid ---
	var preview_row: HBoxContainer = HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 12)
	preview_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.add_child(preview_row)

	# Normal preview (left, expands)
	var preview_panel: PanelContainer = PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(0, 360)
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_row.add_child(preview_panel)

	var preview_host: Control = Control.new()
	preview_host.custom_minimum_size = Vector2(0, 336)
	preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_host.clip_contents = true
	preview_panel.add_child(preview_host)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.15, 0.18, 0.22, 1.0)
	preview_host.add_child(bg)

	_crosshair_preview = CrosshairView.new()
	_crosshair_preview.name = "CrosshairPreview"
	_crosshair_preview.preview_mode = true
	_crosshair_preview.pixel_zoom = 1
	_crosshair_preview.show_pixel_grid = false
	_crosshair_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.add_child(_crosshair_preview)

	var preview_lbl: Label = Label.new()
	preview_lbl.text = "Preview"
	preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	preview_lbl.offset_top = 6
	preview_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.add_child(preview_lbl)

	# Top-right: Elements misaligned? + info icon with custom tooltip
	var misalign_wrap: HBoxContainer = HBoxContainer.new()
	misalign_wrap.add_theme_constant_override("separation", 4)
	misalign_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	misalign_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	misalign_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	misalign_wrap.offset_left = -200
	misalign_wrap.offset_right = -8
	misalign_wrap.offset_top = 4
	misalign_wrap.offset_bottom = 24
	preview_host.add_child(misalign_wrap)

	var misalign_lbl: Label = Label.new()
	misalign_lbl.text = "Elements misaligned?"
	misalign_lbl.add_theme_font_size_override("font_size", 12)
	misalign_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	misalign_wrap.add_child(misalign_lbl)

	_misalign_info_btn = Button.new()
	_misalign_info_btn.text = "ⓘ"
	_misalign_info_btn.flat = true
	_misalign_info_btn.focus_mode = Control.FOCUS_NONE
	_misalign_info_btn.custom_minimum_size = Vector2(20, 20)
	_misalign_info_btn.add_theme_font_size_override("font_size", 14)
	_misalign_info_btn.add_theme_color_override("font_color", Color(0.70, 0.78, 0.95, 1.0))
	_misalign_info_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.35, 1.0))
	_misalign_info_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.25, 1.0))
	_misalign_info_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_misalign_info_btn.mouse_entered.connect(_on_misalign_info_hover.bind(true))
	_misalign_info_btn.mouse_exited.connect(_on_misalign_info_hover.bind(false))
	misalign_wrap.add_child(_misalign_info_btn)

	_build_misalign_tooltip(preview_host)

	# Pixel grid preview (right, fixed square)
	var pixel_panel: PanelContainer = PanelContainer.new()
	pixel_panel.custom_minimum_size = Vector2(360, 360)
	pixel_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pixel_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview_row.add_child(pixel_panel)

	var pixel_host: Control = Control.new()
	pixel_host.custom_minimum_size = Vector2(336, 336)
	pixel_host.clip_contents = true
	pixel_panel.add_child(pixel_host)

	_crosshair_pixel_preview = CrosshairView.new()
	_crosshair_pixel_preview.name = "CrosshairPixelPreview"
	_crosshair_pixel_preview.preview_mode = true
	_crosshair_pixel_preview.pixel_zoom = 8
	_crosshair_pixel_preview.show_pixel_grid = true
	_crosshair_pixel_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair_pixel_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pixel_host.add_child(_crosshair_pixel_preview)

	var pixel_lbl: Label = Label.new()
	pixel_lbl.text = "Pixel Grid"
	pixel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pixel_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pixel_lbl.offset_top = 4
	pixel_host.add_child(pixel_lbl)

	# --- Below: scrollable controls ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_col.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	# Built-in presets (separate from user saves)
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	content.add_child(preset_row)
	var preset_lbl := Label.new()
	preset_lbl.text = "Built-in"
	preset_lbl.custom_minimum_size = Vector2(100, 0)
	preset_row.add_child(preset_lbl)
	_crosshair_preset_option = OptionButton.new()
	_crosshair_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crosshair_preset_option.item_selected.connect(_on_crosshair_preset_selected)
	preset_row.add_child(_crosshair_preset_option)

	# Saved presets — own dropdown
	var saved_row := HBoxContainer.new()
	saved_row.add_theme_constant_override("separation", 8)
	content.add_child(saved_row)
	var saved_lbl := Label.new()
	saved_lbl.text = "Saved"
	saved_lbl.custom_minimum_size = Vector2(100, 0)
	saved_row.add_child(saved_lbl)
	_crosshair_saved_preset_option = OptionButton.new()
	_crosshair_saved_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crosshair_saved_preset_option.item_selected.connect(_on_crosshair_saved_preset_selected)
	saved_row.add_child(_crosshair_saved_preset_option)
	var delete_preset_btn := Button.new()
	delete_preset_btn.text = "Delete"
	delete_preset_btn.tooltip_text = "Delete selected saved preset"
	delete_preset_btn.pressed.connect(_on_crosshair_delete_saved_preset)
	saved_row.add_child(delete_preset_btn)

	# Save current as named preset
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	content.add_child(save_row)
	var save_lbl := Label.new()
	save_lbl.text = "Save as"
	save_lbl.custom_minimum_size = Vector2(100, 0)
	save_row.add_child(save_lbl)
	_crosshair_save_name_edit = LineEdit.new()
	_crosshair_save_name_edit.placeholder_text = "Preset name"
	_crosshair_save_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_crosshair_save_name_edit)
	var save_preset_btn := Button.new()
	save_preset_btn.text = "Save Preset"
	save_preset_btn.pressed.connect(_on_crosshair_save_preset)
	save_row.add_child(save_preset_btn)

	_rebuild_crosshair_preset_option()

	# Master enable / disable crosshair
	var master_row := HBoxContainer.new()
	master_row.add_theme_constant_override("separation", 12)
	content.add_child(master_row)
	var master_lbl := Label.new()
	master_lbl.text = "Show Crosshair"
	master_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	master_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	master_row.add_child(master_lbl)
	_crosshair_master_toggle = CheckButton.new()
	_crosshair_master_toggle.name = "CrosshairMasterEnable"
	_crosshair_master_toggle.text = ""
	_crosshair_master_toggle.tooltip_text = "Enable or disable the in-game crosshair"
	_pending_crosshair_enabled = true if CrosshairManager == null else CrosshairManager.enabled
	_crosshair_master_toggle.set_pressed_no_signal(_pending_crosshair_enabled)
	_crosshair_master_toggle.toggled.connect(func(on: bool) -> void:
		_pending_crosshair_enabled = on
		if _crosshair_preview:
			_crosshair_preview.visible = on
		if _crosshair_pixel_preview:
			_crosshair_pixel_preview.visible = on
	)
	master_row.add_child(_crosshair_master_toggle)

	# Code import/export
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	content.add_child(code_row)
	_crosshair_code_edit = LineEdit.new()
	_crosshair_code_edit.placeholder_text = "Code e.g. d2,g;i6,2,4,g;o0;c0;r0"
	_crosshair_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_crosshair_code_edit)
	var copy_btn := Button.new()
	copy_btn.text = "Copy"
	copy_btn.pressed.connect(_on_crosshair_copy_code)
	code_row.add_child(copy_btn)
	var import_btn := Button.new()
	import_btn.text = "Import"
	import_btn.pressed.connect(_on_crosshair_import_code)
	code_row.add_child(import_btn)

	# Pending profile first so element editors can read enabled flags.
	if CrosshairManager:
		_pending_crosshair = CrosshairManager.profile.duplicate_profile()
		_pending_crosshair_enabled = CrosshairManager.enabled
	else:
		_pending_crosshair = CrosshairProfile.make_default()
		_pending_crosshair_enabled = true
	if _crosshair_master_toggle:
		_crosshair_master_toggle.set_pressed_no_signal(_pending_crosshair_enabled)
		if _crosshair_preview:
			_crosshair_preview.visible = _pending_crosshair_enabled
		if _crosshair_pixel_preview:
			_crosshair_pixel_preview.visible = _pending_crosshair_enabled

	# Element editors
	for key in CrosshairProfile.ELEMENT_KEYS:
		content.add_child(_make_crosshair_element_editor(key))


func _make_crosshair_element_editor(key: String) -> PanelContainer:
	var panel := PanelContainer.new()
	_crosshair_element_panels[key] = panel
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(header)
	# Full label on the left (not clipped by CheckButton text width).
	var title := Label.new()
	title.name = "Title"
	title.text = str(CrosshairProfile.ELEMENT_LABELS.get(key, key))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	# Toggle on the right, no label text so nothing is cut off.
	var enable := CheckButton.new()
	enable.name = "Enable"
	enable.text = ""
	enable.tooltip_text = "Show / hide this element"
	enable.size_flags_horizontal = Control.SIZE_SHRINK_END
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(grid)

	enable.toggled.connect(func(on: bool) -> void:
		_pending_crosshair.elements[key]["enabled"] = on
		grid.visible = on
		var op := panel.find_child("OutlineParams", true, false) as Control
		var oen := panel.find_child("OutlineEnable", true, false) as CheckButton
		if op:
			op.visible = on and (oen.button_pressed if oen else true)
		_refresh_crosshair_preview()
	)
	header.add_child(enable)

	var is_circle := key == CrosshairProfile.EL_INNER_CIRCLE or key == CrosshairProfile.EL_OUTER_CIRCLE
	var is_dot := key == CrosshairProfile.EL_DOT
	var is_lines := key == CrosshairProfile.EL_INNER_LINES or key == CrosshairProfile.EL_OUTER_LINES
	var is_square := key == CrosshairProfile.EL_INNER_SQUARE or key == CrosshairProfile.EL_OUTER_SQUARE
	var is_poly := key == CrosshairProfile.EL_INNER_POLYGON or key == CrosshairProfile.EL_OUTER_POLYGON
	var is_bracket := key in [
		CrosshairProfile.EL_INNER_BRACKET, CrosshairProfile.EL_OUTER_BRACKET,
		CrosshairProfile.EL_INNER_SQUARE_BRACKET, CrosshairProfile.EL_OUTER_SQUARE_BRACKET,
		CrosshairProfile.EL_INNER_TRI_BRACKET, CrosshairProfile.EL_OUTER_TRI_BRACKET,
	]

	if is_dot:
		_add_slider_row(grid, key, "size", "Size", 1, 128, 1)
	if is_lines:
		_add_slider_row(grid, key, "length", "Length", 0, 250, 1)
		_add_slider_row(grid, key, "offset", "Offset", 0, 250, 1)
		_add_slider_row(grid, key, "thickness", "Thickness", 1, 48, 1)
		_add_slider_row(grid, key, "rotation", "Rotation", 0, 180, 1)
		_add_slider_row(grid, key, "count", "Line count", 1, 16, 1)
	if is_circle:
		_add_slider_row(grid, key, "radius", "Radius", 1, 400, 1)
		_add_slider_row(grid, key, "thickness", "Thickness", 1, 48, 1)
	if is_square:
		_add_slider_row(grid, key, "radius", "Size", 1, 400, 1)
		_add_slider_row(grid, key, "thickness", "Thickness", 1, 48, 1)
		_add_slider_row(grid, key, "rotation", "Rotation", 0, 180, 1)
		_add_check_row(grid, key, "corners_only", "Corners only")
	if is_poly:
		_add_slider_row(grid, key, "radius", "Radius", 1, 400, 1)
		_add_slider_row(grid, key, "thickness", "Thickness", 1, 48, 1)
		_add_slider_row(grid, key, "sides", "Sides", 3, 16, 1)
		_add_slider_row(grid, key, "rotation", "Rotation", 0, 180, 1)
	if is_bracket:
		_add_slider_row(grid, key, "length", "Length", 0, 250, 1)
		_add_slider_row(grid, key, "offset", "Offset", 0, 250, 1)
		_add_slider_row(grid, key, "thickness", "Thickness", 1, 48, 1)
		_add_slider_row(grid, key, "rotation", "Rotation", 0, 180, 1)
		_add_slider_row(grid, key, "count", "Count", 1, 16, 1)
		_add_slider_row(grid, key, "bracket_arm", "Arm length", 0, 128, 1)

	_add_slider_row(grid, key, "opacity", "Opacity", 0, 100, 1)
	_add_color_row(grid, key, "color", "Color")

	# Outline toggle: full label left, switch on the right (no clipped text).
	var outline_lbl := Label.new()
	outline_lbl.name = "OutlineLabel"
	outline_lbl.text = "Outline"
	outline_lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	outline_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	outline_lbl.clip_text = false
	grid.add_child(outline_lbl)
	var outline_row := HBoxContainer.new()
	outline_row.name = "OutlineRow"
	outline_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outline_row.alignment = BoxContainer.ALIGNMENT_END
	grid.add_child(outline_row)
	var outline_en := CheckButton.new()
	outline_en.name = "OutlineEnable"
	outline_en.text = ""
	outline_en.tooltip_text = "Show / hide outline"
	outline_row.add_child(outline_en)

	# Outline-only params — hidden when outline is off.
	var outline_params := GridContainer.new()
	outline_params.name = "OutlineParams"
	outline_params.columns = 2
	outline_params.add_theme_constant_override("h_separation", 16)
	outline_params.add_theme_constant_override("v_separation", 8)
	outline_params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(outline_params)
	_add_slider_row(outline_params, key, "outline_thickness", "Outline Thickness", 0, 40, 1)
	_add_slider_row(outline_params, key, "outline_opacity", "Outline Opacity", 0, 100, 1)
	_add_color_row(outline_params, key, "outline_color", "Outline Color")

	outline_en.toggled.connect(func(on: bool) -> void:
		_pending_crosshair.elements[key]["outline_enabled"] = on
		outline_params.visible = on
		_refresh_crosshair_preview()
	)

	# Initial visibility from current pending profile
	var el0: Dictionary = _pending_crosshair.get_element(key) if _pending_crosshair else {}
	var el_on := bool(el0.get("enabled", false))
	var out_on := bool(el0.get("outline_enabled", true))
	enable.set_pressed_no_signal(el_on)
	outline_en.set_pressed_no_signal(out_on)
	grid.visible = el_on
	outline_params.visible = el_on and out_on

	return panel


func _add_slider_row(grid: GridContainer, key: String, prop: String, label: String, min_v: float, max_v: float, step: float) -> void:
	var lbl := Label.new()
	lbl.text = label
	lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = false
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	grid.add_child(lbl)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(CONTROL_COL_MIN_WIDTH, 0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	grid.add_child(row)
	var slider := HSlider.new()
	slider.name = prop + "_slider"
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur = 0.0
	if _pending_crosshair and _pending_crosshair.elements.has(key):
		cur = float(_pending_crosshair.elements[key].get(prop, min_v))
	# Opacity / outline_opacity UI uses 0–100
	var is_op := prop == "opacity" or prop == "outline_opacity"
	if is_op:
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		cur = clampf(cur, 0.0, 1.0) * 100.0
	slider.value = cur
	var spin := SpinBox.new()
	spin.name = prop
	spin.min_value = slider.min_value
	spin.max_value = slider.max_value
	spin.step = 1.0
	spin.rounded = true
	spin.value = cur
	spin.custom_minimum_size = Vector2(72, 0)
	spin.allow_greater = false
	spin.allow_lesser = false
	var k := key
	var pr := prop
	var applying := {"on": false}
	var apply_val := func(v: float) -> void:
		if applying["on"]:
			return
		applying["on"] = true
		var iv := int(round(v))
		slider.value = iv
		spin.value = iv
		if _pending_crosshair == null:
			applying["on"] = false
			return
		if not _pending_crosshair.elements.has(k):
			_pending_crosshair.elements[k] = CrosshairProfile.default_element(k)
		if pr == "opacity" or pr == "outline_opacity":
			_pending_crosshair.elements[k][pr] = clampf(float(iv) / 100.0, 0.0, 1.0)
		else:
			_pending_crosshair.elements[k][pr] = iv
			if pr == "offset":
				_pending_crosshair.elements[k]["gap"] = iv
			elif pr == "gap":
				_pending_crosshair.elements[k]["offset"] = iv
		_refresh_crosshair_preview()
		applying["on"] = false
	slider.value_changed.connect(func(v: float) -> void: apply_val.call(v))
	spin.value_changed.connect(func(v: float) -> void: apply_val.call(v))
	row.add_child(slider)
	row.add_child(spin)


func _add_check_row(grid: GridContainer, key: String, prop: String, label: String) -> void:
	var lbl := Label.new()
	lbl.text = label
	lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grid.add_child(lbl)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(row)
	var chk := CheckButton.new()
	chk.text = ""
	var on := false
	if _pending_crosshair and _pending_crosshair.elements.has(key):
		on = bool(_pending_crosshair.elements[key].get(prop, false))
	chk.set_pressed_no_signal(on)
	var k := key
	var pr := prop
	chk.toggled.connect(func(v: bool) -> void:
		if _pending_crosshair == null:
			return
		if not _pending_crosshair.elements.has(k):
			_pending_crosshair.elements[k] = CrosshairProfile.default_element(k)
		_pending_crosshair.elements[k][pr] = v
		_refresh_crosshair_preview()
	)
	row.add_child(chk)


const _COLOR_PRESETS := [
	{"name": "Custom", "color": null},
	{"name": "Red", "color": Color(1, 0.15, 0.15, 1)},
	{"name": "Green", "color": Color(0, 1, 0, 1)},
	{"name": "Yellow", "color": Color(1, 1, 0, 1)},
	{"name": "Cyan", "color": Color(0.2, 0.95, 1, 1)},
	{"name": "Pink", "color": Color(1, 0.4, 0.85, 1)},
	{"name": "White", "color": Color(1, 1, 1, 1)},
	{"name": "Black", "color": Color(0, 0, 0, 1)},
]


func _add_color_row(grid: GridContainer, key: String, prop: String, label: String) -> void:
	var lbl := Label.new()
	lbl.text = label
	lbl.custom_minimum_size = Vector2(LABEL_COL_MIN_WIDTH, 0)
	lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = false
	grid.add_child(lbl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(CONTROL_COL_MIN_WIDTH, 0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(row)

	var preset := OptionButton.new()
	preset.name = prop + "_preset"
	preset.custom_minimum_size = Vector2(90, 28)
	for p in _COLOR_PRESETS:
		preset.add_item(str(p.name))
	row.add_child(preset)

	var picker := ColorPickerButton.new()
	picker.name = prop
	picker.custom_minimum_size = Vector2(72, 28)
	picker.edit_alpha = true
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.color_changed.connect(func(c: Color) -> void:
		if _pending_crosshair and _pending_crosshair.elements.has(key):
			_pending_crosshair.elements[key][prop] = c
			# Mark as Custom when user picks freely.
			preset.select(0)
			_refresh_crosshair_preview()
	)
	row.add_child(picker)

	preset.item_selected.connect(func(idx: int) -> void:
		if idx <= 0 or idx >= _COLOR_PRESETS.size():
			return
		var c = _COLOR_PRESETS[idx].get("color")
		if c is Color:
			picker.color = c
			if _pending_crosshair and _pending_crosshair.elements.has(key):
				_pending_crosshair.elements[key][prop] = c
				_refresh_crosshair_preview()
	)


func _sync_crosshair_ui_from_pending() -> void:
	if CrosshairManager and _pending_crosshair == null:
		_pending_crosshair = CrosshairManager.profile.duplicate_profile()
		_pending_crosshair_enabled = CrosshairManager.enabled
	if _pending_crosshair == null:
		_pending_crosshair = CrosshairProfile.make_default()
	if _crosshair_master_toggle:
		_crosshair_master_toggle.set_pressed_no_signal(_pending_crosshair_enabled)
	if _crosshair_preview:
		_crosshair_preview.visible = _pending_crosshair_enabled
	if _crosshair_pixel_preview:
		_crosshair_pixel_preview.visible = _pending_crosshair_enabled
	if _crosshair_code_edit:
		_crosshair_code_edit.text = _pending_crosshair.export_code()
	for key in CrosshairProfile.ELEMENT_KEYS:
		var panel: PanelContainer = _crosshair_element_panels.get(key)
		if panel == null:
			continue
		var e: Dictionary = _pending_crosshair.get_element(key)
		var el_on := bool(e.get("enabled", false))
		var out_on := bool(e.get("outline_enabled", true))
		var enable := panel.find_child("Enable", true, false) as CheckButton
		if enable:
			enable.set_pressed_no_signal(el_on)
		var outline_en := panel.find_child("OutlineEnable", true, false) as CheckButton
		if outline_en:
			outline_en.set_pressed_no_signal(out_on)
		var grid := panel.find_child("Grid", true, false) as Control
		if grid:
			grid.visible = el_on
		var outline_params := panel.find_child("OutlineParams", true, false) as Control
		if outline_params:
			outline_params.visible = el_on and out_on
		for prop in ["color", "outline_color"]:
			var picker := panel.find_child(prop, true, false) as ColorPickerButton
			if picker and e.has(prop):
				picker.color = e[prop] as Color
		# Sync typeable spinboxes / sliders
		for prop2 in e.keys():
			var spin := panel.find_child(str(prop2), true, false) as SpinBox
			if spin == null:
				continue
			var val = e[prop2]
			if prop2 == "opacity" or prop2 == "outline_opacity":
				spin.value = clampf(float(val), 0.0, 1.0) * 100.0
			elif typeof(val) in [TYPE_INT, TYPE_FLOAT]:
				spin.value = float(val)
			var slider := panel.find_child(str(prop2) + "_slider", true, false) as HSlider
			if slider:
				slider.value = spin.value
	_refresh_crosshair_preview()


func _refresh_crosshair_preview() -> void:
	if _pending_crosshair == null:
		return
	var dup: CrosshairProfile = _pending_crosshair.duplicate_profile()
	if _crosshair_preview:
		_crosshair_preview.set_profile(dup)
	if _crosshair_pixel_preview:
		_crosshair_pixel_preview.set_profile(dup)
	if _crosshair_code_edit and _pending_crosshair:
		_crosshair_code_edit.text = _pending_crosshair.export_code()


func _rebuild_crosshair_preset_option() -> void:
	# Built-in list
	if _crosshair_preset_option:
		_crosshair_preset_option.clear()
		_crosshair_preset_meta.clear()
		var builtins := CrosshairProfile.preset_list()
		for i in range(builtins.size()):
			_crosshair_preset_option.add_item(str(builtins[i].name))
			_crosshair_preset_meta.append({"kind": "builtin", "index": i})
	# Saved list (separate dropdown)
	if _crosshair_saved_preset_option:
		_crosshair_saved_preset_option.clear()
		_crosshair_saved_preset_meta.clear()
		_crosshair_saved_preset_option.add_item("(none)")
		_crosshair_saved_preset_meta.append({"kind": "none", "index": -1})
		if CrosshairManager:
			for i in range(CrosshairManager.saved_presets.size()):
				var n := str(CrosshairManager.saved_presets[i].get("name", "Saved"))
				_crosshair_saved_preset_option.add_item(n)
				_crosshair_saved_preset_meta.append({"kind": "saved", "index": i})


func _on_crosshair_saved_preset_selected(index: int) -> void:
	if index < 0 or index >= _crosshair_saved_preset_meta.size():
		return
	var meta: Dictionary = _crosshair_saved_preset_meta[index]
	if str(meta.get("kind", "")) != "saved":
		return
	var i := int(meta.get("index", -1))
	if CrosshairManager == null:
		return
	var p := CrosshairManager.get_saved_profile(i)
	if p == null:
		_set_status("Could not load saved preset")
		return
	_pending_crosshair = p
	_sync_crosshair_ui_from_pending()


func _on_crosshair_preset_selected(index: int) -> void:
	if index < 0 or index >= _crosshair_preset_meta.size():
		return
	var meta: Dictionary = _crosshair_preset_meta[index]
	var kind := str(meta.get("kind", ""))
	var i := int(meta.get("index", -1))
	if kind == "builtin":
		var presets := CrosshairProfile.preset_list()
		if i < 0 or i >= presets.size():
			return
		_pending_crosshair = (presets[i].profile as CrosshairProfile).duplicate_profile()
	elif kind == "saved" and CrosshairManager:
		var p := CrosshairManager.get_saved_profile(i)
		if p == null:
			_set_status("Could not load saved preset")
			return
		_pending_crosshair = p
	else:
		return
	_sync_crosshair_ui_from_pending()


func _on_crosshair_save_preset() -> void:
	if _pending_crosshair == null or CrosshairManager == null:
		return
	var n := ""
	if _crosshair_save_name_edit:
		n = _crosshair_save_name_edit.text.strip_edges()
	if n.is_empty():
		n = _pending_crosshair.name if not _pending_crosshair.name.is_empty() else "Saved"
	_pending_crosshair.name = n
	CrosshairManager.add_saved_preset(n, _pending_crosshair)
	_rebuild_crosshair_preset_option()
	_set_status("Saved preset: %s" % n)


func _on_crosshair_delete_saved_preset() -> void:
	if _crosshair_saved_preset_option == null or CrosshairManager == null:
		return
	var index := _crosshair_saved_preset_option.selected
	if index < 0 or index >= _crosshair_saved_preset_meta.size():
		return
	var meta: Dictionary = _crosshair_saved_preset_meta[index]
	if str(meta.get("kind", "")) != "saved":
		_set_status("Select a saved preset to delete")
		return
	var i := int(meta.get("index", -1))
	CrosshairManager.remove_saved_preset(i)
	_rebuild_crosshair_preset_option()
	_set_status("Deleted saved preset")


func _on_crosshair_copy_code() -> void:
	if _pending_crosshair == null:
		return
	var code := _pending_crosshair.export_code()
	DisplayServer.clipboard_set(code)
	if _crosshair_code_edit:
		_crosshair_code_edit.text = code
	_set_status("Crosshair code copied")


func _on_crosshair_import_code() -> void:
	var code := ""
	if _crosshair_code_edit:
		code = _crosshair_code_edit.text.strip_edges()
	if code.is_empty():
		code = DisplayServer.clipboard_get().strip_edges()
	var p := CrosshairProfile.import_code(code)
	if p == null:
		_set_status("Invalid crosshair code")
		return
	_pending_crosshair = p
	_sync_crosshair_ui_from_pending()
	_set_status("Crosshair imported")


func _apply_crosshair_pending() -> void:
	if _pending_crosshair == null:
		return
	if CrosshairManager:
		CrosshairManager.set_profile(_pending_crosshair.duplicate_profile(), true)
		CrosshairManager.set_enabled(_pending_crosshair_enabled, true)

func _build_misalign_tooltip(host: Control) -> void:
	if _misalign_tip_panel != null and is_instance_valid(_misalign_tip_panel):
		_misalign_tip_panel.queue_free()
	_misalign_tip_panel = PanelContainer.new()
	_misalign_tip_panel.visible = false
	_misalign_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_misalign_tip_panel.z_index = 20
	var tip_bg: StyleBoxFlat = StyleBoxFlat.new()
	# Darker transparent variant of settings blue
	tip_bg.bg_color = Color(0.08, 0.08, 0.22, 0.92)
	tip_bg.set_corner_radius_all(6)
	tip_bg.content_margin_left = 12.0
	tip_bg.content_margin_right = 12.0
	tip_bg.content_margin_top = 10.0
	tip_bg.content_margin_bottom = 10.0
	tip_bg.border_color = Color(0.35, 0.35, 0.70, 0.6)
	tip_bg.set_border_width_all(1)
	_misalign_tip_panel.add_theme_stylebox_override("panel", tip_bg)

	var tip_lbl: Label = Label.new()
	tip_lbl.text = (
		"To stay aligned, use only even (2, 4, 6) or only odd (1, 3, 5) thickness values.\n\n"
		+ "Mixing even and odd thicknesses — for example a 1px center dot with 2px inner lines — "
		+ "will look slightly off.\n\n"
		+ "Screens use an even pixel count (e.g. 1920×1080), and crosshairs are drawn in whole pixels. "
		+ "Odd-thickness pieces sit on the top-left of the true center, so they cannot share the same "
		+ "visual center as even-thickness pieces. That does not hurt aim accuracy."
	)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.add_theme_font_size_override("font_size", 13)
	if _font_mono:
		tip_lbl.add_theme_font_override("font", _font_mono)
	tip_lbl.add_theme_color_override("font_color", Color(0.92, 0.93, 1.0, 1.0))
	_misalign_tip_panel.add_child(tip_lbl)

	# Parent to self (settings root) so width can be half the settings panel
	add_child(_misalign_tip_panel)
	# Store label for width updates
	_misalign_tip_panel.set_meta("label", tip_lbl)


func _on_misalign_info_hover(show_tip: bool) -> void:
	if _misalign_tip_panel == null or not is_instance_valid(_misalign_tip_panel):
		return
	if not show_tip:
		_misalign_tip_panel.visible = false
		return
	var tip_lbl: Label = _misalign_tip_panel.get_meta("label") as Label
	if tip_lbl == null:
		return
	# Width = half of settings panel; height grows with wrapped text
	var panel_w: float = size.x
	if panel_w < 100.0:
		panel_w = 600.0
	var tip_w: float = panel_w * 0.5
	tip_lbl.custom_minimum_size = Vector2(tip_w - 24.0, 0.0)
	tip_lbl.size = Vector2(tip_w - 24.0, 0.0)
	# Force min-size recalculation after width is known (Godot 4 Label has no get_content_height).
	var text_h: float = tip_lbl.get_minimum_size().y
	if text_h < 8.0:
		text_h = 80.0
	tip_lbl.custom_minimum_size = Vector2(tip_w - 24.0, text_h)
	_misalign_tip_panel.custom_minimum_size = Vector2(tip_w, text_h + 20.0)
	_misalign_tip_panel.size = Vector2(tip_w, text_h + 20.0)
	# Place just below the info button, clamped inside settings
	var btn: Button = _misalign_info_btn
	if btn == null:
		return
	var btn_rect: Rect2 = btn.get_global_rect()
	var self_rect: Rect2 = get_global_rect()
	var local_pos: Vector2 = btn_rect.position - self_rect.position
	var tip_h: float = text_h + 20.0
	var x: float = local_pos.x + btn_rect.size.x - tip_w
	var y: float = local_pos.y + btn_rect.size.y + 4.0
	x = clampf(x, 8.0, maxf(8.0, size.x - tip_w - 8.0))
	y = clampf(y, 8.0, maxf(8.0, size.y - tip_h - 8.0))
	_misalign_tip_panel.position = Vector2(x, y)
	_misalign_tip_panel.visible = true
