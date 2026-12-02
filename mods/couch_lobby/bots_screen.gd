extends Node

# Offline Bots' BOTS screen is a CanvasLayer it adds to the root. It never takes focus and leaves the
# lobby running behind it, so every pad's ready still counts and the countdown starts the match under
# it. While it's open the lobby is held as the game holds it for its own Playlist panel.

const BRAIN := "OfflineBotsBrain"
# Offline Bots' own focus box is a slightly lighter border, too faint to find from a couch.
const FOCUS_BORDER := Color(0.95, 0.97, 1.0)
const FOCUS_FILL := Color(0.24, 0.27, 0.35)
const TRACKED := &"couch_lobby_row_tracked"

var lobby: Node
var names_script: GDScript  # name_panel.gd: a GameCube pad's B
var registry := Callable()  # id -> the loader's registry for that mod
var menu_pad := Callable()  # -> int, -1 when there is none
var _panel: Node = null
var _seats := {}            # controls -> [assigned_player_id, can_control to put back]
var _focus_modes := []      # [button, focus_mode]
var _focus_owner: Control = null
var _under_playlist := false

func _ready() -> void:
	# Before the seats' _process, so a held seat never reads a frame's press.
	process_priority = -1
	get_tree().node_added.connect(_on_node_added)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if _is_open():
		_panel.tree_exited.disconnect(_on_closed)
		_panel.queue_free()
	_panel = null

# The screen's mod is set before it is added, and its buttons are built in its _ready.
func _on_node_added(n: Node) -> void:
	if _panel != null or not (n is CanvasLayer) or n.get_parent() != get_tree().root:
		return
	var brain := get_tree().root.get_node_or_null(BRAIN)
	if brain == null or n.get("mod") != brain:
		return
	_panel = n
	_hold()
	n.ready.connect(_focus_first, CONNECT_ONE_SHOT)
	n.tree_exited.connect(_on_closed, CONNECT_ONE_SHOT)

func _is_open() -> bool:
	return _panel != null and is_instance_valid(_panel)

# The seats track the focus only on the game's own four row buttons, and seat 0 going up lets that one
# go (set_ready_focus). Other buttons in the row report their focus the same way. A copy of LEAVE (BOTS)
# also keeps LEAVE's left neighbour, START at the row's far end, so its left goes to the button before it.
func _track_row() -> void:
	var row: Node = lobby.leave_button.get_parent() if is_instance_valid(lobby.leave_button) else null
	if row == null:
		return
	var own := [lobby.leave_button, lobby.get("playlist_button"), lobby.get("start_button"), lobby.get("skip_intro_button")]
	for b in row.get_children():
		if b is Button and not b in own and not b.has_meta(TRACKED):
			b.set_meta(TRACKED, true)
			b.focus_entered.connect(_on_row_focus.bind(b))
			var i: int = b.get_index()
			if i > 0 and row.get_child(i - 1) is Button:
				b.focus_neighbor_left = b.get_path_to(row.get_child(i - 1))

func _on_row_focus(b: Button) -> void:
	for c in lobby.local_lobby_player_controls:
		if is_instance_valid(c):
			c.main_button_focused = b

# Godot's own search from - to the right finds the difficulty row before +, past the count between them.
func _pair_counts() -> void:
	var dn = _panel.get("_dn")
	var up = _panel.get("_up")
	if not (dn is Button and up is Button):
		return
	dn.focus_neighbor_right = dn.get_path_to(up) if not up.disabled else NodePath()
	up.focus_neighbor_left = up.get_path_to(dn) if not dn.disabled else NodePath()

# Held at once, not next frame: a countdown near its end would start the match before then.
func _hold() -> void:
	lobby.can_control = false
	_seats.clear()
	for c in lobby.local_lobby_player_controls:
		_seats[c] = [c.assigned_player_id, c.can_control]
		c.can_control = false
	_focus_owner = get_viewport().gui_get_focus_owner()
	# The game's Playlist panel holds the lobby the same way, and at once makes its buttons unfocusable.
	var pb = lobby.get("playlist_button")
	_under_playlist = is_instance_valid(pb) and pb.focus_mode == Control.FOCUS_NONE
	_focus_modes.clear()
	for b in lobby_buttons(lobby):
		_focus_modes.append([b, b.focus_mode])
		b.focus_mode = Control.FOCUS_NONE
	_stop_countdown()

# A name confirmed on a name screen, which runs on, gives its seat control back; Save re-seats the
# bots, which re-runs the ready gate; and Better Couch Lobby's empty-lobby LEAVE lets joins go.
func _process(_delta: float) -> void:
	_track_row()
	if not _is_open():
		return
	_pair_counts()
	lobby.can_control = false
	for c in _seats.keys():
		if is_instance_valid(c) and c.can_control:
			_seats[c][1] = true
			c.can_control = false
	_stop_countdown()
	var dev := back_device(lobby.player_data, menu_pad.call() if menu_pad.is_valid() else -1)
	var gc: StringName = names_script.gamecube_b(registry, dev) if names_script != null and dev >= 0 else &""
	if dev >= 0 and _just(dev, close_action(gc)):
		_close()

func _stop_countdown() -> void:
	if lobby.counting and not lobby.game_started:
		lobby.hide_countdown()

func _close() -> void:
	if _panel.has_method("_close"):
		_panel._close()
	else:
		_panel.queue_free()

func _focus_first() -> void:
	for btn in _panel.find_children("*", "Button", true, false):
		(btn as Button).add_theme_stylebox_override("focus", focus_box())
	_pair_counts()
	var b := cancel_button(_panel)
	if b != null:
		b.grab_focus()

# One frame later: the press that closed the screen is no longer "just pressed" for the seats.
func _on_closed() -> void:
	_panel = null
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or _panel != null:
		return
	lobby.can_control = not _under_playlist
	for c in _seats.keys():
		if is_instance_valid(c) and c.assigned_player_id >= 0 and c.assigned_player_id == _seats[c][0]:
			c.can_control = _seats[c][1]
	for k in _focus_modes:
		if is_instance_valid(k[0]):
			k[0].focus_mode = k[1]
	if is_instance_valid(_focus_owner) and _focus_owner.is_visible_in_tree():
		_focus_owner.grab_focus()
	else:
		get_viewport().gui_release_focus()
	_seats.clear()
	_focus_modes.clear()
	_focus_owner = null
	# The game's ready gate, run as it stands: everyone still ready counts down again from 5.
	if not lobby.player_data.is_empty():
		var k = lobby.player_data.keys()[0]
		lobby._on_player_ready_changed(k, lobby.players_ready.get(k, false))

# Offline Bots' focus box, with a 4 px near-white border.
static func focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FOCUS_FILL
	s.border_color = FOCUS_BORDER
	s.set_border_width_all(4)
	s.set_corner_radius_all(4)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

# The game's shared buttons and those beside LEAVE, where Offline Bots puts BOTS.
static func lobby_buttons(lobby: Node) -> Array:
	var out := []
	for b in lobby.lobby_buttons:
		if is_instance_valid(b) and not b in out:
			out.append(b)
	var row: Node = lobby.leave_button.get_parent() if is_instance_valid(lobby.leave_button) else null
	if row != null:
		for b in row.get_children():
			if b is Button and not b in out:
				out.append(b)
	return out

# Seat 0's pad, else the menu pad, as the lobby's buttons follow; -1 for none.
static func back_device(player_data: Dictionary, menu_pad: int) -> int:
	var host = player_data.get(0)
	if host is Dictionary and host.get("is_joystick", false):
		return host["device"]
	return menu_pad

# B on every pad: a GameCube pad's comes from GameCube Controller Support, by its layout.
static func close_action(gamecube_b: StringName) -> StringName:
	return gamecube_b if gamecube_b != &"" else &"action_2"

# CANCEL, found by what it calls; else the first enabled button.
static func cancel_button(panel: Node) -> Button:
	var buttons := panel.find_children("*", "Button", true, false)
	for b in buttons:
		if not (b as Button).disabled and (b as Button).pressed.get_connections().any(func(c): return c["callable"].get_method() == "_close"):
			return b
	for b in buttons:
		if not (b as Button).disabled:
			return b
	return null

static func _just(dev: int, action: StringName) -> bool:
	var a: StringName = MultiplayerInput.device_actions.get(dev, {}).get(action, &"")
	return a != &"" and InputMap.has_action(a) and Input.is_action_just_pressed(a)
