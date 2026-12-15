extends Node

# Dev-only and windowed, beside a cl_playtest launch on 8 Player Support (7 bots, 8 seats):
# renders for roadmap steps 9 and 10, today's look and each candidate, applied to the live game.
#   MP8_RENDER=duckhunt[:1]            Duck Hunt's two hunter tiles (":1": one hunter, for 2-5 players): MAG/RATE,
#                                      the look-speed prompt, the seat list, the ducks' label with 6 and 8 7-letter names
#   MP8_RENDER=intro[:<layout>]        the session intro, not skipped; layout squeeze|half|neighbour|compact|decker|stack;
#                                      MP8_LIGHT=<energy>, MP8_VIEW=down,back[,right] and MP8_SWEEP=1 tune decker and stack;
#                                      MP8_PACE=<s> previews a pace per insert,
#                                      MP8_BEEP=semitone|major|whole a name-tag beep rising per tube
#   MP8_RENDER=intro:outro              the build's own intro, then the session end's camera move over the rack
#   MP8_RENDER=intro:ending             the session end's text screen with every player ranked, each named with 7
#                                      wide letters, shot as the screen shows it and as the room's camera sees it
#   MP8_RENDER=intro:dump               the same, and the rack panel and every mesh over its slot block to panel.json
#   MP8_RENDER=intro:explore            the same, and at the 5th insert the camera pulled back and panned, the racks logged
#   MP8_RENDER=snap[:<every s>[:<count>]]  a shot every 1.5 s (40 shots) from the first minigame's load, or from the
#                                      local lobby's with MP8_SNAP_FROM=lobby; MP8_TAG=<x> names the folder
#   MP8_CHISEL_TAG=<bottom|top>[:<px>|:<fraction>]  with snap, on Chisel Gauntlet's split screen: every name tag shown
#                                      and held at the top or the bottom of its tile, at <px>, a fraction (under 5) of the
#                                      game's size, or the game's size; "built" leaves the build's own; each tag's rect
#                                      logged once; MP8_CHISEL_NAMES=7 gives every tile a 7-letter name
#   MP8_LOCALE=EN|ZHS|ZHT|ES|ES_ES     any mode: the game's language from the start (and again at snap's first shot)
#   MP8_RENDER=text                    Duck Hunt (8 players): the online role reveal for one, two and two long names,
#                                      and the countdown's 1 and GO! in a normal and a lone round, in the game's EN, ZHS,
#                                      ZHT, ES and ES_ES
#   MP8_RENDER=refusal[:<wait s>]      alone (run_selftest.sh mp8_render --windowed --overtime=mp8): each refusal dialog on the main
#                                      menu, then GameCube Controller Support's two toasts, in all five languages, then quits
#   MP8_RENDER=title[:<wait s>]        alone, like refusal: the main menu without the splash, then each candidate of
#                                      tools/make_title.py (MP8_TITLE_ART=<folder>, default %TEMP%/.../title_art) placed
#                                      just after the logo, one shot each, then quits
#   MP8_RENDER=fade                    Debris Platforms (run_playtest.sh launch JunkPlatform --local, 8 seats): 3 s into
#                                      play the two front decks collapse; shots before, 0.3 s after (slammed) and 1.5 s
#                                      and 4 s after (faded where it covers a living deck), each press's transparency logged; again in round 2, then quits.
#                                      MP_GAME_ARGS="mp8junkfade=<opacity>" picks the candidate (a -test build only),
#                                      MP8_TAG names it
#   MP8_RENDER=hide[:<rule>[:<back>]]  Debris Platforms, like fade: which living players each slammed press hides.
#                                      3 s into play (6 s on an online client) each press is lowered to its slam height
#                                      in turn and rays to its collider log the decks and standing players it covers; the
#                                      one covering most slams, each moment is shot solid and faded from one paused frame
#                                      with a pixel count, a back press over nobody slams, then the covered decks
#                                      collapse. The mod drives the fade itself (the build's is overridden each frame):
#                                      rule body|deck|all (all: today's fade) or build (the build's own fade, only read),
#                                      back r1 (0.3 s at the death) | r2 (0.5 s wait, 0.3 s) | r3 (1 s).
#                                      MP8_HIDE_TAKE=1: only the slam, the fade and the covered deck's collapse, for a
#                                      --record take. Quits after, except on an online client.
# Shots and result.txt go to %TEMP%/machine-party-tests/mp8_render/<mode>/. The launch ends the run.

const HUNTER_SCRIPT := "hunter_player.gd"
const DUCK_SCRIPT := "minigames/duck_hunt/scripts/duck_hunt.gd"
const DIALOG_SCRIPT := "dialog_message_handler.gd"
const INTRO_SCRIPT := "intermission_cutscene_intro.gd"
const MAIN_MENU_SCRIPT := "scenes/main_menu/scripts/main_menu.gd"
const LOCAL_GAME := "res://scenes/local_game/local_game.tscn"
const LOCAL_LOBBY := "res://scenes/local_lobby/local_lobby.tscn"
const LB := "hires/controller_left_shoulder_button_wide_2x.png"
const RB := "hires/controller_right_shoulder_button_wide_2x.png"
const LAYOUTS := ["squeeze", "half", "neighbour"]
const BUILT := ["compact", "decker", "stack"]
# The slot block is separate nodes under intermission intro2: a backing (holes baked in), and per bar a
# housing, a screen and a lamp; the sockets are fake vessel parent/real vessel0-3.
const BACKING := "Cube_003"
const BARS := [["Cube_002", "Cube_004", "Cube_005"], ["Cube_006", "Cube_007", "Cube_008"],
	["Cube_009", "Cube_010", "Cube_011"], ["Cube_012", "Cube_013", "Cube_014"]]
const FRONT_X := 0.579
const DECK_DROP := 1.13
const DECK_WIDE := 1.6
const STACK_SCALE := 0.7
const STACK_GAP := 0.02
const INSERT_ANIM := 1.65

var _fill: OmniLight3D = null
# The slot block's centre (tags and sockets, from the explore log) and half its width.
const HALF_CENTER := Vector3(0.75, 2.55, 0.0)
const HALF_SHIFT := 0.585

var _loader
var _mode := ""
var _rack := ""
var _tags := ""
var _dir := ""
var _out: FileAccess
var _hunters: Array = []
var _intro: Node = null
var _busy := false
var _done := false
var _duck: Node = null
var _dialog: Node = null
var _menu: Node = null
var _snap_t := -1.0
var _snaps := 0
var _junk: Node = null
var _junk_round := 0
var _chisel: Node = null
var _chisel_logged := false
const LONG_NAMES := ["MAXWELL", "BEATRIX", "CHARLIE", "DOMINIC", "GABRIEL", "HARRIET", "MALCOLM", "WINSTON"]
var _own_locale := false   # refusal and text set the language themselves once they start

func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()

func _mod_ready(loader) -> void:
	_loader = loader
	process_priority = 1000
	var parts := OS.get_environment("MP8_RENDER").split(":")
	_mode = parts[0]
	if parts.size() >= 3:
		_rack = parts[1]
		_tags = parts[2]
	elif parts.size() == 2:
		_rack = parts[1]
	var name := _mode if _rack == "" else "%s_%s" % [_mode, ":".join(parts.slice(1)).replace(":", "_")]
	if OS.get_environment("MP8_TAG") != "":
		name += "_" + OS.get_environment("MP8_TAG")
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/mp8_render").path_join(name)
	DirAccess.make_dir_recursive_absolute(_dir)
	get_tree().node_added.connect(_on_node_added)
	say("mp8_render %s" % name)
	if OS.get_environment("MP8_LOCALE") != "":
		TranslationServer.set_locale(OS.get_environment("MP8_LOCALE"))
	if _mode == "title":
		Globals.splash_screen_viewed = true

func _on_node_added(node: Node) -> void:
	# The game applies its saved language after the mods start; keep ours over it.
	var want := OS.get_environment("MP8_LOCALE")
	if want != "" and TranslationServer.get_locale() != want and not _own_locale:
		TranslationServer.set_locale(want)
	if node.scene_file_path == LOCAL_GAME and _mode == "intro":
		Globals.skipping_intro_cutscene = false
		say("intro not skipped")
	if _mode in ["fade", "hide"] and node is Minigame and "junk_handler" in node:
		_junk = node
	var from_lobby := OS.get_environment("MP8_SNAP_FROM") == "lobby"
	if _mode == "snap" and _snap_t < 0.0 and (node.scene_file_path == LOCAL_LOBBY if from_lobby else node is Minigame):
		_snap_t = 0.0
		say("snap from %s" % node.name)
		if OS.get_environment("MP8_LOCALE") != "":
			TranslationServer.set_locale(OS.get_environment("MP8_LOCALE"))
	var s = node.get_script()
	if s == null:
		return
	var path: String = s.resource_path
	if path.ends_with(DUCK_SCRIPT) and _mode == "text":
		_duck = node
	elif path.ends_with(MAIN_MENU_SCRIPT) and _mode == "title":
		_menu = node
	elif path.ends_with(DIALOG_SCRIPT) and _mode == "refusal":
		_dialog = node
	elif path.ends_with("chisel_gauntlet_local_handler.gd") and OS.get_environment("MP8_CHISEL_TAG") != "":
		_chisel = node
	elif path.ends_with(HUNTER_SCRIPT) and _mode == "duckhunt":
		_hunters.append(node)
	elif path.ends_with(INTRO_SCRIPT) and _mode == "intro":
		_intro = node
		node.ready.connect(_on_intro_ready, CONNECT_ONE_SHOT)

func _process(delta: float) -> void:
	_clock += delta
	_chisel_tags()
	_pace(delta)
	_beep()
	if _busy or _done:
		return
	if _mode == "intro" and is_instance_valid(_intro) and _rack in ["neighbour", "decker", "stack"]:
		_pan(_intro.vessel_to_insert_index)
	if _mode == "fade" and is_instance_valid(_junk) and _junk.is_inside_tree() and _junk.junk_handler.active:
		_busy = true
		_fade.call_deferred()
	# The junk runs on the server alone: a client starts once the players are in.
	if _mode == "hide" and is_instance_valid(_junk) and _junk.is_inside_tree() and (_junk.junk_handler.active 			or (not multiplayer.is_server() and _junk.players_node.get_child_count() > 0)):
		_busy = true
		_hide.call_deferred()
	if _mode == "duckhunt" and _hunters_ready():
		_busy = true
		_duck_hunt.call_deferred()
	if _mode == "snap" and _snap_t >= 0.0:
		_snap_t += delta
		var every := float(_rack) if _rack != "" else 1.5
		if _snap_t >= every:
			_snap_t = 0.0
			_busy = true
			_snap.call_deferred()
	# The countdowns are forced after the real one, so it can't overwrite them.
	if _mode == "text" and is_instance_valid(_duck) and _duck.minigame_overlay != null \
			and _duck.minigame_overlay.countdown_label.text == tr(tr("LOC_IM_GO")):
		_busy = true
		_text.call_deferred()
	if _mode == "refusal" and is_instance_valid(_dialog) and _dialog.is_inside_tree():
		_busy = true
		_refusal.call_deferred()
	if _mode == "title" and is_instance_valid(_menu) and _menu.is_inside_tree():
		_busy = true
		_title.call_deferred()

# The tag is the game's overlay: a Label filling a MarginContainer sized to the tile, so its alignment places it.
func _chisel_tags() -> void:
	if not is_instance_valid(_chisel) or not ("overlay_templates" in _chisel) or _chisel.overlay_templates.is_empty():
		return
	var spec := OS.get_environment("MP8_CHISEL_TAG").split(":")
	var long := OS.get_environment("MP8_CHISEL_NAMES") == "7"
	var parts := PackedStringArray()
	var k := 0
	for o in _chisel.overlay_templates.values():
		if not is_instance_valid(o):
			continue
		var tag: Label = o.name_label
		# Saved names run to 7 letters, the widest a tag gets.
		if long:
			tag.text = LONG_NAMES[k % LONG_NAMES.size()]
		k += 1
		tag.modulate.a = 1.0
		if not tag.has_meta("mp8_game_size"):
			tag.set_meta("mp8_game_size", tag.get_theme_font_size("font_size"))
		if spec[0] != "built":
			tag.vertical_alignment = VERTICAL_ALIGNMENT_TOP if spec[0] == "top" else VERTICAL_ALIGNMENT_BOTTOM
		# A size under 5 is a fraction of the game's own.
		if spec[0] != "built" and spec.size() > 1:
			var want := float(spec[1])
			tag.add_theme_font_size_override("font_size", roundi(want * int(tag.get_meta("mp8_game_size")) if want < 5.0 else want))
		parts.append("%s font %d (game %d) tag %s tile %s" % [tag.text, tag.get_theme_font_size("font_size"), int(tag.get_meta("mp8_game_size")), tag.get_global_rect(), (o as Control).get_global_rect()])
	if not _chisel_logged and _snaps > 0:
		_chisel_logged = true
		say("CHISEL %s: %s" % [":".join(spec), " | ".join(parts)])

func _snap() -> void:
	await shot("snap_%02d" % _snaps)
	_snaps += 1
	_done = _snaps >= (int(_tags) if _tags != "" else 40)
	if _done:
		say("DONE")
	_busy = false

func _fade() -> void:
	var mg := _junk
	_junk = null
	_junk_round += 1
	await _wait(3.0)
	var decks: Array = mg.platforms.duplicate()
	decks.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
	var tag := "r%d" % _junk_round
	_log_presses(mg, tag + " before")
	await shot(tag + "_0_before")
	for d in decks.slice(0, 2):
		say("collapse deck at %s, frame %d" % [d.global_position, Engine.get_process_frames()])
		d.collapse_rpc.rpc()
	await _wait(0.3)
	await shot(tag + "_1_slammed")
	await _wait(1.2)
	await shot(tag + "_2_faded")
	await _wait(2.5)
	await shot(tag + "_3_later")
	_log_presses(mg, tag + " after")
	if _junk_round >= 2:
		say("DONE")
		_done = true
		get_tree().quit()
	_busy = false

# Every compactor's drawn meshes and their transparency, the sparks left out.
func _log_presses(mg: Node, when: String) -> void:
	var parts: PackedStringArray = []
	for c in mg.find_children("*", "JunkPlatformCompactor", true, false):
		var geo: Array = c.find_children("*", "GeometryInstance3D", true, false)
		geo.append(c)
		var ts: PackedStringArray = []
		for g in geo:
			if not g is GPUParticles3D:
				ts.append("%.2f" % g.transparency)
		parts.append("%s(y %.1f)=%s" % [c.name, c.global_position.y, ",".join(ts)])
	say("presses %s: %s" % [when, " ".join(parts)])

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _text() -> void:
	_own_locale = true
	var locale := TranslationServer.get_locale()
	await _wait(3.0)
	await shot("tiles")
	for loc in ["EN", "ZHS", "ZHT", "ES", "ES_ES"]:
		TranslationServer.set_locale(loc)
		await _reveals(loc)
		await _countdowns(loc)
	TranslationServer.set_locale(locale)
	_done = true
	say("DONE")

# reveal_online()'s text, which a local game never shows: role_canvas is the online screen.
# "long" is two 11-character names, the most the game shows.
func _reveals(loc: String) -> void:
	var names: Array = _duck.mp8_hunter_names.duplicate()
	say("hunters %s, %d players" % [names, _duck.mp8_total_players])
	_duck.role_canvas.visible = true
	_duck.ui_overlay.modulate.a = 1.0
	for c in [["one", names.slice(0, 1)], ["two", names.slice(0, 2)], ["long", ["ABCDEFGHIJK", "LMNOPQRSTUV"]]]:
		_duck.mp8_hunter_names = c[1]
		_duck.ui_role_label.text = _duck.mp8_hunters_line()
		_duck.ui_role_label.modulate.a = 1.0
		await shot("reveal_%s_%s" % [c[0], loc])
	_duck.mp8_hunter_names = names
	_duck.ui_overlay.modulate.a = 0.0
	_duck.role_canvas.visible = false

# Every role sees the same countdown: only the lone round's "1" is replaced.
func _countdowns(loc: String) -> void:
	var ov = _duck.minigame_overlay
	var names: Array = _duck.mp8_hunter_names.duplicate()
	var total: int = _duck.mp8_total_players
	for c in [["normal", 8, 2], ["lone", 7, 1]]:
		_duck.mp8_total_players = c[1]
		_duck.mp8_hunter_names = names.slice(0, c[2])
		_duck._mp8_setup_countdown()
		for token in ["1", "GO!"]:
			ov.set_countdown(token)
			await _wait(0.5)
			await shot("%s_%s_%s" % ["one" if token == "1" else "go", c[0], loc])
			say("countdown %s %s %s: %s, colour %s" % [c[0], token, loc, ov.countdown_label.text, ov.countdown_label.get_theme_color("font_color")])
	_duck.mp8_hunter_names = names
	_duck.mp8_total_players = total
	_duck._mp8_setup_countdown()
	await _wait(1.5)

func _refusal() -> void:
	_own_locale = true
	var locale := TranslationServer.get_locale()
	# The dialog's node is in the tree during the studio intro, before the menu shows.
	await _wait(float(_rack) if _rack != "" else 20.0)
	var nm = NetworkManager
	var mine: String = nm.mp8_full_version()
	# "roomfull" is the MP8RoomFull dialog (lobby_scene.gd), not a version case.
	var cases := [["unreported", ""], ["same", mine], ["base", "v9.9.9+" + nm._mp8_tag_of(mine)],
		["differ", nm._mp8_base_of(mine) + "+mp8-1.0"], ["roomfull", ""]]
	for loc in ["EN", "ZHS", "ZHT", "ES", "ES_ES"]:
		TranslationServer.set_locale(loc)
		for c in cases:
			nm._mp8_host_version = c[1]
			GameManager.main_menu_dialog_message = nm.mp8_room_full_text() if c[0] == "roomfull" else nm.mp8_mismatch_text()
			_dialog.check_for_message()
			await _wait(1.0)
			await shot("refusal_%s_%s" % [c[0], loc])
		say("host notice %s: %s" % [loc, nm._mp8_blocked_text_for_host(nm._mp8_base_of(mine) + "+mp8-1.0")])
	nm._mp8_host_version = ""
	_dialog.root.visible = false
	await _gc_toasts()
	TranslationServer.set_locale(locale)
	_done = true
	say("DONE")
	get_tree().quit()

# GameCube Controller Support's toasts, as the F9 hotkey and a doubled adapter (16 pads) show them.
func _gc_toasts() -> void:
	var gc = _loader.get_node_or_null("gamecube_support")
	if gc == null or gc.gc_input == null:
		say("no gamecube_support: its toasts not shot")
		return
	var pads := []
	for i in 16:
		pads.append({"name": "Nintendo GameCube Controller", "guid": "x"})
	for loc in ["EN", "ZHS", "ZHT", "ES", "ES_ES"]:
		TranslationServer.set_locale(loc)
		gc.show_toast(gc.style_toast(loc))
		await _wait(0.3)
		await shot("gc_style_%s" % loc)
		gc.show_toast(gc.duplicate_toast(loc, gc.gc_input.duplicate_problem(pads, false, loc)), 5.0)
		await _wait(0.3)
		await shot("gc_adapter_%s" % loc)
	gc.show_toast("", 0.0)

func _title() -> void:
	await _wait(float(_rack) if _rack != "" else 6.0)
	var logo: Control = _menu.find_child("logo", true, false)
	say("viewport %s, logo %s scale %s" % [get_viewport().get_visible_rect().size, logo.get_global_rect(), logo.scale])
	for b in [_menu.start_button, _menu.exit_button]:
		say("button %s %s" % [b.name, b.get_global_rect()])
	await shot("title_stock")
	var dir := OS.get_environment("MP8_TITLE_ART")
	if dir == "":
		dir = OS.get_environment("TEMP").path_join("machine-party-tests/title_art")
	var cands = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("candidates.json")))
	if typeof(cands) != TYPE_ARRAY:
		say("FAIL no candidates in " + dir)
		cands = []
	for c in cands:
		var node: Control
		if c.has("file"):
			var rect := TextureRect.new()
			rect.texture = ImageTexture.create_from_image(Image.load_from_file(dir.path_join(c["file"])))
			rect.scale = Vector2(c["scale"], c["scale"])
			node = rect
		else:
			var label := Label.new()
			label.text = c["text"]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_override("font", load("res://fonts/Terminal F4.ttf"))
			label.add_theme_font_size_override("font_size", int(c["font_size"]))
			label.add_theme_color_override("font_shadow_color", Color.BLACK)
			label.add_theme_constant_override("shadow_offset_x", 0)
			label.add_theme_constant_override("shadow_offset_y", maxi(1, int(c["font_size"]) / 12))
			node = label
		node.name = "mp8_extended"
		logo.get_parent().add_child(node)
		logo.get_parent().move_child(node, logo.get_index() + 1)
		await get_tree().process_frame
		var size := node.size
		node.pivot_offset = size / 2
		node.position = Vector2(c["centre"][0], c["centre"][1]) - size / 2
		node.rotation_degrees = c["rot"]
		await shot("title_" + c["name"])
		say("  %s at %s, drawn %s" % [c["name"], node.position, node.get_global_rect()])
		node.queue_free()
		await get_tree().process_frame
	_done = true
	say("DONE")
	get_tree().quit()

func _hunters_ready() -> bool:
	_hunters = _hunters.filter(func(h): return is_instance_valid(h) and h.is_inside_tree())
	if _hunters.size() < (1 if _rack == "1" else 2):
		return false
	for h in _hunters:
		if h.player_presence == null or not (h.hud.get_parent() is SubViewport) or h.get("_mp8_id_label") == null:
			return false
	return true

func shot(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	if _mode == "duckhunt":
		# Offline Bots hides a bot hunter's tile HUD (bot_ai.gd _drive_duck_hunter); a human hunter keeps it.
		for h in _hunters:
			if is_instance_valid(h):
				h.hud.visible = true
		_diag()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(name + ".png"))
	say("shot " + name)

func _duck_hunt() -> void:
	say("hunters %d, window %s" % [_hunters.size(), get_viewport().get_visible_rect().size])
	for h in _hunters:
		var vp: SubViewport = h.hud.get_parent()
		say("hunter %s tile %s, MAG/RATE layer parent %s" % [h.player_presence.network_name, vp.size, h._mp8_id_label.get_parent().get_parent().name])
	for i in 10:
		await shot("spawn_%02d" % i)
		await get_tree().create_timer(1.0).timeout
	await _prompts()
	await _mag_rate()
	await _seat_list()
	await _duck_names()
	_done = true
	say("DONE")

# Why a shot of a tile can come out blank: the HUD's state as the shot is taken.
func _diag() -> void:
	for h in _hunters:
		if not is_instance_valid(h):
			say("  hunter freed")
			continue
		var sp: Control = h.hud.get_node_or_null("sensitivity prompt")
		var lbl: Control = h._mp8_id_label
		say("  %s hud visible=%s in=%s | prompt in_tree_visible=%s alpha=%.2f rect=%s | label in_tree_visible=%s rect=%s" % [
			h.player_presence.network_name, h.hud.visible, h.hud.get_parent().name,
			sp.is_visible_in_tree() if sp else "none", sp.modulate.a if sp else -1.0, sp.get_global_rect() if sp else "",
			lbl.is_visible_in_tree(), lbl.get_global_rect()])

func _seat_list() -> void:
	var game := get_tree().current_scene
	var labels = game.get("_mp8_device_labels") if game != null else null
	if not (labels is Dictionary) or labels.is_empty():
		say("no seat list")
		return
	var column: Node = (labels.values()[0] as Node).get_parent()
	var home: Node = column.get_parent()
	var layer := CanvasLayer.new()
	layer.layer = 128
	get_tree().root.add_child(layer)
	column.reparent(layer, false)
	await get_tree().process_frame
	say("seat column %s visible_in_tree=%s" % [column.get_global_rect(), column.is_visible_in_tree()])
	for l in labels.values():
		say("seat row visible=%s rect=%s %s" % [l.visible, l.get_global_rect(), l.text])
	await shot("seats_today")
	column.reparent(home, false)
	layer.queue_free()
	# Candidate: the away seat's line in its own tile, under the tile's name tag.
	var tile_rows: Array = []
	for h in _hunters:
		var presence = h.player_presence
		if presence.local_controller_connected:
			continue
		var row := Label.new()
		row.text = presence.mp8_local_status_text()
		row.position = Vector2(8, 26)
		row.add_theme_font_override("font", load("res://fonts/Terminal F4.ttf"))
		row.add_theme_font_size_override("font_size", 16)
		row.add_theme_color_override("font_outline_color", Color.BLACK)
		row.add_theme_constant_override("outline_size", 4)
		row.modulate = Color(1.0, 0.55, 0.2)
		h.hud.add_child(row)
		tile_rows.append(row)
	await shot("seats_in_tile")
	for row in tile_rows:
		row.queue_free()

# The ducks' tile label at its longest: 6 ducks (8 players, 2 hunters) and 8, every name 7 letters (the name
# screen's most), in EN and both Spanish, built as duck_hunt.gd builds it.
func _duck_names() -> void:
	var label: Label = null
	for n in get_tree().root.find_children("*", "", true, false):
		var labels = n.get("_mp8_labels")
		if labels is Array and not labels.is_empty() and is_instance_valid(labels[0]):
			label = labels[0]
	if label == null:
		say("no duck tile label")
		return
	_own_locale = true
	var locale := TranslationServer.get_locale()
	var kept := label.text
	var names := ["BEATRIZ", "GABRIEL", "LEONARD", "MARCELA", "ANTONIO", "VALERIA", "CHARLIE", "JEREMIE"]
	for loc in ["EN", "ES", "ES_ES"]:
		TranslationServer.set_locale(loc)
		var head: String = NetworkManager.mp8_text("Ducks · ", "鸭群 · ", "鴨群 · ", "Corredores · ", "Presas · ")
		for count in [6, 8]:
			label.text = head + " / ".join(names.slice(0, count))
			await shot("ducknames_%d_%s" % [count, loc])
			say("ducknames %d %s: %d lines, label %s, text %s" % [count, loc, label.get_line_count(), label.size, label.get_minimum_size()])
			# Candidate: two even rows, the break between names.
			var half: int = (count + 1) / 2
			label.text = head + " / ".join(names.slice(0, half)) + "\n" + " / ".join(names.slice(half, count))
			await shot("ducknames_%d_%s_even" % [count, loc])
			say("ducknames %d %s even: %d lines" % [count, loc, label.get_line_count()])
	label.text = kept
	TranslationServer.set_locale(locale)
	_own_locale = false

func _mag_rate() -> void:
	await shot("mag_today")
	for h in _hunters:
		h._mp8_id_label.reparent(h.hud, false)
	for size in [26, 18, 14]:
		for h in _hunters:
			var lbl: RichTextLabel = h._mp8_id_label
			lbl.add_theme_font_size_override("normal_font_size", size)
			lbl.offset_left = -16.0 - size * 12.0
		await shot("mag_tile_%d" % size)
	for h in _hunters:
		var lbl: RichTextLabel = h._mp8_id_label
		lbl.text = lbl.text.replace("\n", "  ")
		lbl.offset_left = -16.0 - 14 * 24.0
	await shot("mag_tile_14_oneline")
	for h in _hunters:
		h._mp8_id_label.visible = false
	await shot("mag_none")

func _prompts() -> void:
	var api = _loader.registry("gamecube_support").get("api")
	for h in _hunters:
		h.checking_to_hide_sens_prompt = false
		h.sens_prompt_counting = false
		h.sens_prompt_full.visible = true
		h.sensitivity_prompt_parent.visible = true
		h.sens_prompt_slider_only.visible = false
		h.keyboard_sensitivity_prompt.visible = false
		h.controller_sensitivity_prompt.visible = true
		h.anim_sensitivity_prompt.play("show")
	await get_tree().create_timer(1.0).timeout
	for scale in [1.0, 0.6, 0.5, 0.45, 0.4]:
		for h in _hunters:
			h.hud.get_node("sensitivity prompt").scale = Vector2(scale, scale)
		await shot("prompt_%d" % int(scale * 100))
	if api == null or api.swapper == null:
		say("no gamecube_support api")
		return
	var glyphs: Dictionary = api.swapper.glyphs.get(api.config["art"], {})
	for h in _hunters:
		for r in h.controller_sensitivity_prompt.find_children("*", "TextureRect", true, false):
			if r.texture == api.swapper.proxies.get(LB):
				r.texture = glyphs.get("Dpad_left_wide", r.texture)
			elif r.texture == api.swapper.proxies.get(RB):
				r.texture = glyphs.get("Dpad_right_wide", r.texture)
	for scale in [0.6, 0.5, 0.45, 0.4]:
		for h in _hunters:
			h.hud.get_node("sensitivity prompt").scale = Vector2(scale, scale)
		await shot("prompt_gc_%d" % int(scale * 100))
	for h in _hunters:
		h.sens_prompt_full.visible = false
		h.sens_prompt_slider_only.visible = true
	await shot("prompt_gc_50_slider_and_buttons")
	for h in _hunters:
		h.sensitivity_prompt_parent.visible = false
	await shot("prompt_slider_only_40")

# ready fires while the intermission scene still adds its children, which refuses add_child there.
func _on_intro_ready() -> void:
	await get_tree().process_frame
	say("intro ready: %d vessels, %d hand positions, %d tags; %d players" % [
		_intro.vessels_in_main_rack.size(), _intro.hand_armature_parent_position_by_rack_index.size(),
		_intro.rack_nametags.size(), PlayerManager.player_presences.size()])
	if _rack == "dump":
		_dump(_intro.get_parent())
	if _rack in LAYOUTS:
		_extend(_intro, PlayerManager.player_presences.size())
	elif _rack in BUILT:
		_build(_intro, PlayerManager.player_presences.size())
	if OS.get_environment("MP8_PACE") != "":
		_intro.anim_scientist_ik.animation_started.connect(_on_ik_animation)
	if _rack == "ending":
		_ending.call_deferred()
		return
	_film_intro.call_deferred()

# compact: one block, a plain plate, 8 half-height bars and a 2x4 grid of half-size sockets; the arm at half size.
# decker: slots 4-7 on a full-size copy of the block, DECK_DROP below the original.
# stack: two copies of the block at STACK_SCALE, one above the other from the original's top; the arm to match.
# MP8_LIGHT=<energy> adds a fill light on the lower deck (decker, stack), which the scene's own light misses.
func _build(intro: Node, count: int) -> void:
	var root: Node = intro.get_parent()
	var intro2: Node = root.get_node("intermission intro2")
	var backing: Node3D = intro2.get_node(BACKING)
	var rig: Vector3 = intro.visual_parent_scientist_hand.global_position
	var tags: Array = intro.rack_nametags.duplicate()
	var tubes: Array = intro.vessels_in_main_rack.duplicate()
	var hands: Array = intro.hand_armature_parent_position_by_rack_index.duplicate()
	var bars: Array = BARS.map(func(b): return b.map(func(n): return intro2.get_node(n)))
	var sockets: Array = range(4).map(func(i): return intro2.get_node("fake vessel parent/real vessel%d" % i))
	var gx := func(n): return n.global_transform
	var tag_xf: Array = tags.map(gx)
	var lamp_xf: Array = tags.map(func(t): return t.get_child(0).global_transform)
	var tube_xf: Array = tubes.map(gx)
	var socket_xf: Array = sockets.map(gx)
	var bar_xf: Array = bars.map(func(b): return b.map(gx))
	intro.rack_nametags.clear()
	intro.vessels_in_main_rack.clear()
	intro.hand_armature_parent_position_by_rack_index.clear()
	var box: AABB = backing.global_transform * backing.get_aabb()
	var decks: Array = []
	if _rack == "decker":
		decks = [Transform3D.IDENTITY, Transform3D(Basis(), Vector3(0, -DECK_DROP, 0))]
	elif _rack == "stack":
		var top := Vector3(FRONT_X, box.end.y, box.get_center().z)
		for d in 2:
			var to := top - Vector3(0, d * (STACK_SCALE * box.size.y + STACK_GAP), 0)
			decks.append(Transform3D(Basis.from_scale(Vector3.ONE * STACK_SCALE), to - STACK_SCALE * top))
		_plate(intro2, backing, false)
	else:
		_plate(intro2, backing, true)
	if not decks.is_empty():
		var backing_xf: Transform3D = backing.global_transform
		var low: Node3D = backing.duplicate()
		low.name = BACKING + "_mp8_deck"
		intro2.add_child(low)
		backing.global_transform = decks[0] * backing_xf
		low.global_transform = decks[1] * backing_xf
		_fill_light(intro2, decks[1] * box.get_center(), OS.get_environment("MP8_LIGHT").to_float())
	var arm := {"compact": 0.5, "stack": STACK_SCALE}.get(_rack, 1.0) as float
	intro.hand_armature_parent.scale = Vector3.ONE * arm
	for k in count:
		var s := k % 4
		var bar_map: Transform3D
		var socket_map: Transform3D
		var tag_scale := 1.0
		if not decks.is_empty():
			bar_map = decks[k / 4]
			socket_map = bar_map
			tag_scale = STACK_SCALE if _rack == "stack" else 1.0
		else:
			# Bar k of 8 at half height in the original column; socket k at row k/2, column k%2.
			var c_old: Vector3 = tag_xf[s].origin
			var c_new := Vector3(c_old.x, tag_xf[0].origin.y + 0.05 - k * 0.1313, c_old.z)
			var squash := Basis.from_scale(Vector3(1, 0.5, 1))
			bar_map = Transform3D(squash, c_new - squash * c_old)
			var p: Vector3 = socket_xf[s].origin
			p.x = FRONT_X
			var row_y: float = tag_xf[0].origin.y - 0.0156 - (k / 2) * 0.2626
			var q := Vector3(FRONT_X, row_y, -0.2 if k % 2 == 0 else -0.6)
			socket_map = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), q - 0.5 * p)
			tag_scale = 0.5
			_recess(intro2, q)
		for j in 3:
			_copy(bars[s][j], k, bar_map * bar_xf[s][j])
		_copy(sockets[s], k, socket_map * socket_xf[s])
		var t: Node3D = _copy(tags[s], k, Transform3D.IDENTITY)
		var tag_origin: Vector3 = bar_map * tag_xf[s].origin
		if _rack == "compact":
			tag_origin.z = tag_xf[s].origin.z
		t.global_transform = Transform3D(tag_xf[s].basis.scaled(Vector3.ONE * tag_scale), tag_origin)
		(t.get_child(0) as Node3D).global_transform = bar_map * lamp_xf[s]
		var v: Node3D = _copy(tubes[s], k, socket_map * tube_xf[s])
		if k >= 4:
			intro.visuals_to_hide.append(v)
		intro.rack_nametags.append(t)
		intro.vessels_in_main_rack.append(v)
		# The arm scales about its own origin, so its origin goes where the socket map sends it.
		intro.hand_armature_parent_position_by_rack_index.append(socket_map * (rig + hands[s]) - rig)
	say("built %d slots (%s), arm %.2f, light %s" % [intro.vessels_in_main_rack.size(), _rack, arm, OS.get_environment("MP8_LIGHT")])

# No shadow, so the hand and tubes passing in front don't darken the deck.
func _fill_light(intro2: Node, centre: Vector3, energy: float) -> void:
	var light := OmniLight3D.new()
	light.name = "mp8_fill"
	light.light_energy = energy
	light.light_color = Color(0.8, 0.95, 0.9)
	light.omni_range = 3.5
	intro2.add_child(light)
	light.global_position = centre + Vector3(2.0, 0.3, 0)
	_fill = light

# Slot k < 4 moves the scene's own node; k >= 4 gets a copy beside it.
func _copy(n: Node3D, k: int, xf: Transform3D) -> Node3D:
	var c: Node3D = n
	if k >= 4:
		c = n.duplicate()
		c.name = "%s_mp8_%d" % [n.name, k]
		n.get_parent().add_child(c)
	c.global_transform = xf
	return c

# The backing has 4 bar holes and 4 socket recesses baked in, so compact covers it with a plain plate in its material;
# stack keeps the backings and puts the plate behind them, over the rack's hole they no longer fill.
func _plate(intro2: Node, backing: MeshInstance3D, cover: bool) -> void:
	var box: AABB = backing.global_transform * backing.get_aabb()
	var plate := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, box.size.y, box.size.z)
	plate.mesh = mesh
	plate.material_override = backing.get_active_material(0)
	intro2.add_child(plate)
	plate.global_position = Vector3(FRONT_X - (0.03 if cover else 0.05), box.get_center().y, box.get_center().z)
	backing.visible = not cover
	say("plate %s, material %s" % [box, plate.material_override])

# The plate's stand-in for a baked socket recess (0.46 m across at full size), so an empty socket shows.
func _recess(intro2: Node, centre: Vector3) -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.115
	mesh.bottom_radius = 0.115
	mesh.height = 0.01
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.025, 0.02)
	mat.roughness = 1.0
	mesh.material = mat
	disc.mesh = mesh
	intro2.add_child(disc)
	disc.global_transform = Transform3D(Basis(Vector3(0, 0, 1), -PI / 2), centre + Vector3(0.003, 0, 0))

# The panel mesh, local to rack tower main, for laying out cut boxes offline.
func _dump(root: Node) -> void:
	var main: MeshInstance3D = root.get_node("rack tower main")
	var arrays: Array = main.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := {"origin": [main.global_position.x, main.global_position.y, main.global_position.z],
		"surfaces": main.mesh.get_surface_count(), "format": main.mesh.surface_get_format(0),
		"verts": Array(verts).map(func(v): return [v.x, v.y, v.z]),
		"index": Array(arrays[Mesh.ARRAY_INDEX]),
		"has_uv2": arrays[Mesh.ARRAY_TEX_UV2] != null, "has_tangent": arrays[Mesh.ARRAY_TANGENT] != null,
		"tags": _intro.rack_nametags.map(func(t): return [t.global_position.x, t.global_position.y, t.global_position.z]),
		"vessels": _intro.vessels_in_main_rack.map(func(v): return [v.global_position.x, v.global_position.y, v.global_position.z]),
		"vessel_aabb": str((_intro.vessels_in_main_rack[0] as Node3D).find_children("*", "MeshInstance3D", true, false).map(func(m): return m.global_transform * m.get_aabb())),
		"rig": str(_intro.visual_parent_scientist_hand.global_position),
		"hands": str(_intro.hand_armature_parent_position_by_rack_index),
		"camera": str(root.get_node("camera main parent/camera sub parent/Camera3D").global_transform),
		"fill": []}
	# The panel has a hole where the bars and sockets are: every other mesh overlapping it, in world space.
	var hole := AABB(Vector3(0.2, 1.9, -1.3), Vector3(0.8, 1.3, 2.3))
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if m == main or m.mesh == null or not (m.global_transform * m.get_aabb()).intersects(hole):
			continue
		var entry := {"path": str(root.get_path_to(m)), "mesh": m.mesh.resource_name, "class": m.mesh.get_class(),
			"visible": m.is_visible_in_tree(), "layers": m.layers, "aabb": str(m.global_transform * m.get_aabb()),
			"surfaces": m.mesh.get_surface_count(), "xf": str(m.global_transform)}
		if m.mesh is ArrayMesh and m.mesh.get_surface_count() > 0:
			var a: Array = m.mesh.surface_get_arrays(0)
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			entry["count"] = pts.size()
			if pts.size() < 20000:
				entry["verts"] = Array(pts).map(func(v): var w: Vector3 = m.global_transform * v; return [w.x, w.y, w.z])
				entry["index"] = Array(a[Mesh.ARRAY_INDEX]) if a[Mesh.ARRAY_INDEX] != null else []
		out["fill"].append(entry)
	var f := FileAccess.open(_dir.path_join("panel.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	say("dumped %d verts, %d indices" % [verts.size(), out["index"].size()])
	for e in out["fill"]:
		say("  fill %s '%s' %s visible=%s layers=%d count=%s aabb %s" % [e["path"], e["mesh"], e["class"], e["visible"], e["layers"], e.get("count", "-"), e["aabb"]])

# Every layout builds slots 0..count-1 from the scene's four (tags under rack tower main/nametags,
# tubes at the root, hand positions local to the scientist's rig, which has no rotation).
func _extend(intro: Node, count: int) -> void:
	var root: Node = intro.get_parent()
	var main: Node3D = root.get_node("rack tower main")
	var rig: Vector3 = intro.visual_parent_scientist_hand.global_position
	var tags: Array = intro.rack_nametags.duplicate()
	var tubes: Array = intro.vessels_in_main_rack.duplicate()
	var hands: Array = intro.hand_armature_parent_position_by_rack_index.duplicate()
	var tag_xf: Array = tags.map(func(t): return t.global_transform)
	var tube_xf: Array = tubes.map(func(v): return v.global_transform)
	intro.rack_nametags.clear()
	intro.vessels_in_main_rack.clear()
	intro.hand_armature_parent_position_by_rack_index.clear()
	if _rack == "half":
		for t in tags:
			t.reparent(root, true)
	for k in count:
		var t: Node3D = tags[k] if k < 4 else tags[0].duplicate()
		var v: Node3D = tubes[k] if k < 4 else tubes[0].duplicate()
		if k >= 4:
			t.name = "name%d" % k
			tags[0].get_parent().add_child(t)
			v.name = "vessel in main rack%d" % k
			tubes[0].get_parent().add_child(v)
			intro.visuals_to_hide.append(v)
		var place: Array = _place(k, root, main, rig, tag_xf, tube_xf, hands)
		t.global_transform = place[0]
		v.global_transform = place[1]
		intro.rack_nametags.append(t)
		intro.vessels_in_main_rack.append(v)
		intro.hand_armature_parent_position_by_rack_index.append(place[2])
	if _rack == "half":
		_half_racks(root, main)
	elif _rack == "neighbour":
		for l in root.get_node("intermission intro2/fake rack tower4").find_children("*", "Label3D", true, false):
			l.visible = false
	say("extended to %d (%s)" % [intro.vessels_in_main_rack.size(), _rack])

# [tag transform, tube transform, hand position in the rig] for slot k.
func _place(k: int, root: Node, main: Node3D, rig: Vector3, tag_xf: Array, tube_xf: Array, hands: Array) -> Array:
	if _rack == "squeeze":
		# Two per bar and two per socket, smaller.
		var s := k / 2
		var up := 0.032 if k % 2 == 0 else -0.032
		var side := Vector3(0, 0, 0.1 if k % 2 == 0 else -0.1)
		var t: Transform3D = tag_xf[s]
		t = Transform3D(t.basis.scaled(Vector3.ONE * 0.4), t.origin + Vector3(0.01, up, 0))
		var v: Transform3D = tube_xf[s]
		v = Transform3D(v.basis.scaled(Vector3.ONE * 0.5), v.origin + side)
		return [t, v, hands[s] + side]
	if _rack == "half":
		# Two half-size copies of the slot block side by side, over the original block.
		var s := k % 4
		var c := HALF_CENTER + Vector3(0, 0, HALF_SHIFT if k < 4 else -HALF_SHIFT)
		var t: Transform3D = tag_xf[s]
		t = Transform3D(t.basis.scaled(Vector3.ONE * 0.5), c + (t.origin - HALF_CENTER) * 0.5)
		var v: Transform3D = tube_xf[s]
		v = Transform3D(v.basis.scaled(Vector3.ONE * 0.5), c + (v.origin - HALF_CENTER) * 0.5)
		return [t, v, c + (rig + hands[s] - HALF_CENTER) * 0.5 - rig]
	# neighbour: slots 4-7 on fake rack tower4, mapped through its first filler tag and its turn.
	if k < 4:
		return [tag_xf[k], tube_xf[k], hands[k]]
	var s := k - 4
	var fake: Node3D = root.get_node("intermission intro2/fake rack tower4")
	var anchor: Vector3 = fake.find_children("*", "Label3D", true, false)[0].global_position
	var turn: Basis = fake.global_basis.orthonormalized() * main.global_basis.orthonormalized().inverse()
	var from: Vector3 = tag_xf[0].origin
	var map := func(p: Vector3) -> Vector3: return anchor + turn * (p - from)
	var t: Transform3D = tag_xf[s]
	var v: Transform3D = tube_xf[s]
	return [Transform3D(turn * t.basis, map.call(t.origin)), Transform3D(turn * v.basis, map.call(v.origin)), map.call(rig + hands[s]) - rig]

func _half_racks(root: Node, main: Node3D) -> void:
	for side in [HALF_SHIFT, -HALF_SHIFT]:
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.mesh = main.mesh
		root.add_child(copy)
		var c := HALF_CENTER + Vector3(0, 0, side)
		copy.global_transform = Transform3D(main.global_basis.scaled(Vector3.ONE * 0.5), c + (main.global_position - HALF_CENTER) * 0.5)
	main.visible = false

# Counts game seconds, not wall time, so a run under the Movie Maker (slower than real time) films the same span.
# Each log line carries the frame drawn, for cutting the recording.
func _film_intro() -> void:
	var i := 0
	var explored := false
	var swept := OS.get_environment("MP8_SWEEP") != "1"
	var outro_played := false
	while i < 50 and is_instance_valid(_intro):
		if _rack == "explore" and not explored and _intro.vessel_to_insert_index >= 4:
			explored = true
			await _explore()
		if _rack == "outro" and not outro_played and _intro.vessel_to_insert_index >= PlayerManager.player_presences.size():
			outro_played = true
			_outro()
		if not swept and _intro.vessel_to_insert_index >= 5:
			swept = true
			await _sweep()
		await shot("intro_%02d" % i)
		say("  t=%d index=%d frame=%d" % [i, _intro.vessel_to_insert_index, Engine.get_frames_drawn()])
		i += 1
		await get_tree().create_timer(1.0).timeout
	if is_instance_valid(_intro):
		say("tubes visible: %s" % [_intro.vessels_in_main_rack.map(func(v): return v.visible)])
	_done = true
	say("DONE")

# The session end's camera move over the rack, right after the intro: a test launch is a custom game, whose session
# end exits before its outro. The session end lights every player's tag first, as here.
func _outro() -> void:
	for i in PlayerManager.player_presences.size():
		var tag = _intro.rack_nametags[i]
		tag.set_nametag_text(PlayerManager.player_presences.values()[i].network_name.to_upper())
		tag.show_nametag()
	_intro.visual_parent_scientist_hand.visible = false
	_intro.anim_intermission_cam.play("outro")
	say("outro at frame %d" % Engine.get_frames_drawn())

# The session end's text with every seat ranked in seat order: the end screen's own RPC, called on this
# peer only. Each name is 7 letters, the most a local name has, and wide.
func _ending() -> void:
	var se = _intro.intermission_manager.screen_session_end
	var ids: Array = PlayerManager.player_presences.keys()
	for i in ids.size():
		PlayerManager.player_presences[ids[i]].network_name = "WM%dWMWM" % (i + 1)
		if OS.get_environment("MP8_LONG_NAMES") != "":
			PlayerManager.player_presences[ids[i]].network_name = "SteamPlayerName%d_LONG" % (i + 1)
	var losers: Array[int] = []
	for i in range(1, ids.size()):
		losers.append(ids[i])
	se.set_session_end_data(ids[0], losers, 0, 0, false)
	# Mid-intro the ready-up screen is drawn over the end screen; the end screen goes on top.
	var parent: Control = se.session_end_parent
	parent.get_parent().move_child(parent, -1)
	var screen: Viewport = parent.get_viewport()
	for i in 34:
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		for k in se.lines.size():
			var l = se.lines[k]
			if l.label.text != "":
				say("t%02d line %d '%s' text %d of %d px" % [i, k, l.label.text, int(l.label.get_minimum_size().x), int(l.label.size.x)])
		screen.get_texture().get_image().save_png(_dir.path_join("ending_screen_%02d.png" % i))
		await shot("ending_room_%02d" % i)
	_done = true
	say("DONE")

# Mid-intro, the fill light's energy and (stack) the camera's pull-back, one shot each.
func _sweep() -> void:
	for e in [0.0, 0.15, 0.3, 0.5, 0.8]:
		if _fill != null:
			_fill.light_energy = e
		await shot("sweep_light_%02d" % int(e * 10))
	if _rack == "stack":
		var sub: Node3D = _intro.get_parent().get_node("camera main parent/camera sub parent")
		_sweeping = true
		for v in [Vector3(0, -0.3, 0.5), Vector3(0, -0.3, 0.6), Vector3(0, -0.35, 0.8)]:
			sub.position = v
			await shot("sweep_view_%d_%d" % [int(v.y * -100), int(v.z * 10)])
		_sweeping = false
		_panned = Vector3(9, 9, 9)
	if _fill != null:
		_fill.light_energy = OS.get_environment("MP8_LIGHT").to_float()

func _explore() -> void:
	var root: Node = _intro.get_parent()
	for n in ["rack tower main", "intermission intro2/fake rack tower3", "intermission intro2/fake rack tower4"]:
		var m = root.get_node_or_null(n)
		if m is MeshInstance3D:
			var box: AABB = m.global_transform * m.get_aabb()
			say("%s at %s, box %s .. %s" % [n, m.global_position, box.position, box.end])
			for t in m.find_children("*", "Label3D", true, false):
				say("  tag %s '%s' at %s" % [t.name, t.text, t.global_position])
	for k in _intro.vessels_in_main_rack.size():
		say("vessel %d at %s" % [k, _intro.vessels_in_main_rack[k].global_position])
	var sub: Node3D = root.get_node("camera main parent/camera sub parent")
	var home: Vector3 = sub.position
	for step in [["back1", Vector3(0, 0, 1.0)], ["back2", Vector3(0, 0, 2.0)], ["back3", Vector3(0, 0, 3.0)],
			["right1_5", Vector3(1.5, 0, 0)], ["right3", Vector3(3.0, 0, 0)], ["right3_back1_5", Vector3(3.0, 0, 1.5)]]:
		sub.position = home + step[1]
		await shot("explore_" + step[0])
	sub.position = home

# Beep preview (MP8_BEEP=semitone|major|whole): the name tag's boot beep rises with each tube, in semitones above the
# middle of the game's random 0.30-0.34. The game sets its pitch just before playing it, so this runs late in the
# frame (process_priority) and overwrites it while it plays.
const BEEP_STEPS := {"semitone": [0, 1, 2, 3, 4, 5, 6, 7], "major": [0, 2, 4, 5, 7, 9, 11, 12], "whole": [0, 2, 4, 6, 8, 10, 12, 14]}
const BEEP_BASE := 0.32

func _beep() -> void:
	var steps: Array = BEEP_STEPS.get(OS.get_environment("MP8_BEEP"), [])
	if steps.is_empty() or not is_instance_valid(_intro):
		return
	var speaker: AudioStreamPlayer = _intro.speaker_intro_show_nametag
	var k: int = clampi(_intro.vessel_to_insert_index, 0, steps.size() - 1)
	if speaker.playing:
		speaker.pitch_scale = BEEP_BASE * pow(2.0, steps[k] / 12.0)

var _insert_clock := -1.0
# Pace preview (MP8_PACE=<seconds per insert>): the game waits a fixed 3 s per insert in its own coroutine, so the
# preview speeds game time only in each insert's idle tail, after its 1.63 s animation.
func _on_ik_animation(anim: StringName) -> void:
	if anim == &"insert vessel":
		_insert_clock = 0.0

func _pace(delta: float) -> void:
	if _insert_clock < 0.0:
		return
	if not is_instance_valid(_intro) or _intro.vessel_to_insert_index >= PlayerManager.player_presences.size():
		Engine.time_scale = 1.0
		_insert_clock = -1.0
		return
	_insert_clock += delta
	var pace := OS.get_environment("MP8_PACE").to_float()
	Engine.time_scale = 1.0 if _insert_clock < INSERT_ANIM else (3.0 - INSERT_ANIM) / (pace - INSERT_ANIM)

var _panned := Vector3.ZERO
var _sweeping := false
# The camera's free sub parent (axes: right, up, back), checked every frame. neighbour: inserts 5-8 on the next
# panel, 1.5 m right. decker: inserts 5-7 on the lower deck, then the last pulled back so both decks show.
# stack: pulled back the whole intro (MP8_VIEW=down,back[,right]). All go home for intro3.
func _pan(index: int) -> void:
	if _sweeping:
		return
	var want := Vector3.ZERO
	if _rack == "neighbour" and index >= 4 and index < 8:
		want = Vector3(1.5, 0, 0)
	elif _rack == "decker" and index >= 4 and index < 7:
		want = Vector3(0, -DECK_DROP, 0)
	elif _rack == "decker" and index == 7:
		want = Vector3(0, -DECK_DROP / 2, DECK_WIDE)
	elif _rack == "stack" and index < 8:
		var view := (OS.get_environment("MP8_VIEW") if OS.get_environment("MP8_VIEW") != "" else "0.3,0.6").split(",")
		want = Vector3(view[2].to_float() if view.size() > 2 else 0.0, -view[0].to_float(), view[1].to_float())
	if want == _panned:
		return
	_panned = want
	var sub: Node3D = _intro.get_parent().get_node("camera main parent/camera sub parent")
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(sub, "position", want, 0.8)

# --- hide: which living players a slammed press hides ---

const SLAM_Y := 1.355           # junk_platform_compactor.gd tweens the press here under its holder
const FADE_TO := 0.7            # transparency at the shipped opacity 0.3
const FADE_IN_AFTER := 0.6      # the slam's 0.1 s, then the build's 0.5 s delay
const FADE_IN_TIME := 0.3
var _hm: Node = null
var _hide_rule := "body"
var _hide_back := "r1"
var _presses := {}              # press -> {slam, alpha, hid, empty_since, last, ever}
var _drive_hold := false
var _deck_of := {}              # player -> deck
var _pix_n := 0
var _clock := 0.0
var _cover := {}                # deck -> [press deck, standing spots covered, the most covered spot, a clear spot]

# Game time, so a Movie Maker take runs the candidate's fade at its speed.
func _now() -> float:
	return _clock

func _hide() -> void:
	var mg := _junk
	_junk = null
	_hm = mg
	_hide_rule = _rack if _rack != "" else "body"
	_hide_back = _tags if _tags != "" else "r1"
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.frame_pre_draw.connect(_drive_fade)
	# A client starts at the spawn, before the countdown.
	await _wait(3.0 if multiplayer.is_server() else 6.0)
	var cam := get_viewport().get_camera_3d()
	say("camera %s fov %.1f, viewport %s, rule %s, back %s, seats %d, decks %d, radius %.1f" % [cam.global_position,
		cam.fov, get_viewport().get_visible_rect().size, _hide_rule, _hide_back, PlayerManager.player_presences.size(),
		mg.platforms.size(), mg.junk_handler.platform_radius])
	var decks: Array = mg.platforms.duplicate()
	decks.sort_custom(func(a, b): return a.global_position.distance_to(cam.global_position) < b.global_position.distance_to(cam.global_position))
	for p in mg.players_node.get_children():
		var best = null
		for d in decks:
			if best == null or _hdist(d, p) < _hdist(best, p):
				best = d
		_deck_of[p] = best
	for d in decks:
		var who = _owner_of(d)
		say("deck %d at %s, %.1f from the camera: %s%s" % [mg.platforms.find(d), d.global_position,
			d.global_position.distance_to(cam.global_position), _pname(who) if who else "nobody",
			"" if who == null or _alive(who) else " (dead)"])
	await _survey(decks, cam)
	# The press that covers the most of a living player's deck, from the survey.
	var pick_f = null
	var target = null
	var most := 0
	for e in _cover:
		var who = _owner_of(e)
		var d = _cover[e][0]
		if who != null and _alive(who) and _owner_of(d) != null and _cover[e][1] > most:
			most = _cover[e][1]
			pick_f = d
			target = who
	if pick_f == null:
		say("FAIL no press covers a living player's deck")
	else:
		var c: Node = pick_f.compactor
		var e = _deck_of[target]
		say("staging: deck %d's press over %s's deck %d (%d standing spots)" % [mg.platforms.find(pick_f), _pname(target),
			mg.platforms.find(e), most])
		if OS.get_environment("MP8_HIDE_TAKE") != "":
			await _take(pick_f, e)
			_done = true
			if GameManager.local_game:
				get_tree().quit()
			return
		await shot("0_before")
		_slam(pick_f)
		await _wait(0.3)
		await shot("1_slammed")
		await _wait(1.2)
		await shot("2_after")
		await _measure(c, cam, "after")
		for m in [["a_clear", _cover[e][3]], ["b_behind", _cover[e][2]]]:
			if m[1] == null or not _alive(target):
				say("%s: skipped" % m[0])
				continue
			await _hold(target, m[1], 1.0)
			say("%s: %s at %s, covered by body %s, deck %s" % [m[0], _pname(target), m[1],
				_names(_hidden(c, cam, "body")), _names(_hidden(c, cam, "deck"))])
			await _pair(m[0], c, target)
		# A back press over nobody: its own deck collapses with its player.
		var back = null
		for i in range(decks.size() - 1, -1, -1):
			var d = decks[i]
			if d.visible and d != e and d != pick_f and _owner_of(d) != null and _alive(_owner_of(d)) and not _cover_by(d):
				back = d
				break
		if back != null:
			_slam(back)
			await _wait(1.5)
			say("c_nobody: deck %d's press covers body %s, deck %s" % [mg.platforms.find(back),
				_names(_hidden(back.compactor, cam, "body")), _names(_hidden(back.compactor, cam, "deck"))])
			await _pair("c_nobody", back.compactor, null)
		say("watching 6 s")
		await _wait(6.0)
		await shot("4_later")
		if _alive(target):
			var t0 := _now()
			_slam(e)
			for at in [0.15, 0.3, 0.45, 0.7, 0.9, 1.2, 1.5, 2.0]:
				await _wait(maxf(0.0, at - (_now() - t0)))
				await shot("5_dead_%03d" % int(at * 100))
			await _wait(2.0)
		else:
			say("the target died before the staged death")
	_log_presses(mg, "end")
	for c in _presses:
		say("press %s: transparency %.2f, hides %s" % [c.name, _presses[c]["alpha"], _names(_presses[c]["hid"])])
	say("DONE")
	_done = true
	if GameManager.local_game:
		get_tree().quit()

# Each press lowered to its slam height in turn, its kill area off, for two physics frames: the decks and
# standing bodies its collider covers from the camera. Nothing is drawn lowered (no shot is taken).
func _survey(decks: Array, cam: Camera3D) -> void:
	for d in decks:
		if not d.visible or d.compactor == null:
			continue
		var c: Node = d.compactor
		var y0: float = c.visual.position.y
		c.area.monitoring = false
		c.visual.position.y = SLAM_Y
		await get_tree().physics_frame
		await get_tree().physics_frame
		var bodies: Array = c.find_children("*", "StaticBody3D", true, false)
		var space := cam.get_world_3d().direct_space_state
		var parts: PackedStringArray = []
		for e in decks:
			if e == d:
				continue
			var who = _owner_of(e)
			var dp := _deck_points(e)
			var nd := _rays_blocked(space, cam.global_position, dp, bodies)
			var nb := 0
			var ns := 0
			if who != null and _alive(who):
				var bs := _body_samples(who)
				ns = bs.size()
				nb = _rays_blocked(space, cam.global_position, bs, bodies)
			var spots := 0
			var covered := 0
			if nd > 0:
				var r: float = _hm.junk_handler.platform_radius
				for ring in [0.0, 0.3, 0.55, 0.8]:
					for k in (1 if ring == 0.0 else 16):
						var a := TAU * k / 16.0
						var at: Vector3 = e.global_position + Vector3(sin(a) * r * ring, 0.0, cos(a) * r * ring)
						spots += 1
						if _rays_blocked(space, cam.global_position, [at + Vector3(0, 0.4, 0), at + Vector3(0, 1.0, 0), at + Vector3(0, 1.6, 0)], bodies) > 0:
							covered += 1
			if covered > 0 and covered > (_cover[e][1] if _cover.has(e) else 0):
				_cover[e] = [d, covered, _spot(e, space, cam, bodies, true), _spot(e, space, cam, bodies, false)]
			if nd > 0 or nb > 0:
				parts.append("deck %d (%s) %d/%d, standing spots %d/%d, body now %d/%d" % [_hm.platforms.find(e),
					_pname(who) if who else "nobody", nd, dp.size(), covered, spots, nb, ns])
		say("survey: deck %d's press covers %s" % [_hm.platforms.find(d), "; ".join(parts) if not parts.is_empty() else "nothing"])
		c.visual.position.y = y0
		await get_tree().physics_frame
		c.area.monitoring = true

# For a recording: the press slams, fades over the player, and 2.5 s later the player's own deck collapses,
# so the press turns solid again by the candidate's timing. Each step's drawn frame is logged.
func _take(pick_f, e) -> void:
	await _wait(1.0)
	await shot("t_0_before")
	_slam(pick_f)
	await _wait(0.3)
	await shot("t_1_slammed")
	await _wait(1.5)
	await shot("t_2_faded")
	await _wait(0.7)
	if _owner_of(e) == null or not _alive(_owner_of(e)):
		say("FAIL the target died before the staged death")
		return
	_slam(e)
	await _wait(3.0)
	say("take end, frame %d" % Engine.get_process_frames())

func _cover_by(d) -> bool:
	for e in _cover:
		if _cover[e][0] == d:
			return true
	return false

# The deck spot most covered by the press (most of three rays blocked), or the one farthest from any
# covered spot with none blocked.
func _spot(e, space, cam: Camera3D, bodies: Array, covered: bool):
	var r: float = _hm.junk_handler.platform_radius
	var best = null
	var best_n := 0 if covered else 99
	for ring in [0.0, 0.3, 0.55, 0.8]:
		for k in (1 if ring == 0.0 else 16):
			var a := TAU * k / 16.0
			var at: Vector3 = e.global_position + Vector3(sin(a) * r * ring, 0.0, cos(a) * r * ring)
			var n := _rays_blocked(space, cam.global_position, [at + Vector3(0, 0.4, 0), at + Vector3(0, 1.0, 0), at + Vector3(0, 1.6, 0)], bodies)
			if (covered and n > best_n) or (not covered and n == 0 and best == null):
				best_n = n
				best = at + Vector3(0, 0.1, 0)
	if not covered:
		# The clear spot farthest from the press's deck, so the body stands well out of its cover.
		var far = null
		for ring in [0.3, 0.55]:
			for k in 16:
				var a := TAU * k / 16.0
				var at: Vector3 = e.global_position + Vector3(sin(a) * r * ring, 0.0, cos(a) * r * ring)
				if _rays_blocked(space, cam.global_position, [at + Vector3(0, 0.4, 0), at + Vector3(0, 1.0, 0), at + Vector3(0, 1.6, 0)], bodies) == 0:
					if far == null or at.distance_to(cam.global_position) > far.distance_to(cam.global_position):
						far = at
		if far != null:
			best = far + Vector3(0, 0.1, 0)
	return best

func _hold(p, at: Vector3, secs: float) -> void:
	var t1 := _now()
	while _now() - t1 < secs:
		await get_tree().physics_frame
		if not _alive(p):
			return
		p.global_position = at
		p.velocity = Vector3.ZERO

# The same paused frame with the press solid and faded (the shipped 0.3 opacity), and the target's
# covered pixels.
func _pair(tag: String, c: Node, target) -> void:
	_drive_hold = true
	get_tree().paused = true
	var geo := _press_geo(c)
	var saved: Array = geo.map(func(g): return g.transparency)
	for look in [["solid", 0.0], ["faded", FADE_TO]]:
		for g in geo:
			g.transparency = look[1]
		var im := await _grab()
		im.save_png(_dir.path_join("%s_%s.png" % [tag, look[0]]))
		say("shot %s_%s" % [tag, look[0]])
	for i in geo.size():
		geo[i].transparency = saved[i]
	get_tree().paused = false
	_drive_hold = false
	if target != null:
		var cam := get_viewport().get_camera_3d()
		await _pixel_test(c, cam, [target])

func _slam(d) -> void:
	_presses[d.compactor] = {"slam": _now(), "alpha": 0.0, "hid": [], "empty_since": -1.0, "last": _now(), "ever": false}
	say("collapse deck %d (%s), frame %d" % [_hm.platforms.find(d), _pname(_owner_of(d)) if _owner_of(d) else "nobody",
		Engine.get_process_frames()])
	d.collapse_rpc.rpc()

func _hdist(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()

func _owner_of(d):
	for p in _deck_of:
		if is_instance_valid(p) and _deck_of[p] == d:
			return p
	return null

func _pname(p) -> String:
	return p.player_presence.network_name if p.player_presence else str(p.name)

func _names(ps: Array) -> String:
	return "[" + ", ".join(ps.map(func(p): return _pname(p))) + "]"

# Living on every peer: kill_rpc hides the visuals and moves the body to y -999; a fall keeps them shown.
func _alive(p) -> bool:
	return is_instance_valid(p) and p.visuals.visible and p.global_position.y > -50.0

func _press_geo(c: Node) -> Array:
	var out: Array = []
	var geo: Array = c.find_children("*", "GeometryInstance3D", true, false)
	geo.append(c)
	for g in geo:
		if not g is GPUParticles3D and g.layers != 0 and g.visible:
			out.append(g)
	return out

func _rect_of(points: Array, cam: Camera3D) -> Rect2:
	var r := Rect2()
	var first := true
	for w in points:
		if cam.is_position_behind(w):
			continue
		var s := cam.unproject_position(w)
		if first:
			r = Rect2(s, Vector2.ZERO)
			first = false
		else:
			r = r.expand(s)
	return r

func _corners(aabb: AABB, xf: Transform3D) -> Array:
	var out: Array = []
	for i in 8:
		out.append(xf * aabb.get_endpoint(i))
	return out

func _body_points(p) -> Array:
	var pts: Array = []
	for g in p.visuals.find_children("*", "GeometryInstance3D", true, false):
		if g.is_visible_in_tree():
			pts.append_array(_corners(g.get_aabb(), g.global_transform))
	return pts

func _deck_points(d) -> Array:
	var r: float = _hm.junk_handler.platform_radius
	var c: Vector3 = d.global_position
	var pts: Array = [c, c + Vector3(0, 3.0, 0)]
	for k in 16:
		var a := TAU * k / 16.0
		for h in [0.0, 3.0]:
			pts.append(c + Vector3(sin(a) * r, h, cos(a) * r))
			if k % 2 == 0:
				pts.append(c + Vector3(sin(a) * r * 0.5, h, cos(a) * r * 0.5))
	return pts

# Living players whose body or deck meets a press's screen rect: a superset of those it covers.
func _hidden_rect(c: Node, cam: Camera3D, rule: String) -> Array:
	var pieces: Array = []
	for g in _press_geo(c):
		pieces.append(_rect_of(_corners(g.get_aabb(), g.global_transform), cam))
	var out: Array = []
	for p in _deck_of:
		if not _alive(p) or _deck_of[p].compactor == c:
			continue
		var r := _rect_of(_body_points(p) if rule == "body" else _deck_points(_deck_of[p]), cam)
		for piece in pieces:
			if piece.intersects(r):
				out.append(p)
				break
	return out

# Rays from the camera to points on each living player's body and deck, against the press's own collider.
func _measure(c: Node, cam: Camera3D, tag: String) -> void:
	await get_tree().physics_frame
	var bodies: Array = c.find_children("*", "StaticBody3D", true, false)
	var space := cam.get_world_3d().direct_space_state
	var parts: PackedStringArray = []
	for p in _deck_of:
		if not _alive(p) or _deck_of[p].compactor == c:
			continue
		var body_pts := _body_samples(p)
		var deck_pts := _deck_points(_deck_of[p])
		var nb := _rays_blocked(space, cam.global_position, body_pts, bodies)
		var nd := _rays_blocked(space, cam.global_position, deck_pts, bodies)
		if nb > 0 or nd > 0:
			parts.append("%s body %d/%d deck %d/%d" % [_pname(p), nb, body_pts.size(), nd, deck_pts.size()])
	say("%s %s rays: %s; rects body %s deck %s" % [tag, c.name, ", ".join(parts) if not parts.is_empty() else "none",
		_names(_hidden_rect(c, cam, "body")), _names(_hidden_rect(c, cam, "deck"))])

# 15 points through the body's box, at five heights and three across.
func _body_samples(p) -> Array:
	var bp := _body_points(p)
	if bp.is_empty():
		return []
	var aabb := AABB(bp[0], Vector3.ZERO)
	for w in bp:
		aabb = aabb.expand(w)
	var out: Array = []
	for fy in [0.1, 0.3, 0.5, 0.7, 0.9]:
		for fx in [0.2, 0.5, 0.8]:
			out.append(aabb.position + Vector3(aabb.size.x * fx, aabb.size.y * fy, aabb.size.z * 0.5))
	return out

# Living players the press's collider covers from the camera, even partly: any ray from the camera to a
# point on the body (or the deck) that meets the press first.
func _hidden(c: Node, cam: Camera3D, rule: String) -> Array:
	var bodies: Array = c.find_children("*", "StaticBody3D", true, false)
	var space := cam.get_world_3d().direct_space_state
	var out: Array = []
	for p in _hidden_rect(c, cam, rule):
		var pts: Array = _body_samples(p) if rule == "body" else _deck_points(_deck_of[p])
		if _rays_blocked(space, cam.global_position, pts, bodies) > 0:
			out.append(p)
	return out

func _rays_blocked(space: PhysicsDirectSpaceState3D, from: Vector3, pts: Array, bodies: Array) -> int:
	var n := 0
	for to in pts:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		var excl: Array[RID] = []
		for i in 8:
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			if hit.collider in bodies:
				n += 1
				break
			excl.append(hit.rid)
	return n

# Paused, three frames per player: the press hidden, then the player hidden too, then the press solid.
# The player's pixels are those the second frame changes; the hidden ones, those the press's frame changes.
func _pixel_test(c: Node, cam: Camera3D, players: Array) -> void:
	_drive_hold = true
	get_tree().paused = true
	var geo := _press_geo(c)
	var saved: Array = geo.map(func(g): return g.transparency)
	for p in players:
		if not _alive(p):
			say("pixels %s: dead before the test" % _pname(p))
			continue
		var r := _rect_of(_body_points(p), cam).grow(4)
		for g in geo:
			g.visible = false
		var a := await _grab()
		p.visuals.visible = false
		var b := await _grab()
		p.visuals.visible = true
		for g in geo:
			g.visible = true
			g.transparency = 0.0
		var cc := await _grab()
		_pix_n += 1
		for pair in [["a", a], ["b", b], ["c", cc]]:
			pair[1].save_png(_dir.path_join("pix%d_%s_%s.png" % [_pix_n, _pname(p), pair[0]]))
		var px := 0
		var hid := 0
		for y in range(maxi(0, int(r.position.y)), mini(a.get_height(), int(r.end.y))):
			for x in range(maxi(0, int(r.position.x)), mini(a.get_width(), int(r.end.x))):
				var ca := a.get_pixel(x, y)
				if _differs(ca, b.get_pixel(x, y)):
					px += 1
					if _differs(ca, cc.get_pixel(x, y)):
						hid += 1
		say("pixels %s behind %s: %d of %d hidden (%.0f%%), rect %s" % [_pname(p), c.name, hid, px,
			100.0 * hid / maxf(1.0, px), r])
	for i in geo.size():
		geo[i].transparency = saved[i]
	get_tree().paused = false
	_drive_hold = false

func _differs(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06

func _grab() -> Image:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

# Each slammed press's transparency by the candidate rule, set just before the frame is drawn, after the
# build's own fade tween has run.
func _drive_fade() -> void:
	if _drive_hold or not is_instance_valid(_hm):
		return
	var cam := get_viewport().get_camera_3d()
	var now := _now()
	for c in _presses:
		if not is_instance_valid(c):
			continue
		var st: Dictionary = _presses[c]
		var dt: float = now - st["last"]
		st["last"] = now
		var was: float = st["alpha"]
		var on: bool = now - st["slam"] >= FADE_IN_AFTER
		if on and now >= st.get("next", 0.0) and _hide_rule != "build":
			st["next"] = now + 0.1
			for rule in ["body", "deck"]:
				var h := _hidden(c, cam, rule)
				if _names(h) != _names(st.get(rule, [])):
					say("t+%.2f %s covers %s by %s" % [now - st["slam"], c.name, _names(h), rule])
				st[rule] = h
		var hid: Array = st.get("deck" if _hide_rule == "deck" else "body", []) if on else []
		if _hide_rule == "build":
			# The build fades by its own rule: only read it.
			var geo := _press_geo(c)
			var now_t: float = geo[0].transparency if not geo.is_empty() else 0.0
			var end_t := -1.0
			if now_t <= 0.001:
				end_t = 0.0
			elif now_t >= FADE_TO - 0.001:
				end_t = FADE_TO
			if end_t >= 0.0 and end_t != st["alpha"]:
				say("t+%.2f %s transparency %.2f (the build), frame %d" % [now - st["slam"], c.name, end_t, Engine.get_process_frames()])
				st["alpha"] = end_t
			continue
		var want: float = 0.0
		if on and (_hide_rule == "all" or not hid.is_empty()):
			want = FADE_TO
			st["empty_since"] = -1.0
			st["ever"] = true
		elif st["ever"] and st["empty_since"] < 0.0:
			st["empty_since"] = now
		st["hid"] = hid
		var rate: float = FADE_TO / FADE_IN_TIME
		if want < st["alpha"]:
			rate = FADE_TO / (1.0 if _hide_back == "r3" else 0.3)
			if _hide_back == "r2" and now - st["empty_since"] < 0.5:
				rate = 0.0
		st["alpha"] = move_toward(st["alpha"], want, rate * dt)
		if (was == 0.0) != (st["alpha"] == 0.0) or (was == FADE_TO) != (st["alpha"] == FADE_TO):
			say("t+%.2f %s transparency %.2f, frame %d" % [now - st["slam"], c.name, st["alpha"], Engine.get_process_frames()])
		for g in _press_geo(c):
			g.transparency = st["alpha"]
