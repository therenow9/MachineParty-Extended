extends Node

# Dev-only playtest setup, installed by tools/run_playtest.sh; not a self-test and never ships.
# With the runner's Offline Bots (8 seats, bots keep their split-screen tiles): when a human seat readies up
# in the local lobby, every free seat fills with bots (its BOTS panel can't be driven with a GameCube pad),
# named like lobby players and dressed from everything the lobby offers; a local match plays each custom-game minigame
# once, or only those named in playlist.txt (one Globals.MinigameIdentifier name per line, written by the runner).
# Offline Bots saves its own config when it seats bots; run_playtest.sh and the headless check put back what was there.
#
# Launch mode, only while MP_LAUNCH is set ("minigame=DuckHunt;mode=split|local;bots=1-7", from run_playtest.sh
# launch): main menu to the custom-game lobby; the first seat to join (the owner's A press) is named, readied and
# joined by the bots; one minigame for LAUNCH_ROUNDS rounds, every seat re-dressed by launch_outfits.gd; a frame
# log (frame_log.gd). Back at the main menu, or on a window close, it puts the config back, writes DONE and quits.
# Headless, MP_LAUNCH with ";headless_join=<device>" runs that flow end to end after the checks below,
# the device joining as the A press would: MP_LAUNCH="minigame=DuckHunt;headless_join=100" run_selftest.sh cl_playtest ...
# ";auto=<loads>" runs a launch unattended, windowed too: a fake device (headless_join, default 100) takes the
# owner's seat, readies on each briefing and is played by Offline Bots' AI, and the run ends itself ";grace=<seconds>"
# (default AUTO_GRACE_SEC) after the minigame's Nth load: auto=2;grace=0 is exactly one round, its results included.
# ";stall=<seconds>" (default AUTO_STALL_SEC) is how long without a new load is a stall.
# ";drop=<seconds>" then disconnects that fake pad (the game's own joy_connection_changed) that long into the match.
# ";catches=1" runs Table Manners' forced catches (_check_table_catches) in the first Table Manners load, for a recording.
# ";tmstage=0+2,6/3+7" stages Table Manners' shots instead, for the renders (_table_stage): one list per load, each
# entry a seat or seats caught in that order, a seat with "!" eating its plate's last bite TM_LAST_BITE s after the
# catch ("!1.7" that many) and one with "*" caught by that bite; ";tmcam=game/close" films each load from the game's camera or from closer on the coach.
# ";tmclear=1" measures Table Manners' seats instead, in each load (_table_clear): arms against a neighbour's legs
# in the eating, paused and finished poses, then ";tmdead=all/0+1" (one list per load, all by default) in the
# death pose, each against the others' peas; PT_SHOTS=<dir> in the environment saves stills of each pose.
# ";tmopt=game/space/knee/space+knee+fade" applies one candidate per load first (_table_options): each row
# spread evenly from TM_SPACE_FRONT (or space<z>) to TM_SPACE_BACK, the right hand held on the player's own
# right knee by the game's own IK, the fallen bodies faded as Debris Platforms' compactor fades; space+keep2
# leaves a row of 2 at the game's two places. stagger<d> moves the right side (+x) d m along z; across moves each
# right seat until its plate's z is its row partner's. Every tmclear load logs each row's plates across the table.
# peashide hides the table's stray peas, peascut takes out the ones under a plate, peasmove moves those along the
# table into the nearest gap between plates; every tmclear load logs the stray peas under each plate after it.
# ";ftie=1" stages a tie at The Filter's cut in its first round above 4 players (_filter_tie) and, with
# PT_SHOTS=<dir>, saves the round's end as built and with each candidate way of showing the tied wrong sorts.
# ";look=hi" renders 3D at the window's size for the trailer's look test: the root window scales canvas items
# instead of the game's 960x540 viewport, and each SubViewport (the split-screen tiles) is scaled by the same factor.
# Movie Maker keeps the size it started at and records only the top-left corner of that, so with MP_LOOK_STILLS=<dir>
# the root viewport's picture is saved there every LOOK_STILL_FRAMES frames at its real size instead.
# ";difficulty=easy|normal|hard" plays the bots at that level for the launch without saving it (the saved config
# keeps its own); Offline Bots reads the level each frame.
# ";dhold=<s>" holds Debris Platforms' players alive in each load (_debris_hold) and takes one out every <s> seconds
# down to 2, for the cube-rate measurements (the first load only); unattended rounds otherwise end before the pool runs dry.
# ";dwatch=1" counts Debris Platforms' drops at every tick of every round, on any build and at any count
# (_debris_watch); ";dfall=1" adds its staging, players out only by their deck collapsing.
# ";sbidle=1" keeps Smoke Break's bots from smoking (Offline Bots' own stall role, its floor above a full
# cigarette), so the trolley shoots them all and every seat's death plays; their camera and stat guards still run.
# ";throwtest=1" measures Debris Platforms' throw (_measure_debris_throw) once play starts, headless.
# Every pad connect and disconnect during a launch is logged, with the seat's status where Overtime gives one.
# minigame=CutsceneTest (the wheat field, which only a normal session plays) runs a normal local session instead,
# with the wheat field second, after one round of the first minigame; windowed only. Unattended, the fake seat's
# character is moved to the house AUTO_HOUSE_SEC into the wheat field, so its ending plays.
# With tools/trailer_cast installed (run_playtest.sh launch --shot), every seat takes the trailer's cast in seat
# order (the fake seat is seat 1) for its name and outfit, in the lobby and the match, and that mod walks the field.
# minigame=Lobby (unattended only) holds the custom-game lobby instead of starting: the fake seat joins, unready
# (the lobby counts down and starts once every seat is ready), no bots fill it (their seats have no model in the
# room; trailer_cast joins the cast as pads), and the run ends ";grace" seconds later. minigame=Menu (unattended
# only) holds the main menu the same way, nothing pressed.
# Outside launch mode each local match writes its own frame log (<stamp>_install.csv), with a line per minigame load,
# so a couch match's frame times split by minigame (perf_summary.py).

const MOD_ID := "cl_playtest"
const LOOK_STILL_FRAMES := 30
const BOTS_CONFIG := "user://offline_bots_config.json"
const BOTS_BRAIN := "OfflineBotsBrain"
# Offline Bots' difficulty 0-2.
const BOT_LEVELS := ["easy", "normal", "hard"]
const PLAYLIST_FILE := "playlist.txt"
const LOCAL_GAME := "res://scenes/local_game/local_game.tscn"
const LOBBY := "res://scenes/local_lobby/local_lobby.tscn"
const MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const HANDLERS := [
	"res://minigames/chisel_gauntlet_multiplayer/scripts/chisel_gauntlet_local_handler.gd",
	"res://minigames/burn_recycle/scripts/burn_recycle_local_handler.gd",
	"res://minigames/knife_at_the_office/scripts/knife_at_the_office_local_handler.gd",
]
const LAUNCH_ROUNDS := 999
const LAUNCH_MODES := ["split", "local"]
const MAX_BOTS := 7
const PLAYING_STATE := "MinigamePlaying"
const AUTO_DEVICE := 100
const AUTO_GRACE_SEC := 20
# An unattended run with no new load for this long has stalled: it records that and ends.
const AUTO_STALL_SEC := 600
# The minigames whose 8-player layout a launch counts.
const LAYOUT_MINIGAMES := ["EscalatorPit", "ForkliftCertified", "SpineBreaker", "BurnRecycle", "DuckHunt",
	"ChiselGauntlet", "KnifeAtTheOffice", "ManufactureGun", "SmokeBreak", "GreenPea", "JunkPlatform"]
# 8 Player Support plays machine-party-8p's version of these; every other build plays Overtime's.
const MP8_PICKED_8P := ["EscalatorPit", "ForkliftCertified", "KnifeAtTheOffice", "ManufactureGun"]
# Offline Bots' bot devices start here (local_lobby_override.gd BOT_DEVICE_BASE).
const BOT_DEVICE_BASE := 900001
const NORMAL_SESSION_LAUNCHES := ["CutsceneTest"]
const AUTO_HOUSE_SEC := 10
const AUTO_FIELD_SEC := 2
# Within FieldHouseProximity's 30 of the house (22.5, 8.0, -10.2).
const AUTO_HOUSE_SPOT := Vector3(10.0, 0.0, 0.0)

var _loader
var _roller: GDScript
var _outfits: GDScript
var _frame_log_script: GDScript
var _tm_opt := "game"
var _filled_lobby: Node

var _launch: Dictionary = {}
var _launch_id := -1
var _normal_session := false
var _auto_load_usec := 0
var _auto_housed := false
var _auto_field_logged := false
var _phase := ""
var _phase_usec := 0
var _frame_log: Node
var _config_before = null
var _joined_lobby: Node
var _human_step := 0
var _step_frames := 0
var _pools: Dictionary = {}
var _rolled: Dictionary = {}
var _start_facts: Dictionary = {}
var _auto_minigame_id := 0
var _auto_loads := 0
var _auto_done_usec := 0
var _auto_ready_usec := 0
var _auto_dropped := false
var _auto_last_usec := 0
var _auto_bot_state: Dictionary = {}
var _traced_minigame_id := 0
var _catches_running := false
var _install_minigame_id := 0
var _look_still_failed := false
var _lobby_hold := false
var _menu_hold := false

func _mod_ready(loader) -> void:
	_loader = loader
	var dir: String = loader.dir_of(MOD_ID)
	_roller = loader.compile(dir.path_join("outfit_roller.gd"))
	if _roller == null:
		loader.note("cl_playtest: outfit_roller.gd failed to compile; bots keep Offline Bots' outfits")
	_outfits = loader.compile(dir.path_join("launch_outfits.gd"))
	_frame_log_script = loader.compile(dir.path_join("frame_log.gd"))
	get_tree().node_added.connect(_on_node_added)
	_launch = parse_launch(OS.get_environment("MP_LAUNCH"))
	loader.note("cl_playtest ready")
	if DisplayServer.get_name() == "headless":
		_check.call_deferred()
	elif not _launch.is_empty():
		_begin_launch()

# node_added fires before the node's _ready: Offline Bots sets the brain's scripts before adding it,
# and local_game builds its playlist in _ready.
func _on_node_added(node: Node) -> void:
	if node.name == BOTS_BRAIN and node.get_parent() == get_tree().root:
		_swap_roller(node)
	elif node.scene_file_path == LOCAL_GAME:
		if _launching():
			_launch_game(node)
		else:
			_one_round_each()
			_open_install_log(node)
	elif node.scene_file_path == MAIN_MENU and _launching():
		_on_main_menu()
	elif String(node.name).begins_with("MP8WarmPress"):
		_watch_warm_press(node)

func _process(delta: float) -> void:
	if _launch.get("look", "native") == "hi":
		_look_hi_subviewports()
		_look_hi_still()
	_fill_bots()
	_hide_seat_list()
	if _phase == "menu":
		_drive_menu()
	elif _phase == "lobby":
		_drive_lobby()
	elif _phase == "game":
		_trace_minigame_end()
		if int(_launch.get("auto", 0)) > 0:
			_drive_auto(delta)
	elif not _launching() and _frame_log != null:
		_note_install_load()
	if _launching() and int(_launch.get("auto", 0)) > 0:
		_check_auto_stall()
	if (_lobby_hold or _menu_hold) and _launching() and _auto_done_usec > 0 and Time.get_ticks_usec() - _auto_done_usec >= int(_launch["grace"]) * 1000000:
		ok("%s: held %d s" % ["lobby" if _lobby_hold else "menu", _launch["grace"]], true)
		_finish_launch()

# The local lobby with Offline Bots' override is the one with human_seat_count; a re-entered lobby fills again.
func _fill_bots() -> void:
	var lobby := get_tree().current_scene
	if lobby == null or lobby == _filled_lobby or not lobby.has_method("human_seat_count"):
		return
	var brain := get_tree().root.get_node_or_null(BOTS_BRAIN)
	if brain == null or _lobby_hold:
		return
	for seat in lobby.player_data:
		var d = lobby.player_data[seat]
		if not (d is Dictionary and d.get("is_bot", false)) and lobby.players_ready.get(seat, false):
			_filled_lobby = lobby
			if brain.identity_script == _roller:
				_widen_roller(lobby, seat)
				_roller.cast = _cast()
			brain.apply_bot_config(_launch["bots"] if _launching() else MAX_BOTS, brain.difficulty)
			if _launching() and _launch["difficulty"] >= 0:
				brain.difficulty = _launch["difficulty"]
				_loader.note("cl_playtest: bots at %s for this launch" % BOT_LEVELS[brain.difficulty])
			_loader.note("cl_playtest: %d humans, %d bots seated" % [lobby.human_seat_count(), lobby.player_data.size() - lobby.human_seat_count()])
			return

# Overtime 1.7's local game lists seats and pads top-left, over the play (local_game.gd
# _mp8_create_device_status, labels in _mp8_device_labels); the playtest hides it. 8 Player Support has none.
func _hide_seat_list() -> void:
	var game := get_tree().current_scene
	if game == null or game.scene_file_path != LOCAL_GAME:
		return
	var labels = game.get("_mp8_device_labels")
	if not (labels is Dictionary) or labels.is_empty():
		return
	var canvas = (labels.values()[0] as Node).get_parent().get_parent()
	if canvas is CanvasLayer and canvas.visible:
		canvas.visible = false
		_loader.note("cl_playtest: Overtime's seat list hidden")

# The roller starts on More Cosmetics' catalog alone; at the fill it takes everything the lobby offers
# (the panel's lists, Overtime's colours, Better Couch Lobby's glasses row), so bots wear base-game items too.
func _widen_roller(lobby, seat: int) -> void:
	var pools := _offered_pools(lobby, seat)
	var hats: Array = pools["hats"].filter(func(h): return str(h) != "none")
	if not hats.is_empty():
		_roller.hats = hats
	if not pools["colors"].is_empty():
		_roller.colors = pools["colors"]
	# Without Better Couch Lobby's glasses row the lobby offers no glasses, and only its list knows the base game's blocking hats.
	var glasses: Array = pools["glasses"].filter(func(g): return str(g) != "none")
	_roller.glasses = glasses if not glasses.is_empty() else ["none"]
	for h in pools["no_glasses_hats"]:
		if not _roller.no_glasses_hats.has(h):
			_roller.no_glasses_hats.append(h)
	_loader.note("cl_playtest: bot outfits from the lobby's %d hats, %d glasses, %d colors" % [_roller.hats.size(), _roller.glasses.size(), _roller.colors.size()])

func _swap_roller(brain: Node) -> void:
	if _roller == null or brain.get("identity_script") == null:
		return
	var api = _loader.registry("more_cosmetics").get("api")
	if api == null:
		_loader.note("cl_playtest: More Cosmetics isn't installed; bots keep Offline Bots' outfits")
		return
	_roller.base = brain.identity_script
	_roller.hats = api.catalog.HATS.duplicate()
	_roller.glasses = api.catalog.GLASSES.duplicate()
	_roller.colors = api.catalog.COLORS.keys()
	_roller.no_glasses_hats = api.catalog.NO_GLASSES_HATS.duplicate()
	brain.identity_script = _roller
	_loader.note("cl_playtest: bot outfits from More Cosmetics' %d hats, %d glasses, %d colors" % [_roller.hats.size(), _roller.glasses.size(), _roller.colors.size()])

func _one_round_each() -> void:
	GameManager.custom_game = true
	GameManager.arcade_game = false
	Globals.session_playlist.clear()
	for id in _wanted(_listed_names()):
		Globals.session_playlist.append(MinigameListResource.create(id, 1))
	_loader.note("cl_playtest: %d minigames, 1 round each" % Globals.session_playlist.size())
	for p in PlayerManager.player_presences.values():
		_loader.note("cl_playtest: %s %s %s" % [p.network_name, "bot" if p.network_id >= BOT_DEVICE_BASE else "human", p.customization])

# --- Install mode's frame log: one file per local match ---

func _open_install_log(game: Node) -> void:
	if _frame_log != null or _frame_log_script == null:
		return
	_open_log("install", [
		"install: a local match, %d minigames, 1 round each" % Globals.session_playlist.size(),
	])
	if _frame_log != null:
		game.tree_exiting.connect(_close_install_log)

func _close_install_log() -> void:
	if _frame_log != null and not _launching():
		_frame_log.close()
		_frame_log.queue_free()
		_frame_log = null

func _note_install_load() -> void:
	var game := get_tree().current_scene
	var mg = game.get("minigame") if game != null and game.scene_file_path == LOCAL_GAME else null
	if not (is_instance_valid(mg) and mg is Node) or mg.get_instance_id() == _install_minigame_id:
		return
	_install_minigame_id = mg.get_instance_id()
	var presences: Array = PlayerManager.player_presences.values().filter(func(p): return p != null)
	var bots: int = presences.filter(func(p): return p.network_id >= BOT_DEVICE_BASE).size()
	_log_line(load_line(minigame_name(Globals.current_minigame_identifier, Globals.MinigameIdentifier), presences.size() - bots, bots))

# perf_summary.py groups a log's rows by these lines.
static func load_line(minigame: String, humans: int, bots: int) -> String:
	return "load: %s humans=%d bots=%d" % [minigame, humans, bots]

func _listed_names() -> PackedStringArray:
	var f := FileAccess.open(_loader.dir_of(MOD_ID).path_join(PLAYLIST_FILE), FileAccess.READ)
	return f.get_as_text().split("\n", false) if f != null else PackedStringArray()

# Unknown names and minigames outside the custom-game list are skipped; none left means all of them.
func _wanted(names: PackedStringArray) -> Array:
	var out: Array = []
	for n in names:
		var key := n.strip_edges()
		if Globals.MinigameIdentifier.has(key) and Globals.CustomMinigamesWhitelist.has(Globals.MinigameIdentifier[key]):
			out.append(Globals.MinigameIdentifier[key])
		elif not key.is_empty():
			_loader.note("cl_playtest: %s in %s is not a custom-game minigame; skipped" % [key, PLAYLIST_FILE])
	return out if not out.is_empty() else Array(Globals.CustomMinigamesWhitelist)

# --- Launch mode ---

# {} when MP_LAUNCH is empty; otherwise ok, error, minigame, mode, bots, headless_join (-1: none).
static func parse_launch(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {}
	var out := {"ok": true, "error": "", "minigame": "", "mode": "split", "bots": MAX_BOTS, "headless_join": -1, "auto": 0, "drop": 0, "stall": AUTO_STALL_SEC, "grace": AUTO_GRACE_SEC, "catches": false, "throwtest": false, "fp": false, "look": "native", "difficulty": -1, "tmstage": "", "tmcam": "", "tmclear": false, "tmdead": "all", "tmopt": "game", "ftie": false, "ownlobby": false, "dhold": 0, "dwatch": false, "dfall": false, "sbidle": false}
	for part in text.split(";", false):
		var kv: PackedStringArray = part.split("=", true, 1)
		var key: String = kv[0].strip_edges()
		var val: String = kv[1].strip_edges() if kv.size() == 2 else ""
		if key == "minigame":
			out["minigame"] = val
		elif key == "mode":
			out["mode"] = val
		elif key == "bots" and val.is_valid_int() and int(val) >= 1 and int(val) <= MAX_BOTS:
			out["bots"] = int(val)
		elif key == "headless_join" and val.is_valid_int() and int(val) >= 0:
			out["headless_join"] = int(val)
		elif key == "auto" and val.is_valid_int() and int(val) >= 1:
			out["auto"] = int(val)
		elif key == "drop" and val.is_valid_int() and int(val) >= 1:
			out["drop"] = int(val)
		elif key == "stall" and val.is_valid_int() and int(val) >= 1:
			out["stall"] = int(val)
		elif key == "grace" and val.is_valid_int() and int(val) >= 0:
			out["grace"] = int(val)
		elif key == "catches" and val == "1":
			out["catches"] = true
		elif key == "tmstage" and not val.is_empty():
			out["tmstage"] = val
		elif key == "tmcam" and Array(val.split("/")).all(func(c): return c == "game" or c == "close"):
			out["tmcam"] = val
		elif key == "tmclear" and val == "1":
			out["tmclear"] = true
		elif key == "ftie" and val == "1":
			out["ftie"] = true
		elif key == "ownlobby" and val == "1":
			out["ownlobby"] = true
		elif key == "dhold" and val.is_valid_int() and int(val) >= 5:
			out["dhold"] = int(val)
		elif key == "dwatch" and val == "1":
			out["dwatch"] = true
		elif key == "dfall" and val == "1":
			out["dwatch"] = true
			out["dfall"] = true
		elif key == "sbidle" and val == "1":
			out["sbidle"] = true
		elif key == "tmopt" and Array(val.split("/")).all(func(g): return Array(g.split("+")).all(func(o): return o == "game" or o == "fade" or o == "keep2" or o == "across" or o in ["peashide", "peascut", "peasmove"] or (o.begins_with("stagger") and o.trim_prefix("stagger").is_valid_float()) or (o.begins_with("space") and (o == "space" or o.trim_prefix("space").is_valid_float())) or (o.begins_with("knee") and (o == "knee" or o.trim_prefix("knee").is_valid_float())))):
			out["tmopt"] = val
		elif key == "tmdead" and Array(val.split("/")).all(func(g): return g == "all" or Array(g.split("+")).all(func(x): return x.is_valid_int())):
			out["tmdead"] = val
		elif key == "throwtest" and val == "1":
			out["throwtest"] = true
		elif key == "fp" and val == "1":
			out["fp"] = true
		elif key == "look" and val == "hi":
			out["look"] = val
		elif key == "difficulty" and BOT_LEVELS.has(val):
			out["difficulty"] = BOT_LEVELS.find(val)
		else:
			return _bad_launch(out, "bad entry: %s" % part.strip_edges())
	if str(out["minigame"]).is_empty():
		return _bad_launch(out, "no minigame")
	if out["auto"] > 0 and out["headless_join"] < 0:
		out["headless_join"] = AUTO_DEVICE
	if not LAUNCH_MODES.has(out["mode"]):
		return _bad_launch(out, "mode is split or local, not %s" % out["mode"])
	return out

# The game sizes its SubViewports in the 960x540 layout's pixels, and Extended sizes the tiles again on every
# relayout, so a size that differs from the one set here is the game's new one and is scaled again.
# Only a viewport a TextureRect stretches to fit (the split-screen tiles) is scaled: one holding 2D menus laid out
# in pixels (the intermission's screen), or shown at its own size (Chisel's jumbotron), would show just a corner.
# A tile can hold 2D too (Duck Hunt's hunter moves its HUD into it), so its 2D keeps the game's size, stretched.
func _look_hi_subviewports() -> void:
	var root := get_tree().root
	var factor: float = minf(float(root.size.x) / root.content_scale_size.x, float(root.size.y) / root.content_scale_size.y)
	if factor <= 1.0:
		return
	var stretched := {}
	for rect in root.find_children("*", "TextureRect", true, false):
		if rect.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and rect.texture is ViewportTexture:
			stretched[rect.texture] = true
	for vp in root.find_children("*", "SubViewport", true, false):
		if vp.get_meta("look_hi_size", Vector2i.ZERO) == vp.size or not stretched.has(vp.get_texture()):
			continue
		var base: Vector2i = vp.size
		vp.size = Vector2i(mini(int(base.x * factor), 8192), mini(int(base.y * factor), 8192))
		vp.size_2d_override = base
		vp.size_2d_override_stretch = true
		vp.set_meta("look_hi_size", vp.size)
		_loader.note("cl_playtest look=hi: %s %s -> %s" % [vp.get_path(), base, vp.size])

func _look_hi_still() -> void:
	var dir := OS.get_environment("MP_LOOK_STILLS")
	var frame := Engine.get_process_frames()
	if dir.is_empty() or frame % LOOK_STILL_FRAMES != 0:
		return
	var image := get_tree().root.get_texture().get_image()
	var err := image.save_png(dir.path_join("still_%08d.png" % frame))
	if err != OK and not _look_still_failed:
		_look_still_failed = true
		_loader.note("cl_playtest look=hi: no still saved to MP_LOOK_STILLS %s (error %d)" % [dir, err])

static func _bad_launch(out: Dictionary, error: String) -> Dictionary:
	out["ok"] = false
	out["error"] = error
	return out

# A custom-game minigame by its MinigameIdentifier name, any case; -1 for anything else.
static func minigame_id(wanted: String, identifiers: Dictionary, whitelist: Array) -> int:
	for key in identifiers:
		if str(key).to_lower() == wanted.strip_edges().to_lower() and whitelist.has(identifiers[key]):
			return int(identifiers[key])
	return -1

static func minigame_name(id: int, identifiers: Dictionary) -> String:
	for key in identifiers:
		if int(identifiers[key]) == id:
			return str(key)
	return ""

static func custom_game_names(identifiers: Dictionary, whitelist: Array) -> Array:
	return identifiers.keys().filter(func(k): return whitelist.has(identifiers[k]))

# minigame_id, or one of NORMAL_SESSION_LAUNCHES by its name, any case; -1 for anything else.
static func launch_id(wanted: String, identifiers: Dictionary, whitelist: Array) -> int:
	var id := minigame_id(wanted, identifiers, whitelist)
	for key in NORMAL_SESSION_LAUNCHES:
		if id < 0 and str(key).to_lower() == wanted.strip_edges().to_lower():
			id = int(identifiers[key])
	return id

static func launch_playlist(id: int, rounds: int) -> Array:
	return [MinigameListResource.create(id, rounds)]

func _launching() -> bool:
	return _phase != "" and _phase != "done"

func _set_phase(phase: String) -> void:
	_phase = phase
	_phase_usec = Time.get_ticks_usec()
	_loader.note("cl_playtest launch: %s" % phase)

func _begin_launch() -> void:
	_config_before = FileAccess.get_file_as_string(BOTS_CONFIG) if FileAccess.file_exists(BOTS_CONFIG) else null
	# A window close would quit before the config is back and DONE is written; _notification quits instead.
	get_tree().auto_accept_quit = false
	_set_phase("menu")
	_auto_last_usec = Time.get_ticks_usec()
	if not _launch["ok"]:
		ok("MP_LAUNCH reads", false, "%s: %s" % [_launch["error"], OS.get_environment("MP_LAUNCH")])
		_finish_launch()
		return
	if _launch["look"] == "hi":
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		_loader.note("cl_playtest look=hi: window %s, content %s" % [get_tree().root.size, get_tree().root.content_scale_size])
	_launch_id = launch_id(_launch["minigame"], Globals.MinigameIdentifier, Globals.CustomMinigamesWhitelist)
	_normal_session = NORMAL_SESSION_LAUNCHES.has(minigame_name(_launch_id, Globals.MinigameIdentifier))
	_lobby_hold = str(_launch["minigame"]).to_lower() == "lobby"
	_menu_hold = str(_launch["minigame"]).to_lower() == "menu"
	if (_lobby_hold or _menu_hold) and int(_launch["auto"]) < 1:
		ok("minigame=%s runs unattended (auto)" % _launch["minigame"], false, OS.get_environment("MP_LAUNCH"))
		_finish_launch()
		return
	if _launch_id < 0 and not (_lobby_hold or _menu_hold):
		ok("%s is a custom-game minigame" % _launch["minigame"], false,
			"valid: %s" % " ".join(custom_game_names(Globals.MinigameIdentifier, Globals.CustomMinigamesWhitelist) + NORMAL_SESSION_LAUNCHES))
		_finish_launch()
		return
	if _outfits == null or _frame_log_script == null:
		ok("launch_outfits.gd and frame_log.gd compile", false)
		_finish_launch()
		return
	_open_frame_log()
	Input.joy_connection_changed.connect(_on_joy_changed)

func _on_joy_changed(device: int, connected: bool) -> void:
	var line := "pad %d %s (%s) at %.1f s, phase %s" % [device, "connected" if connected else "disconnected",
		Input.get_joy_name(device), (Time.get_ticks_usec() - _phase_usec) / 1000000.0, _phase]
	for p in PlayerManager.player_presences.values():
		if p != null and p.device_id == device and p.has_method("mp8_local_status_text"):
			line += "; seat before: " + p.mp8_local_status_text()
	_log_line(line)
	# Presences connect to this signal after the mod does, so their reaction shows only once the frame ends.
	_log_seat_after.call_deferred(device)

func _log_seat_after(device: int) -> void:
	for p in PlayerManager.player_presences.values():
		if p != null and p.device_id == device and p.has_method("mp8_local_status_text"):
			_log_line("pad %d, seat after: %s" % [device, p.mp8_local_status_text()])

# Each step of a minigame's hand-over (finished, the old instance out, a new one in) is written and flushed, so the
# last line before a crash says which step died.
func _trace_minigame_end() -> void:
	var game := get_tree().current_scene
	var mg = game.get("minigame") if game != null and game.scene_file_path == LOCAL_GAME else null
	if is_instance_valid(mg) and mg is Node and mg.get_instance_id() != _traced_minigame_id:
		_traced_minigame_id = mg.get_instance_id()
		_trace("a minigame instance is in the tree")
		mg.minigame_finished.connect(func(_id): _trace("minigame_finished"))
		mg.tree_exiting.connect(func(): _trace("the old minigame leaves the tree"))
		if int(_launch.get("dhold", 0)) > 0 and mg.get("junk_handler") != null and not _debris_held:
			_debris_held = true
			_unawaited("Debris Platforms hold", _debris_hold.bind(mg, PlayerManager.player_presences.size()))
		if _launch.get("dwatch", false) and mg.get("junk_handler") != null:
			_debris_watch(mg)
		if _launch.get("catches", false) and not _catches_running and mg.get("coach_handler") != null:
			_unawaited("Table Manners forced catches", _check_table_catches.bind(mg, PlayerManager.player_presences.size()))
	# Every frame: Offline Bots clears a bot's state on each new player instance.
	if _launch.get("sbidle", false) and is_instance_valid(mg) and mg.get_script() != null and mg.get_script().get_global_name() == &"SmokeBreakMinigame":
		var ob = get_tree().root.get_node_or_null("OfflineBotsBrain")
		var states = ob.get("_bot_state") if ob != null else null
		if states is Dictionary:
			for st in states.values():
				if st is Dictionary and st.get("smoke_role", "") != "fail":
					st["smoke_role"] = "fail"
					st["smoke_floor"] = 2.0
					st["smoke_pause"] = 0.2

func _trace(what: String) -> void:
	_log_line("trace: %s, frame %d, physics frame %d" % [what, Engine.get_process_frames(), Engine.get_physics_frames()])

func _log_line(line: String) -> void:
	say(line)
	_loader.note("cl_playtest: " + line)
	if _frame_log != null:
		_frame_log.comment(line)

func _open_frame_log() -> void:
	_open_log("%s_%s" % [_launch["minigame"], _launch["mode"]],
		["launch: minigame=%s mode=%s humans=1 bots=%d (asked; seated below)" % [_launch["minigame"], _launch["mode"], _launch["bots"]]])

func _open_log(kind: String, first: Array) -> void:
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-")
	var file := OS.get_environment("TEMP").path_join("machine-party-tests/launch/%s_%s.csv" % [stamp, kind])
	_frame_log = _frame_log_script.new()
	_frame_log.name = "FrameLog"
	add_child(_frame_log)
	var mods: Array = _loader.mod_list() if _loader.has_method("mod_list") else []
	var header: Array = first + [
		"started: %s" % Time.get_datetime_string_from_system(),
		"mods: %s" % ", ".join(mods),
		"overtime: %s" % _overtime_build(),
		"window: %s, mode %d, vsync %d, max_fps %d" % [get_window().size, get_window().mode, DisplayServer.window_get_vsync_mode(), Engine.max_fps],
		"renderer: %s on %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()],
		"frame_ms: every frame's wall-clock time in that second (not the delta, which Godot caps near 150 ms); perf_summary.py counts state %s as playing" % PLAYING_STATE,
		"process_ms, physics_ms: Godot's TIME_PROCESS and TIME_PHYSICS_PROCESS, the slowest step of the previous second, not an average",
	]
	if not _frame_log.open(file, header):
		_loader.note("cl_playtest: could not write %s" % file)
		_frame_log.queue_free()
		_frame_log = null

func _overtime_build() -> String:
	var id := "overtime" if _loader.has_mod("overtime") else "mp8_support" if _loader.has_mod("mp8_support") else ""
	if id.is_empty():
		return "not installed"
	var dir: String = _loader.dir_of(id)
	var info = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("BUILDINFO.json")))
	var tag := ""
	if info is Dictionary:
		tag = "%s built %s" % [info.get("mod_tag", "?"), info.get("built_utc", "?")]
	return "%s %s, overlay sha256 %s" % [id, tag, FileAccess.get_sha256(dir.path_join(id + "_overlay.zip")).left(12)]

func _overlay_busy() -> bool:
	var t = GlobalOverlay.get("overlay_tween")
	return t is Tween and t.is_running()

func _on_main_menu() -> void:
	if _phase == "menu":
		# Read by the menu's splash in its _ready, which runs after this.
		Globals.splash_screen_viewed = true
		_phase_usec = Time.get_ticks_usec()
	else:
		_finish_launch.call_deferred()

# The Custom button's steps; the menu's own fade-in runs for about a second first.
func _drive_menu() -> void:
	var menu := get_tree().current_scene
	if menu == null or menu.scene_file_path != MAIN_MENU or _overlay_busy() or Time.get_ticks_usec() - _phase_usec < 1500000:
		return
	if _menu_hold:
		if _auto_done_usec == 0:
			_auto_done_usec = Time.get_ticks_usec()
			_log_line("menu: held for %d s" % _launch["grace"])
		return
	GameManager.custom_game = not _normal_session
	GameManager.arcade_game = false
	_set_phase("lobby")
	if menu.has_method("switch_to_local_lobby_scene"):
		menu.switch_to_local_lobby_scene()
	else:
		get_tree().change_scene_to_file(LOBBY)

# The lobby joins the pad itself (handle_join_input); this names and readies that seat, waits for the bots,
# then starts. Vanilla's countdown_end_reached sets game_started before its guards, so a call while Start is
# disabled or the overlay fades would lock the lobby: both are cleared first.
func _drive_lobby() -> void:
	var lobby := get_tree().current_scene
	if lobby == null or lobby.scene_file_path != LOBBY or not lobby.has_method("countdown_end_reached"):
		return
	if not lobby.get("active") or lobby.get("game_started"):
		return
	if _launch["headless_join"] >= 0 and _joined_lobby != lobby:
		_joined_lobby = lobby
		lobby.join(_launch["headless_join"], true)
		return
	# ownlobby=1: the owner names, dresses and readies; the bots fill on that ready and the game's countdown starts.
	if _launch.get("ownlobby", false):
		return
	var seat: int = _human_seat(lobby)
	if seat < 0:
		return
	var controls = lobby.local_lobby_player_controls[seat]
	_step_frames += 1
	if _step_frames < 5:
		return
	_step_frames = 0
	if _human_step == 0:
		controls._on_name_confirmed(_human_name([]))
		_human_step = 1
	elif _human_step == 1:
		_pools = _offered_pools(lobby, seat)
		_dress_cast_seat(controls, lobby.player_data[seat])
		if not _lobby_hold:
			controls.set_player_ready(true)
		_human_step = 2
	elif _human_step == 2:
		if _lobby_hold:
			_hold_lobby(lobby)
			return
		var brain := get_tree().root.get_node_or_null(BOTS_BRAIN)
		if brain != null and _filled_lobby != lobby:
			return
		if brain == null:
			_loader.note("cl_playtest: no Offline Bots; the owner plays alone")
		if _overlay_busy():
			return
		var bot_names: Array = []
		for d in lobby.player_data.values():
			if d is Dictionary and d.get("is_bot", false):
				bot_names.append(str(d.get("bot_name", "")))
		if bot_names.has(controls.player_name):
			controls.player_name = _human_name(bot_names)
			controls.name_label.text = controls.player_name
		_pools = _offered_pools(lobby, seat)
		_start_facts = {"human": controls.player_name, "ready": lobby.players_ready.get(seat, false),
			"bots": bot_names.size(), "seats": lobby.local_lobby_player_controls.size()}
		if lobby.start_button.disabled:
			lobby.start_button.disabled = false
			_loader.note("cl_playtest: Start enabled for %d seat(s)" % lobby.player_data.size())
		_set_phase("starting")
		lobby.countdown_end_reached()

# minigame=Lobby: the lobby stays as it is; _process ends the run its grace time later, wherever a shot has gone.
func _hold_lobby(lobby) -> void:
	if _auto_done_usec == 0:
		_auto_done_usec = Time.get_ticks_usec()
		_log_line("lobby: held with %d seat(s), for %d s" % [lobby.player_data.size(), _launch["grace"]])

static func _human_seat(lobby) -> int:
	var seats: Array = lobby.player_data.keys().filter(func(s): return not (lobby.player_data[s] is Dictionary and lobby.player_data[s].get("is_bot", false)))
	seats.sort()
	return int(seats[0]) if not seats.is_empty() else -1

# A name as bots get them (outfit_roller's 4 letters from Offline Bots' list), or 4 random letters.
func _human_name(taken: Array) -> String:
	if not _cast().is_empty():
		return str(_cast()[0]["short"]).to_upper()
	var nm := ""
	for i in 40:
		nm = ""
		if _roller != null and _roller.base != null:
			nm = _roller._short(_roller.base.roll_name([]))
		if nm.is_empty():
			for j in 4:
				nm += char(65 + randi() % 26)
		if not taken.has(nm):
			break
	return nm

# Everything the lobby offers: the panel's own lists (Overtime's included), More Cosmetics' items the
# character can wear (its stepper's rule), and Better Couch Lobby's glasses row when it is there (none without it).
func _offered_pools(lobby, seat: int) -> Dictionary:
	var controls = lobby.local_lobby_player_controls[seat]
	var assigner = controls.customization_assigner
	var lists: Dictionary = controls.get_script().get_script_constant_map()
	# Copies: the panel's consts are read-only, and an append to one fails without an error.
	var hats: Array = Array(lists.get("hats", ["none"])).duplicate()
	var colors: Array = Array(lists.get("suit_colors", [])).duplicate()
	var api = _loader.registry("more_cosmetics").get("api")
	if api != null:
		for h in api.catalog.HATS:
			if not hats.has(h) and assigner.bone_attachment_hat.has_node(NodePath(h)):
				hats.append(h)
		for c in api.catalog.COLORS.keys():
			if not colors.has(c):
				colors.append(c)
	var glasses: Array = ["none"]
	var blocking: Array = []
	var picker = controls.get_node_or_null("CouchLobbyGlassesPicker")
	if picker != null:
		blocking = Array(picker.no_glasses_hats)
		for g in picker.glasses:
			if str(g) != "none" and assigner.bone_attachment_glasses.has_node(NodePath(str(g))):
				glasses.append(str(g))
	return {"hats": hats, "glasses": glasses, "colors": colors, "no_glasses_hats": blocking}

func _launch_game(game: Node) -> void:
	_set_phase("game")
	GameManager.custom_game = not _normal_session
	GameManager.arcade_game = false
	GameManager.custom_shuffled = false
	if _normal_session:
		game.ready.connect(_put_launch_second.bind(game), CONNECT_ONE_SHOT)
	else:
		Globals.session_playlist.clear()
		for m in launch_playlist(_launch_id, LAUNCH_ROUNDS):
			Globals.session_playlist.append(m)
	_dress_presences()

# local_game builds its session list in _ready, before its first await (which emits ready), and plays it in order
# (debug_no_shuffle); after the first minigame's score screen it goes into a cutscene that is next in the list.
func _put_launch_second(game: Node) -> void:
	var list: Array = game.session_minigame_list
	list.erase(_launch_id)
	list.insert(1, _launch_id)
	game.session_minigame_rounds[list[0]] = 1
	_log_line("normal session: %s for 1 round, then %s" % [minigame_name(list[0], Globals.MinigameIdentifier), _launch["minigame"]])

# Better Couch Lobby's own local_game hook runs after this one (the loader connects node_added after every
# _mod_ready) and writes each lobby seat's pick from its device map: the map gets the rolled glasses too.
func _dress_presences() -> void:
	if not _cast().is_empty():
		_dress_cast()
		return
	if _pools.is_empty():
		_loader.note("cl_playtest: no lobby lists read; outfits left as the lobby made them")
		return
	var presences: Array = PlayerManager.player_presences.values()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var outfits: Array = _outfits.roll(presences.size(), _pools["hats"], _pools["glasses"], _pools["colors"], _pools["no_glasses_hats"], rng)
	# PT_OUTFITS="hat,glasses,suit;..." in the environment dresses the seats in turn in place of the roll, for an item's renders.
	var forced: PackedStringArray = OS.get_environment("PT_OUTFITS").split(";", false)
	for i in mini(forced.size(), outfits.size()):
		var f: PackedStringArray = forced[i].split(",")
		if f.size() == 3:
			outfits[i] = [f[0], f[1], f[2]]
	var picks: Dictionary = _loader.registry("couch_lobby").get("glasses", {})
	_rolled.clear()
	var lines: Array = []
	for i in presences.size():
		var p = presences[i]
		var o: Array = outfits[i]
		p.customization = o.duplicate()
		_rolled[p.device_id] = o
		if picks.has(p.device_id):
			picks[p.device_id] = o[1]
		lines.append("%s %s %s" % [p.network_name, "bot" if p.network_id >= 900001 else "human", o])
	var real: int = _outfits.real_hats(_pools["hats"]).size()
	var short: String = "" if real >= presences.size() else "; only %d hats for %d seats, so some repeat" % [real, presences.size()]
	var note := "match: %d seats from %d hats, %d glasses, %d colors%s" % [presences.size(), real, _pools["glasses"].size(), _pools["colors"].size(), short]
	for line in [note] + lines:
		_loader.note("cl_playtest: " + line)
		if _frame_log != null:
			_frame_log.comment(line)

# The trailer's cast (tools/trailer_cast's registry), in seat order; empty without that dev mod.
func _cast() -> Array:
	return _loader.registry("trailer_cast").get("cast", [])

# The cast's first entry on the fake seat, in the lobby already, so its model and Polaroid wear it.
func _dress_cast_seat(controls, data) -> void:
	if _cast().is_empty():
		return
	var c: Dictionary = _cast()[0]
	var a = controls.customization_assigner
	a.assign_hat(str(c["hat"]))
	a.assign_glasses(str(c["glasses"]))
	a.assign_suit_color(str(c["suit"]))
	var picks: Dictionary = _loader.registry("couch_lobby").get("glasses", {})
	if data is Dictionary and data.has("device"):
		picks[data["device"]] = str(c["glasses"])
	_loader.note("cl_playtest: the fake seat dressed as cast seat 1, %s" % [[c["hat"], c["glasses"], c["suit"]]])

# Each presence takes its cast outfit by name; one the cast doesn't name keeps the lobby's.
func _dress_cast() -> void:
	var picks: Dictionary = _loader.registry("couch_lobby").get("glasses", {})
	var lines: Array = []
	for p in PlayerManager.player_presences.values():
		var found: Array = _cast().filter(func(c): return str(c["short"]).to_upper() == str(p.network_name).to_upper())
		if found.is_empty():
			lines.append("%s not in the cast, keeps %s" % [p.network_name, p.customization])
			continue
		var o: Array = [str(found[0]["hat"]), str(found[0]["glasses"]), str(found[0]["suit"])]
		p.customization = o.duplicate()
		_rolled[p.device_id] = o
		if picks.has(p.device_id):
			picks[p.device_id] = o[1]
		lines.append("%s %s %s" % [p.network_name, "bot" if p.network_id >= BOT_DEVICE_BASE else "human", o])
	for line in ["match: the trailer's cast"] + lines:
		_loader.note("cl_playtest: " + line)
		if _frame_log != null:
			_frame_log.comment(line)

# Unattended: the fake seat readies whenever the briefing waits and Offline Bots' AI plays it, each new minigame
# instance is logged (flushed, so a crash still shows how far it got), and the run ends after the Nth load's grace time.
func _drive_auto(delta: float) -> void:
	var game := get_tree().current_scene
	if game == null or game.scene_file_path != LOCAL_GAME:
		return
	var now := Time.get_ticks_usec()
	var im = game.get("intermission_manager")
	var briefing = im.get("screen_briefing") if im != null else null
	# A trailer shot can hold the briefing (tools/trailer_cast's "controls").
	var held: bool = _loader.registry("trailer_cast").get("holds_briefing", false)
	if briefing != null and briefing.get("active") and briefing.get("ready_button_press_allowed") and not held and now - _auto_ready_usec > 1000000:
		_auto_ready_usec = now
		briefing.set_ready_rpc(_launch["headless_join"], true)
	var drop: int = int(_launch.get("drop", 0))
	if drop > 0 and not _auto_dropped and now - _phase_usec > drop * 1000000:
		_auto_dropped = true
		say("auto: dropping pad %d" % _launch["headless_join"])
		Input.joy_connection_changed.emit(_launch["headless_join"], false)
	var mg = game.get("minigame")
	if is_instance_valid(mg) and mg is Node and mg.get_instance_id() != _auto_minigame_id:
		_auto_minigame_id = mg.get_instance_id()
		_auto_load_usec = now
		_auto_field_logged = false
		_auto_loads += 1
		# The drawn-frame count is the position in a --write-movie recording (one movie frame per drawn frame).
		say("auto: load %d of %s at %.1f s, frame %d, round %s" % [_auto_loads, _launch["minigame"], (now - _phase_usec) / 1000000.0, Engine.get_frames_drawn(), str(game.get("session_current_minigame_round"))])
		_auto_last_usec = now
		_auto_bot_state.clear()
		if _auto_loads >= int(_launch["auto"]):
			_auto_done_usec = now
		if not str(_launch.get("tmstage", "")).is_empty() and mg.get("coach_handler") != null:
			_table_stage(mg, _auto_loads - 1)
		elif _launch.get("tmclear", false) and mg.get("coach_handler") != null:
			_table_clear(mg, _auto_loads - 1)
		elif _launch.get("ftie", false) and mg.get("_mp8_wrong") != null:
			_filter_tie(mg)
	if is_instance_valid(mg) and mg is Node:
		_drive_fake_seat(mg, delta)
		_walk_to_house(mg, now)
	if _normal_session and im != null:
		_watch_intermission(im)
	if _auto_done_usec > 0 and now - _auto_done_usec >= int(_launch["grace"]) * 1000000:
		ok("auto: %d loads of %s, then %d s of play" % [_auto_loads, _launch["minigame"], _launch["grace"]], true)
		_finish_launch()

# Offline Bots' _drive_bots for the fake seat's node alone, through the brain's own (private) helpers. Adding the
# seat to the brain's _bot_ids instead would also spoof its player_loaded, so a local match would see an extra
# all_players_loaded. Only nodes of the classes its AI plays are touched.
func _drive_fake_seat(mg: Node, delta: float) -> void:
	var brain := get_tree().root.get_node_or_null(BOTS_BRAIN)
	var ai = brain.get("_ai") if brain != null else null
	if ai == null or not ai.has_method("drive") or not ai.has_method("player_classes") or not brain.has_method("_ensure_bot_node_driven"):
		return
	var mg_class: String = brain._class_of(mg)
	var nodes: Array = []
	for c in ai.player_classes(mg_class):
		brain._find_all_by_class(mg, StringName(c), nodes)
	for node in nodes:
		var pres = node.get("player_presence")
		if pres != null and int(pres.network_id) == _launch["headless_join"]:
			brain._ensure_bot_node_driven(node)
			brain._kill_bot_cameras(node)
			ai.drive(mg, mg_class, node, _launch["headless_join"], _auto_bot_state, brain.difficulty, delta)

# A normal session: each change in what the intermission shows, with the drawn-frame count (the movie frame), and
# an OVERLAP line for any frame where a score row and the minigame selector's UI are visible together.
var _ovl_state := ""
var _ovl_count := 0
var _ovl_dump_frame := -1
var _ovl_picks := 0
func _watch_intermission(im) -> void:
	var picker = im.get("picker")
	var score = im.get("screen_score")
	var pick_ui: bool = picker != null and (picker.ui_picker_parent.is_visible_in_tree() or picker.ui_viewfinder_parent.is_visible_in_tree())
	var rows := 0
	var arr = score.get("user_container_array") if score != null else null
	if arr is Array and arr.size() > 0 and is_instance_valid(arr[0]) and arr[0].get_parent() != null:
		for c in arr[0].get_parent().get_children():
			if c is Node3D and c.is_visible_in_tree() and (arr.has(c) or String(c.name).begins_with("MP8UserInfo")):
				rows += 1
	var vp = im.get("_mp8_screen_viewport")
	var upd: String = str(vp.render_target_update_mode) if vp != null else "-"
	var main_vis: bool = im.intermission_main_parent.is_visible_in_tree()
	var st := "main=%s visual=%s score_rows=%d picker_ui=%s screen_vp=%s" % [main_vis, im.visual_parent.visible, rows, pick_ui, upd]
	if st != _ovl_state:
		_ovl_state = st
		_log_line("intermission: frame %d %s" % [Engine.get_frames_drawn(), st])
		_ovl_dump_frame = Engine.get_frames_drawn() + 45 if main_vis and pick_ui else -1
	if _ovl_dump_frame > 0 and Engine.get_frames_drawn() >= _ovl_dump_frame:
		_ovl_dump_frame = -1
		# The briefing's rows are siblings of its script node, so the whole intermission is searched.
		var sb: Node = im
		var shown: Array = []
		if sb != null:
			for c in sb.find_children("*", "CanvasItem", true, false):
				var nm := String(c.name).to_lower()
				if c.is_visible_in_tree() and (nm.contains("container") or nm.contains("invite") or nm.contains("mp8") or nm.contains("user info")):
					shown.append("%s%s" % [sb.get_path_to(c), "" if c.get("state") == null else " state=%s" % str(c.get("state"))])
		_log_line("intermission: on the selector, briefing nodes shown: %s" % str(shown))
		var rows_up: Array = shown.filter(func(t): return t.contains("player data container") or t.contains("MP8UserContainer"))
		ok("the minigame picker shows no briefing player row (picker %d)" % _ovl_picks, rows_up.is_empty(), rows_up)
		_ovl_picks += 1
	if pick_ui and rows > 0:
		_ovl_count += 1
		if _ovl_count <= 5 or _ovl_count % 60 == 0:
			_log_line("OVERLAP: frame %d, %d score rows visible with the selector (%d frames so far)" % [Engine.get_frames_drawn(), rows, _ovl_count])

# Offline Bots' AI doesn't play the wheat field, whose ending starts when someone reaches the house.
func _walk_to_house(mg: Node, now: int) -> void:
	if _auto_housed or Globals.current_minigame_identifier != Globals.MinigameIdentifier.CutsceneTest:
		return
	# A trailer shot walks the field itself (tools/trailer_cast).
	if _loader.registry("trailer_cast").get("walks_field", false):
		return
	var players = mg.get("players")
	if not (players is Dictionary):
		return
	if not _auto_field_logged and now - _auto_load_usec >= AUTO_FIELD_SEC * 1000000:
		_auto_field_logged = true
		_log_line("auto: the field at %d s, %s" % [AUTO_FIELD_SEC, _field_positions(players)])
	var character = players.get(_launch["headless_join"])
	if now - _auto_load_usec >= AUTO_HOUSE_SEC * 1000000 and is_instance_valid(character) and character.has_method("teleport_rpc"):
		_auto_housed = true
		_log_line("auto: the fake seat's character moved to the house; the field before, %s" % _field_positions(players))
		character.teleport_rpc(AUTO_HOUSE_SPOT)

static func _field_positions(players: Dictionary) -> String:
	var at: Array = players.values().map(func(c): return "(%.1f, %.1f, %.1f)" % [c.global_position.x, c.global_position.y, c.global_position.z])
	return "%d characters at %s" % [players.size(), " ".join(at)]

# In any phase, from the launch on: no new minigame load for the stall time ends an unattended run with a FAIL.
func _check_auto_stall() -> void:
	if _auto_done_usec > 0 or Time.get_ticks_usec() - _auto_last_usec <= int(_launch["stall"]) * 1000000:
		return
	var where := "phase %s" % _phase
	var game := get_tree().current_scene
	if game != null:
		where += ", scene %s" % game.scene_file_path.get_file()
		var mg = game.get("minigame")
		if is_instance_valid(mg) and mg is Node and mg.get("state_machine") != null and mg.state_machine.get("current_state") != null:
			where += ", minigame state %s" % mg.state_machine.current_state.name
	ok("auto: a new load within %d s" % _launch["stall"], false, "stalled after %d load(s), %s" % [_auto_loads, where])
	_finish_launch()

func _finish_launch(quit := true) -> void:
	if _phase == "done":
		return
	_set_phase("done")
	if _frame_log != null:
		_frame_log.close()
	if _config_before == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BOTS_CONFIG))
	else:
		var f := FileAccess.open(BOTS_CONFIG, FileAccess.WRITE)
		if f != null:
			f.store_string(_config_before)
			f.close()
	var config_after = FileAccess.get_file_as_string(BOTS_CONFIG) if FileAccess.file_exists(BOTS_CONFIG) else null
	ok("Offline Bots' config put back as it was at launch", config_after == _config_before, [_config_before, config_after])
	_fail_unfinished()
	say("DONE fails=%d" % fails)
	if quit:
		get_tree().quit()

# The quit is queued before the clean-up, so the window closes even if the clean-up fails part-way.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _phase != "":
		get_tree().quit.call_deferred()
		_finish_launch(false)

# A quit that bypasses both (the pause menu's quit to desktop) still restores the config and writes DONE.
func _exit_tree() -> void:
	if _launching():
		_finish_launch(false)
	elif _frame_log != null:
		_frame_log.close()

# Headless (run_selftest.sh cl_playtest --overtime=fork <dir>/offline_bots, after run_playtest.sh copy <dir>):
# the wiring and the rules above, without a match unless MP_LAUNCH asks for one.
var fails := 0
var out: FileAccess
var _said: Array = []  # every line said, for checks on the log

func say(msg: String) -> void:
	if out == null:
		out = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("mods/cl_playtest/result.txt"), FileAccess.WRITE)
	out.store_line(msg)
	out.flush()
	_said.append(msg)

func ok(label: String, cond, extra = "") -> void:
	if not cond: fails += 1
	say("%s %s  %s" % ["PASS" if cond else "FAIL", label, str(extra)])

# Checks started without await, by name, while they run: one still waiting when DONE is written would print no row
# and count no failure, so DONE fails it first.
var _inflight: Dictionary = {}

func _unawaited(check_name: String, check: Callable) -> void:
	_inflight[check_name] = _inflight.get(check_name, 0) + 1
	await check.call()
	_inflight[check_name] -= 1
	if _inflight[check_name] <= 0:
		_inflight.erase(check_name)

func _fail_unfinished() -> void:
	ok("every check started without await reported before DONE", _inflight.is_empty(), _inflight)

func _check() -> void:
	await get_tree().create_timer(1.0).timeout
	var brain := get_tree().root.get_node_or_null(BOTS_BRAIN)
	ok("Offline Bots' brain found", brain != null)
	ok("brain rolls with our roller", brain != null and brain.identity_script == _roller)
	if _roller != null:
		var outfits: Array = []
		for i in 7:
			outfits.append(_roller.roll_outfit(outfits))
		say("outfits: %s" % [outfits])
		var hats := outfits.map(func(o): return o[0])
		var unique := {}
		for h in hats: unique[h] = true
		ok("7 different hats, all ours", unique.size() == 7 and hats.all(func(h): return h.begins_with("xc_")), hats)
		for slot in [1, 2]:
			var pool: Array = _roller.glasses if slot == 1 else _roller.colors
			var vals := outfits.map(func(o): return o[slot])
			# One roll of 7 outfits can't wear more glasses than it has seats, and More Cosmetics has more,
			# so the pool is counted across ten rolls of 7.
			var seen: Dictionary = {}
			for v in vals: seen[v] = true
			for roll in 9:
				var more: Array = []
				for i in 7:
					more.append(_roller.roll_outfit(more))
				for o in more: seen[o[slot]] = true
			ok("slot %d uses every item of ours across ten rolls of 7" % slot, pool.all(func(x): return seen.has(x)),
				pool.filter(func(x): return not seen.has(x)))
			ok("slot %d holds only our items" % slot, vals.all(func(v): return pool.has(v) or (slot == 1 and v == "none")), vals)
		ok("a glasses-blocking hat only without glasses",
			outfits.all(func(o): return o[1] == "none" or not _roller.no_glasses_hats.has(o[0])), outfits)
		ok("glasses only where the hat blocks them", outfits.all(func(o): return o[1] != "none" or _roller.no_glasses_hats.has(o[0])), outfits)
		var names: Array = _roller.assign_names([], 7)
		var named := {}
		for n in names: named[n] = true
		ok("7 different names of up to 4 letters", named.size() == 7 and names.all(func(n): return n.length() >= 1 and n.length() <= 4 and n == n.to_upper()), names)
	# A launch in local mode runs the copy that keeps Offline Bots' overrides, so bots play off-screen.
	var tiles: bool = _launch.is_empty() or _launch.get("mode", "split") == "split"
	for h in HANDLERS:
		var own: bool = (load(h) as GDScript).get_base_script() == null
		ok("bots %s: %s" % ["keep their tiles" if tiles else "play off-screen", h.get_file()], own == tiles)
	var M = Globals.MinigameIdentifier
	var list_path: String = _loader.dir_of(MOD_ID).path_join(PLAYLIST_FILE)
	var list := FileAccess.open(list_path, FileAccess.WRITE)
	list.store_string("DiscoDodge\n GreenPea \nNope\nCutsceneTest\n")
	list.close()
	var picked := _wanted(_listed_names())
	DirAccess.remove_absolute(list_path)
	ok("a playlist file picks its minigames", picked == [M.DiscoDodge, M.GreenPea], picked)
	ok("no playlist file means all of them", _wanted(_listed_names()).size() == Globals.CustomMinigamesWhitelist.size())
	var config_before = FileAccess.get_file_as_string(BOTS_CONFIG) if FileAccess.file_exists(BOTS_CONFIG) else null
	await _check_fill(brain)
	if config_before == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BOTS_CONFIG))
	else:
		FileAccess.open(BOTS_CONFIG, FileAccess.WRITE).store_string(config_before)
	var config_after = FileAccess.get_file_as_string(BOTS_CONFIG) if FileAccess.file_exists(BOTS_CONFIG) else null
	ok("Offline Bots' config put back as it was", config_after == config_before, [config_before, config_after])
	_one_round_each()
	var ids := Globals.session_playlist.map(func(m): return m.game_identifier)
	ok("every custom-game minigame once", ids.size() == Globals.CustomMinigamesWhitelist.size() and Globals.CustomMinigamesWhitelist.all(func(i): return ids.has(i)), ids.size())
	ok("1 round each", Globals.session_playlist.all(func(m): return m.total_rounds == 1))
	_check_launch_rules()
	if _launch.is_empty():
		await _check_install_log()
		_fail_unfinished()
		say("DONE fails=%d" % fails)
		get_tree().quit()
	else:
		await _check_launch()

# Seats are the lobby's own (4 vanilla, 8 under Overtime); Offline Bots fills every free one.
func _check_fill(brain: Node) -> void:
	get_tree().change_scene_to_file(LOBBY)
	for i in 30: await get_tree().process_frame
	var lobby := get_tree().current_scene
	lobby.join(-1, false)
	for i in 5: await get_tree().process_frame
	ok("no bots before the human is ready", lobby.player_data.size() == 1, lobby.player_data.size())
	lobby.local_lobby_player_controls[0].customization_assigner.assign_hat("xc_sombrero")
	lobby._on_player_ready_changed(0, true)
	for i in 5: await get_tree().process_frame
	var seats: int = lobby.local_lobby_player_controls.size()
	var want: int = mini(MAX_BOTS, seats - 1)
	var bots: Array = lobby.player_data.values().filter(func(d): return d.get("is_bot", false))
	ok("%d bots seated once the human is ready (%d seats)" % [want, seats], bots.size() == want and lobby.player_data.size() == want + 1, [bots.size(), lobby.player_data.size()])
	var hats := bots.map(func(d): return d["bot_customization"][0])
	var others: Array = _roller.hats.filter(func(h): return h != "xc_sombrero")
	var distinct := {}
	for h in hats: distinct[h] = true
	var first: bool = distinct.size() == bots.size() and hats.all(func(h): return others.has(h))
	if bots.size() >= others.size():
		first = others.all(func(h): return hats.has(h))
	ok("bots wear each of the lobby's other hats before a repeat", first, hats)
	ok("all %d ready" % (want + 1), lobby.players_ready.values().all(func(r): return r), lobby.players_ready)
	ok("bots roll from the lobby's hats, base game's and ours, never none",
		_roller.hats.has("tophat") and _roller.hats.any(func(h): return str(h).begins_with("xc_")) and not _roller.hats.has("none"), _roller.hats)
	ok("bots roll from the lobby's colours, base game's and ours",
		_roller.colors.has("red") and _roller.colors.any(func(c): return str(c).begins_with("xc_")), _roller.colors)
	_pools = _offered_pools(lobby, 0)
	say("offered: %s" % [_pools])

# The launch lane's pure rules: MP_LAUNCH, the minigame name, the playlist, the outfit roll, frame-log rows.
func _check_launch_rules() -> void:
	var good: Dictionary = parse_launch("minigame=DuckHunt;mode=local;bots=3;headless_join=100")
	ok("MP_LAUNCH: a full entry reads", good.get("ok") == true and good["minigame"] == "DuckHunt" and good["mode"] == "local" and good["bots"] == 3 and good["headless_join"] == 100, good)
	var short: Dictionary = parse_launch(" minigame = duckhunt ")
	ok("MP_LAUNCH: defaults split, 7 bots, no headless join", short.get("ok") == true and short["mode"] == "split" and short["bots"] == 7 and short["headless_join"] == -1, short)
	ok("MP_LAUNCH: empty is launch mode off", parse_launch("").is_empty() and parse_launch("  ").is_empty())
	var auto: Dictionary = parse_launch("minigame=DuckHunt;auto=2;drop=40")
	ok("MP_LAUNCH: auto and drop read, auto seats the fake device %d" % AUTO_DEVICE, auto.get("ok") == true and auto["auto"] == 2 and auto["drop"] == 40 and auto["headless_join"] == AUTO_DEVICE, auto)
	ok("MP_LAUNCH: auto keeps a given headless_join", parse_launch("minigame=DuckHunt;auto=1;headless_join=7")["headless_join"] == 7)
	ok("MP_LAUNCH: look=hi reads, native by default", parse_launch("minigame=ChiselGauntlet;look=hi")["look"] == "hi" and parse_launch("minigame=ChiselGauntlet")["look"] == "native" and parse_launch("minigame=ChiselGauntlet;look=4k")["ok"] == false)
	ok("MP_LAUNCH: difficulty reads, off by default", parse_launch("minigame=DuckHunt;difficulty=hard")["difficulty"] == 2 and parse_launch("minigame=DuckHunt;difficulty=easy")["difficulty"] == 0 and short["difficulty"] == -1, short)
	ok("MP_LAUNCH: catches=1 reads, off by default", parse_launch("minigame=GreenPea;catches=1")["catches"] == true and parse_launch("minigame=GreenPea")["catches"] == false)
	var tm := parse_launch("minigame=GreenPea;tmclear=1;tmdead=all/0+5;tmopt=game/space1.6+knee+fade/space1.6+keep2/stagger0.13/across")
	ok("MP_LAUNCH: tmclear, tmdead and tmopt read", tm.get("ok") == true and tm["tmclear"] == true and tm["tmdead"] == "all/0+5" and tm["tmopt"] == "game/space1.6+knee+fade/space1.6+keep2/stagger0.13/across", tm)
	ok("MP_LAUNCH: tmopt and tmdead refuse what they don't know, ftie=1 reads",
		parse_launch("minigame=GreenPea;tmopt=arm30")["ok"] == false and parse_launch("minigame=GreenPea;tmdead=front")["ok"] == false
		and parse_launch("minigame=BurnRecycle;ftie=1")["ftie"] == true and short["ftie"] == false and short["tmopt"] == "game", short)
	ok("MP_LAUNCH: stall reads, %d s by default" % AUTO_STALL_SEC, parse_launch("minigame=DuckHunt;auto=1;stall=45")["stall"] == 45 and auto["stall"] == AUTO_STALL_SEC, auto)
	ok("MP_LAUNCH: grace reads, 0 allowed, %d s by default" % AUTO_GRACE_SEC, parse_launch("minigame=DuckHunt;auto=2;grace=0")["grace"] == 0 and auto["grace"] == AUTO_GRACE_SEC, auto)
	var hold: Dictionary = parse_launch("minigame=Lobby;auto=1;grace=8")
	ok("MP_LAUNCH: minigame=Lobby reads, and is no minigame's name", hold.get("ok") == true and hold["grace"] == 8 and launch_id("Lobby", Globals.MinigameIdentifier, Globals.CustomMinigamesWhitelist) == -1, hold)
	ok("MP_LAUNCH: minigame=Menu is no minigame's name", launch_id("Menu", Globals.MinigameIdentifier, Globals.CustomMinigamesWhitelist) == -1)
	ok("a minigame's name from its id", minigame_name(Globals.MinigameIdentifier.SpineBreaker, Globals.MinigameIdentifier) == "SpineBreaker")
	for bad in ["minigame=DuckHunt;variant=8p", "mode=split;bots=3", "minigame=DuckHunt;bots=8", "minigame=DuckHunt;bots=0", "minigame=DuckHunt;bots=x", "minigame=DuckHunt;mode=tiles", "minigame=DuckHunt;speed=2", "minigame=DuckHunt;headless_join=-3", "minigame=DuckHunt;auto=0", "minigame=DuckHunt;auto=x", "minigame=DuckHunt;auto=2;drop=0", "minigame=DuckHunt;auto=2;drop=x", "minigame=DuckHunt;auto=2;stall=0", "minigame=DuckHunt;auto=2;stall=x", "minigame=DuckHunt;auto=2;grace=-1", "minigame=DuckHunt;auto=2;grace=x", "minigame=DuckHunt;difficulty=Hard", "minigame=DuckHunt;difficulty=4"]:
		var r: Dictionary = parse_launch(bad)
		ok("MP_LAUNCH refused: %s" % bad, r.get("ok") == false and not str(r.get("error", "")).is_empty(), r)
	var M = Globals.MinigameIdentifier
	var W: Array = Array(Globals.CustomMinigamesWhitelist)
	ok("minigame names match in any case", minigame_id("duckhunt", M, W) == M.DuckHunt and minigame_id("DUCKHUNT", M, W) == M.DuckHunt)
	ok("unknown and non-custom-game names are refused", minigame_id("Nope", M, W) == -1 and minigame_id("CutsceneTest", M, W) == -1 and minigame_id("", M, W) == -1)
	var names: Array = custom_game_names(M, W)
	ok("the valid names are the custom-game list", names.size() == W.size() and names.has("DuckHunt") and not names.has("CutsceneTest"), names)
	ok("a launch takes the custom-game names and the wheat field, nothing else",
		launch_id("cutscenetest", M, W) == M.CutsceneTest and launch_id("DuckHunt", M, W) == M.DuckHunt and launch_id("CutsceneGame02", M, W) == -1 and launch_id("Nope", M, W) == -1)
	var playlist: Array = launch_playlist(M.DuckHunt, LAUNCH_ROUNDS)
	ok("the playlist is the one minigame for %d rounds" % LAUNCH_ROUNDS, playlist.size() == 1 and playlist[0].game_identifier == M.DuckHunt and playlist[0].total_rounds == LAUNCH_ROUNDS, playlist.size())
	if _outfits == null or _frame_log_script == null:
		ok("launch_outfits.gd and frame_log.gd compile", false)
		return
	_check_outfit_rules()
	_check_frame_rows()

func _check_outfit_rules() -> void:
	ok("the lobby's lists were read", not _pools.is_empty(), _pools)
	if _pools.is_empty():
		return
	var lists: Dictionary = (load("res://scenes/local_lobby/scripts/local_lobby_player_controls.gd") as GDScript).get_script_constant_map()
	var api = _loader.registry("more_cosmetics").get("api")
	var theirs: Array = [] if api == null else api.catalog.HATS + api.catalog.COLORS.keys()
	ok("the offered hats and colours are the lobby's and More Cosmetics'",
		(lists["hats"] + lists["suit_colors"] + theirs).all(func(x): return _pools["hats"].has(x) or _pools["colors"].has(x)), theirs)
	var hats: Array = _pools["hats"]
	var real: Array = _outfits.real_hats(hats)
	var blocking: Array = _pools["no_glasses_hats"]
	var n: int = mini(8, real.size())
	var all_distinct := true
	var glasses_rule := true
	var seen_hats := {}
	var seen_glasses := {}
	var colors_distinct := true
	var rng := RandomNumberGenerator.new()
	for s in 1000:
		rng.seed = s
		var outfits: Array = _outfits.roll(n, hats, _pools["glasses"], _pools["colors"], blocking, rng)
		var h := {}
		var c := {}
		for o in outfits:
			h[o[0]] = true
			c[o[2]] = true
			seen_hats[o[0]] = true
			seen_glasses[o[1]] = true
			if blocking.has(o[0]) and o[1] != "none":
				glasses_rule = false
		all_distinct = all_distinct and h.size() == n and not h.has("none")
		colors_distinct = colors_distinct and c.size() == mini(n, _pools["colors"].size())
	ok("%d different hats in each of 1000 rolls from the %d offered" % [n, real.size()], all_distinct)
	ok("over the rolls, every offered hat is worn", real.all(func(x): return seen_hats.has(x)), seen_hats.keys())
	ok("over the rolls, every offered pair of glasses and none", _pools["glasses"].all(func(x): return seen_glasses.has(x)), seen_glasses.keys())
	ok("no glasses under a hat that blocks them", glasses_rule, blocking)
	ok("suit colours differ while they last", colors_distinct)
	rng.seed = 7
	var a: Array = _outfits.roll(8, hats, _pools["glasses"], _pools["colors"], blocking, rng)
	rng.seed = 7
	ok("the same seed rolls the same outfits", a == _outfits.roll(8, hats, _pools["glasses"], _pools["colors"], blocking, rng), a)
	var few: Array = _outfits.roll(5, ["none", "a", "b"], ["none", "g"], ["red", "blue"], ["b"], rng)
	var few_hats: Array = few.map(func(o): return o[0])
	var few_colors: Array = few.map(func(o): return o[2])
	ok("past the hats, none once, then repeats", few_hats.slice(0, 3).has("a") and few_hats.slice(0, 3).has("b") and few_hats.slice(0, 3).has("none") and few_hats.size() == 5, few_hats)
	ok("past the colours, each again before any third time", few_colors.count("red") >= 2 and few_colors.count("blue") >= 2 and few_colors.slice(0, 2).has("red") and few_colors.slice(0, 2).has("blue"), few_colors)
	ok("a blocking hat in the small list goes without glasses", few.all(func(o): return o[0] != "b" or o[1] == "none"), few)

func _check_frame_rows() -> void:
	var times: Array = []
	for i in 99: times.append(10.0)
	times.append(100.0)
	var s: Dictionary = _frame_log_script.stats(times)
	ok("frame stats: 100 frames, avg 10.9, p99 10, max 100, fps 91.7",
		s["frames"] == 100 and is_equal_approx(s["avg_ms"], 10.9) and is_equal_approx(s["p99_ms"], 10.0) and is_equal_approx(s["max_ms"], 100.0) and absf(s["fps"] - 91.743) < 0.01, s)
	times.append(100.0)
	s = _frame_log_script.stats(times)
	ok("frame stats: 2 spikes in 101 frames reach p99", is_equal_approx(s["p99_ms"], 100.0), s)
	ok("frame stats: no frames is all zero", _frame_log_script.stats([])["frames"] == 0)
	var line: String = _frame_log_script.row(["1.00", "local_game", "MinigamePlaying", "", "1", 3, "60.0", "16.67", "16.70", "16.70", "1.00", "0.50", "2.00", "8.00", 10, 20, 30, "1.0", 4, "2.07", "16.60 16.70 16.70"])
	ok("a row has every column, frame times in the last", line.split(",").size() == _frame_log_script.COLUMNS.size() and line.ends_with(",16.60 16.70 16.70"), line)
	ok("a field with a comma is quoted", _frame_log_script.row(["a,b", "c"]) == "\"a,b\",c")
	ok("a load line names the minigame, its humans and its bots", load_line("DuckHunt", 3, 5) == "load: DuckHunt humans=3 bots=5", load_line("DuckHunt", 3, 5))

# A stand-in node plays the local match: its log opens with the header, takes a load line, and closes when it leaves.
func _check_install_log() -> void:
	var match_node := Node.new()
	add_child(match_node)
	_open_install_log(match_node)
	var path: String = _frame_log.path if _frame_log != null else ""
	ok("a local match opens its frame log", path.ends_with("_install.csv"), path)
	if _frame_log != null:
		_frame_log.comment(load_line("GreenPea", 3, 5))
	match_node.queue_free()
	await get_tree().process_frame
	ok("the log closes when the match leaves", _frame_log == null)
	var text: String = FileAccess.get_file_as_string(path) if not path.is_empty() else ""
	ok("the log names the match and the load",
		text.contains("# install: a local match") and text.contains("# load: GreenPea humans=3 bots=5")
		and text.contains("t,scene,state"), text.left(400))
	DirAccess.remove_absolute(path)

# The launch flow end to end, the headless device standing in for the owner's A press.
func _check_launch() -> void:
	_begin_launch()
	if _phase != "menu":
		return
	if _normal_session:
		ok("a normal-session launch runs windowed only (run_playtest.sh launch %s)" % _launch["minigame"], false)
		_finish_launch()
		return
	ok("MP_LAUNCH names a headless device", _launch["headless_join"] >= 0, _launch)
	get_tree().change_scene_to_file(MAIN_MENU)
	ok("main menu, then the custom-game lobby", await _wait(func(): return _scene_is(LOBBY) and GameManager.custom_game and not GameManager.arcade_game, 30.0))
	ok("the lobby starts the local game", await _wait(func(): return _phase == "game", 60.0), _phase)
	var seats: int = int(_start_facts.get("seats", 0))
	var want_bots: int = mini(int(_launch["bots"]), seats - 1)
	ok("the human was named and readied", str(_start_facts.get("human", "")).length() in [1, 2, 3, 4] and _start_facts.get("ready") == true, _start_facts)
	ok("%d bots seated" % want_bots, _start_facts.get("bots") == want_bots, _start_facts)
	var game := get_tree().current_scene
	# The briefing waits for every seat's ready; Offline Bots readies the bots, the owner presses for the human.
	var briefing = game.intermission_manager.screen_briefing if game != null and game.get("intermission_manager") != null else null
	ok("the briefing opens", await _wait(func(): return briefing != null and briefing.active and briefing.ready_button_press_allowed, 60.0))
	if briefing != null and _launch.get("fp", false):
		_fp_briefing(briefing)
	if briefing != null:
		briefing.set_ready_rpc(_launch["headless_join"], true)
	ok("%s loads" % _launch["minigame"], await _wait(func(): return _scene_is(LOCAL_GAME) and game.get("minigame") != null and Globals.current_minigame_identifier == _launch_id, 120.0),
		[Globals.current_minigame_identifier, _launch_id])
	ok("the playlist is that minigame for %d rounds" % LAUNCH_ROUNDS, Globals.session_playlist.size() == 1 and Globals.session_playlist[0].total_rounds == LAUNCH_ROUNDS and not GameManager.custom_shuffled)
	var presences: Array = PlayerManager.player_presences.values()
	var outfits: Array = presences.map(func(p): return p.customization)
	say("presences: %s" % [outfits])
	var hats := {}
	var colors := {}
	for o in outfits:
		hats[o[0]] = true
		colors[o[2]] = true
	ok("%d presences, the human and the bots" % (want_bots + 1), presences.size() == want_bots + 1, presences.size())
	ok("every presence has its own hat", hats.size() == presences.size() and not hats.has("none"), hats.keys())
	ok("every presence has its own suit colour", colors.size() == presences.size(), colors.keys())
	ok("no glasses under a blocking hat", outfits.all(func(o): return o[1] == "none" or not _pools["no_glasses_hats"].has(o[0])), outfits)
	ok("every presence wears its roll, Better Couch Lobby's hook included", presences.all(func(p): return _rolled.get(p.device_id) == p.customization), _rolled)
	await _check_suits_worn(game.get("minigame"), presences)
	var mg_name := minigame_name(_launch_id, Globals.MinigameIdentifier)
	if _launch.get("fp", false):
		await _fingerprint(game.get("minigame"), mg_name, presences.size())
		_fp_score_screen(game)
	if LAYOUT_MINIGAMES.has(mg_name):
		await _check_layout(game.get("minigame"), mg_name, presences.size())
	if mg_name == "ChiselGauntlet":
		_check_dead_lobby(game.get("minigame"), presences.size())
	if mg_name in ["ChiselGauntlet", "KnifeAtTheOffice"]:
		await _check_omni_shadows(game.get("minigame"), mg_name, presences.size())
	if mg_name == "JunkPlatform" and _launch.get("throwtest", false):
		await _measure_debris_throw(game.get("minigame"))
	var dev: int = _launch["headless_join"]
	var seat = presences.filter(func(p): return p.device_id == dev)
	if not seat.is_empty() and seat[0].has_method("mp8_local_status_text"):
		# The fake seat starts disconnected, so a connect is what changes its status: before and after must differ.
		var said := _said.size()
		Input.joy_connection_changed.emit(dev, true)
		for i in 2: await get_tree().process_frame
		var lines_now: Array = _said.slice(said)
		var before: Array = lines_now.filter(func(l): return l.begins_with("pad %d connected" % dev))
		var after: Array = lines_now.filter(func(l): return l.begins_with("pad %d, seat after:" % dev))
		ok("a pad's connect is logged with the seat's status before and after the game handled it",
			before.size() == 1 and before[0].contains("DISCONNECTED") and after.size() == 1 and after[0].contains("A / CROSS to confirm"), lines_now)
		said = _said.size()
		Input.joy_connection_changed.emit(dev, false)
		for i in 2: await get_tree().process_frame
		after = _said.slice(said).filter(func(l): return l.begins_with("pad %d, seat after:" % dev))
		ok("a pad's drop is logged with the seat disconnected after", after.size() == 1 and after[0].contains("DISCONNECTED"), after)
		_check_presences_adopted()
		await _check_reconnect(seat[0], dev)
	else:
		say("NOTE no seat status here (Overtime's mp8_local_status_text is the fork's): the pad-log status checks skipped")
	if _launch_id == Globals.MinigameIdentifier.DuckHunt:
		await _check_hunter_views(game.get("minigame"))
		_check_duck_names(game.get("minigame"))
	if _launch_id in [Globals.MinigameIdentifier.BurnRecycle, Globals.MinigameIdentifier.KnifeAtTheOffice]:
		await _check_tile_views(game.get("minigame"))
	if _launch_id == Globals.MinigameIdentifier.KnifeAtTheOffice:
		await _check_hunt_names(game.get("minigame"), presences.size())
		await _check_live_search(game.get("minigame"), presences.size())
	await get_tree().create_timer(2.5).timeout
	var path: String = _frame_log.path if _frame_log != null else ""
	var lines: Array = Array(FileAccess.get_file_as_string(path).split("\n", false)) if not path.is_empty() else []
	var data: Array = lines.filter(func(l): return not l.begins_with("#"))
	ok("the frame log has rows", data.size() >= 3 and data[0].begins_with("t,scene,state"), [path, data.size()])
	ok("the frame log names the match", lines.any(func(l): return l.begins_with("# match: ")))
	ok("rows from the local game", data.any(func(l): return l.contains(",local_game,")), data.size())
	# Unattended, the match plays on until _drive_auto or the stall check ends the run.
	if int(_launch["auto"]) == 0:
		get_tree().change_scene_to_file(MAIN_MENU)

# 8 Player Support 0.8.0: a local game of 5-8 never shows Chisel Gauntlet's dead lobby, so its camera never draws.
# 1-4 players keep the game's (it draws).
func _check_dead_lobby(mg, n: int) -> void:
	if not is_instance_valid(mg) or not mg.has_method("mp8_show_dead_lobby"):
		say("NOTE ChiselGauntlet: no mp8_show_dead_lobby in this build; the dead lobby check skipped")
		return
	var mode: int = mg.dead_camera.get_viewport().render_target_update_mode
	if n <= 4:
		ok("Chisel Gauntlet at %d: the dead lobby's camera draws, as the game's" % n, mode != SubViewport.UPDATE_DISABLED, mode)
		return
	ok("Chisel Gauntlet: the dead lobby's camera does not draw in a local game", mode == SubViewport.UPDATE_DISABLED, mode)

# 8 Player Support 0.9.0: in a local game Chisel's and Knife's omni lights draw dual-paraboloid shadows,
# except Knife's fog-of-war lights, whose shadow is each player's line of sight. Overtime keeps the cube.
func _check_omni_shadows(mg, mg_name: String, n: int) -> void:
	if _loader.has_mod("overtime") or not _loader.has_mod("mp8_support") or not is_instance_valid(mg):
		say("NOTE %s: not 8 Player Support; the omni shadow check skipped" % mg_name)
		return
	await _wait(func(): return mg.players.size() == n, 60.0)
	await get_tree().process_frame
	var fog: Array = []
	if mg_name == "KnifeAtTheOffice":
		fog = mg.players.values().map(func(p): return p.fog_of_war.fog_of_war_light)
		var want_s: int = 30 if n >= 7 else (45 if n >= 5 else 60)
		var ch = mg.countdown_handler
		ok("Inside Job at %d: the hunt's countdown %d s" % [n, want_s], ch.countdown_time == want_s and ch.time_remaining <= want_s and ch.time_remaining > 0,
			[ch.countdown_time, ch.time_remaining])
	var lights: Array = mg.find_children("*", "OmniLight3D", true, false)
	# 1-4 players keep the game's lights: every omni light cube, every hand glow shadowed.
	if n <= 4:
		var changed: Array = lights.filter(func(l): return l.omni_shadow_mode != OmniLight3D.SHADOW_CUBE)
		ok("%s at %d: every omni light keeps the game's cube shadow" % [mg_name, n], lights.size() > 0 and changed.is_empty(),
			changed.map(func(l): return "%s mode %d" % [mg.get_path_to(l), l.omni_shadow_mode]))
		if mg_name == "KnifeAtTheOffice":
			var glows: Array = []
			for p in mg.players.values():
				glows.append_array(p.flashlight.find_children("*", "OmniLight3D", true, false))
			var dark: Array = glows.filter(func(l): return not l.shadow_enabled)
			ok("KnifeAtTheOffice at %d: every flashlight hand glow keeps its shadow, as the game's" % n, glows.size() == n and dark.is_empty(),
				dark.map(func(l): return mg.get_path_to(l)))
		return
	var wrong: Array = lights.filter(func(l): return l.omni_shadow_mode != (OmniLight3D.SHADOW_CUBE if fog.has(l) else OmniLight3D.SHADOW_DUAL_PARABOLOID))
	ok("%s: %d omni lights dual paraboloid in a local game, %d fog-of-war lights cube" % [mg_name, lights.size() - fog.size(), fog.size()],
		lights.size() > fog.size() and fog.size() == (n if mg_name == "KnifeAtTheOffice" else 0) and wrong.is_empty(),
		wrong.map(func(l): return "%s mode %d" % [mg.get_path_to(l), l.omni_shadow_mode]))
	# Each flashlight's hand glow draws no shadow in split screen; the beam keeps its own.
	if mg_name == "KnifeAtTheOffice":
		var glows: Array = []
		var beams_shadowed := true
		for p in mg.players.values():
			glows.append_array(p.flashlight.find_children("*", "OmniLight3D", true, false))
			beams_shadowed = beams_shadowed and p.flashlight.shadow_enabled
		var lit: Array = glows.filter(func(l): return l.shadow_enabled)
		ok("KnifeAtTheOffice: %d flashlight hand glows without shadow in a local game, every beam still shadowed" % glows.size(),
			glows.size() == n and lit.is_empty() and beams_shadowed,
			{"glows": glows.size(), "shadowed": lit.map(func(l): return mg.get_path_to(l)), "beams_shadowed": beams_shadowed})

# The needle's path on the live round, through the game's own player script: search number guaranteed_search_result
# hands the searcher the item (search_result_rpc, call_remote), and the find starts the hunt. Run after the hunt
# names check, which restores what it changes; the counter is reset in the same frame, so no bot search lands between.
func _check_live_search(mg, n: int) -> void:
	if not is_instance_valid(mg):
		return
	if mg.hunting_phase or not mg.infected_players.is_empty():
		ok("Inside Job at %d: nobody has the item before the live search check" % n, false,
			{"hunting": mg.hunting_phase, "infected": mg.infected_players})
		return
	var nid: int = mg.players.keys()[0]
	var searcher = mg.players[nid]
	var target: int = mg.guaranteed_search_result
	mg.containers_searched = 0
	for i in target:
		mg.request_item_find_rpc(nid)
	var holds: bool = searcher.has_item
	var hunting: bool = await _wait(func(): return is_instance_valid(mg) and mg.hunting_phase, 5.0)
	ok("Inside Job at %d: %d searches hand the first player the item, and the hunt starts" % [n, target],
		holds and hunting, {"has_item": holds, "hunting": hunting})

# 8 Player Support 0.9.0: a local hunt hides every name over a head, the syringe holder's too. Calls the hunt's
# start directly with the first player marked infected, so it runs after the tile checks: the music, the projector
# loop and the uninfected cameras' 3 s zoom start with it.
func _check_hunt_names(mg, n: int) -> void:
	if _loader.has_mod("overtime") or not _loader.has_mod("mp8_support") or not is_instance_valid(mg):
		say("NOTE KnifeAtTheOffice: not 8 Player Support; the hunt names check skipped")
		return
	var players: Array = mg.players.values()
	var holder = players[0]
	var was: bool = holder.is_infected
	holder.is_infected = true
	mg.start_projector_hide_hunt_loop_rpc()
	await get_tree().process_frame
	holder.is_infected = was
	var shown: Array = players.filter(func(p): return p.player_name_label.animation_player.assigned_animation != "hide name")
	# 1-4 players keep the game's hunt: it skips the infected player's name (the game moves it to their layer).
	if n <= 4:
		ok("Inside Job at %d: the hunt hides every name but the infected one's, as the game's" % n,
			shown == [holder], shown.map(func(p): return p.player_presence.network_name))
		return
	ok("Inside Job: the hunt hides all %d names over heads in a local game, the infected one's too" % players.size(),
		shown.is_empty(), shown.map(func(p): return p.player_presence.network_name))
	# The hand glows again once the hunt has started: nothing in the hunt turns a hand glow's shadow back on.
	var lit: Array = []
	for p in players:
		lit.append_array(p.flashlight.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.shadow_enabled))
	ok("Inside Job: the flashlights' hand glows still draw no shadow once the hunt has started", lit.is_empty(),
		lit.map(func(l): return mg.get_path_to(l)))

# Extended's dividers at 5-8 seats: one between every two strips and one outside each end, the walls between the
# game's four escalators cut out of the platform. `strips` is empty at 4 seats, where the game's arena is untouched.
func _check_wrong_way_dividers(mg, strips: Array) -> void:
	var holder: Node = mg.get_node_or_null("MP8V_Dividers")
	var rail = mg.get_node_or_null("escalator pit art11/Plane_003")
	var floor_node = mg.get_node_or_null("escalator pit art11/base platform")
	var tris: int = floor_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if floor_node != null else -1
	var sides: Array = _wrong_way_sides(mg)
	if strips.is_empty():
		ok("Wrong Way at 4: the game's handrails and platform, no dividers",
			holder == null and rail != null and rail.visible and tris == 678, [holder, rail.visible if rail != null else "no Plane_003", tris])
		ok("Wrong Way at 4: the game's own fence and rock", sides[0] == 9 and sides[1] == 0, sides)
		return
	var want: Array = [strips[0] - 1.6]
	for i in strips.size() - 1:
		want.append((strips[i] + strips[i + 1]) * 0.5)
	want.append(strips[-1] + 1.6)
	# The last child is the plate under all of them. A divider is steel, rail, strip, glass and the housing below.
	var dividers: Array = holder.get_children().slice(0, -1) if holder != null else []
	var at: Array = dividers.map(func(d): return snappedf(d.global_position.x, 0.01))
	ok("Wrong Way 8p: 9 dividers between and beside the strips, 5 meshes each",
		at.size() == 9 and range(9).all(func(i): return absf(at[i] - want[i]) < 0.05) and dividers.all(func(d): return d.get_child_count() == 5), at)
	ok("Wrong Way 8p: the old walls are cut out of the platform", tris == 546, tris)
	ok("Wrong Way 8p: the fence and rock moved out, none of it over the outer dividers", sides[0] == 9 and sides[1] == 9 and sides[2] > 13.3, sides)


# The fence and rock meshes: how many there are, how many are not the scene's own (a mesh built at runtime has no
# path), and the nearest any of them comes to the middle beside the lanes.
func _wrong_way_sides(mg) -> Array:
	var count := 0
	var moved := 0
	var nearest := INF
	for node in mg.find_children("*", "MeshInstance3D", true, false):
		var path := String(mg.get_path_to(node)).to_lower()
		if not ("quarry rock1" in path or "fence1" in path):
			continue
		count += 1
		moved += 1 if node.mesh.resource_path == "" else 0
		for k in node.mesh.get_surface_count():
			for v in node.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = node.global_transform * v
				# Up from the strips' path, which climbs from y -1.17 at z -0.96.
				var h: float = w.y + 1.17 + (w.z + 0.96) * 0.5477
				if w.z < -1.0 and w.z > -20.0 and h > -1.0 and h < 5.0 and absf(w.x) > 8.0:
					nearest = minf(nearest, absf(w.x))
	return [count, moved, snappedf(nearest, 0.01)]


# Wrong Way's hand IKs pull the hands onto the handrails: off where the eight-strip build hid them, as shipped
# at 4 seats. The torso lean is kept at both.
func _check_wrong_way_arms(mg, n: int, rails_hidden: bool) -> void:
	ok("Wrong Way: the players are spawned", await _wait(func(): return mg.player_characters.size() == n, 60.0), mg.player_characters.size())
	await get_tree().process_frame
	var hand: float = 0.0 if rails_hidden else 1.0
	var wrong := func(p): return p.ik_left_hand.influence != hand or p.ik_right_hand.influence != hand or p.ik_torso.influence != 1.0
	var off: Array = mg.player_characters.values().filter(wrong)
	var said := func(ps): return ps.map(func(p): return [p.player_presence.network_name, p.ik_left_hand.influence, p.ik_right_hand.influence, p.ik_torso.influence])
	var state: String = "off (no rails)" if rails_hidden else "on (the rails are there)"
	ok("Wrong Way: at %d seats the hand IKs are %s, the torso lean kept" % [n, state], off.is_empty(), said.call(off))
	# Again mid-run: the run blend and the countdown's start come after the spawn.
	ok("Wrong Way: the players start running", await _wait(func(): return mg.player_characters.values().all(func(p): return p.active), 60.0))
	await get_tree().create_timer(1.0).timeout
	off = mg.player_characters.values().filter(wrong)
	ok("Wrong Way: a second into the run the hand IKs are still %s" % state, off.is_empty(), said.call(off))

# Debris Platforms' compactor fade. At 5-8 a slammed press fades while it covers part of a living
# player's deck from the camera, and turns solid 0.5 s after the last of them dies; a press in front
# of nobody stays solid. At 1-4 the game's slam never fades. Which press covers which deck is measured here
# with rays of the test's own, each press lowered to its slam height for two physics frames, its kill off.
const DEBRIS_SLAM_Y := 1.355
const DEBRIS_FADED := 0.7

func _check_debris_fade(mg, n: int) -> void:
	if not await _wait(func(): return is_instance_valid(mg) and mg.junk_handler.active, 120.0):
		ok("Debris Platforms fade: play starts", false)
		return
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(mg):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var held: Array = mg.platforms.filter(func(d): return d.visible and _debris_owner(mg, d) != null)
	if cam == null or held.size() < 3:
		ok("Debris Platforms fade: a camera and three living decks", false, [cam, held.size()])
		return
	held.sort_custom(func(a, b): return a.global_position.distance_to(cam.global_position) < b.global_position.distance_to(cam.global_position))
	if n <= 4:
		# A press that covers a living deck, so only the 1-4 gate can keep it solid.
		var over = null
		for d in held:
			var cv: Dictionary = await _debris_cover(mg, d, cam, held)
			say("Debris Platforms fade: deck %d covers %s" % [mg.platforms.find(d), cv.keys().map(func(e): return "%d (%d of 50)" % [mg.platforms.find(e), cv[e]])])
			if over == null and not cv.is_empty():
				over = d
		if over == null:
			say("Debris Platforms fade: at %d seats no press covers a living deck; the 1-4 row is not run" % n)
			return
		over.collapse_rpc.rpc()
		await get_tree().create_timer(1.6).timeout
		var t: float = _debris_alpha(over.compactor)
		ok("Debris Platforms: at %d seats a slammed press over a living deck stays solid (the game's slam, deck %d)" % [n, mg.platforms.find(over)], t == 0.0, t)
		return
	# What each press would cover once slammed: deck -> {covered deck: points}.
	var cover := {}
	for d in held:
		cover[d] = await _debris_cover(mg, d, cam, held)
	# The press covering the most: a press that only grazes a deck's rim can lose it to the camera's sway.
	var front = null
	var back = null
	var most := 0
	for d in held:
		var pts: int = cover[d].values().reduce(func(a, b): return a + b, 0)
		if pts > most:
			most = pts
			front = d
	for i in range(held.size() - 1, -1, -1):
		var d = held[i]
		if back == null and d != front and cover[d].is_empty() and not (front != null and cover[front].has(d)):
			back = d
	say("Debris Platforms fade: covers %s" % ", ".join(held.map(func(d): return "deck %d over %s" % [mg.platforms.find(d),
		cover[d].keys().map(func(e): return "%d (%d of 50)" % [mg.platforms.find(e), cover[d][e]])])))
	if front == null or back == null:
		ok("Debris Platforms fade: a press over a living deck and one over none", false, [front, back])
		return
	var behind: Array = cover[front].keys()
	front.collapse_rpc.rpc()
	back.collapse_rpc.rpc()
	await get_tree().create_timer(1.6).timeout
	var tf: float = _debris_alpha(front.compactor)
	var tb: float = _debris_alpha(back.compactor)
	ok("Debris Platforms: at %d seats a press over a living player's deck fades (deck %d over %s)" % [n, mg.platforms.find(front),
		behind.map(func(e): return mg.platforms.find(e))], is_equal_approx(tf, DEBRIS_FADED), tf)
	ok("Debris Platforms: at %d seats a press over no living deck stays solid (deck %d)" % [n, mg.platforms.find(back)], tb == 0.0, tb)
	# The players behind it die under their own presses; it stays faded 0.5 s, then turns solid over 0.3 s.
	for e in behind:
		if e.visible:
			e.collapse_rpc.rpc()
	var gone := await _wait(func(): return behind.all(func(e): return _debris_owner(mg, e) == null), 3.0)
	if not gone:
		ok("Debris Platforms fade: the players behind the press die", false)
		return
	await get_tree().create_timer(0.3).timeout
	var t_wait: float = _debris_alpha(front.compactor)
	await get_tree().create_timer(0.9).timeout
	var t_after: float = _debris_alpha(front.compactor)
	ok("Debris Platforms: at %d seats the press stays faded just after the players behind it die" % n, t_wait > 0.6, t_wait)
	ok("Debris Platforms: at %d seats it is solid again 1.2 s after they die" % n, t_after == 0.0, t_after)

# The living player on a deck, or null.
func _debris_owner(mg, d):
	var k: int = mg.platforms.find(d)
	for p in mg.players_node.get_children():
		if p.visuals.visible and p.global_position.y > -50.0 and mg._mp8_nearest_platform(p.global_position) == k:
			return p
	return null

# The highest transparency on a press's drawn meshes.
func _debris_alpha(c: Node) -> float:
	var t := 0.0
	var geo: Array = c.find_children("*", "GeometryInstance3D", true, false)
	geo.append(c)
	for g in geo:
		if not g is GPUParticles3D and g.layers != 0 and g.visible:
			t = maxf(t, g.transparency)
	return t

func _debris_cover(mg, d, cam: Camera3D, held: Array) -> Dictionary:
	var c: Node = d.compactor
	var y0: float = c.visual.position.y
	c.area.monitoring = false
	c.visual.position.y = DEBRIS_SLAM_Y
	await get_tree().physics_frame
	await get_tree().physics_frame
	var bodies: Array = c.find_children("*", "StaticBody3D", true, false)
	var space := cam.get_world_3d().direct_space_state
	var r: float = mg.junk_handler.platform_radius
	var out := {}
	for e in held:
		if e == d:
			continue
		var n := 0
		for h in [0.0, 3.0]:
			var pts: Array = [e.global_position + Vector3(0, h, 0)]
			for k in 16:
				var a := TAU * k / 16.0
				pts.append(e.global_position + Vector3(sin(a) * r, h, cos(a) * r))
				if k % 2 == 0:
					pts.append(e.global_position + Vector3(sin(a) * r * 0.5, h, cos(a) * r * 0.5))
			for to in pts:
				var q := PhysicsRayQueryParameters3D.create(cam.global_position, to)
				var skip: Array[RID] = []
				for i in 8:
					q.exclude = skip
					var hit := space.intersect_ray(q)
					if hit.is_empty():
						break
					if hit.collider in bodies:
						n += 1
						break
					skip.append(hit.rid)
		if n > 0:
			out[e] = n
	c.visual.position.y = y0
	await get_tree().physics_frame
	c.area.monitoring = true
	return out

# Debris Platforms on the couch: at 5-8 seats the decks on the 34 x 18 oval at one height, each compactor
# hung from its deck's lift node, the stock floor collider off; at 4 seats or fewer the octagon stays.
func _check_debris_couch(mg, n: int) -> void:
	if not "_mp8_couch" in mg:
		ok("Debris Platforms: this build has the couch layout (0.13.0 or later)", false)
		return
	if n <= 4:
		ok("Debris Platforms: at %d seats the couch layout is off" % n, mg._mp8_couch == Vector3.ZERO, mg._mp8_couch)
		ok("Debris Platforms: at %d seats the game's 4 decks" % n, mg.platforms.size() == 4, mg.platforms.size())
		return
	# 5-6 seats get six decks on their own oval, 7-8 the eight on 34 x 18.
	var consts: Dictionary = mg.get_script().get_script_constant_map()
	var decks: int = 6 if n <= 6 and consts.has("MP8_SIX_DECKS") else 8
	var oval: Vector3 = consts.get("MP8_COUCH_LAYOUT_SIX", Vector3(34.0, 18.0, 0.0)) if decks == 6 else Vector3(34.0, 18.0, 0.0)
	var off_oval: Array = []
	for p in mg.platforms:
		var g: Vector3 = p.global_position
		if absf(pow(g.x / oval.x, 2.0) + pow(g.z / oval.y, 2.0) - 1.0) > 0.01 or absf(g.y) > 0.01:
			off_oval.append(g)
	var lifts: int = mg.get_node("junk platform compactors").get_children().filter(func(c): return String(c.name).begins_with("MP8CompactorLift")).size()
	var stock_floor = mg.get_node_or_null("junk platform base collider blockout3/StaticBody3D/CollisionShape3D")
	ok("Debris Platforms: at %d seats the %d decks on the %.0f x %.0f couch oval at one height, %d compactors on lifts, the stock floor off" % [n, decks, oval.x, oval.y, decks],
		mg._mp8_couch == oval and mg.platforms.size() == decks and off_oval.is_empty() and lifts == decks and stock_floor != null and stock_floor.disabled,
		[mg._mp8_couch, mg.platforms.size(), off_oval, lifts, stock_floor.disabled if stock_floor != null else "no floor shape"])

# Debris Platforms' see-through presses drawn as the minigame loads, so their shaders compile there and not
# half a second after the first slam. Looked at as each leaves: its children are still on it.
var _warm_presses: Array = []

func _watch_warm_press(holder: Node3D) -> void:
	holder.tree_exiting.connect(func():
		var copies: Array = holder.get_children().filter(func(c): return c is MeshInstance3D and c.mesh != null and c.layers != 0)
		var mg = get_tree().current_scene.get("minigame")
		_warm_presses.append({"mg": mg, "copies": copies.size(), "y": holder.position.y,
			"clear": copies.all(func(c): return is_equal_approx(c.transparency, DEBRIS_FADED)),
			"solid": holder.find_children("*", "CollisionObject3D", true, false).size(),
			"card": is_instance_valid(mg) and mg.minigame_overlay.anim_round_fader.is_playing()}), CONNECT_ONE_SHOT)

func _check_debris_warm(mg, n: int) -> void:
	var seen: Array = _warm_presses.filter(func(w): return w["mg"] == mg)
	if n <= 4:
		ok("Debris Platforms: at %d seats, where the game's slam never fades, no press is drawn ahead" % n, seen.is_empty(), seen.size())
		return
	ok("Debris Platforms: at %d seats each of the %d presses is drawn see-through where it lands, before the round card, and touches nothing" % [n, mg.platforms.size()],
		seen.size() == mg.platforms.size() and seen.all(func(w): return w["copies"] > 0 and w["clear"] and w["solid"] == 0 and not w["card"] and is_equal_approx(w["y"], DEBRIS_SLAM_Y)),
		seen.map(func(w): return [w["copies"], w["clear"], w["solid"], w["card"], w["y"]]))

# Debris Platforms' throw, measured: throw_rpc's impulse (update_interaction's 20 degrees up) at throw_power and
# four multiples. Fired from SKY above the arena, where nothing is in its way (scenery and players stop throws at
# deck height), from the grab position's height over its "deck". Logs where the rock comes down past the capsule's
# top (5), middle (2.5) and the deck, beside a stepped prediction.
const JUNK_CUBE := "res://minigames/junk_platform/components/junk_cube_rigidbody/junk_platform_cube_rigidbody.tscn"
const THROW_MULTS := [1.0, 1.25, 1.5, 1.75, 2.0]
const THROW_LIFT := 20.0
const THROW_SKY := Vector3(0.0, 300.0, 0.0)

func _measure_debris_throw(mg) -> void:
	ok("Debris Platforms throw test: play starts", await _wait(func(): return mg.junk_handler.active, 120.0))
	var thrower = mg.players.values()[0]
	var lift: float = thrower.grab_position.global_position.y - thrower.global_position.y
	var scene: PackedScene = load(JUNK_CUBE)
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var damp: float = float(ProjectSettings.get_setting("physics/3d/default_linear_damp"))
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var deck_y: float = THROW_SKY.y - lift
	say("throw test: grab position %.2f above the player, throw_power %.0f, gravity %.2f, default damp %.3f, %d ticks" % [
		lift, thrower.throw_power, g, damp, Engine.physics_ticks_per_second])
	var dir := Vector3(cos(deg_to_rad(THROW_LIFT)), sin(deg_to_rad(THROW_LIFT)), 0.0)
	for mult in THROW_MULTS:
		var power: float = thrower.throw_power * mult
		var cube: RigidBody3D = scene.instantiate()
		mg.add_child(cube)
		cube.global_position = THROW_SKY
		cube.freeze = false
		cube.linear_velocity = Vector3.ZERO
		cube.angular_velocity = Vector3.ZERO
		cube.apply_central_impulse(dir * power)
		var marks := {5.0: -1.0, 2.5: -1.0, 0.0: -1.0}
		var top := -INF
		var t := 0.0
		while t < 8.0:
			await get_tree().physics_frame
			t += dt
			var h: float = cube.global_position.y - deck_y
			top = maxf(top, h)
			for k in marks:
				if marks[k] < 0.0 and cube.linear_velocity.y < 0.0 and h <= k:
					marks[k] = cube.global_position.x - THROW_SKY.x
			if h <= -2.0:
				break
		cube.queue_free()
		var pred: Dictionary = _predict_throw(lift, power / cube.mass, g * cube.gravity_scale, damp + cube.linear_damp, dt)
		say("throw test: power %.0f (x%.2f), peak %.2f above the deck: down past 5 at %.1f, 2.5 at %.1f, the deck at %.1f; predicted %.1f / %.1f / %.1f" % [
			power, mult, top, marks[5.0], marks[2.5], marks[0.0], pred[5.0], pred[2.5], pred[0.0]])
		ok("Debris Platforms throw test: x%.2f lands within 0.5 of the prediction" % mult,
			marks[0.0] > 0.0 and absf(marks[0.0] - pred[0.0]) <= 0.5, [marks, pred])
		if mg.has_method("_mp8_throw_reach"):
			var game_pred: float = mg._mp8_throw_reach(lift, power / cube.mass, deg_to_rad(THROW_LIFT), g * cube.gravity_scale, damp + cube.linear_damp)
			ok("Debris Platforms throw test: x%.2f, the minigame's aim predicts the landing within 0.5" % mult,
				absf(marks[0.0] - game_pred) <= 0.5, [marks[0.0], game_pred])
			# The aim solves for the target's chest, 2.5 above its deck.
			var chest_pred: float = mg._mp8_throw_reach(lift - 2.5, power / cube.mass, deg_to_rad(THROW_LIFT), g * cube.gravity_scale, damp + cube.linear_damp)
			ok("Debris Platforms throw test: x%.2f, the minigame's aim predicts the chest-height crossing within 0.5" % mult,
				absf(marks[2.5] - chest_pred) <= 0.5, [marks[2.5], chest_pred])

# Godot Physics' rigid body step: gravity, then the damping factor, then the move.
static func _predict_throw(h0: float, speed: float, g: float, damp: float, dt: float) -> Dictionary:
	var v := Vector2(cos(deg_to_rad(THROW_LIFT)), sin(deg_to_rad(THROW_LIFT))) * speed
	var p := Vector2(0.0, h0)
	var out := {5.0: -1.0, 2.5: -1.0, 0.0: -1.0}
	for i in 2000:
		v.y -= g * dt
		v *= maxf(1.0 - damp * dt, 0.0)
		p += v * dt
		for k in out:
			if out[k] < 0.0 and v.y < 0.0 and p.y <= k:
				out[k] = p.x
		if p.y <= -2.0:
			break
	return out

# Aimed throws: on at 5-8 seats, off at 4 (local; online at 5-8 is owed to the two-machine check). Every
# player finds the minigame among its ancestors. A throw from one end of the oval at the other is strengthened
# past stock, below the cap, to reach the target's chest; at 4 seats the same throw keeps stock. Needs play: only
# active players are targets.
func _check_debris_aim(mg, n: int) -> void:
	if not await _wait(func(): return mg.players.size() == n, 60.0):
		ok("Debris Platforms aim: the players are spawned", false, mg.players.size())
		return
	if not "_mp8_aim_on" in mg:
		ok("Debris Platforms: this build has aimed throws (0.20.0 or later)", false)
		return
	ok("Debris Platforms: at %d seats aimed throws are %s" % [n, "on" if n > 4 else "off"], mg._mp8_aim_on == (n > 4))
	ok("Debris Platforms: every player finds the minigame among its ancestors",
		mg.has_method("mp8_aimed_throw_power") and mg.players.values().all(func(p): return mg.is_ancestor_of(p) and "mp8_aim" in p))
	ok("Debris Platforms aim: play starts", await _wait(func(): return mg.junk_handler.active, 120.0))
	var alive: Array = mg.players.values().filter(func(p): return p.active)
	alive.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	if alive.size() < 2:
		ok("Debris Platforms aim: two players alive at the ends", false, alive.size())
		return
	var thrower = alive.front()
	var target = alive.back()
	var from: Vector3 = thrower.grab_position.global_position
	var flat := Vector3(target.global_position.x - from.x, 0.0, target.global_position.z - from.z)
	var dir: Vector3 = flat.normalized() * cos(deg_to_rad(THROW_LIFT)) + Vector3.UP * sin(deg_to_rad(THROW_LIFT))
	var rock: RigidBody3D = (load(JUNK_CUBE) as PackedScene).instantiate()
	var kept = thrower.held_item
	thrower.held_item = rock
	var power: float = mg.mp8_aimed_throw_power(thrower, dir, thrower.throw_power)
	thrower.held_item = kept
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * rock.gravity_scale
	var damp: float = float(ProjectSettings.get_setting("physics/3d/default_linear_damp")) + rock.linear_damp
	var drop: float = from.y - (target.global_position.y + 2.5)
	var reach: float = mg._mp8_throw_reach(drop, power / rock.mass, deg_to_rad(THROW_LIFT), g, damp)
	rock.free()
	var dist: float = Vector2(flat.x, flat.z).length()
	if n <= 4:
		ok("Debris Platforms aim: at %d seats %s at %s, %.1f apart, keeps stock" % [n, thrower.name, target.name, dist],
			power == thrower.throw_power, power)
		return
	ok("Debris Platforms aim: %s at %s, %.1f apart, gets more than stock and less than the cap, reaching their chest" % [thrower.name, target.name, dist],
		power > thrower.throw_power and power < thrower.throw_power * 1.75 and absf(reach - dist) < 0.5, [power, reach, dist])

# The second spider's look: device 2 near black with the hourglass on its body bone, device 1
# neither. On a player's back the hourglass comes with the tint, is scaled to nothing while the back
# visual is hidden (bone 34's pose scale), and leaves with the white tint.
func _check_spider_look(mg, n: int) -> void:
	var consts: Dictionary = mg.get_script().get_script_constant_map()
	if not consts.has("MP8_DEVICE_MARK"):
		ok("Spine Breaker: this build has the second spider's hourglass (0.14.0 or later)", false)
		return
	var devs: Array = mg._mp8_devices
	var marks: Array = devs.map(func(d): return d.skeleton.get_node_or_null("MP8Mark"))
	if n < 6:
		ok("Spine Breaker: at %d seats one device, no hourglass" % n, devs.size() == 1 and marks[0] == null, marks)
		return
	var bodies: Array = []
	for d in devs:
		var mi = d.skeleton.get_children().filter(func(c): return c is MeshInstance3D and c.visible and c.mesh != null).front()
		bodies.append(mi.get_surface_override_material(0) if mi != null else null)
	var tint: Color = consts["MP8_DEVICE_TINT"][1]
	var m2 = marks[1]
	# As on every later round's mp8_ensure_devices_rpc: the body is already tinted, the hourglass keeps its own material.
	var repaint: int = mg._mp8_tint_device(devs[1], tint)
	ok("Spine Breaker: at %d seats device 2 tinted %s with one hourglass on its main body bone, a second tint paints nothing; device 1 untinted, none" % [n, tint],
		bodies[1] is StandardMaterial3D and bodies[1].albedo_color == tint and devs[1].mp8_tint == tint
			and m2 != null and m2.bone_name == "main body" and m2.get_child_count() == 1 and repaint == 0
			and bodies[0] == null and marks[0] == null and devs[0].mp8_tint == Color.WHITE,
		[bodies[1].albedo_color if bodies[1] is StandardMaterial3D else bodies[1], m2, repaint, bodies[0], marks[0]])
	var free_players: Array = mg.players.values().filter(func(p): return not p.has_spine_breaker)
	if free_players.is_empty():
		ok("Spine Breaker: a player without a device to try the back's hourglass on", false)
		return
	var p = free_players[0]
	var d2 = devs[1]
	p.mp8_set_visual_tint(d2.mp8_tint, d2.mp8_tex_key, d2.mp8_make_mark())
	var ba = p._mp8_back_mark
	for i in 3:
		await get_tree().process_frame
	var hidden: float = ba.get_child(0).global_basis.get_scale().length() if ba != null and ba.get_child_count() == 1 else -1.0
	var on_back: bool = ba != null and ba.get_parent() == p.skeleton_attached and ba.bone_name == "main body"
	p.mp8_set_visual_tint(Color.WHITE)
	var left: Array = p.skeleton_attached.get_children().filter(func(c): return String(c.name).begins_with("MP8Mark"))
	ok("Spine Breaker: the hourglass goes on %s's back on bone 34's main body, scaled to nothing while the back is hidden, and leaves with the white tint" % p.name,
		on_back and hidden >= 0.0 and hidden < 0.01 and p._mp8_back_mark == null and left.is_empty(),
		[on_back, hidden, left])

# The minigame built its 8-player layout: seats, markers, rooms, desks and devices counted, for n players (above 4).
# On 8 Player Support (0.2.0 or later) the MP8_PICKED_8P four are machine-party-8p's version; elsewhere all are Overtime's.
# Beside Overtime it refuses to mount though has_mod still reports it, so Overtime is checked first.
func _check_layout(mg, mg_name: String, n: int) -> void:
	if not is_instance_valid(mg):
		ok("%s: the minigame is there to count" % mg_name, false)
		return
	var on_mp8: bool = not _loader.has_mod("overtime") and _loader.has_mod("mp8_support")
	var want_8p: bool = on_mp8 and MP8_PICKED_8P.has(mg_name)
	if n <= 4:
		if mg_name == "SpineBreaker":
			_watch_spider_targets(mg, n)
		if want_8p and mg_name == "EscalatorPit":
			_check_wrong_way_dividers(mg, [])
			await _check_wrong_way_arms(mg, n, false)
		# The fade check collapses decks and kills players, which a drop count must not see.
		if on_mp8 and mg_name == "JunkPlatform" and not _launch.get("dwatch", false):
			_watch_debris_drops(mg, n)
			_check_debris_couch(mg, n)
			_check_debris_warm(mg, n)
			await _check_debris_aim(mg, n)
			await _check_debris_fade(mg, n)
		if want_8p and mg_name == "ForkliftCertified":
			_check_forklift_yard(mg, n)
		if on_mp8 and mg_name == "BurnRecycle":
			_watch_filter_rounds(mg, n)
		if on_mp8 and mg_name == "GreenPea":
			var m: Node = mg.player_spawn_positions
			ok("Table Manners at %d: the game's four seats where the game puts them, the coach's own aims" % n,
				m.get_child_count() == 4 and not mg.coach_handler.coach.mp8_seats_moved, [m.get_child_count(), range(m.get_child_count()).map(func(i): return m.get_child(i).position.z)])
			_check_table_peas(mg, n)
			await _check_table_catches(mg, n)
		if on_mp8 and mg_name == "SmokeBreak":
			await _check_smoke_seats(mg, n)
			await _check_smoke_toss(mg, n)
		if on_mp8 and mg_name == "ManufactureGun":
			await _check_bench_drop(mg)
		say("NOTE %s: %d players play the shipped layout; the layout counts skipped" % [mg_name, n])
		return
	match mg_name:
		"EscalatorPit":
			var xs: Array = mg.stair_handler.paths_parent.get_children().filter(func(c): return c is Path3D).map(func(c): return c.position.x)
			xs.sort()
			var gaps: Array = range(1, xs.size()).map(func(i): return snappedf(xs[i] - xs[i - 1], 0.01))
			if want_8p:
				var rail = mg.get_node_or_null("escalator pit art11/Plane_003")
				ok("Wrong Way 8p: 8 strips about 3.2 apart, 8 spawns, the handrails hidden",
					xs.size() == 8 and gaps.all(func(g): return absf(g - 3.2) < 0.1) and mg.player_spawn_positions.size() == 8 and rail != null and not rail.visible,
					[gaps, mg.player_spawn_positions.size(), rail.visible if rail != null else "no Plane_003"])
				_check_wrong_way_dividers(mg, xs)
				await _check_wrong_way_arms(mg, n, true)
			else:
				ok("Wrong Way: Overtime's 8 lanes in pairs 12.8 apart, the survival belt",
					xs.size() == 8 and is_equal_approx(mg._mp8_step, 12.8) and mg._mp8_survival, [gaps, mg._mp8_step, mg._mp8_survival])
		"ForkliftCertified":
			ok("Forklift: the players are seated", await _wait(func(): return not mg._mp8_area_members.is_empty(), 60.0))
			var sizes: Array = mg._mp8_area_members.map(func(m): return m.size())
			var bays: int = mg.delivery_area_parent.get_child_count()
			if want_8p:
				ok("Forklift 8p: 8 bays, one player in each of %d" % n,
					bays == 8 and mg.delivery_areas.size() == 8 and sizes.count(1) == n and sizes.count(0) == 8 - n, [bays, mg.delivery_areas.size(), sizes])
				ok("Forklift 8p: crates in the centre cell, 10 at most", mg.crate_manager.mp8_spawn_region.has_area() and mg.crate_manager.mp8_crate_cap == 10,
					[mg.crate_manager.mp8_spawn_region, mg.crate_manager.mp8_crate_cap])
				_check_forklift_yard(mg, n)
			else:
				ok("Forklift: Overtime's 4 bays, teams of up to 2", bays == 4 and sizes.reduce(func(a, b): return a + b, 0) == n and sizes.max() == 2, [bays, sizes])
		"SpineBreaker":
			ok("Spine Breaker: the players are spawned", await _wait(func(): return mg.players.size() == n, 60.0), mg.players.size())
			var devices: int = mg._mp8_devices.size()
			ok("Spine Breaker: Overtime's %d devices at %d players" % [2 if n >= 6 else 1, n], devices == (2 if n >= 6 else 1), devices)
			_watch_spider_targets(mg, n)
			if on_mp8:
				await _check_spider_look(mg, n)
		"JunkPlatform":
			var added: int = mg.player_spawn_position_node.get_children().filter(func(m): return String(m.name).ends_with("_MP8V")).size()
			ok("Debris Platforms: the players are spawned", await _wait(func(): return mg.players.size() == n, 60.0), mg.players.size())
			var decks := {}
			var off_deck: Array = []
			for p in mg.players.values():
				var k: int = mg._mp8_nearest_platform(p.global_position)
				decks[k] = int(decks.get(k, 0)) + 1
				var d: Vector3 = p.global_position - mg.platforms[k].global_position
				if Vector2(d.x, d.z).length() > 3.0:
					off_deck.append([String(p.name), p.global_position])
			# 5-6 seats get six decks (1.1.1 on), 7-8 eight; one spawn marker per deck.
			var six: bool = mg.get_script().get_script_constant_map().has("MP8_SIX_DECKS")
			var want: int = 6 if n <= 6 and six else 8
			var markers: int = mg.player_spawn_position_node.get_child_count()
			ok("Debris Platforms: %d decks and %d spawn markers at %d seats, every player starting over its own deck" % [want, want, n],
				mg.platforms.size() == want and markers == want and added == 0 and decks.size() == n and decks.values().max() == 1 and off_deck.is_empty(),
				[mg.platforms.size(), markers, added, decks, off_deck])
			if on_mp8 and not _launch.get("dwatch", false):
				_watch_debris_drops(mg, n)
				_check_debris_couch(mg, n)
				_check_debris_warm(mg, n)
				await _check_debris_aim(mg, n)
				await _check_debris_fade(mg, n)
		"BurnRecycle":
			ok("The Filter: the players are spawned", await _wait(func(): return mg.players.size() == n, 60.0), mg.players.size())
			var in_b: int = mg.players.values().filter(func(p): return p.global_position.z > 100.0).size()
			ok("The Filter: Overtime's one ring of %d stations" % mg.mp8_seats, mg.mp8_seats == 8 and in_b == 0 and mg.get_node_or_null("RoomB_MP8V") == null,
				[mg.mp8_seats, in_b])
			if on_mp8:
				_watch_filter_rounds(mg, n)
				_check_filter_stations(mg, n)
		"DuckHunt":
			ok("Duck Hunt: the hunters are spawned", await _wait(func(): return not mg.hunter_players.is_empty(), 60.0))
			var hunters: int = mg.hunter_players.size()
			var ducks: int = mg.duck_players.size()
			ok("Duck Hunt: Overtime's %d hunters" % (2 if n >= 6 else 1), hunters == (2 if n >= 6 else 1) and ducks == n - hunters, [hunters, ducks])
			if on_mp8:
				await _check_duck_spawns(mg, n)
		"ManufactureGun":
			ok("Firearm Factory: desks and items are out", await _wait(func(): return mg.workstations.size() == n and mg.items.size() > 0, 60.0), [mg.workstations.size(), mg.items.size()])
			var desks: Node = mg.get_node("WorkstationSpawns")
			var gun = mg.player_characters.values()[0] if not mg.player_characters.is_empty() else null
			if want_8p:
				ok("Firearm Factory 8p: 2 of each ingredient (52)", mg.items.size() == 52, mg.items.size())
				await _check_bench_layout(mg, n)
				ok("Firearm Factory 8p: the vanilla gun (3.0 s, full size)", gun != null and is_equal_approx(gun.shoot_cooldown, 3.0) and is_equal_approx(gun.gun_shot_area.scale.x, 1.0),
					[gun.shoot_cooldown if gun != null else null])
			else:
				ok("Firearm Factory: Overtime's ring and its weakened gun at %d" % n,
					desks.get_node_or_null("Marker3D5_MP8V") == null and gun != null and gun.shoot_cooldown > 3.0,
					[desks.get_child_count(), mg.items.size(), gun.shoot_cooldown if gun != null else null])
			if on_mp8:
				await _check_bench_drop(mg)
		"ChiselGauntlet":
			ok("Chisel Gauntlet: the players are spawned", await _wait(func(): return mg.players.size() == n, 60.0), mg.players.size())
			var art: Node = mg.get_node("chisel gauntlet art2")
			var barrels: bool = art.get_node("walls/barrel_001").visible and art.get_node("walls/barrel_002").visible
			var holes: bool = art.has_node("control panel hole mesh_MP8V") and art.has_node("control panel hole wires_MP8V")
			ok("Chisel Gauntlet: Overtime's sweep over the %d seats, its own markers and dressing" % n,
				mg.shotgun_check_order.size() == n and not mg.spectate_position_parent.has_node("Marker3D_MP8V") and not holes and barrels,
				[mg.shotgun_check_order, holes, barrels])
		"GreenPea":
			var markers: Node = mg.player_spawn_positions
			var walls: Node = mg.get_node("pea dinner scene4/walls")
			var chairs := func() -> Array: return walls.get_children().filter(func(c): return String(c.name).begins_with("chair player") and c.visible)
			ok("Table Manners: the players are spawned", await _wait(func(): return mg.player_characters.size() == n, 60.0), mg.player_characters.size())
			ok("Table Manners: Overtime's seats and chairs, the camera as shipped",
				not markers.has_node("Marker3D_MOD5_MP8V") and chairs.call().size() == 4 and not is_equal_approx(mg.camera.fov, 50.0),
				[markers.get_child_count(), chairs.call().size(), mg.camera.fov])
			ok("Table Manners: the coach has a shot and a blood set for all 8 seats",
				mg.coach_handler.coach.mp8_anim_by_seat.size() == 8 and mg.coach_handler.coach.decals_by_seat_index.size() == 8,
				[mg.coach_handler.coach.mp8_anim_by_seat, mg.coach_handler.coach.decals_by_seat_index.size()])
			if on_mp8:
				_check_table_rows(mg, n)
				_check_table_peas(mg, n)
				await _check_table_catches(mg, n)
		"KnifeAtTheOffice":
			ok("Inside Job: the players are spawned", await _wait(func(): return mg.players.size() == n, 60.0), mg.players.size())
			var spawns: Node = mg.player_spawn_positions_node
			var added: int = spawns.get_children().filter(func(m): return String(m.name).ends_with("_MP8V")).size()
			if want_8p:
				ok("Inside Job 8p rules: the search target stops 2 short of the reachable count, and never below 1",
					mg._mp8v_clamp_target(46, 34) == 32 and mg._mp8v_clamp_target(20, 34) == 20 and mg._mp8v_clamp_target(5, 2) == 1)
				ok("Inside Job 8p: 8 markers (4 added)", spawns.get_child_count() == 8 and added == 4, [spawns.get_child_count(), added])
				await _check_inside_job_spawns(mg, spawns)
				ok("Inside Job 8p: the find comes at most 2 before the last reachable container",
					mg.guaranteed_search_result >= 1 and mg.guaranteed_search_result <= mg.searchables.size() - 2, [mg.guaranteed_search_result, mg.searchables.size()])
			else:
				ok("Inside Job: Overtime's spawns, 2 syringes, survivor +2", added == 0 and mg.mp8_syringes_needed == 2 and mg.mp8_survivor_bonus == 2,
					[added, mg.mp8_syringes_needed, mg.mp8_survivor_bonus])
		"SmokeBreak":
			var trolley = mg._mp8_find_trolley()
			ok("Smoke Break: Overtime's %d seats" % n, mg.player_spawn_positions.size() == n
				and trolley != null and trolley.rot_by_seat_index_array.size() == n, [mg.player_spawn_positions.size()])
			if on_mp8:
				await _check_smoke_seats(mg, n)
				await _check_smoke_toss(mg, n)

# Above 4 players: 8's seats at every count (gaps along the bench from the seats' own positions), every
# player in its seat and sitting on something, and every name tag at 80% of the label scene's size. At 4: full size.
const SMOKE_BENCH_ORDER := [4, 2, 6, 1, 0, 5, 7, 3]
const SMOKE_SKELETON := "Visuals/main character2/Armature/Skeleton3D"
const SMOKE_HOVER := 0.1
const NAME_LABEL_SCENE := "res://minigames/shared/components/player_name_label/player_name_label.tscn"
func _check_smoke_seats(mg, n: int) -> void:
	if not await _wait(func(): return mg.active_players.size() == n, 60.0):
		ok("Smoke Break: the players are seated, to check seats and tags", false, mg.active_players.size())
		return
	var label: Node = (load(NAME_LABEL_SCENE) as PackedScene).instantiate()
	var base: float = label.pixel_size
	label.free()
	var want: float = base * (0.8 if n > 4 else 1.0)
	var sizes: Array = mg.active_players.map(func(p): return snappedf(p.player_name_label.pixel_size, 0.0001))
	ok("Smoke Break at %d: every name tag at %d%% of the label's %.3f" % [n, 80 if n > 4 else 100, base],
		sizes.all(func(v): return absf(v - want) < 0.0001), sizes)
	if n <= 4:
		return
	var at: Array = mg.player_spawn_positions.map(func(m): return Vector2(m.global_position.x, m.global_position.z))
	# Each seat's place in 8's layout, by position; its order along the bench follows from that.
	var eight: Array = mg.MP8_SEATS_BAKED[8].map(func(r): return r[0])
	var in_eight: Array = at.map(func(a): return eight.find(eight.reduce(func(b, e): return e if (e as Vector2).distance_to(a) < (b as Vector2).distance_to(a) else b, eight[0])))
	var far: Array = range(n).filter(func(i): return (at[i] as Vector2).distance_to(eight[in_eight[i]]) > 0.02)
	ok("Smoke Break at %d: every seat one of 8's, none twice" % n, far.is_empty() and in_eight.duplicate().filter(func(e): return in_eight.count(e) > 1).is_empty(), in_eight)
	var order: Array = range(n)
	order.sort_custom(func(a, b): return SMOKE_BENCH_ORDER.find(in_eight[a]) < SMOKE_BENCH_ORDER.find(in_eight[b]))
	var gaps := []
	for k in order.size() - 1:
		gaps.append(snappedf((at[order[k]] as Vector2).distance_to(at[order[k + 1]]), 0.01))
	ok("Smoke Break at %d: neighbours along the bench at least 1.2 m apart" % n, gaps.min() >= 1.2, gaps)
	var off := []
	for i in n:
		var p = mg.active_players[i]
		var d: float = p.global_position.distance_to(mg.player_spawn_positions[p.active_player_seat_index].global_position)
		if d > 0.05:
			off.append([i, p.active_player_seat_index, snappedf(d, 0.01)])
	ok("Smoke Break at %d: every player in its seat" % n, off.is_empty(), off)
	var crates: Array = mg._mp8_crates.keys()
	crates.sort()
	var want_crates: Array = [3, 4, 5] if n == 8 else [3, 4]
	ok("Smoke Break at %d: crates under indexes %s only" % [n, want_crates], crates == want_crates, crates)
	ok("Smoke Break at %d: the crate seats 3 and 4 at the bench's two ends" % n, [order[0], order[-1]].all(func(i): return i in [3, 4]), order)
	# Sat down: a ray straight down from each player's hips meets the bench, the corner seat or a crate.
	await _wait(func(): return false, 3.0)
	var air := []
	for p in mg.active_players:
		var drop: float = _smoke_drop_under(mg, _smoke_hips(p))
		if drop > SMOKE_HOVER:
			air.append([p.active_player_seat_index, snappedf(drop, 0.01)])
	ok("Smoke Break at %d: every seated player rests on something (scenery within %.1f m under the hips)" % [n, SMOKE_HOVER], air.is_empty(), air)
	# Centred on the crate: its box's middle under the hips of the player in its seat.
	var off_crate := []
	for p in mg.active_players:
		var cr = mg._mp8_crates.get(p.active_player_seat_index)
		if cr == null or not is_instance_valid(cr):
			continue
		var c: Vector3 = _smoke_box(cr).get_center()
		var hips: Vector3 = _smoke_hips(p)
		var d: float = Vector2(c.x - hips.x, c.z - hips.z).length()
		if d > 0.1:
			off_crate.append([p.active_player_seat_index, snappedf(d, 0.01)])
	ok("Smoke Break at %d: every crate's middle within 0.1 m of its player's hips" % n, off_crate.is_empty(), off_crate)

func _smoke_box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		if x is MeshInstance3D and (x as MeshInstance3D).mesh != null:
			var b: AABB = (x as MeshInstance3D).global_transform * (x as MeshInstance3D).get_aabb()
			out = b if first else out.merge(b)
			first = false
		stack.append_array(x.get_children())
	return out

func _smoke_hips(p: Node) -> Vector3:
	var sk: Skeleton3D = p.get_node_or_null(SMOKE_SKELETON)
	if sk != null:
		for b in sk.get_bone_count():
			var bn := sk.get_bone_name(b).to_lower()
			if bn.contains("hips") or bn.contains("pelvis"):
				return sk.global_transform * sk.get_bone_global_pose(b).origin
	return p.global_position + Vector3.UP * 0.6

# The drop from a point to the first visible scenery triangle straight below it, players skipped (the bench may
# have no collider, so its own triangles); INF over nothing.
func _smoke_drop_under(mg: Node, hips: Vector3) -> float:
	var best := INF
	var stack: Array = [mg]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd.get("active_player_seat_index") != null:
			continue
		stack.append_array(nd.get_children())
		if not (nd is MeshInstance3D) or (nd as MeshInstance3D).mesh == null or not (nd as MeshInstance3D).is_visible_in_tree():
			continue
		var mi: MeshInstance3D = nd
		var box: AABB = mi.global_transform * mi.get_aabb()
		if hips.x < box.position.x or hips.x > box.end.x or hips.z < box.position.z or hips.z > box.end.z or box.position.y > hips.y:
			continue
		var f: PackedVector3Array = mi.mesh.get_faces()
		var xf: Transform3D = mi.global_transform
		for k in range(0, f.size(), 3):
			var hit = Geometry3D.ray_intersects_triangle(hips + Vector3.UP * 0.05, Vector3.DOWN, xf * f[k], xf * f[k + 1], xf * f[k + 2])
			if hit != null:
				best = minf(best, hips.y - (hit as Vector3).y)
	return best

# Every duck starts on one of the game's 3 spawns (x -5, 0, 5 on the row at z 104) or straight behind
# one, away from the hunter, at 1.6 or 3.2 m, with no two in the same spot; the first extra behind the middle.
const DUCK_GAME_XS := [-5.0, 0.0, 5.0]
const DUCK_ROW_Z := 104.0
const DUCK_BACK_DEPTHS := [0.0, 1.6, 3.2]
func _check_duck_spawns(mg, n: int) -> void:
	var want: int = n - mg.hunter_players.size()
	if not await _wait(func(): return mg.duck_players.size() == want, 30.0):
		ok("Duck Hunt at %d: the ducks are spawned, to check their spots" % n, false, mg.duck_players.size())
		return
	await _wait(func(): return false, 0.5)
	var spots := []
	var stray := []
	for d in mg.duck_players.values():
		var p: Vector3 = d.global_position
		var gx: float = DUCK_GAME_XS.reduce(func(a, x): return x if absf(p.x - x) < absf(p.x - a) else a, DUCK_GAME_XS[0])
		var dz: float = p.z - DUCK_ROW_Z
		var depth: float = DUCK_BACK_DEPTHS.reduce(func(a, z): return z if absf(dz - z) < absf(dz - a) else a, 0.0)
		if absf(p.x - gx) > 0.1 or absf(dz - depth) > 0.1:
			stray.append(Vector2(p.x, p.z).snapped(Vector2.ONE * 0.01))
		else:
			spots.append([gx, depth])
	ok("Duck Hunt at %d: every duck on a game spawn or straight behind one" % n, stray.is_empty(), stray)
	var unique := {}
	for s in spots:
		unique[str(s)] = true
	ok("Duck Hunt at %d: no two ducks on one spot" % n, unique.size() == spots.size(), spots)
	if want > 3:
		ok("Duck Hunt at %d: the game's 3 spawns all used, the first extra behind the middle one" % n,
			[-5.0, 0.0, 5.0].all(func(x): return spots.has([x, 0.0])) and spots.has([0.0, 3.2]), spots)

# Where the game seats its 4 players in Smoke Break, [x, z], and where it puts each seat's blood decal set
# (the set's own node; its decals are children); at 4 the check confirms both.
const SMOKE_GAME4 := [[2.88, 2.20], [1.55, 3.42], [-0.63, 3.55], [2.87, 0.19]]
const SMOKE_GAME_BLOOD := [Vector3(-0.26, 1.98, 0.72), Vector3(-0.26, 1.98, 0.72), Vector3(-0.26, 1.98, 0.72), Vector3(-0.26, 1.98, 0.72)]

# Every seat's finish plays a toss look and its death a death animation: at 4 the game's by seat index, at 5-8
# those of the game's seat nearest it (worked out here from SMOKE_GAME4, not from the code's own pick). Its
# blood decal set keeps that game seat's offset from its seat, and the fan's blood goes with game seats 1 and 2.
func _check_smoke_toss(mg, n: int) -> void:
	if not await _wait(func(): return mg.active_players.size() == n, 60.0):
		ok("Smoke Break: the players are seated, to finish their cigarettes", false, mg.active_players.size())
		return
	const LOOKS := ["finish_look_left", "finish_look_right", "finish_look_right", "finish_look_left"]
	const DEATHS := ["death_window", "death_fan", "death_fan", "death_window"]
	var near := []
	for i in n:
		var sp: Vector3 = mg.player_spawn_positions[i].global_position
		var best := 0
		for k in 4:
			if Vector2(sp.x - SMOKE_GAME4[k][0], sp.z - SMOKE_GAME4[k][1]).length() < Vector2(sp.x - SMOKE_GAME4[best][0], sp.z - SMOKE_GAME4[best][1]).length():
				best = k
		near.append(i if n <= 4 else best)
	if n == 4:
		var moved := []
		for k in 4:
			var sp: Vector3 = mg.player_spawn_positions[k].global_position
			if Vector2(sp.x - SMOKE_GAME4[k][0], sp.z - SMOKE_GAME4[k][1]).length() > 0.02:
				moved.append([k, sp])
		ok("Smoke Break at 4: the game's seats where the game puts them", moved.is_empty(), moved)
	var got := []
	var wrong := []
	for i in n:
		var p = mg.active_players[i]
		var si: int = p.active_player_seat_index
		p.anim_handler.cigarette_finished(si)
		var look: String = p.anim_handler.anim_player.current_animation
		p.anim_handler.get_eliminated()
		var death: String = p.anim_handler.anim_player.current_animation
		got.append("%d:%s/%s" % [si + 1, look, death])
		if look != LOOKS[near[si]] or death != DEATHS[near[si]]:
			wrong.append("%d wants %s/%s" % [si + 1, LOOKS[near[si]], DEATHS[near[si]]])
	ok("Smoke Break at %d: every seat's finish and death are those of %s" % [n, "its game seat" if n <= 4 else "the game's seat nearest it"],
		wrong.is_empty(), [got, wrong])
	var trolley = mg._mp8_find_trolley()
	if trolley == null or trolley.get("blood_decals_by_seat_index_array") == null:
		ok("Smoke Break at %d: the trolley and its blood decal sets are found" % n, false)
		return
	var sets: Array = trolley.get("blood_decals_by_seat_index_array")
	var fan := []
	for i in n:
		if near[i] in [1, 2]:
			fan.append(i)
	var fans = trolley.get("_mp8_fan_seats")
	ok("Smoke Break at %d: the fan's blood goes with the seats nearest the game's seats 2 and 3" % n,
		n <= 4 or (fans != null and Array(fans) == fan), [fans, fan])
	var bad := []
	for i in n:
		var st = sets[i] if i < sets.size() else null
		if st == null or not is_instance_valid(st):
			bad.append([i, "no set"])
			continue
		var sp: Vector3 = mg.player_spawn_positions[i].global_position
		var k: int = near[i]
		var want: Vector3 = SMOKE_GAME_BLOOD[k] + Vector3(sp.x - SMOKE_GAME4[k][0], 0.0, sp.z - SMOKE_GAME4[k][1])
		var at: Vector3 = (st as Node3D).global_position
		if at.distance_to(want) > 0.03:
			bad.append([i, at, want])
	ok("Smoke Break at %d: every seat's blood decal set is %s, moved by the seat's offset from it" % [n, "the game's own" if n <= 4 else "the nearest game seat's"],
		bad.is_empty(), bad)

# The bench layout at 5-8, as picked from in-game renders: [x, z, yaw] in seat order, the 6 layout for
# 5-6 players and the 8 layout for 7-8, the unused far-right corner keeping one empty desk. The room loses three
# props and their collision, the right wall's pipe run goes up over the lamps, and the recipe hologram stays down.
const FF_BENCHES_6 := [[-8.00, -7.50, 0.0], [-8.00, 7.50, 0.0], [1.75, -10.70, 90.0], [1.75, 10.70, 90.0], [11.75, -8.00, 0.0], [11.75, 8.00, 0.0]]
const FF_BENCHES_8 := [[-7.75, -7.75, 0.0], [-7.75, 7.75, 0.0], [-1.50, -10.70, 90.0], [-1.50, 10.70, 90.0], [5.50, -10.70, 90.0], [5.50, 10.70, 90.0], [11.75, -8.00, 0.0], [11.75, 8.00, 0.0]]
const FF_GONE := ["manufacture gun artwork pass2/desk left", "manufacture gun artwork pass2/desk trolley", "manufacture gun artwork pass2/pallet"]
const FF_GONE_SHAPES := ["Colliders/StaticBody3D/CollisionShape3D2", "Colliders/StaticBody3D/CollisionShape3D4", "Colliders/StaticBody3D2/CollisionShape3D", "Colliders/StaticBody3D2/CollisionShape3D3"]
const FF_LAMP_Y := -6.01142   # the workstation scene's lamp, under its lamp parent
const FF_PIPES := ["manufacture gun artwork pass2/pipe wall", "manufacture gun artwork pass2/pipe wall mount", "manufacture gun artwork pass2/pipe wall mount_001", "manufacture gun artwork pass2/pipe wall mount_002"]

func _check_bench_layout(mg, n: int) -> void:
	var lay: Array = FF_BENCHES_6 if n <= 6 else FF_BENCHES_8
	await get_tree().physics_frame
	await get_tree().process_frame
	var off := []
	for i in mg.workstations.size():
		var w: Node3D = mg.workstations[i]
		var e: Array = lay[i]
		if Vector2(w.global_position.x - e[0], w.global_position.z - e[1]).length() > 0.05 or absf(absf(w.rotation_degrees.y) - absf(e[2])) > 1.0:
			off.append("%d at %s yaw %.0f" % [i + 1, w.global_position, w.rotation_degrees.y])
	ok("Firearm Factory 8p: %d benches at the picked %d layout's spots" % [n, lay.size()], mg.workstations.size() == n and off.is_empty(), off)
	var empties: Array = mg.empty_desk_array.filter(func(d): return d != null and is_instance_valid(d) and not d.is_queued_for_deletion())
	var want_empty: bool = n < lay.size()
	var corner_ok: bool = not want_empty or (empties.size() == 1 and Vector2(empties[0].global_position.x - 11.75, empties[0].global_position.z - 8.0).length() < 0.05)
	ok("Firearm Factory 8p: %s" % ("one empty desk, in the far-right corner" if want_empty else "no empty desk"),
		empties.size() == (1 if want_empty else 0) and corner_ok, empties.map(func(d): return d.global_position))
	var props_left: Array = FF_GONE.filter(func(p): return mg.get_node(p).visible)
	var shapes_left: Array = FF_GONE_SHAPES.filter(func(p): return not mg.get_node(p).disabled)
	ok("Firearm Factory 8p: the two side desks and the pallet are gone, with their collision", props_left.is_empty() and shapes_left.is_empty(), [props_left, shapes_left])
	var lamps := []
	for w in mg.workstations:
		var lamp: Node3D = w.get_node("workstation lamp parent/workstation lamp")
		if absf(lamp.position.y - FF_LAMP_Y) > 0.01:
			lamps.append([w.global_position, lamp.position.y])
	ok("Firearm Factory 8p: every bench's lamp at the game's height", lamps.is_empty(), lamps)
	# The shade mesh's AABB runs up its cord, so only its bottom is read; its node sits at the shade's top.
	var clash := []
	for w in mg.workstations:
		var shade: MeshInstance3D = w.get_node("workstation lamp parent/workstation lamp/workstation_lamp")
		var sb: AABB = shade.global_transform * shade.get_aabb()
		var holo_top := -INF
		for m in w.get_node("local_recipe_item_preview").get_children():
			if m is MeshInstance3D:
				holo_top = maxf(holo_top, (m.global_transform * m.get_aabb()).end.y)
		if holo_top == -INF:
			clash.append([w.global_position, "no hologram mesh"])
		elif sb.position.y <= holo_top:
			clash.append([w.global_position, "hologram", snappedf(sb.position.y, 0.01), snappedf(holo_top, 0.01)])
		var shade_xz := Rect2(sb.position.x, sb.position.z, sb.size.x, sb.size.z)
		for path in FF_PIPES:
			var pipe: MeshInstance3D = mg.get_node(path)
			var pb: AABB = pipe.global_transform * pipe.get_aabb()
			if Rect2(pb.position.x, pb.position.z, pb.size.x, pb.size.z).intersects(shade_xz) and pb.position.y <= shade.global_position.y:
				clash.append([w.global_position, path.get_file(), snappedf(pb.position.y, 0.01), snappedf(shade.global_position.y, 0.01)])
	ok("Firearm Factory 8p: every lamp's shade clears its recipe hologram below and the wall's pipes above", clash.is_empty(), clash)
	var holo: Node3D = mg.item_sequence_preview_node_parent.get_parent()
	ok("Firearm Factory 8p: the recipe hologram at the game's height", is_zero_approx(holo.position.y), holo.position.y)
	var spots := {"part_010": [[0.72, -8.75], [0.72, -8.75]], "part_013": [[5.46, 10.53], [4.46, 8.78]], "part_014": [[2.98, 8.77], [2.98, 8.77]]}
	var parts := []
	for part in spots:
		var m: Node3D = mg.get_node("ItemSpawner/ItemSpawns/" + part)
		var at: Array = spots[part][0 if n <= 6 else 1]
		if not is_zero_approx(m.global_position.y) or Vector2(m.global_position.x - at[0], m.global_position.z - at[1]).length() > 0.05:
			parts.append([part, m.global_position])
	ok("Firearm Factory 8p: the desk tops' three part spots are on the floor in front of the side benches", parts.is_empty(), parts)
	var spawns: Array = mg.get_node("SpawnPositions").get_children()
	var far := []
	for i in n:
		var d: float = Vector2(spawns[i].global_position.x - lay[i][0], spawns[i].global_position.z - lay[i][1]).length()
		if absf(d - 3.5) > 0.05:
			far.append([i + 1, snappedf(d, 0.01)])
	ok("Firearm Factory 8p: every spawn 3.5 m from its own bench", spawns.size() >= n and far.is_empty(), far)
	# A spawn faces its own bench along -Z, as the game's own spawn markers face theirs.
	var turned := []
	for i in n:
		var ahead: Vector3 = -spawns[i].global_basis.z
		var to_bench := Vector2(lay[i][0] - spawns[i].global_position.x, lay[i][1] - spawns[i].global_position.z)
		var angle: float = rad_to_deg(absf(Vector2(ahead.x, ahead.z).angle_to(to_bench)))
		if angle > 5.0:
			turned.append([i + 1, snappedf(angle, 0.1)])
	ok("Firearm Factory 8p: every spawn faces its own bench", turned.is_empty(), turned)
	var nearest := []
	for w in mg.workstations:
		var d := INF
		for o in mg.workstations:
			if o != w:
				d = minf(d, Vector2(w.global_position.x - o.global_position.x, w.global_position.z - o.global_position.z).length())
		nearest.append(d)
	var want_gap: float = 10.2 if n <= 6 else 6.8
	ok("Firearm Factory 8p: no bench nearer than %.1f m to another" % want_gap, nearest.min() >= want_gap, nearest.map(func(d): return snappedf(d, 0.01)))
	# The start-of-game stuck check runs two physics frames after the spawns; nobody moves before play starts.
	await get_tree().create_timer(0.5).timeout
	var moved := []
	for i in mg.workstations.size():
		var nid: int = mg.workstations[i].player_presence.network_id
		var pc: Node3D = mg.player_characters.get(nid)
		if pc != null and Vector2(pc.global_position.x - spawns[i].global_position.x, pc.global_position.z - spawns[i].global_position.z).length() > 0.3:
			moved.append([i + 1, pc.global_position])
	ok("Firearm Factory 8p: every player starts on their own spawn (the stuck check moves nobody)", moved.is_empty(), moved)

# The drop's ray (Dropcast: 2.5 up, straight down, mask 3) over another player's bench meets that bench's
# body and the drop is refused; over your own bench and beside the other one it isn't.
func _check_bench_drop(mg) -> void:
	if not await _wait(func(): return mg.workstations.size() >= 2 and mg.workstations.all(func(w): return w.player_presence != null), 60.0):
		ok("Firearm Factory: two owned benches to drop on", false, mg.workstations.size())
		return
	var P: GDScript = load("res://minigames/manufacture_gun/components/player/scripts/manufacture_gun_player.gd")
	var mine: Node3D = mg.workstations[0]
	var theirs: Node3D = mg.workstations[1]
	var me: int = mine.player_presence.network_id
	await get_tree().physics_frame
	var space := mine.get_world_3d().direct_space_state
	var on_theirs = _down_hit(space, theirs.global_transform * Vector3(0, 2.5, 0))
	var on_mine = _down_hit(space, mine.global_transform * Vector3(0, 2.5, 0))
	var beside = _down_hit(space, theirs.global_transform * Vector3(2.5, 2.5, 0))
	ok("Firearm Factory: over another player's bench the ray meets it, and the drop is refused",
		on_theirs != null and on_theirs.get_parent() == theirs and P.mp8_lands_on_other_bench(on_theirs, me), on_theirs)
	ok("Firearm Factory: over your own bench the drop isn't refused", on_mine != null and not P.mp8_lands_on_other_bench(on_mine, me), on_mine)
	ok("Firearm Factory: beside another player's bench the floor takes the part", beside != null and not P.mp8_lands_on_other_bench(beside, me), beside)

func _down_hit(space: PhysicsDirectSpaceState3D, from: Vector3):
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -10, 0), 3))
	return hit.get("collider")

# Table Manners' catches on forced glances once the round plays. A round of 6 or more catches two
# a glance to its end: each is frozen at its press and nobody is shot until the second press or the glance's end,
# then both fall in catch order, 1.4 s apart on one side of the table and 2.25 s across it. At 1-5, the
# game's instant shot of the first press only. At 6+ the lone catch is a borrowed seat and the pair two seats on the
# right that share the stock aim 3; at 8 a pair across the table follows. Each bang is measured against the head it
# should hit (_table_watch).
# From 5 players the table has 6 places (3 a side), from 7 all 8, each side's evenly from the build's front to its
# back, the game's seats too; the markers fill front to back, alternating sides, so at 5 and 7 the right back is
# the empty place. Every place keeps one chair, and the coach knows the game's seats moved, so their aims turn too.
func _check_table_rows(mg, n: int) -> void:
	var m: Node = mg.player_spawn_positions
	var walls: Node = mg.get_node("pea dinner scene4/walls")
	var chairs: Array = walls.get_children().filter(func(c): return String(c.name).begins_with("chair player") or String(c.name).begins_with("MP8Chair"))
	var consts: Dictionary = mg.get_script().get_script_constant_map()
	ok("Table Manners at %d: the build has its row constants" % n, consts.has("MP8_ROW_FRONT") and consts.has("MP8_ROW_BACK_SIX"))
	if not consts.has("MP8_ROW_BACK_SIX"):
		return
	var front: float = mg.MP8_ROW_FRONT
	var places: int = 6 if n <= 6 else 8
	var back: float = mg.MP8_ROW_BACK_SIX if places == 6 else mg.MP8_ROW_BACK
	# The game's own right seats (1 and 3) against its left ones (0 and 2), where its markers stood.
	var game_z: Array = mg._mp8_game_z
	var stagger: float = ((game_z[1] - game_z[0]) + (game_z[3] - game_z[2])) / 2.0
	var bad: Array = []
	for i in places:
		var mk: Node3D = m.get_child(i)
		var want := Vector2(-1.0 if i % 2 == 0 else 1.0, front - floori(i / 2.0) * (front - back) / float(places / 2 - 1) + (stagger if i % 2 == 1 else 0.0))
		if signf(mk.position.x) != want.x or absf(mk.position.z - want.y) > 0.01:
			bad.append([i, snappedf(mk.position.x, 0.01), snappedf(mk.position.z, 0.01), want])
		var near: Array = chairs.filter(func(c): return signf(c.position.x) == want.x and absf(c.position.z - want.y) < 0.3)
		if near.size() != 1:
			bad.append([i, "chairs", near.size()])
	ok("Table Manners at %d: %d places, %d a side evenly from z %.2f to %.2f, the right side %+.3f as the game's, filled front to back, one chair each" % [n, places, places / 2, front, back, stagger],
		bad.is_empty(), bad)
	# The game at 1-4 leaves each right plate 0.031-0.038 m along the table from its partner (measured).
	# _table_plate falls back to the seat itself, which would put b152's rows at 0.000: every plate must be found.
	var no_plate: Array = mg.player_characters.values().filter(func(p): return p.get_node_or_null(TM_PLATE) == null).map(func(p): return p.player_seat_position)
	var across: Array = []
	for row in _table_rows(mg.player_characters.values()):
		if row[0] != null and row[1] != null:
			across.append(snappedf(_table_plate(row[1]).z - _table_plate(row[0]).z, 0.001))
	ok("Table Manners at %d: each row's plates across the table within %.2f m, the game's at 1-4" % [n, TABLE_PLATES_ACROSS],
		no_plate.is_empty() and not across.is_empty() and across.all(func(d): return d >= 0.0 and d <= TABLE_PLATES_ACROSS), [across, "no plate at seats", no_plate])
	ok("Table Manners at %d: a chair for each place and no more (%d)" % [n, places], chairs.size() == places, chairs.map(func(c): return [c.name, snappedf(c.position.z, 0.01)]))
	if n % 2 == 1:
		var empty: Node3D = m.get_child(n)
		ok("Table Manners at %d: the empty place is the right back" % n, empty.position.x > 0.0 and absf(empty.position.z - back - stagger) < 0.01, empty.position)
	ok("Table Manners at %d: the coach turns the game's seats' aims too" % n, mg.coach_handler.coach.mp8_seats_moved)

# Runs once per launch: a headless catches=1 launch would otherwise start it from both paths.
func _check_table_catches(mg, n: int) -> void:
	if _catches_running or not str(_launch.get("tmstage", "")).is_empty():
		return
	_catches_running = true
	if not await _wait(func(): return mg.player_characters.size() == n and mg.player_characters.values().all(func(p): return p.active), 90.0):
		ok("Table Manners: the round starts, to force the coach's glances", false, mg.player_characters.size())
		return
	if n >= 6:
		# A left seat: the double below takes two on the right.
		await _table_single_catch(mg, [n - 2 if n % 2 == 0 else n - 1])
		# Two on the right side: the last right seat (odd) after the game's seat 3.
		await _table_double_catch(mg, [3, n - 1 if n % 2 == 0 else n - 2])
		if n >= 8:
			await _table_across_catch(mg, [4, 1])
		await _table_double_late(mg)
	else:
		# The plate's last bite well inside the draw at 5, and on its way to the mouth at the trigger at 4.
		if n == 5:
			await _table_bite_jams(mg, 0, 0.9, "0.9 s into the draw")
			await _table_bite_jams(mg, 3, TABLE_IN_FLIGHT, "0.1 s before the trigger")
		elif n == 4:
			await _table_bite_jams(mg, 0, TABLE_IN_FLIGHT, "0.1 s before the trigger")
		if n == 4 or n == 5:
			await _table_bite_after_shot(mg, 1)
		await _table_instant_catch(mg, [2] if n == 5 else [])
	# Last: a finish takes a seat out of the rows above.
	await _table_catching_last_bite(mg)

func _table_single_catch(mg, prefer: Array) -> void:
	var w := {}
	_table_watch(mg, prefer, w)
	var g: Dictionary = await _table_glance(mg, 1.0, 1, true, prefer)
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners: a glance to force for one catch", false, g)
		return
	ok("Table Manners: one catch at %d still eating isn't frozen, the coach still looking" % g["eating"],
		not g["paused1"] and not g["exec1"] and not g["reading1"], g)
	var deaths: Array = await _table_deaths(mg, 2, 5.0)
	w["stop"] = true
	var after: float = (deaths[0][1] - g["t0"]) / 1000.0 if deaths.size() > 0 else -1.0
	ok("Table Manners: the one catch is shot alone when the glance ends (%.2f s after the press; the game's instant shot is 2.0 s)" % after,
		deaths.map(func(d): return d[0]) == g["ids"] and after > 2.6 and after < 3.6, [deaths, g["ids"]])
	var b: Array = w["bangs"]
	ok("Table Manners: the lone shot at seat %d, a borrowed aim, passes within %.2f m of that player's head" % [prefer[0], TABLE_AIM_MISS],
		g["seats"] == prefer and b.size() == 1 and b[0]["miss"] < TABLE_AIM_MISS, [g["seats"], b])
	ok("Table Manners: at seat %d no head is within %.2f m of the muzzle (the coach draws his gun back)" % [prefer[0], TABLE_GUN_CLEAR],
		b.size() == 1 and b[0]["clear"] > TABLE_GUN_CLEAR, b)

func _table_double_catch(mg, prefer: Array) -> void:
	if mg.active_players.size() < 3:
		say("NOTE Table Manners: %d still eating, the double-catch check skipped" % mg.active_players.size())
		return
	var w := {}
	_table_watch(mg, prefer, w)
	var g: Dictionary = await _table_glance(mg, 3.0, 3, false, prefer)
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners: a glance to force for two catches", false, g)
		return
	ok("Table Manners: at %d still eating neither catch is frozen, the coach still looking after the first" % g["eating"],
		not g["paused1"] and not g["exec1"] and not g["reading1"] and not g["paused2"], g)
	var deaths: Array = await _table_deaths(mg, 3, 7.0)
	w["stop"] = true
	ok("Table Manners: two caught in one glance and shot in catch order, the third press ignored",
		deaths.map(func(d): return d[0]) == g["ids"].slice(0, 2), [deaths, g["ids"]])
	var b: Array = w["bangs"]
	var gap: float = (b[1]["t"] - b[0]["t"]) / 1000.0 if b.size() > 1 else -1.0
	ok("Table Manners: the second bang %.2f s after the first (%.2f s)" % [gap, TABLE_NEXT_SHOT], absf(gap - TABLE_NEXT_SHOT) < 0.1, b)
	ok("Table Manners: seats %s on one side, the first (the game's aim, its seat moved) and the second (a borrowed aim) each shot within %.2f m of its head" % [str(prefer), TABLE_AIM_MISS],
		g["seats"].slice(0, 2) == prefer and b.size() == 2 and b[0]["miss"] < TABLE_AIM_MISS and b[1]["miss"] < TABLE_AIM_MISS, [g["seats"], b])
	ok("Table Manners: at either shot no head is within %.2f m of the muzzle" % TABLE_GUN_CLEAR,
		b.size() == 2 and b[0]["clear"] > TABLE_GUN_CLEAR and b[1]["clear"] > TABLE_GUN_CLEAR, b)
	_table_check_hold(w)
	# Between the bangs the arm stays up on the right: the draw's pose is at -41 degrees and the aims lower to -70 pitch.
	var between: Array = w["yaw"].filter(func(y): return b.size() == 2 and y[0] > b[0]["t"] and y[0] < b[1]["t"])
	var low_yaw: float = between.reduce(func(m, y): return minf(m, y[1]), INF)
	var low_pitch: float = between.reduce(func(m, y): return minf(m, y[2]), INF)
	ok("Table Manners: between the two bangs the arm never drops back (lowest yaw %.0f, lowest pitch %.0f degrees)" % [low_yaw, low_pitch],
		not between.is_empty() and low_yaw > -20.0 and low_pitch > -15.0, between.size())
	var h = mg.coach_handler
	ok("Table Manners: the coach reads again after the two shots", await _wait(func(): return h.reading and not h.executing, 8.0),
		[h.reading, h.executing])
	ok("Table Manners: the third press's player eats again", await _wait(func(): return not mg.player_characters[g["ids"][2]].is_player_being_executed, 4.0))

# A pair across the table, the first's plate emptied during the draw: the coach swings from the jam, holds, and fires
# 2.25 s after it.
func _table_across_catch(mg, prefer: Array) -> void:
	if mg.active_players.size() < 4:
		say("NOTE Table Manners: %d still eating, the across-the-table check skipped" % mg.active_players.size())
		return
	var w := {}
	_table_watch(mg, prefer, w)
	var g: Dictionary = await _table_glance(mg, 3.0, 2, false, prefer)
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners: a glance to force for two catches across the table", false, g)
		return
	_table_press_bite(mg.player_characters.get(g["ids"][0]), 0.9)
	var deaths: Array = await _table_deaths(mg, 2, 8.0)
	w["stop"] = true
	var b: Array = w["pulls"]
	var gap: float = (b[1]["t"] - b[0]["t"]) / 1000.0 if b.size() > 1 else -1.0
	ok("Table Manners: across the table, seats %s: the first empties their plate and the gun jams, the second is shot %.2f s later (%.2f s)" % [str(prefer), gap, TABLE_SWING_NEXT],
		g["seats"] == prefer and deaths.map(func(d): return d[0]) == g["ids"].slice(1) and b.map(func(x): return x["jam"]) == [true, false] \
		and absf(gap - TABLE_SWING_NEXT) < 0.1, [deaths, b])
	_table_finished_safe(mg, g["ids"][0], "the jam before the shot")
	ok("Table Manners: across the table, both (a borrowed aim, then the game's aim at its moved seat) within %.2f m of their heads, no head within %.2f m of either muzzle" % [TABLE_AIM_MISS, TABLE_GUN_CLEAR],
		b.size() == 2 and b[0]["miss"] < TABLE_AIM_MISS and b[1]["miss"] < TABLE_AIM_MISS and b[0]["clear"] > TABLE_GUN_CLEAR and b[1]["clear"] > TABLE_GUN_CLEAR, b)
	_table_check_hold(w)

# The second aim holds on its player before the bang, as the first does: its barrel still for the last TABLE_HOLD_MS.
func _table_check_hold(w: Dictionary) -> void:
	var b: Array = w["pulls"]
	var hold: Array = w["yaw"].filter(func(y): return b.size() == 2 and y[0] >= b[1]["t"] - TABLE_HOLD_MS and y[0] <= b[1]["t"])
	var spread: float = 0.0
	for y in hold:
		spread = maxf(spread, maxf(absf(y[1] - hold[-1][1]), absf(y[2] - hold[-1][2])))
	ok("Table Manners: the second aim holds on its player for the last %.1f s before the bang (the barrel moves %.1f degrees)" % [TABLE_HOLD_MS / 1000.0, spread],
		hold.size() > 2 and spread < 3.0, hold.size())

# The limit is the round's start, not who is still eating (the owner's pick): with the rest marked finished down
# to 3 still eating, a glance still catches two. The second eats on past the first's shot, so the gun jams on them. Shot players already don't eat, so only the rest need marking.
func _table_double_late(mg) -> void:
	var eating: Array = mg.player_characters.values().filter(_table_still_eating)
	if eating.size() < 3:
		say("NOTE Table Manners: %d still eating, the late double-catch check skipped" % eating.size())
		return
	var marked: Array = eating.slice(3)
	for p in marked:
		p.is_finished = true
	var w := {}
	_table_watch(mg, [], w)
	var g: Dictionary = await _table_glance(mg, 3.0, 2, false)
	var still: int = mg.player_characters.values().filter(_table_still_eating).size()
	if g["ok"]:
		_table_press_bite(mg.player_characters.get(g["ids"][1]), 2.4)
	var deaths: Array = await _table_deaths(mg, 2, 6.0) if g["ok"] else []
	w["stop"] = true
	# The marks never left active_players, so unmarked they play on and the match can still end.
	for p in marked:
		if is_instance_valid(p):
			p.is_finished = false
	if not g["ok"]:
		ok("Table Manners: a glance to force late in the round", false, g)
		return
	ok("Table Manners: %d still eating of %d seated: the first catch shot, then the gun jams on the second, whose plate emptied after that shot" % [still, mg.player_characters.size()],
		deaths.map(func(d): return d[0]) == g["ids"].slice(0, 1) and w["pulls"].map(func(x): return x["jam"]) == [false, true], [g, deaths, w["pulls"]])
	_table_finished_safe(mg, g["ids"][1], "the shot before the jam")

func _table_still_eating(p) -> bool:
	return is_instance_valid(p) and not p.is_dead and not p.is_finished

func _table_instant_catch(mg, prefer: Array = []) -> void:
	var w := {}
	if not prefer.is_empty():
		_table_watch(mg, prefer, w)
	var g: Dictionary = await _table_glance(mg, 3.0, 2, false, prefer)
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners: a glance to force for the game's catch", false, g)
		return
	var deaths: Array = await _table_deaths(mg, 2, 4.0)
	w["stop"] = true
	ok("Table Manners: at %d still eating the game's catch, the first press shot at once and alone" % g["eating"],
		g["exec1"] and deaths.map(func(d): return d[0]) == g["ids"].slice(0, 1), [g, deaths])
	if prefer.is_empty():
		return
	var b: Array = w["bangs"]
	ok("Table Manners: at seat %d, the game's own aim moved down the table, the shot within %.2f m of its head, no head within %.2f m of the muzzle" % [prefer[0], TABLE_AIM_MISS, TABLE_GUN_CLEAR],
		g["seats"].slice(0, 1) == prefer and b.size() == 1 and b[0]["miss"] < TABLE_AIM_MISS and b[0]["clear"] > TABLE_GUN_CLEAR, [g["seats"], b])

# Forces a glance of `seconds` from the coach's reading, then presses for `presses` players still eating, all
# in that one frame, so no bot slips in between. `hold` keeps every other player still for the glance, as the
# coach's pause does. Returns the pressers in order and what the first press left.
func _table_glance(mg, seconds: float, presses: int, hold: bool, prefer: Array = [], last_bite: bool = false) -> Dictionary:
	var h = mg.coach_handler
	var out := {"ok": false}
	if not await _wait(_table_glance_ready.bind(mg, presses, prefer, hold), 30.0):
		out["why"] = "the coach never read with time left and %d free to press" % presses
		return out
	var free: Array = mg.player_characters.values().filter(_table_can_press)
	var who: Array = []
	for seat in prefer:
		for p in free:
			if p.player_seat_position == seat and who.size() < presses:
				who.append(p)
	for p in free:
		if not who.has(p) and who.size() < presses:
			who.append(p)
	out["seats"] = who.map(func(p): return p.player_seat_position)
	if hold:
		for p in mg.player_characters.values():
			if is_instance_valid(p) and not who.has(p):
				p.is_player_being_executed = true
	out["eating"] = mg.active_players.size()
	h.stop_reading_rpc.rpc()
	h.reading = false
	h.timer.start(seconds)
	out["t0"] = Time.get_ticks_msec()
	out["ids"] = who.map(func(p): return p.player_presence.network_id)
	for i in who.size():
		if i == 0 and last_bite:
			_table_set_last_bite(who[0])
			who[0].try_fork_in_mouth_rpc.rpc()
		else:
			who[i].try_fork_plate_rpc.rpc()
		if i == 0:
			out["exec1"] = h.executing
			out["reading1"] = h.reading
			out["paused1"] = who[0].is_player_being_executed
		elif i == 1:
			out["paused2"] = who[1].is_player_being_executed
	out["ok"] = true
	return out

# A caught player's bite `after` seconds from now. A bot eating on by itself would move it, so it is held until then.
func _table_press_bite(p, after: float, eaten: int = 95, fork: int = 5) -> void:
	if not is_instance_valid(p):
		return
	p.is_player_being_executed = true
	await get_tree().create_timer(after).timeout
	if is_instance_valid(p):
		p.is_player_being_executed = false
		p.num_of_peas_eaten = eaten
		p.num_of_peas_on_fork = fork
		p.try_fork_in_mouth_rpc.rpc()

# Table Manners in a room where every player runs Extended: a plate empty at the trigger, 2.03 s after a catch at
# 1-5 (the ready-up, then MP8_FIRE_AT), or emptied by a bite already on its way to the mouth, jams the gun.
func _table_bite_jams(mg, seat: int, after: float, what: String) -> void:
	var n: int = mg.player_characters.size()
	var w := {}
	_table_watch(mg, [seat], w)
	var g: Dictionary = await _table_glance(mg, 3.0, 1, true, [seat])
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners at %d: a glance to force for a last bite %s" % [n, what], false, g)
		return
	_table_press_bite(mg.player_characters.get(g["ids"][0]), after)
	await get_tree().create_timer(3.0).timeout
	_table_finished_safe(mg, g["ids"][0], "the plate's last bite pressed %s" % what)
	var h = mg.coach_handler
	var back: bool = await _wait(func(): return h.reading and not h.executing, 6.0)
	w["stop"] = true
	ok("Table Manners at %d: a last bite pressed %s: the gun jams once, no bang, and the coach reads again at full speed" % [n, what],
		back and w["pulls"].map(func(x): return x["jam"]) == [true] and h.coach.anim_coach.speed_scale == 1.0, [back, w["pulls"], h.coach.anim_coach.speed_scale])

# A forkful on its way at the trigger that doesn't empty the plate: shot, and it still reaches halfway. Then a last
# bite whose press arrives after the shot, as a client's can: it never finishes the plate.
func _table_bite_after_shot(mg, seat: int) -> void:
	var n: int = mg.player_characters.size()
	var g: Dictionary = await _table_glance(mg, 3.0, 1, true, [seat])
	if not g["ok"]:
		ok("Table Manners at %d: a glance to force for a bite after the bang" % n, false, g)
		return
	var p = mg.player_characters.get(g["ids"][0])
	_table_press_bite(p, TABLE_IN_FLIGHT, 45, 10)
	await _table_deaths(mg, 1, 3.0)
	await get_tree().create_timer(1.2).timeout
	ok("Table Manners at %d: a bite in flight at the bang still counts for halfway" % n, mg.halfway_done_players.has(g["ids"][0]), mg.halfway_done_players)
	if is_instance_valid(p):
		_table_set_last_bite(p)
		p.try_fork_in_mouth_rpc.rpc()
	# put_away_fork would come 0.2 s after a finish; wait past it.
	await get_tree().create_timer(1.0).timeout
	_table_shot_dead(mg, g["ids"][0], "a last bite whose press arrives after the bang")

# The catching bite empties the plate: the coach draws and the gun jams, unless that was the last player eating at
# 6-8, where he only draws as the glance ends and the round is over by then.
func _table_catching_last_bite(mg) -> void:
	var n: int = mg.player_characters.size()
	var w := {}
	_table_watch(mg, [], w)
	var g: Dictionary = await _table_glance(mg, 1.5, 1, true, [], true)
	if not g["ok"]:
		w["stop"] = true
		ok("Table Manners at %d: a glance to force for a catching last bite" % n, false, g)
		return
	var h = mg.coach_handler
	# Past the 2.03 s trigger at 1-5.
	await get_tree().create_timer(2.5).timeout
	_table_finished_safe(mg, g["ids"][0], "the catching bite was the plate's last, in flight at the catch")
	var over: bool = mg.active_players.is_empty()
	var back: bool = over or await _wait(func(): return h.reading and not h.executing, 8.0)
	w["stop"] = true
	var jams: Array = w["pulls"].map(func(x): return x["jam"])
	var want: Array = [] if over and n >= 6 else [true]
	ok("Table Manners at %d: a catch whose plate emptied, %s: %s" % [n, "the last player eating" if over else "others still eating",
		"the gun jams once" if want else "the round is over, so he doesn't draw"], back and jams == want, [back, jams])

# The next bite empties the plate: a fork's worth short of all of it eaten.
func _table_set_last_bite(p) -> void:
	p.num_of_peas_on_fork = 5
	p.num_of_peas_eaten = p.total_num_of_peas - 5

# The same for a render: the plate drawn empty, the last peas on the fork.
func _table_empty_plate(p) -> void:
	_table_set_last_bite(p)
	p.total_peas_grabbed = p.total_num_of_peas
	p.num_peas_on_plate = 0
	p.update_peas_on_plate_rpc.rpc(0)
	p.update_peas_on_fork_rpc.rpc(p.num_of_peas_on_fork)

func _table_finished_safe(mg, nid: int, what: String) -> void:
	var p = mg.player_characters.get(nid)
	var v: bool = is_instance_valid(p)
	var state: Array = [v and p.is_dead, v and p.is_finished, mg.finished_players.has(nid), v and p.blood_decal_parent.visible]
	ok("Table Manners at %d: %s; finished and safe, no blood" % [mg.player_characters.size(), what], state == [false, true, true, false],
		["dead, finished, in finished_players, blood", state])

func _table_shot_dead(mg, nid: int, what: String) -> void:
	var p = mg.player_characters.get(nid)
	var v: bool = is_instance_valid(p)
	var state: Array = [v and p.is_dead, v and p.is_finished, mg.finished_players.has(nid), v and p.blood_decal_parent.visible,
		str(p.anim_character.assigned_animation) if v else ""]
	ok("Table Manners at %d: %s; shot dead and fallen, not finished" % [mg.player_characters.size(), what], state == [true, false, false, true, "death_1"],
		["dead, finished, in finished_players, blood, animation", state])

# The coach reading with time left, and enough players free to press: after a shot they thaw over about 1.7 s. To hold
# the others still, all of them: one still thawing is let go again by its own continue_eating_rpc, and gets caught too.
func _table_glance_ready(mg, presses: int, prefer: Array = [], hold: bool = false) -> bool:
	var h = mg.coach_handler
	var free: Array = mg.player_characters.values().filter(_table_can_press)
	if hold and mg.player_characters.values().any(func(p): return _table_still_eating(p) and p.is_player_being_executed):
		return false
	return h.reading and not h.executing and not h.timer.is_stopped() and h.timer.time_left > 0.3 \
		and free.size() >= presses and prefer.all(func(s): return free.any(func(p): return p.player_seat_position == s))

func _table_can_press(p) -> bool:
	return is_instance_valid(p) and p.active and not p.is_dead and not p.is_finished and not p.is_currently_eating and not p.is_player_being_executed

# Up to k more shot players within `seconds`, as [network id, ms] in the order they fell.
# At 1-4 the game's own death handler runs and _mp8_dead_order stays empty, so deaths are read from
# each player's is_dead, in the frame they flip.
func _table_deaths(mg, k: int, seconds: float) -> Array:
	var ext: bool = NetworkManager.mp8_room_extended()
	var start: int = mg._mp8_dead_order.size()
	var was_dead := {}
	for nid in mg.player_characters:
		var p = mg.player_characters[nid]
		was_dead[nid] = not is_instance_valid(p) or p.is_dead
	var out: Array = []
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while out.size() < k and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if ext:
			while mg._mp8_dead_order.size() > start + out.size():
				out.append([mg._mp8_dead_order[start + out.size()], Time.get_ticks_msec()])
			continue
		for nid in mg.player_characters:
			var p = mg.player_characters[nid]
			if not was_dead.get(nid, true) and is_instance_valid(p) and p.is_dead:
				was_dead[nid] = true
				out.append([nid, Time.get_ticks_msec()])
	return out

# How close a bang's barrel line passes to the head of a borrowed seat's player. The game's own aims at the
# stock seats pass up to about 0.6 m off; a borrowed aim before the turn, 0.78 m or more.
const TABLE_AIM_MISS := 0.15
const TABLE_PLATES_ACROSS := 0.05
# A head this close to the barrel's line meets the gun (the coach's MP8_HEAD_WIDE).
const TABLE_HEAD_WIDE := 0.35
# The coach leaves 0.45 m (MP8_GUN_CLEAR); the check allows for the bang being read a frame late.
const TABLE_GUN_CLEAR := 0.3
# Inside the coach's 0.45 s hold (MP8_AIM_HOLD), with room for the bang being read a frame late.
const TABLE_HOLD_MS := 300
# The owner's picks, bang to bang: one side of the table, and across it.
const TABLE_NEXT_SHOT := 1.4
const TABLE_SWING_NEXT := 2.25
# tmcam=close: the camera's place and what it looks at, the coach and both rows of seats.
const TABLE_CLOSE_CAM := Vector3(3.4, 5.6, 0.6)
const TABLE_CLOSE_AT := Vector3(0.1, 3.2, -2.7)
# tmstage's "!": well before the bang, which comes 2.03 s after a catch at 1-5 players.
const TM_LAST_BITE := 0.9
# After a catch at 1-5: 0.1 s before the trigger, and 0.13 s short of landing (a bite counts 0.23 s after its press).
const TABLE_IN_FLIGHT := 1.93

# Until out["stop"]: each pull of the trigger as {seat, t, miss, clear, jam} in out["pulls"], a bang by the gun's own
# "shoot" starting and a jam by its click, and the bangs alone in out["bangs"]; the k-th pull is against the k-th of
# `seats`: miss the flat distance from the barrel's line (the gun's +z) to that player's head, clear how far
# past the muzzle the nearest living head on that line is (INF when none); and the
# barrel's [t, yaw, pitch] in degrees every frame. The gun's pose is the last drawn frame's, the aim still level.
func _table_watch(mg, seats: Array, out: Dictionary) -> void:
	var coach = mg.coach_handler.coach
	var gun: Node3D = coach.anim_gun_fire.get_parent()
	out["bangs"] = []
	out["pulls"] = []
	out["yaw"] = []
	var pull := func(jam: bool) -> void:
		var k: int = out["pulls"].size()
		var seat: int = seats[k] if k < seats.size() else -1
		var p = _table_seat_player(mg, seat)
		var miss := INF
		var clear := -INF
		if p != null:
			var d := Vector2(gun.global_basis.z.x, gun.global_basis.z.z).normalized()
			var hd: Vector3 = _table_head(p) - gun.global_position
			var w := Vector2(hd.x, hd.z)
			if w.dot(d) > 0.0:
				miss = absf(d.x * w.y - d.y * w.x)
			var box: AABB = (gun as MeshInstance3D).get_aabb() if gun is MeshInstance3D else AABB()
			var tip: Vector3 = gun.global_transform * Vector3(box.get_center().x, box.get_center().y, box.end.z)
			clear = INF
			for q in mg.player_characters.values():
				if not is_instance_valid(q) or (q.is_dead and q != p):
					continue
				var qg: Vector3 = _table_head(q) - gun.global_position
				var qf := Vector2(qg.x, qg.z)
				if qf.dot(d) > 0.0 and absf(d.x * qf.y - d.y * qf.x) < TABLE_HEAD_WIDE:
					var qt: Vector3 = _table_head(q) - tip
					clear = minf(clear, Vector2(qt.x, qt.z).dot(d))
		out["pulls"].append({"seat": seat, "t": Time.get_ticks_msec(), "miss": snappedf(miss, 0.01), "clear": snappedf(clear, 0.01), "jam": jam})
		if not jam:
			out["bangs"].append(out["pulls"][-1])
		say("Table Manners: %s at seat %d, %.2f m off its head; the nearest head on the barrel's line %.2f m past the muzzle; drawn frame %d" % ["jam" if jam else "bang", seat, miss, clear, Engine.get_frames_drawn()])
	var on_bang := func(anim_name: StringName) -> void:
		if anim_name == &"shoot":
			pull.call(false)
	coach.anim_gun_fire.animation_started.connect(on_bang)
	# The elbow's side of the shoulder-to-hand line, each frame: a jump near 180 degrees is the elbow flipping.
	var sk: Skeleton3D = gun.get_parent().get_parent() as Skeleton3D
	var arm: Array = [sk.find_bone("upper_arm.L"), sk.find_bone("forearm.L"), sk.find_bone("hand.L")] if sk != null else []
	var last_side := Vector3.ZERO
	out["elbow_jump"] = 0.0
	var clicking := false
	while not out.get("stop", false) and is_instance_valid(gun):
		var speaker = coach.get("_mp8_speaker_jam")
		var click: bool = speaker != null and speaker.playing
		if click and not clicking:
			pull.call(true)
		clicking = click
		var z: Vector3 = gun.global_basis.z.normalized()
		out["yaw"].append([Time.get_ticks_msec(), rad_to_deg(atan2(z.x, z.z)), rad_to_deg(asin(clampf(z.y, -1.0, 1.0)))])
		if arm.size() == 3 and not arm.has(-1):
			var s0: Vector3 = sk.get_bone_global_pose(arm[0]).origin
			var e0: Vector3 = sk.get_bone_global_pose(arm[1]).origin - s0
			var line: Vector3 = (sk.get_bone_global_pose(arm[2]).origin - s0).normalized()
			var side: Vector3 = e0 - line * e0.dot(line)
			if side.length() > 0.05 * e0.length():
				if not last_side.is_zero_approx():
					out["elbow_jump"] = maxf(out["elbow_jump"], rad_to_deg(last_side.angle_to(side)))
				last_side = side
		await get_tree().process_frame
	if is_instance_valid(coach) and coach.anim_gun_fire.animation_started.is_connected(on_bang):
		coach.anim_gun_fire.animation_started.disconnect(on_bang)

func _table_seat_player(mg, seat: int):
	for p in mg.player_characters.values():
		if is_instance_valid(p) and p.player_seat_position == seat:
			return p
	return null

func _table_head(p) -> Vector3:
	for sk: Skeleton3D in p.find_children("*", "Skeleton3D", true, false):
		var b := sk.find_bone("head")
		if b >= 0:
			return sk.global_transform * sk.get_bone_global_pose(b).origin
	return p.global_position

# Table Manners' seats measured (tmclear=1), the coach kept reading: arms to a neighbour's legs along the bones'
# centre lines (a limb's thickness still comes off them), then this load's tmdead seats in the death pose
# (execute_rpc's visuals without its died signal) and, windowed, the others' peas each fallen body covers.
const TM_ARM := ["arm", "hand", "finger", "thumb", "palm"]
const TM_LEG := ["thigh", "shin", "leg", "knee", "calf"]
const TM_BODY := "Visuals/main character"
# A pea counts as covered when its pixel changes by more than TM_COVER_DIFF (summed RGB) as the body hides, and
# shows pea green without it; screen-space shading alone moves pixels by less.
const TM_COVER_DIFF := 0.25
const TM_PEA_GREEN := 0.06

func _table_clear(mg, load_index: int) -> void:
	var h = mg.coach_handler
	if not await _wait(func(): return mg.player_characters.size() >= 2 and mg.player_characters.values().all(func(p): return p.active), 90.0):
		say("NOTE TMCLEAR: the round never started")
		return
	var players: Array = mg.player_characters.values().filter(func(p): return is_instance_valid(p))
	var sk0: Skeleton3D = _table_skeleton(players[0])
	if sk0 == null:
		say("NOTE TMCLEAR: no skeleton")
		return
	var names := PackedStringArray()
	for b in sk0.get_bone_count():
		names.append("%s<%s" % [sk0.get_bone_name(b), sk0.get_bone_name(sk0.get_bone_parent(b)) if sk0.get_bone_parent(b) >= 0 else "-"])
	say("TMCLEAR bones: %s" % ", ".join(names))
	players.sort_custom(func(a, b): return a.player_seat_position < b.player_seat_position)
	for p in players:
		say("TMCLEAR seat %d at (%.2f, %.2f, %.2f), knee %s" % [p.player_seat_position, p.global_position.x, p.global_position.y,
			p.global_position.z, _table_bone(p, "shin.L")])
	for m: MeshInstance3D in mg.find_children("*table*", "MeshInstance3D", true, false):
		say("TMCLEAR mesh %s: %s" % [m.name, m.global_transform * m.get_aabb()])
	var opts: PackedStringArray = str(_launch.get("tmopt", "game")).split("/", false)
	_tm_opt = opts[mini(load_index, opts.size() - 1)] if not opts.is_empty() else "game"
	_tm_poses.clear()
	_table_watch_poses(players)
	_tm_spaced = mg.coach_handler.coach.get("mp8_seats_moved") == true
	_table_options(mg, players)
	_table_plate_rows(players)
	_table_peas_option(mg, players)
	_table_stray_peas(mg, players)
	var pairs: Array = _table_neighbours(players)
	say("TMCLEAR same-side neighbours %s" % str(pairs.map(func(pr): return [pr[0].player_seat_position, pr[1].player_seat_position])))

	await _wait(func(): return h.reading and not h.executing, 20.0)
	h.timer.stop()
	var state := {"free": [], "on": true}
	_table_hold(mg, state)
	await get_tree().create_timer(2.0).timeout
	await _table_clear_pose(pairs, "eating", 2.0)
	await _table_shots(mg, players, "eating")
	for p in players:
		p.pause_eating_rpc()
	await get_tree().create_timer(1.0).timeout
	await _table_clear_pose(pairs, "paused", 1.5)
	await _table_shots(mg, players, "paused")
	for p in players:
		p.finish_eating_rpc()
	await get_tree().create_timer(6.5).timeout
	await _table_clear_pose(pairs, "finished", 1.5)
	await _table_shots(mg, players, "finished")

	var lists: PackedStringArray = str(_launch.get("tmdead", "all")).split("/", false)
	var spec: String = lists[mini(load_index, lists.size() - 1)] if not lists.is_empty() else "all"
	var seats: Array = Array(spec.split("+", false)).map(func(x): return int(x))
	var dead: Array = players if spec == "all" else players.filter(func(p): return seats.has(p.player_seat_position))
	for p in dead:
		p.is_dead = true
		p.ik_right_hand.influence = 0
		p.ik_left_hand.influence = 0
		p.ik_body.influence = 0
		p.anim_character.play("death_1")
		p.armature_parent.position = Vector3(0.074, -0.126, 0.168)
		p.armature_parent.rotation_degrees = Vector3(-2.3, -6.2, 0.8)
		p.player_name_label.visible = false
	if "fade" in _tm_opt.split("+"):
		for p in dead:
			_table_fade(p)
	await get_tree().create_timer(3.0).timeout
	_table_rows_log(dead, "fallen heads", _table_head_pose)
	await _table_plates(mg, players, dead)
	await _table_shots(mg, players, "dead" if spec == "all" else "dead" + spec.replace("+", "-"))
	state["on"] = false
	say("TMCLEAR done at drawn frame %d" % Engine.get_frames_drawn())
	for nid in mg.active_players.duplicate():
		mg._on_player_finished(nid)

const TM_SPACE_FRONT := 1.9
# The build's spacing, checked in a tmclear run on Extended from 5 players: hands measured 0.23 m from the legs at 8
# along the bones. Plates stay a measurement: a wide brim (a sombrero, a turban) covers half the next plate at 8.
const TM_HAND_CLEAR := 0.2
var _tm_spaced := false
const TM_SPACE_BACK := -2.45
# Debris Platforms' compactor: 0.3 opacity, after 0.5 s, over 0.3 s.
const TM_FADE := [0.3, 0.5, 0.3]

func _table_green(img: Image, px: Vector2i, bounds: Rect2i) -> bool:
	if not bounds.has_point(px):
		return false
	var c: Color = img.get_pixelv(px)
	return c.g > c.r + TM_PEA_GREEN and c.g > c.b + TM_PEA_GREEN

# This load's candidate (_tm_opt), on the live seats: rows respaced (each player and the chair nearest its old
# place moved together), and the right arm's turn chosen once per player, toward its own right knee.
func _table_options(mg, players: Array) -> void:
	var opts: Array = Array(_tm_opt.split("+"))
	say("TMCLEAR option %s" % _tm_opt)
	for o in opts:
		if o.begins_with("space"):
			var front: float = float(o.trim_prefix("space")) if o != "space" else TM_SPACE_FRONT
			var chairs: Array = mg.find_children("chair player*", "Node3D", true, false) + mg.find_children("MP8Chair*", "Node3D", true, false)
			for side in [-1.0, 1.0]:
				var row: Array = players.filter(func(p): return signf(p.global_position.x) == side)
				if row.size() == 2 and opts.has("keep2"):
					say("TMCLEAR %s: the row of 2 on side %d kept at the game's places" % [o, int(side)])
					continue
				row.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
				for i in row.size():
					var p = row[i]
					var z: float = front - i * (front - TM_SPACE_BACK) / maxf(row.size() - 1, 1)
					var dz: float = z - p.global_position.z
					var near = null
					for c in chairs:
						if signf(c.global_position.x) == side and (near == null or absf(c.global_position.z - p.global_position.z) < absf(near.global_position.z - p.global_position.z)):
							near = c
					if near != null:
						chairs.erase(near)
						near.global_position.z += dz
					p.global_position.z = z
					say("TMCLEAR %s: seat %d to z %.2f%s" % [o, p.player_seat_position, z, "" if near != null else ", no chair found"])
		elif o.begins_with("knee"):
			var up: float = float(o.trim_prefix("knee")) if o != "knee" else TM_KNEE_UP
			for p in players:
				_table_knee(p, up)
			say("TMCLEAR %s: right hands %.2f m above their own knees" % [o, up])
		elif o.begins_with("stagger") or o == "across":
			var chairs: Array = mg.find_children("chair player*", "Node3D", true, false) + mg.find_children("MP8Chair*", "Node3D", true, false)
			for row in _table_rows(players):
				var r = row[1]
				if r == null:
					continue
				var dz: float = float(o.trim_prefix("stagger")) if o != "across" else \
					(_table_plate(row[0]).z - _table_plate(r).z if row[0] != null else 0.0)
				_table_move(r, dz, chairs)
				say("TMCLEAR %s: seat %d %+.3f m along z" % [o, r.player_seat_position, dz])

# The rows across the table, front first: [left (-x) player or null, right (+x) player or null], by rank on each side.
func _table_rows(players: Array) -> Array:
	var sides: Array = []
	for side in [-1.0, 1.0]:
		var row: Array = players.filter(func(p): return signf(p.global_position.x) == side)
		row.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
		sides.append(row)
	var rows: Array = []
	for i in maxi(sides[0].size(), sides[1].size()):
		rows.append([sides[0][i] if i < sides[0].size() else null, sides[1][i] if i < sides[1].size() else null])
	return rows

const TM_PLATE := "Visuals/plate player parent"

func _table_plate(p) -> Vector3:
	var plate: Node3D = p.get_node_or_null(TM_PLATE)
	return plate.global_position if plate != null else p.global_position

# A seat and its nearest chair on its side moved together along z.
func _table_move(p, dz: float, chairs: Array) -> void:
	var side: float = signf(p.global_position.x)
	var near = null
	for c in chairs:
		if signf(c.global_position.x) == side and (near == null or absf(c.global_position.z - p.global_position.z) < absf(near.global_position.z - p.global_position.z)):
			near = c
	if near != null:
		chairs.erase(near)
		near.global_position.z += dz
	p.global_position.z += dz

# The table's stray peas are one mesh, so a pea is counted as a 3 cm cell of its vertices. Under a plate means
# inside the plate's rim seen from above. The dummy renderer keeps no vertices, so this needs a window.
const TM_STRAY := "pea dinner scene4/peas on table cosmetic"
const TM_PEA_CELL := 0.03

# The stray peas are laid for the game's four plates: kept at 1-4, gone at 5-8, where some lay under the moved plates.
func _check_table_peas(mg, n: int) -> void:
	var peas := mg.get_node_or_null(TM_STRAY) as Node3D
	ok("Table Manners at %d: the table's stray peas %s" % [n, "gone" if n > 4 else "the game's"],
		peas != null and peas.is_visible_in_tree() == (n <= 4), "missing" if peas == null else peas.is_visible_in_tree())

func _table_stray_peas(mg, players: Array) -> Dictionary:
	var peas := mg.get_node_or_null(TM_STRAY) as MeshInstance3D
	if peas == null or peas.mesh == null:
		say("NOTE TMPEAS: no stray peas mesh")
		return {}
	if not peas.is_visible_in_tree():
		say("MEASURE TMPEAS at %d: the stray peas are hidden" % players.size())
		return {}
	# Only the vertices a drawn triangle uses: a cut candidate keeps the others in its arrays.
	var cells: Dictionary = {}
	for s in peas.mesh.get_surface_count():
		var arrays: Array = peas.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx = arrays[Mesh.ARRAY_INDEX]
		var used: Array = Array(idx) if idx is PackedInt32Array and not idx.is_empty() else range(verts.size())
		for i in used:
			var w: Vector3 = peas.global_transform * verts[i]
			cells[Vector2i(floori(w.x / TM_PEA_CELL), floori(w.z / TM_PEA_CELL))] = Vector2(w.x, w.z)
	if cells.is_empty():
		say("NOTE TMPEAS: the stray peas' vertices need a window")
		return {}
	var xs: Array = cells.values().map(func(c): return c.x)
	var zs: Array = cells.values().map(func(c): return c.y)
	var under: Dictionary = {}
	var rims := PackedStringArray()
	for p in players:
		var plate := p.get_node_or_null(TM_PLATE + "/plate player") as MeshInstance3D
		if plate == null or plate.mesh == null:
			continue
		var box: AABB = plate.global_transform * plate.mesh.get_aabb()
		var c := Vector2(box.get_center().x, box.get_center().z)
		var r: float = maxf(box.size.x, box.size.z) / 2.0
		under[p.player_seat_position] = cells.values().filter(func(w): return w.distance_to(c) < r).size()
		rims.append("%d (%.2f, %.2f) r %.2f" % [p.player_seat_position, c.x, c.y, r])
	say("MEASURE TMPEAS at %d: %d stray pea cells, x %.2f..%.2f, z %.2f..%.2f; under each seat's plate %s; plates %s" % [
		players.size(), cells.size(), xs.min(), xs.max(), zs.min(), zs.max(), str(under), ", ".join(rims)])
	return under

# This load's stray-peas candidate, on the live mesh: a new mesh of the triangles kept (and moved), so the game's
# own mesh resource is untouched. A pea is its 3 cm cell, so all of its triangles go or move together.
func _table_peas_option(mg, players: Array) -> void:
	var opts := _tm_opt.split("+")
	var peas := mg.get_node_or_null(TM_STRAY) as MeshInstance3D
	if peas == null or peas.mesh == null:
		return
	if "peashide" in opts:
		peas.visible = false
		say("TMPEAS candidate: hidden")
		return
	if not ("peascut" in opts or "peasmove" in opts):
		return
	var discs: Array = []
	for p in players:
		var plate := p.get_node_or_null(TM_PLATE + "/plate player") as MeshInstance3D
		if plate != null and plate.mesh != null:
			var box: AABB = plate.global_transform * plate.mesh.get_aabb()
			discs.append([Vector2(box.get_center().x, box.get_center().z), maxf(box.size.x, box.size.z) / 2.0 + 0.02])
	var under := func(w: Vector3) -> bool: return discs.any(func(d): return Vector2(w.x, w.z).distance_to(d[0]) < d[1])
	var to_world: Transform3D = peas.global_transform
	var mesh := ArrayMesh.new()
	var moved := 0
	var cut := 0
	for s in peas.mesh.get_surface_count():
		var arrays: Array = peas.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if verts.is_empty() or idx.is_empty():
			continue
		# A pea's cell is off a plate or not as a whole, by the cell's centre of its vertices.
		var cells: Dictionary = {}
		for v in verts:
			var w: Vector3 = to_world * v
			var c := Vector2i(floori(w.x / TM_PEA_CELL), floori(w.z / TM_PEA_CELL))
			cells[c] = cells.get(c, Vector3.ZERO) + Vector3(w.x, w.z, 1.0)
		var shift: Dictionary = {}
		for c in cells:
			var m: Vector3 = cells[c]
			var at := Vector3(m.x / m.z, 0.0, m.y / m.z)
			if not under.call(at):
				continue
			if "peascut" in opts:
				shift[c] = null
				cut += 1
				continue
			# Along the table to the nearest z where it clears every plate, keeping its x.
			var best := INF
			for k in range(1, 200):
				for sgn in [-1.0, 1.0]:
					var dz: float = sgn * k * 0.01
					if absf(dz) < absf(best) and not under.call(at + Vector3(0, 0, dz)):
						best = dz
				if best < INF:
					break
			shift[c] = best if best < INF else null
			moved += 1
		var keep := PackedInt32Array()
		var new_verts := verts.duplicate()
		for i in verts.size():
			var w: Vector3 = to_world * verts[i]
			var c := Vector2i(floori(w.x / TM_PEA_CELL), floori(w.z / TM_PEA_CELL))
			if shift.has(c) and shift[c] != null:
				new_verts[i] = to_world.affine_inverse() * (w + Vector3(0, 0, float(shift[c])))
		for t in range(0, idx.size(), 3):
			var gone := false
			for j in 3:
				var w: Vector3 = to_world * verts[idx[t + j]]
				var c := Vector2i(floori(w.x / TM_PEA_CELL), floori(w.z / TM_PEA_CELL))
				if shift.has(c) and shift[c] == null:
					gone = true
			if not gone:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_VERTEX] = new_verts
		arrays[Mesh.ARRAY_INDEX] = keep
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, peas.get_active_material(s))
	peas.mesh = mesh
	say("TMPEAS candidate: %s, %d peas cut, %d moved" % ["cut" if "peascut" in opts else "moved", cut, moved])

func _table_plate_rows(players: Array) -> void:
	_table_rows_log(players, "plates", _table_plate)

# The fallen head: the skeleton's first bone named like a head.
func _table_head_pose(p) -> Vector3:
	var sk: Skeleton3D = _table_skeleton(p)
	if sk != null:
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).to_lower().contains("head"):
				return sk.global_transform * _table_pose(sk, b).origin
	return p.global_position

# Each row across the table: where `at` puts each side along z, and right minus left.
func _table_rows_log(players: Array, what: String, at: Callable) -> void:
	var rows: Array = _table_rows(players)
	for i in rows.size():
		var l = rows[i][0]
		var r = rows[i][1]
		var lz: String = "seat %d z %.3f" % [l.player_seat_position, at.call(l).z] if l != null else "empty"
		var rz: String = "seat %d z %.3f" % [r.player_seat_position, at.call(r).z] if r != null else "empty"
		var d: String = " right minus left %+.3f m" % (at.call(r).z - at.call(l).z) if l != null and r != null else ""
		say("TMCLEAR %s row %d (%s): left %s, right %s%s" % [what, i, _tm_opt, lz, rz, d])

# The right hand's IK target held TM_KNEE_UP above the player's own right knee, with the IK on, every frame
# until the player falls: the game turns that IK off to pause and to finish, so it is turned back on.
const TM_KNEE_UP := 0.12

func _table_knee(p, up: float) -> void:
	var target: Node3D = p.get_node_or_null("Visuals/main character/Armature/Skeleton3D/ik target parent right hand/ik target right hand")
	if target == null:
		say("NOTE TMCLEAR knee: no right-hand target on seat %d" % p.player_seat_position)
		return
	while is_instance_valid(p) and not p.is_dead:
		p.ik_right_hand.influence = 1.0
		target.global_position = _table_bone(p, "shin.R") + Vector3.UP * up
		await get_tree().process_frame

func _table_fade(p) -> void:
	var t: Tween = create_tween().set_parallel()
	for g: GeometryInstance3D in p.get_node(TM_BODY).find_children("*", "GeometryInstance3D", true, false):
		t.tween_property(g, "transparency", 1.0 - TM_FADE[0], TM_FADE[2]).set_delay(TM_FADE[1])

# Each skeleton's bone global poses as drawn: IK and other modifiers apply during the skeleton's update and
# are undone after it, so a pose read in _process misses them; skeleton_updated is where the final pose shows.
var _tm_poses: Dictionary = {}

func _table_watch_poses(players: Array) -> void:
	for p in players:
		var sk: Skeleton3D = _table_skeleton(p)
		if sk != null and not sk.skeleton_updated.is_connected(_table_keep_pose):
			sk.skeleton_updated.connect(_table_keep_pose.bind(sk))

func _table_keep_pose(sk: Skeleton3D) -> void:
	var poses: Array = []
	for b in sk.get_bone_count():
		poses.append(sk.get_bone_global_pose(b))
	_tm_poses[sk] = poses

func _table_pose(sk: Skeleton3D, b: int) -> Transform3D:
	var poses = _tm_poses.get(sk)
	return poses[b] if poses != null and b < poses.size() else sk.get_bone_global_pose(b)

func _table_skeleton(p) -> Skeleton3D:
	for sk: Skeleton3D in p.find_children("*", "Skeleton3D", true, false):
		if sk.find_bone("head") >= 0:
			return sk
	return null

func _table_bone(p, bone: String) -> Vector3:
	var sk: Skeleton3D = _table_skeleton(p)
	if sk == null or sk.find_bone(bone) < 0:
		return p.global_position
	return sk.global_transform * _table_pose(sk, sk.find_bone(bone)).origin

# Adjacent seats on the same side of the table, nearest first along it.
func _table_neighbours(players: Array) -> Array:
	var pairs: Array = []
	for side in [-1.0, 1.0]:
		var row: Array = players.filter(func(p): return signf(p.global_position.x) == side)
		row.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
		for i in row.size() - 1:
			pairs.append([row[i], row[i + 1]])
	return pairs

# World segments, parent head to bone head, for every bone whose name holds one of `words`.
func _table_segments(p, words: Array) -> Array:
	var sk: Skeleton3D = _table_skeleton(p)
	var out: Array = []
	if sk == null:
		return out
	for b in sk.get_bone_count():
		var bone_name := sk.get_bone_name(b).to_lower()
		var parent := sk.get_bone_parent(b)
		if parent < 0 or not words.any(func(w): return bone_name.contains(w)):
			continue
		out.append([sk.global_transform * _table_pose(sk, parent).origin,
			sk.global_transform * _table_pose(sk, b).origin, sk.get_bone_name(b)])
	return out

# The nearest each player's arms come to the neighbour's legs, both ways, over `seconds` of frames.
func _table_clear_pose(pairs: Array, pose: String, seconds: float) -> void:
	var best: Dictionary = {}
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		for pr in pairs:
			for dir in [[pr[0], pr[1]], [pr[1], pr[0]]]:
				var key := "%d>%d" % [dir[0].player_seat_position, dir[1].player_seat_position]
				for a in _table_segments(dir[0], TM_ARM):
					for l in _table_segments(dir[1], TM_LEG):
						var c := Geometry3D.get_closest_points_between_segments(a[0], a[1], l[0], l[1])
						var d := c[0].distance_to(c[1])
						if not best.has(key) or d < best[key][0]:
							best[key] = [d, a[2], l[2]]
		await get_tree().process_frame
	for key in best:
		say("MEASURE TMCLEAR %s %s arms>legs %s: %.3f m (%s to %s)" % [_tm_opt, pose, key, best[key][0], best[key][1], best[key][2]])
	if _tm_opt == "game" and _tm_spaced and not best.is_empty():
		var low: float = best.values().reduce(func(a, v): return minf(a, v[0]), INF)
		ok("Table Manners %s, rows spaced: every hand %.2f m or more from a neighbour's legs (nearest %.3f m, along the bones)" % [pose, TM_HAND_CLEAR, low],
			low >= TM_HAND_CLEAR, best)

func _table_peas(p) -> Array:
	return p.peas_on_plate.filter(func(x): return is_instance_valid(x) and x.is_visible_in_tree())

# Windowed: which of each player's peas a fallen player's body covers from the game's camera, by hiding that
# body for a frame and comparing each pea's pixel. Bodies cast no shadows for it, or a hidden body's shadow
# would count as cover. With PT_SHOTS, <seats>_peas.png marks every pea where it was looked for.
func _table_plates(mg, players: Array, dead: Array) -> void:
	if DisplayServer.get_name() == "headless":
		say("NOTE TMCLEAR: the plates need a window; skipped")
		return
	var cam: Camera3D = mg.get("camera") as Camera3D
	cam.current = true
	var shadows: Dictionary = {}
	for p in players:
		for g: GeometryInstance3D in p.get_node(TM_BODY).find_children("*", "GeometryInstance3D", true, false):
			shadows[g] = g.cast_shadow
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		await get_tree().process_frame
	var vp: Viewport = cam.get_viewport()
	var full: Image = vp.get_texture().get_image()
	var ratio: Vector2 = Vector2(full.get_size()) / vp.get_visible_rect().size
	var bounds := Rect2i(Vector2i.ZERO, full.get_size())
	say("TMCLEAR plates: image %s, viewport %s" % [full.get_size(), vp.get_visible_rect().size])
	var at := func(pea) -> Vector2i: return Vector2i(cam.unproject_position(pea.global_position) * ratio)
	var covered: Dictionary = {}
	var by: Dictionary = {}
	for s in dead:
		var body: Node3D = s.get_node(TM_BODY)
		body.visible = false
		for i in 4:
			await get_tree().process_frame
		var img: Image = vp.get_texture().get_image()
		body.visible = true
		for n in players:
			if n == s:
				continue
			for pea in _table_peas(n):
				var px: Vector2i = at.call(pea)
				if cam.is_position_behind(pea.global_position) or not bounds.has_point(px):
					continue
				var a: Color = full.get_pixelv(px)
				var b: Color = img.get_pixelv(px)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > TM_COVER_DIFF and _table_green(img, px, bounds):
					covered[pea] = true
					var key := "%d" % s.player_seat_position
					if not by.has(n):
						by[n] = {}
					by[n][key] = int(by[n].get(key, 0)) + 1
	for g in shadows:
		g.cast_shadow = shadows[g]
	for n in players:
		var peas: Array = _table_peas(n)
		var c: int = peas.filter(func(x): return covered.has(x)).size()
		var through: int = peas.filter(func(x): return covered.has(x) and _table_green(full, at.call(x), bounds)).size()
		say("MEASURE TMCLEAR %s plate %d%s: %d of %d peas covered from the camera by fallen players (%d still pea green), by seat %s" % [
			_tm_opt, n.player_seat_position, " (dead)" if dead.has(n) else "", c, peas.size(), through, str(by.get(n, {}))])
	var dir: String = OS.get_environment("PT_SHOTS")
	if not dir.is_empty():
		for n in players:
			for pea in _table_peas(n):
				var px: Vector2i = at.call(pea)
				if bounds.has_point(px):
					full.set_pixelv(px, Color.RED if covered.has(pea) else Color.YELLOW)
		full.save_png(dir.path_join("%d_%s_peas.png" % [players.size(), _tm_opt.replace("+", "-")]))

# With PT_SHOTS=<existing dir> in the environment, windowed: a still of each view, named
# <seats>_<pose>_<view>.png. The game's camera; the table from above; per side, one from over the table down onto the nearest pair's
# laps, and one above the row looking down. Names off but in the game's.
func _table_shots(mg, players: Array, pose: String) -> void:
	var dir: String = OS.get_environment("PT_SHOTS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var game_cam: Camera3D = mg.get("camera") as Camera3D
	var cam := Camera3D.new()
	cam.name = "TMClearCamera"
	mg.add_child(cam)
	var views: Array = [["game", null, null, 0.0]]
	# From above the table's middle, nearly straight down, so the plates across from each other line up on screen.
	var plate_zs: Array = players.map(func(p): return _table_plate(p).z)
	var table_mid := Vector3(0.0, _table_plate(players[0]).y, (plate_zs.max() + plate_zs.min()) / 2.0)
	views.append(["table", table_mid + Vector3(0.0, 5.0, 0.3), table_mid, 60.0])
	for side in [-1.0, 1.0]:
		var row: Array = players.filter(func(p): return signf(p.global_position.x) == side)
		if row.is_empty():
			continue
		row.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
		var knee := Vector3.ZERO
		for p in row:
			knee += _table_bone(p, "shin.L")
		knee /= row.size()
		var x: float = row[0].global_position.x
		var zs: Array = row.map(func(p): return p.global_position.z)
		var zmid: float = (zs[0] + zs[-1]) / 2.0
		var tag: String = "left" if side < 0.0 else "right"
		if row.size() >= 2:
			var near: int = 0
			for i in row.size() - 1:
				if zs[i] - zs[i + 1] < zs[near] - zs[near + 1]:
					near = i
			var zp: float = (zs[near] + zs[near + 1]) / 2.0
			views.append(["%s_pair" % tag, Vector3(x * 0.15, knee.y + 2.0, zp + 0.3), Vector3(x * 0.75, knee.y + 0.1, zp), 45.0])
		views.append(["%s_top" % tag, Vector3(x * 0.55, knee.y + 3.0, zmid + 0.4), Vector3(x * 1.05, knee.y, zmid), 75.0])
	var labels: Dictionary = {}
	for p in players:
		labels[p] = p.player_name_label.visible
	for v in views:
		for p in players:
			p.player_name_label.visible = labels[p] and v[1] == null
		if v[1] == null:
			game_cam.current = true
		else:
			cam.global_position = v[1]
			cam.look_at(v[2])
			cam.fov = v[3]
			cam.current = true
		for i in 4:
			await get_tree().process_frame
		var path: String = dir.path_join("%d_%s_%s_%s.png" % [players.size(), _tm_opt.replace("+", "-"), pose, v[0]])
		get_viewport().get_texture().get_image().save_png(path)
		say("TMCLEAR shot %s" % path)
	for p in players:
		p.player_name_label.visible = labels[p]
	game_cam.current = true
	cam.queue_free()

# The renders' staged shots (tmstage): this load's list, each entry caught in its order on a forced glance, with
# everyone else held still and the coach kept from glancing on his own; the round ends when the list is done.
# Each step logs its drawn frame, its place in a recording.
func _table_stage(mg, load_index: int) -> void:
	var groups: PackedStringArray = str(_launch["tmstage"]).split("/", false)
	if load_index >= groups.size():
		return
	var h = mg.coach_handler
	var coach = h.coach
	if not await _wait(func(): return mg.player_characters.size() >= 2 and mg.player_characters.values().all(func(p): return p.active), 90.0):
		say("NOTE TMSTAGE: the round never started")
		return
	var cams: PackedStringArray = str(_launch["tmcam"]).split("/")
	if load_index < cams.size() and cams[load_index] == "close":
		var cam := Camera3D.new()
		cam.name = "TMStageCamera"
		mg.add_child(cam)
		cam.global_position = TABLE_CLOSE_CAM
		cam.look_at(TABLE_CLOSE_AT)
		cam.fov = 50.0
		cam.current = true
	var state := {"free": [], "on": true}
	_table_hold(mg, state)
	say("TMSTAGE load %d: at drawn frame %d" % [load_index + 1, Engine.get_frames_drawn()])
	for step in groups[load_index].split(",", false):
		var bites: Array = Array(step.split("+", false))
		var seats: Array = bites.map(func(x): return int(x.get_slice("!", 0).trim_suffix("*")))
		var who: Array = seats.map(func(x): return _table_seat_player(mg, x))
		if who.has(null):
			say("NOTE TMSTAGE %s: a seat has no player; skipped" % step)
			continue
		if not await _wait(func(): return h.reading and not h.executing, 20.0):
			say("NOTE TMSTAGE %s: the coach never read again" % step)
			break
		h.timer.stop()
		await get_tree().create_timer(1.5).timeout
		var w := {}
		_table_watch(mg, seats, w)
		for i in who.size():
			if not bites[i].is_valid_int():
				_table_empty_plate(who[i])
		say("TMSTAGE %s: the paper drops at drawn frame %d" % [step, Engine.get_frames_drawn()])
		h.stop_reading_rpc.rpc()
		await get_tree().create_timer(0.7).timeout
		h.reading = false
		h.timer.start(1.0)
		# Freed and pressed in one frame: a bot let go any earlier starts a bite, and a press mid-bite does nothing.
		state["free"] = who
		for i in who.size():
			who[i].is_player_being_executed = false
			if bites[i].ends_with("*"):
				who[i].try_fork_in_mouth_rpc.rpc()
			else:
				who[i].try_fork_plate_rpc.rpc()
		await _wait(func(): return h.executing, 3.0)
		# Held until its own press, or the bot eats the last bite early; the build's freeze is kept for that press.
		state["free"] = []
		for i in who.size():
			if "!" in bites[i]:
				var after: String = bites[i].get_slice("!", 1)
				_table_stage_bite(who[i], float(after) if after.is_valid_float() else TM_LAST_BITE,
					who[i].is_player_being_executed, state, step)
			who[i].is_player_being_executed = true
		await _wait(func(): return h.reading and not h.executing, 15.0)
		h.timer.stop()
		w["stop"] = true
		var b: Array = w["bangs"]
		var held := ""
		if b.size() > 1:
			var marks := PackedStringArray()
			for back in [1500, 1200, 900, 600, 400, 200, 0]:
				var upto: Array = w["yaw"].filter(func(y): return y[0] <= b[1]["t"] - back)
				if not upto.is_empty():
					marks.append("-%.1f s %.0f/%.0f" % [back / 1000.0, upto[-1][1], upto[-1][2]])
			held = "; the barrel's yaw/pitch before the 2nd bang: " + ", ".join(marks)
		say("TMSTAGE %s: done at drawn frame %d; bangs %s, %.2f s apart%s; the elbow's largest turn in a frame %.0f degrees" % [step, Engine.get_frames_drawn(),
			str(b.map(func(x): return [x["seat"], x["miss"], x["clear"]])), (b[1]["t"] - b[0]["t"]) / 1000.0 if b.size() > 1 else 0.0, held, w["elbow_jump"]])
	await get_tree().create_timer(1.5).timeout
	state["on"] = false
	say("TMSTAGE load %d: done, the round ends at drawn frame %d" % [load_index + 1, Engine.get_frames_drawn()])
	for nid in mg.active_players.duplicate():
		mg._on_player_finished(nid)

func _table_stage_bite(p, after: float, frozen: bool, state: Dictionary, step: String) -> void:
	await get_tree().create_timer(after).timeout
	if not is_instance_valid(p):
		return
	state["free"] = state["free"] + [p]
	p.is_player_being_executed = frozen
	say("TMSTAGE %s: seat %d's last bite at drawn frame %d, %d of %d peas eaten, frozen %s" % [step, p.player_seat_position,
		Engine.get_frames_drawn(), p.num_of_peas_eaten, p.total_num_of_peas, frozen])
	p.try_fork_in_mouth_rpc.rpc()
	var ate := await _wait(func(): return not is_instance_valid(p) or p.num_of_peas_eaten >= p.total_num_of_peas, 1.0)
	say("TMSTAGE %s: the plate is %s at drawn frame %d" % [step, "empty" if ate else "not emptied", Engine.get_frames_drawn()])

# Every frame while staging, everyone but this step's players can't eat (the coach's own resume would free them).
func _table_hold(mg, state: Dictionary) -> void:
	while state["on"] and is_instance_valid(mg):
		for p in mg.player_characters.values():
			if is_instance_valid(p) and not p.is_dead and not state["free"].has(p):
				p.is_player_being_executed = true
		await get_tree().process_frame

# The Filter's tie renders (ftie=1). One second before the first round above 4 players ends, every station stops on a
# staged count: one lowest alone, the next two tied at the cut with 4 and 1 wrong sorts, the rest above; the
# pick is the build's own. Then the round's end as built, and the tied players' wrong sorts shown: a beside
# their counts on the board, b on a line under it, c on the tied stations' own counters once they have counted.
func _filter_tie(mg) -> void:
	if not await _wait(func(): return mg.active_players.size() > 4 and mg.countdown_counter > 1, 120.0):
		say("NOTE FTIE: no round above 4 players")
		return
	await _wait(func(): return mg.countdown_counter <= 1, 240.0)
	var ids: Array = mg.active_players.keys()
	ids.shuffle()
	var staged := {ids[0]: [3, 0], ids[1]: [7, 4], ids[2]: [7, 1]}
	for i in range(3, ids.size()):
		staged[ids[i]] = [9 + i, i % 3]
	var first := true
	while mg.countdown_counter > 0 and is_instance_valid(mg):
		for id in staged:
			var p = mg.active_players.get(id)
			if p != null:
				p.active = false
				p.valid_burns = staged[id][0]
				p.valid_recycles = 0
				p.ach_invalid_inputs = staged[id][1]
				if first:
					p.update_score_screen()
		first = false
		await get_tree().process_frame
	var name_of := func(id) -> String:
		return String(PlayerManager.player_presences[id].network_name) if PlayerManager.player_presences.has(id) else str(id)
	say("FTIE staged {name: [count, wrong]}: %s; the build's wrong sorts %s" % [str(staged.keys().map(func(id): return [name_of.call(id)] + staged[id])), str(mg._mp8_wrong)])
	var panel: Label = mg.get("_mp8_score_panel")
	if panel == null:
		say("NOTE FTIE: no score board")
		return
	var built: String = panel.text
	var head: String = NetworkManager.mp8_text("SCORE   ", "得分   ", "得分   ", "PUNTUACIÓN   ", "PUNTAJE   ")
	var tied: Array = [ids[1], ids[2]]
	# The game's counters count up for 2 s and hide at 4 s; every shot is taken on the final counts.
	await get_tree().create_timer(2.1).timeout
	await _filter_shot("none")
	var parts: PackedStringArray = built.replace("\n", "  ·  ").trim_prefix(head).split("  ·  ")
	for i in parts.size():
		for id in tied:
			if parts[i] == "%s %d" % [name_of.call(id), staged[id][0]]:
				parts[i] = "%s %d (%d WRONG)" % [name_of.call(id), staged[id][0], staged[id][1]]
	panel.text = mg._mp8_score_lines(head, parts)
	await _filter_shot("a_beside")
	panel.text = built + "\nTIE AT %d  ·  %s %d WRONG  ·  %s %d WRONG" % [staged[tied[0]][0], name_of.call(tied[0]), staged[tied[0]][1],
		name_of.call(tied[1]), staged[tied[1]][1]]
	await _filter_shot("b_line")
	panel.text = built
	for id in tied:
		for l: Label3D in mg.players[id].end_score_labels:
			l.text = "%d WRONG" % staged[id][1]
			l.visible = true
	await _filter_shot("c_station")
	# The build's own line arrives with the eliminations, once the pick is made, in the game's language.
	var tie_head: String = NetworkManager.mp8_text("TIE AT %d  ·  ", "%d 分平局  ·  ", "%d 分平手  ·  ", "EMPATE A %d  ·  ", "EMPATE A %d  ·  ")
	var tie_part: String = NetworkManager.mp8_text("%s %d WRONG", "%s 分错 %d 次", "%s 分錯 %d 次", "%s %d MAL", "%s %d MAL")
	var want: String = tie_head % staged[tied[0]][0] + "  ·  ".join([tie_part % [name_of.call(tied[0]), staged[tied[0]][1]],
		tie_part % [name_of.call(tied[1]), staged[tied[1]][1]]])
	var line_in: bool = await _wait(func(): return is_instance_valid(panel) and panel.text.split("\n")[-1] == want, 10.0)
	ok("The Filter: the built tie line under the board, the most wrong sorts first (%s)" % NetworkManager.mp8_locale(), line_in,
		[want, panel.text.c_escape() if is_instance_valid(panel) else ""])
	if line_in:
		await _filter_shot("built_line")
	await get_tree().create_timer(0.8).timeout
	for id in tied:
		for l: Label3D in mg.players[id].end_score_labels:
			l.visible = false
	await _wait(func(): return not mg.dead_players.is_empty(), 15.0)
	say("FTIE done; out this round: %s" % str(mg.dead_players.map(func(id): return name_of.call(id))))

func _filter_shot(tag: String) -> void:
	var dir: String = OS.get_environment("PT_SHOTS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await get_tree().process_frame
	var path: String = dir.path_join("%d_ftie_%s.png" % [PlayerManager.player_presences.size(), tag])
	get_viewport().get_texture().get_image().save_png(path)
	say("FTIE shot %s" % path)

# The Filter's rounds, over a whole match: run unattended (auto=2) to see one. Each round's pick is read
# right after the game makes it, on the server, before the crushes zero the victims' counts: above 4 players
# mp8_elim_slots says how many go out; at 4 or fewer one, as the game. Fewer out only on a tie at the cut.
# How long a chasing spider keeps its target while another player it could take is at least 3 m nearer. The
# game drops a target only for a player inside its 3 m proximity sphere. At 5-8, a build with the follow
# state's _mp8_retarget_nearer switches at that margin, so there it is a row, counting only the players that
# retarget may take (not chased by another device, not in throw grace). Sampled every 0.25 s on the server.
func _watch_spider_targets(mg, n: int) -> void:
	var devs: Array = mg.get("_mp8_devices") if mg.get("_mp8_devices") is Array and not mg.get("_mp8_devices").is_empty() else [mg.device]
	var st := {"chase": 0.0, "held": 0.0, "run": {}, "longest": 0.0, "worst_gap": 0.0}
	const STEP := 0.25
	const MARGIN := 3.1
	var fs = devs[0].state_machine.get_node_or_null("Follow") if not devs.is_empty() and is_instance_valid(devs[0]) else null
	var fixed: bool = n > 4 and fs != null and fs.has_method("_mp8_retarget_nearer")
	while is_instance_valid(mg) and mg.is_inside_tree() and not mg.active_players.is_empty():
		await get_tree().create_timer(STEP).timeout
		if not is_instance_valid(mg) or not mg.is_inside_tree():
			break
		for d in devs:
			if not is_instance_valid(d):
				continue
			var cur = d.state_machine.current_state
			var t = cur.get("target") if cur != null and String(cur.name) == "Follow" else null
			if not (t is SpineBreakerPlayer) or not is_instance_valid(t) or not t.active:
				st["run"][d] = 0.0
				continue
			var dt: float = d.global_position.distance_to(t.global_position)
			var dn: float = INF
			for p in mg.active_players.values():
				if not is_instance_valid(p) or p == t or not p.active or p.has_spine_breaker:
					continue
				if fixed and (mg.mp8_is_claimed_by_other(p, d) or mg.mp8_in_throw_grace(p, d)):
					continue
				dn = minf(dn, d.global_position.distance_to(p.global_position))
			st["chase"] += STEP
			if dn + MARGIN < dt:
				st["held"] += STEP
				st["run"][d] = st["run"].get(d, 0.0) + STEP
				st["longest"] = maxf(st["longest"], st["run"][d])
				st["worst_gap"] = maxf(st["worst_gap"], dt - dn)
			else:
				st["run"][d] = 0.0
	say("NOTE Spider targets at %d: chasing %.1f s in all; %.1f s of it (%.0f%%) with another player 3 m or more nearer than the target; the longest such stretch %.1f s; the target up to %.1f m farther than the nearest" % [
		n, st["chase"], st["held"], 100.0 * st["held"] / maxf(st["chase"], 0.001), st["longest"], st["worst_gap"]])
	if fixed and st["chase"] == 0.0:
		say("NOTE Spine Breaker at %d: no chase sampled before the minigame left (a layout lane); the retarget row needs full rounds" % n)
	elif fixed:
		ok("Spine Breaker at %d: the spider leaves its target for a takeable player 3 m nearer within one sample" % n,
			st["chase"] > 0.0 and st["longest"] <= STEP, [st["chase"], st["longest"]])

# A staging, no row. Debris Platforms' bots die within about 20 s, so a round never shows the pool running dry
# or a late round. Here every player is held: its fall check is off and it is put back over its deck if it
# drops below it, and no deck collapses (each logs when it would have: over its own collapse_after, 3 in the
# scene, for 0.5 s), so decks hold more cubes than any real round allows. From DH_FIRST s into play one player
# at a time is taken out through the game's own path, every `dhold` s, alternately its deck collapsing under it
# (its cubes fall to the catcher) and a fall with the deck left standing (its cubes stay there), down to 2;
# DH_LAST s later the hold ends. Per player count left, each living deck's drops a minute, its mean and most
# cubes, and the share of time it would have collapsed.
var _debris_held := false
const DH_FIRST := 30.0
const DH_LAST := 40.0
const DH_STEP := 0.25
func _debris_hold(mg, n: int) -> void:
	if not await _wait(func(): return is_instance_valid(mg) and mg.junk_handler.active and mg.players.size() == n, 120.0):
		say("NOTE Debris hold: play never started")
		return
	var h = mg.junk_handler
	var every: float = float(_launch["dhold"])
	var decks: Dictionary = {}
	for nid in mg.players:
		decks[nid] = mg.platforms[mg._mp8_nearest_platform(mg.players[nid].global_position)] if mg.has_method("_mp8_nearest_platform") else _nearest_deck(mg, mg.players[nid].global_position)
	var collapse_at: Dictionary = {}
	for d in mg.platforms:
		collapse_at[d] = d.collapse_after
		d.collapse_after = 999
	for nid in mg.players:
		mg.players[nid].fall_cast.enabled = false
	var alive: Array = mg.players.keys()
	alive.shuffle()
	var t0: int = Time.get_ticks_msec()
	var next_out: float = DH_FIRST
	var end_at: float = INF
	var kills := 0
	var was_active := {}
	for k in h.junk_instances:
		was_active[k] = h.junk_instances[k].active
	var phase := {}
	var over_t := {}
	var stats := {}
	var recycled0: int = int(h.get("mp8_stuck_recycled")) if h.get("mp8_stuck_recycled") != null else 0
	say("NOTE Debris hold at %d: every %.0f s from %.0f s, rules %s" % [n, every, DH_FIRST, "extended" if NetworkManager.mp8_room_extended() else "game"])
	while is_instance_valid(mg) and mg.is_inside_tree():
		await get_tree().create_timer(DH_STEP, false).timeout
		if not is_instance_valid(mg) or not mg.is_inside_tree():
			break
		var t: float = (Time.get_ticks_msec() - t0) / 1000.0
		var k_alive: int = alive.size()
		var st: Dictionary = stats.get(k_alive, {"t": 0.0, "drops": 0, "deck_s": 0.0, "cubes": 0.0, "most": 0, "over": 0.0, "active": 0.0, "collapses": 0})
		st["t"] += DH_STEP
		# New drops: cubes active now that weren't, credited to the nearest living deck
		for k in h.junk_instances:
			var c = h.junk_instances[k]
			var on: bool = is_instance_valid(c) and c.active
			if on and not was_active.get(k, false):
				st["drops"] += 1
			was_active[k] = on
			if on:
				st["active"] += DH_STEP
		for nid in alive:
			var d = decks[nid]
			var p = mg.players.get(nid)
			var c: int = int(d.junk_on_platform)
			st["deck_s"] += DH_STEP
			st["cubes"] += c * DH_STEP
			st["most"] = maxi(st["most"], c)
			if c > int(collapse_at[d]):
				over_t[nid] = over_t.get(nid, 0.0) + DH_STEP
				st["over"] += DH_STEP
				if over_t[nid] >= 0.5 and over_t[nid] - DH_STEP < 0.5:
					st["collapses"] += 1
			else:
				over_t[nid] = 0.0
			if p != null and is_instance_valid(p) and p.global_position.y < d.global_position.y - 2.0:
				p.global_position = d.global_position + Vector3.UP * 1.5
				p.velocity = Vector3.ZERO
		stats[k_alive] = st
		if t >= next_out and k_alive > 2:
			var nid = alive.pop_back()
			var p = mg.players[nid]
			p.fall_cast.enabled = true
			if kills % 2 == 0:
				decks[nid].collapse_rpc.rpc()
				say("NOTE Debris hold at %d, t=%.1f s: %s out, its deck collapsing (%d cubes on it)" % [n, t, p.name, decks[nid].junk_on_platform])
			else:
				p.fall_rpc.rpc()
				say("NOTE Debris hold at %d, t=%.1f s: %s out, falling, its deck left (%d cubes on it)" % [n, t, p.name, decks[nid].junk_on_platform])
			kills += 1
			next_out = t + every
			if alive.size() == 2:
				end_at = t + DH_LAST
		if t >= end_at:
			break
	var recycled: int = (int(h.get("mp8_stuck_recycled")) if h.get("mp8_stuck_recycled") != null else 0) - recycled0
	var ks: Array = stats.keys()
	ks.sort()
	ks.reverse()
	for k_alive in ks:
		var st: Dictionary = stats[k_alive]
		var per_deck_min: float = st["drops"] / maxf(st["deck_s"], 0.001) * 60.0
		say("NOTE Debris hold at %d, %d alive for %.0f s: %.1f drops a living deck a minute; cubes on a living deck mean %.1f, most %d; over the collapse count %.0f%% of the time, %d would-be collapses; %.1f cubes active on average" % [
			n, k_alive, st["t"], per_deck_min, st["cubes"] / maxf(st["deck_s"], 0.001), st["most"], 100.0 * st["over"] / maxf(st["deck_s"], 0.001), st["collapses"], st["active"] / maxf(st["t"], 0.001)])
	say("NOTE Debris hold at %d: done, %d made of %d, %d taken back by a recycle (on builds that have one)" % [n, h.counter, _debris_pool_size(h), recycled])
	if is_instance_valid(mg):
		for d in mg.platforms:
			d.collapse_after = collapse_at[d]
		for nid in alive:
			if mg.players.has(nid) and is_instance_valid(mg.players[nid]):
				mg.players[nid].fall_cast.enabled = true
		# One more out ends the round through the game's scoring
		if alive.size() >= 2 and mg.players.has(alive[0]):
			decks[alive[0]].collapse_rpc.rpc()

# A measurement, no row. A tick's drops are the pool before it, plus the cubes that went into it since (the catcher,
# and Extended's recycle of still cubes where the build has one), minus the pool after it, plus the cubes made; a
# cube caught and dropped again between two ticks counts, which comparing active flags between samples misses (the
# flag count is logged beside it). Per tick a DW line; per death a DW line; when the round leaves, per number of
# living decks, the drops a living deck a minute and the mean cubes on a living deck, the first 10 s apart.
# With dfall, a player whose deck stands is put back over it when it drops, its fall check off, so players go out
# only by their deck collapsing under the press; after DF_RELEASE s of play every player can fall again.
const DF_RELEASE := 180.0
var _dwatch_round := 0
func _debris_watch(mg) -> void:
	var h = mg.junk_handler
	if h.timer == null or h.junk_catcher == null:
		say("NOTE dwatch: no drop timer or catcher")
		return
	_dwatch_round += 1
	var rnd: int = _dwatch_round
	var n: int = PlayerManager.player_presences.size()
	var hold: bool = _launch.get("dfall", false)
	var st := {"pool": 0, "made": 0, "in": 0, "rec": 0, "last_ms": -1, "was": {}, "fallen": {}, "hooked": {}, "decks": {},
		"buckets": {}, "falls": 0, "crushes": 0, "released": false, "play": 0.0}
	var recycled := func() -> int:
		var r = h.get("mp8_stuck_recycled")
		return int(r) if r != null else 0
	var map_players := func():
		for nid in mg.players:
			if not st["decks"].has(nid) and h.spawn_points.has(nid):
				st["decks"][nid] = _nearest_deck(mg, h.spawn_points[nid])
			if st["hooked"].has(nid):
				continue
			st["hooked"][nid] = true
			var p = mg.players[nid]
			p.event_fallen.connect(func(_by): st["fallen"][nid] = true)
			p.emit_died.connect(func(_id):
				var how: String = "fall" if st["fallen"].has(nid) else "crush"
				st["falls" if how == "fall" else "crushes"] += 1
				say("DW n=%d r=%d el=%.1f died %s by %s, living %d" % [n, rnd, h.elapsed, p.name, how, h.spawn_points.size()]))
	h.junk_catcher.body_entered.connect(func(b):
		if b is RigidBody3D and b.has_method("reset_rpc"):
			st["in"] += 1)
	h.timer.timeout.connect(func():
		if not is_instance_valid(mg) or not mg.is_inside_tree():
			return
		map_players.call()
		var now: int = Time.get_ticks_msec()
		var pool: int = h.caught_junk.size()
		var rec: int = recycled.call()
		var rec_d: int = rec - st["rec"] if rec >= st["rec"] else rec
		var drops: int = st["pool"] + st["in"] + rec_d - pool + (h.counter - st["made"])
		var flag := 0
		var was := {}
		for k in h.junk_instances:
			var c = h.junk_instances[k]
			was[k] = is_instance_valid(c) and c.active
			if was[k] and not st["was"].get(k, false):
				flag += 1
		var living: int = h.spawn_points.size()
		var dt: float = (now - st["last_ms"]) / 1000.0 if st["last_ms"] >= 0 else float(h.spawn_interval)
		var cubes: Array = []
		for nid in h.spawn_points:
			var d = st["decks"].get(nid)
			cubes.append(int(d.junk_on_platform) if d != null else -1)
		var down: int = mg.platforms.filter(func(d): return not d.visible).size()
		var key = "spin" if h.elapsed < h.time_to_spawn_interval_limit else living
		var b: Dictionary = st["buckets"].get(key, {"ticks": 0, "drops": 0, "deck_s": 0.0, "cubes": 0, "samples": 0})
		b["ticks"] += 1
		b["drops"] += drops
		b["deck_s"] += living * dt
		for c in cubes:
			if c >= 0:
				b["cubes"] += c
				b["samples"] += 1
		st["buckets"][key] = b
		say("DW n=%d r=%d el=%.2f dt=%.2f living=%d drops=%d flag=%d pool=%d made=%d in=%d rec=%d down=%d cubes=%s" % [
			n, rnd, h.elapsed, dt, living, drops, flag, pool, h.counter, st["in"], rec_d, down, str(cubes)])
		st["pool"] = pool
		st["made"] = h.counter
		st["in"] = 0
		st["rec"] = rec
		st["last_ms"] = now
		st["was"] = was
		st["play"] = h.elapsed)
	var frame := func():
		if not is_instance_valid(mg) or not mg.is_inside_tree():
			return
		map_players.call()
		if not hold or st["released"] or not h.active:
			return
		if h.elapsed >= DF_RELEASE:
			st["released"] = true
			for p in mg.players.values():
				if is_instance_valid(p):
					p.fall_cast.enabled = true
			say("DW n=%d r=%d el=%.1f hold released, living %d" % [n, rnd, h.elapsed, h.spawn_points.size()])
			return
		for nid in h.spawn_points:
			var p = mg.players.get(nid)
			var d = st["decks"].get(nid)
			if p == null or d == null or not is_instance_valid(p):
				continue
			p.fall_cast.enabled = not d.visible
			if d.visible and p.global_position.y < d.global_position.y - 2.0:
				p.global_position = d.global_position + Vector3.UP * 1.5
				p.velocity = Vector3.ZERO
	get_tree().process_frame.connect(frame)
	mg.tree_exiting.connect(func():
		get_tree().process_frame.disconnect(frame)
		var keys: Array = st["buckets"].keys().filter(func(k): return k is int)
		keys.sort()
		keys.reverse()
		if st["buckets"].has("spin"):
			keys.push_front("spin")
		for k in keys:
			var b: Dictionary = st["buckets"][k]
			say("NOTE dwatch at %d, round %d, %s: %d ticks over %.0f deck-s, %.1f drops a living deck a minute, %.1f cubes on a living deck" % [
				n, rnd, "the first 10 s" if k is String else "%d living" % k, b["ticks"], b["deck_s"],
				b["drops"] / maxf(b["deck_s"], 0.001) * 60.0, float(b["cubes"]) / maxi(b["samples"], 1)])
		say("NOTE dwatch at %d, round %d: %.0f s of play, %d out by a collapse, %d by a fall%s" % [
			n, rnd, st["play"], st["crushes"], st["falls"], ", held" if hold else ""]))

func _nearest_deck(mg, pos: Vector3):
	var best = null
	var bd := INF
	for d in mg.platforms:
		var dd: float = Vector2(d.global_position.x - pos.x, d.global_position.z - pos.z).length()
		if dd < bd:
			bd = dd
			best = d
	return best

# The cubes a round may make: Extended's `mp8_supply` once its first tick has set it, else `max_junk`.
func _debris_pool_size(h) -> int:
	var supply = h.get("mp8_supply")
	return supply if supply is int and supply > 0 else h.max_junk

# A measurement, no row: at each drop tick, how many drop points got a cube. Once the round's cubes are all made,
# a cube comes back only through the catcher (or a build's recycle), so a tick drops only what came back: to the
# first points in spawn_points' order, or from mp8_feed_start's deck on where the handler rotates it. Which points
# those were is that rule, not a reading. Connected after the handler's own timeout.
func _watch_debris_drops(mg, n: int) -> void:
	var h = mg.get("junk_handler")
	if h == null or h.timer == null:
		say("NOTE Debris drops: no junk handler")
		return
	var st := {"was": {}, "ticks": 0, "short": 0, "worst": 0, "last": {}, "gap": {}, "t0": Time.get_ticks_msec()}
	var sample := func():
		var was := {}
		for k in h.junk_instances:
			var c = h.junk_instances[k]
			was[k] = is_instance_valid(c) and c.active
		st["was"] = was
	h.timer.timeout.connect(func():
		var now: int = Time.get_ticks_msec()
		var got: int = 0
		for k in h.junk_instances:
			var c = h.junk_instances[k]
			if is_instance_valid(c) and c.active and not st["was"].get(k, false):
				got += 1
		var ids: Array = h.spawn_points.keys()
		var fs = h.get("mp8_feed_start")
		if fs != null and int(fs) > 0 and not ids.is_empty():
			var s0: int = (int(fs) - 1) % ids.size()
			ids = ids.slice(s0) + ids.slice(0, s0)
		var fed: Array = ids.slice(0, got)
		for nid in ids:
			if fed.has(nid):
				if st["last"].has(nid):
					st["gap"][nid] = maxf(st["gap"].get(nid, 0.0), (now - st["last"][nid]) / 1000.0)
				st["last"][nid] = now
		st["ticks"] += 1
		var short: int = maxi(0, ids.size() - got)
		if short > 0:
			st["short"] += 1
			st["worst"] = maxi(st["worst"], short)
		say("NOTE Debris drops at %d, t=%.1f s: %d points, %d dropped, %d without; made %d of %d, %d back in the pool" % [
			n, (now - st["t0"]) / 1000.0, ids.size(), got, short, h.counter, _debris_pool_size(h), h.caught_junk.size()])
		sample.call())
	sample.call()
	# Online at 5-8 the host resends a cube only once it moves; per physics frame, how far each cube resting
	# over the last 0.5 s (under 1 cm) moved and turned since the frame before, and how many cubes the host sent.
	# The send rule at three thresholds (moved m, turned rad), each with its own last-sent transforms; 0.5 s refresh.
	var rules := [[0.001, 0.002], [0.005, 0.0087], [0.01, 0.0175]]
	var js := {"prev": {}, "ref": {}, "ref_at": 0, "frames": 0, "active": 0, "sent": 0, "rest_d": [], "rest_a": [],
		"rule_last": [{}, {}, {}], "rule_ms": [{}, {}, {}], "rule_sent": [0, 0, 0]}
	var jitter := func():
		if not is_instance_valid(h) or not h.active:
			return
		var now: int = Time.get_ticks_msec()
		var renew: bool = now >= js["ref_at"]
		js["frames"] += 1
		var last_sent = h.get("mp8_junk_last_sent")
		if last_sent != null:
			js["sent"] += int(last_sent)
		for k in h.junk_instances:
			var c = h.junk_instances[k]
			if not (is_instance_valid(c) and c.active):
				js["prev"].erase(k)
				js["ref"].erase(k)
				for r in rules.size():
					js["rule_last"][r].erase(k)
				continue
			js["active"] += 1
			var t: Transform3D = c.global_transform
			for r in rules.size():
				var lt: Dictionary = js["rule_last"][r]
				var lm: Dictionary = js["rule_ms"][r]
				if lt.has(k) and now - lm[k] < 500 and t.origin.distance_to(lt[k].origin) < rules[r][0] \
						and t.basis.get_rotation_quaternion().angle_to(lt[k].basis.get_rotation_quaternion()) < rules[r][1]:
					continue
				lt[k] = t
				lm[k] = now
				js["rule_sent"][r] += 1
			if c.held_by == null and c.visible and js["prev"].has(k) and js["ref"].has(k) and t.origin.distance_to(js["ref"][k]) < 0.01:
				var pt: Transform3D = js["prev"][k]
				js["rest_d"].append(t.origin.distance_to(pt.origin))
				js["rest_a"].append(t.basis.get_rotation_quaternion().angle_to(pt.basis.get_rotation_quaternion()))
			js["prev"][k] = t
			if renew or not js["ref"].has(k):
				js["ref"][k] = t.origin
		if renew:
			js["ref_at"] = now + 500
	get_tree().physics_frame.connect(jitter)
	await _wait(func(): return not is_instance_valid(mg) or not mg.is_inside_tree() or not h.active and st["ticks"] > 0, 600.0)
	get_tree().physics_frame.disconnect(jitter)
	var pct := func(a: Array, q: float) -> float:
		if a.is_empty():
			return 0.0
		var b := a.duplicate()
		b.sort()
		return b[mini(b.size() - 1, int(q * b.size()))]
	say("NOTE Debris cube sends at %d by rule (moved m, turned rad), of %d active cube-frames: %s" % [n, js["active"],
		", ".join(range(rules.size()).map(func(r): return "%s %d" % [str(rules[r]), js["rule_sent"][r]]))])
	say("NOTE Debris cube motion at %d: %d frames, %d active cube-frames, %s sent; resting cube-frames %d, per frame moved p50 %.5f p99 %.5f max %.5f m, turned p50 %.5f p99 %.5f max %.5f rad" % [
		n, js["frames"], js["active"], str(js["sent"]), js["rest_d"].size(),
		pct.call(js["rest_d"], 0.5), pct.call(js["rest_d"], 0.99), pct.call(js["rest_d"], 1.0),
		pct.call(js["rest_a"], 0.5), pct.call(js["rest_a"], 0.99), pct.call(js["rest_a"], 1.0)])
	var end: int = Time.get_ticks_msec()
	for nid in st["last"]:
		if h.spawn_points.has(nid):
			st["gap"][nid] = maxf(st["gap"].get(nid, 0.0), (end - st["last"][nid]) / 1000.0)
	var gaps: Array = st["gap"].values()
	say("NOTE Debris drops at %d, summary: %d ticks, %d with points left out (at most %d at once); the longest wait between drops at one point %.1f s" % [
		n, st["ticks"], st["short"], st["worst"], gaps.max() if not gaps.is_empty() else 0.0])

func _watch_filter_rounds(mg, n: int) -> void:
	if mg.get("_mp8_rounds_played") == null:
		say("NOTE The Filter: no _mp8_rounds_played in this build; the round checks skipped")
		return
	var rounds: Array = []
	mg.player_item_queues_cleared.connect(_on_filter_pick.bind(mg, n, rounds))
	mg.player_scores_finalized.connect(_on_filter_scores.bind(n, rounds))
	if n > 4:
		_unawaited("The Filter board blanked after each round's end", _blank_filter_board.bind(mg))

# Each presence's suit colour, as the lobby gave it, on its model in the minigame: the game's own texture for
# the game's colours, More Cosmetics' recolour for its own (the assigner paints a name it doesn't know blue).
func _check_suits_worn(mg, presences: Array) -> void:
	var models := func() -> Array:
		return [] if not is_instance_valid(mg) else mg.find_children("*", "", true, false).filter(func(c):
			return c.get("customization_assigner") is CustomizationAssigner and c.get("player_presence") != null)
	await _wait(func(): return models.call().size() >= presences.size(), 60.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var api = _loader.registry("more_cosmetics").get("api")
	var ours: Dictionary = api.catalog.COLORS if api != null else {}
	var wrong: Array = []
	var worn := {}
	for m in models.call():
		var a: CustomizationAssigner = m.customization_assigner
		var want: String = str(m.player_presence.customization[2])
		var tex = a.character_material.albedo_texture if a.character_material != null else null
		var good: bool = a.assigned_suit_color == want and tex != null
		# Duck Hunt's hunter assigns no suit: its colour is only on its first-person hands' override.
		if m.has_method("initialize_hunter_rpc"):
			var hm = m.hand_meshes[0] if not m.hand_meshes.is_empty() else null
			var mat = hm.get_surface_override_material(0) if hm != null else null
			tex = mat.albedo_texture if mat != null else null
			good = tex != null
		if good and ours.has(want):
			good = tex != a.suit_texture_blue and tex != a.suit_texture_cutoff_blue
		elif good:
			good = tex == a.get_suit_texture(want)
		worn[m.player_presence.network_id] = true
		if not good:
			wrong.append([m.player_presence.network_name, want, a.assigned_suit_color, tex.resource_path if tex != null else null])
	var missing: Array = presences.filter(func(p): return not worn.has(p.network_id)).map(func(p): return p.network_name)
	ok("every presence's suit colour on its model in the minigame, ours recoloured, not the blue fallback",
		wrong.is_empty() and missing.is_empty(), [wrong, missing, presences.map(func(p): return p.customization[2])])

# The board is sent at a round's end and again at its cut: blanked 0.5 s after each end, once the end's board
# has landed, so the cut's check in _on_filter_pick sees only the second send.
func _blank_filter_board(mg) -> void:
	var gone := func() -> bool: return not is_instance_valid(mg) or not mg.is_inside_tree() or mg.finished
	while not gone.call():
		var on := func() -> bool: return not gone.call() and mg.active_players.values().any(func(p): return p.active)
		if not await _wait(func(): return gone.call() or on.call(), 120.0) or gone.call():
			return
		if not await _wait(func(): return not on.call(), 120.0) or gone.call():
			return
		await get_tree().create_timer(0.5).timeout
		if is_instance_valid(mg) and mg.get("_mp8_score_panel") is Label:
			mg._mp8_score_panel.text = ""

# One round's pick: rounds holds [slots, out] per round so far, shared with _on_filter_scores.
func _on_filter_pick(mg, n: int, rounds: Array) -> void:
	var out: Array = mg.dead_players.slice(rounds.reduce(func(a, r): return a + r[1], 0))
	var scores := {}
	for id in mg.active_players.keys():
		scores[id] = mg.active_players[id].valid_burns + mg.active_players[id].valid_recycles
	var played: int = mg._mp8_rounds_played if n > 4 else rounds.size() + 1
	var slots: int = mg.mp8_elim_slots(scores.size(), played - 1) if n > 4 else 1
	var rest: Array = scores.keys().filter(func(id): return not out.has(id))
	var low_out: int = out.map(func(id): return scores[id]).max() if not out.is_empty() else -1
	var low_rest: int = rest.map(func(id): return scores[id]).min() if not rest.is_empty() else 1 << 30
	var tied_cut: bool = low_rest > 0 and rest.filter(func(id): return scores[id] == low_rest).size() > slots - out.size()
	ok("The Filter round %d at %d: %d of %d slots out, none above a survivor%s" % [rounds.size() + 1, n, out.size(), slots,
		"" if out.size() == slots else ", a tie at the cut"],
		out.size() <= slots and low_out <= low_rest and (out.size() == slots or tied_cut), [out, scores])
	# The tie rule: anyone out at a survivor's score above zero had more wrong sorts that round than every such
	# survivor; zeros go at random.
	var wrong = mg.get("_mp8_wrong") if n > 4 else null
	if wrong is Dictionary:
		var split_ok: bool = true
		for x in out:
			for y in rest:
				if scores[x] > 0 and scores[x] == scores[y] and int(wrong.get(x, 0)) <= int(wrong.get(y, 0)):
					split_ok = false
		ok("The Filter round %d at %d: a tie at the cut split by wrong sorts only" % [rounds.size() + 1, n],
			split_ok, [out, scores, wrong])
	rounds.append([slots, out.size()])
	if n > 4:
		var board = mg.get("_mp8_score_panel")
		var text: String = board.text if board is Label else ""
		ok("The Filter round %d at %d: the board sent again at the cut, with every count the pick used" % [rounds.size(), n],
			not text.is_empty() and scores.values().all(func(c): return text.contains(str(c))), [text.c_escape(), scores])
		for i in out.size():
			_unawaited("The Filter aim", _check_filter_aim.bind(mg, out[i], 1.3 + 3.0 * i))
		if out.size() > 1:
			_unawaited("The Filter turn", _check_filter_turn.bind(mg))

func _on_filter_scores(player_scores: Dictionary, n: int, rounds: Array) -> void:
	var pts: Array = player_scores.values()
	pts.sort()
	var want: Array = range(n - 1)
	want.append(n)
	var ties: int = rounds.filter(func(r): return r[1] < r[0]).size()
	ok("The Filter at %d: %d rounds (%d with fewer out on a tie), [slots, out] %s" % [n, rounds.size(), ties, rounds],
		ties > 0 or rounds.size() == (4 if n > 4 else n - 1), rounds)
	ok("The Filter at %d: placements distinct, the survivor at %d" % [n, n], pts == want, pts)

# The Filter's aimed looks above 4 seats: once every view has turned to a victim (1.07 s after its camera
# call: at the pick, then 3 s apart), its console top is near the middle of every other player's camera.
func _check_filter_aim(mg, victim: int, wait: float) -> void:
	var players: Array = mg.player_parent_node.get_children().filter(func(c): return c.get("camera") is Camera3D)
	var target = mg.players.get(victim)
	if players.is_empty() or target == null:
		ok("The Filter: the first victim and the views are there to check the aim", false, [victim, players.size()])
		return
	# Before 0.16.0 the build has no aim point; the same 2.6 m is used, so an older build fails here.
	var tweened: bool = target.has_method("_mp8_tween_look")
	var height: float = target.MP8_LOOK_HEIGHT if tweened else 2.6
	var point: Vector3 = target.global_transform * Vector3(0.0, height, mg.mp8_station_radial())
	await get_tree().create_timer(wait).timeout
	var off: Array = []
	for p in players:
		if p == target or not is_instance_valid(p):
			continue
		var cam: Camera3D = p.camera
		var size: Vector2 = cam.get_viewport().get_visible_rect().size
		var at: Vector2 = cam.unproject_position(point) / size
		if cam.is_position_behind(point) or absf(at.x - 0.5) > 0.12 or absf(at.y - 0.5) > 0.12:
			off.append("seat %d sees it at (%.2f, %.2f)%s" % [p.active_seat_index, at.x, at.y, " behind" if cam.is_position_behind(point) else ""])
	ok("The Filter: %d views aimed at seat %d's console" % [players.size() - 1, target.active_seat_index], off.is_empty(), off)
	# The victim's own view holds "look self"'s pose and zoom, sampled where the build samples it.
	var a: Animation = target.anim_camera_movement.get_animation("look self")
	var held: float = target.MP8_LOOK_HELD if tweened else 2.4
	var want_rot: Vector3 = a.value_track_interpolate(a.find_track(^"camera parent/camera sub parent:rotation", Animation.TYPE_VALUE), held)
	var want_fov: float = a.value_track_interpolate(a.find_track(^"camera parent/camera sub parent/Camera3D:fov", Animation.TYPE_VALUE), held)
	var rot: Vector3 = target.camera.get_parent().rotation
	var fov: float = target.camera.fov
	var d: Vector3 = (rot - want_rot).abs()
	ok("The Filter: seat %d's own view holds look self's pose and zoom" % target.active_seat_index,
		maxf(d.x, maxf(d.y, d.z)) < 0.05 and absf(fov - want_fov) < 0.5, [rot, want_rot, fov, want_fov])

# Every station the same above 4 seats: a frame at each of the 8 seats, each in the same place against its
# seat's press, no other frame's housing through its pusher, and no belt or last slot on another seat's belt; on the
# couch a light of its own at each seat, all alike, each tile's eye moved 1.2 m sideways, the fov kept horizontal at
# 5-6 and vertical at 7-8, and at 5-6 no side seat's player in a tile.
func _check_filter_stations(mg, n: int) -> void:
	var presses: Array = mg.presses.filter(func(p): return p != null)
	var root: Node = mg.find_child("burn recycle visuals final", true, false)
	var frames: Array = [] if root == null else root.get_children().filter(
		func(c): return c is Node3D and c.visible and String(c.name).begins_with("conveyor control panel main parent"))
	var frame_at: Array = frames.map(func(f): return _filter_mesh_centre(f))
	ok("The Filter at %d: a frame at each of the 8 seats, alike" % n, _filter_one_per_press(frame_at, presses),
		[frames.size(), presses.size()])
	# Uncut, a frame's housing runs on to the outer wall, through the next added seat's pusher (_mp8_cut_housing).
	var crossed: Array = []
	var housings: int = frames.reduce(func(k, f): return k + f.find_children("conveyor frame*", "MeshInstance3D", true, false).size(), 0)
	for p in mg.players.values():
		var inv: Transform3D = p.global_transform.affine_inverse()
		# Its own frame is the one whose static piston sits on the player's own.
		var at: Vector3 = _filter_mesh_centre(p.piston)
		var own = null
		var own_d: float = INF
		for f in frames:
			for m in f.find_children("piston*", "MeshInstance3D", true, false):
				var d: float = _filter_mesh_centre(m).distance_to(at)
				if d < own_d:
					own_d = d
					own = f
		for f in frames:
			if f == own:
				continue
			for h in f.find_children("conveyor frame*", "MeshInstance3D", true, false):
				if _filter_tris_hit(h, inv, FILTER_PUSHER_ZONE):
					crossed.append("seat %d: %s" % [p.active_seat_index, f.name])
	ok("The Filter at %d: no other station's housing through a seat's pusher" % n,
		crossed.is_empty() and housings == 8 and mg.players.size() == n, [housings, mg.players.size(), crossed])
	# A conveyor's tail at 45 degrees reaches the next seat: its belt, in the same plane, flashes against that seat's,
	# and its last slot lands on that seat's belt (MP8_SLOT_COUNT).
	var belts: Array = mg.belts.filter(func(b): return b != null and b.mesh != null)
	var overlaps: Array = []
	for i in belts.size():
		for j in range(i + 1, belts.size()):
			if _filter_tris_hit(belts[i], belts[j].global_transform.affine_inverse(), belts[j].mesh.get_aabb()):
				overlaps.append("%s / %s" % [belts[i].name, belts[j].name])
	ok("The Filter at %d: no two stations' belts overlap" % n, overlaps.size() == 0 and belts.size() == 8, [belts.size(), overlaps])
	var landed: Array = []
	for p in mg.players.values():
		var end: Vector3 = p.item_positions[-1].global_position
		for b in belts:
			if b != p.active_belt and b.mesh.get_aabb().grow(0.3).has_point(b.global_transform.affine_inverse() * end):
				landed.append("seat %d on %s" % [p.active_seat_index, b.name])
	ok("The Filter at %d: every seat's last slot is off the other seats' belts" % n, landed.is_empty(), landed)
	if GameManager.local_game:
		# The room's own lights (the minigame's children and the clientside set), not the players' penalty lights.
		var lights: Array = (mg.get_children() + mg.clientside_visuals_parent.get_children()).filter(
			func(l): return l is OmniLight3D and l.is_visible_in_tree() and Vector2(l.global_position.x, l.global_position.z).length() > 5.0)
		var energies: Array = lights.map(func(l): return snappedf(l.light_energy, 0.01))
		ok("The Filter at %d: a station light at each of the 8 seats, alike" % n,
			_filter_one_per_press(lights.map(func(l): return l.global_position), presses) and energies.all(func(e): return e == energies[0]),
			[lights.size(), energies])
		var want: float = 1.2 if n >= 5 else 0.0
		var shifts: Array = mg.players.values().map(func(p): return p.local_camera.h_offset)
		ok("The Filter at %d: every tile's view shifted %.1f" % [n, want], shifts.all(func(h): return is_equal_approx(h, want)), shifts)
		var aspect: int = Camera3D.KEEP_WIDTH if n <= 6 else Camera3D.KEEP_HEIGHT
		var aspects: Array = mg.players.values().map(func(p): return p.local_camera.keep_aspect)
		ok("The Filter at %d: every tile keeps its %s fov" % [n, "horizontal" if n <= 6 else "vertical"],
			aspects.all(func(a): return a == aspect), aspects)
		if n <= 6:
			_unawaited("The Filter no neighbour", _check_filter_no_neighbour.bind(mg, n))

# At 5-6 no tile has a side seat's player in view, measured at two points, each neighbour's head (the hat bone)
# and body centre, against the tile camera's horizontal view at the real tile's aspect (960x540 3D in 3x2), since a
# headless window's tiles have another shape. h_offset moves the eye sideways in camera space. Read once play has
# begun, when the tile cameras follow their players, so the shift and fov are read again there too.
func _check_filter_no_neighbour(mg, n: int) -> void:
	var row: String = "The Filter at %d: no side seat's head or body centre in a tile, in play" % n
	var playing: bool = await _wait(func(): return is_instance_valid(mg) and mg.players.values().any(
		func(p): return is_instance_valid(p) and p.valid_burns + p.valid_recycles > 0), 60.0)
	if not playing or not is_instance_valid(mg):
		ok(row, false, "play never started")
		return
	var lens: Array = mg.players.values().map(func(p): return [snappedf(p.local_camera.h_offset, 0.01), p.local_camera.keep_aspect])
	ok("The Filter at %d: in play, every tile still shifted 1.2 with its horizontal fov" % n,
		lens.all(func(l): return is_equal_approx(l[0], 1.2) and l[1] == Camera3D.KEEP_WIDTH), lens)
	# Called on the script, not the class name, so this file still compiles on the game alone (no mp8_layout there).
	var handler_script: Script = mg.local_handler.get_script()
	var tile: Vector2 = handler_script.call("mp8_layout", n)[0].size * Vector2(960.0, 540.0)
	var by_seat: Dictionary = {}
	for p in mg.players.values():
		by_seat[p.active_seat_index] = p
	var seen: Array = []
	for p in mg.players.values():
		var cam: Camera3D = p.local_camera
		var half: float = deg_to_rad(cam.fov) / 2.0
		if cam.keep_aspect == Camera3D.KEEP_HEIGHT:
			half = atan(tan(half) * tile.x / tile.y)
		for side in [posmod(p.active_seat_index - 1, 8), posmod(p.active_seat_index + 1, 8)]:
			var q = by_seat.get(side)
			if q == null:
				continue
			var body: MeshInstance3D = q.customization_assigner.character_mesh
			var points: Array = [q.customization_assigner.bone_attachment_hat.global_position,
				body.global_transform * body.get_aabb().get_center()]
			for w in points:
				var v: Vector3 = cam.global_transform.affine_inverse() * w
				if v.z < 0.0 and absf(v.x - cam.h_offset) / -v.z < tan(half):
					seen.append("seat %d sees seat %d" % [p.active_seat_index, side])
					break
	ok(row, seen.is_empty(), seen)

# The pusher at rest and at full stroke, in the player's frame: the piston mesh, and its 0.747 m stroke along its
# parent's x, which the scene turns inward and up (0.665 m in, 0.34 m up).
const FILTER_PUSHER_ZONE := AABB(Vector3(-0.63, 2.17, 5.17), Vector3(1.26, 1.27, 1.82))

# Whether any of the mesh's triangles, taken into `inv`'s frame, meets the box: an edge through it, or a box
# diagonal through the triangle (a large face spanning the box).
func _filter_tris_hit(m: MeshInstance3D, inv: Transform3D, box: AABB) -> bool:
	var t: Transform3D = inv * m.global_transform
	var faces: PackedVector3Array = m.mesh.get_faces()
	var diag: Array = [[box.position, box.end], [box.get_endpoint(1), box.get_endpoint(6)],
		[box.get_endpoint(2), box.get_endpoint(5)], [box.get_endpoint(3), box.get_endpoint(4)]]
	for i in range(0, faces.size() - 2, 3):
		var a: Vector3 = t * faces[i]
		var b: Vector3 = t * faces[i + 1]
		var c: Vector3 = t * faces[i + 2]
		if not AABB(a, Vector3.ZERO).expand(b).expand(c).intersects(box):
			continue
		if box.has_point(a) or box.intersects_segment(a, b) or box.intersects_segment(b, c) or box.intersects_segment(c, a):
			return true
		for d in diag:
			if Geometry3D.segment_intersects_triangle(d[0], d[1], a, b, c) != null:
				return true
	return false

func _filter_mesh_centre(node: Node) -> Vector3:
	var box := AABB()
	for m in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box.get_center()

# 8 points, one per press, each at the same place in its press's frame (within 0.2 m). The place is taken from the
# first point against each press in turn, since which press it belongs to is not known.
func _filter_one_per_press(points: Array, presses: Array) -> bool:
	if points.size() != 8 or presses.size() != 8:
		return false
	for first in presses:
		var want: Vector3 = first.global_transform.affine_inverse() * points[0]
		var taken := {}
		for pt in points:
			for p in presses:
				if not taken.has(p) and (p.global_transform.affine_inverse() * pt).distance_to(want) < 0.2:
					taken[p] = true
					break
		if taken.size() == 8:
			return true
	return false

# The second victim's camera call comes 3 s after the pick, while every view still holds on the first: no view,
# the second victim's own included, jumps back to straight ahead (a baked look restarted at its first key).
func _check_filter_turn(mg) -> void:
	var subs: Array = mg.player_parent_node.get_children().filter(func(c): return c.get("camera") is Camera3D).map(func(c): return c.camera.get_parent())
	await get_tree().create_timer(2.85).timeout
	var before: Array = subs.map(func(n): return n.rotation if is_instance_valid(n) else Vector3.ZERO)
	await get_tree().create_timer(0.3).timeout
	var jumps: Array = []
	for i in subs.size():
		if is_instance_valid(subs[i]):
			var d: Vector3 = (subs[i].rotation - before[i]).abs()
			if maxf(d.x, maxf(d.y, d.z)) > 0.15:
				jumps.append("%s %s -> %s" % [subs[i].get_parent().get_parent().get_parent().name, before[i], subs[i].rotation])
	ok("The Filter: no view jumps as the second victim's turn starts (%d views)" % subs.size(), jumps.is_empty(), jumps)

# Forklift Certified's bays above 4 seats, read off the floor mesh and the panels rather than the build's own
# numbers: each bay in a floor piece of the game's size, its counter at the piece's near edge facing the camera.
const FORKLIFT_FLOOR := "forklift certified visuals1/main floor_001"
const FORKLIFT_PIECE := Vector2(16.68, 17.8)
const FORKLIFT_PANEL := Vector2(4.6, 2.8)

func _check_forklift_bays(mg, walls: CSGBox3D) -> void:
	var node: MeshInstance3D = mg.get_node_or_null(FORKLIFT_FLOOR) as MeshInstance3D
	var surface: int = node.mesh.surface_find_by_name("area indicator") if node != null else -1
	if surface < 0:
		ok("Forklift 8p: the floor mesh has the bay pieces", false)
		return
	var bays: Array = mg.delivery_area_parent.get_children()
	var centres: Array = bays.map(func(b): return (mg._mp8v_zone_rect(b) as Rect2).get_center())
	# The surface's triangles, seen from above, merged into the pieces they form.
	var arrays: Array = node.mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var found: Array = []
	for i in range(0, indices.size(), 3):
		var a: Vector3 = node.global_transform * verts[indices[i]]
		var piece := Rect2(a.x, a.z, 0.0, 0.0)
		for j in [1, 2]:
			var b: Vector3 = node.global_transform * verts[indices[i + j]]
			piece = piece.expand(Vector2(b.x, b.z))
		for k in range(found.size() - 1, -1, -1):
			if (found[k] as Rect2).grow(0.05).intersects(piece, true):
				piece = piece.merge(found[k])
				found.remove_at(k)
		found.append(piece)
	var pieces: Array = centres.map(func(at):
		var under: Array = found.filter(func(r): return (r as Rect2).has_point(at))
		return under[0] if under.size() == 1 else Rect2())
	ok("Forklift 8p: every bay lies in its own floor piece, at the game's size",
		found.size() == 8 and pieces.size() == 8 and pieces.all(func(r): return r.size.distance_to(FORKLIFT_PIECE) < 0.1), [found.size(), pieces])
	# The vents' backing ("void") lies wholly under the added bays, so it is the one surface that goes.
	var game: Node = (load("res://minigames/forklift_certified/forklift_certified.tscn") as PackedScene).instantiate()
	var stock: MeshInstance3D = game.get_node(FORKLIFT_FLOOR) as MeshInstance3D
	var want: Dictionary = {}
	for i in stock.mesh.get_surface_count():
		if stock.mesh.surface_get_name(i) != "void":
			want[stock.mesh.surface_get_name(i)] = stock.get_active_material(i)
	var have: Dictionary = {}
	for i in node.mesh.get_surface_count():
		have[node.mesh.surface_get_name(i)] = node.get_active_material(i)
	game.free()
	ok("Forklift 8p: every surface of the floor keeps the game's material", want.size() > 1 and have == want, [have, want])
	var c: Vector3 = walls.global_position
	var inside := Rect2(c.x - walls.size.x * 0.5, c.z - walls.size.z * 0.5, walls.size.x, walls.size.z)
	var overlaps: Array = []
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			if (pieces[i] as Rect2).intersects(pieces[j]):
				overlaps.append([i, j])
	ok("Forklift 8p: the floor pieces are inside the walls, none overlapping",
		pieces.all(func(r): return r.has_area() and inside.encloses(r)) and overlaps.is_empty(), [overlaps, inside])
	var cam: Camera3D = mg.get_node(mg.MP8V_CAMERA) as Camera3D
	var region: Rect2 = mg.crate_manager.mp8_spawn_region
	var wrong: Array = []
	var unseen: Array = []
	var crated: Array = []
	for i in bays.size():
		var panel: Node3D = bays[i].display_background_mesh_instance
		var p: Vector3 = panel.global_position
		var rect := Rect2(Vector2(p.x, p.z) - FORKLIFT_PANEL * 0.5, FORKLIFT_PANEL)
		var turned: float = absf(panel.global_basis.x.normalized().x - 1.0)
		if not pieces[i].encloses(rect) or absf(p.x - centres[i].x) > 0.5 or pieces[i].end.y - rect.end.y > 1.0 or turned > 0.001:
			wrong.append([bays[i].name, p, turned])
		for k in 4:
			if not cam.is_position_in_frustum(Vector3(rect.position.x + rect.size.x * (k % 2), p.y, rect.position.y + rect.size.y * (k / 2))):
				unseen.append(bays[i].name)
		# A crate's centre anywhere in the region, half a crate to each side of it.
		if rect.grow(1.5).intersects(region):
			crated.append(bays[i].name)
	ok("Forklift 8p: every counter lies in front of its own bay, unturned", wrong.is_empty(), wrong)
	ok("Forklift 8p: every counter is in the camera's view", unseen.is_empty(), unseen)
	ok("Forklift 8p: no crate can start over a counter", region.has_area() and crated.is_empty(), [region, crated])
	var digits: Array = bays.map(func(b): return snappedf(b.counter_label.scale.x, 0.001))
	ok("Forklift 8p: every counter's digits are 1.35 times the game's", digits.all(func(d): return is_equal_approx(d, 0.183)), digits)

# Forklift Certified's yard: above 4 seats the build's pick scales the walls, bays and camera; at 4 or
# fewer the shipped yard is untouched. The stock walls are 53.57 x 58.57 in the scene.
func _check_forklift_yard(mg, n: int) -> void:
	var walls: CSGBox3D = mg.get_node_or_null(mg.MP8V_WALLS) as CSGBox3D
	var holder: Node3D = mg.get_node_or_null("Placeholder") as Node3D
	if walls == null or holder == null:
		ok("Forklift: the walls and the camera's parent are there", false)
		return
	var stock := Vector2(53.568542, 58.57263)
	var size := Vector2(walls.size.x, walls.size.z)
	if n <= 4:
		ok("Forklift: the shipped yard at %d seats" % n,
			mg._mp8v_yard == Vector2.ONE and size.is_equal_approx(stock) and holder.position.is_zero_approx(),
			[mg._mp8v_yard, size, holder.position])
		var floor_mesh: Mesh = (mg.get_node(FORKLIFT_FLOOR) as MeshInstance3D).mesh
		var digits: Array = mg.delivery_area_parent.get_children().map(func(a): return snappedf(a.counter_label.scale.x, 0.001))
		ok("Forklift: the game's own floor and digits at %d seats" % n,
			floor_mesh.resource_path != "" and digits == [0.135, 0.135, 0.135, 0.135], [floor_mesh.resource_path, digits])
		return
	_check_forklift_bays(mg, walls)
	var yard: Vector2 = mg._mp8v_yard
	ok("Forklift 8p: the yard is the build's pick, grown", yard == mg.MP8V_YARD_SCALE and yard.x > 1.0 and yard.y > 1.0, [yard, mg.MP8V_YARD_SCALE])
	ok("Forklift 8p: the walls scaled with it", size.is_equal_approx(stock * yard), [size, stock * yard])
	var c: Vector3 = walls.global_position
	var inside := Rect2(c.x - size.x * 0.5, c.z - size.y * 0.5, size.x, size.y)
	var rects: Array = mg.delivery_area_parent.get_children().map(func(a): return mg._mp8v_zone_rect(a))
	var overlaps: int = 0
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if (rects[i] as Rect2).intersects(rects[j] as Rect2):
				overlaps += 1
	ok("Forklift 8p: 8 bays inside the walls, none overlapping",
		rects.size() == 8 and rects.all(func(r): return inside.encloses(r)) and overlaps == 0, [rects.size(), overlaps, inside])
	var bays: Array = mg.delivery_area_parent.get_children()
	var homeless: Array = []
	for i in mg._mp8_spawns.size():
		var at: Vector3 = mg._mp8_spawns[i][0]
		if i >= bays.size() or not (mg._mp8v_zone_rect(bays[i]) as Rect2).has_point(Vector2(at.x, at.z)):
			homeless.append(i)
	ok("Forklift 8p: every spawn lies in its own bay", mg._mp8_spawns.size() == 8 and homeless.is_empty(), [mg._mp8_spawns.size(), homeless])
	# The magnet's beam rests at z 46.38 and its home marker at 43.74 in the stock scene; both move out by z.
	var magnet = mg.crate_manager.magnet
	var beam_z: float = magnet.axis_vertical.global_position.z
	ok("Forklift 8p: the camera moved back and the magnet rests out of shot",
		holder.position.z > 0.0 and absf(beam_z - 46.375 * yard.y) < 0.1 and absf(magnet.pos_home.global_position.z - 43.741 * yard.y) < 0.1,
		[holder.position, beam_z, magnet.pos_home.global_position])

# Whichever mod's lobby built them, each seat's presence is in the tree under PlayerManager, where the reconnect's
# steps run, and carries its lobby seat. A presence under PlayerManager that the match doesn't hold is an earlier lobby's.
func _check_presences_adopted() -> void:
	var data: Dictionary = GameManager.local_game_data
	var wrong: Array = []
	for seat in data.keys():
		var dev = data[seat].get("device")
		var p = PlayerManager.player_presences.get(dev) if dev is int and PlayerManager.player_presences.has(dev) else null
		if not is_instance_valid(p) or p.get_parent() != PlayerManager or p.mp8_local_seat != int(seat) \
				or int(p.get_meta("mp8_local_seat", -1)) != int(seat):
			wrong.append([seat, dev, is_instance_valid(p) and p.is_inside_tree(), p.mp8_local_seat if is_instance_valid(p) else null])
	ok("every seat's presence is in the tree with its lobby seat", not data.is_empty() and wrong.is_empty()
		and data.size() == PlayerManager.player_presences.size(), [data.size(), PlayerManager.player_presences.size(), wrong])
	var held: Array = PlayerManager.player_presences.values()
	var extra: Array = PlayerManager.get_children().filter(func(c): return c is PlayerPresence and c.local \
		and not c.is_queued_for_deletion() and not held.has(c))
	ok("PlayerManager holds no presence the match doesn't", extra.is_empty(), extra.map(func(c): return c.network_name))

# A pad that comes back on its own id is confirmed with A, then released, as the owner does at the couch.
# Extended's presence runs both steps in its _physics_process.
func _check_reconnect(pres, dev: int) -> void:
	var a := -1
	for e in InputMap.action_get_events("action_1"):
		if e is InputEventJoypadButton:
			a = e.button_index
	var press := func(down: bool) -> void:
		var e := InputEventJoypadButton.new()
		e.device = dev
		e.button_index = a
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	var state := func() -> String:
		return "%s; in tree %s, A held %s" % [pres.mp8_local_status_text(), pres.is_inside_tree(), Input.is_action_pressed("%daction_1" % dev)]
	Input.joy_connection_changed.emit(dev, true)
	for i in 3: await get_tree().physics_frame
	var steps := ["back: " + state.call()]
	press.call(true)
	for i in 3: await get_tree().physics_frame
	steps.append("A down: " + state.call())
	press.call(false)
	for i in 3: await get_tree().physics_frame
	steps.append("A up: " + state.call())
	ok("a pad back on its own id plays again after A is pressed and released", pres.local_controller_connected, steps)

# A hunter's split-screen tile is its local_camera, which follows its aim camera in hunter_player's _process.
# Offline Bots switches a bot's _process off (the --auto seat's too), and scopes it by zoom_fov_index alone (no
# update_zoom), so the tile of a hunter whose _process is off takes its zoom from zoom_fovs, as the fork does. Each frame's sync runs before that frame's aim changes (the hunter's
# own update_look, Offline Bots' brain), so a tile may show the previous frame's aim and scope, never older.
const HUNTER_SAMPLE_SEC := 8.0

func _check_hunter_views(mg) -> void:
	var hunters := func() -> Array:
		var list = mg.get("hunter_players") if is_instance_valid(mg) else null
		# Extended at 1-4 plays the game's one hunter, leaving its own `hunter_players` empty.
		if (not (list is Array) or list.is_empty()) and is_instance_valid(mg) and mg.get("hunter_player") != null:
			list = [mg.hunter_player]
		return (list if list is Array else []).filter(func(h): return is_instance_valid(h))
	ok("Duck Hunt's hunters go active", await _wait(func(): return not hunters.call().is_empty() and hunters.call().all(func(h): return h.active), 60.0))
	var first := {}
	var last := {}  # hunter -> [aim transform, wanted fov] at the previous sample
	var wrong := {}  # hunter -> [frames wrong, the first wrong one]
	var scoped := {}
	for h in hunters.call():
		first[h] = h.camera.global_transform
		last[h] = [h.camera.global_transform, h.zoom_fovs[clampi(int(h.zoom_fov_index), 0, h.zoom_fovs.size() - 1)] if not h.is_processing() else h.camera.fov]
		wrong[h] = [0, ""]
		scoped[h] = 0
	var end := Time.get_ticks_msec() + int(HUNTER_SAMPLE_SEC * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		for h in hunters.call():
			if not wrong.has(h):
				continue
			var zoom: int = clampi(int(h.zoom_fov_index), 0, h.zoom_fovs.size() - 1)
			var now: Array = [h.camera.global_transform, h.zoom_fovs[zoom] if not h.is_processing() else h.camera.fov]
			if zoom > 0:
				scoped[h] += 1
			var tile: Array = [h.local_camera.global_transform, h.local_camera.fov]
			var shows := func(want: Array) -> bool: return tile[0].is_equal_approx(want[0]) and is_equal_approx(tile[1], want[1])
			if not shows.call(now) and not (last.has(h) and shows.call(last[h])):
				wrong[h][0] += 1
				if wrong[h][1].is_empty():
					wrong[h][1] = "first: tile at %s fov %.1f, aim at %s, scope %d (fov %.1f)" % [tile[0].origin, tile[1], now[0].origin, zoom, now[1]]
			last[h] = now
	ok("every sampled hunter is still there at the end", wrong.keys().all(func(h): return is_instance_valid(h)), wrong.size())
	for h in wrong:
		if not is_instance_valid(h):
			continue
		var bot: bool = h.player_presence.network_id >= 900001
		ok("%s hunter %s: its tile follows its aim and scope, at most a frame behind" % ["bot" if bot else "human", h.player_presence.network_name], wrong[h][0] == 0,
			"%d frames wrong%s; aim moved %s, processing %s, scoped in %d frames" % [wrong[h][0], (", " + wrong[h][1]) if wrong[h][0] > 0 else "",
			not h.camera.global_transform.is_equal_approx(first[h]), h.is_processing(), scoped[h]])
	if not scoped.values().any(func(n): return n > 0):
		say("NOTE no hunter scoped in while sampled: the zoom part of the check didn't run")

# In The Filter and Knife at the Office a player's tile is its local_camera, which follows its camera only in
# the player's _process, and Offline Bots switches a bot's _process off. Sampled as the hunters are: a tile may show
# the previous frame's view. The Filter's look animation moves a camera after both syncs now and then, so a tile
# synced by its own player misses a frame too (1 of about 580 measured): TILE_OFF_FRAMES allows that, not a frozen tile.
# The fix is 8 Player Support's (b3 and up), so on the fork, stock Overtime or vanilla this check FAILs by design.
const TILE_SAMPLE_SEC := 4.0
const TILE_OFF_FRAMES := 3

func _check_tile_views(mg) -> void:
	var players := func() -> Array:
		var out: Array = []
		if is_instance_valid(mg):
			for n in mg.find_children("*", "", true, false):
				if n.get("local_camera") is Camera3D and n.get("camera") is Camera3D and n.get("player_presence") != null:
					out.append(n)
		return out
	ok("the minigame's players are there", await _wait(func(): return players.call().size() >= 2, 60.0), players.call().size())
	ok("Offline Bots has switched some player's _process off", await _wait(func(): return players.call().any(func(p): return not p.is_processing()), 30.0))
	var last := {}
	var wrong := {}
	for p in players.call():
		last[p] = p.camera.global_transform
		wrong[p] = [0, ""]
	var end := Time.get_ticks_msec() + int(TILE_SAMPLE_SEC * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		for p in wrong:
			if not is_instance_valid(p):
				continue
			var now: Transform3D = p.camera.global_transform
			var tile: Transform3D = p.local_camera.global_transform
			if not tile.is_equal_approx(now) and not tile.is_equal_approx(last[p]):
				wrong[p][0] += 1
				if wrong[p][1].is_empty():
					wrong[p][1] = "first: tile at %s, camera at %s" % [tile.origin, now.origin]
			last[p] = now
	# A player still processing syncs its own tile, ahead of its camera's look animation now and then: the game's
	# timing, not a camera that lags, so only the tiles the minigame drives are judged.
	for p in wrong:
		if not is_instance_valid(p):
			continue
		var detail := "%d frames wrong%s" % [wrong[p][0], (", " + wrong[p][1]) if wrong[p][0] > 0 else ""]
		if p.is_processing():
			say("NOTE %s syncs its own tile (_process on): %s" % [p.player_presence.network_name, detail])
			continue
		ok("%s, _process off: its tile shows its own camera, at most a frame behind (%d off frames allowed)" % [p.player_presence.network_name, TILE_OFF_FRAMES],
			wrong[p][0] <= TILE_OFF_FRAMES, detail)

func _scene_is(path: String) -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == path

func _wait(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true

# "1-4 is the game" fingerprint (fp=1): what a minigame is made of once its players stand, and the briefing's and
# score board's rows, printed as FP lines. tools/fp_diff.py compares a run on Extended with one on the game alone
# at the same seat count. Names are replaced by <name> (the bots' names are rolled per run), and positions that
# depend on the spawn shuffle are sets.
func _fp(key: String, value) -> void:
	say("FP %s %s" % [key, JSON.stringify(value)])

func _fp_v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]

func _fp_v2(v: Vector2) -> Array:
	return [snappedf(v.x, 1.0), snappedf(v.y, 1.0)]

func _fp_names(text: String) -> String:
	for p in PlayerManager.player_presences.values():
		if not str(p.network_name).is_empty():
			text = text.replace(str(p.network_name), "<name>")
	return text

func _fp_sorted(a: Array) -> Array:
	var out := a.map(func(x): return JSON.stringify(x))
	out.sort()
	return out

func _fp_characters(mg) -> Array:
	return mg.find_children("*", "", true, false).filter(func(c): return c is Node3D and "player_presence" in c and c.player_presence != null)

func _fingerprint(mg, mg_name: String, n: int) -> void:
	if not is_instance_valid(mg):
		_fp("missing", mg_name)
		return
	await _wait(func(): return is_instance_valid(mg) and _fp_characters(mg).size() >= n, 60.0)
	await get_tree().create_timer(1.5).timeout
	if not is_instance_valid(mg):
		return
	var all: Array = mg.find_children("*", "", true, false)
	var chars: Array = _fp_characters(mg)
	_fp("minigame", {"name": mg_name, "seats": n, "characters": chars.size()})
	_fp("character_spots", _fp_sorted(chars.map(func(c): return _fp_v(c.global_position) + [snappedf(c.global_rotation_degrees.y, 1.0)])))
	var mp8 := {}
	for c in all:
		if String(c.name).to_lower().begins_with("mp8"):
			var key: String = String(c.name).rstrip("0123456789_")
			mp8[key] = int(mp8.get(key, 0)) + 1
	_fp("mp8_nodes", mp8)
	var counts := {}
	for prop in ["platforms", "workstations", "player_spawn_positions", "spawn_positions"]:
		var v = mg.get(prop)
		if v is Array or v is Dictionary:
			counts[prop] = v.size()
	var markers := {}
	for c in all:
		if c is Node3D and String(c.name).to_lower().contains("spawn") and c.get_child_count() > 0:
			var spots: Array = c.get_children().filter(func(k): return k is Node3D and not ("player_presence" in k))
			if not spots.is_empty():
				counts[String(mg.get_path_to(c))] = spots.size()
				markers[String(mg.get_path_to(c))] = _fp_sorted(spots.map(func(k): return _fp_v(k.global_position)))
	_fp("counts", counts)
	_fp("markers", markers)
	var lights := {}
	for c in all:
		if c is Light3D:
			var key: String = "%s shadow=%s" % [c.get_class(), c.shadow_enabled]
			if c is OmniLight3D:
				key += " mode=%d" % c.omni_shadow_mode
			lights[key] = int(lights.get(key, 0)) + 1
	_fp("lights", lights)
	var cam: Camera3D = mg.get_viewport().get_camera_3d()
	if cam != null:
		_fp("main_camera", {"at": _fp_v(cam.global_position), "turn": _fp_v(cam.global_rotation_degrees), "fov": snappedf(cam.fov, 0.1), "mask": cam.cull_mask})
	var views: Array = []
	for c in all:
		if c is SubViewport:
			var vc: Camera3D = c.get_camera_3d()
			views.append({"size": [c.size.x, c.size.y], "update": c.render_target_update_mode,
				"fov": snappedf(vc.fov, 0.1) if vc != null else -1.0, "mask": vc.cull_mask if vc != null else -1,
				"h_offset": snappedf(vc.h_offset, 0.01) if vc != null else 0.0, "keep": vc.keep_aspect if vc != null else -1})
	_fp("subviewports", _fp_sorted(views))
	var tiles: Array = all.filter(func(c): return c is TextureRect and c.is_visible_in_tree() and c.texture is ViewportTexture)
	_fp("tiles", _fp_sorted(tiles.map(func(t): return [_fp_v2(t.global_position), _fp_v2(t.size)])))
	var labels: Array = []
	for c in chars:
		var l = c.get("player_name_label")
		if l is Label3D:
			labels.append(_fp_names(l.text))
	_fp("name_labels", _fp_sorted(labels))
	var texts: Array = all.filter(func(c): return (c is Label or c is RichTextLabel) and c.is_visible_in_tree() and not str(c.text).is_empty())
	_fp("screen_texts", _fp_sorted(texts.map(func(c): return _fp_names(str(c.text)))))

func _fp_briefing(briefing) -> void:
	var rows: Array = briefing.get("user_container_array")
	if rows == null:
		return
	var shown: Array = rows.filter(func(r): return is_instance_valid(r) and r.is_visible_in_tree())
	_fp("briefing", {"rows": rows.size(), "shown": shown.size(),
		"spots": shown.map(func(r): return [_fp_v2(r.global_position), _fp_v2(r.size), [snappedf(r.scale.x, 0.01), snappedf(r.scale.y, 0.01)]])})

# The score board fills its rows when it shows, after the round; waited for without holding up the checks.
func _fp_score_screen(game) -> void:
	var screen = game.intermission_manager.screen_score if game.get("intermission_manager") != null else null
	if screen == null:
		return
	var rows: Array = screen.get("user_container_array")
	var filled := func(): return rows.any(func(r): return is_instance_valid(r) and r.get("container_active") == true)
	if not await _wait(filled, 240.0):
		_fp("score_board", "not shown")
		return
	await get_tree().create_timer(1.0).timeout
	var active: Array = rows.filter(func(r): return is_instance_valid(r) and r.get("container_active") == true)
	_fp("score_board", {"rows": rows.size(), "filled": active.size(),
		"spots": active.map(func(r): return [_fp_v(r.global_position), [snappedf(r.scale.x, 0.01), snappedf(r.scale.y, 0.01)]]),
		"names": _fp_sorted(active.map(func(r): return _fp_names(str(r.label_name.text))))})

# A body is a 0.7 capsule, 5 tall: the 8 markers stand 2.4 m or more apart, and one fits on each without
# touching the furniture. The players on them are left out of the query. It can't tell a spot outside the
# walls: the room's one floor collider runs past them, and the ceiling has none.
func _check_inside_job_spawns(mg, spawns: Node) -> void:
	var pts: Array = spawns.get_children().map(func(m): return m.global_position)
	var near := INF
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			near = minf(near, Vector2(pts[i].x - pts[j].x, pts[i].z - pts[j].z).length())
	ok("Inside Job 8p: no two of the 8 markers nearer than 2.4 m", near >= 2.4, snappedf(near, 0.01))
	var cap := CapsuleShape3D.new()
	cap.radius = 0.7
	cap.height = 5.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collide_with_areas = false
	q.exclude = mg.players.values().map(func(p): return p.get_rid())
	var space: PhysicsDirectSpaceState3D = mg.get_viewport().world_3d.direct_space_state
	var blocked := []
	for p in pts:
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 2.6, 0.0))
		if not space.intersect_shape(q, 1).is_empty():
			blocked.append(p)
	ok("Inside Job 8p: a body fits on every marker, clear of the furniture", blocked.is_empty(), blocked)

# Over a duck's head only its name, at every count: the game's marker cuts a name label at 11 characters, so
# any prefix costs a long name its end.
func _check_duck_names(mg) -> void:
	if not is_instance_valid(mg):
		return
	var wrong: Array = []
	for d in mg.duck_players.values():
		if is_instance_valid(d) and d.player_name_label.text != d.player_presence.network_name:
			wrong.append([d.player_presence.network_name, d.player_name_label.text])
	ok("Duck Hunt: every duck's label is its name alone", not mg.duck_players.is_empty() and wrong.is_empty(), wrong)
	# Split-screen tile labels (5-8 only) and the hunters' reveal carry names, never a seat number.
	var seat_tag := RegEx.create_from_string("(^|\\s)P\\d+\\b")
	var texts: Array = []
	var lh = mg.get("local_handler")
	if lh != null and lh.get("_mp8_labels") is Array:
		for l in lh._mp8_labels:
			if is_instance_valid(l):
				texts.append(l.text)
	for h in mg.hunter_players:
		if is_instance_valid(h) and h.role_label.text != "":
			texts.append(h.role_label.text)
	var tagged: Array = texts.filter(func(t): return seat_tag.search(t) != null)
	ok("Duck Hunt: no tile label or reveal carries a seat number", tagged.is_empty(), texts)
	if lh != null and lh.get("_mp8_labels") is Array and not lh._mp8_labels.is_empty():
		var missing: Array = mg.duck_players.values().filter(func(d): return is_instance_valid(d) and not lh._mp8_labels[0].text.contains(d.player_presence.network_name)).map(func(d): return d.player_presence.network_name)
		ok("Duck Hunt: the ducks' tile names every duck", missing.is_empty(), [lh._mp8_labels[0].text, missing])
