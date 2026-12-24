extends Node

# Dev-only and windowed: shoots the couch lobby as the build makes it, for a normal and for a custom game: at 1 seat,
# with every seat taken, with everyone ready, and the custom game's playlist. Reports the gaps between bodies, chairs
# and side walls at 8 seats (the online seats too), and any lobby button on another button or under a Better Couch Lobby Polaroid.
# Shots go to %TEMP%/machine-party-tests/cl_room/.

const LOBBY := "res://scenes/local_lobby/local_lobby.tscn"
const NAMES := ["JERM", "ALEX", "SAM", "MAYA", "LEO", "ZOEY", "KIM", "KAI"]
# Each seat's own chair, by seat; seats 5-8 sit on the second row's copies.
const CHAIRS := ["chair_003", "chair_001", "chair_002", "chair_007"]

var fails := 0
var out: FileAccess
var lobby: Node
var env: Node3D
var _dir := ""


func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/cl_room/result.txt"), FileAccess.WRITE)
	out.store_line(msg)
	out.flush()


func ok(label: String, cond, extra = "") -> void:
	if not cond: fails += 1
	say("%s %s  %s" % ["PASS" if cond else "FAIL", label, str(extra)])


func finish() -> void:
	say("DONE fails=%d" % fails)
	get_tree().quit()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _mod_ready(_loader) -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/cl_room")
	DirAccess.make_dir_recursive_absolute(_dir)
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	await get_tree().create_timer(1.0).timeout
	for tag in ["normal", "custom"]:
		GameManager.custom_game = tag == "custom"
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
		await frames(20)
		get_tree().change_scene_to_file(LOBBY)
		await frames(30)
		lobby = get_tree().current_scene
		var seats: int = lobby.local_lobby_player_controls.size()
		ok("8 seats on Extended, 4 on the game", seats in [4, 8], seats)
		env = lobby.players_node.get_parent().get_node_or_null("lobby environment1")
		ok("the room and its mesh", env != null and env.has_node("walls2"))
		if fails > 0:
			break
		# Device -1 is the keyboard; the rest are device ids no pad uses, so nothing reads them as input.
		lobby.join(-1, false)
		await frames(10)
		lobby.local_lobby_player_controls[0]._on_name_confirmed(NAMES[0])
		# The lobby fades in from a loading screen.
		await get_tree().create_timer(4.5).timeout
		await _shot("%s_1p" % tag)
		for i in range(1, seats):
			lobby.join(100 + i, true)
		await frames(10)
		for i in range(1, seats):
			lobby.local_lobby_player_controls[i]._on_name_confirmed(NAMES[i])
		await get_tree().create_timer(2.0).timeout
		await _shot("%s_%dp" % [tag, seats])
		_buttons(tag)
		if seats == 8 and tag == "normal":
			_measure("couch")
			_seat_as_online()
			await frames(3)
			_measure("online")
		if tag == "custom":
			lobby.playlist_button.pressed.emit()
			await get_tree().create_timer(1.0).timeout
			await _shot("custom_playlist")
			continue
		for i in seats:
			lobby.local_lobby_player_controls[i].set_player_ready(true)
		await get_tree().create_timer(0.7).timeout
		await _shot("%s_ready" % tag)
		_buttons(tag + " ready")
	finish()


func _chair(room: Node3D, seat: int) -> Node3D:
	return room.get_node(CHAIRS[seat] if seat < 4 else "MP8ChairRow/MP8" + CHAIRS[seat - 4])


# The lobby's shown buttons, each against the others and the Polaroids.
func _buttons(tag: String) -> void:
	var rects := []
	for b: Button in [lobby.leave_button, lobby.playlist_button, lobby.start_button, lobby.skip_intro_button]:
		if b.is_visible_in_tree():
			rects.append([String(b.name), b.get_global_rect()])
	var shown := rects.size()
	var strip := lobby.find_child("CouchLobbyStrip", true, false)
	for c in strip.get_children() if strip else []:
		if c is Control and c.visible:
			rects.append(["Polaroid", c.get_global_rect()])
	var hits := []
	for i in shown:
		for j in range(i + 1, rects.size()):
			if rects[i][1].intersects(rects[j][1]):
				hits.append("%s - %s" % [rects[i][0], rects[j][0]])
	ok("%s: no button on another or under a Polaroid" % tag, hits.is_empty(), [rects.slice(0, shown), rects.size() - shown, hits])


# The online lobby is the same room with its own seat shifts.
func _seat_as_online() -> void:
	var couch: Array = NetworkManager.MP8_COUCH_SEATS
	var online: Array = NetworkManager.MP8_ONLINE_SEATS
	for i in 8:
		lobby.players_node.get_child(i).position += online[i] - couch[i]
		_chair(env, i).position += online[i] - couch[i]
	env.get_node("chair_012").position += online[8] - couch[8]
	env.get_node("MP8ChairRow/MP8chair_012").position += online[9] - couch[9]


# Bones stand in for bodies, so a gap here is from the middle of a limb.
func _measure(tag: String) -> void:
	var half: float = env.get_node("walls2").mesh.get_aabb().end.x
	var things := []
	for i in 8:
		var bones := PackedVector3Array()
		var player: Node3D = lobby.players_node.get_child(i)
		for sk: Skeleton3D in player.find_children("*", "Skeleton3D", true, false):
			for b in sk.get_bone_count():
				bones.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
		var chair := _points(_chair(env, i))
		var at := _box(bones).get_center()
		say("%s seat %d body middle (%.1f, %.1f), chair (%.1f, %.1f)" % [tag, i + 1, at.x, at.z, _chair(env, i).global_position.x, _chair(env, i).global_position.z])
		things.append(["seat %d body" % (i + 1), i, bones])
		things.append(["seat %d chair" % (i + 1), i, chair])
	things.append(["fallen chair 1", 8, _points(env.get_node("chair_012"))])
	things.append(["fallen chair 2", 9, _points(env.get_node("MP8ChairRow/MP8chair_012"))])
	var wall := INF
	for t in things:
		for p in t[2]:
			wall = minf(wall, half - absf(p.x))
	var close := []
	for i in things.size():
		for j in range(i + 1, things.size()):
			if things[i][1] == things[j][1] or not _box(things[i][2]).grow(0.6).intersects(_box(things[j][2])):
				continue
			var gap := _gap(things[i][2], things[j][2])
			if gap < 0.6:
				close.append("%s - %s %.2f" % [things[i][0], things[j][0], gap])
	ok("%s: nobody within 0.6 m of another's body or chair, all inside the side walls" % tag, close.is_empty() and wall > 0.0,
		"%s; nearest to a side wall %.2f m" % [str(close), wall])


func _points(chair: MeshInstance3D) -> PackedVector3Array:
	return chair.global_transform * chair.mesh.get_faces()


func _box(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


func _gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var near := INF
	var box := _box(b).grow(0.6)
	for p in a:
		if box.has_point(p):
			for q in b:
				near = minf(near, p.distance_squared_to(q))
	return sqrt(near)


func _shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_dir.path_join(name + ".png"))
	var dark := [0, 0]
	for y in range(20, img.get_height() - 160, 4):
		for side in 2:
			var c := img.get_pixel(2 if side == 0 else img.get_width() - 3, y)
			dark[side] += 1 if c.get_luminance() < 0.02 else 0
	say("shot %s %s: black samples at the left and right edge %s" % [name, img.get_size(), str(dark)])
