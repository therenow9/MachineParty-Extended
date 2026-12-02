extends Node

# Dev-only, windowed: Offline Bots' BOTS screen in the local lobby as Better Couch Lobby leaves it
# when it opens, then with the focus on each of its buttons. Shots go to
# %TEMP%/machine-party-tests/cl_bots_render/. Seats bots with add_bot, never SAVE, so Offline Bots'
# config file is left as it was.

const LOBBY := "res://scenes/local_lobby/local_lobby.tscn"
const PADS := [120, 121]
const BOTS := 4

var fails := 0
var out: FileAccess
var windowed := false

func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/cl_bots_render/result.txt"), FileAccess.WRITE)
	out.store_line(msg)
	out.flush()

func ok(label: String, cond, extra = "") -> void:
	if not cond: fails += 1
	say("%s %s  %s" % ["PASS" if cond else "FAIL", label, str(extra)])

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _mod_ready(_loader) -> void:
	windowed = DisplayServer.get_name() != "headless"
	_run.call_deferred()

func _shot(id: String) -> void:
	if not windowed:
		return
	var dir := OS.get_environment("TEMP").path_join("machine-party-tests/cl_bots_render")
	DirAccess.make_dir_recursive_absolute(dir)
	await frames(20)
	await RenderingServer.frame_post_draw
	var file := dir.path_join("%s.png" % id)
	ok("shot %s" % id, get_viewport().get_texture().get_image().save_png(file) == OK, file)

func _panel() -> Node:
	var brain := get_tree().root.get_node_or_null("OfflineBotsBrain")
	for n in get_tree().root.get_children():
		if brain != null and n is CanvasLayer and n.get("mod") == brain:
			return n
	return null

func _by_text(panel: Node, text: String) -> Button:
	for b in panel.find_children("*", "Button", true, false):
		if (b as Button).text.strip_edges() == text:
			return b
	return null

func _run() -> void:
	await get_tree().create_timer(1.5).timeout
	get_tree().change_scene_to_file(LOBBY)
	await frames(30)
	var lobby = get_tree().current_scene
	while not lobby.active or lobby.loading_screen.visible:
		await frames(1)
	var brain := get_tree().root.get_node_or_null("OfflineBotsBrain")
	ok("Offline Bots installed", brain != null)
	if brain == null:
		_finish(); return
	for d in PADS:
		lobby.join(d, true)
		await frames(4)
	for i in PADS.size():
		lobby.local_lobby_player_controls[i]._on_name_confirmed(["JERM", "ALEX"][i])
	for i in BOTS:
		lobby.add_bot("BOT%d" % (i + 1), ["none", "none", Color.WHITE])
	await frames(10)
	brain._open_local_bot_panel()
	await frames(5)
	var panel := _panel()
	ok("the BOTS screen open", panel != null)
	if panel == null:
		_finish(); return
	# A count with both + and - live, as most lobbies have.
	panel._count = 2
	panel._refresh()
	var shots := {"plus": panel.get("_up"), "save": _by_text(panel, "SAVE"), "cancel": _by_text(panel, "CANCEL"), "normal": _by_text(panel, "Normal")}
	say("focus on open: %s" % get_viewport().gui_get_focus_owner())
	await _shot("a_open")
	for id in shots:
		if shots[id] == null:
			ok("button %s found" % id, false)
			continue
		shots[id].grab_focus()
		await _shot("b_focus_%s" % id)
	panel._close()
	await frames(5)
	_finish()

func _finish() -> void:
	say("DONE fails=%d" % fails)
	get_tree().quit()
