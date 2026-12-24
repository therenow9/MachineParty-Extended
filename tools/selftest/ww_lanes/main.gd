extends Node

# Dev-only and windowed, beside a run_playtest launch of EscalatorPit on Extended (--extra tools/selftest/ww_lanes).
# Shoots Wrong Way's arena as the build makes it: every seat is held jogging where it is, and the shots are the game's
# own camera at its swing's middle and its widest, a close-up, and the handrails' ends. Each of the first two also
# counts the body points that a divider hides from the camera, behind glass or solid.
#   WW_TAKE=<seconds>   no shots: the bots play on under the game's camera, for a --record run; result.txt has the
#                       frame everyone starts at
# 7 bots film the eight strips, 3 the game's own four escalators.
# Shots and result.txt go to %TEMP%/machine-party-tests/ww_lanes/. The run quits itself.

const ROOT_SCRIPT := "escalator_pit.gd"
const PLAYER_SCRIPT := "escalator_pit_player.gd"
const DIVIDERS := "MP8V_Dividers"
# How long the camera's swing is sampled for its two angles; every seat is still climbing by then.
const SWING_S := 7.0
const BODY := ["head", "spine", "hips", "pelvis", "thigh", "shin", "foot"]

var _dir := ""
var _out: FileAccess
var _root: Node3D
var _players: Array = []
var _started := false
var _pins := {}
var _take := 0.0
var _bones: Array[int] = []


func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()
	print("[ww_lanes] ", msg)


func _mod_ready(_loader) -> void:
	# After the players' own scripts, which move them and blend their run every frame.
	process_priority = 1000
	process_physics_priority = 1000
	_take = float(OS.get_environment("WW_TAKE"))
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/ww_lanes")
	DirAccess.make_dir_recursive_absolute(_dir)
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var s = node.get_script()
	if s == null:
		return
	var path := String(s.resource_path)
	if path.ends_with(PLAYER_SCRIPT):
		_players.append(node)
	elif path.ends_with(ROOT_SCRIPT):
		_root = node


func _process(_delta: float) -> void:
	_players = _players.filter(func(p): return is_instance_valid(p))
	_hold()
	if not _started and is_instance_valid(_root) and _players.any(func(p): return p.active):
		_started = true
		_run()


func _physics_process(_delta: float) -> void:
	_hold()


# A real pad always runs at blend 1.5; the bots write their own.
func _hold() -> void:
	for p in _pins:
		if is_instance_valid(p) and p.active:
			p.path_follow_3d.progress_ratio = _pins[p]
			p.character_animation_tree.set("parameters/run_blend/blend_amount", 1.5)


func _run() -> void:
	var holder := _root.get_node_or_null(DIVIDERS)
	say("%d seats, %d dividers" % [_players.size(), holder.get_child_count() - 1 if holder != null else 0])
	if _take > 0.0:
		say("TAKE starts at frame %d" % Engine.get_process_frames())
		var left := _take
		while left > 0.0 and is_instance_valid(_root) and _root.is_inside_tree():
			await get_tree().process_frame
			left -= get_process_delta_time()
	else:
		await _shoot(holder)
	say("DONE at frame %d" % Engine.get_process_frames())
	get_tree().quit()


func _shoot(holder: Node) -> void:
	var game_cam := get_viewport().get_camera_3d()
	var angles := {"mid": game_cam.global_transform, "side": game_cam.global_transform}
	var left := SWING_S
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		var t := game_cam.global_transform
		if absf(t.origin.x) < absf(angles["mid"].origin.x):
			angles["mid"] = t
		if absf(t.origin.x) > absf(angles["side"].origin.x):
			angles["side"] = t
	for p in _players:
		_pins[p] = p.path_follow_3d.progress_ratio
	say("still in: %d of %d" % [_players.filter(func(p): return p.active).size(), _players.size()])

	angles["detail"] = Transform3D(Basis(), Vector3(0.0, 8.2, 2.2)).looking_at(Vector3(0.0, 4.2, -7.3), Vector3.UP)
	angles["ends"] = Transform3D(Basis(), Vector3(-5.0, 3.2, 6.0)).looking_at(Vector3(-8.6, -0.3, -1.0), Vector3.UP)
	var cam := Camera3D.new()
	cam.fov = game_cam.fov
	cam.near = game_cam.near
	cam.far = game_cam.far
	cam.attributes = game_cam.attributes
	cam.environment = game_cam.environment
	_root.add_child(cam)
	cam.make_current()
	for a in angles:
		cam.global_transform = angles[a]
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_dir.path_join(a + ".png"))
		if holder != null and a in ["mid", "side"]:
			_visibility(holder, cam.global_position, a)


func _visibility(holder: Node, eye: Vector3, angle: String) -> void:
	var solid := {}
	var glass := {}
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m: Material = mi.mesh.surface_get_material(0)
		var clear: bool = m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		(glass if clear else solid)[mi] = mi.mesh.generate_triangle_mesh()
	var hidden := 0
	var behind := 0
	var total := 0
	for p in _players:
		for at in _body_points(p):
			total += 1
			if _hits(solid, eye, at):
				hidden += 1
			elif _hits(glass, eye, at):
				behind += 1
	say("visibility %s: %d of %d body points hidden, %d more behind glass" % [angle, hidden, total, behind])


func _hits(meshes: Dictionary, from: Vector3, to: Vector3) -> bool:
	for mi in meshes:
		var inv: Transform3D = mi.global_transform.affine_inverse()
		if not meshes[mi].intersect_segment(inv * from, inv * to).is_empty():
			return true
	return false


func _body_points(p) -> Array[Vector3]:
	var sk: Skeleton3D = p.skeleton
	if _bones.is_empty():
		for i in sk.get_bone_count():
			var bone := sk.get_bone_name(i).to_lower()
			if not bone.contains("ik") and BODY.any(func(key): return bone.begins_with(key)):
				_bones.append(i)
	var out: Array[Vector3] = []
	for i in _bones:
		out.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	return out
