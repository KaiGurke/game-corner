extends Node
## Autoload singleton. Local-only outlines on remote player models.
## Enemy vs teammate use the same outline shader with different colours.

const SHADER_PATH = "res://assets/shaders/enemy_outline.gdshader"
const FADE_SPEED = 4.0

var enemy_enabled: bool = true
var teammate_enabled: bool = false
var force_self_test: bool = false
var enemy_color: Color = Color(1.0, 0.92, 0.15, 1.0)
var teammate_color: Color = Color(0.2, 0.95, 1.0, 1.0)
var _shader: Shader = null
## peer_id -> { intensity, target, mats, player, height_min, height_max, is_teammate }
var _tracked: Dictionary = {}


func _ready() -> void:
	if ResourceLoader.exists(SHADER_PATH):
		_shader = load(SHADER_PATH) as Shader
	set_process(true)


func configure(on: bool, color_name: String, custom: Color = Color.WHITE) -> void:
	enemy_enabled = on
	enemy_color = resolve_color(color_name, custom, Color(1.0, 0.92, 0.15, 1.0))
	_refresh_colors()


func configure_full(
	enemy_on: bool,
	enemy_name: String,
	enemy_custom: Color,
	team_on: bool,
	team_name: String,
	team_custom: Color
) -> void:
	enemy_enabled = enemy_on
	teammate_enabled = team_on
	enemy_color = resolve_color(enemy_name, enemy_custom, Color(1.0, 0.92, 0.15, 1.0))
	teammate_color = resolve_color(team_name, team_custom, Color(0.2, 0.95, 1.0, 1.0))
	_refresh_colors()


func _refresh_colors() -> void:
	for pid in _tracked.keys():
		var entry: Dictionary = _tracked[pid]
		var col: Color = teammate_color if bool(entry.get("is_teammate", false)) else enemy_color
		for m in entry.get("mats", []):
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("outline_color", col)


static func resolve_color(color_name: String, custom: Color, fallback: Color) -> Color:
	match color_name.to_lower():
		"purple":
			return Color(0.75, 0.25, 1.0, 1.0)
		"red":
			return Color(1.0, 0.15, 0.12, 1.0)
		"yellow":
			return Color(1.0, 0.92, 0.15, 1.0)
		"cyan":
			return Color(0.2, 0.95, 1.0, 1.0)
		"green":
			return Color(0.15, 1.0, 0.35, 1.0)
		"custom":
			return custom
		_:
			return fallback


static func color_from_name(color_name: String) -> Color:
	return resolve_color(color_name, Color.WHITE, Color(1.0, 0.92, 0.15, 1.0))


func _process(delta: float) -> void:
	var local_player: Node = _find_local_player()
	if local_player == null:
		return
	if not ("is_local_player" in local_player and local_player.is_local_player):
		return

	var alive_ids: Dictionary = {}
	for node in get_tree().get_nodes_in_group("player"):
		if node == null or not is_instance_valid(node):
			continue
		var is_local: bool = ("is_local_player" in node) and bool(node.get("is_local_player"))
		if is_local and not force_self_test:
			continue
		if "is_dead" in node and node.is_dead:
			continue
		var pid: int = _peer_id_of(node)
		alive_ids[pid] = true
		var is_team: bool = _is_teammate(local_player, node)
		_ensure_tracked(node, pid, is_team)
		var entry: Dictionary = _tracked[pid]
		entry["is_teammate"] = is_team
		var want: bool = false
		if force_self_test and is_local:
			want = true
		elif is_team:
			want = teammate_enabled
		else:
			want = enemy_enabled
		entry["target"] = 1.0 if want else 0.0
		_update_entry(entry, delta)

	for pid in _tracked.keys():
		if alive_ids.has(pid):
			continue
		var entry2: Dictionary = _tracked[pid]
		entry2["target"] = 0.0
		_update_entry(entry2, delta)
		if float(entry2.get("intensity", 0.0)) <= 0.01:
			_clear_mats(entry2)
			_tracked.erase(pid)


func _is_teammate(local_player: Node, other: Node) -> bool:
	if local_player == null or other == null:
		return false
	if local_player == other:
		return false
	var a: int = -1
	var b: int = -1
	if "team_id" in local_player:
		a = int(local_player.get("team_id"))
	elif "team" in local_player:
		a = int(local_player.get("team"))
	if "team_id" in other:
		b = int(other.get("team_id"))
	elif "team" in other:
		b = int(other.get("team"))
	if a < 0 or b < 0:
		return false
	return a == b


func _find_local_player() -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if node and "is_local_player" in node and node.is_local_player:
			return node
	return null


func _peer_id_of(node: Node) -> int:
	if node.has_method("get_multiplayer_authority"):
		return int(node.get_multiplayer_authority())
	return node.get_instance_id()


func _ensure_tracked(player: Node, pid: int, is_team: bool) -> void:
	if _tracked.has(pid):
		var e: Dictionary = _tracked[pid]
		if e.get("player") != player or not _mats_valid(e):
			_clear_mats(e)
			e["player"] = player
			e["is_teammate"] = is_team
			var mats2: Array = _build_outline_mats(player, is_team)
			e["mats"] = mats2
			if mats2.size() > 0 and mats2[0] is ShaderMaterial and (mats2[0] as ShaderMaterial).has_meta("height_span"):
				var sp: float = float((mats2[0] as ShaderMaterial).get_meta("height_span"))
				e["height_min"] = 0.0
				e["height_max"] = sp
			_tracked[pid] = e
		return
	var mats: Array = _build_outline_mats(player, is_team)
	var span: float = 2.0
	if mats.size() > 0 and mats[0] is ShaderMaterial and (mats[0] as ShaderMaterial).has_meta("height_span"):
		span = float((mats[0] as ShaderMaterial).get_meta("height_span"))
	_tracked[pid] = {
		"player": player,
		"intensity": 0.0,
		"target": 0.0,
		"mats": mats,
		"height_min": 0.0,
		"height_max": span,
		"is_teammate": is_team,
	}


func _mats_valid(entry: Dictionary) -> bool:
	var mats: Array = entry.get("mats", [])
	if mats.is_empty():
		return false
	for m in mats:
		if m == null or not is_instance_valid(m):
			return false
	return true


func _build_outline_mats(player: Node, is_team: bool) -> Array:
	var out: Array = []
	if _shader == null:
		if ResourceLoader.exists(SHADER_PATH):
			_shader = load(SHADER_PATH) as Shader
		if _shader == null:
			return out
	var model: Node = player.get_node_or_null("ModelRoot") as Node
	if model == null:
		return out
	if model.has_signal("model_changed") and not player.has_meta("_enemy_highlight_connected"):
		model.model_changed.connect(func(_id: String) -> void:
			_on_player_model_changed(_id, player)
		)
		player.set_meta("_enemy_highlight_connected", true)
	var meshes: Array = []
	_collect_meshes(model, meshes)
	var height_min: float = 0.0
	var height_max: float = 2.0
	var have_aabb: bool = false
	var combined: AABB = AABB()
	for mesh_i in meshes:
		if mesh_i == null or not is_instance_valid(mesh_i) or mesh_i.mesh == null:
			continue
		var local_aabb: AABB = mesh_i.get_aabb()
		var xf: Transform3D = mesh_i.global_transform if mesh_i.is_inside_tree() else mesh_i.transform
		var worldish: AABB = xf * local_aabb
		if not have_aabb:
			combined = worldish
			have_aabb = true
		else:
			combined = combined.merge(worldish)
	if have_aabb:
		height_min = combined.position.y
		height_max = combined.position.y + maxf(combined.size.y, 0.1)
	var col: Color = teammate_color if is_team else enemy_color
	for mesh_i in meshes:
		if mesh_i == null or not is_instance_valid(mesh_i):
			continue
		if mesh_i.mesh == null:
			continue
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("outline_color", col)
		mat.set_shader_parameter("outline_width", 0.012)
		mat.set_shader_parameter("intensity", 0.0)
		mat.set_shader_parameter("rim_power", 3.0)
		mat.set_shader_parameter("rim_feather", 0.55)
		mat.set_shader_parameter("feet_cut", 0.08)
		mat.set_shader_parameter("feet_full", 0.4)
		mat.set_shader_parameter("height_min", height_min)
		mat.set_shader_parameter("height_max", height_max)
		mesh_i.material_overlay = mat
		out.append(mat)
	if out.size() > 0 and out[0] is ShaderMaterial:
		(out[0] as ShaderMaterial).set_meta("height_span", height_max - height_min)
	return out


func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _update_entry(entry: Dictionary, delta: float) -> void:
	var cur: float = float(entry.get("intensity", 0.0))
	var target: float = float(entry.get("target", 0.0))
	cur = move_toward(cur, target, delta * FADE_SPEED)
	entry["intensity"] = cur
	var h_min: float = float(entry.get("height_min", 0.0))
	var h_max: float = float(entry.get("height_max", 2.0))
	var player = entry.get("player")
	if player != null and is_instance_valid(player):
		var model: Node = player.get_node_or_null("ModelRoot")
		if model is Node3D and model.is_inside_tree():
			var span: float = maxf(h_max - h_min, 0.1)
			var base_y: float = (model as Node3D).global_position.y
			h_min = base_y
			h_max = base_y + span
	var col: Color = teammate_color if bool(entry.get("is_teammate", false)) else enemy_color
	for m in entry.get("mats", []):
		if m is ShaderMaterial:
			var sm: ShaderMaterial = m as ShaderMaterial
			sm.set_shader_parameter("intensity", cur)
			sm.set_shader_parameter("outline_color", col)
			sm.set_shader_parameter("height_min", h_min)
			sm.set_shader_parameter("height_max", h_max)


func _clear_mats(entry: Dictionary) -> void:
	var player = entry.get("player")
	if player and is_instance_valid(player):
		var model: Node = player.get_node_or_null("ModelRoot") as Node
		if model:
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var mesh_i: MeshInstance3D = mi as MeshInstance3D
				if mesh_i and mesh_i.material_overlay is ShaderMaterial:
					mesh_i.material_overlay = null
	entry["mats"] = []


func toggle_self_test() -> bool:
	force_self_test = not force_self_test
	return force_self_test


func _on_player_model_changed(_model_id: String, player: Node = null) -> void:
	if player == null or not is_instance_valid(player):
		return
	var pid: int = _peer_id_of(player)
	if not _tracked.has(pid):
		return
	var entry: Dictionary = _tracked[pid]
	var is_team: bool = bool(entry.get("is_teammate", false))
	_clear_mats(entry)
	entry["player"] = player
	entry["mats"] = _build_outline_mats(player, is_team)
	var cur: float = float(entry.get("intensity", 0.0))
	var col: Color = teammate_color if is_team else enemy_color
	for m in entry.get("mats", []):
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("intensity", cur)
			(m as ShaderMaterial).set_shader_parameter("outline_color", col)
	_tracked[pid] = entry
