extends Node

# Dev-only and windowed, beside a run_playtest launch of ManufactureGun (--extra tools/selftest/ff_reach).
# Measures where a gun hits: arms one player, stands another at set distances and angles from them, and asks the
# game's own GunShotArea who is inside, as handle_gun does on a shot. Nobody is shot. Distances are centre to centre.
# Results go to %TEMP%/machine-party-tests/ff_reach/result.txt. The run quits itself.

const ROOT_SCRIPT := "manufacture_gun.gd"
const PLAYER_SCRIPT := "manufacture_gun_player.gd"
const ANGLES := [0, 10, -10, 20, -20, 30, -30, 45, -45, 60, -60]
# An area reports a moved body a physics frame or two after the move.
const SETTLE := 4
const RUN_SAMPLES := 30

var _out: FileAccess
var _dir := ""
var _root: Node3D
var _players: Array = []
var _started := false


func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()
	print("[ff_reach] ", msg)


func _mod_ready(_loader) -> void:
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/ff_reach")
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
	if _started or not is_instance_valid(_root):
		return
	_players = _players.filter(func(p): return is_instance_valid(p))
	if _players.size() >= 2 and _players.all(func(p): return p.active):
		_started = true
		_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _place(target, from: Vector3, distance: float, angle: float) -> void:
	target.global_position = from + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)) * distance


func _hits(shooter, target) -> bool:
	return shooter.gun_shot_area.get_overlapping_bodies().has(target)


# Valid only while both live, the shooter hasn't moved and the gun points level and ahead (the centre near 0, 3, -9).
func _say_valid(a, b, ball: CollisionShape3D, at: Vector3) -> void:
	var centre := ball.global_position - at
	var level := absf(centre.x) < 1.5 and absf(centre.y - 3.0) < 1.0 and centre.z < -7.0
	var still: bool = a.global_position.distance_to(at) < 0.05
	say("VALID %s: both active %s, shooter still %s, gun level and ahead %s %s" % [
		a.active and b.active and still and level, a.active and b.active, still, level, str(centre)])


func _run() -> void:
	# Offline Bots, and the launcher for the owner's seat, move, aim and shoot through this node, and switch a
	# player's physics step back on every frame. Out of the tree, neither finds it.
	var brain := get_node_or_null("/root/OfflineBotsBrain")
	if brain != null:
		brain.get_parent().remove_child(brain)
	for p in _players:
		p.movement_input = Vector3.ZERO
		p.set_process(false)
		p.set_physics_process(false)
		p.velocity = Vector3.ZERO
	var a = _players[0]
	var b = _players[1]
	for i in range(2, _players.size()):
		_players[i].global_position = Vector3(20.0 * i, 200.0, 0.0)
	var at: Vector3 = Vector3(0.0, a.global_position.y, 0.0)
	a.global_position = at
	a.visuals.global_rotation = Vector3.ZERO
	a.set_has_gun_rpc.rpc(true)
	b.set_has_gun_rpc.rpc(true)
	_place(b, at, 3.0, 0.0)
	await _frames(60)

	say("%d players, body radius %.2f" % [_players.size(), a.player_collider.shape.radius])
	var ball: CollisionShape3D = a.gun_shot_area.get_child(0)
	say("sphere radius %.2f, scale %.2f, centre from the shooter %s; reload %.2f s" % [
		ball.shape.radius, ball.global_basis.get_scale().x, str(ball.global_position - at), a.shoot_cooldown])

	_say_valid(a, b, ball, at)

	for angle in ANGLES:
		var got := PackedStringArray()
		for i in range(12, 41):
			_place(b, at, i / 10.0, angle)
			await _frames(SETTLE)
			if _hits(a, b):
				got.append("%.1f" % (i / 10.0))
		say("standing, target at %d degrees: nearest hit %s m of 1.2-4.0" % [angle, got[0] if not got.is_empty() else "none"])

	var far := 0.0
	for i in range(16, 73):
		_place(b, at, i / 4.0, 0.0)
		await _frames(SETTLE)
		if _hits(a, b):
			far = i / 4.0
	say("standing, straight ahead: farthest hit %.2f m" % far)

	_say_valid(a, b, ball, at)

	# Running moves the hips, which carry the gun.
	a.velocity = Vector3(0.0, 0.0, -0.5)
	await _frames(40)
	for i in range(14, 31):
		_place(b, at, i / 10.0, 0.0)
		await _frames(SETTLE)
		var n := 0
		for k in RUN_SAMPLES:
			await _frames(1)
			n += 1 if _hits(a, b) else 0
		say("running, straight ahead at %.1f m: hit in %d of %d frames" % [i / 10.0, n, RUN_SAMPLES])
	a.velocity = Vector3.ZERO
	await _frames(40)

	# Two armed players face to face.
	b.visuals.global_rotation = Vector3(0.0, PI, 0.0)
	for i in range(14, 31):
		_place(b, at, i / 10.0, 0.0)
		await _frames(SETTLE)
		say("face to face at %.1f m: a hits b %s, b hits a %s" % [i / 10.0, _hits(a, b), _hits(b, a)])
	_say_valid(a, b, ball, at)
	say("DONE")
	get_tree().quit()
