extends Node

# Dev-only driver for tools/run_online.sh: one online peer on this PC, over the game's own ENet debug lobby
# (res://scenes/debug_lobby/debug_lobby.tscn, multiplayer_menu.gd), which every build ships but no menu opens.
# It adds no @rpc and no node under a game node, so a peer running only this mod is the game's own wire.
# MP_NET (set by the runner, one per process): role=host|join;name=P1;seats=N;minigames=A,B|all;
#   spoof_tag=<tag> (send game_version+<tag>, as Extended before 0.22 did);hold=<s> (host: wait after seating, for a joiner
#   meant to be refused);cap=<s> (end the run that long into a minigame that hasn't ended);limit=<s>;
#   idle (no presses);diag (the picker's and briefing's state in each STATE line);dhold=<s> (Debris Platforms: no
#   fall or collapse for that long, so cubes pile up). Results go to
#   mods/net_peer/result.txt, one event a line.
# A trailer peer (run_online.sh --cast/--window/--record) adds: outfit=<hat>,<glasses>,<suit> (sent in the join
#   data, enet_backend.gd save_player_info); window=<x>,<y> (borderless, on top, 960x540 there; its lines carry
#   the frame and the Unix time); mute_music; audio_rec=<file.wav> (Master recorded, saved at the end).

# NP_JAM=1 in the environment: in Table Manners the host stages one glance (_stage_jam): a caught player whose
#   plate empties during the draw, and at 6 or more a second one who is shot after. Each peer logs a TM line of
#   what it shows a moment later, for comparing.

const DEBUG_LOBBY := "res://scenes/debug_lobby/debug_lobby.tscn"
# The online players' gameplay actions (project.godot); pause, debug and menu actions are left out.
const PLAY_ACTIONS := ["confirm", "cancel", "space", "action_1", "action_2", "action_3", "action_4",
	"left_shoulder", "right_shoulder", "left_trigger", "right_trigger"]
const MOVE_ACTIONS := ["up", "down", "left", "right"]

var cfg := {}
var out: FileAccess
var _t0 := 0
var _last_minigame := -1
var _last_load := ""
var _ended := false
var _last_state := ""
var _last_scene := ""
var _load_ms := 0
var _loader
var _playing := false
var _mash_left := 0.0
var _move_left := 0.0
var _rng := RandomNumberGenerator.new()
var _rec: AudioEffectRecord
var _finishing := false
# When this load's host-side probe runs (ms), 0 once done.
var _probe_at := 0
var _last_outfits := ""
var _last_seats := ""
var _match_outfits := false
# Long enough for the host's initialize and every client's sequence to land, even with 8 peers.
const PROBE_MS := 8000
var _net_at := 0
# Debris Platforms' cube positions on every peer, twice a second with the Unix time, for comparing
# each client's cubes with the host's after the run, at matching times.
var _cubes_at := 0
# Host: per frame, whether the last physics frame sent each active cube, split by whether it moved 1 mm
# or more in the last 0.5 s; summed into each NET line as rest_sent and move_sent.
var _sent := [0, 0, 0, 0]
var _rest_ref := {}
var _rest_ref_at := 0
var _net_last := 0

func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/net_peer/result.txt"), FileAccess.WRITE)
	# Before the event, so the runner's ' LOAD .*' and ' SCORES .*' comparisons with headless peers still match.
	var stamp := " f=%d u=%.3f" % [Engine.get_frames_drawn(), Time.get_unix_time_from_system()] if cfg.has("window") else ""
	var line := "%7.1f%s %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, stamp, msg]
	out.store_line(line)
	out.flush()
	print("[NETPEER] ", line)

func finish(why: String) -> void:
	if _finishing:
		return
	_finishing = true
	if _rec != null and _rec.is_recording_active():
		say("AUDIO_REC stop")
		_rec.set_recording_active(false)
		var wav := _rec.get_recording()
		var err := wav.save_to_wav(cfg["audio_rec"]) if wav != null else ERR_UNAVAILABLE
		say("AUDIO_REC saved=%s %s" % [err == OK, cfg["audio_rec"]])
	say("END %s" % why)
	# The runner stops ddagrab on this END line; the window stays up meanwhile, so the crop never shows the desktop.
	if cfg.has("window"):
		await get_tree().create_timer(1.0).timeout
	get_tree().quit()

func _mod_ready(loader) -> void:
	_loader = loader
	_t0 = Time.get_ticks_msec()
	for part in OS.get_environment("MP_NET").split(";", false):
		var kv := part.split("=", true, 1)
		cfg[kv[0]] = kv[1] if kv.size() > 1 else ""
	_rng.seed = hash(cfg.get("name", "P"))
	if cfg.has("mute_music"):
		var bus := AudioServer.get_bus_index("MUSIC")
		if bus >= 0:
			AudioServer.set_bus_mute(bus, true)
	if cfg.has("audio_rec"):
		_rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _rec)
		say("AUDIO_REC start")  # the WAV's first sample, on the u= clock
		_rec.set_recording_active(true)
	if cfg.has("window"):
		# The game stops taking presses on focus-out (game_manager.gd _on_window_focus_out), so a windowed
		# peer keeps it set while the owner uses the desktop.
		get_viewport().focus_exited.connect(func(): GameManager.game_focused = true, CONNECT_DEFERRED)
		GameManager.game_focused = true
	_run.call_deferred()

# The main menu applies the saved display settings on its _ready (options_handler.apply_settings), after
# _mod_ready, so the window is placed once the menu is up and again in the lobby. Position is in the
# pixels of the screen left of the primary, or of the primary without one: the ones run_online.sh's ddagrab crops.
func _place_window() -> void:
	var xy := String(cfg["window"]).split(",")
	var screen := _left_screen()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(screen)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	# Once the owner clicks away it can't take focus back, and _process keeps the mouse visible, so it never
	# holds the cursor the game captures in play (Chisel, Duck Hunt, cursor_manager.gd). It does take focus
	# once at startup: the game activates its window before any mod runs.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(Vector2i(960, 540))
	DisplayServer.window_set_position(DisplayServer.screen_get_position(screen) + Vector2i(int(xy[0]), int(xy[1])))
	await get_tree().process_frame
	say("WINDOW screen=%d at %s pos=%s size=%s" % [screen, DisplayServer.screen_get_position(screen), DisplayServer.window_get_position(), DisplayServer.window_get_size()])

# A scaled screen's size is not in physical pixels, so the nearest screen starting left of the primary, at
# its height, is taken; MP_WINDOW_SCREEN=primary keeps the primary.
func _left_screen() -> int:
	var primary := DisplayServer.get_primary_screen()
	if OS.get_environment("MP_WINDOW_SCREEN") == "primary":
		return primary
	var p := Rect2i(DisplayServer.screen_get_position(primary), DisplayServer.screen_get_size(primary))
	var best := -1
	for s in DisplayServer.get_screen_count():
		var at := DisplayServer.screen_get_position(s)
		if s != primary and at.x < p.position.x and at.y < p.end.y \
				and (best < 0 or at.x > DisplayServer.screen_get_position(best).x):
			best = s
	return primary if best < 0 else best

# While a minigame plays, presses like a player who mashes: a held direction that changes about once
# a second and one or two other actions at a time, so idle-proof minigames end and the players' RPCs fire.
# Events, not Input.action_press: some players read presses in _unhandled_input (Table Manners).
func _process(delta: float) -> void:
	if cfg.has("window") and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _playing or cfg.has("idle"):
		return
	_move_left -= delta
	if _move_left <= 0.0:
		_move_left = _rng.randf_range(0.4, 1.4)
		_release(MOVE_ACTIONS)
		_press(MOVE_ACTIONS[_rng.randi() % MOVE_ACTIONS.size()])
	_mash_left -= delta
	if _mash_left <= 0.0:
		_mash_left = _rng.randf_range(0.08, 0.3)
		_release(PLAY_ACTIONS)
		for i in _rng.randi_range(0, 2):
			_press(PLAY_ACTIONS[_rng.randi() % PLAY_ACTIONS.size()])

func _press(action: String) -> void:
	if Input.is_action_pressed(action):
		return
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	e.strength = 1.0
	Input.parse_input_event(e)

func _release(actions: Array) -> void:
	for a in actions:
		if Input.is_action_pressed(a):
			var e := InputEventAction.new()
			e.action = a
			e.pressed = false
			Input.parse_input_event(e)

func _release_all() -> void:
	_release(PLAY_ACTIONS + MOVE_ACTIONS)

func _run() -> void:
	await get_tree().create_timer(2.0).timeout
	say("START role=%s name=%s version=%s mods=%s" % [cfg.get("role", "?"), cfg.get("name", "?"), Globals.game_version, ",".join(PackedStringArray(_loader.mod_list()))])
	if cfg.has("window"):
		say("WINDOW_FLAGS no_focus=%s borderless=%s on_top=%s mode=%d" % [DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS),
			DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS), DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP), DisplayServer.window_get_mode()])
	if cfg.has("mute_music"):
		var bus := AudioServer.get_bus_index("MUSIC")
		say("MUSIC %s" % ("muted" if bus >= 0 and AudioServer.is_bus_mute(bus) else "NOT muted (no MUSIC bus)" if bus < 0 else "NOT muted"))
	if cfg.has("spoof_tag"):
		Globals.game_version += "+" + cfg["spoof_tag"]
		say("VERSION sent as %s" % Globals.game_version)
	# The host's playlist only: a joiner gets it from the host (update_playlist_state_rpc), as in the game.
	if cfg.get("role") == "host":
		_set_playlist()
	Globals.skipping_intro_cutscene = true
	# Headless gets no window focus event, and the game gates players and the briefing's cooldown on it.
	GameManager.game_focused = true
	get_tree().create_timer(float(cfg.get("limit", "300"))).timeout.connect(func(): finish("TIMEOUT"))
	NetworkManager.join_allowed.connect(func(reconnect, in_progress, debug_only):
		say("JOINED%s reconnect=%s in_progress=%s" % [" SPECTATOR" if debug_only else "", reconnect, in_progress])
		say("ME %d" % multiplayer.get_unique_id())
		if cfg.has("restyle"):
			_restyle())
	# A vanilla peer has 4 reasons and an Extended host can send a 5th (MP8RoomFull), so a value past this
	# peer's list prints as reason_<n>.
	NetworkManager.join_refused.connect(func(_id, reason):
		var names: Array = NetworkManager.RefuseReason.keys()
		say("REFUSED %s" % (names[reason] if reason is int and reason >= 0 and reason < names.size() else "reason_%s" % reason))
		get_tree().create_timer(1.0).timeout.connect(func(): finish("refused")))
	NetworkManager.on_peer_connected.connect(func(id): say("PEER+ %d" % id))
	NetworkManager.on_peer_disconnected.connect(func(id): say("PEER- %d" % id))
	NetworkManager.on_host_disconnected.connect(func(): say("HOST_GONE"); get_tree().create_timer(1.0).timeout.connect(func(): finish("host gone")))
	if cfg.has("window"):
		await _place_window()
	get_tree().change_scene_to_file(DEBUG_LOBBY)
	await get_tree().create_timer(1.5).timeout
	if cfg.has("window"):
		await _place_window()
	var lobby := get_tree().current_scene
	lobby.debug_lobby_handler.name_entry.text = cfg.get("name", "P")
	# A release build makes the Steam backend at startup (NetworkManager._ready). The game's create_backend
	# frees it on the first host or join, but Extended's debug lobby won't host while one exists.
	if NetworkManager.active_backend:
		NetworkManager.active_backend.free()
		NetworkManager.active_backend = null
	if cfg.has("outfit"):
		var o := String(cfg["outfit"]).split(",")
		Globals.active_cosmetic_hat = o[0]
		Globals.active_cosmetic_glasses = o[1]
		Globals.active_cosmetic_suit_color = o[2]
		say("OUTFIT %s" % ",".join(o))
	if cfg.get("role") == "host":
		lobby._on_host_button_pressed()
		say("HOSTING")
		say("ME %d" % multiplayer.get_unique_id())
		var seats := int(cfg.get("seats", "2"))
		while _seated(lobby) < seats:
			await get_tree().create_timer(0.5).timeout
			if not is_instance_valid(lobby):
				return
		# Counted from the last join, so every peer joined on the host's first outfit.
		if cfg.has("restyle"):
			_restyle()
		await get_tree().create_timer(2.0 + float(cfg.get("hold", "0"))).timeout
		if _seated(lobby) < 2:
			finish("alone")
			return
		say("STARTING seated=%d" % _seated(lobby))
		lobby._on_lobby_start_button_pressed()
	else:
		await get_tree().create_timer(float(cfg.get("delay", "3"))).timeout
		lobby._on_join_button_pressed()
		say("JOINING")
		# NP_DOUBLE_JOIN=<name>: that joiner sends the lobby's join a second time once seated, as a
		# doubled handshake or another mod calling it would.
		if OS.get_environment("NP_DOUBLE_JOIN") == String(cfg.get("name", "")):
			while is_instance_valid(lobby) and not lobby.player_order_by_seat.values().has(multiplayer.get_unique_id()):
				await get_tree().create_timer(0.5).timeout
			await get_tree().create_timer(2.0).timeout
			if is_instance_valid(lobby):
				lobby.player_joined_lobby_rpc.rpc_id(1, multiplayer.get_unique_id())
				say("DOUBLE_JOIN sent")
	while not _ended:
		await get_tree().create_timer(0.5).timeout
		_watch()

func _restyle() -> void:
	var spec := String(cfg["restyle"]).split("@")
	await get_tree().create_timer(float(spec[1]) if spec.size() > 1 else 1.0).timeout
	var api = _loader.registry("couch_lobby").get("outfit")
	# NP_RESTYLE_BURST=<name>:<count>: that peer first steps through the suits one frame apart, faster than any
	# held direction on the picker, so the checks of the final pick show a burst settles on its last pick.
	var burst := OS.get_environment("NP_RESTYLE_BURST").split(":")
	if burst.size() == 2 and burst[0] == String(cfg.get("name", "")):
		var o := Array(spec[0].split(","))
		var picked := 0
		for n in int(burst[1]):
			if api != null and api.set_outfit([o[0], o[1], ["red", "blue"][n % 2]], true):
				picked += 1
			await get_tree().process_frame
		say("RESTYLE_BURST picked=%d of %s" % [picked, burst[1]])
	var done: bool = api != null and api.set_outfit(Array(spec[0].split(",")), true)
	say("RESTYLE %s ok=%s" % [spec[0], done])

static func outfit_of(data) -> String:
	var c = data.get("customization") if data is Dictionary else null
	return ",".join(PackedStringArray(c)) if c is Array else "?"

# Each seat's player and outfit, as the lobby's data has it and as its slot shows the hat.
func _lobby_outfits(scene: Node) -> void:
	var b = NetworkManager.active_backend
	var h = scene.get("lobby_handler")
	if b == null or h == null:
		return
	var parts := PackedStringArray()
	var slot := 0
	for id in scene.player_order_by_seat.values():
		if id < 0:
			slot += 1
			continue
		var hat: String = String(h.customization_assigners[slot].get_assigned_hat()) if slot < h.customization_assigners.size() else "-"
		parts.append("%d:%s[%s]" % [id, outfit_of(b.connected_players.get(id)), hat])
		slot += 1
	var line := " ".join(parts)
	if line != _last_outfits:
		_last_outfits = line
		say("OUTFITS lobby %s" % line)

# Each lobby seat's peer id and the name its join data carries, on a change.
func _lobby_seats(scene: Node) -> void:
	var b = NetworkManager.active_backend
	if b == null:
		return
	var parts := PackedStringArray()
	for seat in scene.player_order_by_seat.keys():
		var id: int = scene.player_order_by_seat[seat]
		if id > 0:
			var d = b.connected_players.get(id)
			parts.append("%d:%d:%s" % [seat, id, d.get("name", "?") if d is Dictionary else "gone"])
	var line := " ".join(parts)
	if line != _last_seats:
		_last_seats = line
		say("SEATS u=%.1f %s" % [Time.get_unix_time_from_system(), line])

func _seated(lobby) -> int:
	return lobby.player_order_by_seat.values().filter(func(v): return v > 0).size()

func _set_playlist() -> void:
	var wanted: Array = []
	var names := String(cfg.get("minigames", "all"))
	if names == "all":
		wanted = Array(Globals.CustomMinigamesWhitelist)
	else:
		for n in names.split(",", false):
			if Globals.MinigameIdentifier.has(n):
				wanted.append(Globals.MinigameIdentifier[n])
			else:
				say("BAD minigame %s" % n)
	Globals.session_playlist.clear()
	for id in wanted:
		Globals.session_playlist.append(MinigameListResource.create(id, 1))

func _watch() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var sname := "%s pause=%s" % [scene.name, PauseMenu.active]
	if sname != _last_scene:
		_last_scene = sname
		say("SCENE %s" % sname)
	if scene.name == "MainMenu" and _last_minigame != -1:
		_ended = true
		finish("session over")
		return
	if "player_order_by_seat" in scene:
		_lobby_outfits(scene)
		_lobby_seats(scene)
	var sm = scene.get("state_machine")
	if sm != null and sm.get("current_state") != null:
		var im = scene.get("intermission_manager")
		var st := "%s paused=%s" % [sm.current_state.name, get_tree().paused]
		if im != null and cfg.has("diag"):
			var b = im.screen_briefing
			st += " icons=%d next=%s brief=%s/%s/%s/%s" % [im.picker.active_icons.size(), im.next_minigame_identifier, b.active, b.ready_button_press_allowed, b.is_ready, b.ready_button_on_cooldown]
		if st != _last_state:
			_last_state = st
			say("STATE %s" % st)
		var playing: bool = sm.current_state.name == "MinigamePlaying"
		if _playing and not playing:
			_release_all()
		_playing = playing
		if im != null and im.screen_briefing.active and not im.screen_briefing.is_ready and im.screen_briefing.ready_button_press_allowed and not im.screen_briefing.ready_button_on_cooldown:
			# The host syncs the scores just before each briefing (start_minigame_pick), so peers compare here.
			var scores: Dictionary = scene.total_score_by_network_id
			var ids := scores.keys()
			ids.sort()
			say("SCORES %s" % ",".join(PackedStringArray(ids.map(func(i): return "%d:%d" % [i, scores[i]]))))
			im.screen_briefing._on_ready_button_pressed()
			say("READY")
	var mg = scene.get("minigame")
	if mg != null and is_instance_valid(mg):
		var key := "%s r%d" % [Globals.MinigameIdentifier.keys()[Globals.current_minigame_identifier], Globals.current_minigame_round]
		if mg.get_instance_id() != _last_minigame or key != _last_load:
			_last_minigame = mg.get_instance_id()
			_last_load = key
			_load_ms = Time.get_ticks_msec()
			say("LOAD %s" % key)
			if not _match_outfits:
				_match_outfits = true
				var ids: Array = PlayerManager.player_presences.keys()
				ids.sort()
				say("OUTFITS match %s" % " ".join(PackedStringArray(ids.map(func(i): return "%d:%s" % [i, ",".join(PackedStringArray(PlayerManager.player_presences[i].customization))]))))
			# What Extended's call sites choose by: a wrong answer silently sends the other path's calls.
			if NetworkManager.has_method("mp8_room_extended"):
				say("ROOM extended=%s peers=%d" % [NetworkManager.call("mp8_room_extended"), multiplayer.get_peers().size()])
			_probe_at = Time.get_ticks_msec() + PROBE_MS
			if OS.get_environment("NP_JAM") == "1" and key.begins_with("GreenPea"):
				_stage_jam(mg)
			if cfg.has("dhold") and key.begins_with("JunkPlatform"):
				_debris_hold(mg)
		elif _probe_at > 0 and Time.get_ticks_msec() >= _probe_at:
			_probe_at = 0
			_probe(mg)
		if _playing and multiplayer.is_server() and mg.get("junk_handler") != null and Time.get_ticks_msec() >= _net_at:
			_net_upload(mg)
		if _playing and mg.get("junk_handler") != null and Time.get_ticks_msec() >= _cubes_at:
			_cubes_snapshot(mg)
		if _playing and multiplayer.is_server() and mg.get("junk_handler") != null:
			_sent_sample(mg.junk_handler)
		if _playing and cfg.has("cap") and Time.get_ticks_msec() - _load_ms > int(cfg["cap"]) * 1000:
			_ended = true
			finish("capped %s" % key)

# The host's upload once a second, over ENet's own counter (pop_statistic resets it), with Debris Platforms'
# cubes out, whose transforms the host sends every peer each physics tick. It reads ENet's counter (the debug
# lobby's transport); play over Steam carries the same payload on another transport.
func _net_upload(mg) -> void:
	_net_at = Time.get_ticks_msec() + 1000
	var peer := multiplayer.multiplayer_peer
	if not (peer is ENetMultiplayerPeer) or peer.host == null:
		return
	var sent: int = peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	if _net_last == 0:
		_net_last = Time.get_ticks_msec()
		return
	var secs: float = (Time.get_ticks_msec() - _net_last) / 1000.0
	_net_last = Time.get_ticks_msec()
	var cubes := -1
	var h = mg.get("junk_handler")
	if h != null:
		cubes = h.junk_instances.values().filter(func(c): return is_instance_valid(c) and c.active).size()
	say("NET up=%.1f KB/s peers=%d cubes=%d rest_sent=%d/%d move_sent=%d/%d" % [sent / 1024.0 / secs, multiplayer.get_peers().size(), cubes,
		_sent[0], _sent[1], _sent[2], _sent[3]])
	_sent = [0, 0, 0, 0]

func _sent_sample(h) -> void:
	var ms = h.get("mp8_junk_sent_ms")
	if not (ms is Dictionary) or ms.is_empty():
		return
	var last: int = ms.values().max()
	var now := Time.get_ticks_msec()
	var renew := now >= _rest_ref_at
	for k in h.junk_instances:
		var c = h.junk_instances[k]
		if not (is_instance_valid(c) and c.active):
			_rest_ref.erase(k)
			continue
		var p: Vector3 = c.global_position
		if _rest_ref.has(k):
			var i := 0 if p.distance_to(_rest_ref[k]) < 0.001 else 2
			_sent[i + 1] += 1
			if ms.get(k, -1) == last:
				_sent[i] += 1
		if renew or not _rest_ref.has(k):
			_rest_ref[k] = p
	if renew:
		_rest_ref_at = now + 500

func _cubes_snapshot(mg) -> void:
	_cubes_at = Time.get_ticks_msec() + 500
	var h = mg.get("junk_handler")
	var parts := PackedStringArray()
	for k in h.junk_instances:
		var c = h.junk_instances[k]
		if is_instance_valid(c) and c.active and c.visible:
			var o: Vector3 = c.global_position
			parts.append("%d:%.3f,%.3f,%.3f" % [k, o.x, o.y, o.z])
	say("CUBES u=%.3f %s" % [Time.get_unix_time_from_system(), " ".join(parts)])

# Debris Platforms with no one going out, so cubes pile up as in a long round: on every peer no player's fall
# counts, and on the host no deck collapses, for dhold=<s> seconds of play; then the round ends as usual.
func _debris_hold(mg) -> void:
	# junk_handler.active is the host's alone; play has started on every peer once the state machine says so
	# and the players are in (mg.players is the host's alone too). Decks and players are held each frame: Extended
	# builds its extra decks after the load.
	while is_instance_valid(mg) and not (_playing and _debris_players(mg).size() > 0):
		await get_tree().process_frame
	if not is_instance_valid(mg):
		return
	var collapse_at := {}
	var end_at: int = Time.get_ticks_msec() + int(float(cfg["dhold"]) * 1000.0)
	say("DHOLD on for %s s" % cfg["dhold"])
	while is_instance_valid(mg) and mg.is_inside_tree() and Time.get_ticks_msec() < end_at:
		if multiplayer.is_server():
			for d in mg.platforms:
				if not collapse_at.has(d):
					collapse_at[d] = d.collapse_after
				d.collapse_after = 999
		for pl in _debris_players(mg):
			pl.fall_cast.enabled = false
		await get_tree().process_frame
	if not is_instance_valid(mg) or not mg.is_inside_tree():
		return
	for d in collapse_at:
		if is_instance_valid(d):
			d.collapse_after = collapse_at[d]
	for pl in _debris_players(mg):
		pl.fall_cast.enabled = true
	say("DHOLD off, %d decks held" % collapse_at.size())

func _debris_players(mg) -> Array:
	return mg.players_node.get_children().filter(func(c): return is_instance_valid(c) and c.get("fall_cast") != null)

# What each player model wears against its presence's suit colour; "fallback" is the game's blue on a colour
# that isn't blue, which is what a name the assigner doesn't know looks like when nothing recolours it.
func _probe_suits(mg) -> void:
	var parts := PackedStringArray()
	for m in mg.find_children("*", "", true, false):
		if not (m.get("customization_assigner") is CustomizationAssigner) or m.get("player_presence") == null:
			continue
		var a: CustomizationAssigner = m.customization_assigner
		var tex = a.character_material.albedo_texture if a.character_material != null else null
		var blue: bool = tex != null and (tex == a.suit_texture_blue or tex == a.suit_texture_cutoff_blue)
		parts.append("%d:%s/%s%s" % [m.player_presence.network_id, m.player_presence.customization[2], a.assigned_suit_color,
			" fallback" if blue and a.assigned_suit_color != "blue" else ""])
	say("SUITS %s" % " ".join(parts))

func _stage_jam(mg) -> void:
	var h = mg.coach_handler
	var alive := func() -> bool: return is_instance_valid(mg) and is_instance_valid(h)
	# mg.player_characters is the host's alone.
	var seated := func() -> Array: return h.coach.player_spawn_parent.get_children()
	while alive.call() and not (seated.call().size() > 0 and seated.call().all(func(p): return p.active)):
		await get_tree().process_frame
	if not alive.call():
		return
	if multiplayer.is_server():
		while alive.call() and not (h.reading and not h.executing and not h.timer.is_stopped() and h.timer.time_left > 0.5):
			await get_tree().process_frame
		if not alive.call():
			return
		# Everyone else's presses are refused on the host, so no random press is caught in between.
		var who: Array = mg.player_characters.values().filter(func(p): return not p.is_dead and not p.is_finished)
		who.reverse()
		who = who.slice(0, 2 if who.size() >= 6 else 1)
		for p in mg.player_characters.values():
			p.is_player_being_executed = true
		while who.any(func(p): return p.is_currently_eating):
			await get_tree().process_frame
		h.stop_reading_rpc.rpc()
		h.reading = false
		h.timer.start(3.0)
		for p in who:
			p.is_player_being_executed = false
			p.try_fork_plate_rpc.rpc()
			p.is_player_being_executed = true
		say("TM staged seats %s" % str(who.map(func(p): return p.player_seat_position)))
		await get_tree().create_timer(0.9).timeout
		if not alive.call():
			return
		who[0].num_of_peas_eaten = who[0].total_num_of_peas - 5
		who[0].num_of_peas_on_fork = 5
		who[0].is_player_being_executed = false
		who[0].try_fork_in_mouth_rpc.rpc()
		await get_tree().create_timer(4.5).timeout
	else:
		while alive.call() and seated.call().all(func(p): return not p.is_finished):
			await get_tree().process_frame
		await get_tree().create_timer(4.5).timeout
	if alive.call():
		var rows: Array = seated.call().map(func(p): return "%d:%s%s%s" % [p.player_seat_position, "dead " if p.is_dead else "", "finished " if p.is_finished else "", "blood" if p.blood_decal_parent.visible else ""])
		rows.sort()
		say("TM shows %s" % ", ".join(PackedStringArray(rows)))

# What each peer's own copy of an Extended minigame holds after its start, for the runner to compare with the
# host's: relay calls the host sends from initialize() run inside the last client's player_loaded RPC.
func _probe(mg) -> void:
	_probe_suits(mg)
	match Globals.MinigameIdentifier.keys()[Globals.current_minigame_identifier]:
		"ManufactureGun":
			var empties: int = mg.empty_desk_array.filter(func(d): return d != null and is_instance_valid(d) and not d.is_queued_for_deletion()).size()
			say("PROBE ManufactureGun own_bench=%s sequence=%d empty_desks=%d" % [mg.workstation != null, mg.item_sequence.size(), empties])
		"SpineBreaker":
			var devs = mg.get("_mp8_devices")
			if devs is Array:
				var at := PackedStringArray()
				for d in devs:
					if is_instance_valid(d):
						at.append("(%.2f, %.2f)%s" % [d.global_position.x, d.global_position.z, "" if d.visible else " hidden"])
				say("PROBE SpineBreaker devices=%d at %s" % [at.size(), " ".join(at)])
