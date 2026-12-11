extends Control

@onready var click_sound = $Click
@onready var hover_sound = $Hover
@onready var quit_delay = $QuitDelay
@onready var main_buttons = $MainButtons
@onready var quit_box = $HBoxContainer
@onready var username_input: LineEdit = $UsernameBox/UsernameInput
@onready var host_menu = $HostMenu
@onready var join_menu = $JoinMenu

var _avatar_rect: TextureRect = null
var _steam_status_label: Label = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if username_input:
		username_input.text = NetworkManager.username
		username_input.text_submitted.connect(_on_username_submitted)
		username_input.focus_exited.connect(_on_username_focus_exited)
	_setup_steam_profile_ui()
	_refresh_steam_ui()


func _setup_steam_profile_ui() -> void:
	var box := get_node_or_null("UsernameBox") as Control
	if box == null:
		return

	_avatar_rect = TextureRect.new()
	_avatar_rect.name = "SteamAvatar"
	_avatar_rect.custom_minimum_size = Vector2(48, 48)
	_avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar_rect.visible = false
	box.add_child(_avatar_rect)
	_avatar_rect.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_avatar_rect.offset_left = 8.0
	_avatar_rect.offset_top = -24.0
	_avatar_rect.offset_right = 56.0
	_avatar_rect.offset_bottom = 24.0

	_steam_status_label = Label.new()
	_steam_status_label.name = "SteamStatus"
	_steam_status_label.visible = false
	_steam_status_label.add_theme_font_size_override("font_size", 14)
	box.add_child(_steam_status_label)
	_steam_status_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_steam_status_label.offset_left = 64.0
	_steam_status_label.offset_top = -18.0
	_steam_status_label.offset_right = -8.0
	_steam_status_label.offset_bottom = -2.0

	var sm := get_node_or_null("/root/SteamManager")
	if sm != null:
		if sm.has_signal("steam_ready"):
			sm.steam_ready.connect(func(_id, _name): _refresh_steam_ui())
		if sm.has_signal("avatar_ready"):
			sm.avatar_ready.connect(_on_avatar_ready)
		if sm.has_signal("steam_failed"):
			sm.steam_failed.connect(func(_reason): _refresh_steam_ui())


func _refresh_steam_ui() -> void:
	var sm := get_node_or_null("/root/SteamManager")
	var steam_on := sm != null and bool(sm.get("is_available"))

	if username_input:
		if steam_on:
			var steam_name := str(sm.get_display_name()) if sm.has_method("get_display_name") else NetworkManager.username
			username_input.text = steam_name
			username_input.editable = false
			username_input.tooltip_text = "Steam username (locked while Steam is connected)"
		else:
			username_input.text = NetworkManager.username
			username_input.editable = true
			username_input.tooltip_text = "Offline username (Steam not connected)"

	if _avatar_rect:
		if steam_on and sm.get("own_avatar") != null:
			_avatar_rect.texture = sm.own_avatar
			_avatar_rect.visible = true
		else:
			_avatar_rect.texture = null
			_avatar_rect.visible = false

	if _steam_status_label:
		if steam_on:
			_steam_status_label.text = "Steam connected"
			_steam_status_label.visible = true
		else:
			_steam_status_label.text = ""
			_steam_status_label.visible = false


func _on_avatar_ready(tex: Texture2D) -> void:
	if _avatar_rect:
		_avatar_rect.texture = tex
		_avatar_rect.visible = tex != null


func _on_username_submitted(new_text: String) -> void:
	NetworkManager.set_username(new_text)
	username_input.text = NetworkManager.username


func _on_username_focus_exited() -> void:
	NetworkManager.set_username(username_input.text)
	username_input.text = NetworkManager.username


func _hide_main_buttons() -> void:
	main_buttons.visible = false
	quit_box.visible = false


func _show_main_buttons() -> void:
	main_buttons.visible = true
	quit_box.visible = true


func _on_host_game_pressed():
	click_sound.play()
	_hide_main_buttons()
	host_menu.open_menu()


func _on_join_game_pressed():
	click_sound.play()
	_hide_main_buttons()
	join_menu.open_menu()


func _on_settings_pressed():
	click_sound.play()
	$SettingsMenu._open_menu()


func _on_quit_to_desktop_pressed():
	click_sound.play()
	quit_delay.start()


func _on_quit_delay_timeout():
	get_tree().quit()


func _on_host_game_mouse_entered():
	hover_sound.play()


func _on_join_game_mouse_entered():
	hover_sound.play()


func _on_settings_mouse_entered():
	hover_sound.play()


func _on_quit_to_desktop_mouse_entered():
	hover_sound.play()
