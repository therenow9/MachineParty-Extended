extends Node

# Dev-only and windowed, the extra mod of run_online.sh's windowed peer: the online lobby as it is, for the
# outfit picker's picks. Once the lobby shows every seated player, a shot and a dump of the scene's layout: the
# camera, each slot's place on screen, the UI's controls. CL_ONLINE_RENDER=<tag> names the folder under
# %TEMP%/machine-party-tests/cl_online_render/; CL_ONLINE_SEATS=<n> waits for that many seated (2 by default).
# CL_ONLINE_PROTO=1 then builds the picker candidates over the live lobby: the local lobby's Polaroid for each
# seated player, filmed in a copy of the room and its lamp, yours twice the size at the top left with the local
# outfit picker's rows under it; the others smaller down the right wall, one column up to 5 seated (e_side1),
# two from 6 (e_side2), with each card's and room name tag's clearance logged. CL_ONLINE_LONG=1 adds long
# Steam names in each caption treatment (e_long_clip, e_long_ellipsis, e_long_shrink).
# CL_ONLINE_BUILT=1 checks Better Couch Lobby's shipped picker on the live lobby instead (FAIL lines on a
# miss): each seated player's card, yours clear of the room's name tags and the buttons, the picker driven by
# ui_* actions and by its pick(), the cards following, a long name cut with an ellipsis; shots b_*.png.

const CUSTOMIZATION := "res://scenes/character_customization.tscn"
const MENU_CAMERA := "viewport_character preview/character preview camera parent/camera_character preview feed"
const ROOM_COPY := Vector3(400, 0, 0)

var _dir := ""
var _out: FileAccess
var _done := false
var _seen_at := -1.0

func say(msg: String) -> void:
	if _out == null:
		_out = FileAccess.open(_dir.path_join("result.txt"), FileAccess.WRITE)
	_out.store_line(msg)
	_out.flush()

func _mod_ready(loader) -> void:
	_loader = loader
	var tag := OS.get_environment("CL_ONLINE_RENDER")
	_dir = OS.get_environment("TEMP").path_join("machine-party-tests/cl_online_render").path_join(tag if tag != "" else "plain")
	DirAccess.make_dir_recursive_absolute(_dir)
	say("cl_online_render %s" % _dir)

func _process(delta: float) -> void:
	if _done:
		return
	var s := get_tree().current_scene
	if s == null or not ("player_order_by_seat" in s) or s.get("lobby_handler") == null or not s.lobby_handler.active:
		_seen_at = -1.0
		return
	var seated: int = s.player_order_by_seat.values().filter(func(v): return v > 0).size()
	if seated < maxi(int(OS.get_environment("CL_ONLINE_SEATS")), 2):
		return
	if _seen_at < 0.0:
		_seen_at = 0.0
	_seen_at += delta
	if _seen_at >= 2.5:
		_done = true
		_shoot(s)

func _shoot(s: Node) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join("lobby.png"))
	var h = s.lobby_handler
	var cam := get_viewport().get_camera_3d()
	say("viewport %s, camera %s at %s fov %s" % [get_viewport().get_visible_rect().size, cam.get_path() if cam else "none", cam.global_transform if cam else "", cam.fov if cam else 0.0])
	for i in h.players.size():
		var p: Node3D = h.players[i]
		say("slot %d %s visible=%s at %s on screen %s" % [i, p.get_path(), p.visible, p.global_position, cam.unproject_position(p.global_position + Vector3(0, 1.0, 0)) if cam else Vector2.ZERO])
	for c in s.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is Button or c is Label or c is TextureRect or c is Panel or c is PanelContainer):
			say("ui %s %s %s %s" % [c.get_class(), s.get_path_to(c), (c as Control).get_global_rect(), c.get("text") if c.get("text") != null else ""])
	var room: Node = h.players[0].get_parent().get_parent()
	say("room %s: %s" % [room.get_path(), ", ".join(room.get_children().map(func(c): return "%s(%s)" % [c.name, c.get_class()]))])
	if OS.get_environment("CL_ONLINE_BUILT") == "1":
		await _built(s, h)
	elif OS.get_environment("CL_ONLINE_PROTO") == "1":
		await _protos(s, h, room)
	say("DONE")

# --- the outfit picker candidates ------------------------------------------------------------

const CONTROLS := "res://scenes/local_lobby/components/local_lobby_player_controls.tscn"
const ROW_Z := 2.0
const ROW_GAP := 1.2
const SEAT_LAYER_BIT := 10
# The local Polaroid's size and look (Better Couch Lobby's close-ups), scaled as a whole.
const CARD := Vector2(112, 104)
const TILTS := [-2.5, 1.8, -1.2, 2.6, -2.0, 1.2, -2.8, 2.2]
const BIG := 2.0
# Yours shrinks as far as this to clear the room's name tags (your own, at 4 seated).
const BIG_MIN := 1.5
# Yours sits nearer the left edge than the others' column does to the right, clear of the room's name tags.
const BIG_AT := Vector2(8, 10)
const MARGIN := 24.0
const GAP := 8.0
# The others' columns sit high and end well above SKIP INTRO (y 430), their tilt included.
const SIDE_TOP := 10.0
const SIDE_BOTTOM := 404.0
# Steam names run to 32 characters; the local ones to 7.
const LONG_NAMES := ["Captain Spaghetti Fingers", "The Unbearable Lightness Of Bein", "xX_NoScopeGranny_Xx"]
const CAPTION := 13
const CAPTION_MIN := 9
const GRIME := """shader_type canvas_item;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float n = noise(UV * 6.0) * 0.6 + noise(UV * 19.0) * 0.4;
	COLOR = vec4(0.32, 0.24, 0.14, smoothstep(0.55, 0.85, n) * 0.35);
}
"""

var _loader
var _pose: Transform3D
var _fov := 0.0
var _grime: Shader

static func look_of(assigner) -> Array:
	var glasses := "none"
	for c in assigner.bone_attachment_glasses.get_children():
		if c is Node3D and c.visible:
			glasses = str(c.name)
			break
	var hat := str(assigner.get_assigned_hat())
	return [hat if hat != "" else "none", glasses, str(assigner.assigned_suit_color)]

func _protos(s: Node, h, room: Node) -> void:
	var packed: PackedScene = load(CUSTOMIZATION)
	var probe: Node = packed.instantiate()
	var mcam := probe.get_node_or_null(MENU_CAMERA) as Camera3D
	var mchar := probe.get_node_or_null("main character2") as Node3D
	if mcam == null or mchar == null or room.get_node_or_null("lobby environment1") == null:
		say("WARN proto: the outfit screen or the room is not laid out as expected")
		probe.free()
		return
	_pose = _chain(mchar).affine_inverse() * _chain(mcam)
	_fov = mcam.fov
	probe.free()
	_grime = Shader.new()
	_grime.code = GRIME
	var world := (s.get_node("LobbyPreviewViewport") as SubViewport).find_world_3d()
	# The room and its lamp copied far outside the lobby camera's view, as the local close-ups do.
	var copy: Node3D = room.get_node("lobby environment1").duplicate()
	room.add_child(copy)
	copy.position = ROOM_COPY
	var lamp_src := room.get_node_or_null("OmniLight3D") as OmniLight3D
	if lamp_src:
		var lamp: OmniLight3D = lamp_src.duplicate()
		room.add_child(lamp)
		lamp.position = ROOM_COPY + lamp_src.position
	var font: Font = (s.find_child("BackButton", true, false) as Button).get_theme_font("font")
	var screen := s.get_node_or_null("Lobby/Control/TextureRect") as Control
	var seats := []
	for k in h.players.size():
		if h.players[k].visible:
			seats.append(_seat(k, h.players.size(), room, world, h.customization_assigners[k], h.nametags[k].text, font, screen))
	say("proto: %d seats, me '%s' %s" % [seats.size(), seats[0].name, seats[0].look])
	await get_tree().process_frame
	await get_tree().process_frame
	for st in seats:
		_aim(st)
	var picker := _picker_rows(screen)
	var tags := _tag_rects(s, h)
	var n := seats.size()
	# The owner's pick: one column up to 5 seated, two from 6.
	var variants := ["side2" if n > 5 else "side1"]
	for v in variants:
		_layout(seats, v, picker, tags)
		_clearance(seats, picker, v, tags)
		await _proto_shot("e_%s" % v, [seats[0].card, picker] + seats.slice(1).map(func(x): return x.card))
	if OS.get_environment("CL_ONLINE_LONG") != "1":
		return
	# Long Steam names on yours and two others, in each caption treatment.
	var picks := [0, 1, seats.size() - 1]
	for j in picks.size():
		seats[picks[j]].label.text = LONG_NAMES[j]
	for mode in ["clip", "ellipsis", "shrink"]:
		for st in seats:
			_caption(st.label, font, mode)
		_layout(seats, variants[-1], picker, tags)
		await _proto_shot("e_long_%s" % mode, [])

func _seat(k: int, count: int, room: Node, world: World3D, src, nm: String, font: Font, screen: Control) -> Dictionary:
	var scene: Node = (load(CUSTOMIZATION) as PackedScene).instantiate()
	var character: Node3D = scene.get_node("main character2")
	_unown(character)
	character.get_parent().remove_child(character)
	scene.free()
	var mesh: MeshInstance3D = character.get_node("Armature/Skeleton3D/character mesh")
	var blink = character.get_node_or_null("character blink")
	var eyes: Material = mesh.get_active_material(2).duplicate()
	if blink:
		eyes.set("albedo_texture", blink.texture_eye_open)
		blink.free()
	mesh.set_surface_override_material(2, eyes)
	var holder := Node3D.new()
	room.add_child(holder)
	holder.position = ROOM_COPY + Vector3((k - (count - 1) * 0.5) * ROW_GAP, 0.0, ROW_Z)
	holder.rotation.y = PI
	holder.add_child(character)
	var a = character.get_node("Armature/Skeleton3D/customization assigner")
	var look := look_of(src)
	if look[0] != "none": a.assign_hat(look[0])
	if look[1] != "none": a.assign_glasses(look[1])
	if look[2] != "": a.assign_suit_color(look[2])
	for g in character.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 << (SEAT_LAYER_BIT + k)
	var vp := SubViewport.new()
	vp.world_3d = world
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = _fov
	cam.near = 0.05
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.cull_mask = 1 | (1 << (SEAT_LAYER_BIT + k))
	vp.add_child(cam)
	cam.current = true
	var st := {"k": k, "name": nm, "look": look, "double": character, "assigner": a, "vp": vp, "cam": cam}
	st.card = _card(st, font)
	if screen:
		screen.add_sibling(st.card)
	else:
		add_child(st.card)
	return st

func _aim(st: Dictionary) -> void:
	var character: Node3D = st.double
	var menu := (character.global_transform * _pose).orthonormalized()
	var head: Vector3 = st.assigner.bone_attachment_glasses.global_position
	var face := -character.global_basis.z
	face.y = 0.0
	face = face.normalized()
	var off := menu.origin - head
	st.cam.global_transform = Transform3D(Basis.from_euler(Vector3(menu.basis.get_euler().x, atan2(face.x, face.z), 0.0)),
		head + face * Vector2(off.x, off.z).length() + Vector3.UP * off.y)

# The local Polaroid at its own size; the layout scales it.
func _card(st: Dictionary, font: Font) -> Control:
	var size := CARD
	var card := Control.new()
	card.name = "Card%d" % (st.k + 1)
	card.size = size
	card.pivot_offset = Vector2.ZERO
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.84, 0.77)
	sb.border_color = Color(0.7, 0.67, 0.6)
	sb.set_border_width_all(1)
	paper.add_theme_stylebox_override("panel", sb)
	paper.size = size
	card.add_child(paper)
	var pr := Rect2(6, 6, size.x - 12, size.y - 30)
	var photo := TextureRect.new()
	photo.texture = (st.vp as SubViewport).get_texture()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.position = pr.position
	photo.size = pr.size
	card.add_child(photo)
	var grime := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = _grime
	m.set_shader_parameter("seed", float(st.k) * 3.7)
	grime.material = m
	grime.size = size
	card.add_child(grime)
	var label := Label.new()
	label.text = st.name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	if font:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.18, 0.16, 0.14))
	label.position = Vector2(0, size.y - 23)
	label.size = Vector2(size.x, 18)
	card.add_child(label)
	st.label = label
	var tape := ColorRect.new()
	tape.color = Color(0.83, 0.78, 0.58, 0.8)
	tape.size = Vector2(size.x * 0.42, 11)
	tape.position = Vector2(size.x * 0.29, -5)
	tape.pivot_offset = tape.size * 0.5
	tape.rotation = deg_to_rad(-4.0 if st.k % 2 == 0 else 3.0)
	card.add_child(tape)
	st.photo_rect = pr
	return card

func _place(st: Dictionary, pos: Vector2, scale: float) -> void:
	var c: Control = st.card
	# Scaled and tilted about its centre, so the unscaled rect sits where the scaled one is centred.
	c.pivot_offset = CARD * 0.5
	c.position = pos + CARD * 0.5 * (scale - 1.0)
	c.scale = Vector2(scale, scale)
	st.at = pos
	c.rotation = deg_to_rad(TILTS[st.k % TILTS.size()] * (0.5 if scale > 1.0 else 1.0))
	var pr: Rect2 = st.photo_rect
	(st.vp as SubViewport).size = Vector2i(roundi(pr.size.x * 2.0 * maxf(scale, 1.0)), roundi(pr.size.y * 2.0 * maxf(scale, 1.0)))

# Yours large at the top left with the picker under it; the others, smaller, down the right wall: one
# column (side1), two (side2), or none (solo).
func _layout(seats: Array, v: String, picker: Control, tags: Array) -> void:
	var big := BIG
	while big > BIG_MIN and _blocks(big, picker, tags):
		big -= 0.05
	_place(seats[0], BIG_AT, big)
	picker.position = _picker_at(big, picker)
	var others := seats.slice(1)
	var cols := 1 if v == "side1" else 2
	var rows := ceili(others.size() / float(cols))
	var avail := SIDE_BOTTOM - SIDE_TOP
	var scale := minf(1.0, (avail - GAP * (rows - 1)) / (rows * CARD.y))
	var w := CARD.x * scale
	var hgt := CARD.y * scale
	var right := 960.0 - MARGIN
	var left := right - w * cols - GAP * (cols - 1)
	# Filled a row at a time; a last card alone in its row is centred under the pair above it.
	for j in others.size():
		var st: Dictionary = others[j]
		st.card.visible = v != "solo"
		var row := j / cols
		var col := j % cols
		var x := left + col * (w + GAP)
		if cols == 2 and j == others.size() - 1 and col == 0:
			x = left + (w + GAP) * 0.5
		_place(st, Vector2(x, SIDE_TOP + row * (hgt + GAP)), scale)
	var parts := PackedStringArray()
	for st in seats:
		parts.append("%s x%.2f %s" % [st.name, st.card.scale.x, Rect2(st.at, CARD * st.card.scale.x)])
	say("LAYOUT %s: picker %s | %s" % [v, Rect2(picker.position, picker.size * picker.scale), " | ".join(parts)])

# A caption as the local card draws it (clip), cut with an ellipsis, or shrunk to CAPTION_MIN before the cut.
func _caption(label: Label, font: Font, mode: String) -> void:
	var px := CAPTION
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if mode == "clip" else TextServer.OVERRUN_TRIM_ELLIPSIS
	var room := label.size.x - 6.0
	if mode == "shrink" and font:
		while px > CAPTION_MIN and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
	label.add_theme_font_size_override("font_size", px)
	var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x if font else 0.0
	say("CAPTION %s '%s' %d px: %.0f of %.0f wide%s" % [mode, label.text, px, wide, room, "" if wide <= room else ", over"])

func _picker_at(big: float, picker: Control) -> Vector2:
	return Vector2(BIG_AT.x + (CARD.x * big - picker.size.x * picker.scale.x) * 0.5, BIG_AT.y + CARD.y * big + 14.0)

# Whether your card at this size, or the picker under it, covers a room name tag (the buttons aside).
func _blocks(big: float, picker: Control, tags: Array) -> bool:
	var card := Rect2(BIG_AT, CARD * big).grow(4.0)
	var pick := Rect2(_picker_at(big, picker), picker.size * picker.scale)
	for t in tags:
		if String(t[0]).begins_with("tag ") and (card.intersects(t[1]) or pick.intersects(t[1])):
			return true
	return false

# The room's name tags as drawn (billboards: their text's width and height about their centre, along the
# camera's axes) and the buttons on the right, on screen.
func _tag_rects(s: Node, h) -> Array:
	var pv := s.get_node("LobbyPreviewViewport") as SubViewport
	var cam := pv.get_camera_3d()
	var tr := s.get_node_or_null("Lobby/Control/TextureRect") as Control
	var out := []
	if cam == null or tr == null:
		say("WARN clearance: no preview camera or screen")
		return out
	var to_screen := func(w: Vector3) -> Vector2: return tr.global_position + cam.unproject_position(w) * tr.size / Vector2(pv.size)
	for k in h.nametags.size():
		var t = h.nametags[k]
		if not (t is Node) or not t.is_visible_in_tree() or str(t.get("text")) == "":
			continue
		if t is Label3D:
			var l := t as Label3D
			var f: Font = l.font if l.font else ThemeDB.fallback_font
			var half := Vector2(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x, f.get_height(l.font_size)) * l.pixel_size * 0.5
			var right := cam.global_basis.x * half.x
			var up := cam.global_basis.y * half.y
			var a: Vector2 = to_screen.call(l.global_position - right + up)
			var b: Vector2 = to_screen.call(l.global_position + right - up)
			out.append(["tag " + l.text, Rect2(a, Vector2.ZERO).expand(b)])
		elif t is Control:
			out.append(["tag " + str(t.text), (t as Control).get_global_rect()])
		else:
			say("WARN clearance: name tag %d is a %s" % [k, t.get_class()])
	for b in ["SkipIntroButton", "StartButton", "PlaylistButton"]:
		var c := s.find_child(b, true, false) as Control
		if c and c.is_visible_in_tree():
			out.append([b, c.get_global_rect()])
	say("tags: %s" % " | ".join(out.map(func(t): return "%s %s" % [t[0], t[1]])))
	return out

# Each card's and the picker's nearest room name tag or button.
func _clearance(seats: Array, picker: Control, v: String, theirs: Array) -> void:
	var ours := [["card " + str(seats[0].name), Rect2(seats[0].at, CARD * seats[0].card.scale.x).grow(4.0)],
		["picker", Rect2(picker.position, picker.size * picker.scale)]]
	for st in seats.slice(1):
		if st.card.visible:
			ours.append(["card " + str(st.name), Rect2(st.at, CARD * st.card.scale.x).grow(4.0)])
	for o in ours:
		var worst := INF
		var near := ""
		for t in theirs:
			var a: Rect2 = o[1]
			var b: Rect2 = t[1]
			var gap := maxf(maxf(b.position.x - a.end.x, a.position.x - b.end.x), maxf(b.position.y - a.end.y, a.position.y - b.end.y))
			if gap < worst:
				worst = gap
				near = t[0]
		say("%s %s %s: nearest %s, %.0f px%s" % ["CLEAR" if worst >= 0.0 else "WARN overlap", v, o[0], near, worst, "" if worst >= 0.0 else " (inside)"])

# The local outfit picker's own rows (hat, a copy of it with Better Couch Lobby's glasses icon, suit), the
# hat row lit as the local lobby lights its active element.
func _picker_rows(screen: Control) -> Control:
	var ctl: Node = (load(CONTROLS) as PackedScene).instantiate()
	var hat: Control = ctl.hbox_selection_hat
	var suit: Control = ctl.hbox_selection_suit
	var col := VBoxContainer.new()
	col.name = "OutfitPicker"
	col.add_theme_constant_override("separation", 4)
	var flags := Node.DUPLICATE_GROUPS | Node.DUPLICATE_USE_INSTANTIATION
	var rows := [hat.duplicate(flags), hat.duplicate(flags), suit.duplicate(flags)]
	var icon_rel := hat.get_path_to(ctl.hat_picker_element)
	var suit_icon_rel := suit.get_path_to(ctl.color_picker_element)
	var icon_file := ""
	if _loader and _loader.dir_of("couch_lobby") != "":
		icon_file = String(_loader.dir_of("couch_lobby")).path_join("glasses_selection.png")
	var icons := [rows[0].get_node(icon_rel), rows[1].get_node(icon_rel), rows[2].get_node(suit_icon_rel)]
	if icon_file != "" and FileAccess.file_exists(icon_file):
		(icons[1] as TextureRect).texture = ImageTexture.create_from_image(Image.load_from_file(icon_file))
	else:
		say("WARN proto: no glasses icon at '%s'" % icon_file)
	for r in rows:
		r.visible = true
		col.add_child(r)
		for c in r.find_children("*", "CanvasItem", true, false):
			c.self_modulate.a = 0.5
	icons[0].self_modulate.a = 1.0
	ctl.free()
	if screen:
		screen.add_sibling(col)
	else:
		add_child(col)
	col.reset_size()
	col.scale = Vector2(1.6, 1.6)
	say("picker rows %s, icons %s" % [col.size, icons.map(func(i): return (i as Control).size)])
	return col

func _proto_shot(tag: String, nodes: Array) -> void:
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(tag + ".png"))
	say("PROTO %s: %d nodes" % [tag, nodes.size()])

static func _chain(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _unown(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_unown(c)

# --- the shipped picker ---------------------------------------------------------------------------

var _fails := 0

func ok(label: String, cond, extra = "") -> void:
	if not cond:
		_fails += 1
	say("%s %s  %s" % ["PASS" if cond else "FAIL", label, str(extra)])

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _built(s: Node, h) -> void:
	var pk: Node = h.get_node_or_null("CouchLobbyOnlinePicker")
	ok("the picker hangs off the lobby handler", pk != null)
	if pk == null:
		say("DONE fails=%d" % _fails)
		return
	pk.persist = false
	await _frames(5)
	var me := multiplayer.get_unique_id()
	var seated: int = s.player_order_by_seat.values().filter(func(v): return v > 0).size()
	ok("a card for every seated player", pk._seats.size() == seated, [pk._seats.size(), seated])
	ok("the picker is shown", pk._picker.visible and pk._seats.values().all(func(st): return st.card.visible))
	var mine: Dictionary = {}
	for st in pk._seats.values():
		if st.id == me:
			mine = st
	ok("your card is at the top left, x%.2f" % pk.BIG, not mine.is_empty() and mine.at == pk.BIG_AT and mine.scale == pk.BIG, mine.get("scale"))
	ok("the picker is on whole pixels, x%.2f" % pk.PICKER_SCALE, pk._picker.position == pk._picker.position.round() and pk._picker.scale == Vector2.ONE * pk.PICKER_SCALE, [pk._picker.position, pk._picker.scale])
	var theirs := _tag_rects(s, h)
	var ours := [["picker", Rect2(pk._picker.position, pk._picker.size * pk._picker.scale)]]
	for st in pk._seats.values():
		ours.append(["card " + st.label.text, Rect2(st.at, pk.CARD * st.scale).grow(4.0 if st.id == me else 0.0)])
	for o in ours:
		var hit := theirs.filter(func(t): return (o[1] as Rect2).intersects(t[1]))
		ok("%s clear of the room's tags and buttons" % o[0], hit.is_empty(), [o[1], hit])
	var by_k: Array = pk._seats.keys()
	by_k.sort()
	say("LAYOUT built: picker %s | %s" % [ours[0][1], " | ".join(by_k.map(func(k): return "%s x%.2f %s" % [pk._seats[k].label.text, pk._seats[k].scale, pk._seats[k].at]))])
	await _proto_shot("b_%d" % seated, [])
	if OS.get_environment("CL_ONLINE_SIZES") == "1":
		await _sizes(pk, mine, theirs, seated)
	# Each card wears its slot's outfit.
	for k in pk._seats:
		ok("card %d wears slot %d's outfit" % [k, k], look_of(pk._seats[k].assigner) == look_of(h.customization_assigners[k]), [look_of(pk._seats[k].assigner), look_of(h.customization_assigners[k])])
	# By ui_* actions, as a pad or the keyboard drives it.
	var was: Array = pk.current()
	pk._icons[0].grab_focus()
	await _frames(2)
	ok("the hat row lights when focused", pk._icons[0].self_modulate.a == 1.0 and pk._icons[2].self_modulate.a == pk.DIM)
	await _action("ui_right")
	var now: Array = pk.current()
	ok("ui_right steps the hat", now[0] != was[0] and now.slice(1) == was.slice(1), [was, now])
	ok("left and right stay on the row", pk._icons[0].has_focus())
	await _frames(6)
	ok("your slot and card show the new hat", str(h.customization_assigners[mine.k].get_assigned_hat()) == (now[0] if now[0] != "" else "none") and look_of(mine.assigner)[0] == look_of(h.customization_assigners[mine.k])[0], [now[0], look_of(mine.assigner)])
	var data = NetworkManager.active_backend.connected_players.get(me)
	ok("the room's data has it", data is Dictionary and data.get("customization") == now, data.get("customization") if data is Dictionary else data)
	ok("so does the outfit the game saves", [Globals.active_cosmetic_hat, Globals.active_cosmetic_glasses, Globals.active_cosmetic_suit_color] == now)
	await _action("ui_down")
	var blocked: bool = str(now[0]) in pk.no_glasses_hats
	ok("ui_down goes to the next row", pk._icons[2 if blocked else 1].has_focus(), [pk._icons.map(func(i): return i.has_focus())])
	if not blocked:
		await _action("ui_down")
	ok("then the suit row", pk._icons[2].has_focus())
	await _action("ui_left")
	ok("ui_left steps the suit", pk.current()[2] != now[2], [now, pk.current()])
	await _action("ui_down")
	ok("under the suit row is LEAVE", h.back_button.has_focus(), get_viewport().gui_get_focus_owner())
	await _action("ui_up")
	var up = get_viewport().gui_get_focus_owner()
	say("NOTE up from LEAVE: %s" % (s.get_path_to(up) if up else "nothing"))
	ok("up from LEAVE reaches the picker", up == pk._icons[2], up)
	# A hat that blocks glasses: they come off, the row fades and up and down pass it.
	var guard := 0
	if pk.current()[1] == "" and not (str(pk.current()[0]) in pk.no_glasses_hats):
		pk.pick(1, 1)
	var worn := str(pk.current()[1])
	pk.pick(0, 1)
	while not (str(pk.current()[0]) in pk.no_glasses_hats) and guard < 40:
		pk.pick(0, 1)
		guard += 1
	await _frames(3)
	var cur: Array = pk.current()
	ok("under %s the glasses are off" % cur[0], cur[1] == "", cur)
	ok("and the glasses row fades and takes no focus", is_equal_approx(pk._rows[1].modulate.a, pk.BLOCKED_ROW_ALPHA) and pk._icons[1].focus_mode == Control.FOCUS_NONE)
	ok("a glasses pick does nothing then", not pk.pick(1, 1))
	await _proto_shot("b_%d_blocked" % seated, [])
	# Past it, and any other blocking hat after it, the glasses are back on you and in the room's data.
	pk.pick(0, 1)
	while str(pk.current()[0]) in pk.no_glasses_hats and guard < 80:
		pk.pick(0, 1)
		guard += 1
	await _frames(6)
	data = NetworkManager.active_backend.connected_players.get(me)
	ok("the glasses it took off come back with %s" % pk.current()[0], worn != "" and pk.current()[1] == worn and look_of(mine.assigner)[1] == worn
		and data is Dictionary and data.get("customization") == pk.current(), [worn, pk.current(), look_of(mine.assigner), data.get("customization") if data is Dictionary else data])
	var hats: Array = pk._lists()[0]
	ok("every hat in the list has its model on your double", hats.all(func(id): return id == "" or mine.assigner.bone_attachment_hat.has_node(NodePath(id))), hats.size())
	# A long Steam name ends in an ellipsis inside the caption.
	for st in pk._seats.values():
		if st.id != me:
			st.label.text = LONG_NAMES[0]
			break
	mine.label.text = LONG_NAMES[1]
	await _frames(2)
	ok("captions cut long names with an ellipsis", pk._seats.values().all(func(st): return st.label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and st.label.clip_text))
	await _proto_shot("b_%d_long" % seated, [])
	if OS.get_environment("CL_ONLINE_CHAT") == "1":
		await _chat(s, h, pk, mine, seated)
	say("DONE fails=%d" % _fails)

# CL_ONLINE_SIZES=1: your card and the picker at other sizes, shot for the owner's pick. A card scale of 0 keeps
# the layout's. "whole" draws the 26-px row icons at their own size in their 32-px boxes; "stretched" fills the
# box with them, as the local panel does.
const SIZES := [["g_card150_15x_whole", 0.0, 1.5, true], ["h_card150_15x_stretched", 0.0, 1.5, false],
	["c_card150_1x_whole", 0.0, 1.0, true]]

func _sizes(pk: Node, mine: Dictionary, theirs: Array, seated: int) -> void:
	pk.set_process(false)
	var was := [mine.scale, pk._picker.position, pk._picker.scale, pk._icons.map(func(i): return i.stretch_mode)]
	for v in SIZES:
		var big: float = v[1] if v[1] > 0.0 else was[0]
		pk._place(mine, pk.BIG_AT, big)
		for i in pk._icons.size():
			pk._icons[i].stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if v[3] else TextureRect.STRETCH_SCALE
		var ps: float = v[2]
		pk._picker.scale = Vector2(ps, ps)
		var at := Vector2(pk.BIG_AT.x + (pk.CARD.x * big - pk._picker.size.x * ps) * 0.5, pk.BIG_AT.y + pk.CARD.y * big + pk.PICKER_BELOW)
		pk._picker.position = at.round()
		await _frames(4)
		var card := Rect2(pk.BIG_AT, pk.CARD * big).grow(4.0)
		var pick := Rect2(pk._picker.position, pk._picker.size * ps)
		var hit := theirs.filter(func(t): return card.intersects(t[1]) or pick.intersects(t[1]))
		say("SIZE %s: card x%.2f %s picker x%.2f %s hits %s" % [v[0], big, card, ps, pick, hit])
		await _proto_shot("s_%d_%s" % [seated, v[0]], [])
	for i in pk._icons.size():
		pk._icons[i].stretch_mode = was[3][i]
	pk._place(mine, pk.BIG_AT, was[0])
	pk._picker.position = was[1]
	pk._picker.scale = was[2]
	pk.set_process(true)
	await _frames(4)

# CL_ONLINE_CHAT=1, with MachineParty+ on every peer (run_online.sh --all=<its folder>): its chat feed and
# its open chat window over the picker, shot and measured, and the picker's way to LEAVE and back with its
# lobby button in the room. Its feed shows for 8 s after each line or join.
func _chat(s: Node, h, pk: Node, mine: Dictionary, seated: int) -> void:
	var hud: Node = get_tree().root.get_node_or_null("ChatHud")
	ok("MachineParty+'s chat is in the room", hud != null)
	if hud == null:
		return
	var toggle: Node = s.find_child("MPSB_PublicToggle", true, false)
	say("NOTE MachineParty+'s public toggle: %s" % (str(s.get_path_to(toggle)) + " " + str((toggle as Control).get_global_rect()) if toggle else "none"))
	for i in 3:
		hud._push_feed_line("[color=#8cffb0][b]%s[/b][/color]: %s" % [LONG_NAMES[i % LONG_NAMES.size()], "see you in the next round"])
	await _frames(2)
	var card := Rect2(mine.at, pk.CARD * mine.scale)
	var picker := Rect2(pk._picker.position, pk._picker.size * pk._picker.scale)
	var feed: Rect2 = (hud._feed_panel as Control).get_global_rect()
	say("NOTE chat feed %s over your card %s by %s, over the picker %s by %s" % [feed, card, feed.intersection(card).size, picker, feed.intersection(picker).size])
	await _proto_shot("b_%d_chat_feed" % seated, [])
	hud.expand()
	await _frames(2)
	var win: Rect2 = (hud._window as Control).get_global_rect()
	say("NOTE chat window %s over your card by %s, over the picker by %s; focus %s" % [win, win.intersection(card).size, win.intersection(picker).size, get_viewport().gui_get_focus_owner()])
	await _proto_shot("b_%d_chat_open" % seated, [])
	hud._collapse()
	await _frames(2)
	pk._icons[2].grab_focus()
	await _action("ui_down")
	ok("with MachineParty+, under the suit row is still LEAVE", h.back_button.has_focus(), get_viewport().gui_get_focus_owner())
	await _action("ui_up")
	ok("and up from LEAVE the picker", get_viewport().gui_get_focus_owner() == pk._icons[2], get_viewport().gui_get_focus_owner())

func _action(name: String) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)
	var r := InputEventAction.new()
	r.action = name
	r.pressed = false
	Input.parse_input_event(r)
	await _frames(2)
