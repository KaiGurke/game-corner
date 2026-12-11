extends Node
## Steam identity + avatar (Phase 1).
## Requires GodotSteam GDExtension. Degrades cleanly when Steam / plugin is missing.
## ENet/Radmin multiplayer is unchanged — this only supplies display name + avatar.

## SpaceWar test App ID. Replace with your real App ID when you have one.
const DEFAULT_APP_ID := 480
## Avatar sizes: 1 = small (32), 2 = medium (64), 3 = large (128+)
const AVATAR_SIZE_MEDIUM := 2

signal steam_ready(steam_id: int, persona_name: String)
signal steam_failed(reason: String)
signal avatar_ready(texture: Texture2D)

var is_available: bool = false
var steam_id: int = 0
var persona_name: String = ""
var own_avatar: Texture2D = null

var _steam: Object = null
var _app_id: int = DEFAULT_APP_ID
var _avatar_requested: bool = false


func _ready() -> void:
	_app_id = _read_app_id()
	_try_init()


func _process(_delta: float) -> void:
	if _steam != null and is_available:
		# GodotSteam requires periodic callback pumping.
		if _steam.has_method("run_callbacks"):
			_steam.run_callbacks()


func _read_app_id() -> int:
	var env_id := OS.get_environment("STEAM_APP_ID")
	if env_id.is_valid_int():
		return int(env_id)
	# Optional project setting: steam/app_id
	if ProjectSettings.has_setting("steam/app_id"):
		return int(ProjectSettings.get_setting("steam/app_id"))
	return DEFAULT_APP_ID


func _try_init() -> void:
	if not Engine.has_singleton("Steam"):
		_fail("GodotSteam singleton not found. Install the GodotSteam GDExtension.")
		return

	_steam = Engine.get_singleton("Steam")
	if _steam == null:
		_fail("Steam singleton was null.")
		return

	# Prefer steamInitEx when available (returns status dict).
	var ok := false
	var status_msg := ""
	if _steam.has_method("steamInitEx"):
		var result: Variant = _steam.steamInitEx(true, _app_id)
		# result is typically { "status": int, "verbal": String }
		if typeof(result) == TYPE_DICTIONARY:
			var status: int = int(result.get("status", 0))
			status_msg = str(result.get("verbal", ""))
			ok = status == 0
		else:
			ok = bool(result)
	elif _steam.has_method("steamInit"):
		ok = bool(_steam.steamInit(true, _app_id))
	else:
		_fail("Steam singleton has no steamInit / steamInitEx.")
		return

	if not ok:
		_fail("steamInit failed (app_id=%d). Is Steam running? %s" % [_app_id, status_msg])
		return

	is_available = true
	if _steam.has_method("getSteamID"):
		steam_id = int(_steam.getSteamID())
	if _steam.has_method("getPersonaName"):
		persona_name = str(_steam.getPersonaName())

	if _steam.has_signal("avatar_loaded"):
		_steam.avatar_loaded.connect(_on_avatar_loaded)

	steam_ready.emit(steam_id, persona_name)
	request_own_avatar()


func _fail(reason: String) -> void:
	is_available = false
	steam_id = 0
	persona_name = ""
	own_avatar = null
	push_warning("[SteamManager] %s" % reason)
	steam_failed.emit(reason)


func request_own_avatar() -> void:
	if not is_available or _steam == null:
		return
	if _avatar_requested:
		return
	_avatar_requested = true
	# Ask Steam for medium avatar of local user.
	if _steam.has_method("getPlayerAvatar"):
		_steam.getPlayerAvatar(AVATAR_SIZE_MEDIUM, steam_id)
	elif _steam.has_method("getMediumFriendAvatar"):
		_steam.getMediumFriendAvatar(steam_id)


func _on_avatar_loaded(loaded_id: int, width: int, data: PackedByteArray) -> void:
	if loaded_id != steam_id:
		return
	if data.is_empty() or width <= 0:
		return
	var img := Image.create_from_data(width, width, false, Image.FORMAT_RGBA8, data)
	if img == null:
		return
	var tex := ImageTexture.create_from_image(img)
	own_avatar = tex
	avatar_ready.emit(tex)


func get_display_name() -> String:
	if is_available and not persona_name.strip_edges().is_empty():
		return persona_name
	return ""


func is_using_steam_name() -> bool:
	return is_available and not persona_name.strip_edges().is_empty()
