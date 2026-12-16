extends Node

# Child of the online lobby's MultiplayerMenuLobbyHandler (the Steam room's and the debug lobby's). Over the
# room: your Polaroid large at the top left with the local lobby's hat, glasses and suit rows under it, the
# other seated players' smaller down the right. Each card films a double of its slot's character in a copy of
# the room far outside the room camera's view, as the local close-ups do. A pick goes out through the outfit
# node (online_outfit.gd); the cards copy their slots, so another player's pick shows on theirs.

const CUSTOMIZATION := "res://scenes/character_customization.tscn"
const MENU_CAMERA := "viewport_character preview/character preview camera parent/camera_character preview feed"
const CONTROLS := "res://scenes/local_lobby/components/local_lobby_player_controls.tscn"
const SCREEN := "Lobby/Control/TextureRect"
const PREVIEW := "LobbyPreviewViewport"
const ROOM := "lobby environment1"
const ROOM_COPY := Vector3(400, 0, 0)
const ROW_Z := 2.0
const ROW_GAP := 1.2
const SEAT_LAYER_BIT := 10
# The local Polaroid's size and look (close_ups.gd), scaled as a whole.
const CARD := Vector2(112, 104)
const TILTS := [-2.5, 1.8, -1.2, 2.6, -2.0, 1.2, -2.8, 2.2]
# Yours, at a size that with the picker under it clears the room's name tags (your own, at 4 seated).
const BIG := 1.5
const BIG_AT := Vector2(8, 10)
const MARGIN := 24.0
const GAP := 8.0
# The others' columns end well above SKIP INTRO (y 430), their tilt included.
const SIDE_TOP := 10.0
const SIDE_BOTTOM := 404.0
# One column up to this many others, two past it.
const ONE_COLUMN := 4
const CAPTION := 13
# The local panel's rows, scaled as a whole and placed on whole pixels.
const PICKER_SCALE := 1.5
const PICKER_BELOW := 14.0
const DIM := 0.5
const BLOCKED_ROW_ALPHA := 0.55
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

# The game's hats and suit colours are its lobby panel's constants (game_lists). Its glasses and the Customize
# screen's glasses rule have no list of their own in the game, so they are written here ("" is none, as Globals
# saves it).
const CONTROLS_SCRIPT := "res://scenes/local_lobby/scripts/local_lobby_player_controls.gd"
const GLASSES := ["", "sunglasses", "reading_glasses"]
const NO_GLASSES_HATS := ["maska_helmet", "rubiks_cube"]

# Set by main.gd: the game's lists plus More Cosmetics', and the outfit node.
var hats: Array = []
var glasses: Array = GLASSES
var suits: Array = []
var no_glasses_hats: Array = NO_GLASSES_HATS
var outfit: Node
var note: Callable
# The game's outfit save on a pick; a test turns it off.
var persist := true

# The glasses row's icon, Better Couch Lobby's own.
var icon_path := ""

# [hats, suits] from the game's lobby panel, its "none" as "": empty if the game renames them.
static func game_lists() -> Array:
	var sc = load(CONTROLS_SCRIPT)
	var c: Dictionary = sc.get_script_constant_map() if sc is Script else {}
	var h = c.get("hats")
	var su = c.get("suit_colors")
	return [(h as Array).map(func(id): return "" if id == "none" else id) if h is Array else [], (su as Array).duplicate() if su is Array else []]

var _scene: Node
var _built := false
var _failed := false
var _shown := false
var _pose: Transform3D
var _fov := 0.0
var _grime: Shader
var _font: Font
var _screen: Control
var _room: Node3D
var _world: World3D
# Slot index to its card's state, for every seated slot.
var _seats: Dictionary = {}
var _order: Array = []
var _picker: Control
var _rows: Array = []
var _icons: Array = []
var _arrows: Array = []
var _tween: Tween
var _hover := -1
# The glasses a blocking hat took off your outfit, put back once the hat allows them.
var _kept := ""

static func look_of(assigner) -> Array:
	var shown := "none"
	for c in assigner.bone_attachment_glasses.get_children():
		if c is Node3D and c.visible:
			shown = str(c.name)
			break
	return [str(assigner.get_assigned_hat()), shown, str(assigner.assigned_suit_color)]

# The next item in a row's list; an item the list lacks counts as its first.
static func stepped(list: Array, current: String, dir: int) -> String:
	if list.is_empty():
		return current
	var i := maxi(list.find(current), 0)
	return str(list[wrapi(i + dir, 0, list.size())])

# One step on one row (0 hat, 1 glasses, 2 suit). A hat that blocks glasses takes them off, and the glasses
# row does not move under one, as the Customize screen does. Stepping off such a hat puts `kept` back on.
static func picked(was: Array, row: int, dir: int, lists: Array, blocking: Array, kept := "") -> Array:
	var o := was.duplicate()
	if row == 1 and str(o[0]) in blocking:
		return o
	o[row] = stepped(lists[row], str(o[row]), dir)
	if str(o[0]) in blocking:
		o[1] = ""
	elif str(was[0]) in blocking and kept != "":
		o[1] = kept
	return o

# The others' places: one column up to ONE_COLUMN, two past it, filled a row at a time; a last card alone in
# its row sits centred under the pair above. Returns [scale, positions].
static func side_places(others: int, screen_w: float) -> Array:
	if others <= 0:
		return [1.0, []]
	var cols := 1 if others <= ONE_COLUMN else 2
	var rows := ceili(others / float(cols))
	var scale := minf(1.0, (SIDE_BOTTOM - SIDE_TOP - GAP * (rows - 1)) / (rows * CARD.y))
	var w := CARD.x * scale
	var left := screen_w - MARGIN - w * cols - GAP * (cols - 1)
	var out := []
	for j in others:
		var col := j % cols
		var x := left + col * (w + GAP)
		if cols == 2 and j == others - 1 and col == 0:
			x = left + (w + GAP) * 0.5
		out.append(Vector2(x, SIDE_TOP + (j / cols) * (CARD.y * scale + GAP)))
	return [scale, out]

func _process(_delta: float) -> void:
	if _failed:
		return
	var h = get_parent()
	if _scene == null:
		_scene = h.owner if h.owner else get_tree().current_scene
		if not ("player_order_by_seat" in _scene):
			_failed = true
			_say("couch_lobby: the online lobby has no seat order; no outfit picker")
			return
	var on: bool = h.active and h.root.is_visible_in_tree() and NetworkManager.active_backend != null \
		and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	var slots := _slots(h) if on else []
	var me := multiplayer.get_unique_id() if on else 0
	on = on and slots.any(func(s): return s[1] == me)
	if not on:
		_show(false)
		return
	if not _built:
		_build(h)
		if _failed:
			return
	if slots != _order:
		_reseat(h, slots, me)
	_show(true)
	for k in _seats:
		var st: Dictionary = _seats[k]
		if st.aim_in > 0:
			st.aim_in -= 1
			if st.aim_in == 0:
				_aim(st)
				# More Cosmetics adds its models to the double's assigner as it enters the tree, maybe later
				# than the first dressing.
				if not st.look.is_empty():
					_dress(st, st.look)
		var look := look_of(h.customization_assigners[k])
		if look != st.look:
			_dress(st, look)
	_light()

# Seated slots as [slot, network id], in the handler's order: update_player_list counts every seat entry.
func _slots(h) -> Array:
	var out := []
	var k := 0
	for id in _scene.player_order_by_seat.values():
		if id > 0 and k < h.players.size() and h.players[k].visible:
			out.append([k, id])
		k += 1
	return out

func _build(h) -> void:
	var preview := _scene.get_node_or_null(PREVIEW) as SubViewport
	_screen = _scene.get_node_or_null(SCREEN) as Control
	_room = h.players[0].get_parent().get_parent() as Node3D if h.players.size() > 0 else null
	var probe: Node = (load(CUSTOMIZATION) as PackedScene).instantiate()
	var mcam := probe.get_node_or_null(MENU_CAMERA) as Camera3D
	var mchar := probe.get_node_or_null("main character2") as Node3D
	if preview == null or _screen == null or _room == null or _room.get_node_or_null(ROOM) == null or mcam == null or mchar == null:
		probe.free()
		_failed = true
		_say("couch_lobby: the online lobby is not laid out as expected; no outfit picker")
		return
	_pose = _chain(mchar).affine_inverse() * _chain(mcam)
	_fov = mcam.fov
	probe.free()
	_grime = Shader.new()
	_grime.code = GRIME
	_world = preview.find_world_3d()
	var copy: Node3D = _room.get_node(ROOM).duplicate()
	copy.name = "CouchLobbyRoomCopy"
	_room.add_child(copy)
	copy.position = ROOM_COPY
	var lamp_src := _room.get_node_or_null("OmniLight3D") as OmniLight3D
	if lamp_src:
		var lamp: OmniLight3D = lamp_src.duplicate()
		_room.add_child(lamp)
		lamp.position = ROOM_COPY + lamp_src.position
	_font = (h.back_button as Button).get_theme_font("font")
	_picker = _picker_rows(h)
	_built = true

func _reseat(h, slots: Array, me: int) -> void:
	_order = slots.duplicate(true)
	var b = NetworkManager.active_backend
	var keep := {}
	for s in slots:
		var k: int = s[0]
		var id: int = s[1]
		var data = b.connected_players.get(id)
		var nm := str(data.get("name", "")) if data is Dictionary else ""
		if _seats.has(k) and _seats[k].id == id:
			_seats[k].label.text = nm
		else:
			if _seats.has(k):
				_unseat(_seats[k])
			_seats[k] = _seat(k, h.players.size(), id, nm)
		keep[k] = true
	for k in _seats.keys():
		if not keep.has(k):
			_unseat(_seats[k])
			_seats.erase(k)
	_layout(me)

func _seat(k: int, count: int, id: int, nm: String) -> Dictionary:
	var scene: Node = (load(CUSTOMIZATION) as PackedScene).instantiate()
	var character: Node3D = scene.get_node("main character2")
	_unown(character)
	character.get_parent().remove_child(character)
	scene.free()
	# Eyes open: the blink node would close them on its own timer, mid-photo.
	var mesh: MeshInstance3D = character.get_node("Armature/Skeleton3D/character mesh")
	var blink = character.get_node_or_null("character blink")
	var eyes: Material = mesh.get_active_material(2).duplicate()
	if blink:
		eyes.set("albedo_texture", blink.texture_eye_open)
		blink.free()
	mesh.set_surface_override_material(2, eyes)
	var holder := Node3D.new()
	holder.name = "CouchLobbyDouble%d" % k
	_room.add_child(holder)
	holder.position = ROOM_COPY + Vector3((k - (count - 1) * 0.5) * ROW_GAP, 0.0, ROW_Z)
	holder.rotation.y = PI
	holder.add_child(character)
	for g in character.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 << (SEAT_LAYER_BIT + k)
	var vp := SubViewport.new()
	vp.world_3d = _world
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = _fov
	cam.near = 0.05
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.cull_mask = 1 | (1 << (SEAT_LAYER_BIT + k))
	vp.add_child(cam)
	cam.current = true
	var st := {"k": k, "id": id, "holder": holder, "double": character, "assigner": character.get_node("Armature/Skeleton3D/customization assigner"),
		"vp": vp, "cam": cam, "look": [], "aim_in": 2, "at": Vector2.ZERO}
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _shown else SubViewport.UPDATE_DISABLED
	st.card = _card(st, nm)
	st.card.visible = _shown
	_screen.add_sibling(st.card)
	return st

func _unseat(st: Dictionary) -> void:
	for n in [st.card, st.vp, st.holder]:
		if is_instance_valid(n):
			n.queue_free()

# The double's layers again after each change: a hat or glasses model shown later keeps its own.
func _dress(st: Dictionary, look: Array) -> void:
	var a = st.assigner
	a.assign_hat(look[0])
	a.assign_glasses(look[1])
	if look[2] != "":
		a.assign_suit_color(look[2])
	for g in st.double.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 << (SEAT_LAYER_BIT + st.k)
	st.look = look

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

func _card(st: Dictionary, nm: String) -> Control:
	var card := Control.new()
	card.name = "CouchLobbyCard%d" % (st.k + 1)
	card.size = CARD
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.84, 0.77)
	sb.border_color = Color(0.7, 0.67, 0.6)
	sb.set_border_width_all(1)
	paper.add_theme_stylebox_override("panel", sb)
	paper.size = CARD
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(paper)
	var pr := Rect2(6, 6, CARD.x - 12, CARD.y - 30)
	var photo := TextureRect.new()
	photo.texture = (st.vp as SubViewport).get_texture()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.position = pr.position
	photo.size = pr.size
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(photo)
	var grime := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = _grime
	m.set_shader_parameter("seed", float(st.k) * 3.7)
	grime.material = m
	grime.size = CARD
	grime.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(grime)
	# Steam names run to 32 characters: cut with an ellipsis at the card's width (the owner's pick).
	var label := Label.new()
	label.text = nm
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _font:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", CAPTION)
	label.add_theme_color_override("font_color", Color(0.18, 0.16, 0.14))
	label.position = Vector2(3, CARD.y - 23)
	label.size = Vector2(CARD.x - 6, 18)
	card.add_child(label)
	st.label = label
	var tape := ColorRect.new()
	tape.color = Color(0.83, 0.78, 0.58, 0.8)
	tape.size = Vector2(CARD.x * 0.42, 11)
	tape.position = Vector2(CARD.x * 0.29, -5)
	tape.pivot_offset = tape.size * 0.5
	tape.rotation = deg_to_rad(-4.0 if st.k % 2 == 0 else 3.0)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tape)
	st.photo_rect = pr
	return card

func _place(st: Dictionary, pos: Vector2, scale: float) -> void:
	var c: Control = st.card
	# Scaled and tilted about its centre, so the unscaled rect sits where the scaled one is centred.
	c.pivot_offset = CARD * 0.5
	c.position = pos + CARD * 0.5 * (scale - 1.0)
	c.scale = Vector2(scale, scale)
	c.rotation = deg_to_rad(TILTS[st.k % TILTS.size()] * (0.5 if scale > 1.0 else 1.0))
	st.at = pos
	st.scale = scale
	var pr: Rect2 = st.photo_rect
	(st.vp as SubViewport).size = Vector2i(roundi(pr.size.x * 2.0 * maxf(scale, 1.0)), roundi(pr.size.y * 2.0 * maxf(scale, 1.0)))

# Yours at the top left, the picker under it, the others down the right.
func _layout(me: int) -> void:
	var mine: Dictionary = {}
	var others := []
	for k in _seats:
		if _seats[k].id == me:
			mine = _seats[k]
		else:
			others.append(_seats[k])
	others.sort_custom(func(a, b): return a.k < b.k)
	if not mine.is_empty():
		_place(mine, BIG_AT, BIG)
	_picker.position = (BIG_AT + Vector2((CARD.x * BIG - _picker.size.x * PICKER_SCALE) * 0.5, CARD.y * BIG + PICKER_BELOW)).round()
	var places: Array = side_places(others.size(), _screen.get_viewport_rect().size.x)
	for j in others.size():
		_place(others[j], places[1][j], places[0])

# The local panel's hat and suit rows, and the hat row again with the glasses icon: focusable, left and right
# step the row, up and down move between rows; under the suit row is LEAVE. The arrows take a click.
func _picker_rows(h) -> Control:
	var ctl: Node = (load(CONTROLS) as PackedScene).instantiate()
	var hat: Control = ctl.hbox_selection_hat
	var suit: Control = ctl.hbox_selection_suit
	var col := VBoxContainer.new()
	col.name = "CouchLobbyOutfitPicker"
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flags := Node.DUPLICATE_GROUPS | Node.DUPLICATE_USE_INSTANTIATION
	_rows = [hat.duplicate(flags), hat.duplicate(flags), suit.duplicate(flags)]
	var rels := [[hat.get_path_to(ctl.hat_picker_element), hat.get_path_to(ctl.hat_prev), hat.get_path_to(ctl.hat_next)],
		[suit.get_path_to(ctl.color_picker_element), suit.get_path_to(ctl.color_prev), suit.get_path_to(ctl.color_next)]]
	ctl.free()
	for r in 3:
		var rel: Array = rels[0 if r < 2 else 1]
		var row: Control = _rows[r]
		row.visible = true
		row.name = ["Hat", "Glasses", "Suit"][r]
		col.add_child(row)
		for c in row.find_children("*", "CanvasItem", true, false):
			c.self_modulate.a = DIM
		var icon := row.get_node(rel[0]) as Control
		icon.focus_mode = Control.FOCUS_ALL
		icon.gui_input.connect(_row_input.bind(r))
		icon.focus_entered.connect(_hover_sound.bind(h))
		_icons.append(icon)
		var pair := []
		for d in [-1, 1]:
			var arrow := row.get_node(rel[1 if d < 0 else 2]) as Control
			arrow.mouse_filter = Control.MOUSE_FILTER_STOP
			arrow.gui_input.connect(_arrow_input.bind(r, d))
			arrow.mouse_entered.connect(func():
				_hover = r
				_hover_sound(h))
			arrow.mouse_exited.connect(func(): _hover = -1)
			pair.append(arrow)
		_arrows.append(pair)
	var glasses_icon := _icon_texture()
	if glasses_icon and _icons[1] is TextureRect:
		(_icons[1] as TextureRect).texture = glasses_icon
	_screen.add_sibling(col)
	col.reset_size()
	col.scale = Vector2(PICKER_SCALE, PICKER_SCALE)
	col.visible = false
	return col

func _icon_texture() -> Texture2D:
	if icon_path == "" or not FileAccess.file_exists(icon_path):
		return null
	var image := Image.load_from_file(icon_path)
	return ImageTexture.create_from_image(image) if image else null

func _row_input(event: InputEvent, row: int) -> void:
	for d in [[-1, "ui_left"], [1, "ui_right"]]:
		if event.is_action_pressed(d[1], true):
			_icons[row].accept_event()
			pick(row, d[0])
			return

func _arrow_input(event: InputEvent, row: int, dir: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_arrows[row][0 if dir < 0 else 1].accept_event()
		pick(row, dir)

# Ours now: the last pick, else the join data, else the saved outfit the join data came from.
func current() -> Array:
	var me := multiplayer.get_unique_id()
	if outfit.outfits.has(me):
		return (outfit.outfits[me] as Array).duplicate()
	var b = NetworkManager.active_backend
	var data = b.connected_players.get(me) if b else null
	if data is Dictionary and outfit.valid(data.get("customization")):
		return (data["customization"] as Array).duplicate()
	return [Globals.active_cosmetic_hat, Globals.active_cosmetic_glasses, Globals.active_cosmetic_suit_color]

# One step on one row, sent to the room. False when nothing changed or the room took nothing.
func pick(row: int, dir: int) -> bool:
	var was := current()
	var now := picked(was, row, dir, _lists(), no_glasses_hats, _kept)
	if now == was or not outfit.set_outfit(now, persist):
		return false
	if not str(now[0]) in no_glasses_hats:
		_kept = ""
	elif str(was[1]) != "":
		_kept = str(was[1])
	var arrow: Control = _arrows[row][0 if dir < 0 else 1]
	arrow.self_modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(arrow, "self_modulate:a", DIM, 0.1)
	_press_sound(get_parent())
	return true

# A model that failed to load has no node and would show as nothing: such items are skipped, as the local
# panel skips them.
func _lists() -> Array:
	var me := multiplayer.get_unique_id()
	for st in _seats.values():
		if st.id == me:
			var a = st.assigner
			return [hats.filter(func(id): return id == "" or a.bone_attachment_hat.has_node(NodePath(id))),
				glasses.filter(func(id): return id == "" or a.bone_attachment_glasses.has_node(NodePath(id))), suits]
	return [hats, glasses, suits]

# The focused (or hovered) row lit, the others dim, as the local panel lights its active row. Under a hat that
# blocks glasses the glasses row fades and up and down pass it.
func _light() -> void:
	var blocked := str(current()[0]) in no_glasses_hats
	(_rows[1] as Control).modulate.a = BLOCKED_ROW_ALPHA if blocked else 1.0
	_icons[1].focus_mode = Control.FOCUS_NONE if blocked else Control.FOCUS_ALL
	if blocked and _icons[1].has_focus():
		_icons[0].grab_focus()
	var live := [0, 2] if blocked else [0, 1, 2]
	for j in live.size():
		var icon: Control = _icons[live[j]]
		icon.focus_neighbor_top = icon.get_path_to(_icons[live[maxi(j - 1, 0)]])
		icon.focus_neighbor_bottom = icon.get_path_to(_icons[live[j + 1]]) if j + 1 < live.size() else icon.get_path_to(get_parent().back_button)
		icon.focus_neighbor_left = NodePath(".")
		icon.focus_neighbor_right = NodePath(".")
	for r in 3:
		_icons[r].self_modulate.a = 1.0 if _icons[r].has_focus() or _hover == r else DIM

func _show(on: bool) -> void:
	if on == _shown or not _built:
		return
	_shown = on
	_kept = ""
	_picker.visible = on
	for st in _seats.values():
		st.card.visible = on
		(st.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func _hover_sound(h) -> void:
	var bc = h.back_button.get_node_or_null("ButtonClass")
	var sp = bc.get("speaker_hover") if bc else null
	if sp is AudioStreamPlayer:
		sp.play()

func _press_sound(h) -> void:
	var bc = h.back_button.get_node_or_null("ButtonClass")
	var sp = bc.get("speaker_press") if bc else null
	if sp is AudioStreamPlayer:
		sp.play()

func _say(msg: String) -> void:
	if note.is_valid():
		note.call(msg)
	else:
		print(msg)

static func _chain(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

static func _unown(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_unown(c)
