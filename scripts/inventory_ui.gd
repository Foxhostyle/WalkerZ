extends Control
## Inventaire en grille, établi et lecture.
##   Glisser-déposer : ranger ailleurs, prendre en main (emplacement "En main"), poser sur
##                     l'établi, ou jeter au sol (lâcher en dehors du panneau)
##   R pendant le déplacement : pivoter
##   Clic droit : actions (manger, boire, lire, mettre, jeter…)
##   Établi : on y pose des objets, puis on les travaille à la souris, bouton enfoncé, dans le
##            cadre du dessous. Le jeu ne dit pas quoi poser ni quel geste faire : les livres, si.
## L'affichage ne décide de rien : il envoie des demandes, et montre l'inventaire tel que l'hôte le renvoie.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Gestes := preload("res://scripts/gestes.gd")
const Body := preload("res://scripts/sim/body.gd")
const Traits := preload("res://scripts/traits.gd")
const Clock := preload("res://scripts/sim/clock.gd")

const CELL := 56.0
const PAD := 24.0
const TITLE_H := 34.0
const SLOT_W := 4.0 * CELL
const BENCH_W := 5.0 * CELL
const PANEL_H := 7.0 * CELL
const MENU_W := 200.0
const MENU_ROW := 30.0
const BENCH_MAX := 5

const C_PANEL := Color(0.08, 0.085, 0.09, 0.97)
const C_LINE := Color(0.3, 0.31, 0.33)
const C_CELL := Color(0.11, 0.115, 0.125)
const C_TEXT := Color(0.88, 0.88, 0.82)
const C_DIM := Color(0.55, 0.56, 0.55)
const C_OK := Color(0.2, 0.7, 0.3, 0.3)
const C_BAD := Color(0.8, 0.2, 0.2, 0.3)

var bench: Array = []            # uid des objets posés sur l'établi

var _drag: Dictionary = {}       # objet en cours de déplacement, {} sinon
var _drag_rot := false
var _grab := Vector2.ZERO        # point de l'objet tenu par le curseur
var _mouse := Vector2.ZERO
var _menu: Array = []            # menu contextuel : [{label, action}]
var _menu_item: Dictionary = {}
var _menu_pos := Vector2.ZERO
var _font: Font
var _book := ""                  # livre ouvert ("" : aucun)
var _gestes := Gestes.new()
var _gesture := ""               # dernier geste reconnu
var _units := 0                  # combien de fois de suite
var _working := false            # bouton enfoncé dans le cadre de travail
var _trail := PackedVector2Array()
var _craft_msg := ""
var _sent := false


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Net.inventory_changed.connect(_on_inventory_changed)
	Net.health_changed.connect(_on_health_changed)
	Net.players_changed.connect(_on_players_changed)
	Net.crafted.connect(_on_crafted)


func open() -> void:
	if _is_dead() or Net.status.get("dort", false):
		return
	_drag = {}
	_menu = []
	_book = ""
	_craft_msg = ""
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close() -> void:
	_drag = {}
	_menu = []
	_book = ""
	_working = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_dead() -> bool:
	var me: Dictionary = Net.players.get(Net.my_id(), {})
	return bool(me.get("dead", false))


func _on_inventory_changed() -> void:
	# L'objet qu'on déplaçait a pu disparaître entre-temps, comme ceux de l'établi.
	if not _drag.is_empty() and _by_uid(int(_drag["uid"])).is_empty():
		_drag = {}
	bench = bench.filter(func(uid: int) -> bool: return not _by_uid(uid).is_empty())
	_menu = []
	queue_redraw()


func _on_health_changed(_previous: int) -> void:
	queue_redraw()


func _on_players_changed() -> void:
	if visible and _is_dead():
		close()


func _on_crafted(ok: bool, _recipe: String) -> void:
	_sent = false
	_units = 0
	_craft_msg = "C'est fait." if ok else "Ça ne donne rien."
	if ok and Net.world != null:
		Net.world.sound("craft_ok")
	queue_redraw()


# --- Entrées ---

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventaire"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif not visible:
		return
	elif event.is_action_pressed("ui_cancel"):
		if _book != "":
			_book = ""
			queue_redraw()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		rotate_drag()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if event is InputEventMouseMotion:
		_mouse = event.position
		work_move(event.position, now)
		queue_redraw()
	elif event is InputEventMouseButton:
		_mouse = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press_left(event.position, now)
			else:
				release_left(event.position, now)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			press_right(event.position)


func press_left(pos: Vector2, now := 0.0) -> void:
	_mouse = pos
	if _book != "":
		_book = ""
		queue_redraw()
		return
	if not _menu.is_empty():
		var index := _menu_index(pos)
		var entries := _menu
		_menu = []
		if index >= 0:
			_run(entries[index]["action"], _menu_item)
		queue_redraw()
		return
	if pad_rect().has_point(pos):
		_working = true
		_trail = PackedVector2Array([pos])
		_gestes.press(pos, now)
		return
	var slot := _bench_index(pos)
	if slot >= 0 and slot < bench.size():
		bench.remove_at(slot)   # un clic retire l'objet de l'établi
		_reset_work()
		queue_redraw()
		return
	var it := _item_at(pos)
	if not it.is_empty():
		_drag = it
		if it["slot"] == "sac":
			_drag_rot = it["rot"]
			_grab = pos - _item_rect(it).position
		else:
			_drag_rot = false
			_grab = Vector2(Grid.footprint(it["type"], false)) * CELL / 2.0
	queue_redraw()


func release_left(pos: Vector2, now := 0.0) -> void:
	_mouse = pos
	if _working:
		_working = false
		_gesture_done(_gestes.release(pos, now))
		queue_redraw()
		return
	if _drag.is_empty():
		return
	var it := _drag
	var uid := int(it["uid"])
	_drag = {}
	if _slot_rect().has_point(pos):
		if it["slot"] != "main":
			Net.request_move(uid, "main", 0, 0, false)
	elif bench_rect().has_point(pos) or pad_rect().has_point(pos):
		put_on_bench(uid)
	elif _grid_rect().grow(CELL * 0.5).has_point(pos):
		var cell := _drop_cell(pos)
		var same: bool = it["slot"] == "sac" and int(it["x"]) == cell.x and int(it["y"]) == cell.y and it["rot"] == _drag_rot
		if not same and Grid.can_place(Net.inventory, it["type"], cell.x, cell.y, _drag_rot, uid):
			Net.request_move(uid, "sac", cell.x, cell.y, _drag_rot)
	elif not _panel_rect().has_point(pos):
		Net.request_drop(uid)
	queue_redraw()


func press_right(pos: Vector2) -> void:
	_mouse = pos
	_drag = {}
	_menu = []
	var it := _item_at(pos)
	if not it.is_empty():
		_menu_item = it
		var info: Dictionary = Items.TYPES[it["type"]]
		if info.has("mange"):
			_menu.append({"label": "Manger", "action": "use"})
		if info.has("boit"):
			_menu.append({"label": "Boire", "action": "use"})
		if info.has("soin") or it["type"] == "remede":
			_menu.append({"label": "Utiliser", "action": "use"})
		if info.has("livre"):
			_menu.append({"label": "Lire", "action": "read"})
		if info.has("vetement"):
			_menu.append({"label": "Retirer" if it["slot"] == "porte" else "Mettre", "action": "use"})
		if Items.is_holdable(it["type"]):
			if it["slot"] == "main":
				_menu.append({"label": "Ranger dans le sac", "action": "stow"})
			else:
				_menu.append({"label": "Prendre en main", "action": "equip"})
		if not bench.has(int(it["uid"])):
			_menu.append({"label": "Poser sur l'établi", "action": "bench"})
		_menu.append({"label": "Jeter", "action": "drop"})
		_menu_pos = Vector2(minf(pos.x, size.x - MENU_W - 4.0), minf(pos.y, size.y - _menu.size() * MENU_ROW - 4.0))
	queue_redraw()


## Pivote l'objet en cours de déplacement.
func rotate_drag() -> void:
	if _drag.is_empty():
		return
	_drag_rot = not _drag_rot
	_grab = Vector2(Grid.footprint(_drag["type"], _drag_rot)) * CELL / 2.0
	queue_redraw()


func _run(action: String, it: Dictionary) -> void:
	var uid := int(it["uid"])
	match action:
		"use":
			Net.request_use(uid)
			if Net.world != null:
				var info: Dictionary = Items.TYPES[it["type"]]
				Net.world.sound("mange" if info.has("mange") else ("boit" if info.has("boit") else "tissu"))
		"read":
			_book = "aubrac" if it["type"] == "notes" else str(it["etat"].get("livre", ""))
			if Net.world != null:
				Net.world.sound("page")
		"equip":
			Net.request_move(uid, "main", 0, 0, false)
		"stow":
			var spot := Grid.find_spot(Net.inventory, it["type"])
			if spot.is_empty():
				Net.notice.emit("Pas de place dans le sac.")
			else:
				Net.request_move(uid, "sac", spot["x"], spot["y"], spot["rot"])
		"bench":
			put_on_bench(uid)
		"drop":
			Net.request_drop(uid)


# --- Établi ---

func put_on_bench(uid: int) -> void:
	if bench.has(uid) or bench.size() >= BENCH_MAX or _by_uid(uid).is_empty():
		return
	bench.append(uid)
	_reset_work()


func _reset_work() -> void:
	_gesture = ""
	_units = 0
	_craft_msg = ""


func _bench_types() -> Array:
	var out := []
	for uid: int in bench:
		out.append(_by_uid(uid)["type"])
	return out


## Le curseur bouge pendant qu'on travaille (aussi appelé par les tests).
func work_move(pos: Vector2, now: float) -> void:
	if not _working:
		return
	_trail.append(pos)
	if _trail.size() > 60:
		_trail.remove_at(0)
	_gesture_done(_gestes.move(pos, now))


## Un geste vient d'être fait une fois. Quand il y en a assez pour ce qui est posé, on demande à l'hôte.
func _gesture_done(geste: String) -> void:
	if geste == "" or _sent:
		return
	if geste != _gesture:
		_gesture = geste
		_units = 0
	_units += 1
	_craft_msg = ""
	if Net.world != null:
		Net.world.sound({"tourner": "craft_tourne", "frotter": "craft_frotte", "frapper": "craft_frappe", "tailler": "craft_taille"}[geste])
	var rid := Recipes.find(_bench_types(), geste, Items)
	if rid == "":
		if _units >= 6:
			_units = 0
			_craft_msg = "Ça ne donne rien."
		return
	if _units >= needed(rid):
		_sent = true
		Net.request("craft", [bench.duplicate(), geste])


## Nombre de gestes à faire pour cette recette, selon l'adresse du personnage.
func needed(rid: String) -> int:
	var profil: Dictionary = Net.status.get("profil", {})
	var tremble := float((Net.status.get("effets", {}) as Dictionary).get("tremble", 0.0))
	return maxi(1, int(ceil(float(Recipes.RECIPES[rid]["effort"]) * Traits.factor(profil, "gestes") * (1.0 + 0.4 * tremble))))


# --- Géométrie ---

func _panel_rect() -> Rect2:
	var w := PAD + SLOT_W + PAD + Grid.COLS * CELL + PAD + BENCH_W + PAD
	var h := PAD + TITLE_H + PANEL_H + PAD
	return Rect2((size - Vector2(w, h)) / 2.0, Vector2(w, h))


func _slot_rect() -> Rect2:
	return Rect2(_panel_rect().position + Vector2(PAD, PAD + TITLE_H), Vector2(SLOT_W, CELL))


func _grid_rect() -> Rect2:
	var origin := _panel_rect().position + Vector2(PAD + SLOT_W + PAD, PAD + TITLE_H)
	return Rect2(origin, Vector2(Grid.COLS, Grid.ROWS) * CELL)


func bench_rect() -> Rect2:
	var origin := _grid_rect().position + Vector2(Grid.COLS * CELL + PAD, 0.0)
	return Rect2(origin, Vector2(BENCH_W, CELL))


## Le cadre où l'on fait les gestes.
func pad_rect() -> Rect2:
	var b := bench_rect()
	return Rect2(b.position + Vector2(0.0, CELL + 30.0), Vector2(BENCH_W, PANEL_H - CELL - 60.0))


func _bench_index(pos: Vector2) -> int:
	var b := bench_rect()
	if not b.has_point(pos):
		return -1
	return int((pos.x - b.position.x) / CELL)


func _worn() -> Array:
	return Net.inventory.filter(func(it: Dictionary) -> bool: return it["slot"] == "porte")


func _worn_rect(index: int) -> Rect2:
	return Rect2(_slot_rect().position + Vector2(0.0, CELL + 34.0 + index * 24.0), Vector2(SLOT_W, 22.0))


func _item_rect(it: Dictionary) -> Rect2:
	if it["slot"] == "main":
		return _slot_rect()
	if it["slot"] == "porte":
		return _worn_rect(_worn().find(it))
	var cells := Grid.footprint(it["type"], it["rot"])
	return Rect2(_grid_rect().position + Vector2(int(it["x"]), int(it["y"])) * CELL, Vector2(cells) * CELL)


func _item_at(pos: Vector2) -> Dictionary:
	for it in Net.inventory:
		if _item_rect(it).has_point(pos):
			return it
	return {}


func _by_uid(uid: int) -> Dictionary:
	for it in Net.inventory:
		if int(it["uid"]) == uid:
			return it
	return {}


## Case (coin haut-gauche) où tomberait l'objet déplacé si on le lâchait ici.
func _drop_cell(pos: Vector2) -> Vector2i:
	var top_left := pos - _grab - _grid_rect().position
	return Vector2i(roundi(top_left.x / CELL), roundi(top_left.y / CELL))


## Centre d'une case de la grille (utile aux tests).
func cell_center(x: int, y: int) -> Vector2:
	return _grid_rect().position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL


func slot_center() -> Vector2:
	return _slot_rect().get_center()


func _menu_index(pos: Vector2) -> int:
	var rect := Rect2(_menu_pos, Vector2(MENU_W, _menu.size() * MENU_ROW))
	if not rect.has_point(pos):
		return -1
	return clampi(int((pos.y - _menu_pos.y) / MENU_ROW), 0, _menu.size() - 1)


func _label_of(it: Dictionary) -> String:
	var titre := ""
	if it["type"] == "livre":
		titre = Recipes.book_title(str(it["etat"].get("livre", "")))
	return Items.label(it["type"], it["etat"], Net.time, titre)


# --- Dessin ---

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var panel := _panel_rect()
	var slot := _slot_rect()
	var grid := _grid_rect()
	var etabli := bench_rect()
	var cadre := pad_rect()
	draw_rect(panel, C_PANEL)
	draw_rect(panel, C_LINE, false, 1.0)
	var titre_y := panel.position.y + PAD + 14.0
	_text("SUR TOI", Vector2(slot.position.x, titre_y), 15, C_TEXT)
	_text("SAC À DOS", Vector2(grid.position.x, titre_y), 15, C_TEXT)
	_text("ÉTABLI", Vector2(etabli.position.x, titre_y), 15, C_TEXT)

	# Emplacement "En main"
	draw_rect(slot, C_CELL)
	draw_rect(slot, C_LINE, false, 1.0)
	var tenu := false
	for it: Dictionary in Net.inventory:
		tenu = tenu or it["slot"] == "main"
	if not tenu:
		_text("EN MAIN", slot.position + Vector2(10.0, 33.0), 13, C_DIM)

	# Vêtements portés
	_text("Vêtements", slot.position + Vector2(0.0, CELL + 24.0), 12, C_DIM)
	var portes := _worn()
	for i in portes.size():
		var r := _worn_rect(i)
		draw_rect(r, C_CELL)
		_text(Items.nom(portes[i]["type"]), r.position + Vector2(8.0, 16.0), 13, C_TEXT)

	# Comment on se sent, en mots ; l'heure si on a de quoi la lire ; l'argent.
	var y := slot.position.y + CELL + 44.0 + maxi(portes.size(), 1) * 24.0
	var lignes: Array = []
	if Net.status.has("corps"):
		lignes = Body.describe(Net.status["corps"], float(Net.health), Net.status.get("precis", false))
	if lignes.is_empty():
		lignes = ["Tu te sens bien."]
	for ligne: String in lignes:
		_text(ligne, Vector2(slot.position.x, y), 13, C_TEXT)
		y += 19.0
	y += 8.0
	_text(time_text(), Vector2(slot.position.x, y), 12, C_DIM)
	_text("Argent : %d €" % int(Net.status.get("argent", 0)), Vector2(slot.position.x, y + 18.0), 12, C_DIM)
	var help := ["Glisser : déplacer    R : pivoter", "Clic droit : actions", "Hors du panneau : jeter"]
	for i in help.size():
		_text(help[i], Vector2(slot.position.x, panel.end.y - PAD - 44.0 + i * 18.0), 11, C_DIM)

	# Grille
	draw_rect(grid, C_CELL)
	for x in Grid.COLS + 1:
		draw_line(grid.position + Vector2(x * CELL, 0.0), grid.position + Vector2(x * CELL, grid.size.y), C_LINE)
	for gy in Grid.ROWS + 1:
		draw_line(grid.position + Vector2(0.0, gy * CELL), grid.position + Vector2(grid.size.x, gy * CELL), C_LINE)

	# Établi : ce qui est posé, puis le cadre où l'on travaille.
	draw_rect(etabli, C_CELL)
	for x in BENCH_MAX + 1:
		draw_line(etabli.position + Vector2(x * CELL, 0.0), etabli.position + Vector2(x * CELL, CELL), C_LINE)
	draw_rect(etabli, C_LINE, false, 1.0)
	for i in bench.size():
		var bit := _by_uid(int(bench[i]))
		if not bit.is_empty():
			_draw_item(Rect2(etabli.position + Vector2(i * CELL, 0.0), Vector2(CELL, CELL)), bit["type"], 1.0)
	_text("Travaille ici, bouton enfoncé", cadre.position + Vector2(0.0, -8.0), 12, C_DIM)
	draw_rect(cadre, Color(0.13, 0.12, 0.11))
	draw_rect(cadre, C_LINE, false, 1.0)
	if _trail.size() >= 2 and _working:
		draw_polyline(_trail, Color(0.85, 0.8, 0.6, 0.7), 2.0)
	# On ne montre l'avancement que si le geste mène quelque part.
	if _gesture != "" and _units > 0:
		var rid := Recipes.find(_bench_types(), _gesture, Items)
		if rid != "":
			var part := clampf(float(_units) / float(needed(rid)), 0.0, 1.0)
			draw_rect(Rect2(cadre.position + Vector2(0.0, cadre.size.y - 6.0), Vector2(cadre.size.x * part, 6.0)), Color(0.8, 0.7, 0.35))
	if _craft_msg != "":
		_text(_craft_msg, cadre.position + Vector2(10.0, 22.0), 14, C_TEXT)

	# Surbrillance de l'endroit visé : vert si l'objet y tient, rouge sinon.
	var dragging := not _drag.is_empty()
	if dragging and slot.has_point(_mouse):
		var free: bool = _drag["slot"] == "main" or _equipped().is_empty()
		draw_rect(slot, C_OK if Items.is_holdable(_drag["type"]) and free else C_BAD)
	elif dragging and (etabli.has_point(_mouse) or cadre.has_point(_mouse)):
		draw_rect(etabli, C_OK if bench.size() < BENCH_MAX else C_BAD)
	elif dragging and grid.grow(CELL * 0.5).has_point(_mouse):
		var cell := _drop_cell(_mouse)
		var cells := Grid.footprint(_drag["type"], _drag_rot)
		var ok := Grid.can_place(Net.inventory, _drag["type"], cell.x, cell.y, _drag_rot, int(_drag["uid"]))
		var target := Rect2(grid.position + Vector2(cell) * CELL, Vector2(cells) * CELL).intersection(grid)
		draw_rect(target, C_OK if ok else C_BAD)

	# Objets rangés, puis celui qui suit le curseur
	for it in Net.inventory:
		if it["slot"] == "porte":
			continue
		var moving: bool = dragging and int(it["uid"]) == int(_drag["uid"])
		_draw_item(_item_rect(it), it["type"], 0.25 if moving or bench.has(int(it["uid"])) else 1.0)
	if dragging:
		var drag_size := Vector2(Grid.footprint(_drag["type"], _drag_rot)) * CELL
		_draw_item(Rect2(_mouse - _grab, drag_size), _drag["type"], 0.85)
	elif _menu.is_empty() and _book == "":
		# Ce qu'on voit de l'objet survolé : quantité, fraîcheur, titre.
		var vise := _item_at(_mouse)
		if not vise.is_empty():
			var texte := _label_of(vise)
			var w := _font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			var bulle := Rect2(_mouse + Vector2(14.0, 14.0), Vector2(w, 24.0))
			draw_rect(bulle, Color(0.05, 0.05, 0.06, 0.95))
			_text(texte, bulle.position + Vector2(8.0, 17.0), 13, C_TEXT)

	# Menu contextuel
	if not _menu.is_empty():
		var rect := Rect2(_menu_pos, Vector2(MENU_W, _menu.size() * MENU_ROW))
		draw_rect(rect, Color(0.12, 0.125, 0.135))
		var hover := _menu_index(_mouse)
		for i in _menu.size():
			var row := Rect2(_menu_pos + Vector2(0.0, i * MENU_ROW), Vector2(MENU_W, MENU_ROW))
			if i == hover:
				draw_rect(row, Color(0.25, 0.27, 0.3))
			_text(_menu[i]["label"], row.position + Vector2(12.0, 20.0), 14, C_TEXT)
		draw_rect(rect, Color(0.45, 0.46, 0.5), false, 1.0)

	# Livre ouvert
	if _book != "" and Recipes.LIVRES.has(_book):
		var page := Rect2((size - Vector2(620.0, 560.0)) / 2.0, Vector2(620.0, 560.0))
		draw_rect(page, Color(0.87, 0.83, 0.72))
		draw_rect(page, Color(0.3, 0.25, 0.2), false, 2.0)
		var livre: Dictionary = Recipes.LIVRES[_book]
		draw_string(_font, page.position + Vector2(30.0, 46.0), livre["titre"], HORIZONTAL_ALIGNMENT_LEFT, 560.0, 22, Color(0.15, 0.1, 0.08))
		draw_multiline_string(_font, page.position + Vector2(30.0, 84.0), livre["texte"], HORIZONTAL_ALIGNMENT_LEFT, 560.0, 15, -1, Color(0.18, 0.14, 0.1))
		draw_string(_font, page.position + Vector2(30.0, 540.0), "Clic ou Échap : refermer", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 0.35, 0.3))


## L'heure telle qu'on peut la connaître : précise avec une montre ou un téléphone, sinon à vue de nez.
static func time_text() -> String:
	for it: Dictionary in Net.inventory:
		if it["type"] in ["montre", "telephone"]:
			return Clock.text(Net.time)
	var h := Clock.hour(Net.time)
	var moment := "La nuit"
	if h >= 6.0 and h < 11.5:
		moment = "Le matin"
	elif h >= 11.5 and h < 14.0:
		moment = "Vers midi"
	elif h >= 14.0 and h < 18.0:
		moment = "L'après-midi"
	elif h >= 18.0 and h < 22.0:
		moment = "Le soir"
	return "%s, jour %d" % [moment, Clock.day(Net.time)]


func _equipped() -> Dictionary:
	for it in Net.inventory:
		if it["slot"] == "main":
			return it
	return {}


func _text(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_item(rect: Rect2, type: String, alpha: float) -> void:
	var tile := rect.grow(-2.0)
	draw_rect(tile, Color(0.17, 0.18, 0.2, alpha))
	draw_rect(tile, Color(0.42, 0.44, 0.47, alpha), false, 1.0)
	_draw_icon(type, tile.grow(-7.0), alpha)
	_text(Items.TYPES[type]["court"], tile.position + Vector2(4.0, 12.0), 10, Color(0.88, 0.88, 0.82, alpha))


## Petit dessin de l'objet, orienté selon la forme de sa tuile.
func _draw_icon(type: String, r: Rect2, a: float) -> void:
	var h := r.size.x > r.size.y
	var c: Color = Items.TYPES[type]["couleur"]
	c.a = a
	var white := Color(0.93, 0.93, 0.93, a)
	var red := Color(0.75, 0.2, 0.15, a)
	match type:
		"batte":
			draw_colored_polygon(PackedVector2Array([
				_pt(r, h, 0.05, 0.43), _pt(r, h, 0.97, 0.3), _pt(r, h, 0.97, 0.7), _pt(r, h, 0.05, 0.57),
			]), c)
			draw_rect(_part(r, h, 0.0, 0.36, 0.06, 0.64), c.darkened(0.3))
		"eau":
			draw_rect(_part(r, h, 0.05, 0.25, 0.68, 0.75), c)
			draw_rect(_part(r, h, 0.68, 0.38, 0.88, 0.62), c.lightened(0.25))
			draw_rect(_part(r, h, 0.88, 0.36, 0.97, 0.64), white)
		"conserve":
			draw_rect(_part(r, h, 0.12, 0.2, 0.72, 0.8), c)
			draw_rect(_part(r, h, 0.3, 0.2, 0.55, 0.8), red)
		"bandage":
			draw_rect(_part(r, h, 0.1, 0.15, 0.7, 0.85), c)
			draw_rect(_part(r, h, 0.3, 0.42, 0.5, 0.58), red)
			draw_rect(_part(r, h, 0.34, 0.3, 0.46, 0.7), red)
		"piles":
			for v: float in [0.18, 0.56]:
				draw_rect(_part(r, h, 0.1, v, 0.6, v + 0.26), Color(0.16, 0.16, 0.17, a))
				draw_rect(_part(r, h, 0.6, v, 0.72, v + 0.26), c)
		"antibiotiques":
			draw_rect(_part(r, h, 0.08, 0.25, 0.58, 0.75), Color(0.95, 0.6, 0.2, a))
			draw_rect(_part(r, h, 0.2, 0.25, 0.42, 0.75), white)
			draw_rect(_part(r, h, 0.58, 0.22, 0.72, 0.78), white)
		"allumettes":
			draw_rect(_part(r, h, 0.15, 0.12, 0.65, 0.88), c)
			draw_rect(_part(r, h, 0.15, 0.12, 0.65, 0.3), red)
		_:
			draw_rect(_part(r, h, 0.15, 0.2, 0.7, 0.8), c)


## Point de la tuile : u le long de l'objet (0 = bas ou gauche), v en travers.
func _pt(r: Rect2, horizontal: bool, u: float, v: float) -> Vector2:
	if horizontal:
		return r.position + Vector2(u, v) * r.size
	return r.position + Vector2(v, 1.0 - u) * r.size


func _part(r: Rect2, horizontal: bool, u0: float, v0: float, u1: float, v1: float) -> Rect2:
	var a := _pt(r, horizontal, u0, v0)
	var b := _pt(r, horizontal, u1, v1)
	return Rect2(a, b - a).abs()
