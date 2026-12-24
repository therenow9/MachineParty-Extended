extends Node

# Dev-only headless regression test for couch_lobby (its glasses row, folded in
# from Local Glasses). See README. Works with other mods installed (seat count /
# layout checks adapt).

const VANILLA_GLASSES := ["none", "sunglasses", "reading_glasses"]
# More Cosmetics' ids, which it never renames; its registry publishes them here.
const XC_GLASSES := ["xc_disguise_glasses", "xc_cyclops_glasses", "xc_monocle_glasses", "xc_eyepatch_glasses",
	"xc_tanning_glasses", "xc_scuba_glasses", "xc_3d_glasses", "xc_nightvision_glasses", "xc_snow_glasses", "xc_beat_glasses"]

var fails := 0
var out: FileAccess
var _loader

func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/cl_selftest/result.txt"), FileAccess.WRITE)
	out.store_line(msg)
	out.flush()

func ok(label: String, cond, extra = "") -> void:
	if not cond: fails += 1
	say("%s %s  %s" % ["PASS" if cond else "FAIL", label, str(extra)])

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

# A node's transform in its 3D chain, out of tree; written apart from close_ups.gd's on purpose.
func _chain(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

# Out of the face: the head's offset to a glasses mesh, less its part along the head's up (head
# to hat bone). Measured from the glasses so it checks close_ups.gd's use of the body's forward.
func _face_dir(a) -> Vector3:
	var attach: Node3D = a.bone_attachment_glasses
	var up: Vector3 = (a.bone_attachment_hat.global_position - attach.global_position).normalized()
	var inv := attach.global_transform.affine_inverse()
	for mi in attach.find_children("*", "MeshInstance3D", true, false):
		var off: Vector3 = attach.global_basis.orthonormalized() * ((inv * mi.global_transform) * mi.get_aabb().get_center())
		off -= up * off.dot(up)
		if off.length() > 0.001:
			return off.normalized()
	return Vector3.ZERO

func finish() -> void:
	say("DONE fails=%d" % fails)
	get_tree().quit()

func _mod_ready(loader) -> void:
	_loader = loader
	say("mod_ready")
	_run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(1.5).timeout
	get_tree().change_scene_to_file("res://scenes/local_lobby/local_lobby.tscn")
	await frames(30)
	var lobby = get_tree().current_scene
	say("scene: %s, seats: %d, mods: %s" % [lobby.name, lobby.MAX_PLAYERS, str(_loader.mod_list())])
	_registry_layout()
	ok("lobby controls array intact", lobby.local_lobby_player_controls.size() == lobby.MAX_PLAYERS, [lobby.local_lobby_player_controls.size(), lobby.MAX_PLAYERS])
	var c = lobby.local_lobby_player_controls[0]
	var p = c.get_node_or_null("CouchLobbyGlassesPicker")
	ok("picker attached", p != null)
	if p == null:
		finish(); return
	ok("picker on every seat", lobby.local_lobby_player_controls.all(func(x): return x.get_node_or_null("CouchLobbyGlassesPicker") != null))
	ok("row after hat row", p.glasses_row.get_index() == c.hbox_selection_hat.get_index() + 1, [p.glasses_row.get_index(), c.hbox_selection_hat.get_index()])
	ok("icon replaced", p.glasses_picker_element.texture != c.hat_picker_element.texture)
	var names = c.active_elements.map(func(e): return str(c.get_path_to(e)))
	ok("nav order", names.size() == 4 and c.active_elements[1] == p.glasses_picker_element, names)
	ok("hat arrows not duplicated onto glasses", p.glasses_prev.mouse_entered.get_connections().size() == 1, p.glasses_prev.mouse_entered.get_connections().size())

	var xc: bool = _mod_dir("more_cosmetics") != ""
	say("setup: more_cosmetics %s" % ("present" if xc else "absent"))
	var want: Array = VANILLA_GLASSES + (XC_GLASSES if xc else [])
	ok("glasses list for this setup (%d)" % want.size(), p.glasses == want, p.glasses)
	ok("blocking hats for this setup", p.no_glasses_hats == ["maska_helmet", "rubiks_cube"] + (["xc_diving_helmet", "xc_dragonborn_helmet"] if xc else []), p.no_glasses_hats)
	if not xc:
		ok("no more_cosmetics registry entries", _loader.registry("more_cosmetics").is_empty(), _loader.registry("more_cosmetics").keys())
	_merged(p.get_script())
	_online_picker(p.get_script(), xc)
	await _name_tags(lobby)
	await _name_list(lobby)
	await _name_saved_paths(lobby)
	await _name_back(lobby)
	await _ready_back(lobby)
	await _rejoin_outfit(lobby)

	say("step: join + layout")
	lobby.join(-1, false)
	await frames(5)
	ok("join set controls active (vanilla path)", c.visible)
	c._on_name_confirmed("TEST")
	await frames(3)
	ok("row visible after name", p.glasses_row.visible)
	var pos1 = c.position
	await frames(10)
	ok("position stable", c.position == pos1, [pos1, c.position])
	ok("panel not above join banner", c.position.y >= 71, c.position)
	lobby.join(0, true)
	await frames(3)
	var c1 = lobby.local_lobby_player_controls[1]
	c1._on_name_confirmed("PAD")
	await frames(3)
	if lobby.MAX_PLAYERS == 4:
		ok("seat 0 stays at vanilla 71 (banner cap)", c.position.y == 71, c.position)
		ok("seat 1 shifted up one row from vanilla 128", c1.position.y < 128 and c1.position.y >= 71, c1.position)
	else:
		say("seat positions (modded layout): %s %s" % [c.position, c1.position])
	lobby.leave(1)
	await frames(2)
	ok("registry entry dropped when seat empties", not _glasses_by_device().has(0), _glasses_by_device())

	say("step: cycle")
	c.customization_assigner.assign_glasses("none")
	var seen := []
	for i in want.size():
		p.change_glasses(1)
		seen.append(p.get_assigned_glasses())
	ok("cycle through every glasses and back to none", seen == want.slice(1) + ["none"], seen)
	p.change_glasses(-1); ok("cycle back -> %s" % want[-1], p.get_assigned_glasses() == want[-1], p.get_assigned_glasses())

	say("step: simulated click")
	c.customization_assigner.assign_glasses("none")
	var hat_before = str(c.customization_assigner.get_assigned_hat())
	c.active_element = p.glasses_picker_element
	c.mouse_and_keyboard_direction = 1
	p._cooldown = 0.0
	Input.action_press("action_1")
	await frames(1)
	Input.action_release("action_1")
	await frames(2)
	ok("click on glasses arrow changes glasses", p.get_assigned_glasses() == "sunglasses", p.get_assigned_glasses())
	ok("click leaves hat alone", str(c.customization_assigner.get_assigned_hat()) == hat_before, [hat_before, c.customization_assigner.get_assigned_hat()])

	say("step: maska")
	c.active_element = null
	c.customization_assigner.assign_hat("drill_sgt_hat")
	await frames(1)
	c.change_hat(-1)
	await frames(1)
	ok("hat -> maska", str(c.customization_assigner.get_assigned_hat()) == "maska_helmet", c.customization_assigner.get_assigned_hat())
	ok("maska clears glasses", p.get_assigned_glasses() == "none", p.get_assigned_glasses())
	p.change_glasses(1)
	ok("maska blocks glasses", p.get_assigned_glasses() == "none", p.get_assigned_glasses())
	ok("row dimmed while blocked", p.glasses_row.modulate.a < 1.0, p.glasses_row.modulate.a)
	ok("up and down skip the blocked row", not c.active_elements.has(p.glasses_picker_element) and c.active_elements[1] == c.color_picker_element, c.active_elements.map(func(e): return str(c.get_path_to(e))))
	c.change_hat(1)
	await frames(1)
	ok("the row back after the hat row once the hat allows glasses", c.active_elements.find(p.glasses_picker_element) == c.active_elements.find(c.hat_picker_element) + 1, c.active_elements.map(func(e): return str(c.get_path_to(e))))
	ok("the glasses the maska took off come back with the next hat", p.get_assigned_glasses() == "sunglasses", [c.customization_assigner.get_assigned_hat(), p.get_assigned_glasses()])
	p.change_glasses(1)
	ok("glasses allowed with next hat", p.get_assigned_glasses() == want[2], [c.customization_assigner.get_assigned_hat(), p.get_assigned_glasses()])
	p.change_glasses(-1)
	await _glasses_return(lobby, c, p)

	if xc:
		await _diving_helmet(c, p)

	say("step: ready")
	var pos_default = c.position
	c.set_player_ready(true)
	await frames(2)
	ok("ready hides row", not p.glasses_row.visible)
	c.set_player_ready(false)
	await frames(2)
	ok("unready shows row", p.glasses_row.visible)
	ok("default pos restored", c.position == pos_default, [pos_default, c.position])

	await _close_ups(lobby)

	say("step: presence via local game load")
	await frames(1)
	var bot_dev = null
	if lobby.has_method("add_bot"):
		bot_dev = lobby.add_bot("BotTest", ["", "reading_glasses", "red"])
	lobby.update_player_manager()
	GameManager.local_game = true
	GameManager.local_game_data = lobby.player_data

	await _chisel_gauntlet_layers()

	get_tree().change_scene_to_file("res://scenes/local_game/local_game.tscn")
	await frames(10)
	say("scene: " + str(get_tree().current_scene.name))
	var pres = PlayerManager.player_presences.get(-1)
	ok("presence carries glasses into local game", pres != null and str(pres.customization[1]) == "sunglasses", pres.customization if pres else null)
	if bot_dev != null:
		var bot_pres = PlayerManager.player_presences.get(bot_dev)
		ok("bot keeps its own glasses", bot_pres != null and str(bot_pres.customization[1]) == "reading_glasses", bot_pres.customization if bot_pres else null)

	await _lobby_buttons()
	await _rejoin_seat_0()
	await _bots_screen()
	await _options_page()
	finish()

# A player who leaves seat 0 and joins again takes it back, comes first in the
# game's order, and their card waits for their own name, not the last occupant's.
func _rejoin_seat_0() -> void:
	say("step: rejoin seat 0")
	var lobby = get_tree().current_scene
	var controls: Array = lobby.local_lobby_player_controls
	var n: int = mini(3, controls.size())
	for i in n:
		lobby.join(HOST + i, true)
		controls[i]._on_name_confirmed("OLD%d" % i)
	await frames(6)
	lobby.leave(0)
	await frames(2)
	lobby.join(MENU_PAD + 1, true)
	await frames(6)
	ok("a rejoiner takes the freed seat 0", lobby.player_data.has(0) and lobby.player_data[0]["device"] == MENU_PAD + 1, lobby.player_data)
	ok("the lobby's players stay in seat order after a rejoin", lobby.player_data.keys() == range(n), lobby.player_data.keys())
	var strip = lobby.get_node_or_null("Control/CouchLobbyStrip")
	var card = strip.get_node_or_null("CouchLobbyCard1") if strip else null
	if card == null:
		say("INFO no close-ups strip, card checks skipped")
	else:
		var label: Label = card.find_children("*", "Label", true, false)[0]
		ok("on the name screen seat 0's card is hidden (it would read OLD0)", not card.visible, [card.visible, label.text])
		controls[0]._on_name_confirmed("NEW")
		await frames(3)
		ok("named, seat 0's card shows the new name", card.visible and label.text == "NEW", [card.visible, label.text])
		controls[0].show_name_entry()
		await frames(3)
		ok("back on the name screen (B), the card hides again", not card.visible)
		controls[0]._on_name_confirmed("NEW")
	lobby.update_player_manager()
	var order: Array = PlayerManager.player_presences.values().map(func(p): return p.device_id)
	ok("the game's players come in seat order", order == [MENU_PAD + 1] + range(1, n).map(func(i): return HOST + i), order)
	# Offline Bots' add_bot fills the lowest free seat without player_joined.
	if lobby.has_method("add_bot"):
		lobby.leave(0)
		await frames(2)
		var bot: int = lobby.add_bot("BotSeat", ["", "none", "red"])
		await frames(2)
		ok("a bot in the freed seat 0: the lobby stays in seat order", lobby.player_data.keys() == range(n) and lobby.player_data[0]["device"] == bot, [lobby.player_data.keys(), bot])
		lobby.update_player_manager()
		order = PlayerManager.player_presences.values().map(func(p): return p.device_id)
		ok("a bot in the freed seat 0 comes first in the game", not order.is_empty() and order[0] == bot, order)
	await _empty_seats(lobby)
	PlayerManager.reset()

# --- Offline Bots' BOTS screen ---------------------------------------------------------
# Offline Bots adds it to the root as a CanvasLayer; with it open the lobby is held, seat 0's pad
# drives it (its B closes it), the countdown waits, and the lobby takes it along when it leaves.

const BOTS_HOST := 110
const BOTS_OTHER := 111
const BOTS_CONFIG := "user://offline_bots_config.json"
const UI_DIRS := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

func _bots_panel() -> Node:
	var brain := get_tree().root.get_node_or_null("OfflineBotsBrain")
	for n in get_tree().root.get_children():
		if brain != null and n is CanvasLayer and n.get("mod") == brain:
			return n
	return null

# A pad's press and release as the GUI gets it (buttons fire on release).
func _gui_press(device: int, button: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = device
		e.button_index = button
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		get_viewport().push_input(e)
		await frames(1)
	await frames(1)

# The screen's button whose press calls <method> on it.
func _calls(panel: Node, method: String) -> Button:
	for b in panel.find_children("*", "Button", true, false):
		if (b as Button).pressed.get_connections().any(func(c): return c["callable"].get_method() == method):
			return b
	return null

func _focus_in(panel: Node) -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and is_instance_valid(panel) and panel.is_ancestor_of(f)

func _bots_screen() -> void:
	say("step: Offline Bots' BOTS screen")
	var brain = get_tree().root.get_node_or_null("OfflineBotsBrain")
	if brain == null:
		say("INFO no Offline Bots: the BOTS screen rows are skipped")
		return
	var config_had := FileAccess.file_exists(BOTS_CONFIG)
	var config: PackedByteArray = FileAccess.get_file_as_bytes(BOTS_CONFIG) if config_had else PackedByteArray()
	var kept_count: int = brain.bot_count
	var kept_diff: int = brain.difficulty
	PlayerManager.reset()
	get_tree().change_scene_to_file("res://scenes/local_lobby/local_lobby.tscn")
	await frames(30)
	await get_tree().create_timer(1.0).timeout
	var lobby = get_tree().current_scene
	var helpers: Array = lobby.get_children().filter(func(n): return String(n.name).begins_with("CouchLobbyBotsScreen"))
	ok("one BOTS screen helper per lobby", helpers.size() == 1, helpers.size())
	var bots_button: Button = lobby.leave_button.get_parent().get_node_or_null("OB_LocalBotsButton")
	ok("Offline Bots' BOTS button beside LEAVE", bots_button != null)
	if helpers.size() != 1 or bots_button == null:
		return
	var S: GDScript = helpers[0].get_script()
	ok("its close is B: a GameCube pad's own, else action_2", S.close_action(&"") == &"action_2" and S.close_action(&"action_3") == &"action_3")
	ok("its pad: seat 0's, else the menu pad", S.back_device({0: {"device": 5, "is_joystick": true}}, 9) == 5 and S.back_device({0: {"device": -1, "is_joystick": false}}, 9) == 9 and S.back_device({}, -1) == -1)

	var gcs: Dictionary = _loader.registry("gamecube_support")
	var menu0 = gcs.get("menu_pad")
	gcs["menu_pad"] = -1
	var controls: Array = lobby.local_lobby_player_controls
	lobby.join(BOTS_HOST, true)
	lobby.join(BOTS_OTHER, true)
	await frames(4)
	for d in [BOTS_HOST, BOTS_OTHER]:
		MultiplayerInput._create_actions_for_device(d)
	controls[0]._on_name_confirmed("BH")
	controls[1]._on_name_confirmed("BO")
	await frames(3)
	var seats0: int = lobby.player_data.size()

	say("step: the BOTS screen opened by seat 0's A")
	bots_button.grab_focus()
	await frames(1)
	await _gui_press(BOTS_HOST, JOY_BUTTON_A)
	await frames(2)
	var panel := _bots_panel()
	ok("seat 0's A on BOTS opens the screen", panel != null)
	if panel == null:
		gcs["menu_pad"] = menu0
		return
	var buttons: Array = panel.find_children("*", "Button", true, false)
	var count_open: int = panel._count
	var first: Button = S.cancel_button(panel)
	ok("the screen has the focus, on CANCEL", first != null and get_viewport().gui_get_focus_owner() == first, get_viewport().gui_get_focus_owner())
	var looks: Array = buttons.map(func(b): return b.get_theme_stylebox("focus"))
	ok("every button on it has the 4 px outline when focused", looks.all(func(x): return x is StyleBoxFlat and x.border_width_top == 4 and x.border_color == S.FOCUS_BORDER), looks.size())
	var escapes := []
	var seen := {first: true}
	var todo := [first]
	while not todo.is_empty():
		var b: Button = todo.pop_back()
		for dir in UI_DIRS:
			b.grab_focus()
			await frames(1)
			await _gui_press(BOTS_HOST, dir)
			var f := get_viewport().gui_get_focus_owner()
			if not _focus_in(panel):
				escapes.append([b.text, dir, f])
			elif not seen.has(f):
				seen[f] = true
				todo.append(f)
	ok("seat 0's D-pad never leaves the screen", escapes.is_empty(), escapes)
	var unseen: Array = buttons.filter(func(b): return not b.disabled and not seen.has(b)).map(func(b): return b.text)
	ok("seat 0's D-pad reaches every enabled button on it", unseen.is_empty(), unseen)

	var dn: Button = panel.get("_dn")
	var up: Button = panel.get("_up")
	panel._count = 1
	panel._refresh()
	dn.grab_focus()
	await frames(2)
	await _gui_press(BOTS_HOST, JOY_BUTTON_DPAD_RIGHT)
	var right_of_dn := get_viewport().gui_get_focus_owner()
	await _gui_press(BOTS_HOST, JOY_BUTTON_DPAD_LEFT)
	ok("right from - is +, and left from + is -", right_of_dn == up and get_viewport().gui_get_focus_owner() == dn, [right_of_dn, get_viewport().gui_get_focus_owner()])
	panel._count = panel.mod.max_bots()
	panel._refresh()
	dn.grab_focus()
	await frames(2)
	await _gui_press(BOTS_HOST, JOY_BUTTON_DPAD_RIGHT)
	ok("with + greyed out, right from - doesn't land on it", get_viewport().gui_get_focus_owner() != up, get_viewport().gui_get_focus_owner())
	panel._count = count_open
	panel._refresh()
	first.grab_focus()
	await frames(1)
	var count0: int = panel._count
	await _gui_press(BOTS_OTHER, JOY_BUTTON_DPAD_RIGHT)
	await _gui_press(BOTS_OTHER, JOY_BUTTON_A)
	ok("another seat's pad moves and presses nothing on it", get_viewport().gui_get_focus_owner() == first and panel._count == count0 and is_instance_valid(panel), [get_viewport().gui_get_focus_owner(), panel._count, count0])

	say("step: the lobby held behind it")
	for i in 2:
		controls[i].active_element.self_modulate.a = 0.5
		controls[i].active_element = controls[i].ready_element
	await _tap(BOTS_OTHER, JOY_BUTTON_A)
	ok("another seat's A on its ready row readies nobody", not lobby.players_ready.values().has(true) and not lobby.counting, lobby.players_ready)
	controls[1].set_player_ready(true)
	await frames(2)
	await _tap(BOTS_OTHER, JOY_BUTTON_B)
	ok("another seat's B unreadies nothing, opens no name screen, closes nothing", controls[1].is_ready and controls[1].active and not controls[1].name_entry_selector.active and is_instance_valid(panel) and panel.is_inside_tree(), [controls[1].is_ready, controls[1].name_entry_selector.active])
	controls[1].set_player_ready(false)
	await frames(2)
	controls[1].active_element.self_modulate.a = 0.5
	controls[1].active_element = controls[1].hat_picker_element
	var hat0 = controls[1].customization_assigner.get_assigned_hat()
	controls[1].button_cooldown_timer = 0.0
	await _tap(BOTS_OTHER, JOY_BUTTON_DPAD_RIGHT)
	ok("an outfit row is held", controls[1].customization_assigner.get_assigned_hat() == hat0, [hat0, controls[1].customization_assigner.get_assigned_hat()])
	# The game joins only connected pads, which a headless run has none of: the gate is what's checked.
	ok("joins and Start-leave held: the lobby's control off while it's open", not lobby.can_control and lobby.player_data.size() == seats0, [lobby.can_control, lobby.player_data.keys()])

	say("step: B closes it")
	await _tap(BOTS_HOST, JOY_BUTTON_B)
	await frames(3)
	ok("seat 0's B closes the screen, its count not applied", _bots_panel() == null and lobby.player_data.size() == seats0, [_bots_panel(), lobby.player_data.keys()])
	ok("and reaches nothing behind it: seat 0 on its outfit, not on the name screen", controls[0].active and controls[0].can_control and not controls[0].name_entry_selector.active, [controls[0].active, controls[0].can_control, controls[0].name_entry_selector.active])
	ok("the lobby is let go", lobby.can_control and controls[1].can_control)
	ok("the focus back on BOTS", get_viewport().gui_get_focus_owner() == bots_button, get_viewport().gui_get_focus_owner())
	ok("the seats know BOTS has the focus, as they know the game's own buttons", controls[0].main_button_focused == bots_button, controls[0].main_button_focused)
	await _tap(BOTS_HOST, JOY_BUTTON_DPAD_UP)
	ok("seat 0 up from BOTS: BOTS let go, back on the checkmark", not bots_button.has_focus() and controls[0].active_element == controls[0].ready_element, [bots_button.has_focus(), controls[0].main_button_focused])
	bots_button.grab_focus()
	await frames(1)
	await _gui_press(BOTS_HOST, JOY_BUTTON_DPAD_LEFT)
	ok("left from BOTS is LEAVE", lobby.leave_button.has_focus(), get_viewport().gui_get_focus_owner())
	lobby.leave_button.release_focus()
	controls[0].main_button_focused = null

	say("step: a GameCube pad's B")
	var had_back: bool = gcs.has("name_back")
	var back0 = gcs.get("name_back")
	gcs["name_back"] = func(d: int) -> StringName: return &"action_3" if d == BOTS_HOST else &""
	brain._open_local_bot_panel()
	await frames(2)
	await _tap(BOTS_HOST, JOY_BUTTON_B)
	var stayed: bool = _bots_panel() != null
	await _tap(BOTS_HOST, JOY_BUTTON_X)
	await frames(3)
	ok("a GameCube seat 0 closes it with its own B, not the other pads' B", stayed and _bots_panel() == null, stayed)
	if had_back:
		gcs["name_back"] = back0
	else:
		gcs.erase("name_back")

	say("step: the countdown waits")
	for i in 2:
		controls[i].set_player_ready(true)
	await frames(3)
	var was_counting: bool = lobby.counting
	brain._open_local_bot_panel()
	await frames(2)
	var stopped: bool = not lobby.counting
	await get_tree().create_timer(1.0).timeout
	ok("open during the countdown: it stops, nobody unready", was_counting and stopped and not lobby.counting and not lobby.players_ready.values().has(false), [was_counting, stopped, lobby.counting, lobby.players_ready])
	_bots_panel()._close()
	await frames(4)
	ok("closed: it counts again from 5", lobby.counting and lobby.countdown_progress > 4.5, [lobby.counting, lobby.countdown_progress])
	for i in 2:
		controls[i].set_player_ready(false)
	await frames(3)

	say("step: SAVE")
	bots_button.grab_focus()
	await frames(1)
	await _gui_press(BOTS_HOST, JOY_BUTTON_A)
	await frames(2)
	panel = _bots_panel()
	var save: Button = _calls(panel, "_save") if panel != null else null
	var plus = panel.get("_up") if panel != null else null
	if save == null or plus == null:
		ok("SAVE and + found on the screen", false)
	else:
		panel._count = 0
		panel._refresh()
		plus.grab_focus()
		await frames(1)
		await _gui_press(BOTS_HOST, JOY_BUTTON_A)
		save.grab_focus()
		await frames(1)
		await _gui_press(BOTS_HOST, JOY_BUTTON_A)
		await frames(3)
		var bots: Array = lobby.player_data.values().filter(func(v): return v.get("is_bot", false))
		ok("seat 0's A on + then SAVE: one bot seated, the screen closed", bots.size() == 1 and _bots_panel() == null, [bots.size(), _bots_panel()])
		ok("and the lobby let go", lobby.can_control and controls[0].can_control)
		brain.apply_bot_config(0, kept_diff)
		await frames(2)

	say("step: over the game's Playlist panel")
	lobby.playlist_button.pressed.emit()
	await frames(3)
	brain._open_local_bot_panel()
	await frames(2)
	if _bots_panel() != null:
		_bots_panel()._close()
	await frames(4)
	ok("closed over the Playlist panel: the lobby stays held, as the Playlist holds it", not lobby.can_control, lobby.can_control)
	lobby.playlist_handler.back_pressed.emit(null)
	await frames(3)
	ok("and let go when the Playlist closes", lobby.can_control)

	say("step: the lobby leaves with it open")
	brain._open_local_bot_panel()
	await frames(2)
	lobby.leave_button.pressed.emit()
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 5000 and is_instance_valid(lobby) and lobby.is_inside_tree():
		await frames(1)
	await frames(3)
	ok("the lobby gone, no BOTS screen left under the root", not (is_instance_valid(lobby) and lobby.is_inside_tree()) and _bots_panel() == null, _bots_panel())

	gcs["menu_pad"] = menu0
	brain.bot_count = kept_count
	brain.difficulty = kept_diff
	if config_had:
		var f := FileAccess.open(BOTS_CONFIG, FileAccess.WRITE)
		f.store_buffer(config)
		f.close()
	elif FileAccess.file_exists(BOTS_CONFIG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BOTS_CONFIG))
	for d in [BOTS_HOST, BOTS_OTHER]:
		MultiplayerInput._delete_actions_for_device(d)

# --- lobby buttons ----------------------------------------------------------------

const MENU_ACTIONS := ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]
const HOST := 100
const OTHER := 101
const MENU_PAD := 102

func _pad_devices(action: String) -> Array:
	if not InputMap.has_action(action):
		return ["missing"]
	return InputMap.action_get_events(action).filter(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion).map(func(e): return e.device)

# The ProjectSettings event objects the InputMap shares, with their devices, so
# each case starts from the same bindings.
func _stored_devices() -> Array:
	var kept := []
	for a in InputMap.get_actions():
		var s := "input/" + String(a)
		if not (String(a).begins_with("ui_") or String(a).begins_with("playlist_")) or not ProjectSettings.has_setting(s):
			continue
		for e in ProjectSettings.get_setting(s).get("events", []):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				kept.append([e, e.device])
	return kept

func _put_back(kept: Array) -> void:
	for k in kept:
		k[0].device = k[1]
	MultiplayerInput.initialize()

# A press and release of A, as a pad sends it to the GUI (buttons fire on release).
func _gui_a(device: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = device
		e.button_index = JOY_BUTTON_A
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		get_viewport().push_input(e)
		await frames(1)

func _presses_leave(lobby, device: int, hits: Array) -> bool:
	var before: int = hits[0]
	lobby.leave_button.grab_focus()
	await frames(1)
	await _gui_a(device)
	await frames(2)
	return hits[0] > before

func _empty_seats(lobby) -> void:
	for i in range(lobby.MAX_PLAYERS - 1, -1, -1):
		lobby.leave(i)
	await frames(2)

func _lobby_buttons() -> void:
	say("step: lobby buttons")
	PlayerManager.reset()
	get_tree().change_scene_to_file("res://scenes/local_lobby/local_lobby.tscn")
	await frames(30)
	await get_tree().create_timer(1.0).timeout
	var lobby = get_tree().current_scene
	var order := InputMap.get_actions().map(func(a): return String(a))
	var first_custom: int = order.find(order.filter(func(a): return not (a.begins_with("ui_") or a.begins_with("playlist_")))[0])
	say("INFO first non-ui action at %d of %d; ui actions after it: %s" % [first_custom, order.size(), str(order.slice(first_custom).filter(func(a): return a.begins_with("ui_") or a.begins_with("playlist_")))])
	var leave_calls: Array = lobby.leave_button.pressed.get_connections().map(func(c): return c.callable)
	for c in leave_calls:
		lobby.leave_button.pressed.disconnect(c)
	var hits := [0]
	var count := func(): hits[0] += 1
	lobby.leave_button.pressed.connect(count)
	var input0 = GameManager.current_input_device
	GameManager.current_input_device = GameManager.InputDevice.Controller
	var gcs: Dictionary = _loader.registry("gamecube_support")
	var menu0 = gcs.get("menu_pad")
	gcs["menu_pad"] = MENU_PAD
	var kept := _stored_devices()
	var entry := _pad_devices("ui_accept")
	ok("one buttons helper per lobby", lobby.get_children().filter(func(n): return String(n.name).begins_with("CouchLobbyButtons")).size() == 1)

	lobby.join(HOST, true)
	lobby.join(OTHER, true)
	await frames(2)
	say("INFO pad host: %s" % str(MENU_ACTIONS.map(func(a): return [a, _pad_devices(a)])))
	ok("pad host: another pad's A can't press Leave", not await _presses_leave(lobby, OTHER, hits))
	ok("pad host: the menu pad's A can't press Leave", not await _presses_leave(lobby, MENU_PAD, hits))
	ok("pad host: the host's A presses Leave", await _presses_leave(lobby, HOST, hits))
	lobby.leave(0)
	await frames(2)
	say("INFO host pad left: %s" % str(MENU_ACTIONS.map(func(a): return [a, _pad_devices(a)])))
	ok("host pad left: another pad's A can't press Leave", not await _presses_leave(lobby, OTHER, hits))
	ok("host pad left: the menu pad's A presses Leave", await _presses_leave(lobby, MENU_PAD, hits))
	await _empty_seats(lobby)
	_put_back(kept)

	lobby.join(-1, false)
	lobby.join(OTHER, true)
	await frames(2)
	say("INFO keyboard host: %s" % str(MENU_ACTIONS.map(func(a): return [a, _pad_devices(a)])))
	ok("keyboard host: another pad's A can't press Leave", not await _presses_leave(lobby, OTHER, hits))
	ok("keyboard host: the menu pad's A presses Leave", await _presses_leave(lobby, MENU_PAD, hits))
	gcs["menu_pad"] = -1
	await frames(2)
	ok("keyboard host, no menu pad: no pad presses Leave", not await _presses_leave(lobby, OTHER, hits) and not await _presses_leave(lobby, MENU_PAD, hits))
	await _empty_seats(lobby)
	ok("everyone gone after a keyboard host: the lobby's own bindings are back", _pad_devices("ui_accept") == entry and not entry.has(2147483647), [_pad_devices("ui_accept"), entry])
	gcs["menu_pad"] = MENU_PAD
	_put_back(kept)

	if lobby.has_method("add_bot"):
		lobby.add_bot("BotTest", ["", "none", "red"])
		lobby.join(OTHER, true)
		await frames(2)
		say("INFO bot host: %s" % str(MENU_ACTIONS.map(func(a): return [a, _pad_devices(a)])))
		ok("bot host: another pad's A can't press Leave", not await _presses_leave(lobby, OTHER, hits))
		ok("bot host: the menu pad's A presses Leave", await _presses_leave(lobby, MENU_PAD, hits))
		await _empty_seats(lobby)
		_put_back(kept)
	else:
		say("INFO no Offline Bots, bot host skipped")

	await _empty_leave(lobby, hits)
	_put_back(kept)

	lobby.join(-1, false)
	gcs["menu_pad"] = -1
	await frames(2)
	ok("keyboard host, no menu pad: the bindings are on no pad", _pad_devices("ui_accept").all(func(d): return d == 2147483647), _pad_devices("ui_accept"))
	var helper: Node = lobby.get_node("CouchLobbyButtons")
	lobby.remove_child(helper)
	ok("leaving the lobby puts its bindings back", _pad_devices("ui_accept") == entry and not entry.has(2147483647), [_pad_devices("ui_accept"), entry])
	helper.free()
	await _empty_seats(lobby)

	if menu0 == null:
		gcs.erase("menu_pad")
	else:
		gcs["menu_pad"] = menu0
	GameManager.current_input_device = input0
	lobby.leave_button.pressed.disconnect(count)
	for c in leave_calls:
		lobby.leave_button.pressed.connect(c)

# With nobody past the name screen, an unseated pad's back lights LEAVE and back or A
# presses it; the press joins nobody.
const EMPTY_PAD := 75
var _join_watch := -1
var _joins_seen := 0
var _watch_lobby: Node

# Runs after the buttons helper (process_priority -1), in the lobby's frame: a join is what the
# lobby's _process would act on, local_join just pressed while its can_control is on.
func _process(_delta: float) -> void:
	if _join_watch < 0 or not is_instance_valid(_watch_lobby):
		return
	var a = MultiplayerInput.device_actions.get(_join_watch, {}).get(&"local_join", &"")
	if a != &"" and InputMap.has_action(a) and Input.is_action_just_pressed(a) and _watch_lobby.can_control:
		_joins_seen += 1

func _empty_leave(lobby, hits: Array) -> void:
	say("step: LEAVE with nobody past the name screen")
	var B = lobby.get_node("CouchLobbyButtons").get_script()
	ok("empty_press: back lights, back or A while lit leaves, another join unlights", B.empty_press(false, true, false, true) == "light" and B.empty_press(true, true, false, true) == "leave" and B.empty_press(true, false, true, true) == "leave" and B.empty_press(true, false, false, true) == "unlight" and B.empty_press(false, false, true, true) == "" and B.empty_press(false, false, false, true) == "")
	if not MultiplayerInput.core_actions.has(&"local_join"):
		say("INFO no core actions, the presses are skipped")
		return
	await _empty_seats(lobby)
	var leave: Button = lobby.leave_button
	var dev := EMPTY_PAD
	MultiplayerInput._create_actions_for_device(dev)
	var neighbours := [leave.focus_neighbor_top, leave.focus_neighbor_bottom, leave.focus_neighbor_left, leave.focus_neighbor_right, leave.focus_next, leave.focus_previous]
	_watch_lobby = lobby
	_join_watch = dev
	_joins_seen = 0
	var before: int = hits[0]
	await _tap(dev, JOY_BUTTON_X)
	ok("nobody seated, a pad's X (back): LEAVE lit, nothing pressed", leave.has_focus() and hits[0] == before, [leave.has_focus(), hits[0] - before])
	ok("and that X joins nobody (the lobby's can_control off in its frame)", _joins_seen == 0, _joins_seen)
	ok("and the lobby's can_control is back after that frame", lobby.can_control)
	ok("lit, LEAVE's focus neighbours are itself", leave.focus_neighbor_bottom == NodePath(".") and leave.focus_next == NodePath("."))
	await _tap(dev, JOY_BUTTON_Y)
	ok("lit, Y joins as usual and unlights LEAVE", not leave.has_focus() and _joins_seen == 1 and hits[0] == before, [leave.has_focus(), _joins_seen])
	ok("unlit, LEAVE's focus neighbours are back", [leave.focus_neighbor_top, leave.focus_neighbor_bottom, leave.focus_neighbor_left, leave.focus_neighbor_right, leave.focus_next, leave.focus_previous] == neighbours)
	await _tap(dev, JOY_BUTTON_X)
	await _tap(dev, JOY_BUTTON_X)
	ok("lit, X again presses LEAVE, and neither X joins", hits[0] == before + 1 and _joins_seen == 1 and not leave.has_focus(), [hits[0] - before, _joins_seen])
	await _tap(dev, JOY_BUTTON_X)
	await _tap(dev, JOY_BUTTON_A)
	ok("lit, A presses LEAVE and joins nobody", hits[0] == before + 2 and _joins_seen == 1, [hits[0] - before, _joins_seen])
	await _tap(dev, JOY_BUTTON_A)
	ok("unlit, A joins as usual and presses nothing", hits[0] == before + 2 and _joins_seen == 2 and not leave.has_focus(), [hits[0] - before, _joins_seen])
	_key(KEY_X, true)
	await frames(2)
	_key(KEY_X, false)
	await frames(2)
	ok("the keyboard's X key lights LEAVE", leave.has_focus())
	_key(KEY_X, true)
	await frames(2)
	_key(KEY_X, false)
	await frames(2)
	ok("and presses it again", hits[0] == before + 3 and not leave.has_focus(), hits[0] - before)

	# Seated players still on the name screen don't stop it (the owner's 8BitDo, 2026-11-12).
	var C: Array = lobby.local_lobby_player_controls
	ok("nobody_past_names: nobody seated", B.nobody_past_names(lobby.player_data, C))
	lobby.join(OTHER, true)
	await frames(2)
	MultiplayerInput._create_actions_for_device(dev)
	var base: int = _joins_seen
	ok("nobody_past_names: seat 0 on the name screen", B.nobody_past_names(lobby.player_data, C) and not C[0].active, C[0].active)
	await _tap(dev, JOY_BUTTON_X)
	ok("seat 0 on the name screen: an unseated pad's X lights LEAVE and joins nobody", leave.has_focus() and _joins_seen == base and hits[0] == before + 3, [leave.has_focus(), _joins_seen - base, hits[0] - before])
	ok("and seat 0's pad has the ui actions", _pad_devices("ui_accept").all(func(d): return d == OTHER), _pad_devices("ui_accept"))
	await _tap(OTHER, JOY_BUTTON_A)
	ok("lit, seat 0's A presses nothing and LEAVE stays lit", hits[0] == before + 3 and leave.has_focus(), [hits[0] - before, leave.has_focus()])
	await _tap(dev, JOY_BUTTON_A)
	ok("lit, the unseated pad's A presses it", hits[0] == before + 4 and not leave.has_focus(), [hits[0] - before, leave.has_focus()])
	const SECOND_PAD := EMPTY_PAD + 1
	MultiplayerInput._create_actions_for_device(SECOND_PAD)
	await _tap(dev, JOY_BUTTON_X)
	await _tap(SECOND_PAD, JOY_BUTTON_Y)
	ok("lit, another unseated pad's join press unlights it", not leave.has_focus() and hits[0] == before + 4)
	MultiplayerInput._delete_actions_for_device(SECOND_PAD)
	await _tap(dev, JOY_BUTTON_X)
	C[0]._on_name_confirmed("CLST")
	await frames(2)
	ok("seat 0 confirms a name: LEAVE unlit", not leave.has_focus() and not B.nobody_past_names(lobby.player_data, C), leave.has_focus())
	base = _joins_seen
	await _tap(dev, JOY_BUTTON_X)
	ok("someone past the name screen: X joins as usual and lights nothing", not leave.has_focus() and _joins_seen == base + 1 and hits[0] == before + 4, [leave.has_focus(), _joins_seen - base])
	await _empty_seats(lobby)
	MultiplayerInput._create_actions_for_device(dev)
	await _tap(dev, JOY_BUTTON_X)
	ok("lit again once empty", leave.has_focus())
	await _tap(dev, JOY_BUTTON_Y)

	# The owner's case: player 1 backs out while player 2 is on the name screen.
	lobby.join(dev, true)
	lobby.join(OTHER, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	_pad(dev, JOY_BUTTON_X, true)
	await frames(2)
	lobby.leave(0)
	MultiplayerInput._create_actions_for_device(dev)
	await frames(4)
	_pad(dev, JOY_BUTTON_X, false)
	await frames(3)
	ok("player 1 out, player 2 on the name screen: the held X lights nothing", not leave.has_focus())
	await _tap(dev, JOY_BUTTON_X)
	ok("and a new X lights LEAVE", leave.has_focus())
	await _tap(dev, JOY_BUTTON_X)
	ok("and X again presses it", hits[0] == before + 5 and not leave.has_focus(), hits[0] - before)
	await _empty_seats(lobby)
	MultiplayerInput._create_actions_for_device(dev)

	# A seated keyboard confirms its letters with Enter (name_panel's _unhandled_input), also ui_accept.
	lobby.join(-1, false)
	await frames(2)
	MultiplayerInput._create_actions_for_device(dev)
	await _tap(dev, JOY_BUTTON_X)
	ok("the keyboard seated on the name screen: an unseated pad's X lights LEAVE", leave.has_focus())
	# The confirmed name goes into the saved names: not to the owner's file.
	var store = _loader.registry("couch_lobby").get("names")
	var kept_names: Array = store.names.duplicate() if store != null else []
	var kept_persist: bool = store.persist if store != null else true
	if store != null:
		store.persist = false
	var kp: Node = C[0].get_node_or_null("CouchLobbyNamePanel")
	if kp != null and kp._list != null:
		kp._pick(kp.PENCIL)
		await frames(2)
	C[0].name_entry_selector.set_player_name("KB")
	for down in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.physical_keycode = KEY_ENTER
		enter.pressed = down
		Input.parse_input_event(enter)
		Input.flush_buffered_events()
		await frames(2)
	ok("lit, the seated keyboard's Enter unlights LEAVE, presses nothing and confirms its name", not leave.has_focus() and hits[0] == before + 5 and C[0].active, [leave.has_focus(), hits[0] - before, C[0].active])
	if store != null:
		store.names = kept_names
		store.persist = kept_persist
	await _empty_seats(lobby)
	MultiplayerInput._create_actions_for_device(dev)

	# Offline Bots' add_bot seats a bot without player_joined: its seat's controls aren't its own.
	if lobby.has_method("add_bot"):
		lobby.join(OTHER, true)
		lobby.add_bot("BotLeave", ["", "none", "red"])
		await frames(2)
		MultiplayerInput._create_actions_for_device(dev)
		ok("nobody_past_names: a bot's seat is past the name screen", not B.nobody_past_names(lobby.player_data, C), lobby.player_data.keys())
		base = _joins_seen
		await _tap(dev, JOY_BUTTON_X)
		ok("a bot seated, seat 0 on the name screen: X joins as usual and lights nothing", not leave.has_focus() and _joins_seen == base + 1 and hits[0] == before + 5, [leave.has_focus(), _joins_seen - base])
		await _empty_seats(lobby)
		MultiplayerInput._create_actions_for_device(dev)

	# The X that drops the last player out is still down; only a new press lights LEAVE.
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	_pad(dev, JOY_BUTTON_X, true)
	await frames(2)
	lobby.leave(0)
	MultiplayerInput._create_actions_for_device(dev)
	await frames(4)
	ok("the X held through a drop-out lights nothing", not leave.has_focus())
	_pad(dev, JOY_BUTTON_X, false)
	await frames(3)
	ok("nor its release", not leave.has_focus())
	await _tap(dev, JOY_BUTTON_X)
	ok("a new X lights LEAVE", leave.has_focus())
	await _tap(dev, JOY_BUTTON_Y)
	_join_watch = -1
	MultiplayerInput._delete_actions_for_device(dev)

# Split-screen first person: own glasses must be hidden from own camera,
# same as the hat (vanilla only moves hat meshes in set_visibility_layer).
func _chisel_gauntlet_layers() -> void:
	say("step: chisel gauntlet layers")
	var scene = load("res://minigames/chisel_gauntlet_multiplayer/components/player/chisel_gauntlet_player.tscn")
	var player = scene.instantiate()
	get_tree().root.add_child(player)
	await frames(3)
	var a = player.customization_assigner
	ok("layer sync attached", a.get_node_or_null("CouchLobbyGlassesLayerSync") != null)
	a.assign_hat("tophat")
	a.assign_glasses("sunglasses")
	player.setup_local_visuals(0)
	await frames(2)
	var hat_layers := -1
	for hp in a.bone_attachment_hat.get_children():
		for m in hp.get_children():
			if m is MeshInstance3D and hat_layers < 0: hat_layers = m.layers
	var glasses_meshes = a.bone_attachment_glasses.find_children("*", "MeshInstance3D", true, false)
	var glasses_layers = glasses_meshes.map(func(m): return m.layers)
	ok("glasses meshes found", glasses_meshes.size() > 0, glasses_meshes.size())
	ok("glasses on hat layer", glasses_layers.all(func(l): return l == hat_layers), [hat_layers, glasses_layers])
	ok("own camera skips glasses layer", (player.local_camera.cull_mask & hat_layers) == 0, [player.local_camera.cull_mask, hat_layers])
	var other = scene.instantiate()
	get_tree().root.add_child(other)
	await frames(2)
	other.setup_local_visuals(1)
	ok("other seat's camera sees glasses", (other.local_camera.cull_mask & hat_layers) != 0, [other.local_camera.cull_mask, hat_layers])
	player.queue_free()
	other.queue_free()

# Headless: the nodes, the doubles' looks and the layout logic; what the photos look
# like is cl_portrait's (windowed) and the owner's.
func _close_ups(lobby) -> void:
	say("step: close-ups")
	var cu = lobby.get_node_or_null("CouchLobbyCloseUps")
	ok("one close-ups node on the lobby", cu != null and lobby.get_children().filter(func(n): return n.name.begins_with("CouchLobbyCloseUps")).size() == 1)
	if cu == null:
		return
	var screen: Control = lobby.get_node("Control/TextureRect")
	var strip = lobby.get_node_or_null("Control/CouchLobbyStrip")
	ok("strip right after the room's picture (under its grime pass)", strip != null and strip.get_index() == screen.get_index() + 1, strip.get_index() if strip else null)
	var room: Node3D = lobby.players_node.get_parent()
	ok("room copy and lamp copy", room.get_node_or_null("CouchLobbyRoomCopy") != null and room.get_node_or_null("CouchLobbyLampCopy") != null)
	var controls: Array = lobby.local_lobby_player_controls
	if controls[1].assigned_player_id < 0:
		lobby.join(5, true)
		await frames(3)
		controls[1]._on_name_confirmed("PAD")
	await frames(4)
	var seated: Array = range(controls.size()).filter(func(i): return controls[i].assigned_player_id >= 0)
	var cards: Array = seated.map(func(i): return strip.get_node_or_null("CouchLobbyCard%d" % (i + 1)))
	ok("a shown card per seated player (%d)" % seated.size(), cards.all(func(c): return c != null and c.visible), seated)
	ok("cards carry the names", seated.all(func(i): return strip.get_node("CouchLobbyCard%d" % (i + 1)).find_children("*", "Label", true, false)[0].text == controls[i].player_name))
	var cam_room: Camera3D = room.get_node("Camera3D")
	for i in seated:
		var d: Node3D = room.get_node_or_null("CouchLobbyDouble%d" % (i + 1))
		ok("P%d double exists, out of the room camera's view" % (i + 1), d != null and not cam_room.is_position_in_frustum(d.global_position))
		if d == null:
			continue
		var meshes: Array = d.find_children("*", "GeometryInstance3D", true, false)
		ok("P%d double only on its own layer" % (i + 1), meshes.size() > 0 and meshes.all(func(g): return g.layers == 1 << (10 + i)))
		var cam: Camera3D = cu.get_node("CouchLobbyPhoto%d" % (i + 1)).get_child(0)
		ok("P%d camera sees the room and its own double" % (i + 1), cam.cull_mask == 1 | (1 << (10 + i)), cam.cull_mask)
		ok("P%d double has no blink" % (i + 1), d.find_children("*", "", true, false).all(func(n): return not "texture_eye_closed" in n))
		var body: MeshInstance3D = d.find_child("character mesh", true, false)
		var eyes: Material = body.get_surface_override_material(2) if body else null
		ok("P%d double's eyes: its own material, open" % (i + 1), eyes != null and eyes != body.mesh.surface_get_material(2)
			and str(eyes.get("albedo_texture").resource_path).contains("eye open"), eyes.get("albedo_texture").resource_path if eyes else null)
	var cs = cu.get_script()
	var a0 = controls[0].customization_assigner
	var d0 = room.get_node("CouchLobbyDouble1").find_children("customization assigner", "", true, false)[0]
	var kept: Array = cs.look_of(a0)
	ok("P1 double wears P1's look", cs.look_of(d0) == cs.look_of(a0), [cs.look_of(a0), cs.look_of(d0)])
	var cam1: Camera3D = cu.get_node("CouchLobbyPhoto1").get_child(0)
	var menu: Node = load("res://scenes/character_customization.tscn").instantiate()
	var menu_cam: Camera3D = menu.get_node("viewport_character preview/character preview camera parent/camera_character preview feed")
	var pose: Transform3D = _chain(menu.get_node("main character2")).affine_inverse() * _chain(menu_cam)
	var menu_fov: float = menu_cam.fov
	menu.free()
	var double1: Node3D = room.get_node("CouchLobbyDouble1/main character2")
	var menu_at: Transform3D = (double1.global_transform * pose).orthonormalized()
	var head: Vector3 = d0.bone_attachment_glasses.global_position
	var face := _face_dir(d0)
	face.y = 0.0
	var from_head: Vector3 = cam1.global_position - head
	var flat := Vector3(from_head.x, 0.0, from_head.z)
	var menu_off: Vector3 = menu_at.origin - head
	var look := -cam1.global_basis.z
	ok("P1 camera head-on: on the face's line, looking straight back", rad_to_deg(flat.angle_to(face)) < 1.0
		and rad_to_deg(Vector3(look.x, 0.0, look.z).angle_to(-flat)) < 0.5, [rad_to_deg(flat.angle_to(face)), cam1.global_position, head])
	ok("P1 camera at the menu camera's distance, height, tilt and lens, level", is_equal_approx(flat.length(), Vector2(menu_off.x, menu_off.z).length())
		and absf(from_head.y - menu_off.y) < 0.001 and absf(cam1.global_rotation.x - menu_at.basis.get_euler().x) < 0.001
		and absf(cam1.global_basis.x.y) < 0.001 and is_equal_approx(cam1.fov, menu_fov), [flat.length(), from_head.y, menu_off.y, cam1.global_rotation_degrees, cam1.fov])
	var before: Transform3D = cam1.global_transform
	a0.assign_hat("tophat")
	a0.assign_glasses("reading_glasses")
	a0.assign_suit_color("green")
	await frames(3)
	ok("P1 double follows a changed look", cs.look_of(d0) == ["tophat", "reading_glasses", "green"], cs.look_of(d0))
	ok("P1 camera holds its pose through a hat change (fixed zoom)", cam1.global_transform.is_equal_approx(before), [before.origin, cam1.global_position])
	var d1meshes: Array = room.get_node("CouchLobbyDouble1").find_children("*", "GeometryInstance3D", true, false)
	ok("P1 double still only on its own layer after the change", d1meshes.all(func(g): return g.layers == 1 << 10))
	a0.remove_hat()
	await frames(3)
	ok("P1 camera holds its pose with no hat", cam1.global_transform.is_equal_approx(before), cam1.global_position)

	var canvas: float = lobby.get_viewport().get_visible_rect().size.x
	var r8: Array = cs.card_rects(8, canvas)
	var caption: Label = strip.get_node("CouchLobbyCard1").find_children("*", "Label", true, false)[0]
	var w7: float = caption.get_theme_font("font").get_string_size("WWWWWWW", HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
	ok("a 7-letter name fits a Polaroid caption at 8 cards", w7 <= r8[0].size.x, [w7, r8[0].size.x])
	ok("8 cards fit inside the margins", r8[0].position.x >= 23.9 and r8[7].end.x <= canvas - 23.9 and r8[7].end.y <= 540.0, [r8[0], r8[7]])
	var leave := Rect2(35, 470, 96, 35)
	ok("LEAVE over 8 cards: rows lift to clear the strip", is_equal_approx(cs.lift_for([leave], r8), 505.0 - 426.0), cs.lift_for([leave], r8))
	ok("LEAVE beside 4 cards: no lift", cs.lift_for([leave], cs.card_rects(4, canvas)) == 0.0, cs.card_rects(4, canvas)[0])
	ok("no cards: no lift", cs.lift_for([leave], []) == 0.0)

	var leave_row: Control = lobby.get_node("Control/Lobby/Control/HFlowContainer")
	var home_y: float = leave_row.position.y + cu._lift
	if controls.size() == 8:
		# Named at once, so only the pose holds the cards back (a seat on its name screen has none).
		for i in range(seated.size(), 8):
			lobby.join(20 + i, true)
			controls[i]._on_name_confirmed("P%d" % (i + 1))
		# A new seat's camera sits at the world origin until its double is posed; its card must wait.
		var early := []
		for f in 4:
			await get_tree().process_frame
			for i in range(seated.size(), 8):
				var card := strip.get_node_or_null("CouchLobbyCard%d" % (i + 1)) as Control
				var photo := cu.get_node_or_null("CouchLobbyPhoto%d" % (i + 1)) as SubViewport
				if card and card.visible and (photo.get_child(0) as Camera3D).global_position.is_zero_approx():
					early.append("P%d frame %d" % [i + 1, f])
		ok("joining seats: no card shows before its camera is posed", early.is_empty(), early)
		await frames(4)
		ok("8 seated: the button rows rise above the strip", leave_row.position.y < home_y - 50.0, [home_y, leave_row.position.y])
		for i in range(seated.size(), 8):
			lobby.leave(i)
		await frames(3)
	ok("button rows back home when the strip clears them", is_equal_approx(leave_row.position.y, home_y), [home_y, leave_row.position.y])
	lobby.leave(1)
	await frames(3)
	ok("a left seat's card hides and its camera stops", not strip.get_node("CouchLobbyCard2").visible and
		cu.get_node("CouchLobbyPhoto2").render_target_update_mode == SubViewport.UPDATE_DISABLED)
	# The later steps expect P1's look from before this one.
	a0.assign_hat(kept[0])
	a0.assign_glasses(kept[1])
	a0.assign_suit_color(kept[2])
	await frames(2)

# --- saved names --------------------------------------------------------------

const NAME_PAD := 60

func _name_tags(lobby) -> void:
	say("step: saved names")
	var store = _loader.registry("couch_lobby").get("names")
	ok("the names store is in the registry", store != null and store.has_method("remember"), store)
	if store == null:
		return
	var T: GDScript = store.get_script()
	for n in ["A", "ABCDEFG", "WWWWWWW", "A B", "NATTY D", "MR T JR"]:
		ok("saveable: '%s'" % n, T.is_saveable(n))
	for n in ["", "ABCDEFGH", "P1", "P-1", "abc", "A-B", " AB", "AB ", "A  B", "NATTY DD", " ", 7, null]:
		ok("not saveable: '%s'" % str(n), not T.is_saveable(n))
	ok("remembered: a new name goes on top", T.remembered(["B", "C"], "A") == ["A", "B", "C"])
	ok("remembered: a known name moves to the top", T.remembered(["B", "A", "C"], "A") == ["A", "B", "C"])
	var full: Array = range(T.CAP).map(func(i): return "N" + String.chr(65 + i / 26) + String.chr(65 + i % 26))
	var plus: Array = T.remembered(full, "NEW")
	ok("remembered: a new name on a full list drops the least recently used", plus.size() == T.CAP and plus[0] == "NEW" and not plus.has(full[-1]) and plus.has(full[-2]), [plus.size(), plus[0], plus[-1]])
	ok("remembered on a full list: a known name drops nothing", T.remembered(full, full[-1]).size() == T.CAP)
	ok("forgotten", T.forgotten(["A", "B", "C"], "B") == ["A", "C"] and T.forgotten(["A"], "Z") == ["A"])
	ok("validated: a good list", T.validated({"saved_names": ["A", "B"]}) == {"names": ["A", "B"], "ok": true})
	for bad in [null, [], "x", {}, {"saved_names": "A"}, {"saved_names": null}]:
		ok("validated: unusable root %s" % str(bad), T.validated(bad) == {"names": [], "ok": false})
	ok("validated: bad entries and repeats dropped, the first copy kept", T.validated({"saved_names": ["B", 3, "a", "B", "TOOLONGX", "C"]}) == {"names": ["B", "C"], "ok": false})
	ok("validated: cut to the cap", T.validated({"saved_names": full + ["XYZ"]}) == {"names": full, "ok": false})
	var trip: Dictionary = T.validated(JSON.parse_string(JSON.stringify({"saved_names": ["JERM", "WWWWWWW"]}, "	")))
	ok("validated: a JSON round trip", trip == {"names": ["JERM", "WWWWWWW"], "ok": true}, trip)
	# Not a *.json: the runner fails a run that changes one in the saves folder.
	var scratch := "user://cl_selftest_names.txt"
	var f := FileAccess.open(scratch, FileAccess.WRITE)
	f.store_string("{\"saved_names\": [\"JERM\",")
	f.close()
	var spare = T.new()
	ok("an unreadable names file loads as empty, reported", not spare.load_from(scratch) and spare.names.is_empty())
	spare.remember("ABC")
	ok("the first save keeps the unreadable file as .bad", FileAccess.get_file_as_string(scratch + ".bad") == "{\"saved_names\": [\"JERM\",", FileAccess.file_exists(scratch + ".bad"))
	ok("and writes the new list", T.validated(JSON.parse_string(FileAccess.get_file_as_string(scratch))) == {"names": ["ABC"], "ok": true}, FileAccess.get_file_as_string(scratch))
	spare.remember("DEF")
	ok("later saves leave the .bad copy alone", FileAccess.get_file_as_string(scratch + ".bad").begins_with("{\"saved_names\": [\"JERM\""))
	spare.remember("NATTY D")
	var reread = T.new()
	ok("a name with a space survives the file and a reload", reread.load_from(scratch) and reread.names == ["NATTY D", "DEF", "ABC"], reread.names)
	f = FileAccess.open(scratch, FileAccess.WRITE)
	f.store_string(JSON.stringify({"saved_names": ["NATTY D", " AB", "A  B", "AB "]}))
	f.close()
	ok("a hand-edited file keeps its good spaced name, drops the bad spaces", not reread.load_from(scratch) and reread.names == ["NATTY D"], reread.names)
	for leftover in [scratch, scratch + ".bad", scratch + ".tmp"]:
		DirAccess.remove_absolute(leftover)

	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	store.names = []
	var controls: Array = lobby.local_lobby_player_controls
	var entries: Array = controls.map(func(c): return c.name_entry_selector)
	ok("a names panel on every seat", controls.all(func(c): return c.get_node_or_null("CouchLobbyNamePanel") != null))
	ok("every seat has 7 name letters", entries.all(func(e): return e.character_selectors.size() == 7), entries.map(func(e): return e.character_selectors.size()))
	ok("the letters are the game's selectors, in the name box", entries.all(func(e): return e.character_selectors.all(func(s): return s is LocalLobbyPlayerNameCharacterSelector and s.get_parent() == e)))
	ok("the letters are 18 px before a card scales them (the owner's pick)", entries.all(func(e): return e.character_selectors.all(func(s): return s.character_label.get_theme_font_size("font_size") == 18)))
	ok("every letter has the panel's sounds", entries.all(func(e): return e.hover_speaker != null and e.character_selectors.all(func(s): return s.hover_speaker == e.hover_speaker and s.press_speaker == e.press_speaker)))

	lobby.join(NAME_PAD, true)
	await frames(3)
	# A pad in seat 0 reloads the InputMap (set_ui_action_device), which drops a fake pad's clones.
	var made: bool = MultiplayerInput.core_actions.has(&"right")
	if made:
		MultiplayerInput._create_actions_for_device(NAME_PAD)
	var c = controls[0]
	var e = c.name_entry_selector
	ok("a joined pad is on its name screen", e.active and e.visible)
	ok("with nothing saved, a join goes straight to the letters", e.get_node_or_null("CouchLobbyNameList") == null and e.is_joystick and e.character_selectors[0].visible)
	store.names = ["OLD"]
	if made:
		var steps := []
		for i in 7:
			await _stick_right(NAME_PAD)
			steps.append(e.active_selector_index)
		ok("right steps over all 7 letters and wraps", steps == [1, 2, 3, 4, 5, 6, 0], steps)
		await _stick_right(NAME_PAD)
		await frames(1)
		var arrows: Array = e.character_selectors.map(func(sel): return sel.cycle_previous_element.self_modulate.a + sel.cycle_next_element.self_modulate.a)
		ok("a pad sees arrows on the edited letter only", arrows[1] > 0.0 and arrows.filter(func(a): return a > 0.0).size() == 1, arrows)
	else:
		say("INFO no core actions, the letter steps are skipped")
	e.set_player_name("ABCDEFG")
	e.accept_name()
	await frames(2)
	ok("7 letters confirm as the name", c.player_name == "ABCDEFG", c.player_name)
	ok("a confirmed name is saved, on top", store.names == ["ABCDEFG", "OLD"], store.names)
	c.show_name_entry()
	e.set_player_name("OLD")
	e.accept_name()
	await frames(2)
	ok("confirming a saved name moves it to the top", store.names == ["OLD", "ABCDEFG"], store.names)
	c.show_name_entry()
	e.set_player_name("")
	e.accept_name()
	await frames(2)
	ok("an empty name gets the default and isn't saved", c.player_name.begins_with("P") and store.names == ["OLD", "ABCDEFG"], [c.player_name, store.names])
	await _spaced_names(c, e, store)
	c._on_name_confirmed("DIRECT")
	ok("a name set directly (tests, rejoins, bots) isn't saved", not store.names.has("DIRECT"), store.names)
	lobby.join(-1, false)
	await frames(3)
	var kb = controls[1].name_entry_selector
	ok("a keyboard player keeps every letter's arrows", kb.active and kb.character_selectors.all(func(sel): return sel.cycle_previous_element.self_modulate.a > 0.0 and sel.cycle_next_element.self_modulate.a > 0.0))
	lobby.leave(1)
	lobby.leave(0)
	await frames(2)
	if made:
		MultiplayerInput._delete_actions_for_device(NAME_PAD)
	store.names = kept_names
	store.persist = kept_persist

# The join list. Pad presses go through Input, as a real pad's do.
func _name_list(lobby) -> void:
	say("step: the saved names' join list")
	var store = _loader.registry("couch_lobby").get("names")
	if store == null:
		return
	var P: GDScript = load(_mod_dir("couch_lobby").path_join("name_panel.gd"))
	var N: String = P.NO_NAME
	ok("next_row skips names in use and stops at the ends", P.next_row([N, "", "A", "B", "C"], ["B"], 2, 1) == 4 and P.next_row([N, "", "A", "B"], ["B"], 2, 1) == 2 and P.next_row([N, "", "A"], ["A"], 2, -1) == 1 and P.next_row([N, "", "A"], [], 1, -1) == 0 and P.next_row([N, "", "A"], [], 0, -1) == 0)
	ok("next_row never skips No name or the pencil, a seat's half-typed blank name aside", P.next_row([N, "", "A"], ["", N], 2, -1) == 1 and P.next_row([N, "", "A"], ["", N], 1, -1) == 0)
	ok("first_row opens centred on the highlight", P.first_row(12, 0, 5) == 0 and P.first_row(12, 7, 5) == 5 and P.first_row(12, 11, 5) == 7 and P.first_row(3, 2, 5) == 0 and P.first_row(14, 7) == 4)
	ok("list_items: No name, the pencil, then the names in use after the rest, each in saved order", P.list_items(["A", "B", "C", "D"], ["C", "A"]) == [N, "", "B", "D", "A", "C"] and P.list_items(["A"], []) == [N, "", "A"], P.list_items(["A", "B", "C", "D"], ["C", "A"]))
	ok("No name is never a saveable name", not _loader.compile(_mod_dir("couch_lobby").path_join("name_tags.gd")).is_saveable(N))
	ok("No name reads NO NAME, ANÓNIMO in both Spanishes", P.no_name_text("en") == "NO NAME" and P.no_name_text("ES") == "ANÓNIMO" and P.no_name_text("es_ES") == "ANÓNIMO" and P.no_name_text("zh_CN") == "NO NAME")
	ok("kept_in_view scrolls only at the edges", P.kept_in_view(0, 3, 12, 5) == 0 and P.kept_in_view(0, 4, 12, 5) == 0 and P.kept_in_view(0, 5, 12, 5) == 1 and P.kept_in_view(5, 4, 12, 5) == 4 and P.kept_in_view(9, 11, 12, 5) == 7)
	ok("the list shows 7 rows: No name, the pencil and 5 names", P.ROWS == 7, P.ROWS)
	ok("list_lift: nothing for a list whose panel ends above the strip, the overlap with the panel's pad in the list's units for one below", P.list_lift(400, 1) == 0.0 and P.list_lift(420, 1) == 0.0 and P.list_lift(421, 1) == 1.0 and P.list_lift(436, 1) == 16.0 and P.list_lift(436, 0.5) == 26.0, [P.list_lift(420, 1), P.list_lift(421, 1), P.list_lift(436, 1), P.list_lift(436, 0.5)])
	ok("its strip is close_ups.gd's", P.STRIP_TOP == load(_mod_dir("couch_lobby").path_join("close_ups.gd")).STRIP_TOP)
	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	# More names than the rows, so the list scrolls.
	store.names = ["AAA", "BBB", "CCC", "DDD", "EEE", "FFF", "GGG", "HHH", "III", "JJJ", "KKK", "LLL"]
	var controls: Array = lobby.local_lobby_player_controls
	var made: bool = MultiplayerInput.core_actions.has(&"right")
	if not made:
		say("INFO no core actions, the list's pad checks are skipped")
		store.names = kept_names
		store.persist = kept_persist
		return
	var dev := NAME_PAD + 1
	lobby.join(dev, true)
	await frames(4)
	# A pad in seat 0 reloads the InputMap (set_ui_action_device), which drops a fake pad's clones.
	MultiplayerInput._create_actions_for_device(dev)
	var c = controls[0]
	var e = c.name_entry_selector
	var panel = c.get_node("CouchLobbyNamePanel")
	var list = func(x): return x.name_entry_selector.get_node_or_null("CouchLobbyNameList")
	ok("a join with names saved opens the list", list.call(c) != null)
	ok("while it shows the seat stays active, the letters and accept button hidden, the pad off the letters", e.active and not e.character_selectors.any(func(s2): return s2.visible) and not c.name_accept_button.visible and not e.is_joystick)
	ok("a join starts on the pencil, No name shown above it", panel._lit == P.PENCIL and panel._first == 0, [panel._lit, panel._first])
	ok("the list shows %d rows and its arrows" % P.ROWS, list.call(c) != null and list.call(c).get_child_count() == P.ROWS + 2, list.call(c).get_child_count() if list.call(c) else -1)
	if list.call(c) != null:
		var end: float = list.call(c).get_global_rect().end.y
		var limit: float = P.STRIP_TOP - P.STRIP_GAP
		var k: float = list.call(c).get_global_transform().get_scale().y
		var back_end: float = end + P.LIST_BACK_PAD * k
		say("INFO the list ends at y %.1f, its panel at %.1f, lifted %.1f on its card" % [end, back_end, panel._lift])
		ok("the list's panel ends above the Polaroids' strip, lifted only as far as that takes", back_end <= limit + 0.5 and (panel._lift == 0.0 or absf(back_end - limit) < 0.5), [back_end, panel._lift])
		var up: Control = list.call(c).get_child(0)
		var up_art: Control = up.get_child(0) if up.get_child_count() == 1 else up
		var clear: float = list.call(c).get_child(1).get_global_rect().position.y - up_art.get_global_rect().end.y
		ok("the up arrow stands %.0f clear of the row under it" % P.ARROW_CLEAR, up_art is TextureRect and absf(clear - P.ARROW_CLEAR * k) < 0.5 and up_art.get_global_rect().size.y > 15.0 * k, [clear, up_art.get_global_rect()])
		var backs: Array = list.call(c).draw.get_connections().filter(func(d): return d.callable.get_method() == &"_draw_back")
		ok("the list draws its panel behind it: dark grey at 20%, 6 past it", backs.size() == 1 and P.LIST_BACK.is_equal_approx(Color(0.12, 0.12, 0.12, 0.2)) and P.LIST_BACK_PAD == 6.0, [backs.size(), P.LIST_BACK])
	var shown_rows: Array = list.call(c).get_children().filter(func(r): return r is Button) if list.call(c) else []
	var nn: Button = shown_rows[0] if not shown_rows.is_empty() else null
	ok("No name is the top row, a bold word, dimmed until lit", nn != null and nn.text == P.no_name_text(TranslationServer.get_locale()) and nn.get_theme_font("font") is FontVariation and (nn.get_theme_font("font") as FontVariation).variation_embolden > 0.0 and nn.self_modulate.a < 1.0, [nn.text if nn else null])
	await frames(2)
	await _list_shape(P, panel, list.call(c))
	# The A that opened the list (a join's, or B's way back here) is still down when it opens.
	_pad(dev, 0, true)
	await frames(2)
	c._on_name_confirmed("TMP")
	c.show_name_entry()
	await frames(4)
	_pad(dev, 0, false)
	await frames(3)
	ok("an A held as the list opens picks nothing", list.call(c) != null and not c.active and panel._lit == P.PENCIL, [list.call(c) != null, c.active, panel._lit])
	await _tap(dev, 0)
	ok("A on the pencil shows the letters, the name not confirmed", list.call(c) == null and e.is_joystick and e.character_selectors[0].visible and not c.active)
	ok("and they start blank", P.shown_name(e) == "", P.shown_name(e))
	e.set_player_name("TMP")
	await _tap(dev, 0)
	ok("a second A confirms from the letters", c.active, c.player_name)
	c.show_name_entry()
	await frames(3)
	ok("B back from the outfit opens the list again, on the seat's own saved name", list.call(c) != null and panel._items[panel._lit] == "TMP", panel._items)
	for i in 3:
		await _tap(dev, 12, 1)
	ok("down steps through the names", panel._items[panel._lit] == "CCC", [panel._lit, panel._items])
	await _tap(dev, 0)
	ok("A on a name confirms it", c.active and c.player_name == "CCC", c.player_name)
	ok("and moves it to the top", store.names[0] == "CCC", store.names)
	c.show_name_entry()
	await frames(3)
	ok("back with B, the highlight is on the seat's own name", panel._items.size() > panel._lit and panel._items[panel._lit] == "CCC", panel._items)
	c._on_name_confirmed("CCC")
	await frames(2)
	ok("a name set directly closes the list and puts the letters back", list.call(c) == null and e.character_selectors[0].visible and e.is_joystick == c.is_joystick)

	var dev2 := dev + 1
	MultiplayerInput._create_actions_for_device(dev2)
	lobby.join(dev2, true)
	await frames(4)
	var c2 = controls[1]
	var p2 = c2.get_node("CouchLobbyNamePanel")
	ok("a join onto a name in use lists it after the free ones, on the pencil", p2._lit == P.PENCIL and p2._items == P.list_items(store.names, ["CCC"]) and p2._items.back() == "CCC", p2._items)
	await _tap(dev2, 12, 1)
	ok("a name another seat uses is skipped", store.names[0] == "CCC" and p2._items[p2._lit] == store.names[1], [store.names, p2._lit])
	for i in p2._items.size():
		await _tap(dev2, 12, 1)
	ok("down stops at the last free name", p2._items[p2._lit] == p2._items[-2] and p2._items.back() == "CCC", [p2._lit, p2._items])
	var rows: Array = list.call(c2).get_children().filter(func(r): return r is Button) if list.call(c2) else []
	var taken: Array = rows.filter(func(r): return r.text == "CCC")
	ok("the name in use below it shows there, dimmed", taken.size() == 1 and taken[0].self_modulate.a < 0.5 and taken[0].disabled, taken.map(func(r): return r.self_modulate.a))
	ok("a pad player's rows take no mouse", not rows.is_empty() and rows.all(func(r): return r.mouse_filter == Control.MOUSE_FILTER_IGNORE))
	if list.call(c2) and controls.size() > 2:
		var r0: Rect2 = list.call(c2).get_global_rect()
		var r1: Rect2 = controls[2].name_entry_selector.get_global_rect()
		ok("the list stays clear of the next seat's name box", not r0.intersects(r1), [r0, r1])
	# A name set directly changes no saved list, and a leave sends no signal: the open list follows both.
	var dev3 := dev + 2
	MultiplayerInput._create_actions_for_device(dev3)
	lobby.join(dev3, true)
	await frames(4)
	var lit2: String = p2._items[p2._lit]
	controls[2]._on_name_confirmed("AAA")
	await frames(3)
	ok("a name taken in another seat moves after the free ones, the highlight kept", p2._items == P.list_items(store.names, ["CCC", "AAA"]) and p2._items[p2._lit] == lit2, [p2._items, p2._lit, lit2])
	lobby.leave(2)
	await frames(3)
	ok("a seat leaving puts its name back among the free ones, the highlight kept", p2._items == P.list_items(store.names, ["CCC"]) and p2._items.back() == "CCC" and p2._items[p2._lit] == lit2, [p2._items, p2._lit, lit2])
	MultiplayerInput._delete_actions_for_device(dev3)
	lobby.leave(1)
	await frames(2)
	ok("leaving closes the list", list.call(c2) == null and c2.name_entry_selector.character_selectors[0].visible)

	lobby.join(-1, false)
	await frames(4)
	var kc = controls[1]
	ok("a keyboard player gets the list too", list.call(kc) != null)
	var krows: Array = list.call(kc).get_children().filter(func(r): return r is Button) if list.call(kc) else []
	ok("a keyboard player's rows take the mouse", not krows.is_empty() and krows.all(func(r): return r.mouse_filter == Control.MOUSE_FILTER_STOP))
	var aaa: Array = krows.filter(func(r): return r.text == "AAA")
	if aaa.size() == 1:
		aaa[0].pressed.emit()
		await frames(2)
	ok("a keyboard player's click picks the name", kc.active and kc.player_name == "AAA", kc.player_name)
	await _keyboard_list(P, kc, list)
	lobby.leave(1)
	lobby.leave(0)
	await frames(2)
	MultiplayerInput._delete_actions_for_device(dev)
	MultiplayerInput._delete_actions_for_device(dev2)
	# No name: up from the pencil, then A. The game names a blank seat P<n>; the store keeps nothing.
	var dev4 := dev + 3
	MultiplayerInput._create_actions_for_device(dev4)
	lobby.join(dev4, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev4)
	var c4 = controls[0]
	var p4 = c4.get_node("CouchLobbyNamePanel")
	var before: Array = store.names.duplicate()
	await _tap(dev4, JOY_BUTTON_DPAD_UP, 1)
	ok("up from the pencil lights No name", p4._lit == 0, p4._lit)
	await _tap(dev4, JOY_BUTTON_A)
	ok("A on No name confirms the seat's P<n>", c4.active and c4.player_name == "P%d" % (c4.assigned_player_id + 1) and list.call(c4) == null, c4.player_name)
	ok("and saves nothing", store.names == before, store.names)
	lobby.leave(0)
	await frames(2)
	MultiplayerInput._delete_actions_for_device(dev4)
	store.names = kept_names
	store.persist = kept_persist

# A keyboard player on the list: the game's up and down keys and the wheel step it and scroll it, only a
# moving pointer lights a row, and Enter picks. Seat 0 holds CCC, so the keyboard's last free row is 12.
func _keyboard_list(P: GDScript, kc, list: Callable) -> void:
	var kp = kc.get_node("CouchLobbyNamePanel")
	kc.show_name_entry()
	await frames(3)
	ok("back to the list, on the keyboard player's own name", list.call(kc) != null and kp._items[kp._lit] == "AAA", [kp._lit, kp._items])
	if list.call(kc) == null:
		return
	var from: int = kp._lit
	await _key_tap(KEY_DOWN)
	ok("the keyboard's Down steps the list", kp._lit == from + 1, kp._lit)
	await _key_tap(KEY_S)
	ok("and its S", kp._lit == from + 2, kp._lit)
	for i in P.ROWS:
		await _key_tap(KEY_DOWN)
	ok("Down past the bottom row scrolls the list, the lit row in view", kp._lit == from + 2 + P.ROWS and kp._first > 0 and kp._lit < kp._first + P.ROWS, [kp._lit, kp._first])
	await _key_tap(KEY_UP)
	ok("and Up steps back", kp._lit == from + 1 + P.ROWS, kp._lit)
	# The lobby opens under its Loading overlay, which takes the mouse for the 2 s of its fade.
	var cover: Control = get_tree().current_scene.loading_screen
	for i in 40:
		if not cover.visible:
			break
		await get_tree().create_timer(0.1).timeout
	ok("the lobby's Loading overlay is gone before the pointer rows", not cover.visible, cover.visible)
	var lit_row := func() -> Button:
		var rows: Array = list.call(kc).get_children().filter(func(r): return r is Button)
		return rows[kp._lit - kp._first]
	var at: Vector2 = lit_row.call().get_global_rect().get_center()
	var on: int = kp._lit
	_mouse(at)
	await frames(2)
	ok("a pointer moving on the lit row keeps it", kp._lit == on, kp._lit)
	_mouse(at, MOUSE_BUTTON_WHEEL_UP)
	await frames(2)
	ok("the wheel steps the list", kp._lit == on - 1, kp._lit)
	await _key_tap(KEY_UP)
	ok("a row rebuilt under a resting pointer leaves the highlight where the keys put it (headless: no real cursor; the owner's check)", kp._lit == on - 2, kp._lit)
	_mouse(at + Vector2(1, 0))
	await frames(2)
	ok("a moving pointer lights the row under it", kp._lit == on, kp._lit)
	# Names in use sort last, so only a short list shows one; the hover is called as a dimmed row's motion calls it.
	var lit_node: Node = lit_row.call()
	kp._hover(kp._items.find("CCC"))
	await frames(1)
	ok("the pointer over a name in use leaves the highlight and the list as they were", kp._lit == on and is_instance_valid(lit_node) and lit_node.get_parent() == list.call(kc), [kp._lit, kp._first, kp._items.size(), kp.in_use()])
	var want: String = kp._items[kp._lit]
	await _key_tap(KEY_ENTER, false)
	ok("the keyboard's Enter picks the lit name", kc.active and kc.player_name == want and list.call(kc) == null, [kc.player_name, want])

func _key_tap(key: Key, physical := true) -> void:
	var k := InputEventKey.new()
	if physical:
		k.physical_keycode = key
	else:
		k.keycode = key
	for down in [true, false]:
		k = k.duplicate()
		k.pressed = down
		Input.parse_input_event(k)
		Input.flush_buffered_events()
		await frames(1 if down else 3)

# A motion to `at` (the canvas), or with a wheel button, a wheel step there; through the GUI's own picking.
func _mouse(at: Vector2, wheel := MOUSE_BUTTON_NONE) -> void:
	var e: InputEventMouse
	if wheel == MOUSE_BUTTON_NONE:
		e = InputEventMouseMotion.new()
		e.relative = Vector2(1, 0)
	else:
		e = InputEventMouseButton.new()
		e.button_index = wheel
		e.pressed = true
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)

# Sets the 7 letters as the spinners would leave them, "-" for a blank.
func _spell(e, word: String) -> void:
	for i in e.character_selectors.size():
		e.character_selectors[i].set_character(word[i] if i < word.length() else "-")

# A run of blank letters between words confirms as one space; the game's own confirm closes it up.
func _spaced_names(c, e, store) -> void:
	say("step: spaces in names")
	var panel = c.get_node("CouchLobbyNamePanel")
	var kept: Array = store.names.duplicate()
	for t in [["NATTY D", "NATTYD", "NATTY D"], ["P 1", "P1", ""], ["ABC", "ABC", ""], ["AB C", "ABD", ""], ["", "AB", ""]]:
		ok("the letters '%s' confirmed as '%s' respace to '%s'" % t, panel.respaced(t[0], t[1]) == t[2], panel.respaced(t[0], t[1]))
	for t in [["NATTY-D", "NATTY D", 5], ["MR-T-JR", "MR T JR", 2], ["-AB--C-", "AB C", 2], ["--ABC--", "ABC", -1]]:
		c.show_name_entry()
		_spell(e, t[0])
		ok("the letters '%s' read as '%s'" % [t[0], t[1]], panel.shown_name(e) == t[1], panel.shown_name(e))
		e.accept_name()
		await frames(2)
		ok("and confirm as '%s' on the card, saved on top" % t[1], c.active and c.player_name == t[1] and c.name_label.text.contains(t[1]) and store.names[0] == t[1], [c.player_name, c.name_label.text, store.names])
		c.show_name_entry()
		await frames(2)
		var gap: String = e.character_selectors[t[2]].character_label.text if t[2] >= 0 else " "
		ok("and come back to the letters as '%s', the gap a space" % t[1], panel.shown_name(e) == t[1] and gap == " ", [panel.shown_name(e), gap])
		e.accept_name()
		await frames(2)
		ok("confirmed again unchanged", c.player_name == t[1] and store.names[0] == t[1] and store.names.count(t[1]) == 1, [c.player_name, store.names])
	e.name_confirmed.disconnect(panel._on_name_confirmed)
	c.show_name_entry()
	_spell(e, "NATTY-D")
	e.accept_name()
	await frames(2)
	ok("negative control: without the panel, the game's confirm closes the gap up", c.player_name == "NATTYD", c.player_name)
	e.name_confirmed.connect(panel._on_name_confirmed)
	store.names = kept

# As wide as the letters' row, names centred, the pencil a filled bar across it,
# the pencil itself 1:1 on screen at a whole scale of its art, as long as the bar's room allows.
func _list_shape(P: GDScript, panel, l: Control) -> void:
	if l == null:
		return
	var w: float = P.letters_width(panel.entry)
	ok("the list is as wide as the 7 letters' row (%.0f on the card)" % w, w > 0.0 and absf(l.size.x - w) < 0.5, [l.size.x, w])
	var rows: Array = l.get_children().filter(func(r): return r is Button)
	ok("No name and the names are centred", rows.filter(func(r): return r != rows[P.PENCIL]).all(func(r): return r.alignment == HORIZONTAL_ALIGNMENT_CENTER and absf(r.size.x - w) < 0.5))
	var bar: Button = rows[P.PENCIL] if rows.size() > P.PENCIL else null
	var fill = bar.get_theme_stylebox("normal") if bar else null
	ok("the pencil row is a filled bar across the list", bar != null and not bar.flat and fill is StyleBoxFlat and fill.bg_color == P.BAR_FILL and absf(bar.size.x - w) < 0.5 and absf(bar.size.y - P.BAR_HEIGHT) < 0.5, [bar.size if bar else null])
	var pens: Array = bar.find_children("*", "TextureRect", true, false) if bar else []
	ok("the bar has its pencil", pens.size() == 1)
	if pens.size() == 1:
		var t: TextureRect = pens[0]
		var tex: Vector2 = t.texture.get_size()
		var shown: Vector2 = t.get_global_rect().size
		var k: float = tex.y / panel._bare.get_height()
		var room: float = bar.get_global_rect().size.x - 2 * P.BAR_PAD
		ok("the pencil is 1:1 on screen at a whole scale (%.0fx), end to end within %d px" % [k, ceili(k)], absf(shown.x - tex.x) < 0.05 and absf(shown.y - tex.y) < 0.05 and absf(k - roundf(k)) < 0.001 and k >= 1.0 and tex.x <= room + 0.05 and room - tex.x < k, [shown, tex, room])
	var a: Image = P.pencil_of_length(panel._bare, 50)
	var same := true
	for y in a.get_height():
		for x in 10:
			same = same and a.get_pixel(x, y) == panel._bare.get_pixel(x, y) and a.get_pixel(a.get_width() - 1 - x, y) == panel._bare.get_pixel(panel._bare.get_width() - 1 - x, y)
		same = same and a.get_pixel(30, y) == panel._bare.get_pixel(P.SHAFT_FROM, y)
	ok("pencil_of_length: 50 long, the point and the end as drawn, the shaft repeated", a.get_width() == 50 and same, a.get_width())
	ok("pencil_scale: the largest whole scale that fits, 0 when none", P.pencil_scale(10, 32, 90) == 3 and P.pencil_scale(10, 22, 106) == 2 and P.pencil_scale(10, 22, 30) == 1 and P.pencil_scale(10, 9, 90) == 0)

# A name saved through the real presses shows in the list afterwards: a pad's A then B, a keyboard's
# Enter and Accept then its X key, and a seat that opened on its letters while nothing was saved.
func _name_saved_paths(lobby) -> void:
	say("step: a saved name shows afterwards")
	var store = _loader.registry("couch_lobby").get("names")
	if store == null or not MultiplayerInput.core_actions.has(&"right"):
		say("INFO no store or core actions, skipped")
		return
	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	store.names = []
	var controls: Array = lobby.local_lobby_player_controls
	var list = func(x): return x.name_entry_selector.get_node_or_null("CouchLobbyNameList")
	var dev := NAME_PAD + 3
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	var c = controls[0]
	var e = c.name_entry_selector
	say("INFO pad join, nothing saved: list %s, letters '%s'" % [list.call(c) != null, e.get_node("../CouchLobbyNamePanel").shown_name(e)])
	e.set_player_name("JO")
	await _tap(dev, JOY_BUTTON_A)
	ok("a pad's A on the letters confirms and saves", c.active and store.names.has("JO"), [c.active, c.player_name, store.names])
	await _tap(dev, JOY_BUTTON_B)
	ok("the pad's B back from the outfit opens the list with the name", list.call(c) != null and c.get_node("CouchLobbyNamePanel")._items.has("JO"), [list.call(c) != null, e.active, store.names])

	lobby.join(-1, false)
	await frames(4)
	var kc = controls[1]
	var ke = kc.name_entry_selector
	var kp = kc.get_node("CouchLobbyNamePanel")
	if list.call(kc) != null:
		kp._pick(kp.PENCIL)
		await frames(2)
	ke.set_player_name("KB")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	Input.flush_buffered_events()
	await frames(2)
	enter = enter.duplicate()
	enter.pressed = false
	Input.parse_input_event(enter)
	Input.flush_buffered_events()
	await frames(2)
	ok("the keyboard's Enter on the letters confirms and saves", kc.active and store.names.has("KB"), [kc.active, store.names, get_viewport().gui_get_focus_owner()])
	kc.show_name_entry()
	await frames(3)
	if list.call(kc) != null:
		kp._pick(kp.PENCIL)
		await frames(2)
	ke.set_player_name("KBB")
	kc.name_accept_button.pressed.emit()
	await frames(2)
	ok("the keyboard's Accept confirms and saves", kc.active and store.names.has("KBB"), [kc.active, store.names])
	_key(KEY_X, true)
	await frames(2)
	_key(KEY_X, false)
	await frames(3)
	ok("the keyboard's X key back from the outfit opens the list with the name", list.call(kc) != null and kp._items.has("KB"), [list.call(kc) != null, ke.active])
	lobby.leave(1)
	lobby.leave(0)
	await frames(2)
	MultiplayerInput._delete_actions_for_device(dev)
	store.names = kept_names
	store.persist = kept_persist

# Back on the name screen: a pad's X or the keyboard's X key takes the letters back to the
# list; a pad's X on the list, or on the letters with nothing saved, drops the player out.
func _name_back(lobby) -> void:
	say("step: back on the name screen")
	var store = _loader.registry("couch_lobby").get("names")
	if store == null:
		return
	var P: GDScript = load(_mod_dir("couch_lobby").path_join("name_panel.gd"))
	ok("back is a pad's X, the keyboard's X key, a GameCube pad's own B", P.back_action(true, &"") == &"action_3" and P.back_action(false, &"") == &"action_2" and P.back_action(true, &"action_2") == &"action_2")
	ok("back: the letters to the list, the list to dropped out (pads only), no list to dropped out", P.back_does(false, true, true) == "list" and P.back_does(false, true, false) == "list" and P.back_does(true, true, true) == "leave" and P.back_does(false, false, true) == "leave" and P.back_does(true, true, false) == "" and P.back_does(false, false, false) == "")
	if not MultiplayerInput.core_actions.has(&"right"):
		say("INFO no core actions, the presses are skipped")
		return
	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	store.names = ["AAA", "BBB"]
	var controls: Array = lobby.local_lobby_player_controls
	var list = func(x): return x.name_entry_selector.get_node_or_null("CouchLobbyNameList")
	var dev := NAME_PAD + 5
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	var c = controls[0]
	var e = c.name_entry_selector
	var panel = c.get_node("CouchLobbyNamePanel")
	ok("the panel marks its controls, so GameCube Controller Support's drop-out stands aside", c.has_meta(&"couch_lobby_name_back"))
	await _tap(dev, JOY_BUTTON_A)
	e.set_player_name("ZZ")
	ok("A on the pencil: the letters", list.call(c) == null and e.character_selectors[0].visible)
	_pad(dev, JOY_BUTTON_X, true)
	await frames(5)
	ok("X on the letters: back on the list, still seated, nothing confirmed", list.call(c) != null and lobby.player_data.has(0) and not c.active, [list.call(c) != null, lobby.player_data.keys(), c.active])
	ok("and the letters put back as they opened", P.shown_name(e) == "P1", P.shown_name(e))
	ok("the X held from the letters doesn't also drop out", lobby.player_data.has(0), lobby.player_data.keys())
	_pad(dev, JOY_BUTTON_X, false)
	await frames(3)
	await _tap(dev, JOY_BUTTON_B)
	ok("a pad's B on the list does nothing", lobby.player_data.has(0) and list.call(c) != null)
	await _tap(dev, JOY_BUTTON_X)
	ok("X on the list drops the player out", not lobby.player_data.has(0) and c.assigned_player_id == -1, lobby.player_data.keys())

	store.names = []
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	ok("nothing saved: straight to the letters", list.call(c) == null and e.character_selectors[0].visible)
	var dev2 := dev + 1
	MultiplayerInput._create_actions_for_device(dev2)
	lobby.join(dev2, true)
	await frames(4)
	var c2 = controls[1]
	c2.name_entry_selector.set_player_name("QQ")
	store.remember("NEW")
	await frames(2)
	ok("a name saved elsewhere: an untouched seat's letters switch to the list", list.call(c) != null)
	ok("a seat mid-typing stays on its letters", list.call(c2) == null and c2.name_entry_selector.character_selectors[0].visible)
	await _tap(dev2, JOY_BUTTON_X)
	ok("and its X takes it to the list", list.call(c2) != null and lobby.player_data.has(1), [list.call(c2) != null, lobby.player_data.keys()])
	await _tap(dev, JOY_BUTTON_A)
	ok("A on the pencil: seat 1 on its letters", list.call(c) == null and e.character_selectors[0].visible)
	store.remember("NEWER")
	await frames(2)
	ok("a name saved elsewhere leaves a seat that chose the pencil on its letters", list.call(c) == null and e.character_selectors[0].visible)
	lobby.leave(1)
	lobby.leave(0)
	await frames(2)
	store.names = []
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	# Seat 0's drop-out rebuilt the InputMap, so the fake pad's last X release reached no action.
	_pad(dev, JOY_BUTTON_X, false)
	await frames(2)
	await _tap(dev, JOY_BUTTON_X)
	ok("nothing saved: X on the letters drops out", not lobby.player_data.has(0), lobby.player_data.keys())
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	await frames(2)
	var arrows: Array = e.character_selectors.map(func(sel): return sel.cycle_previous_element.self_modulate.a + sel.cycle_next_element.self_modulate.a)
	ok("rejoined after dropping out from the first letter: arrows on the edited letter only", arrows[0] > 0.0 and arrows.filter(func(a): return a > 0.0).size() == 1, arrows)
	lobby.leave(0)
	await frames(2)

	# The owner's report: the pencil opened on the seat's last name instead of blank letters.
	store.names = ["AAA", "BBB"]
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	_pad(dev, JOY_BUTTON_X, false)
	await frames(2)
	c._on_name_confirmed("AAA")
	c.show_name_entry()
	await frames(3)
	await _tap(dev, JOY_BUTTON_DPAD_UP, 1)
	await _tap(dev, JOY_BUTTON_A)
	ok("the pencil after a name: the letters start blank", list.call(c) == null and P.shown_name(e) == "" and e.active_selector_index == 0, [P.shown_name(e), e.active_selector_index])
	var shrink: float = c.get_global_transform().get_scale().y
	var letters_on_screen: int = P.ROW_FONT if shrink < 1.0 else P.LETTER_SIZE
	ok("the list and letters keep their on-screen size on this card (x%.2f)" % shrink, absf(panel.row_font * shrink - P.ROW_FONT) <= 0.5 and absf(panel.letter_font * shrink - letters_on_screen) <= 0.5, [panel.row_font, panel.letter_font, shrink])
	ok("letter_pitch: the owner's 11 at 18 unscaled; whole screen pixels at 0.7, 0.75, 0.8; never tighter", P.letter_pitch(18, 1.0) == 11 and P.letter_pitch(23, 0.7) == 20 and P.letter_pitch(23, 0.75) == 20 and P.letter_pitch(23, 0.8) == 20 and P.letter_pitch(20, 0.65) == 20 and P.letter_pitch(23, 0.65) == 22, [P.letter_pitch(18, 1.0), P.letter_pitch(23, 0.7), P.letter_pitch(23, 0.65)])
	MultiplayerInput._create_actions_for_device(dev2)
	store.names = []
	lobby.join(dev2, true)
	await frames(4)
	var e2 = controls[1].name_entry_selector
	e.set_player_name("WWWWWWW")
	e2.set_player_name("WWWWWWW")
	await frames(3)
	var r0 := _shown_rect(e)
	var r1 := _shown_rect(e2)
	ok("seven Ws on two neighbouring seats' letters don't touch", r0.end.x <= r1.position.x, [r0, r1])
	lobby.leave(1)
	lobby.leave(0)
	await frames(2)

	store.names = ["AAA"]
	lobby.join(-1, false)
	await frames(4)
	var kc = controls[0]
	var kp = kc.get_node("CouchLobbyNamePanel")
	ok("a keyboard join opens the list", list.call(kc) != null)
	await frames(2)
	kp._pick(kp.PENCIL)
	await frames(2)
	_key(KEY_X, true)
	await frames(2)
	_key(KEY_X, false)
	await frames(3)
	ok("the keyboard's X key on the letters: back on the list", list.call(kc) != null and lobby.player_data.has(0))
	_key(KEY_X, true)
	await frames(2)
	_key(KEY_X, false)
	await frames(3)
	ok("the keyboard's X key on the list does nothing", list.call(kc) != null and lobby.player_data.has(0))
	lobby.leave(0)
	await frames(2)
	MultiplayerInput._delete_actions_for_device(dev)
	MultiplayerInput._delete_actions_for_device(dev2)
	store.names = kept_names
	store.persist = kept_persist

# The game's back on the outfit opens the name screen even from ready; with the mod, B from ready
# unreadies (outfit kept) and B again opens the name screen. The host's B from LEAVE returns to the checkmark.
func _ready_back(lobby) -> void:
	say("step: back from ready")
	var R: GDScript = load(_mod_dir("couch_lobby").path_join("ready_back.gd"))
	ok("back unreadies only a ready, active, controllable seat off the main buttons", R.unreadies(true, true, false, true, true) and not R.unreadies(true, true, false, false, true) and not R.unreadies(false, true, false, true, true) and not R.unreadies(true, false, false, true, true) and not R.unreadies(true, true, true, true, true) and not R.unreadies(true, true, false, true, false))
	var store = _loader.registry("couch_lobby").get("names")
	if store == null or not MultiplayerInput.core_actions.has(&"right"):
		say("INFO no saved names or no core actions, the presses are skipped")
		return
	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	store.names = []
	var dev := NAME_PAD + 7
	lobby.join(dev, true)
	await frames(4)
	MultiplayerInput._create_actions_for_device(dev)
	var c = lobby.local_lobby_player_controls[0]
	var e = c.name_entry_selector
	e.set_player_name("RB")
	e.accept_name()
	await frames(2)
	c.change_hat(1)
	var hat = c.customization_assigner.get_assigned_hat()
	c.set_player_ready(true)
	await frames(2)
	await _tap(dev, JOY_BUTTON_B)
	ok("B from ready: not ready, still on the outfit", not c.is_ready and c.active and c.can_control and not e.active, [c.is_ready, c.active, c.can_control, e.active])
	ok("and the outfit kept", c.customization_assigner.get_assigned_hat() == hat and hat != "none", [hat, c.customization_assigner.get_assigned_hat()])
	# Readied from the checkmark, as a player does; down from it is the host's way to LEAVE.
	c.active_element.self_modulate.a = 0.5
	c.active_element = c.ready_element
	c.set_player_ready(true)
	await frames(2)
	await _tap(dev, JOY_BUTTON_DPAD_DOWN, 1)
	var on_leave: bool = c.main_button_focused == c.leave_button
	await _tap(dev, JOY_BUTTON_B)
	ok("the host's B from LEAVE while ready: not ready, back on the checkmark, LEAVE let go", on_leave and not c.is_ready and c.main_button_focused == null and c.active_element == c.ready_element and not c.leave_button.has_focus(), [on_leave, c.is_ready, c.main_button_focused, c.active_element == c.ready_element])
	await _tap(dev, JOY_BUTTON_B)
	ok("B again: the name screen", e.active and not c.active, [e.active, c.active])
	lobby.leave(0)
	await frames(2)
	MultiplayerInput._delete_actions_for_device(dev)
	store.names = kept_names
	store.persist = kept_persist

# The game's join starts a seat on no hat, no glasses and its colour; with the mod, a pad that drops
# out and joins again in the same lobby gets back what it last wore there. Another pad doesn't.
func _rejoin_outfit(lobby) -> void:
	say("step: a pad's outfit kept through a rejoin")
	var store = _loader.registry("couch_lobby").get("names")
	var kept_names: Array = store.names.duplicate() if store != null else []
	var kept_persist: bool = store.persist if store != null else false
	if store != null:
		store.persist = false
		store.names = []
	var R: GDScript = load(_mod_dir("couch_lobby").path_join("rejoin_outfit.gd"))
	var dev := NAME_PAD + 8
	var other := NAME_PAD + 9
	var c = lobby.local_lobby_player_controls[0]
	var a = c.customization_assigner
	var wear = func(): return [str(a.get_assigned_hat()), R.glasses_of(a.bone_attachment_glasses), a.assigned_suit_color]
	lobby.join(dev, true)
	await frames(4)
	var fresh: Array = wear.call()
	c.change_hat(1)
	a.assign_glasses("sunglasses")
	c.change_color(1)
	await frames(2)
	var worn: Array = wear.call()
	ok("the outfit changed from the join's", worn != fresh and worn[1] == "sunglasses", [fresh, worn])
	lobby.leave(0)
	await frames(2)
	lobby.join(dev, true)
	await frames(4)
	ok("the same pad joining again wears it again", wear.call() == worn, [worn, wear.call()])
	lobby.leave(0)
	await frames(2)
	lobby.join(other, true)
	await frames(4)
	ok("another pad in that seat starts on the game's outfit", wear.call() == fresh, [fresh, wear.call()])
	lobby.leave(0)
	await frames(2)
	if store != null:
		store.names = kept_names
		store.persist = kept_persist

const MAIN_MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"

# The game's two Spanish languages: its codes read as themselves, and the Options row relabelled on the game's
# own locale_changed, as the language menu does. The game's language is put back after.
func _names_spanish(helper: Node, row: Button) -> void:
	var langs := {"ES": "ES", "ES_ES": "ES_ES", "es_ES": "ES_ES", "es": "ES", "ZHS": "ZHS", "DE": "EN", "PT_BR": "EN"}
	var wrong := langs.keys().filter(func(k): return helper.lang_of(k) != langs[k])
	ok("the saved names read the game's language as EN, ZHS, ZHT, ES or ES_ES", wrong.is_empty(), wrong)
	var before := TranslationServer.get_locale()
	for lang in ["ES", "ES_ES"]:
		TranslationServer.set_locale(lang)
		Globals.locale_changed.emit()
		await frames(1)
		ok("the Saved names row in %s (the game's locale reads %s)" % [lang, TranslationServer.get_locale()], row.text == "Nombres guardados", row.text)
	TranslationServer.set_locale(before)
	Globals.locale_changed.emit()
	await frames(1)

# The saved names' page under the main menu's Options: Y twice or the mark clicked twice deletes, B backs out.
func _options_page() -> void:
	say("step: the saved names' Options page")
	var store = _loader.registry("couch_lobby").get("names")
	if store == null:
		return
	var kept_names: Array = store.names.duplicate()
	var kept_persist: bool = store.persist
	store.persist = false
	store.names = ["AAA", "BBB", "CCC"]
	Globals.splash_screen_viewed = true
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	await frames(30)
	await get_tree().create_timer(2.0).timeout
	var menu: Node = null
	var root := get_tree().current_scene
	for n in [root] + root.find_children("*", "Control", true, false):
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("main_menu/scripts/main_menu.gd"):
			menu = n
	var helper: Node = menu.get_node_or_null("CouchLobbySavedNames") if menu else null
	ok("the main menu has the saved names' helper", helper != null)
	if helper == null:
		store.names = kept_names
		store.persist = kept_persist
		return
	var lang: Button = menu.options_language_button
	var row: Button = lang.get_parent().get_node_or_null("CouchLobbySavedNamesButton")
	ok("a Saved names row right after Language", row != null and row.get_index() == lang.get_index() + 1, row.get_index() if row else -1)
	ok("it reads Saved names in the game's language", row != null and row.text == helper.pick("Saved names", "已保存的名字", "已儲存的名字", "Nombres guardados", "Nombres guardados"), row.text if row else "")
	ok("Language's explicit down neighbour, if any, is the new row", lang.focus_neighbor_bottom.is_empty() or lang.get_node(lang.focus_neighbor_bottom) == row)
	await _names_spanish(helper, row)
	menu.set_current_active_container(&"Options")
	await get_tree().create_timer(1.0).timeout
	row.pressed.emit()
	await frames(3)
	var page: Node = lang.get_parent().get_node_or_null("CouchLobbySavedNamesPage")
	ok("the row opens the page, the Options rows hidden", page != null and not lang.visible)
	if page == null:
		store.names = kept_names
		store.persist = kept_persist
		return
	ok("one row per saved name", ["AAA", "BBB", "CCC"].all(func(n): return page.find_child("Name_" + n, true, false) != null))
	var game_backs: int = helper._parked.size()
	ok("while it shows, the menu's own Back is on screen and closes the page", menu.current_back_button == menu.options_back_button and menu.options_back_button.is_visible_in_tree() and helper._parked.size() > 0)
	var bbb: Button = page.find_child("Name_BBB", true, false)
	var scroll: ScrollContainer = page.find_children("*", "ScrollContainer", true, false)[0]
	var wide := _drawn(scroll).size.x
	bbb.grab_focus()
	await frames(1)
	await _menu_y()
	var box: Control = page.get_node_or_null("CouchLobbyDeleteBox")
	var f := get_viewport().gui_get_focus_owner()
	ok("Y asks in a box and deletes nothing", box != null and box.is_visible_in_tree() and store.names == ["AAA", "BBB", "CCC"], store.names)
	ok("the box asks about that name and opens on No", box != null and box.find_children("*", "Button", true, false)[0].text == helper.pick("Delete %s?", "删除 %s？", "刪除 %s？", "¿Borrar %s?", "¿Borrar %s?") % "BBB" and f != null and f.name == "No", f.name if f else null)
	# The menu greys its focused row; in the box the focused answer is the bright one.
	var no_b: Button = box.find_child("No", true, false) if box else null
	var lit := func(b: Button, c: String) -> float: return b.get_theme_color(c).get_luminance()
	ok("in the box the focused answer is bright and the other dim, unlike the menu's rows", no_b != null
		and lit.call(no_b, "font_focus_color") > lit.call(no_b, "font_color") and lit.call(no_b, "font_hover_color") == lit.call(no_b, "font_focus_color")
		and lit.call(bbb, "font_focus_color") < lit.call(bbb, "font_color"),
		[lit.call(no_b, "font_focus_color"), lit.call(no_b, "font_color"), lit.call(bbb, "font_focus_color"), lit.call(bbb, "font_color")] if no_b else null)
	# A Button draws hover over focus: a hovered answer without the focus must stay dim.
	var yes_b: Button = box.find_child("Yes", true, false) if box else null
	var hov := func() -> Array: return [lit.call(yes_b, "font_hover_color"), lit.call(no_b, "font_hover_color")]
	var on_no: Array = hov.call() if yes_b and no_b else []
	if yes_b:
		yes_b.grab_focus()
	var on_yes: Array = hov.call() if yes_b and no_b else []
	if no_b:
		no_b.grab_focus()
	ok("in the box only the focused answer is bright under the mouse", on_no.size() == 2 and on_no[0] < on_no[1] and on_yes[0] > on_yes[1]
		and on_yes[0] == lit.call(yes_b, "font_focus_color") and on_no[0] == lit.call(yes_b, "font_color"), [on_no, on_yes])
	# The mouse moving over an answer takes the focus, and its colours with it; a click or a resting cursor does not.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	if yes_b:
		yes_b.gui_input.emit(click)
	var after_click := yes_b != null and not yes_b.has_focus()
	if yes_b:
		yes_b.gui_input.emit(InputEventMouseMotion.new())
	var moved: Array = hov.call() if yes_b and no_b else []
	ok("in the box a moving mouse takes the focus to its answer, and only that", after_click and yes_b.has_focus() and moved == on_yes, [after_click, moved, on_yes])
	if no_b:
		no_b.grab_focus()
	ok("the row keeps its text and the list its width", bbb.text == "  BBB" and absf(_drawn(scroll).size.x - wide) < 0.5, [bbb.text, _drawn(scroll).size.x, wide])
	ok("behind it the list dims and its rows take no mouse or focus", scroll.modulate.a < 1.0 and bbb.mouse_filter == Control.MOUSE_FILTER_IGNORE and bbb.focus_mode == Control.FOCUS_NONE)
	await _tap(0, JOY_BUTTON_DPAD_DOWN)
	await _tap(0, JOY_BUTTON_DPAD_UP)
	f = get_viewport().gui_get_focus_owner()
	ok("up and down keep the focus on No", f != null and f.name == "No", f.name if f else null)
	await _menu_y()
	ok("a second Y in the box does nothing", store.names == ["AAA", "BBB", "CCC"] and page.find_children("CouchLobbyDeleteBox", "", true, false).size() == 1, store.names)
	await _tap(0, JOY_BUTTON_A)
	await frames(2)
	f = get_viewport().gui_get_focus_owner()
	ok("A on No closes the box: nothing deleted, the list back, the focus on the name", page.get_node_or_null("CouchLobbyDeleteBox") == null and store.names == ["AAA", "BBB", "CCC"] and scroll.modulate.a == 1.0 and bbb.focus_mode != Control.FOCUS_NONE and f == bbb, [store.names, f.name if f else null])
	await _menu_y()
	await _tap(0, JOY_BUTTON_DPAD_RIGHT)
	f = get_viewport().gui_get_focus_owner()
	ok("right moves to Yes", f != null and f.name == "Yes", f.name if f else null)
	await _tap(0, JOY_BUTTON_A)
	await frames(2)
	ok("A on Yes deletes it", store.names == ["AAA", "CCC"] and page.get_node_or_null("CouchLobbyDeleteBox") == null, store.names)
	f = get_viewport().gui_get_focus_owner()
	ok("the focus moves to the next name", f != null and f.name == "Name_CCC", f.name if f else null)
	var mark: Button = page.find_child("Delete_AAA", true, false)
	mark.pressed.emit()
	await frames(1)
	box = page.get_node_or_null("CouchLobbyDeleteBox")
	ok("a click on a mark asks too", box != null and store.names == ["AAA", "CCC"])
	var yes: Button = box.find_child("Yes", true, false) if box else null
	if yes:
		yes.pressed.emit()
		await frames(2)
	ok("and Yes deletes the name", store.names == ["CCC"], store.names)
	(page.find_child("Name_CCC", true, false) as Button).grab_focus()
	await _menu_y()
	# The menu's own Back path: its _process presses current_back_button on action_3 (the C key here).
	_key(KEY_C, true)
	await frames(2)
	_key(KEY_C, false)
	await frames(2)
	ok("Back with the box up answers No: the box gone, the page still open, nothing deleted", page.get_node_or_null("CouchLobbyDeleteBox") == null and lang.get_parent().get_node_or_null("CouchLobbySavedNamesPage") != null and store.names == ["CCC"], store.names)
	_key(KEY_C, true)
	await frames(2)
	_key(KEY_C, false)
	await frames(2)
	ok("Back again backs out: the page gone, Options back", lang.get_parent().get_node_or_null("CouchLobbySavedNamesPage") == null and lang.visible and store.names == ["CCC"], store.names)
	ok("and the menu's own Back is restored, its connections back", menu.current_back_button == menu.options_back_button and menu.options_back_button.pressed.get_connections().size() == game_backs and menu.get("current_active_container") == &"Options", [menu.options_back_button.pressed.get_connections().size(), game_backs, menu.get("current_active_container")])
	store.names = []
	row.pressed.emit()
	await frames(3)
	page = lang.get_parent().get_node_or_null("CouchLobbySavedNamesPage")
	ok("with nothing saved the page says so", page != null and page.find_children("Name_*", "", true, false).is_empty())
	menu.current_back_button.pressed.emit()
	await frames(2)
	await _options_page_walk(menu, row, store)
	store.names = kept_names
	store.persist = kept_persist

# The page with more names than fit, walked with a pad's D-pad as a player does: every name in
# order and wholly in view, onto the menu's Back and back up, and Back's own neighbours restored.
func _options_page_walk(menu: Node, row: Button, store) -> void:
	var back: Button = menu.options_back_button
	var kept_top := back.focus_neighbor_top
	var kept_bottom := back.focus_neighbor_bottom
	store.names = ["AAAAA", "BB", "CCCC", "DDD", "EEEEEEE"]
	row.pressed.emit()
	await frames(4)
	var page: Node = row.get_parent().get_node_or_null("CouchLobbySavedNamesPage")
	var scroll: ScrollContainer = page.find_children("*", "ScrollContainer", true, false)[0] if page else null
	var list: Control = scroll.get_child(0) if scroll else null
	ok("5 names show whole, without a scroll", scroll != null and list.size.y <= scroll.size.y + 0.5, [list.size.y, scroll.size.y] if scroll else null)
	back.pressed.emit()
	await frames(2)
	var names: Array = []
	for i in 20:
		names.append("N%02d" % (i + 1))
	store.names = names
	# A pad press first, so the game counts a pad in use and the page gives it the focus itself.
	await _tap(0, JOY_BUTTON_DPAD_DOWN)
	await frames(2)
	row.pressed.emit()
	await frames(4)
	page = row.get_parent().get_node_or_null("CouchLobbySavedNamesPage")
	if page == null:
		ok("the page opens with 20 names", false)
		return
	var opened := get_viewport().gui_get_focus_owner()
	ok("with a pad in use, the page opens on the first name", GameManager.is_using_controller() and opened != null and opened.name == "Name_N01", [GameManager.is_using_controller(), opened.name if opened else null])
	scroll = page.find_children("*", "ScrollContainer", true, false)[0]
	var hint: Control = page.get_child(page.get_child_count() - 1)
	ok("the list and its hint end above Back", _drawn(hint).end.y <= _drawn(back).position.y, [_drawn(hint).end.y, _drawn(back).position.y])
	var bar := scroll.get_v_scroll_bar()
	var mark: Control = page.find_child("Delete_N01", true, false)
	ok("the scrollbar shows, clear of the marks", bar.is_visible_in_tree() and _drawn(bar).position.x >= _drawn(mark).end.x + 2.0, [_drawn(bar).position.x, _drawn(mark).end.x])
	var first: Button = page.find_child("Name_N01", true, false)
	first.grab_focus()
	await frames(3)
	var walked: Array = []
	var cut: Array = []
	var halves: Array = []
	for i in 20:
		var f := get_viewport().gui_get_focus_owner()
		walked.append(String(f.name) if f else "")
		var over := _outside(scroll, f) if f else 0.0
		if over > 1.0:
			cut.append("%s %.1f" % [f.name, over])
		halves.append_array(_half_rows(scroll))
		await _tap(0, JOY_BUTTON_DPAD_DOWN)
		await frames(2)
	var expect: Array = names.map(func(n): return "Name_" + n)
	ok("down walks every name in order", walked == expect, walked)
	ok("each focused name is wholly in view (px past the edge)", cut.is_empty(), cut)
	ok("no name shows cut at the list's top or bottom edge", halves.is_empty(), halves.slice(0, 6))
	ok("down from the last name reaches Back", get_viewport().gui_get_focus_owner() == back, get_viewport().gui_get_focus_owner())
	await _tap(0, JOY_BUTTON_DPAD_UP)
	await frames(2)
	var f2 := get_viewport().gui_get_focus_owner()
	ok("up from Back reaches the last name", f2 != null and f2.name == "Name_N20", f2.name if f2 else null)
	for i in 19:
		await _tap(0, JOY_BUTTON_DPAD_UP)
		await frames(2)
	f2 = get_viewport().gui_get_focus_owner()
	ok("up walks back to the first name, wholly in view", f2 != null and f2.name == "Name_N01" and _outside(scroll, f2) <= 1.0 and _half_rows(scroll).is_empty(), [f2.name if f2 else null, _half_rows(scroll)])
	await _tap(0, JOY_BUTTON_DPAD_UP)
	await frames(2)
	f2 = get_viewport().gui_get_focus_owner()
	ok("up from the first name wraps to Back, as Options' own first row does", f2 == back, f2)
	# A delete rebuilds the page: the chain is linked again, down to Back and back up.
	var n05: Button = page.find_child("Name_N05", true, false)
	n05.grab_focus()
	await frames(2)
	await _menu_y()
	await _tap(0, JOY_BUTTON_DPAD_LEFT)
	await _tap(0, JOY_BUTTON_A)
	await frames(2)
	var f3 := get_viewport().gui_get_focus_owner()
	ok("a delete in the walk takes N05 and focuses N06", not store.names.has("N05") and f3 != null and f3.name == "Name_N06", [store.names.size(), f3.name if f3 else null])
	page = row.get_parent().get_node_or_null("CouchLobbySavedNamesPage")
	await _tap(0, JOY_BUTTON_DPAD_UP)
	await frames(2)
	f3 = get_viewport().gui_get_focus_owner()
	ok("after the delete, up from N06 is N04", f3 != null and f3.name == "Name_N04", f3.name if f3 else null)
	var last: Button = page.find_child("Name_N20", true, false)
	last.grab_focus()
	await frames(2)
	await _tap(0, JOY_BUTTON_DPAD_DOWN)
	await frames(2)
	ok("after the delete, down from the last name reaches Back", get_viewport().gui_get_focus_owner() == back, get_viewport().gui_get_focus_owner())
	await _tap(0, JOY_BUTTON_DPAD_UP)
	await frames(2)
	f3 = get_viewport().gui_get_focus_owner()
	ok("after the delete, up from Back is the last name", f3 != null and f3.name == "Name_N20", f3.name if f3 else null)
	back.pressed.emit()
	await frames(2)
	ok("closing the page restores Back's own neighbours", back.focus_neighbor_top == kept_top and back.focus_neighbor_bottom == kept_bottom, [back.focus_neighbor_top, back.focus_neighbor_bottom])

# How far, in px, a control reaches past the scroll's top or bottom edge.
func _outside(scroll: Control, c: Control) -> float:
	var s := _drawn(scroll)
	var r := _drawn(c)
	return maxf(maxf(s.position.y - r.position.y, r.end.y - s.end.y), 0.0)

# The list's rows that show only in part: more than 1 px in view and more than 1 px out of it.
func _half_rows(scroll: ScrollContainer) -> Array:
	var s := _drawn(scroll)
	var out: Array = []
	for line in scroll.get_child(0).get_children():
		var r := _drawn(line)
		var shown := minf(r.end.y, s.end.y) - maxf(r.position.y, s.position.y)
		if shown > 1.0 and shown < r.size.y - 1.0:
			out.append("%s %.0f/%.0f" % [line.get_child(0).name, shown, r.size.y])
	return out

# A control's rect as drawn: get_global_rect leaves out the menu's scale.
func _drawn(c: Control) -> Rect2:
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)

# A name box's visible content: its letters, or its list.
func _shown_rect(e: Control) -> Rect2:
	var r := Rect2()
	for ch in e.get_children():
		if ch is Control and ch.visible:
			var cr: Rect2 = ch.get_global_rect()
			r = cr if r.size == Vector2.ZERO else r.merge(cr)
	return r

func _key(physical: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = physical
	k.pressed = down
	Input.parse_input_event(k)
	Input.flush_buffered_events()

func _menu_y() -> void:
	_pad(0, JOY_BUTTON_Y, true)
	await frames(2)
	_pad(0, JOY_BUTTON_Y, false)
	await frames(2)

func _pad(device: int, button: int, down: bool) -> void:
	var b := InputEventJoypadButton.new()
	b.device = device
	b.button_index = button
	b.pressed = down
	Input.parse_input_event(b)
	Input.flush_buffered_events()

# A direction held past the game's 0.2 s cooldown repeats, and headless frames are slow: one frame for those.
func _tap(device: int, button: int, held := 2) -> void:
	_pad(device, button, true)
	await frames(held)
	_pad(device, button, false)
	await frames(3)

func _stick_right(device: int) -> void:
	for v in [1.0, 0.0]:
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = JOY_AXIS_LEFT_X
		m.axis_value = v
		Input.parse_input_event(m)
		Input.flush_buffered_events()
		await frames(2)

# The device -> glasses map sits under one key, so other keys never read as devices.
func _glasses_by_device() -> Dictionary:
	return _loader.registry("couch_lobby").get("glasses", {})

func _registry_layout() -> void:
	say("step: registry and the retired mod")
	var reg: Dictionary = _loader.registry("couch_lobby")
	ok("registry keeps the glasses map under \"glasses\"", reg.get("glasses") is Dictionary, reg.keys())
	ok("no device keys at the registry's top level", reg.keys().all(func(k): return k is String), reg.keys())
	var dir := _mod_dir("couch_lobby")
	var hosted: bool = _loader.get_node_or_null("couch_lobby") != null and _loader.get_node("couch_lobby").has_meta("mpml_dir")
	say("setup: couch_lobby %s" % ("hosted in " + dir.get_base_dir() if hosted else "in its own folder"))
	var main_script: GDScript = _loader.compile(dir.path_join("main.gd"))
	var mods_dir := dir.get_base_dir().get_base_dir() if hosted else dir.get_base_dir()
	ok("installed_folder finds couch_lobby by its mod.json", main_script.installed_folder(dir.get_base_dir(), "couch_lobby") == "couch_lobby")
	ok("no local_glasses mounted beside it (the runner parks a leftover)", main_script.installed_folder(mods_dir, "local_glasses") == "")
	if hosted:
		ok("no separate couch_lobby beside the bundle", main_script.installed_folder(mods_dir, "couch_lobby") == "")

# A mod's folder whether it has its own or sits inside Extended's bundle, where dir_of() knows nothing of it.
func _mod_dir(id: String) -> String:
	var node: Node = _loader.get_node_or_null(id)
	if node != null and node.has_meta("mpml_dir"):
		return node.get_meta("mpml_dir")
	return _loader.dir_of(id)

# The online lobby's outfit picker, without a room: its lists for this setup, a step and the glasses rule, and
# where the other players' cards go for each count. The picker on a live lobby is cl_online_render's.
# The outfit sync's checks on what arrives, and its RPC table, which a peer reads by index: a change to it
# without a PROTOCOL bump would call the wrong method on a peer running the other version.
func _online_sync(dir: String) -> void:
	var S: GDScript = _loader.compile(dir.path_join("online_outfit.gd"))
	ok("online_outfit.gd compiles", S != null)
	if S == null:
		return
	var k: String = S.KEY
	ok("a peer announces the protocol as an int", S.announced({k: S.PROTOCOL}) and not S.announced({k: S.PROTOCOL + 1})
		and not S.announced({k: str(S.PROTOCOL)}) and not S.announced({k: float(S.PROTOCOL)}) and not S.announced({}) and not S.announced(null))
	var long := "x".repeat(S.MAX_ID)
	ok("an outfit is three strings of at most MAX_ID", S.valid(["tophat", "", "red"]) and S.valid([long, long, long])
		and not S.valid([long + "x", "", "red"]) and not S.valid(["tophat", "red"]) and not S.valid(["tophat", "", "red", "x"])
		and not S.valid(["tophat", 3, "red"]) and not S.valid({0: "a"}) and not S.valid(null))
	# The Steam host's broadcast replaces every entry; the overlay puts the picks back, and only on players in the room.
	var room := {2: {"name": "A", "customization": ["none", "", "red"]}, 3: {"name": "B", "customization": ["tophat", "", "blue"]}}
	var picks := {2: ["hard_hat", "sunglasses", "green"], 9: ["tophat", "", "red"]}
	S.overlay(room, picks)
	ok("the overlay writes a pick back after an overwrite", room[2]["customization"] == ["hard_hat", "sunglasses", "green"] and room[2]["name"] == "A", room[2])
	ok("the overlay leaves the others and adds no one", room[3]["customization"] == ["tophat", "", "blue"] and not room.has(9), room.keys())
	(picks[2] as Array)[0] = "beer_hat"
	ok("the overlay writes a copy", room[2]["customization"][0] == "hard_hat")
	# The host passes picks on to the connected peers whose join data lacks the key: never itself (not among its
	# peers), never an Offline Bots bot (in the list under 800001 up, no peer).
	var mixed := {1: {k: S.PROTOCOL}, 2: {"name": "V"}, 3: {k: S.PROTOCOL}, 4: {k: S.PROTOCOL + 1}, 5: {k: str(S.PROTOCOL)},
		800001: {"peer_id": 800001, "is_bot": true}}
	var plain: Array = S.vanilla_peers(mixed, [2, 3, 4, 5])
	plain.sort()
	ok("the relay goes to every player without the mod, not to the host or a bot", plain == [2, 4, 5], plain)
	ok("the relay leaves out the host even without the key", S.vanilla_peers({1: {}, 3: {k: S.PROTOCOL}}, [3]).is_empty())
	ok("no relay in an empty room", S.vanilla_peers({}, []).is_empty())
	# The relay calls the backend's own list RPC by name: ENet's connect_to_server, else Steam's list call.
	var steam: Script = load("res://modules/multiplayer/backends/steam_backend.gd")
	var enet: Script = load("res://modules/multiplayer/backends/enet_backend.gd")
	var names := func(sc: Script) -> Array:
		var out := []
		while sc != null:
			for m in sc.get_script_method_list():
				out.append(str(m["name"]))
			sc = sc.get_base_script()
		return out
	var list_args := -1
	for m in steam.get_script_method_list():
		if m["name"] == "send_connected_player_data_rpc":
			list_args = (m["args"] as Array).size()
	var rpc_of := func(sc: Script, method: String):
		var all: Dictionary = sc.get_rpc_config()
		for key in all:
			if str(key) == method:
				return all[key]
		return {}
	var steam_rpc = rpc_of.call(steam, "send_connected_player_data_rpc")
	var enet_rpc = rpc_of.call(enet, "connect_to_server")
	ok("Steam's backend has no connect_to_server, so the relay takes its list call", not names.call(steam).has("connect_to_server"))
	ok("Steam's list call is the host's alone, one argument", steam_rpc is Dictionary and steam_rpc.get("rpc_mode") == MultiplayerAPI.RPC_MODE_AUTHORITY and list_args == 1, [steam_rpc, list_args])
	ok("ENet's connect_to_server is the host's alone", enet_rpc is Dictionary and enet_rpc.get("rpc_mode") == MultiplayerAPI.RPC_MODE_AUTHORITY, enet_rpc)
	var rpcs = S.get_rpc_config()
	var cfg = rpcs.values()[0] if rpcs is Dictionary and rpcs.size() == 1 else null
	ok("PROTOCOL %d's RPC table: _outfit_rpc alone, any peer, remote, reliable" % S.PROTOCOL, S.PROTOCOL == 1 and cfg is Dictionary
		and str(rpcs.keys()[0]) == "_outfit_rpc" and cfg.get("rpc_mode") == MultiplayerAPI.RPC_MODE_ANY_PEER and cfg.get("call_local") == false
		and cfg.get("transfer_mode") == MultiplayerPeer.TRANSFER_MODE_RELIABLE, rpcs)

func _online_picker(P: GDScript, xc: bool) -> void:
	say("step: online outfit picker")
	var dir := _mod_dir("couch_lobby")
	var M: GDScript = _loader.compile(dir.path_join("main.gd"))
	var O: GDScript = _loader.compile(dir.path_join("online_lobby.gd"))
	ok("online_lobby.gd compiles", O != null)
	if O == null or M == null:
		return
	var G: Array = O.game_lists()
	ok("the online hats and suits are the game's lobby panel's, none as \"\"", G[0].size() >= 8 and G[0][0] == "" and not G[0].has("none") and G[0].has("hard_hat")
		and G[1] == Array(Globals.suit_colors), G)
	var lists: Dictionary = M.online_lists(O, P, _loader.registry("more_cosmetics"))
	ok("the game's lists are there", lists["game"], lists.get("game"))
	var cat := {}
	if xc:
		var C: GDScript = _loader.compile(_mod_dir("more_cosmetics").path_join("catalog.gd"))
		cat = C.get_script_constant_map() if C else {}
	ok("online hats for this setup", lists["hats"] == G[0] + cat.get("GAME_HATS", []) + cat.get("HATS", []), lists["hats"])
	ok("with More Cosmetics the room offers the cube", not xc or lists["hats"].has("rubiks_cube"), lists["hats"])
	ok("online glasses for this setup", lists["glasses"] == O.GLASSES + (XC_GLASSES if xc else []), lists["glasses"])
	ok("online suits for this setup", lists["suits"] == G[1] + (cat["COLORS"].keys() if xc else []), lists["suits"])
	ok("online blocking hats for this setup", lists["no_glasses_hats"] == O.NO_GLASSES_HATS + (["xc_diving_helmet", "xc_dragonborn_helmet"] if xc else []), lists["no_glasses_hats"])
	ok("online lists come out clean", lists["ok"], lists)
	ok("none is the empty name online, first in hats and glasses", lists["hats"][0] == "" and lists["glasses"][0] == "" and not lists["hats"].has("none"))
	var bad: Dictionary = M.online_lists(O, P, {"glasses": ["x_glasses", 3], "api": "not a mod"})
	ok("a malformed list is noted, the good part kept", not bad["ok"] and bad["glasses"] == O.GLASSES + ["x_glasses"] and bad["hats"] == G[0], bad)
	ok("without the glasses picker the game's lists stand", M.online_lists(O, null, _loader.registry("more_cosmetics"))["hats"] == G[0])
	var L := ["", "a", "b"]
	ok("a step goes to the next item", O.stepped(L, "", 1) == "a" and O.stepped(L, "a", 1) == "b")
	ok("a step wraps both ways", O.stepped(L, "b", 1) == "" and O.stepped(L, "", -1) == "b")
	ok("an unknown item steps from the first", O.stepped(L, "zzz", 1) == "a", O.stepped(L, "zzz", 1))
	_online_sync(dir)
	var lists3 := [G[0], O.GLASSES, G[1]]
	var B: Array = O.NO_GLASSES_HATS
	var before := ["traffic_cone", "sunglasses", "red"]
	ok("a hat that blocks glasses takes them off", O.picked(before, 0, 1, lists3, B) == ["maska_helmet", "", "red"], O.picked(before, 0, 1, lists3, B))
	ok("stepping off it puts the glasses back on", O.picked(["maska_helmet", "", "red"], 0, -1, lists3, B, "sunglasses") == before, O.picked(["maska_helmet", "", "red"], 0, -1, lists3, B, "sunglasses"))
	ok("glasses kept from an older hat don't replace the ones worn", O.picked(before, 0, -1, lists3, B, "reading_glasses")[1] == "sunglasses")
	ok("the suit row under that hat leaves the glasses off", O.picked(["maska_helmet", "", "red"], 2, 1, lists3, B, "sunglasses")[1] == "")
	ok("the glasses row stays put under that hat", O.picked(["maska_helmet", "", "red"], 1, 1, lists3, B) == ["maska_helmet", "", "red"])
	ok("glasses step under an ordinary hat", O.picked(["tophat", "", "red"], 1, 1, lists3, B) == ["tophat", "sunglasses", "red"])
	ok("the suit steps alone", O.picked(before, 2, -1, lists3, B) == ["traffic_cone", "sunglasses", "purple"])
	ok("a pick leaves the outfit it came from alone", before == ["traffic_cone", "sunglasses", "red"])
	# The owner's pick: one column up to 4 others, two from 5, a last card alone centred; clear of SKIP INTRO.
	for n in range(1, 8):
		var pl: Array = O.side_places(n, 960.0)
		var sc: float = pl[0]
		var at: Array = pl[1]
		var xs := {}
		for v in at:
			xs[v.x] = true
		var cols := 1 if n <= O.ONE_COLUMN else 2
		var odd: bool = cols == 2 and n % 2 == 1
		ok("%d others: %d column(s)" % [n, cols], xs.size() == cols + (1 if odd else 0), [sc, at])
		ok("%d others: inside the side, above SKIP INTRO" % n, at.all(func(v): return v.y >= O.SIDE_TOP and v.y + O.CARD.y * sc <= O.SIDE_BOTTOM + 0.01 and v.x + O.CARD.x * sc <= 960.0 - O.MARGIN + 0.01), [sc, at])
		if odd:
			ok("%d others: the last card centred under the pair" % n, absf(at[-1].x - (at[0].x + at[1].x) * 0.5) < 0.01, at)
	ok("no others, no places", O.side_places(0, 960.0)[1].is_empty())

func _merged(P: GDScript) -> void:
	say("step: registry validation")
	var base := ["none", "a"]
	var m: Dictionary = P.merged(base, ["b", "", "none", "a", 3, "b", StringName("c")])
	ok("merged keeps only new names", m["list"] == ["none", "a", "b", "c"] and not m["ok"], m)
	ok("merged leaves the base alone", base == ["none", "a"], base)
	ok("merged: a missing key is fine", P.merged(base, null)["list"] == base and P.merged(base, null)["ok"])
	ok("merged: an empty list is fine", P.merged(base, [])["ok"])
	ok("merged: not a list is dropped", P.merged(base, "x")["list"] == base and not P.merged(base, "x")["ok"])

# Glasses come back past several blocking hats in a row, the player's own choice of none stays none, and the next
# player in a seat doesn't get the last one's: the game's join resets the hat, which lifts the block.
func _glasses_return(lobby, c, p) -> void:
	say("step: glasses return")
	var a = c.customization_assigner
	var hat_before = str(a.get_assigned_hat())
	for hat in ["maska_helmet", "rubiks_cube"]:
		a.assign_hat(hat)
		await frames(2)
		ok("%s takes the glasses off" % hat, p.get_assigned_glasses() == "none" and _glasses_by_device().get(c.device) == "none", [p.get_assigned_glasses(), _glasses_by_device()])
	a.assign_hat("none")
	await frames(1)
	ok("two blocking hats in a row, then the glasses are back", p.get_assigned_glasses() == "sunglasses" and _glasses_by_device().get(c.device) == "sunglasses", [p.get_assigned_glasses(), _glasses_by_device()])
	a.assign_glasses("none")
	await frames(1)
	a.assign_hat("maska_helmet")
	await frames(2)
	a.assign_hat(hat_before)
	await frames(2)
	ok("no glasses before the blocking hat, none after it", p.get_assigned_glasses() == "none", p.get_assigned_glasses())
	a.assign_glasses("sunglasses")
	await frames(1)
	var c1 = lobby.local_lobby_player_controls[1]
	var a1 = c1.customization_assigner
	for gap in [3, 0]:
		lobby.join(2, true)
		await frames(3)
		c1._on_name_confirmed("ONE")
		await frames(2)
		a1.assign_hat("drill_sgt_hat")
		a1.assign_glasses("sunglasses")
		await frames(2)
		a1.assign_hat("maska_helmet")
		await frames(2)
		lobby.leave(1)
		if gap > 0:
			await frames(gap)
		lobby.join(3, true)
		await frames(4)
		var worn: Array = a1.bone_attachment_glasses.get_children().filter(func(g): return g.visible).map(func(g): return str(g.name))
		ok("the next player in the seat, %d frames later, doesn't get the last one's glasses" % gap, c1.device == 3 and worn.is_empty(), [c1.device, str(a1.get_assigned_hat()), worn])
		lobby.leave(1)
		await frames(3)

# More Cosmetics' diving helmet blocks glasses like the Maska. Its lobby
# stepper turns the game's step into the helmet before this picker runs, so the
# glasses are already off at the end of that frame.
func _diving_helmet(c, p) -> void:
	say("step: diving helmet")
	var a = c.customization_assigner
	a.assign_hat("xc_army_helmet")
	a.assign_glasses("sunglasses")
	await frames(1)
	c.active_element = c.hat_picker_element
	c.mouse_and_keyboard_direction = 1
	c.button_cooldown_timer = 0.0
	Input.action_press("action_1")
	await frames(1)
	ok("step lands on the diving helmet", str(a.get_assigned_hat()) == "xc_diving_helmet", a.get_assigned_hat())
	ok("glasses off in the same frame", p.get_assigned_glasses() == "none", p.get_assigned_glasses())
	Input.action_release("action_1")
	await frames(1)
	c.active_element = null
	p.change_glasses(1)
	ok("diving helmet blocks glasses", p.get_assigned_glasses() == "none", p.get_assigned_glasses())
	ok("row dimmed under the diving helmet", p.glasses_row.modulate.a < 1.0, p.glasses_row.modulate.a)
	a.assign_hat("none")
	await frames(1)
	a.assign_glasses("xc_monocle_glasses")
	ok("our glasses read back", p.get_assigned_glasses() == "xc_monocle_glasses", p.get_assigned_glasses())
	a.assign_hat("drill_sgt_hat")
	a.assign_glasses("sunglasses")
	await frames(1)
