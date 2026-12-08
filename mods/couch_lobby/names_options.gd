extends Node

# Child of the main menu (main_menu.gd's node). Adds "Saved names" under Options' Language and a
# page that lists the saved names, where Y (a pad), Delete (keys) or the row's mark asks, in a box
# over the list, whether to delete one (Y, not X: the menu reads X as Back). The box opens on No;
# Back answers No. A page left open when the menu leaves the tree goes with it, Back's connections too.

const ROW_NAME := "CouchLobbySavedNamesButton"
const PAGE_NAME := "CouchLobbySavedNamesPage"
# In the page's units: the gap kept above the menu's Back, and between the delete marks and the scrollbar.
const GAP_ABOVE_BACK := 16.0
const BAR_GAP := 6.0
# The owner's pick: a dark box with a white border over the dimmed list, Yes and No side by side.
const BOX_FILL := Color(0.02, 0.03, 0.03, 1.0)
const BOX_EDGE := Color(1, 1, 1, 0.85)
const BOX_DIM := 0.35
const BOX_BUTTONS_APART := 40

var store
var menu: Control
var row: Button
var _language: Button
var _page: VBoxContainer = null
var _back: Button = null
var _parked: Array = []      # the game's own connections on its Back button while the page is open
var _back_neighbours: Array = []   # and its own up and down neighbours
var _hidden: Array = []
var _column := 0.0           # Options' rows' width, before they hide
var _scroll: ScrollContainer = null
var _asking := ""            # the name the box asks about, "" with no box
var _box: PanelContainer = null
var _return_focus: Control = null
var _rows_parked: Array = []   # [row, mouse_filter, focus_mode] while the box is up

func _ready() -> void:
	menu = get_parent()
	_attach.call_deferred()

# The game's "ES" is Spain's Spanish and "ES_ES" Latin America's.
static func lang_of(raw: String) -> String:
	var value := raw.to_upper().replace("-", "_")
	if value == "ZHT" or value == "ZH_TW" or value == "ZH_HK" or value == "ZH_MO" or value.begins_with("ZH_HANT"):
		return "ZHT"
	if value == "ZHS" or value == "ZH" or value == "ZH_CN" or value == "ZH_SG" or value.begins_with("ZH_HANS"):
		return "ZHS"
	if value == "ES" or value == "ES_ES":
		return value
	return "EN"

static func pick(en: String, zhs: String, zht: String, es: String, es_es: String) -> String:
	match lang_of(TranslationServer.get_locale()):
		"ZHS": return zhs
		"ZHT": return zht
		"ES": return es
		"ES_ES": return es_es
	return en

func _attach() -> void:
	_language = menu.get("options_language_button")
	if not (is_instance_valid(_language) and _language is Button) or _language.get_parent().has_node(ROW_NAME):
		return
	row = copy_button(_language, pick("Saved names", "已保存的名字", "已儲存的名字", "Nombres guardados", "Nombres guardados"))
	row.name = ROW_NAME
	_language.add_sibling(row)
	# Explicit neighbours would step over the new row.
	var below := _language.focus_neighbor_bottom
	if not below.is_empty():
		var next := _language.get_node_or_null(below)
		_language.focus_neighbor_bottom = _language.get_path_to(row)
		row.focus_neighbor_top = row.get_path_to(_language)
		if next is Control:
			row.focus_neighbor_bottom = row.get_path_to(next)
			next.focus_neighbor_top = next.get_path_to(row)
	row.pressed.connect(_open)
	Globals.locale_changed.connect(func(): row.text = pick("Saved names", "已保存的名字", "已儲存的名字", "Nombres guardados", "Nombres guardados"))

# A copy of the menu's own row, so it has its font, sounds and focus look; not its signals.
static func copy_button(like: Button, text: String) -> Button:
	var b: Button = like.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
	b.text = text
	b.visible = true
	b.disabled = false
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.focus_neighbor_top = NodePath()
	b.focus_neighbor_bottom = NodePath()
	return b

func _open() -> void:
	if _page != null or store == null:
		return
	var rows := _language.get_parent()
	_column = rows.size.x
	_hidden = []
	for ch in rows.get_children():
		if ch is CanvasItem and ch.visible:
			ch.visible = false
			_hidden.append(ch)
	# The menu's Back stays on screen (its prompt names each pad's own back button) and the menu presses it
	# on Back from any pad; while the page is open it only closes the page.
	_back = menu.get("options_back_button")
	_parked = []
	if _back is Button:
		for c in _back.pressed.get_connections():
			_parked.append(c)
			_back.pressed.disconnect(c["callable"])
		_back.pressed.connect(_close)
		_back_neighbours = [_back.focus_neighbor_top, _back.focus_neighbor_bottom]
		menu.set("current_back_button", _back)
	var options = menu.get("options_handler")
	if options:
		options.active = false
	_page = VBoxContainer.new()
	_page.name = PAGE_NAME
	rows.add_child(_page)
	_build("")

func _close() -> void:
	if _page == null:
		return
	# The menu presses Back for every pad's back button: with the box up, that answers No.
	if _asking != "":
		_dismiss(true)
		return
	_page.get_parent().remove_child(_page)
	_page.queue_free()
	_page = null
	_scroll = null
	_box = null
	_rows_parked = []
	if is_instance_valid(_back):
		_back.pressed.disconnect(_close)
		for c in _parked:
			_back.pressed.connect(c["callable"], c["flags"])
		if _back_neighbours.size() == 2:
			_back.focus_neighbor_top = _back_neighbours[0]
			_back.focus_neighbor_bottom = _back_neighbours[1]
	_parked = []
	_back_neighbours = []
	_back = null
	for ch in _hidden:
		if is_instance_valid(ch):
			ch.visible = true
	_hidden = []
	menu.set("current_back_button", menu.get("options_back_button"))
	var options = menu.get("options_handler")
	if options:
		options.active = true
	if GameManager.is_using_controller():
		row.grab_focus()

# focus_name: the row to focus after a rebuild ("" the first).
func _build(focus_name: String) -> void:
	for ch in _page.get_children():
		_page.remove_child(ch)
		ch.queue_free()
	var title := copy_button(_language, pick("Saved names", "已保存的名字", "已儲存的名字", "Nombres guardados", "Nombres guardados"))
	title.disabled = true
	title.focus_mode = Control.FOCUS_NONE
	_page.add_child(title)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var languages = menu.get("language_select_handler")
	if languages and languages.get("scroll_container") is ScrollContainer:
		scroll.theme = languages.scroll_container.theme
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_page.add_child(scroll)
	var first: Button = null
	var focus: Button = null
	var chain: Array[Button] = []
	var spacing := 0.0
	for n in store.names:
		var line := HBoxContainer.new()
		var b := copy_button(_language, "  " + n)
		b.name = "Name_" + n
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mark := copy_button(_language, "x")
		mark.name = "Delete_" + n
		mark.focus_mode = Control.FOCUS_NONE
		mark.pressed.connect(func(): _ask(n))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(BAR_GAP, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(b)
		line.add_child(mark)
		line.add_child(gap)
		list.add_child(line)
		spacing = float(line.get_theme_constant("separation"))
		chain.append(b)
		first = first if first else b
		if n == focus_name:
			focus = b
	if store.names.is_empty():
		var none := copy_button(_language, "  " + pick("No saved names", "没有已保存的名字", "沒有已儲存的名字", "No hay nombres guardados", "No hay nombres guardados"))
		none.disabled = true
		list.add_child(none)
	var hint := copy_button(_language, pick("Y: delete", "Y 删除", "Y 刪除", "Y: borrar", "Y: borrar"))
	hint.disabled = true
	hint.focus_mode = Control.FOCUS_NONE
	_page.add_child(hint)
	# Wider by the spacer and its separation, so the marks stay at the column's edge and only the bar moves.
	scroll.custom_minimum_size = Vector2(_column + BAR_GAP + spacing, _list_height(list, title, hint))
	_link(chain)
	var target: Button = focus if focus else first
	if target and GameManager.is_using_controller():
		target.grab_focus()

# As many whole rows as fit between the title and a gap above the menu's Back, so no row shows cut
# and the hint never runs under Back (the menu sits lower in Chinese, its font is taller).
# The page is laid out at the top of Options' rows, so its height comes from minimum sizes.
func _list_height(list: VBoxContainer, title: Control, hint: Control) -> float:
	var sep := float(list.get_theme_constant("separation"))
	var page_sep := float(_page.get_theme_constant("separation"))
	# A row's own height, not Language's: a row with CJK text (Language's, in Chinese) is taller than a name's.
	var pitch: float = (list.get_child(0) as Control).get_combined_minimum_size().y + sep
	var shown := maxi(list.get_child_count(), 1)
	var rows := _page.get_parent() as Control
	if _back is Button and _back.is_visible_in_tree():
		var back_top: float = (rows.get_global_transform().affine_inverse() * _back.get_global_transform().origin).y
		var room: float = back_top - title.get_combined_minimum_size().y - hint.get_combined_minimum_size().y - 2.0 * page_sep - GAP_ABOVE_BACK
		shown = clampi(int(floor((room + sep) / pitch)), 1, shown)
	return shown * pitch - sep

# Back's scene neighbours are Options' rows, hidden while the page shows, and the automatic search
# inside a ScrollContainer finds nothing above Back. So the names chain explicitly and wrap through
# Back, as Options' own first row and Back do.
func _link(chain: Array[Button]) -> void:
	if not (_back is Button):
		return
	if chain.is_empty():
		_back.focus_neighbor_top = NodePath(".")
		_back.focus_neighbor_bottom = NodePath(".")
		return
	for i in chain.size():
		var b := chain[i]
		b.focus_neighbor_top = b.get_path_to(chain[i - 1] if i > 0 else _back)
		b.focus_neighbor_bottom = b.get_path_to(chain[i + 1] if i + 1 < chain.size() else _back)
	_back.focus_neighbor_top = _back.get_path_to(chain[-1])
	_back.focus_neighbor_bottom = _back.get_path_to(chain[0])

func _input(event: InputEvent) -> void:
	if _page == null or _asking != "":
		return
	var y: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y
	var key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_DELETE
	if not (y or key):
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is Button and String(f.name).begins_with("Name_") and _page.is_ancestor_of(f):
		get_viewport().set_input_as_handled()
		_ask(String(f.name).trim_prefix("Name_"))

# The box over the list: the question, Yes and No, No focused. The rows keep their text, so the list
# keeps its width; behind the box they take no mouse and no focus.
func _ask(n: String) -> void:
	if _asking != "" or _page == null or _scroll == null:
		return
	_asking = n
	_return_focus = get_viewport().gui_get_focus_owner()
	_rows_parked = []
	for c in _scroll.find_children("*", "Control", true, false):
		_rows_parked.append([c, c.mouse_filter, c.focus_mode])
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.focus_mode = Control.FOCUS_NONE
	_rows_parked.append([_scroll, _scroll.mouse_filter, _scroll.focus_mode])
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.name = "CouchLobbyDeleteBox"
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOX_FILL
	sb.border_color = BOX_EDGE
	sb.set_border_width_all(2)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_box.add_theme_stylebox_override("panel", sb)
	var inner := VBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(inner)
	var q := copy_button(_language, pick("Delete %s?", "删除 %s？", "刪除 %s？", "¿Borrar %s?", "¿Borrar %s?") % n)
	q.disabled = true
	q.focus_mode = Control.FOCUS_NONE
	q.alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(q)
	var pair := HBoxContainer.new()
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	pair.add_theme_constant_override("separation", BOX_BUTTONS_APART)
	var yes := copy_button(_language, pick("Yes", "是", "是", "Sí", "Sí"))
	yes.name = "Yes"
	var no := copy_button(_language, pick("No", "否", "否", "No", "No"))
	no.name = "No"
	pair.add_child(yes)
	pair.add_child(no)
	inner.add_child(pair)
	yes.pressed.connect(_delete_asked)
	no.pressed.connect(func(): _dismiss(true))
	# Over the list, centred on it, drawn above the menu; a child of the page so the menu's theme reaches it.
	_box.top_level = true
	_box.z_index = 10
	_page.add_child(_box)
	# The menu's theme greys the focused row among white ones; with two choices the white one reads as chosen,
	# so in the box the focused one is white and the other grey, and the mouse moves the focus.
	var bright := yes.get_theme_color("font_color")
	var dim := yes.get_theme_color("font_focus_color")
	for b in [yes, no]:
		var other: Button = no if b == yes else yes
		b.add_theme_color_override("font_color", dim)
		for c in ["font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(c, bright)
		b.focus_entered.connect(_light.bind(b, other))
		# Only a moving mouse takes the focus, so a box opening under a resting cursor still opens on No.
		b.gui_input.connect(func(e: InputEvent): if e is InputEventMouseMotion and not b.has_focus(): b.grab_focus())
		b.focus_neighbor_left = b.get_path_to(other)
		b.focus_neighbor_right = b.get_path_to(other)
		b.focus_neighbor_top = NodePath(".")
		b.focus_neighbor_bottom = NodePath(".")
		b.focus_next = b.get_path_to(other)
		b.focus_previous = b.get_path_to(other)
	_scroll.modulate.a = BOX_DIM
	var k: Vector2 = _scroll.get_global_transform().get_scale()
	_box.scale = k
	_box.reset_size()
	var drawn := _scroll.get_global_transform() * Rect2(Vector2.ZERO, _scroll.size)
	_box.global_position = drawn.get_center() - _box.get_combined_minimum_size() * k / 2.0
	no.grab_focus()

# A Button draws its hover colour over its focus colour, so a hovered answer is bright only while it has the focus.
static func _light(on: Button, off: Button) -> void:
	for c in ["font_hover_color", "font_hover_pressed_color"]:
		on.add_theme_color_override(c, on.get_theme_color("font_focus_color"))
		off.add_theme_color_override(c, off.get_theme_color("font_color"))

# refocus: back on the row it asked from (No, Back); a delete rebuilds the list instead.
func _dismiss(refocus: bool) -> void:
	if _asking == "":
		return
	_asking = ""
	if is_instance_valid(_box):
		_box.get_parent().remove_child(_box)
		_box.queue_free()
	_box = null
	for r in _rows_parked:
		if is_instance_valid(r[0]):
			r[0].mouse_filter = r[1]
			r[0].focus_mode = r[2]
	_rows_parked = []
	if is_instance_valid(_scroll):
		_scroll.modulate.a = 1.0
	if refocus and is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus = null

func _delete_asked() -> void:
	var n := _asking
	if n == "":
		return
	_dismiss(false)
	var names: Array = store.names
	var at := names.find(n)
	var after: String = names[at + 1] if at + 1 < names.size() else (names[at - 1] if at > 0 else "")
	store.forget(n)
	_build(after)
