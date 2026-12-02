extends Control
## Inventaire en grille : chaque objet occupe une ou plusieurs cases.
##   Glisser-déposer : ranger ailleurs, prendre en main (emplacement "En main"),
##                     ou jeter au sol (lâcher en dehors du panneau)
##   R pendant le déplacement : pivoter
##   Clic droit : actions (utiliser, prendre en main, jeter)
## L'affichage ne décide de rien : il envoie des demandes, et montre l'inventaire tel que l'hôte le renvoie.

const Items := preload("res://scripts/items.gd")
const Corps := preload("res://scripts/corps.gd")
const Grid := preload("res://scripts/grid.gd")

const CELL := 56.0
const PAD := 24.0
const TITLE_H := 34.0
const SLOT_W := 4.0 * CELL
const MENU_W := 200.0
const MENU_ROW := 30.0

const C_PANEL := Color(0.08, 0.085, 0.09, 0.97)
const C_LINE := Color(0.3, 0.31, 0.33)
const C_CELL := Color(0.11, 0.115, 0.125)
const C_TEXT := Color(0.88, 0.88, 0.82)
const C_DIM := Color(0.55, 0.56, 0.55)
const C_OK := Color(0.2, 0.7, 0.3, 0.3)
const C_BAD := Color(0.8, 0.2, 0.2, 0.3)

var _drag: Dictionary = {}       # objet en cours de déplacement, {} sinon
var _drag_rot := false
var _grab := Vector2.ZERO        # point de l'objet tenu par le curseur
var _mouse := Vector2.ZERO
var _menu: Array = []            # menu contextuel : [{label, action}]
var _menu_item: Dictionary = {}
var _menu_pos := Vector2.ZERO
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Net.inventory_changed.connect(_on_inventory_changed)
	Net.health_changed.connect(_on_health_changed)
	Net.body_changed.connect(queue_redraw)
	Net.players_changed.connect(_on_players_changed)


func open() -> void:
	if _is_dead():
		return
	_drag = {}
	_menu = []
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close() -> void:
	_drag = {}
	_menu = []
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_dead() -> bool:
	var me: Dictionary = Net.players.get(Net.my_id(), {})
	return bool(me.get("dead", false))


func _on_inventory_changed() -> void:
	# L'objet qu'on déplaçait a pu disparaître entre-temps.
	if not _drag.is_empty() and _by_uid(int(_drag["uid"])).is_empty():
		_drag = {}
	_menu = []
	queue_redraw()


func _on_health_changed(_previous: int) -> void:
	queue_redraw()


func _on_players_changed() -> void:
	if visible and _is_dead():
		close()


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
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		rotate_drag()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		queue_redraw()
	elif event is InputEventMouseButton:
		_mouse = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press_left(event.position)
			else:
				release_left(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			press_right(event.position)


func press_left(pos: Vector2) -> void:
	_mouse = pos
	if not _menu.is_empty():
		var index := _menu_index(pos)
		var entries := _menu
		_menu = []
		if index >= 0:
			_run(entries[index]["action"], _menu_item)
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


func release_left(pos: Vector2) -> void:
	_mouse = pos
	if _drag.is_empty():
		return
	var it := _drag
	var uid := int(it["uid"])
	_drag = {}
	if _slot_rect().has_point(pos):
		if it["slot"] != "main":
			Net.request_move(uid, "main", 0, 0, false)
	elif _panel_rect().has_point(pos):
		var cell := _drop_cell(pos)
		var same: bool = it["slot"] == "sac" and int(it["x"]) == cell.x and int(it["y"]) == cell.y and it["rot"] == _drag_rot
		if not same and Grid.can_place(Net.inventory, it["type"], cell.x, cell.y, _drag_rot, uid):
			Net.request_move(uid, "sac", cell.x, cell.y, _drag_rot)
	else:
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
		if info.has("effet"):
			_menu.append({"label": info["usage"], "action": "use"})
		if info.has("arme"):
			if it["slot"] == "main":
				_menu.append({"label": "Ranger dans le sac", "action": "stow"})
			else:
				_menu.append({"label": "Prendre en main", "action": "equip"})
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
		"equip":
			Net.request_move(uid, "main", 0, 0, false)
		"stow":
			var spot := Grid.find_spot(Net.inventory, it["type"])
			if spot.is_empty():
				Net.notice.emit("Pas de place dans le sac.")
			else:
				Net.request_move(uid, "sac", spot["x"], spot["y"], spot["rot"])
		"drop":
			Net.request_drop(uid)


# --- Géométrie ---

func _panel_rect() -> Rect2:
	var w := PAD + SLOT_W + PAD + Grid.COLS * CELL + PAD
	var h := PAD + TITLE_H + Grid.ROWS * CELL + PAD
	return Rect2((size - Vector2(w, h)) / 2.0, Vector2(w, h))


func _slot_rect() -> Rect2:
	return Rect2(_panel_rect().position + Vector2(PAD, PAD + TITLE_H), Vector2(SLOT_W, CELL))


func _grid_rect() -> Rect2:
	var origin := _panel_rect().position + Vector2(PAD + SLOT_W + PAD, PAD + TITLE_H)
	return Rect2(origin, Vector2(Grid.COLS, Grid.ROWS) * CELL)


func _item_rect(it: Dictionary) -> Rect2:
	if it["slot"] == "main":
		return _slot_rect()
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


# --- Dessin ---

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var panel := _panel_rect()
	var slot := _slot_rect()
	var grid := _grid_rect()
	draw_rect(panel, C_PANEL)
	draw_rect(panel, C_LINE, false, 1.0)
	_text("ÉQUIPEMENT", Vector2(slot.position.x, panel.position.y + PAD + 14.0), 15, C_TEXT)
	_text("SAC À DOS", Vector2(grid.position.x, panel.position.y + PAD + 14.0), 15, C_TEXT)

	# Emplacement "En main"
	draw_rect(slot, C_CELL)
	draw_rect(slot, C_LINE, false, 1.0)
	_text("EN MAIN", slot.position + Vector2(10.0, 33.0), 13, C_DIM)

	# Ce que le corps ressent (pas de chiffres), le poids du sac, et le rappel des commandes.
	var left := slot.position + Vector2(0.0, CELL)
	_text("COMMENT TU TE SENS", left + Vector2(0.0, 30.0), 13, C_DIM)
	var lines := Corps.ressenti(Net.body)
	if Net.health < 35:
		lines.append("Tu tiens à peine debout.")
	elif Net.health < 70:
		lines.append("Tu as mal partout.")
	for i in lines.size():
		_text(lines[i], left + Vector2(0.0, 50.0 + i * 18.0), 12, C_TEXT)
	var bas := 50.0 + lines.size() * 18.0 + 12.0
	var kilos := Items.poids(Net.inventory)
	var charge := "léger" if kilos <= 8.0 else ("lourd" if kilos <= 18.0 else "très lourd")
	_text("Sac : %.1f kg (%s)" % [kilos, charge], left + Vector2(0.0, bas), 12, C_TEXT)
	var help := ["Glisser : déplacer", "R : pivoter", "Clic droit : utiliser, jeter", "Tab : fermer"]
	for i in help.size():
		_text(help[i], left + Vector2(0.0, bas + 26.0 + i * 18.0), 11, C_DIM)

	# Grille
	draw_rect(grid, C_CELL)
	for x in Grid.COLS + 1:
		draw_line(grid.position + Vector2(x * CELL, 0.0), grid.position + Vector2(x * CELL, grid.size.y), C_LINE)
	for y in Grid.ROWS + 1:
		draw_line(grid.position + Vector2(0.0, y * CELL), grid.position + Vector2(grid.size.x, y * CELL), C_LINE)

	# Surbrillance de l'endroit visé : vert si l'objet y tient, rouge sinon.
	var dragging := not _drag.is_empty()
	if dragging and slot.has_point(_mouse):
		var free: bool = _drag["slot"] == "main" or _equipped().is_empty()
		draw_rect(slot, C_OK if Items.is_weapon(_drag["type"]) and free else C_BAD)
	elif dragging and panel.has_point(_mouse):
		var cell := _drop_cell(_mouse)
		var cells := Grid.footprint(_drag["type"], _drag_rot)
		var ok := Grid.can_place(Net.inventory, _drag["type"], cell.x, cell.y, _drag_rot, int(_drag["uid"]))
		var target := Rect2(grid.position + Vector2(cell) * CELL, Vector2(cells) * CELL).intersection(grid)
		draw_rect(target, C_OK if ok else C_BAD)

	# Objets rangés, puis celui qui suit le curseur
	for it in Net.inventory:
		var moving: bool = dragging and int(it["uid"]) == int(_drag["uid"])
		_draw_item(_item_rect(it), it["type"], 0.25 if moving else 1.0)
		if Items.is_gun(it["type"]):
			# Une arme à feu : ce qu'il reste dedans.
			var rg := _item_rect(it).grow(-2.0)
			_text("%d / %d" % [int(it.get("etat", 0.0)), int(Items.TYPES[it["type"]]["arme"]["coups"])], rg.position + Vector2(4.0, rg.size.y - 5.0), 10, Color(0.95, 0.85, 0.5))
		if it["type"] == "cartouches" and int(it.get("etat", 2.0)) == 1:
			var rc := _item_rect(it).grow(-2.0)
			_text("1 seule", rc.position + Vector2(4.0, rc.size.y - 5.0), 10, Color(0.95, 0.85, 0.5))
		if it["type"] == "lampe" and float(it.get("etat", 900.0)) < 180.0:
			var rl := _item_rect(it).grow(-2.0)
			_text("piles faibles" if float(it.get("etat", 900.0)) > 0.0 else "piles mortes", rl.position + Vector2(4.0, rl.size.y - 5.0), 10, Color(0.95, 0.6, 0.35))
		var etat_arme := Items.usure(it)
		if etat_arme != "" and etat_arme != "bon état":
			var ru := _item_rect(it).grow(-2.0)
			_text(etat_arme, ru.position + Vector2(4.0, ru.size.y - 5.0), 10, Color(0.95, 0.6, 0.35) if etat_arme != "usée" else Color(0.85, 0.8, 0.6))
		if Items.avarie(it, Net.age):
			# Avarié : la tuile vire au brun, avec une mention.
			var r := _item_rect(it).grow(-2.0)
			draw_rect(r, Color(0.35, 0.22, 0.05, 0.45))
			_text("avarié", r.position + Vector2(4.0, r.size.y - 5.0), 10, Color(0.95, 0.75, 0.35))
	if dragging:
		var drag_size := Vector2(Grid.footprint(_drag["type"], _drag_rot)) * CELL
		_draw_item(Rect2(_mouse - _grab, drag_size), _drag["type"], 0.85)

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
