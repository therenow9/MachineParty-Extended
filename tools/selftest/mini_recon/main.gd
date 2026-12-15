extends Node

# Dev-only and windowed, beside a run_playtest launch (--auto 1), on the game or on Extended:
#   MINI_RECON=duck     Duck Hunt: at RoleReveal, PlayerMarker, Countdown and Play of the first two rounds, each
#                       hunter's camera rendered at 1920x1080 as it is and at the scope's tightest zoom, the window
#                       shot, and per duck: on screen or not, its height in pixels, a ray from the camera to its chest
#                       and head (what it hits first), its active flag, and the hunter's can_aim. With DUCK_SWEEP=1,
#                       at the first Countdown only, the game paused: from the hunter's spot at x -2, 0 and 2, the tightest zoom
#                       aimed at the duck row, then one duck walked along the row in flat magenta (its own
#                       clothes would vanish against the dark walls), its visible pixels counted, then the
#                       same behind each of the game's 3 spawns (with the ground there and the first wall
#                       back); then it quits.
#   MINI_RECON=smoke    Smoke Break: every tag gets a 7-letter name; at PlayerMarker, with the tags up, the game is
#                       paused and each layout of SB_LAYOUT (comma list of built, even, even_wide; default built;
#                       the others on Extended at 5-8 only) is laid out in turn: the window shot, each tag's screen
#                       rect and every overlap, the bone clearance between seats (idle, each cough, each finish look,
#                       the seat's death; the closest any two seats' joints come), where the revolver points at
#                       each seat's angle (the miss at its chest, per axis), a shot mid-cough, each tag
#                       option of SB_TAGS (stagger: every other tag one line up; small: tags at 80%) and a
#                       top-down survey.
# MINI_TAG names the folder. Shots and result.txt go to %TEMP%/machine-party-tests/mini_recon/<mode>_<tag>/.

const DUCK_SCRIPT := "minigames/duck_hunt/scripts/duck_hunt.gd"
const SMOKE_SCRIPT := "minigames/smoke_break/scripts/smoke_break.gd"
const LONG_NAMES := ["MAXWELL", "BEATRIX", "CHARLIE", "DOMINIC", "GABRIEL", "HARRIET", "MALCOLM", "WINSTON"]
const RENDER_SIZE := Vector2i(1920, 1080)
const SKELETON := "Visuals/main character2/Armature/Skeleton3D"
const BONE_WORDS := ["foot", "toe", "hand", "head", "arm", "leg", "shin", "calf", "thigh", "knee", "elbow", "neck", "spine", "hips", "pelvis"]
const ANIMS := ["sitting_idle", "coughing1", "coughing2", "coughing3", "finish_look_left", "finish_look_right"]
const SAMPLES := 7

# The bench line the per-count seat tables are laid along (the even layouts start from it; "built" reads the
# live seats), and the order its seats run in along the bench, left to the bottom end.
const BUILT := [
	[Vector2(2.39, 2.70), 0.0], [Vector2(1.55, 3.42), -30.0], [Vector2(-0.63, 3.55), -60.0],
	[Vector2(3.35, -1.02), 30.0], [Vector2(-2.02, 3.57), -60.0], [Vector2(2.95, 1.69), 15.0],
	[Vector2(0.46, 3.48), -52.5], [Vector2(3.15, 0.41), 22.5],
]
const ARC_ORDER := [4, 2, 6, 1, 0, 5, 7, 3]
const WIDE := 0.4
# The hunter's spot (online and couch alike): x 0 with one hunter, -2 and 2 with two
const HUNTER_Y := 19.629
const HUNTER_Z := -21.0
const SWEEP_SIZE := Vector2i(320, 180)

var _mode := ""
var _dir := ""
var _out: FileAccess
var _mg: Node = null
var _last_state := ""
var _busy := false
var _plays := 0

func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()
	print("[mini_recon] " + msg)

func _mod_ready(_loader) -> void:
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mode = OS.get_environment("MINI_RECON")
	var tag := OS.get_environment("MINI_TAG")
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/mini_recon").path_join(_mode + ("_" + tag if tag != "" else ""))
	DirAccess.make_dir_recursive_absolute(_dir)
	get_tree().node_added.connect(_on_node_added)
	say("mini_recon %s %s layouts %s" % [_mode, tag, OS.get_environment("SB_LAYOUT")])

func _on_node_added(node: Node) -> void:
	var s = node.get_script()
	if s == null:
		return
	var path: String = s.resource_path
	if (_mode == "duck" and path.ends_with(DUCK_SCRIPT)) or (_mode == "smoke" and path.ends_with(SMOKE_SCRIPT)):
		_mg = node
		_last_state = ""
		say("minigame %s, %d presences, extended methods %s" % [node.name, PlayerManager.player_presences.size(), node.has_method("_mp8_setup_seats") or node.has_method("_mp8_setup_countdown")])

func _process(_delta: float) -> void:
	if _busy or not is_instance_valid(_mg) or not _mg.is_inside_tree() or not ("state_machine" in _mg) or _mg.state_machine == null:
		return
	var st: String = _mg.state_machine.current_state.name
	if st == _last_state:
		return
	_last_state = st
	say("state %s at %.1f s" % [st, Time.get_ticks_msec() / 1000.0])
	if _mode == "duck" and st in ["RoleReveal", "PlayerMarker", "Countdown", "Play"]:
		_busy = true
		_duck_phase.call_deferred(st)
	elif _mode == "smoke" and st == "PlayerMarker":
		_busy = true
		_smoke.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _window_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(name + ".png"))
	say("shot %s" % name)

# A camera's view drawn into its own 1920x1080 viewport on the same world: the online hunter's full screen.
func _render(cam: Camera3D, mask: int, fov: float, name: String, measure: Callable = Callable()) -> void:
	var vp := SubViewport.new()
	vp.size = RENDER_SIZE
	vp.world_3d = cam.get_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Camera3D.new()
	c.cull_mask = mask
	c.fov = fov
	c.near = cam.near
	c.far = cam.far
	c.environment = cam.environment
	c.attributes = cam.attributes
	add_child(vp)
	vp.add_child(c)
	c.global_transform = cam.global_transform
	c.current = true
	for i in 3:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(_dir.path_join(name + ".png"))
	if measure.is_valid():
		measure.call(c)
	say("render %s fov %.1f" % [name, fov])
	vp.queue_free()

# ---------------- Duck Hunt ----------------

func _duck_phase(st: String) -> void:
	var round_no: int = _plays + 1
	await _wait({"RoleReveal": 2.0, "PlayerMarker": 1.5, "Countdown": 0.5, "Play": 1.0}[st])
	if not is_instance_valid(_mg):
		_busy = false
		return
	var tag := "r%d_%s" % [round_no, st.to_lower()]
	if OS.get_environment("DUCK_SWEEP") == "1":
		if st == "Countdown" and round_no == 1:
			await _duck_sweep()
			say("DONE")
			get_tree().quit()
		_busy = false
		return
	var hunters: Array = []
	if "hunter_players" in _mg and not _mg.hunter_players.is_empty():
		hunters = _mg.hunter_players.duplicate()
	elif is_instance_valid(_mg.hunter_player):
		hunters = [_mg.hunter_player]
	var ducks: Array = []
	for d in _mg.duck_player_spawn_parent.get_children():
		if d is Node3D:
			ducks.append(d)
	ducks.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	say("%s: %d hunters, %d ducks at x %s" % [tag, hunters.size(), ducks.size(), str(ducks.map(func(d): return snappedf(d.global_position.x, 0.01)))])
	await _window_shot(tag + "_window")
	for hi in hunters.size():
		var h = hunters[hi]
		if not is_instance_valid(h):
			continue
		var cam: Camera3D = h.camera
		var mask: int = h.local_camera.cull_mask if GameManager.local_game else cam.cull_mask
		say("%s hunter %d %s: can_aim %s, camera at %s looking %s, fov %.1f, zoom index %d" % [tag, hi, h.player_presence.network_name, h.can_aim, cam.global_position, -cam.global_transform.basis.z, cam.fov, h.zoom_fov_index])
		if GameManager.local_game and h.local_viewport != null:
			# The couch hunter's own half of the window: its SubViewport, as drawn
			var lv: SubViewport = h.local_viewport
			var lc: Camera3D = h.local_camera
			lv.get_texture().get_image().save_png(_dir.path_join("%s_h%d_local.png" % [tag, hi]))
			say("%s hunter %d local viewport %s, camera current %s at %s, fov %.1f" % [tag, hi, lv.size, lc.current, lc.global_position, lc.fov])
			_duck_metrics(lc, ducks, "%s h%d local" % [tag, hi], Vector2(lv.size))
		var tight: float = (h.zoom_fovs as Array).min()
		await _render(cam, mask, cam.fov, "%s_h%d_view" % [tag, hi], func(c): _duck_metrics(c, ducks, "%s h%d view" % [tag, hi]))
		await _render(cam, mask, tight, "%s_h%d_scope" % [tag, hi], func(c): _duck_metrics(c, ducks, "%s h%d scope" % [tag, hi]))
	if st == "Play":
		_plays += 1
		if _plays >= 2:
			say("DONE")
			get_tree().quit()
	_busy = false

func _duck_metrics(c: Camera3D, ducks: Array, tag: String, size: Vector2 = Vector2(RENDER_SIZE)) -> void:
	var space := c.get_world_3d().direct_space_state
	for d in ducks:
		var feet: Vector3 = d.global_position
		var parts := PackedStringArray()
		var body := _duck_body(d)
		for h in [["middle", body.x], ["head", body.y - 0.4]]:
			var p: Vector3 = feet + Vector3(0, h[1], 0)
			var q := PhysicsRayQueryParameters3D.create(c.global_position, p)
			var hit := space.intersect_ray(q)
			var what := "clear"
			if not hit.is_empty():
				var col: Object = hit["collider"]
				var mine: bool = col is Node and (col == d or d.is_ancestor_of(col))
				what = "duck" if mine else "%s at %.1f m of %.1f" % [(col as Node).name if col is Node else str(col), c.global_position.distance_to(hit["position"]), c.global_position.distance_to(p)]
			parts.append("%s %s" % [h[0], what])
		var on := not c.is_position_behind(feet) and Rect2(Vector2.ZERO, size).has_point(c.unproject_position(feet + Vector3(0, body.x, 0)))
		var px: float = c.unproject_position(feet).distance_to(c.unproject_position(feet + Vector3(0, body.y, 0)))
		say("  %s duck %s x %.2f: on screen %s at %s, %.1f px tall, active %s, %s" % [tag, d.player_presence.network_name if d.player_presence != null else "?", feet.x, on, c.unproject_position(feet + Vector3(0, body.x, 0)).round(), px, d.active, ", ".join(parts)])

# The duck's body from its standing capsule: [middle, top] above its feet (the duck is far taller than 2 m).
func _duck_body(d: Node) -> Vector2:
	var cs: CollisionShape3D = d.get_node_or_null("StandingCollision")
	if cs == null or not (cs.shape is CapsuleShape3D):
		return Vector2(1.0, 2.0)
	return Vector2(cs.position.y, cs.position.y + (cs.shape as CapsuleShape3D).height / 2.0)

func _ducks() -> Array:
	var ducks: Array = []
	for d in _mg.duck_player_spawn_parent.get_children():
		if d is Node3D:
			ducks.append(d)
	ducks.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	return ducks

func _sweep_cam(vp: SubViewport, mask: int, from: Vector3, at: Vector3, fov: float) -> Camera3D:
	for c in vp.get_children():
		c.free()
	var c := Camera3D.new()
	c.cull_mask = mask
	c.fov = fov
	c.far = 400.0
	vp.add_child(c)
	c.look_at_from_position(from, at)
	c.current = true
	return c

func _snap(vp: SubViewport) -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

func _magenta(a: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			if p.r > 0.55 and p.b > 0.55 and p.g < 0.35:
				n += 1
	return n

func _duck_sweep() -> void:
	# Paused, or the countdown ends mid-sweep and the walker's own physics and input move it between samples
	get_tree().paused = true
	var ducks := _ducks()
	var h = _mg.hunter_players[0] if ("hunter_players" in _mg and not _mg.hunter_players.is_empty()) else _mg.hunter_player
	var mask: int = h.local_camera.cull_mask if GameManager.local_game else h.camera.cull_mask
	var tight: float = (h.zoom_fovs as Array).min()
	var y0: float = ducks[0].global_position.y
	var z0: float = ducks[0].global_position.z
	var body := _duck_body(ducks[0])
	var mid: float = body.x
	say("sweep: %d ducks at x %s, feet y %.2f z %.2f, body middle %.2f top %.2f, tightest zoom fov %.1f" % [ducks.size(), str(ducks.map(func(d): return snappedf(d.global_position.x, 0.01))), y0, z0, body.x, body.y, tight])
	var vp := SubViewport.new()
	vp.size = RENDER_SIZE
	vp.world_3d = h.camera.get_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# What a hunter sees zoomed in on the row before Play, from each spot
	for vx in [-2.0, 0.0, 2.0]:
		var c := _sweep_cam(vp, mask, Vector3(vx, HUNTER_Y, HUNTER_Z), Vector3(0.0, y0 + mid, z0), tight)
		(await _snap(vp)).save_png(_dir.path_join("aim_x%d.png" % int(vx)))
		for d in ducks:
			say("aim x %d: duck at x %.2f on screen at %s" % [int(vx), d.global_position.x, c.unproject_position(d.global_position + Vector3(0, mid, 0)).round()])
	# One duck along the row, alone: its visible pixels from each spot, at the tightest zoom
	vp.size = SWEEP_SIZE
	var keep: Vector3 = ducks[0].global_position
	for d in ducks:
		d.visible = false
	var walker: Node3D = ducks[0]
	# Flat magenta, no shadow, its name tag hidden (tags draw through walls)
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.albedo_color = Color(1, 0, 1)
	flat.set("disable_fog", true)
	var casters := []
	for g in walker.find_children("*", "GeometryInstance3D", true, false):
		casters.append([g, g.cast_shadow, g.material_override, g.visible])
		if g is MeshInstance3D:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.material_override = flat
		else:
			g.visible = false
	var lines := PackedStringArray()
	for vx in [-2.0, 0.0, 2.0]:
		var row := PackedStringArray()
		walker.visible = true
		for k in 57:
			var x: float = -7.0 + 0.25 * k
			walker.global_position = Vector3(x, y0, z0)
			_sweep_cam(vp, mask, Vector3(vx, HUNTER_Y, HUNTER_Z), Vector3(x, y0 + mid, z0), tight)
			row.append("%.2f:%d" % [x, _magenta(await _snap(vp))])
		say("sweep from x %d (visible px of one duck, %s render): %s" % [int(vx), SWEEP_SIZE, " ".join(row)])
	# Behind each of the game's 3 spawns (away from the hunter): the ground under the spot, the first thing
	# a ray from the front spawn's chest hits going back, and the duck's visible pixels from each spot
	var space := walker.get_world_3d().direct_space_state
	var excl: Array[RID] = []
	for d in ducks:
		var cos: Array = d.find_children("*", "CollisionObject3D", true, false)
		cos.append(d)
		for co in cos:
			if co is CollisionObject3D:
				excl.append((co as CollisionObject3D).get_rid())
	for sx in [-5.0, 0.0, 5.0]:
		var back := PhysicsRayQueryParameters3D.create(Vector3(sx, y0 + mid, z0), Vector3(sx, y0 + mid, z0 + 40.0))
		back.exclude = excl
		var bh := space.intersect_ray(back)
		say("behind x %.0f: first hit going back %s" % [sx, "none in 40 m" if bh.is_empty() else "%s at %.1f m" % [(bh["collider"] as Node).name if bh["collider"] is Node else "?", bh["position"].z - z0]])
		for vx in [-2.0, 0.0, 2.0]:
			var row := PackedStringArray()
			for k in 9:
				var dz: float = 1.5 * k
				var down := PhysicsRayQueryParameters3D.create(Vector3(sx, y0 + 10.0, z0 + dz), Vector3(sx, y0 - 10.0, z0 + dz))
				down.exclude = excl
				var g := space.intersect_ray(down)
				var gy: float = y0 if g.is_empty() else g["position"].y
				walker.global_position = Vector3(sx, gy, z0 + dz)
				_sweep_cam(vp, mask, Vector3(vx, HUNTER_Y, HUNTER_Z), Vector3(sx, gy + mid, z0 + dz), tight)
				row.append("%.1f:%d%s" % [dz, _magenta(await _snap(vp)), "" if not g.is_empty() and absf(gy - y0) < 0.3 else "(ground %s)" % ("none" if g.is_empty() else "%.2f" % (gy - y0))])
			say("behind x %.0f from hunter x %d (dz:px): %s" % [sx, int(vx), " ".join(row)])
	# The same duck in the open, for scale: lifted 30 m clear of everything
	walker.global_position = Vector3(0.0, y0 + 30.0, z0)
	_sweep_cam(vp, mask, Vector3(0.0, HUNTER_Y, HUNTER_Z), Vector3(0.0, y0 + 30.0 + mid, z0), tight)
	say("sweep scale: one duck in the open %d px" % _magenta(await _snap(vp)))
	walker.global_position = keep
	for cc in casters:
		cc[0].cast_shadow = cc[1]
		cc[0].material_override = cc[2]
		cc[0].visible = cc[3]
	for d in ducks:
		d.visible = true
	vp.queue_free()

# ---------------- Smoke Break ----------------

# The seats, n of them, evenly along the built seats' line (its ends pushed out `wide` m), each in its slot.
func _even(n: int, wide: float) -> Dictionary:
	var pts: Array = []
	var yaws: Array = []
	for i in ARC_ORDER:
		pts.append(BUILT[i][0])
		yaws.append(BUILT[i][1])
	if wide > 0.0:
		pts[0] = pts[0] + (pts[0] - pts[1]).normalized() * wide
		pts[-1] = pts[-1] + (pts[-1] - pts[-2]).normalized() * wide
	var cum: Array = [0.0]
	for i in range(1, pts.size()):
		cum.append(cum[-1] + (pts[i] - pts[i - 1]).length())
	var slots: Array = ARC_ORDER.filter(func(s): return s < n)
	var out := {}
	for k in slots.size():
		var at: float = cum[-1] * float(k) / float(slots.size() - 1)
		var j := 0
		while j < pts.size() - 2 and cum[j + 1] < at:
			j += 1
		var t: float = (at - cum[j]) / maxf(cum[j + 1] - cum[j], 0.0001)
		out[slots[k]] = [(pts[j] as Vector2).lerp(pts[j + 1], t), lerpf(yaws[j], yaws[j + 1], t)]
	return out

func _layout(name: String) -> void:
	var n: int = _mg.player_spawn_positions.size()
	if name in ["even", "even_wide"] and n > 4 and _mg.has_method("mp8_move_seat_rpc"):
		var want := _even(n, WIDE if name == "even_wide" else 0.0)
		for slot in want:
			var was: Vector3 = _mg.player_spawn_positions[slot].global_position
			_mg.mp8_move_seat_rpc(slot, want[slot][0], want[slot][1])
			var cr = _mg.get("_mp8_crates").get(slot)
			if cr != null and is_instance_valid(cr):
				var moved: Vector3 = _mg.player_spawn_positions[slot].global_position - was
				_mg.mp8_move_crate_rpc(slot, (cr as Node3D).global_position + moved, rad_to_deg((cr as Node3D).global_rotation.y))
		await _wait(0.5)
	say("%s seats %d: %s" % [name, n, _seats()])

func _seats() -> String:
	var parts := PackedStringArray()
	for i in _mg.player_spawn_positions.size():
		var p: Vector3 = _mg.player_spawn_positions[i].global_position
		var aim := ""
		if _mg.has_method("_mp8_aim_for"):
			var a: float = _mg._mp8_aim_for(p)
			aim = " aim %.1f%s" % [a, "" if _mg._mp8_aim_ok(a) else " OUT"]
		parts.append("%d(%.2f,%.2f yaw %.1f%s)" % [i, p.x, p.z, rad_to_deg(_mg.player_spawn_positions[i].global_rotation.y), aim])
	# Nearest neighbour along the line
	var gaps := PackedStringArray()
	var order: Array = range(_mg.player_spawn_positions.size())
	order.sort_custom(func(a, b): return _arc_key(a) < _arc_key(b))
	for k in order.size() - 1:
		gaps.append("%d-%d %.2f" % [order[k], order[k + 1], _mg.player_spawn_positions[order[k]].global_position.distance_to(_mg.player_spawn_positions[order[k + 1]].global_position)])
	return " ".join(parts) + " | along the line: " + ", ".join(gaps)

# Left end first, the bottom end last: the bench runs along z then down x.
func _arc_key(i: int) -> float:
	var p: Vector3 = _mg.player_spawn_positions[i].global_position
	return p.x - p.z

func _players() -> Array:
	var ps: Array = []
	for p in _mg.players_node_parent.get_children():
		if p.get("active_player_seat_index") != null:
			ps.append(p)
	ps.sort_custom(func(a, b): return a.active_player_seat_index < b.active_player_seat_index)
	return ps

func _smoke() -> void:
	await _wait(0.1)
	var ps := _players()
	for i in ps.size():
		ps[i].player_name_label.text = LONG_NAMES[i % LONG_NAMES.size()]
	await _wait(3.1)
	if not is_instance_valid(_mg):
		return
	get_tree().paused = true
	var layouts := OS.get_environment("SB_LAYOUT").split(",", false)
	if layouts.is_empty():
		layouts = PackedStringArray(["built"])
	for lay in layouts:
		say("---- layout %s" % lay)
		await _layout(lay)
		for p in ps:
			p.player_name_label.visible = true
			p.player_name_label.modulate.a = 1.0
			p.player_name_label.outline_modulate.a = 1.0
		_clearance(ps)
		_aim(ps, lay)
		await _window_shot("tags_" + lay)
		_tag_overlap(ps)
		for opt in OS.get_environment("SB_TAGS").split(",", false):
			await _tag_option(ps, lay, opt)
		await _cough_shot(ps, lay)
		await _survey(ps, lay)
	say("DONE")
	get_tree().quit()

# Where the revolver points at each seat's angle, seen from above: the angle and sideways miss at the
# player's chest for each of the yaw node's axes and for the line through the muzzle smoke. The game's
# own seats at 4 players show which axis is the barrel; the miss there is the game's own.
func _aim(ps: Array, lay: String) -> void:
	var t: Node = _mg._mp8_find_trolley()
	if t == null:
		say("aim: no trolley")
		return
	var yp: Node3D = t.revolver_yaw_parent
	var keep: Vector3 = yp.rotation_degrees
	var muzzle: Node3D = t.particles_smoke[0] if t.particles_smoke.size() > 0 else null
	var axes := {"+x": Vector3.RIGHT, "-x": Vector3.LEFT, "+y": Vector3.UP, "-y": Vector3.DOWN, "+z": Vector3.BACK, "-z": Vector3.FORWARD}
	for p in ps:
		var si: int = p.active_player_seat_index
		var rot: Vector3 = t.rot_by_seat_index_array[si]
		yp.rotation_degrees = rot
		var o: Vector3 = yp.global_position
		var sk: Skeleton3D = p.get_node_or_null(SKELETON)
		var target: Vector3 = p.global_position
		if sk != null and sk.find_bone("chest") >= 0:
			target = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("chest")).origin
		var to := Vector2(target.x - o.x, target.z - o.z)
		var dirs := {}
		for k in axes:
			var a3: Vector3 = yp.global_basis * axes[k]
			dirs[k] = Vector2(a3.x, a3.z)
		if muzzle != null:
			dirs["muzzle"] = Vector2(muzzle.global_position.x - o.x, muzzle.global_position.z - o.z)
		var parts := PackedStringArray()
		for k in dirs:
			var a: Vector2 = dirs[k]
			if a.length() < 0.2:
				continue
			var err: float = rad_to_deg(a.angle_to(to))
			parts.append("%s %.1f deg %.2f m" % [k, err, to.length() * sin(deg_to_rad(err))])
		say("aim %s seat %d angle %.1f, chest %.1f m away: %s" % [lay, si, rot.x, to.length(), ", ".join(parts)])
	yp.rotation_degrees = keep

# Every other tag (in screen order) one line up, or all tags at 80%; shot, measured, then put back.
func _tag_option(ps: Array, lay: String, opt: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var order: Array = ps.duplicate()
	order.sort_custom(func(a, b): return cam.unproject_position(a.player_name_label.global_position).x < cam.unproject_position(b.player_name_label.global_position).x)
	var saved := []
	for k in order.size():
		var l: Label3D = order[k].player_name_label
		saved.append([l, l.position, l.pixel_size])
		if opt == "stagger" and k % 2 == 1:
			l.global_position += Vector3.UP * _text_size(l).y * 1.15
		elif opt == "small":
			l.pixel_size *= 0.8
	say("tags %s:" % opt)
	await _window_shot("tags_%s_%s" % [lay, opt])
	_tag_overlap(ps)
	for sv in saved:
		(sv[0] as Label3D).position = sv[1]
		(sv[0] as Label3D).pixel_size = sv[2]

# A tag's text in world metres, from its font (the label's AABB is far larger than the text).
func _text_size(l: Label3D) -> Vector2:
	var f: Font = l.font if l.font != null else ThemeDB.fallback_font
	var sz := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
	sz.y = f.get_height(l.font_size)
	sz += Vector2(l.outline_size, l.outline_size)
	var sc := l.global_transform.basis.get_scale()
	return Vector2(sz.x * l.pixel_size * sc.x, sz.y * l.pixel_size * sc.y)

func _cough_shot(ps: Array, lay: String) -> void:
	for p in ps:
		var ap: AnimationPlayer = p.anim_handler.anim_player
		if ap.has_animation("coughing2"):
			ap.play("coughing2")
			ap.seek(ap.get_animation("coughing2").length * 0.5, true)
	await _window_shot("cough_" + lay)
	for p in ps:
		var ap: AnimationPlayer = p.anim_handler.anim_player
		ap.play("sitting_idle")
		ap.seek(0.0, true)

func _tag_overlap(ps: Array) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var rects := []
	for p in ps:
		var l: Label3D = p.player_name_label
		var ts := _text_size(l)
		var c := l.global_position
		var hw: float = ts.x / 2.0
		var hh: float = ts.y / 2.0
		var right := cam.global_transform.basis.x.normalized()
		var up := cam.global_transform.basis.y.normalized()
		var a := cam.unproject_position(c - right * hw - up * hh)
		var b := cam.unproject_position(c + right * hw + up * hh)
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())
		rects.append(r)
		say("tag seat %d %s visible %s alpha %.2f: screen %s (window %s)" % [p.active_player_seat_index, l.text, l.visible, l.modulate.a, r, get_viewport().get_visible_rect().size])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var ri: Rect2 = rects[i]
			var rj: Rect2 = rects[j]
			if ri.intersects(rj):
				var x := ri.intersection(rj)
				say("TAG OVERLAP seats %d and %d: %.0f x %.0f px (%.0f%% of the smaller)" % [ps[i].active_player_seat_index, ps[j].active_player_seat_index, x.size.x, x.size.y, 100.0 * x.get_area() / minf(ri.get_area(), rj.get_area())])
			elif ri.grow(12).intersects(rj):
				say("tags close, seats %d and %d: under 12 px apart" % [ps[i].active_player_seat_index, ps[j].active_player_seat_index])

# Each seat's chosen joints over idle, the coughs, the finish looks and its own death, in world space.
func _poses(p: Node) -> Dictionary:
	var sk: Skeleton3D = p.get_node_or_null(SKELETON)
	var ap: AnimationPlayer = p.anim_handler.anim_player
	var feet := PackedInt32Array()
	var body := PackedInt32Array()
	for b in sk.get_bone_count():
		var bn := sk.get_bone_name(b).to_lower()
		if bn.contains("foot") or bn.contains("toe"):
			feet.append(b)
		elif BONE_WORDS.any(func(w): return bn.contains(w)):
			body.append(b)
	var anims: Array = ANIMS.duplicate()
	var death = p.get("mp8_death_anim")
	if death == null or String(death) == "":
		death = ["death_window", "death_fan", "death_fan", "death_window"][clampi(p.active_player_seat_index, 0, 3)]
	anims.append(String(death))
	var out := {"feet": {}, "body": {}}
	for an in anims:
		if not ap.has_animation(an):
			continue
		var len: float = ap.get_animation(an).length
		var fp := PackedVector3Array()
		var bp := PackedVector3Array()
		ap.play(an)
		for k in SAMPLES:
			ap.seek(len * float(k) / float(SAMPLES - 1) * 0.999, true)
			for b in feet:
				fp.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
			for b in body:
				bp.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
		out["feet"][an] = fp
		out["body"][an] = bp
	ap.play("sitting_idle")
	# The tree is paused: without the seek the last sampled pose would stay on screen
	ap.seek(0.0, true)
	return out

func _min_dist(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var best := INF
	for x in a:
		for y in b:
			best = minf(best, x.distance_to(y))
	return best

func _clearance(ps: Array) -> void:
	var poses := []
	var sk0: Skeleton3D = ps[0].get_node_or_null(SKELETON)
	if sk0 == null:
		say("no skeleton at %s" % SKELETON)
		return
	var names := PackedStringArray()
	for b in sk0.get_bone_count():
		names.append(sk0.get_bone_name(b))
	say("bones: %s" % ", ".join(names))
	for p in ps:
		poses.append(_poses(p))
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var d: float = ps[i].global_position.distance_to(ps[j].global_position)
			if d > 3.0:
				continue
			var res := PackedStringArray()
			for part in ["feet", "body"]:
				var pi: Dictionary = poses[i][part]
				var pj: Dictionary = poses[j][part]
				if not pi.has("sitting_idle") or not pj.has("sitting_idle"):
					continue
				var idle := _min_dist(pi["sitting_idle"], pj["sitting_idle"])
				var worst := INF
				var worst_at := ""
				for ai in pi:
					for aj in pj:
						var m := _min_dist(pi[ai], pj[aj])
						if m < worst:
							worst = m
							worst_at = "%s/%s" % [ai, aj]
				res.append("%s idle %.2f, worst %.2f (%s)" % [part, idle, worst, worst_at])
			say("CLEAR seats %d-%d, %.2f m apart: %s" % [ps[i].active_player_seat_index, ps[j].active_player_seat_index, d, "; ".join(res)])

func _survey(ps: Array, lay: String) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.0
	# Clipped above y 5, so a roof over the seats can't hide them
	cam.near = 2.0
	cam.far = 12.0
	var vp := SubViewport.new()
	vp.size = Vector2i(1400, 1400)
	vp.world_3d = get_viewport().get_camera_3d().get_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp.add_child(cam)
	cam.global_position = Vector3(0.8, 7.0, 1.4)
	cam.look_at(Vector3(0.8, 0.0, 1.4), Vector3(0, 0, -1))
	cam.current = true
	for i in 3:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(_dir.path_join("survey_%s.png" % lay))
	for p in ps:
		say("survey seat %d at %s" % [p.active_player_seat_index, cam.unproject_position(p.global_position).round()])
	for i in _mg.player_spawn_positions.size():
		say("survey marker %d at %s" % [i, cam.unproject_position(_mg.player_spawn_positions[i].global_position).round()])
	vp.queue_free()
