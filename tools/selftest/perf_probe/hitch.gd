extends Node

# PERF_PROBE=hitch: every frame over 50 ms by wall clock, split into its stages, against the round card's sound and
# the last compactor slam. Godot caps a frame's delta at 8 physics steps (about 150 ms), so a log of deltas cannot
# show a longer freeze, and an animation that starts with a sound falls behind it by whatever the cap dropped.
# PERF_HITCH=a+b picks what the run changes:
#   stall      a 500 ms busy wait 6 s into the first minigame, to check the log against a known length
#   fresh      the presses' shaders differ from any earlier launch's by one tiny number, so neither the game's cache nor
#              the graphics driver's can supply them: every launch is the first on its machine
#   freshsparks  the same for the sparks
#   nofade     the see-through look is undone on the presses before it is drawn (the fade itself still runs)
#   warmfade   the see-through press drawn behind the round card, before any slam needs it
#   blame      in the first two frames after the card starts, every node's process step run and timed here first, the
#              slow ones named (they run twice in those frames)
#   physblame  the same for the physics step, on the first long frame made of 3 or more steps in each load
#   lobbypaint the seats' suit colours (PT_OUTFITS) painted in the lobby, as a player choosing them there does
#   lobbystep  held in the lobby (minigame Lobby), 4 s in, one character stepped through every one of our suit colours,
#              one each 0.5 s, as a player does; and every frame over 30 ms before that, by scene
#   cover      our cover check timed on its own, 0.7 s after each slam
# Lines: STEP a lobby colour; MENU a long frame outside a minigame; STAGE a load's stages; CARD a round card's lag; HITCH one long frame; SLAM the worst frame after a slam; FADE
# after a press starts to turn see-through.

const LONG_MS := 50.0
const SLAM_WINDOW_S := 3.0
const COMPILES := {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"spec": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}

# The first node of each _process pass; this node (priority 1000000) is the last.
class First extends Node:
	var at := 0
	var before := Callable()
	var physics := Callable()
	func _init() -> void:
		process_priority = -1000000
		process_physics_priority = -1000000
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(_d: float) -> void:
		at = Time.get_ticks_usec()
		if before.is_valid():
			before.call()
	func _physics_process(_d: float) -> void:
		if physics.is_valid():
			physics.call()

var changes: Array = []
var cosmetics: Dictionary = {}   # More Cosmetics' registry
var _out: FileAccess = null
var _first := First.new()
var _last_at := 0
var _pre_at := 0
var _post_at := 0
var _phys_frame := 0
var _compiled: Dictionary = {}
var _mg: Node = null
var _loads := 0
var _added_at := 0
var _ready_at := 0
var _load_ms := 0.0
var _first_draw_ms := -1.0
var _stalled := false
var _start_at := 0
var _blame_left := 0
var _lobby_painted := false
var _step_at := 0
var _steps: Array = []   # the colours still to step to
var _step := {}          # the one just stepped to: {id, worst}
var _phys_blamed := 0   # the last load whose physics step was blamed

var _card: AnimationPlayer = null
var _card_at := 0
var _card_seen := -1.0
var _card_done := true
var _slams: Array = []   # {at, worst, worst_at, name, long}
var _wired: Dictionary = {}
var _fades: Array = []   # {at, worst, compiled, name}, one per press that starts to fade
var _faded: Dictionary = {}

func open(path: String, picked: Array) -> void:
	changes = picked
	process_priority = 1000000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = FileAccess.open(path, FileAccess.WRITE)
	_start_at = Time.get_ticks_usec()
	_post_at = _start_at
	add_child(_first)
	for k in COMPILES:
		_compiled[k] = RenderingServer.get_rendering_info(COMPILES[k])
	RenderingServer.frame_pre_draw.connect(func():
		_pre_at = Time.get_ticks_usec()
		_watch_fades())
	RenderingServer.frame_post_draw.connect(_frame_done)
	say("# hitch, changes %s, renderer %s, window %s, thread model %s" % [changes, RenderingServer.get_video_adapter_name(),
		get_window().size, ProjectSettings.get_setting("rendering/driver/threads/thread_model")])

func say(line: String) -> void:
	if _out != null:
		_out.store_line(line)
		_out.flush()

func minigame_added(mg: Node) -> void:
	_mg = mg
	_loads += 1
	_added_at = Time.get_ticks_usec()
	# load() and instantiate() ran in this same step, before the node entered the tree. A step resumed by a timer
	# runs after every _process, so the later of the two marks is its start.
	_load_ms = (_added_at - maxi(_first.at, _last_at)) / 1000.0
	_ready_at = 0
	_first_draw_ms = -1.0
	_wired.clear()
	_faded.clear()
	# In the tree but not yet ready, so the build's own warm-up, in its _ready, draws these.
	if "junk_handler" in mg and ("fresh" in changes or "freshsparks" in changes):
		_freshen()
	mg.ready.connect(func():
		_ready_at = Time.get_ticks_usec()
		var overlay = mg.get("minigame_overlay")
		if is_instance_valid(overlay):
			_card = overlay.anim_round_fader
			_card.current_animation_changed.connect(_on_card), CONNECT_ONE_SHOT)

# The game starts the card's sound on the line after its animation.
func _on_card(anim: String) -> void:
	if anim != "show":
		return
	_card_at = Time.get_ticks_usec()
	_card_seen = -1.0
	_card_done = false
	if "blame" in changes:
		_blame_left = 2
		_first.before = _blame
	_wire_decks()

# Here, not in _process: the fade's tween runs after every _process.
func _watch_fades() -> void:
	if not is_instance_valid(_mg) or not _mg.is_inside_tree() or not ("junk_handler" in _mg):
		return
	for deck in _mg.platforms:
		for g in _press_parts(deck):
			if g is GPUParticles3D or g.transparency <= 0.0:
				continue
			if not _faded.has(deck):
				_faded[deck] = true
				_fades.append({"at": Time.get_ticks_usec(), "worst": 0.0, "compiled": [], "name": deck.compactor.name})
			if "nofade" in changes:
				g.transparency = 0.0

func _blame() -> void:
	if _blame_left <= 0:
		_first.before = Callable()
		return
	_blame_left -= 1
	_time_nodes("process", [Node.NOTIFICATION_PROCESS, Node.NOTIFICATION_INTERNAL_PROCESS])

func _blame_physics() -> void:
	_first.physics = Callable()
	_time_nodes("physics", [Node.NOTIFICATION_PHYSICS_PROCESS, Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS])

func _time_nodes(step: String, whats: Array) -> void:
	var on := {Node.NOTIFICATION_PROCESS: &"is_processing", Node.NOTIFICATION_INTERNAL_PROCESS: &"is_processing_internal",
		Node.NOTIFICATION_PHYSICS_PROCESS: &"is_physics_processing", Node.NOTIFICATION_INTERNAL_PHYSICS_PROCESS: &"is_physics_processing_internal"}
	var slow: Array = []
	var total := 0
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == self or n == _first or not n.can_process():
			continue
		for c in n.get_children(true):
			stack.append(c)
		for what in whats:
			if not n.call(on[what]):
				continue
			var t := Time.get_ticks_usec()
			n.notification(what)
			t = Time.get_ticks_usec() - t
			total += t
			if t > 500:
				slow.append([t, "%s %s%s" % [n.get_path(), n.get_class(), " internal" if what == whats[1] else ""]])
	slow.sort_custom(func(a, b): return a[0] > b[0])
	say("BLAME %s %.1f ms in all" % [step, total / 1000.0])
	for e in slow.slice(0, 25):
		say("    %.1f ms  %s" % [e[0] / 1000.0, e[1]])

func _wire_decks() -> void:
	if not ("junk_handler" in _mg):
		return
	for deck in _mg.platforms:
		if _wired.has(deck):
			continue
		_wired[deck] = true
		deck.visibility_changed.connect(_on_deck.bind(deck))
	if "warmfade" in changes:
		_warm()

func _press_parts(deck: Node) -> Array:
	return deck.compactor.find_children("*", "GeometryInstance3D", true, false) + ([deck.compactor] if deck.compactor is GeometryInstance3D else [])

func _freshen() -> void:
	var made := {}   # one new material per old one
	for deck in _mg.platforms:
		for g in _press_parts(deck):
			if g is MeshInstance3D and g.mesh != null and "fresh" in changes:
				for i in g.mesh.get_surface_count():
					var m: Material = g.get_active_material(i)
					if m != null:
						g.set_surface_override_material(i, _fresh_copy(m, made))
			elif g is GPUParticles3D and "freshsparks" in changes:
				var m: Material = g.material_override
				if m == null and g.draw_pass_1 != null and g.draw_pass_1.get_surface_count() > 0:
					m = g.draw_pass_1.surface_get_material(0)
				if m != null:
					g.material_override = _fresh_copy(m, made)
	say("FRESH %d material(s) remade" % made.size())

# A release build gives scripts no way to read a built-in material's shader, so this is a stand-in with its render
# modes, textures and values. The compile time is in the engine's lighting code around it.
func _fresh_copy(m: Material, made: Dictionary) -> Material:
	if made.has(m) or m in made.values():
		return made.get(m, m)
	if not m is BaseMaterial3D:
		say("FRESH left alone: %s" % m)
		return m
	var u := "%.6f" % (1.0 + fmod(Time.get_unix_time_from_system(), 100000.0) / 100000.0)
	var lit: bool = m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
	var out := ShaderMaterial.new()
	out.shader = Shader.new()
	out.shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, %s, diffuse_burley, specular_schlick_ggx%s;
uniform vec4 tint : source_color; uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float metal; uniform float rough;
void vertex() { VERTEX += vec3(%s * 0.0000001); }
void fragment() { ALBEDO = tint.rgb * texture(tex, UV).rgb + vec3(%s * 0.000001); METALLIC = metal; ROUGHNESS = rough; }
""" % ["cull_disabled" if m.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back", "" if lit else ", unshaded", u, u]
	out.set_shader_parameter("tint", m.albedo_color)
	if m.albedo_texture != null:
		out.set_shader_parameter("tex", m.albedo_texture)
	out.set_shader_parameter("metal", m.metallic)
	out.set_shader_parameter("rough", m.roughness)
	made[m] = out
	return out

# One frame of each look the slam will need, while the black card covers the world. The camera must see it, so
# a press comes down to its slammed height for that frame.
func _warm() -> void:
	var press: Node3D = _mg.platforms[0].compactor
	var at: Vector3 = press.position
	var geo: Array = []
	for g in press.find_children("*", "GeometryInstance3D", true, false) + [press]:
		if not g is GPUParticles3D:
			geo.append(g)
	var body_layers: Array = []
	for b in press.find_children("*", "CollisionObject3D", true, false):
		body_layers.append([b, b.collision_layer, b.collision_mask])
		b.collision_layer = 0
		b.collision_mask = 0
	press.position.y = 1.355
	for g in geo:
		g.transparency = 0.7
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for g in geo:
		g.transparency = 0.0
	press.position = at
	for b in body_layers:
		b[0].collision_layer = b[1]
		b[0].collision_mask = b[2]

func _on_deck(deck: Node3D) -> void:
	if deck.visible or not deck.is_inside_tree():
		return
	_slams.append({"at": Time.get_ticks_usec(), "worst": 0.0, "worst_at": 0.0, "compiled": "-", "name": deck.compactor.name, "long": 0})
	if "cover" in changes and deck.compactor.has_method("_mp8_cover_decks"):
		await get_tree().create_timer(0.7).timeout
		if is_instance_valid(deck) and deck.is_inside_tree():
			var t := Time.get_ticks_usec()
			var found := {}
			deck.compactor._mp8_cover_decks(found)
			say("COVER %s: %.2f ms for one check, decks %s" % [deck.compactor.name, (Time.get_ticks_usec() - t) / 1000.0, found.keys()])

func _process(_delta: float) -> void:
	_last_at = Time.get_ticks_usec()
	if "lobbypaint" in changes and not _lobby_painted:
		_paint_in_lobby()
	if "lobbystep" in changes:
		_step_lobby()
	if "stall" in changes and not _stalled and _ready_at > 0 and _last_at - _ready_at > 6000000:
		_stalled = true
		while Time.get_ticks_usec() - _last_at < 500000:
			pass
		say("STALL a deliberate %.0f ms" % ((Time.get_ticks_usec() - _last_at) / 1000.0))

func _frame_done() -> void:
	var now := Time.get_ticks_usec()
	var wall := (now - _post_at) / 1000.0
	var began := _post_at
	_post_at = now
	var steps := Engine.get_physics_frames() - _phys_frame
	_phys_frame = Engine.get_physics_frames()
	var compiled: Array = []
	for k in COMPILES:
		var n: int = RenderingServer.get_rendering_info(COMPILES[k])
		if n != _compiled[k]:
			compiled.append("%s+%d" % [k, n - int(_compiled[k])])
			_compiled[k] = n
	if "lobbystep" in changes:
		if not _step.is_empty():
			_step["worst"] = maxf(_step["worst"], wall)
		elif wall > 30.0:
			var scene := get_tree().current_scene
			say("MENU t %.2f %s wall %.0f ms: after %.0f draw %.0f compiled %s" % [(now - _start_at) / 1000000.0,
				str(scene.name) if scene != null else "-", wall, (_pre_at - _last_at) / 1000.0, (now - _pre_at) / 1000.0,
				" ".join(compiled) if not compiled.is_empty() else "-"])
	if not is_instance_valid(_mg) or not _mg.is_inside_tree():
		return
	if _first_draw_ms < 0.0 and _ready_at > 0:
		_first_draw_ms = (now - _pre_at) / 1000.0
		say("STAGE load %d %s: load+instantiate %.0f ms, add+ready %.0f ms, first draw %.0f ms, suits painted %s" % [
			_loads, _mg.name, _load_ms, (_ready_at - _added_at) / 1000.0, _first_draw_ms, _painted()])
	_card_frame(now)
	for f in _fades:
		if now - int(f["at"]) < 600000 or float(f["worst"]) == 0.0:
			f["worst"] = maxf(f["worst"], wall)
			f["compiled"].append_array(compiled)
	while not _fades.is_empty() and now - int(_fades[0]["at"]) >= 600000:
		var f: Dictionary = _fades.pop_front()
		say("FADE load %d %s: worst frame %.0f ms in the 0.6 s from its first faded frame; compiled %s" % [_loads, f["name"], f["worst"],
			" ".join(f["compiled"]) if not f["compiled"].is_empty() else "-"])
	for s in _slams:
		# Empty is the next round loading.
		if began < int(s["at"]) + SLAM_WINDOW_S * 1000000 and now > int(s["at"]) and _state() != "Empty":
			if wall > float(s["worst"]):
				s["worst"] = wall
				s["worst_at"] = (began - int(s["at"])) / 1000.0
				s["compiled"] = " ".join(compiled) if not compiled.is_empty() else "-"
			if wall > LONG_MS:
				s["long"] += 1
	while not _slams.is_empty() and now > int(_slams[0]["at"]) + SLAM_WINDOW_S * 1000000:
		var s: Dictionary = _slams.pop_front()
		say("SLAM load %d %s: worst frame %.0f ms, starting %+.0f ms from the slam; %d over %.0f ms in %.0f s; compiled in it %s" % [
			_loads, s["name"], s["worst"], s["worst_at"], s["long"], LONG_MS, SLAM_WINDOW_S, s["compiled"]])
	if wall < LONG_MS:
		return
	if "physblame" in changes and steps >= 3 and _phys_blamed != _loads:
		_phys_blamed = _loads
		_first.physics = _blame_physics
	var since: Array = []
	if _card_at > 0:
		since.append("card%+.0f" % ((began - _card_at) / 1000.0))
	if not _slams.is_empty():
		since.append("slam%+.0f" % ((began - int(_slams[-1]["at"])) / 1000.0))
	var cubes := 0
	if "junk_handler" in _mg:
		for j in _mg.junk_handler.junk_instances.values():
			if is_instance_valid(j) and j.active:
				cubes += 1
	# before: physics steps and the loop's start; scripts: every _process; after: timers and deferred calls.
	say("HITCH t %.2f load %d %s wall %.0f ms: before %.0f scripts %.0f after %.0f draw %.0f | steps %d phys_ms %.1f pairs %d bodies %d cubes %d | compiled %s | %s" % [
		(now - _start_at) / 1000000.0, _loads, _state(), wall, (_first.at - began) / 1000.0, (_last_at - _first.at) / 1000.0,
		(_pre_at - _last_at) / 1000.0, (now - _pre_at) / 1000.0, steps,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		cubes, " ".join(compiled) if not compiled.is_empty() else "-", " ".join(since)])

# lag: how far the animation is behind the sound it started with, once the card is fully shown (0.5 s in).
# seen: when the first frame with the card at half strength (0.1 s into it) had been drawn.
func _card_frame(now: int) -> void:
	if _card_done or not is_instance_valid(_card):
		return
	var round_screen = _mg.minigame_overlay.round_screen
	var elapsed := (now - _card_at) / 1000.0
	if _card_seen < 0.0 and round_screen.modulate.a >= 0.5 and elapsed > 0.0:
		_card_seen = elapsed
	if _card.current_animation != "show" or _card.current_animation_position >= 0.5:
		_card_done = true
		var pos: float = _card.current_animation_position * 1000.0 if _card.current_animation == "show" else -1.0
		say("CARD load %d %s: lag %.0f ms, seen %.0f ms after its sound (100 in step), suits painted %s, sound playing %s, card %.0f ms after the load" % [
			_loads, _mg.name, (_pre_at - _card_at) / 1000.0 - pos, _card_seen, _painted(), _mg.minigame_overlay.speaker_round.playing,
			(_card_at - _added_at) / 1000.0])

# Suit colours More Cosmetics has painted since the game started; -1 without it.
# In brackets, how many per red source texture, by file: one loaded again counts as a new one.
func _painted() -> String:
	if not cosmetics.has("api"):
		return "-1"
	var pairs := {}
	for key in cosmetics["api"].recolor._cache:
		var pair: String = key.get_slice(":", 0)
		pairs[pair] = int(pairs.get(pair, 0)) + 1
	var said: Array = []
	for pair in pairs:
		var tex = instance_from_id(int(pair)) if is_instance_id_valid(int(pair)) else null
		said.append("%d from %s" % [pairs[pair], tex.resource_path.get_file() if tex is Texture2D else "a freed texture"])
	return "%d [%s]" % [cosmetics["api"].recolor._cache.size(), ", ".join(said)]

func _paint_in_lobby() -> void:
	if _loads > 0 or not cosmetics.has("api") or get_tree().current_scene == null:
		return
	var syncs := get_tree().current_scene.find_children("XcSuitSync", "Node", true, false)
	if syncs.is_empty():
		return
	_lobby_painted = true
	var t := Time.get_ticks_usec()
	for outfit in OS.get_environment("PT_OUTFITS").split(";", false):
		var id: String = outfit.get_slice(",", 2)
		if syncs[0].colors.has(id):
			syncs[0].recolor.texture_for(syncs[0].get_parent(), id, syncs[0].colors[id])
			if syncs[0].recolor.has_method("paint_cutoff_ahead"):
				syncs[0].recolor.paint_cutoff_ahead(syncs[0].get_parent(), id, syncs[0].colors[id])
	say("LOBBY painted in %s: %.0f ms, suits painted %s" % [get_tree().current_scene.name, (Time.get_ticks_usec() - t) / 1000.0, _painted()])

func _step_lobby() -> void:
	var scene := get_tree().current_scene
	if scene == null or str(scene.name) != "LocalLobby":
		return
	var syncs := scene.find_children("XcSuitSync", "Node", true, false)
	if syncs.is_empty():
		return
	if _step_at == 0:
		_step_at = _last_at + 4000000
		_steps = syncs[0].colors.keys()
	if _last_at < _step_at:
		return
	if not _step.is_empty():
		say("STEP %s: worst frame %.0f ms" % [_step["id"], _step["worst"]])
		_step = {}
	if _steps.is_empty():
		_step_at = 1 << 62
		say("STEP done, suits painted %s, video memory %.0f MB" % [_painted(), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
		return
	_step_at = _last_at + 500000
	_step = {"id": _steps.pop_front(), "worst": 0.0}
	syncs[0].get_parent().assign_suit_color(_step["id"])

func _state() -> String:
	var m = _mg.get("state_machine")
	var c = m.get("current_state") if is_instance_valid(m) else null
	return str(c.name) if is_instance_valid(c) and c is Node else "-"
