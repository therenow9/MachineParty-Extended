extends Node

# Dev-only, headless: whether Offline Bots' BOTS screen, opened in the local lobby, still lets each
# pad's ready count and the countdown start the match under it. Runs without our mods, to show what
# the game and Offline Bots do alone. Every row states what was seen; none expects either answer.

const PADS := [200, 201]
var out: FileAccess

func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/ob_repro/result.txt"), FileAccess.WRITE)
	out.store_line(msg)
	out.flush()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _mod_ready(loader) -> void:
	say("mod_ready, mods: %s" % str(loader.mod_list()))
	_run.call_deferred()

func _pad(device: int, button: int, down: bool) -> void:
	var b := InputEventJoypadButton.new()
	b.device = device
	b.button_index = button
	b.pressed = down
	Input.parse_input_event(b)
	Input.flush_buffered_events()

func _panel() -> Node:
	var brain := get_tree().root.get_node_or_null("OfflineBotsBrain")
	for n in get_tree().root.get_children():
		if n is CanvasLayer and brain != null and n.get("mod") == brain:
			return n
	return null

func _run() -> void:
	await get_tree().create_timer(1.5).timeout
	get_tree().change_scene_to_file("res://scenes/local_lobby/local_lobby.tscn")
	await frames(30)
	var lobby = get_tree().current_scene
	var brain := get_tree().root.get_node_or_null("OfflineBotsBrain")
	say("scene: %s, seats: %d, Offline Bots: %s" % [lobby.name, lobby.MAX_PLAYERS, brain != null])
	if brain == null:
		say("DONE fails=1 (no Offline Bots)")
		get_tree().quit()
		return
	while not lobby.active:
		await frames(1)
	for d in PADS:
		lobby.join(d, true)
		await frames(4)
	# A seat-0 pad's join reloads the InputMap, so the fake pads' own actions come after both joins.
	for d in PADS:
		MultiplayerInput._create_actions_for_device(d)
	for i in PADS.size():
		var c = lobby.local_lobby_player_controls[i]
		c._on_name_confirmed("P%d" % i)
	await frames(3)
	for i in PADS.size():
		var c = lobby.local_lobby_player_controls[i]
		c.active_element.self_modulate.a = 0.5
		c.active_element = c.ready_element
	brain._open_local_bot_panel()
	await frames(3)
	var panel := _panel()
	say("seen: the BOTS screen open: %s, the focus owner: %s" % [panel != null, get_viewport().gui_get_focus_owner()])
	for d in PADS:
		_pad(d, JOY_BUTTON_A, true)
		await frames(2)
		_pad(d, JOY_BUTTON_A, false)
		await frames(3)
	say("seen: with the screen open, each pad's A on its ready row: players_ready %s, counting %s" % [lobby.players_ready, lobby.counting])
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 12000 and (get_tree().current_scene == null or get_tree().current_scene.name == lobby.name):
		await frames(1)
	var scene = get_tree().current_scene
	say("seen: %.1f s later the scene is %s, the BOTS screen still under the root: %s" % [(Time.get_ticks_msec() - t) / 1000.0, scene.name if scene else "none", is_instance_valid(panel) and panel.is_inside_tree()])
	say("DONE fails=0")
	get_tree().quit()
