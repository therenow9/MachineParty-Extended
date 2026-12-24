extends Node

# Dev-only and windowed, beside a run_playtest launch of ForkliftCertified on Extended (--extra tools/selftest/fk_bays).
# Shoots the first round's yard: the game's own camera as the round starts, 7 s in and 14 s in, then, with the game
# paused, close-ups of a side bay, a corner bay and the far middle bay, and the whole floor from above.
#   FK_TAG=<name>   the folder the shots go in
# 7 bots film the eight bays, 3 the game's own four.
# Shots and result.txt go to %TEMP%/machine-party-tests/fk_bays/<tag>/. The run quits itself.

const ROOT_SCRIPT := "forklift_certified.gd"
const TIMES := {"start": 0.3, "mid": 7.0, "late": 14.0}

var _dir := ""
var _out: FileAccess
var _root: Node
var _started := false


func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()
	print("[fk_bays] ", msg)


func _mod_ready(_loader) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tag := OS.get_environment("FK_TAG")
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/fk_bays").path_join(tag if tag.is_valid_filename() else "shots")
	DirAccess.make_dir_recursive_absolute(_dir)
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var s = node.get_script()
	if s != null and String(s.resource_path).ends_with(ROOT_SCRIPT):
		_root = node


func _process(_delta: float) -> void:
	if not _started and is_instance_valid(_root) and _root.round_timer != null and not _root.round_timer.is_stopped():
		_started = true
		_run()


func _run() -> void:
	var areas: Array = _root.delivery_area_parent.get_children()
	say("%d bays, %d players" % [areas.size(), _root.active_players.size()])
	var game_cam := get_viewport().get_camera_3d()
	for area in areas:
		var panel: Node3D = area.display_background_mesh_instance
		say("%s: counter at %s, on screen %s" % [area.name, panel.global_position, game_cam.unproject_position(panel.global_position)])
	_crate_odds(areas)
	var at := 0.0
	var covered := []
	for area in areas:
		var c: Vector3 = area.display_background_mesh_instance.global_position
		for crate in _root.crate_manager.item_parent_node.get_children():
			if Rect2(c.x - 2.3, c.z - 1.4, 4.6, 2.8).grow(1.5).has_point(Vector2(crate.global_position.x, crate.global_position.z)):
				covered.append(area.name)
	say("this start: crates over the counters of %s" % [covered])
	for shot in TIMES:
		while at < TIMES[shot]:
			await get_tree().process_frame
			at += get_process_delta_time()
		await _save(shot)

	get_tree().paused = true
	var cam := Camera3D.new()
	cam.fov = game_cam.fov
	cam.near = game_cam.near
	cam.far = game_cam.far
	cam.attributes = game_cam.attributes
	cam.environment = game_cam.environment
	_root.add_child(cam)
	cam.make_current()
	# The bays by place: the west end of the middle row, the far-west corner, the middle of the far row.
	var by_x := areas.duplicate()
	by_x.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	var west := by_x.slice(0, 3 if areas.size() > 4 else 2)
	west.sort_custom(func(a, b): return a.global_position.z < b.global_position.z)
	var views := {"corner": west[0]}
	if areas.size() > 4:
		views["side"] = west[1]
		var middle := by_x.slice(3, 5)
		middle.sort_custom(func(a, b): return a.global_position.z < b.global_position.z)
		views["farmid"] = middle[0]
	for v in views:
		var aim: Vector3 = views[v].global_position
		cam.global_transform = Transform3D(Basis(), aim + Vector3(0.0, 27.0, 27.0)).looking_at(aim, Vector3.UP)
		await _save(v)
	cam.global_transform = Transform3D(Basis(), Vector3(0.0, 112.0, 0.0)).looking_at(Vector3(0.0, 0.0, -0.01), Vector3.FORWARD)
	await _save("above")
	say("DONE")
	get_tree().quit()


# How often a start leaves a crate over a counter: the round's own sampler and region, drawn 1000 times.
func _crate_odds(areas: Array) -> void:
	var cm = _root.crate_manager
	var region: Rect2 = cm.mp8_spawn_region
	if not region.has_area():
		return
	var origin := Vector2(cm.item_spawn_position_node.global_position.x, cm.item_spawn_position_node.global_position.z)
	var lo := region.position - origin
	var hi := region.end - origin
	var polygon: PackedVector2Array = [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
	var hits := {}
	var any := 0
	var mean_z := 0.0
	var drawn := 0
	for n in 1000:
		var points: PackedVector2Array = PoissonDiscSampling.generate_points_for_polygon(polygon, cm.spawn_radius, 20, (lo + hi) * 0.5)
		if points.size() < 10:
			continue
		drawn += 1
		var hit := false
		for area in areas:
			var c: Vector3 = area.display_background_mesh_instance.global_position
			# The panel, 4.6 x 2.8, grown by half a crate.
			var panel := Rect2(c.x - 2.3, c.z - 1.4, 4.6, 2.8).grow(1.5)
			for i in 10:
				if panel.has_point(points[i] + origin):
					hits[area.name] = hits.get(area.name, 0) + 1
					hit = true
					break
		any += 1 if hit else 0
		for i in 10:
			mean_z += (points[i].y + origin.y) / 10.0
	say("crate region %s; %d of %d starts leave a crate over a counter %s; the pile's middle at z %.1f" % [region, any, drawn, hits, mean_z / maxf(drawn, 1.0)])


func _save(shot: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(shot + ".png"))
