extends Node
## Global crosshair profile + built-in & user-saved presets.

signal profile_changed(profile: CrosshairProfile)
signal enabled_changed(enabled: bool)
signal saved_presets_changed

const SETTINGS_PATH := "user://settings.cfg"
const SAVED_PRESETS_PATH := "user://crosshair_presets.cfg"

var profile: CrosshairProfile = CrosshairProfile.make_default()
## Master on/off for in-game crosshair (settings toggle).
var enabled: bool = true
## User-saved: Array of { "name": String, "code": String }
var saved_presets: Array = []


func _ready() -> void:
	load_from_disk()
	load_saved_presets()


func set_profile(p: CrosshairProfile, save: bool = false) -> void:
	if p == null:
		return
	profile = p
	profile_changed.emit(profile)
	_push_to_views()
	if save:
		save_to_disk()


func set_enabled(on: bool, save: bool = false) -> void:
	enabled = on
	enabled_changed.emit(enabled)
	_push_to_views()
	if save:
		save_to_disk()


func _push_to_views() -> void:
	for n in get_tree().get_nodes_in_group("crosshair_views"):
		if n.has_method("set_profile"):
			n.call("set_profile", profile)
		elif "profile" in n:
			n.profile = profile
			if n.has_method("queue_redraw"):
				n.queue_redraw()
		# In-game views (not settings preview) respect enabled + leave visibility to player controller too.
		if n is Control and not bool(n.get("preview_mode")):
			# Don't force visible true — player may be in third person.
			if not enabled:
				(n as Control).visible = false


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("crosshair", "code", profile.export_code())
	cfg.set_value("crosshair", "name", profile.name)
	cfg.set_value("crosshair", "enabled", enabled)
	cfg.save(SETTINGS_PATH)


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		profile = CrosshairProfile.make_default()
		enabled = true
		return
	enabled = bool(cfg.get_value("crosshair", "enabled", true))
	var code := str(cfg.get_value("crosshair", "code", ""))
	if not code.is_empty():
		var p := CrosshairProfile.import_code(code)
		if p:
			profile = p
			return
	profile = CrosshairProfile.make_default()


func load_saved_presets() -> void:
	saved_presets.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SAVED_PRESETS_PATH) != OK:
		return
	var count := int(cfg.get_value("list", "count", 0))
	for i in range(count):
		var n := str(cfg.get_value("p%d" % i, "name", "Preset %d" % (i + 1)))
		var code := str(cfg.get_value("p%d" % i, "code", ""))
		if code.is_empty():
			continue
		saved_presets.append({"name": n, "code": code})


func save_saved_presets_to_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("list", "count", saved_presets.size())
	for i in range(saved_presets.size()):
		cfg.set_value("p%d" % i, "name", str(saved_presets[i].get("name", "Preset")))
		cfg.set_value("p%d" % i, "code", str(saved_presets[i].get("code", "")))
	cfg.save(SAVED_PRESETS_PATH)
	saved_presets_changed.emit()


func add_saved_preset(preset_name: String, p: CrosshairProfile) -> void:
	if p == null:
		return
	var n := preset_name.strip_edges()
	if n.is_empty():
		n = p.name if not p.name.is_empty() else "Saved"
	for i in range(saved_presets.size()):
		if str(saved_presets[i].get("name", "")) == n:
			saved_presets[i] = {"name": n, "code": p.export_code()}
			save_saved_presets_to_disk()
			return
	saved_presets.append({"name": n, "code": p.export_code()})
	save_saved_presets_to_disk()


func remove_saved_preset(index: int) -> void:
	if index < 0 or index >= saved_presets.size():
		return
	saved_presets.remove_at(index)
	save_saved_presets_to_disk()


func get_saved_profile(index: int) -> CrosshairProfile:
	if index < 0 or index >= saved_presets.size():
		return null
	var code := str(saved_presets[index].get("code", ""))
	var p := CrosshairProfile.import_code(code)
	if p:
		p.name = str(saved_presets[index].get("name", p.name))
	return p
