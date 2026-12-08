extends Node

# Online, an outfit picked in the lobby reaches the other players who have this mod, and their match uses it.
# The game sends a player's outfit once, in the join data, and no game call updates it; an @rpc added to a game
# script would shift its RPC ids for a vanilla peer. So changes go peer to peer through this node, at a fixed
# root path, and only to peers whose join data carries KEY at our PROTOCOL. A player without the mod keeps the
# outfit we joined in. On Steam the host's broadcast at every join replaces each client's copy of everyone's
# data, its own entry included, so the picked outfits are written back after each one.

const KEY := "couch_lobby_outfit"
# Bumped with any change to this node's @rpc methods: Godot sends an RPC as its index in the node's table.
const PROTOCOL := 1
const MAX_ID := 64
const SAVE_DELAY := 1.0

# Network id to [hat, glasses, suit], for every player who picked in this session, ourselves included.
var outfits: Dictionary = {}
var note: Callable
var _backend: Object = null
var _save_in := -1.0
var _refresh_due := false
var _scene: Node = null

func _ready() -> void:
	NetworkManager.on_server_created.connect(_announce)
	NetworkManager.on_client_created.connect(_announce)
	NetworkManager.lobby_joined.connect(func(_l, _p, _k, _r): _announce())
	NetworkManager.on_peer_connected.connect(_on_peer)

static func announced(data) -> bool:
	return data is Dictionary and typeof(data.get(KEY)) == TYPE_INT and data[KEY] == PROTOCOL

static func valid(outfit) -> bool:
	if not (outfit is Array) or outfit.size() != 3:
		return false
	for v in outfit:
		if typeof(v) != TYPE_STRING or (v as String).length() > MAX_ID:
			return false
	return true

# The overlay's outfits written into one player's data, as the Steam broadcast would have left it.
static func overlay(players: Dictionary, picked: Dictionary) -> void:
	for id in picked:
		if players.has(id) and players[id] is Dictionary:
			players[id]["customization"] = (picked[id] as Array).duplicate()

func _connected() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _session() -> Object:
	var b = NetworkManager.active_backend
	if b != _backend:
		_backend = b
		outfits.clear()
	return b

# Set right after the game builds its join data (set_self_data), before the host asks for it.
func _announce() -> void:
	var b = _session()
	if b != null and b.self_data is Dictionary:
		b.self_data[KEY] = PROTOCOL

# Ours, picked in the lobby. persist: the game's own outfit save, as its Customize screen writes it; false in tests.
func set_outfit(outfit: Array, persist: bool) -> bool:
	var b = _session()
	if b == null or not valid(outfit) or not _connected():
		return false
	var me := multiplayer.get_unique_id()
	outfits[me] = outfit.duplicate()
	Globals.active_cosmetic_hat = outfit[0]
	Globals.active_cosmetic_glasses = outfit[1]
	Globals.active_cosmetic_suit_color = outfit[2]
	_write(me)
	for id in b.connected_players.keys():
		if id != me and announced(b.connected_players[id]):
			_send(id)
	if persist:
		_save_in = SAVE_DELAY
	_refresh()
	return true

func _send(id: int) -> void:
	_outfit_rpc.rpc_id(id, outfits[multiplayer.get_unique_id()])
	print("[CouchLobby] outfit sent to %d" % id)

@rpc("any_peer", "call_remote", "reliable")
func _outfit_rpc(outfit) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == multiplayer.get_unique_id() or not valid(outfit) or _session() == null:
		return
	outfits[from] = (outfit as Array).duplicate()
	_write(from)
	print("[CouchLobby] outfit from %d: %s" % [from, ",".join(PackedStringArray(outfit))])
	_refresh()

# Into the data the lobby and the match read: the player's entry, our join data for our own (the host builds its
# presence from it), and a presence already made, for a change that lands as the match starts.
func _write(id: int) -> void:
	var b = NetworkManager.active_backend
	var o: Array = outfits[id]
	if b != null:
		overlay(b.connected_players, {id: o})
		if id == multiplayer.get_unique_id() and b.self_data is Dictionary:
			b.self_data["customization"] = o.duplicate()
	var p = PlayerManager.player_presences.get(id)
	if is_instance_valid(p):
		p.customization = o.duplicate()

func _on_peer(id: int) -> void:
	var b = _session()
	if b == null:
		return
	for k in outfits:
		_write(k)
	var me := multiplayer.get_unique_id()
	if id != me and outfits.has(me) and b.connected_players.has(id) and announced(b.connected_players[id]):
		_send(id)
	_refresh()

# The lobby redraws its slots from the players' data: the Steam lobby and the debug lobby both have it.
func _refresh() -> void:
	if _refresh_due:
		return
	_refresh_due = true
	(func():
		_refresh_due = false
		var s := get_tree().current_scene
		if s != null and "player_order_by_seat" in s and s.has_method("update_player_list"):
			s.update_player_list()
	).call_deferred()

# Saved a moment after each pick, and at once when the lobby gives way to the match or the menu.
func _process(delta: float) -> void:
	var s := get_tree().current_scene
	var left := s != _scene
	_scene = s
	if _save_in >= 0.0:
		_save_in -= delta
		if _save_in <= 0.0 or left:
			_save_in = -1.0
			Globals.save_preferences()

func _exit_tree() -> void:
	if _save_in >= 0.0:
		Globals.save_preferences()
