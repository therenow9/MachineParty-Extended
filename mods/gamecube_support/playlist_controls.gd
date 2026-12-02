extends Node

# Child of the game's PlaylistHandler: the Custom game's minigame list, in the
# local and the online lobby. The list item checks is_action_just_pressed on
# every pad event, and Godot dates a press to the next physics tick, so a press
# counts again on any pad event of that tick, gc_input's stick corrections
# included: one RB could add a game three times. So while the list is open and
# gc_input handles an adapter, this node takes the list's pad bindings off the
# game and does the item's own add, remove and move itself, once per press.
# A GameCube pad on the adapter adds with a full R squeeze (not Z), removes with
# a full L squeeze, and moves a selected game with the C-stick (not R and L);
# other pads keep RB, LB, RT and LT. Who may press stays the game's: the devices
# its bindings were on (every pad, or a lobby's host).

# action -> the game's pad binding for it.
const ACTIONS := {
	"playlist_add": {"button": JOY_BUTTON_RIGHT_SHOULDER},
	"playlist_remove": {"button": JOY_BUTTON_LEFT_SHOULDER},
	"playlist_move_up": {"axis": JOY_AXIS_TRIGGER_RIGHT, "sign": 1.0},
	"playlist_move_down": {"axis": JOY_AXIS_TRIGGER_LEFT, "sign": 1.0},
}
# A GameCube pad's button -> its action (gc_input's R_CLICK, C_UP, C_DOWN; L's click is LB).
const GC_PRESSES := {
	JOY_BUTTON_MISC1: "playlist_add",
	JOY_BUTTON_LEFT_SHOULDER: "playlist_remove",
	JOY_BUTTON_PADDLE1: "playlist_move_up",
	JOY_BUTTON_PADDLE2: "playlist_move_down",
}
# Another pad's, as the game binds them.
const OTHER_PRESSES := {
	JOY_BUTTON_RIGHT_SHOULDER: "playlist_add",
	JOY_BUTTON_LEFT_SHOULDER: "playlist_remove",
}
const OTHER_TRIGGERS := {
	JOY_AXIS_TRIGGER_RIGHT: "playlist_move_up",
	JOY_AXIS_TRIGGER_LEFT: "playlist_move_down",
}
const ALL := 1       # MinigameListItem.BehaviourType
const SELECTED := 2

var api  # gamecube_support's main.gd: gc_input
var pads := Callable(Input, "get_connected_joypads")  # replaced by the self-test

var _plan := {}
var _erased := {}    # action -> [[the game's event, its index in the action]]
var _triggers := {}  # [device, axis] -> past the action's deadzone

# gc: the pads gc_input handles. Empty while the list is closed.
static func plan(active: bool, gc: Array) -> Dictionary:
	if not active or gc.is_empty():
		return {}
	return {"gc": gc.duplicate()}

static func matches(e, spec: Dictionary) -> bool:
	if spec.has("button"):
		return e is InputEventJoypadButton and e.button_index == spec["button"]
	return e is InputEventJoypadMotion and e.axis == spec["axis"] and signf(e.axis_value) == spec["sign"]

# devices: those the game's bindings for the action were on.
static func may_press(devices: Array, device: int) -> bool:
	return devices.has(-1) or devices.has(device)

# The list item's own reaction (minigame_list_item.gd's _input), for one press.
# Returns what it did, for the self-test.
static func act(item, action: String) -> String:
	var kind: int = item.behaviour_type
	match action:
		"playlist_add":
			if kind == ALL:
				item._on_add_pressed()
				return "added"
			if kind == SELECTED:
				item.set_rounds(mini(item.rounds + 1, 10))
				return "round added"
		"playlist_remove":
			if kind == SELECTED:
				if item.rounds - 1 <= 0:
					item._on_trash_pressed()
					return "trashed"
				item.set_rounds(item.rounds - 1)
				return "round removed"
		"playlist_move_up":
			if kind == SELECTED:
				item.move_selected_up.emit(item)
				return "moved up"
		"playlist_move_down":
			if kind == SELECTED:
				item.move_selected_down.emit(item)
				return "moved down"
	return ""

func _enter_tree() -> void:
	if not get_tree().process_frame.is_connected(_update):
		get_tree().process_frame.connect(_update)

func _exit_tree() -> void:
	if get_tree().process_frame.is_connected(_update):
		get_tree().process_frame.disconnect(_update)
	_undo()
	_plan = {}

func _input(event: InputEvent) -> void:
	if _plan.is_empty():
		return
	var gamecube: bool = event.device in _plan["gc"]
	var action := ""
	if event is InputEventJoypadButton:
		if event.pressed:
			action = (GC_PRESSES if gamecube else OTHER_PRESSES).get(event.button_index, "")
	elif event is InputEventJoypadMotion and not gamecube and OTHER_TRIGGERS.has(event.axis):
		action = _trigger_press(event)
	if action.is_empty() or not may_press(_devices(action), event.device):
		return
	var handler := get_parent()
	for item in handler.all_minigames_list_items + handler.selected_minigames_list_items:
		if is_instance_valid(item) and item.focused:
			act(item, action)
			return

# A trigger presses its action once as it passes the action's deadzone, as the
# game's own binding would.
func _trigger_press(e: InputEventJoypadMotion) -> String:
	var action: String = OTHER_TRIGGERS[e.axis]
	var key := [e.device, e.axis]
	var was: bool = _triggers.get(key, false)
	var down := e.axis_value >= InputMap.action_get_deadzone(action)
	_triggers[key] = down
	return action if down and not was else ""

func _devices(action: String) -> Array:
	return _erased.get(action, []).map(func(r): return r[0].device)

# On process_frame, before the frame's nodes run. Re-applied every frame (a
# no-op once in place): a join or leave reloads the InputMap, and a lobby moves
# the bindings onto its host's pad and puts them back.
func _update() -> void:
	var p := current_plan()
	if p != _plan:
		_undo()
		_plan = p
		_triggers.clear()
	if not _plan.is_empty():
		_apply()

func current_plan() -> Dictionary:
	var handler := get_parent()
	if api == null or api.gc_input == null or handler == null:
		return {}
	var gc := []
	for d in pads.call():
		if api.gc_input.is_handled(d):
			gc.append(d)
	return plan(handler.get("active") == true, gc)

# The game's events that came back (a reload, a lobby's put-back) are taken again,
# each with its device as it is now.
func _apply() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			continue
		var live: Array = InputMap.action_get_events(action)
		var kept: Array = _erased.get(action, []).filter(func(r): return not live.has(r[0]))
		for i in live.size():
			if matches(live[i], ACTIONS[action]):
				# Godot releases a pressed action here.
				InputMap.action_erase_event(action, live[i])
				kept.append([live[i], i])
		_erased[action] = kept

# The game's events back where they were, so the action reads as before.
func _undo() -> void:
	for action in _erased:
		if InputMap.has_action(action):
			_restore(action, _erased[action])
	_erased.clear()

func _restore(action: String, records: Array) -> void:
	records.sort_custom(func(a, b): return a[1] < b[1])
	var events: Array = InputMap.action_get_events(action)
	var changed := false
	for r in records:
		if not events.has(r[0]):
			events.insert(mini(r[1], events.size()), r[0])
			changed = true
	if not changed:
		return
	InputMap.action_erase_events(action)
	for e in events:
		InputMap.action_add_event(action, e)
