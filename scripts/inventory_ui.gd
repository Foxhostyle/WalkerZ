extends Control
## Inventaire à poches, établi et lecture.
##   On ne range que dans ce qu'on porte : chaque vêtement à poches et chaque sac est dessiné
##   avec ses compartiments, chacun une petite grille.
##   Glisser-déposer : d'une poche à l'autre, dans une main, sur soi (enfiler), sur l'établi,
##                     ou au sol (lâcher en dehors du panneau)
##   R pendant le déplacement : pivoter
##   Clic droit : actions (manger, boire, lire, mettre, retirer, jeter…)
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

const PAD := 20.0
const TITLE_H := 30.0
const LEFT_W := 224.0            # colonne « sur toi » : mains, vêtements, état
const HAND_H := 50.0
const BENCH_CELL := 48.0
const BENCH_MAX := 5
const BENCH_W := BENCH_CELL * BENCH_MAX
const PANEL_MAX := Vector2(1240.0, 690.0)
const CELLS := [44.0, 40.0, 36.0, 32.0, 28.0, 24.0, 20.0]   # taille d'une case : la plus grande qui tient
const HEAD_H := 20.0             # titre d'un contenant
const LABEL_H := 13.0            # nom d'un compartiment
const GAP := 8.0
const BLOCK_GAP := 12.0
const MENU_W := 200.0
const MENU_ROW := 30.0

const C_PANEL := Color(0.08, 0.085, 0.09, 0.97)
const C_LINE := Color(0.3, 0.31, 0.33)
const C_CELL := Color(0.11, 0.115, 0.125)
const C_STRAP := Color(0.13, 0.115, 0.095)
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
var _blocks: Array = []          # contenants dessinés : [{uid, type, titre, rect, comps: [Rect2]}]
var _cell := 40.0                # taille d'une case, choisie pour que tout tienne
var _stale := true               # la disposition est à recalculer


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Net.inventory_changed.connect(_on_inventory_changed)
	Net.health_changed.connect(_on_health_changed)
	Net.players_changed.connect(_on_players_changed)
	Net.crafted.connect(_on_crafted)
	resized.connect(func() -> void: _stale = true)


func open() -> void:
	if _is_dead() or Net.status.get("dort", false):
		return
	_drag = {}
	_menu = []
	_book = ""
	_craft_msg = ""
	_stale = true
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
	_stale = true
	# L'objet qu'on déplaçait a pu disparaître entre-temps, comme ceux de l'établi.
	if not _drag.is_empty():
		_drag = _by_uid(int(_drag["uid"]))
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
		if it["slot"] == "poche":
			_drag_rot = it["rot"]
			_grab = pos - _item_rect(it).position
		else:
			_drag_rot = false
			_grab = Vector2(Grid.footprint(it["type"], false)) * _cell / 2.0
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
	var main := _hand_at(pos)
	var cible := _target(pos)
	if main != "":
		if it["slot"] != main:
			Net.request_move(uid, main, 0, 0, false)
	elif bench_rect().has_point(pos) or pad_rect().has_point(pos):
		put_on_bench(uid)
	elif not cible.is_empty():
		var same: bool = it["slot"] == "poche" and int(it["dans"]) == int(cible["dans"]) and int(it["poche"]) == int(cible["poche"]) \
				and int(it["x"]) == int(cible["x"]) and int(it["y"]) == int(cible["y"]) and it["rot"] == _drag_rot
		if not same and Grid.can_place(Net.inventory, it["type"], cible["dans"], cible["poche"], cible["x"], cible["y"], _drag_rot, uid):
			Net.request_move(uid, "poche", cible["x"], cible["y"], _drag_rot, cible["dans"], cible["poche"])
	elif _worn_zone().has_point(pos):
		if it["slot"] != "porte" and Items.is_wearable(it["type"]):
			Net.request_move(uid, "porte", 0, 0, false)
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
		var type: String = it["type"]
		var info: Dictionary = Items.TYPES[type]
		if info.has("mange"):
			_menu.append({"label": "Manger", "action": "use"})
		if info.has("boit"):
			_menu.append({"label": "Boire", "action": "use"})
		if info.has("soin") or type == "remede":
			_menu.append({"label": "Utiliser", "action": "use"})
		if info.has("livre"):
			_menu.append({"label": "Lire", "action": "read"})
		if Items.is_wearable(type):
			var mettre := "Mettre"
			if Items.is_bag(type):
				mettre = "Mettre sur le dos" if Items.CONTENANTS[type]["place"] == "dos" else "Mettre à la taille"
			_menu.append({"label": "Retirer" if it["slot"] == "porte" else mettre, "action": "use"})
		if Grid.MAINS.has(it["slot"]):
			_menu.append({"label": "Ranger", "action": "stow"})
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
	_grab = Vector2(Grid.footprint(_drag["type"], _drag_rot)) * _cell / 2.0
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
			# Ce qui frappe ou éclaire va dans la main droite ; le reste, dans la première main libre.
			var main := Grid.free_hand(Net.inventory)
			if Items.is_holdable(it["type"]) and Grid.held(Net.inventory, "main").is_empty():
				main = "main"
			if main == "":
				Net.notice.emit("Tu as les deux mains prises.")
			else:
				Net.request_move(uid, main, 0, 0, false)
		"stow":
			var spot := Grid.find_spot(Net.inventory, it["type"], uid)
			if spot.is_empty():
				Net.notice.emit("Pas de place dans tes poches." if not Grid.has_backpack(Net.inventory) else "Pas de place, ni dans le sac ni dans tes poches.")
			else:
				Net.request_move(uid, "poche", spot["x"], spot["y"], spot["rot"], spot["dans"], spot["poche"])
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
	var s := Vector2(minf(PANEL_MAX.x, size.x - 24.0), minf(PANEL_MAX.y, size.y - 24.0))
	return Rect2((size - s) / 2.0, s)


## Haut-gauche de ce qui est sous les titres.
func _origin() -> Vector2:
	return _panel_rect().position + Vector2(PAD, PAD + TITLE_H)


func _hand_rect(main: String) -> Rect2:
	var y := 0.0 if main == "main" else HAND_H + 6.0
	return Rect2(_origin() + Vector2(0.0, y), Vector2(LEFT_W, HAND_H))


func _hand_at(pos: Vector2) -> String:
	for main: String in Grid.MAINS:
		if _hand_rect(main).has_point(pos):
			return main
	return ""


func _worn() -> Array:
	return Net.inventory.filter(func(it: Dictionary) -> bool: return it["slot"] == "porte")


func _worn_rect(index: int) -> Rect2:
	return Rect2(_origin() + Vector2(0.0, 2.0 * HAND_H + 34.0 + index * 24.0), Vector2(LEFT_W, 22.0))


## Là où l'on lâche un vêtement ou un sac pour l'enfiler.
func _worn_zone() -> Rect2:
	return Rect2(_origin() + Vector2(0.0, 2.0 * HAND_H + 12.0), Vector2(LEFT_W, 22.0 + maxi(_worn().size(), 1) * 24.0))


## La zone du milieu, où sont dessinés les contenants.
func _middle_rect() -> Rect2:
	var p := _panel_rect()
	var o := _origin() + Vector2(LEFT_W + PAD, 0.0)
	return Rect2(o, Vector2(p.end.x - PAD - BENCH_W - PAD - o.x, p.end.y - PAD - o.y))


func bench_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(Vector2(p.end.x - PAD - BENCH_W, _origin().y), Vector2(BENCH_W, BENCH_CELL))


## Le cadre où l'on fait les gestes.
func pad_rect() -> Rect2:
	var b := bench_rect()
	var top := b.end.y + 30.0
	return Rect2(Vector2(b.position.x, top), Vector2(BENCH_W, minf(330.0, _panel_rect().end.y - PAD - 30.0 - top)))


func _bench_index(pos: Vector2) -> int:
	var b := bench_rect()
	if not b.has_point(pos):
		return -1
	return int((pos.x - b.position.x) / BENCH_CELL)


## Place les compartiments d'un contenant les uns à côté des autres, à la ligne quand la
## largeur manque. Renvoie {comps: [Rect2] depuis le coin du bloc, size}.
func _flow(type: String, c: float, max_w: float) -> Dictionary:
	var comps := []
	var x := 0.0
	var y := HEAD_H
	var row_h := 0.0
	var w_max := 0.0
	for comp: Dictionary in Grid.pockets(type):
		var cases: Vector2i = comp["cases"]
		var w := cases.x * c
		if x > 0.0 and x + w > max_w:
			x = 0.0
			y += row_h + GAP
			row_h = 0.0
		comps.append(Rect2(x, y + LABEL_H, w, cases.y * c))
		w_max = maxf(w_max, x + w)
		x += w + GAP
		row_h = maxf(row_h, cases.y * c + LABEL_H)
	return {"comps": comps, "size": Vector2(w_max, y + row_h)}


## Dispose tous les contenants avec des cases de taille "c" : à gauche ce qu'on a sur soi
## (pantalon, veste, banane), à droite le sac à dos et ce qu'on tient. Renvoie {blocks, ok}.
func _arrange(c: float) -> Dictionary:
	var zone := _middle_rect()
	var w_a := 6.0 * c + GAP
	var w_b := zone.size.x - w_a - PAD
	var y_a := 0.0
	var y_b := 0.0
	var blocks := []
	for cont: Dictionary in Grid.containers(Net.inventory):
		var type: String = cont["type"]
		var a_droite: bool = Grid.MAINS.has(cont["slot"]) or (Items.is_bag(type) and Items.CONTENANTS[type]["place"] == "dos")
		var f := _flow(type, c, w_b if a_droite else w_a)
		var pos := zone.position + (Vector2(w_a + PAD, y_b) if a_droite else Vector2(0.0, y_a))
		var comps := []
		for r: Rect2 in f["comps"]:
			comps.append(Rect2(pos + r.position, r.size))
		var titre: String = Items.CONTENANTS[type]["nom"]
		if cont["slot"] == "main":
			titre += " (main droite)"
		elif cont["slot"] == "main2":
			titre += " (main gauche)"
		blocks.append({"uid": int(cont["uid"]), "type": type, "titre": titre, "rect": Rect2(pos, f["size"]), "comps": comps})
		if a_droite:
			y_b += float(f["size"].y) + BLOCK_GAP
		else:
			y_a += float(f["size"].y) + BLOCK_GAP
	return {"blocks": blocks, "ok": maxf(y_a, y_b) - BLOCK_GAP <= zone.size.y}


## Recalcule la disposition si l'inventaire ou la fenêtre a changé : la plus grande taille de
## case avec laquelle tout tient.
func _layout() -> Array:
	if not _stale:
		return _blocks
	_stale = false
	for c: float in CELLS:
		var r := _arrange(c)
		_cell = c
		_blocks = r["blocks"]
		if r["ok"]:
			break
	return _blocks


## Cadre d'un compartiment à l'écran (vide si ce contenant n'est pas affiché).
func _comp_rect(dans: int, poche: int) -> Rect2:
	for b: Dictionary in _layout():
		if int(b["uid"]) == dans and poche >= 0 and poche < (b["comps"] as Array).size():
			return b["comps"][poche]
	return Rect2()


func _item_rect(it: Dictionary) -> Rect2:
	if Grid.MAINS.has(it["slot"]):
		return _hand_rect(it["slot"])
	if it["slot"] == "porte":
		return _worn_rect(_worn().find(it))
	var comp := _comp_rect(int(it.get("dans", Grid.PANTALON)), int(it.get("poche", 0)))
	if comp.size == Vector2.ZERO:
		return Rect2()
	var cells := Grid.footprint(it["type"], it["rot"])
	return Rect2(comp.position + Vector2(int(it["x"]), int(it["y"])) * _cell, Vector2(cells) * _cell)


func _item_at(pos: Vector2) -> Dictionary:
	_layout()
	for it: Dictionary in Net.inventory:
		if _item_rect(it).has_point(pos):
			return it
	return {}


func _by_uid(uid: int) -> Dictionary:
	return Grid.find(Net.inventory, uid)


## Compartiment et case (coin haut-gauche) où tomberait l'objet déplacé si on le lâchait ici :
## {dans, poche, x, y, rect}, ou {} si le curseur n'est sur aucun compartiment.
func _target(pos: Vector2) -> Dictionary:
	var best := {}
	var dmin := INF
	for b: Dictionary in _layout():
		var comps: Array = b["comps"]
		for i in comps.size():
			var r: Rect2 = comps[i]
			if not r.grow(_cell * 0.4).has_point(pos):
				continue
			var d := pos.distance_squared_to(r.get_center())
			if r.has_point(pos):
				d = -1.0
			if d < dmin:
				dmin = d
				var top_left := pos - _grab - r.position
				best = {"dans": int(b["uid"]), "poche": i, "rect": r,
					"x": roundi(top_left.x / _cell), "y": roundi(top_left.y / _cell)}
	return best


## Centre d'une case d'un compartiment (utile aux tests).
func cell_center(dans: int, poche: int, x: int, y: int) -> Vector2:
	return _comp_rect(dans, poche).position + (Vector2(x, y) + Vector2(0.5, 0.5)) * _cell


func slot_center(main := "main") -> Vector2:
	return _hand_rect(main).get_center()


func _menu_index(pos: Vector2) -> int:
	var rect := Rect2(_menu_pos, Vector2(MENU_W, _menu.size() * MENU_ROW))
	if not rect.has_point(pos):
		return -1
	return clampi(int((pos.y - _menu_pos.y) / MENU_ROW), 0, _menu.size() - 1)


## Ce qu'on voit d'un objet en le survolant : nom, quantité, fraîcheur, et son poids en un mot.
func _label_of(it: Dictionary) -> String:
	var titre := ""
	if it["type"] == "livre":
		titre = Recipes.book_title(str(it["etat"].get("livre", "")))
	var texte := Items.label(it["type"], it["etat"], Net.time, titre)
	return "%s — %s" % [texte, Items.weight_word(Grid.weight_of(Net.inventory, it))]


# --- Dessin ---

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var panel := _panel_rect()
	var origin := _origin()
	var milieu := _middle_rect()
	var etabli := bench_rect()
	var cadre := pad_rect()
	var blocks := _layout()
	draw_rect(panel, C_PANEL)
	draw_rect(panel, C_LINE, false, 1.0)
	var titre_y := panel.position.y + PAD + 14.0
	_text("SUR TOI", Vector2(origin.x, titre_y), 15, C_TEXT)
	_text("POCHES ET SACS", Vector2(milieu.position.x, titre_y), 15, C_TEXT)
	_text("ÉTABLI", Vector2(etabli.position.x, titre_y), 15, C_TEXT)
	var dragging := not _drag.is_empty()

	# Les deux mains.
	var noms := {"main": "MAIN DROITE", "main2": "MAIN GAUCHE"}
	for main: String in Grid.MAINS:
		var r := _hand_rect(main)
		draw_rect(r, C_CELL)
		draw_rect(r, C_LINE, false, 1.0)
		if Grid.held(Net.inventory, main).is_empty():
			_text(noms[main], r.position + Vector2(10.0, 30.0), 12, C_DIM)

	# Vêtements et sacs portés.
	_text("Sur le dos, sur les épaules", origin + Vector2(0.0, 2.0 * HAND_H + 26.0), 12, C_DIM)
	var portes := _worn()
	for i in portes.size():
		var r := _worn_rect(i)
		var deplace: bool = dragging and int(portes[i]["uid"]) == int(_drag["uid"])
		draw_rect(r, C_CELL)
		var pastille: Color = Items.TYPES[portes[i]["type"]]["couleur"]
		draw_rect(Rect2(r.position + Vector2(6.0, 6.0), Vector2(10.0, 10.0)), pastille)
		_text(Items.nom(portes[i]["type"]), r.position + Vector2(24.0, 16.0), 13, C_DIM if deplace else C_TEXT)
	if portes.is_empty():
		_text("Rien.", _worn_rect(0).position + Vector2(8.0, 16.0), 13, C_DIM)

	# Comment on se sent, en mots ; l'heure si on a de quoi la lire ; l'argent.
	var y := _worn_rect(maxi(portes.size(), 1)).position.y + 22.0
	for ligne: String in _state_lines():
		draw_string(_font, Vector2(origin.x, y), ligne, HORIZONTAL_ALIGNMENT_LEFT, LEFT_W, 13, C_TEXT)
		y += 19.0
	y += 8.0
	_text(time_text(), Vector2(origin.x, y), 12, C_DIM)
	_text("Argent : %d €" % int(Net.status.get("argent", 0)), Vector2(origin.x, y + 18.0), 12, C_DIM)
	var help := ["Glisser : ranger, prendre, enfiler", "R : pivoter    Clic droit : actions", "Hors du panneau : jeter"]
	for i in help.size():
		_text(help[i], Vector2(origin.x, panel.end.y - PAD - 40.0 + i * 18.0), 11, C_DIM)

	# Les contenants : un titre, puis chaque compartiment avec son nom et sa grille.
	var a_droite := false
	for b: Dictionary in blocks:
		var br: Rect2 = b["rect"]
		a_droite = a_droite or br.position.x > milieu.position.x + 1.0
		_text(b["titre"], br.position + Vector2(0.0, 13.0), 13, C_TEXT)
		var poches := Grid.pockets(b["type"])
		var comps: Array = b["comps"]
		var fin_titre := br.position.x + _font.get_string_size(b["titre"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8.0
		if fin_titre < br.end.x:
			draw_line(Vector2(fin_titre, br.position.y + 9.0), Vector2(br.end.x, br.position.y + 9.0), C_LINE)
		for i in comps.size():
			var r: Rect2 = comps[i]
			var poche: Dictionary = poches[i]
			var cases: Vector2i = poche["cases"]
			draw_string(_font, r.position + Vector2(0.0, -3.0), poche["nom"], HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x + GAP - 2.0, 30.0), 10, C_DIM)
			draw_rect(r, C_STRAP if poche.get("sangle", false) else C_CELL)
			for gx in range(1, cases.x):
				draw_line(r.position + Vector2(gx * _cell, 0.0), r.position + Vector2(gx * _cell, r.size.y), C_LINE)
			if not poche.get("sangle", false):
				for gy in range(1, cases.y):
					draw_line(r.position + Vector2(0.0, gy * _cell), r.position + Vector2(r.size.x, gy * _cell), C_LINE)
			draw_rect(r, Color(0.42, 0.4, 0.33) if poche.get("sangle", false) else C_LINE, false, 1.0)
	if not a_droite:
		var vide := milieu.position + Vector2(6.0 * _cell + GAP + PAD, 13.0)
		_text("Rien sur le dos.", vide, 13, C_DIM)
		_text("Sans sac, tu n'as que tes poches et tes mains.", vide + Vector2(0.0, 20.0), 12, C_DIM)

	# Établi : ce qui est posé, puis le cadre où l'on travaille.
	draw_rect(etabli, C_CELL)
	for x in BENCH_MAX + 1:
		draw_line(etabli.position + Vector2(x * BENCH_CELL, 0.0), etabli.position + Vector2(x * BENCH_CELL, BENCH_CELL), C_LINE)
	draw_rect(etabli, C_LINE, false, 1.0)
	for i in bench.size():
		var bit := _by_uid(int(bench[i]))
		if not bit.is_empty():
			_draw_item(Rect2(etabli.position + Vector2(i * BENCH_CELL, 0.0), Vector2(BENCH_CELL, BENCH_CELL)), bit["type"], 1.0)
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
	if dragging:
		var main := _hand_at(_mouse)
		var cible := _target(_mouse)
		if main != "":
			var tenu := Grid.held(Net.inventory, main)
			draw_rect(_hand_rect(main), C_OK if tenu.is_empty() or int(tenu["uid"]) == int(_drag["uid"]) else C_BAD)
		elif etabli.has_point(_mouse) or cadre.has_point(_mouse):
			draw_rect(etabli, C_OK if bench.size() < BENCH_MAX else C_BAD)
		elif not cible.is_empty():
			var cr: Rect2 = cible["rect"]
			var cells := Grid.footprint(_drag["type"], _drag_rot)
			var ok := Grid.can_place(Net.inventory, _drag["type"], cible["dans"], cible["poche"], cible["x"], cible["y"], _drag_rot, int(_drag["uid"]))
			var vise := Rect2(cr.position + Vector2(int(cible["x"]), int(cible["y"])) * _cell, Vector2(cells) * _cell).intersection(cr)
			draw_rect(vise if vise.size.x > 0.0 and vise.size.y > 0.0 else cr, C_OK if ok else C_BAD)
		elif _worn_zone().has_point(_mouse):
			var mettable: bool = _drag["slot"] == "porte" or (Items.is_wearable(_drag["type"]) and Grid.wear_error(Net.inventory, _drag) == "")
			draw_rect(_worn_zone(), C_OK if mettable else C_BAD)

	# Objets rangés ou tenus, puis celui qui suit le curseur
	for it: Dictionary in Net.inventory:
		if it["slot"] == "porte":
			continue
		var r := _item_rect(it)
		if r.size == Vector2.ZERO:
			continue
		var moving: bool = dragging and int(it["uid"]) == int(_drag["uid"])
		var alpha := 0.25 if moving or bench.has(int(it["uid"])) else 1.0
		if Grid.MAINS.has(it["slot"]):
			_draw_held(r, it, alpha)
		else:
			_draw_item(r, it["type"], alpha)
	if dragging:
		var drag_size := Vector2(Grid.footprint(_drag["type"], _drag_rot)) * _cell
		_draw_item(Rect2(_mouse - _grab, drag_size), _drag["type"], 0.85)
	elif _menu.is_empty() and _book == "":
		# Ce qu'on voit de l'objet survolé : quantité, fraîcheur, titre, poids en un mot.
		var vise := _item_at(_mouse)
		if not vise.is_empty():
			var texte := _label_of(vise)
			var w := _font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			var coin := _mouse + Vector2(14.0, 14.0)
			coin.x = minf(coin.x, size.x - w - 4.0)
			var bulle := Rect2(coin, Vector2(w, 24.0))
			draw_rect(bulle, Color(0.05, 0.05, 0.06, 0.95))
			draw_rect(bulle, C_LINE, false, 1.0)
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


## L'état du corps et de la charge, en mots.
func _state_lines() -> Array:
	var lignes: Array = []
	if Net.status.has("corps"):
		lignes = Body.describe(Net.status["corps"], float(Net.health), Net.status.get("precis", false))
	var effets: Dictionary = Net.status.get("effets", {})
	var charge := Body.burden_words(float(effets.get("charge", 0.0)), effets.get("sac", false))
	if charge != "":
		lignes.append(charge + ".")
	if lignes.is_empty():
		lignes = ["Tu te sens bien."]
	return lignes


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


func _text(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_item(rect: Rect2, type: String, alpha: float) -> void:
	var tile := rect.grow(-2.0)
	draw_rect(tile, Color(0.17, 0.18, 0.2, alpha))
	draw_rect(tile, Color(0.42, 0.44, 0.47, alpha), false, 1.0)
	# Le nom court ne s'écrit que s'il tient ; sinon le dessin seul, et l'infobulle dit le reste.
	var court: String = Items.TYPES[type]["court"]
	var ecrit := _font.get_string_size(court, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= tile.size.x - 6.0
	var dessin := tile.grow(-5.0)
	if ecrit and tile.size.y > 30.0:
		dessin = Rect2(dessin.position + Vector2(0.0, 9.0), dessin.size - Vector2(0.0, 9.0))
	if Items.is_bag(type):
		_draw_bag(type, dessin, alpha)
	else:
		_draw_icon(type, dessin, alpha)
	if ecrit:
		_text(court, tile.position + Vector2(4.0, 12.0), 10, Color(0.88, 0.88, 0.82, alpha))


## Ce qu'on tient dans une main : le dessin à gauche, le nom en entier à côté.
func _draw_held(rect: Rect2, it: Dictionary, alpha: float) -> void:
	var tile := rect.grow(-2.0)
	draw_rect(tile, Color(0.17, 0.18, 0.2, alpha))
	draw_rect(tile, Color(0.42, 0.44, 0.47, alpha), false, 1.0)
	var type: String = it["type"]
	var dessin := Rect2(tile.position + Vector2(6.0, 5.0), Vector2(64.0, tile.size.y - 10.0))
	if Items.is_bag(type):
		_draw_bag(type, dessin, alpha)
	else:
		_draw_icon(type, dessin, alpha)
	draw_string(_font, tile.position + Vector2(80.0, tile.size.y / 2.0 + 5.0), Items.nom(type), HORIZONTAL_ALIGNMENT_LEFT, tile.size.x - 86.0, 13, Color(0.88, 0.88, 0.82, alpha))


## Un sac : le corps, le rabat, la poche avant, les bretelles.
func _draw_bag(type: String, r: Rect2, a: float) -> void:
	var c: Color = Items.TYPES[type]["couleur"]
	c.a = a
	var cote := minf(r.size.x, r.size.y)
	var s := Rect2(r.get_center() - Vector2(cote, cote) * 0.5, Vector2(cote, cote))
	if Items.CONTENANTS[type]["place"] == "taille":
		draw_rect(Rect2(s.position + Vector2(0.0, s.size.y * 0.42), Vector2(s.size.x, s.size.y * 0.12)), c.darkened(0.4))
		draw_rect(Rect2(s.position + s.size * Vector2(0.18, 0.28), s.size * Vector2(0.64, 0.44)), c)
		draw_rect(Rect2(s.position + s.size * Vector2(0.3, 0.45), s.size * Vector2(0.4, 0.06)), c.lightened(0.35))
		return
	draw_rect(Rect2(s.position + s.size * Vector2(0.2, 0.18), s.size * Vector2(0.6, 0.74)), c)
	draw_rect(Rect2(s.position + s.size * Vector2(0.2, 0.18), s.size * Vector2(0.6, 0.2)), c.lightened(0.18))
	draw_rect(Rect2(s.position + s.size * Vector2(0.3, 0.52), s.size * Vector2(0.4, 0.3)), c.darkened(0.25))
	draw_rect(Rect2(s.position + s.size * Vector2(0.42, 0.08), s.size * Vector2(0.16, 0.1)), c.darkened(0.4), false, 2.0)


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
