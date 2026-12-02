extends Node
# Dev only, never shipped. Cuts an Original couch set to The Filter for one game, so the closing
# cutscene (the helicopters, then the credits) follows a single minigame. A custom set never plays
# that cutscene: the session end sends it straight back to the lobby.

const LOCAL_GAME := "res://scenes/local_game/local_game.tscn"

var _loader

func _mod_ready(loader) -> void:
	_loader = loader
	get_tree().node_added.connect(_on_node_added)
	loader.note("short_set: an Original couch set plays The Filter once, then the closing cutscene")

# node_added fires before the node's _ready; _ready builds the session list and then awaits, and
# ready fires at that await, before the first minigame is picked.
func _on_node_added(node: Node) -> void:
	if node.scene_file_path == LOCAL_GAME:
		node.ready.connect(_cut.bind(node), CONNECT_ONE_SHOT)

func _cut(game: Node) -> void:
	if GameManager.custom_game:
		_loader.note("short_set: a custom set, left as it is")
		return
	# Edited in place: the list may be a typed array, which an assigned plain Array would not fill.
	var list: Array = game.session_minigame_list
	var filter: int = Globals.MinigameIdentifier.BurnRecycle
	list.clear()
	list.append(filter)
	game.session_minigame_rounds[filter] = 1
	game.total_games_count = list.size()
	_loader.note("short_set: Original set cut to The Filter, 1 round")
