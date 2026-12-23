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

const Timeline := preload("res://scripts/sim/timeline.gd")
const Items := preload("res://scripts/items.gd")
const Interface := preload("res://scripts/interface.gd")
const Grid := preload("res://scripts/grid.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Gestes := preload("res://scripts/gestes.gd")
const Body := preload("res://scripts/sim/body.gd")
const Traits := preload("res://scripts/traits.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Mood := preload("res://scripts/sim/mood.gd")

const PAD := 20.0
const TITLE_H := 30.0
const LEFT_W := 224.0            # colonne « sur toi » : mains, vêtements, état
const HAND_H := 58.0
const WORN_H := 28.0             # une ligne de « sur les épaules »
const BENCH_CELL := 56.0
const BENCH_MAX := 5
const BENCH_W := BENCH_CELL * BENCH_MAX
const PANEL_MAX := Vector2(1240.0, 690.0)
const CELLS := [60.0, 56.0, 52.0, 48.0, 44.0, 40.0, 36.0, 32.0, 28.0, 24.0, 20.0]   # taille d'une case : la plus grande qui tient
const HEAD_H := 24.0             # titre d'un contenant
const LABEL_H := 17.0            # nom d'un compartiment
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
const C_COLD := Color(0.1, 0.125, 0.15)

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
var _gauche_w := 0.0             # largeur de la colonne des poches
var _stale := true               # la disposition est à recalculer
var _by_store := false           # l'inventaire s'est ouvert tout seul, en ouvrant un meuble


func _ready() -> void:
	_font = Interface.police()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Net.inventory_changed.connect(_on_inventory_changed)
	Net.health_changed.connect(_on_health_changed)
	Net.players_changed.connect(_on_players_changed)
	Net.crafted.connect(_on_crafted)
	Net.store_changed.connect(_on_store_changed)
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
	_close_book()
	_working = false
	visible = false
	_by_store = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Refermer l'inventaire referme le meuble qu'on fouillait.
	if _fouille():
		Net.request("close_store")


func _is_dead() -> bool:
	var me: Dictionary = Net.players.get(Net.my_id(), {})
	return bool(me.get("dead", false))


func _on_inventory_changed() -> void:
	_stale = true
	# L'objet qu'on déplaçait a pu disparaître entre-temps, comme ceux de l'établi.
	if not _drag.is_empty():
		_drag = _store_item(int(_drag["uid"])) if _drag["slot"] == "meuble" else _by_uid(int(_drag["uid"]))
	bench = bench.filter(func(uid: int) -> bool: return not _by_uid(uid).is_empty())
	_menu = []
	queue_redraw()


## L'hôte dit ce qu'on voit du meuble ouvert, ou qu'il s'est refermé (on s'est éloigné).
func _on_store_changed() -> void:
	_stale = true
	_menu = []
	if not _drag.is_empty() and _drag["slot"] == "meuble":
		_drag = _store_item(int(_drag["uid"]))
	if not _fouille():
		if visible and _by_store:
			close()
	elif not visible:
		open()
		_by_store = visible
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
	if get_parent() != null and get_parent().has_method("console_open") and get_parent().console_open():
		return    # on tape dans la console du mode test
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
			_close_book()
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
		_close_book()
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
	if _sante_press(pos):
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
	var range_ := _store_item_at(pos)
	if not range_.is_empty():
		_drag = range_
		_drag_rot = bool(range_.get("rot", false))
		_grab = pos - _store_item_rect(range_).position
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
	if _sante_drop(it, pos):
		queue_redraw()
		return
	var main := _hand_at(pos)
	var cible := _target(pos)
	var meuble := _store_target(pos)
	if it["slot"] == "meuble":
		_release_from_store(it, pos)
	elif not meuble.is_empty():
		Net.request("store_put", [uid, meuble["poche"], meuble["x"], meuble["y"], _drag_rot])
	elif main != "":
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


## Lâcher un objet qu'on tenait du meuble : ailleurs dans le meuble, dans une main, dans une
## poche, ou sur soi pour l'enfiler. C'est l'hôte qui dit si on l'a eu.
func _release_from_store(it: Dictionary, pos: Vector2) -> void:
	var uid := int(it["uid"])
	var main := _hand_at(pos)
	var cible := _target(pos)
	var meuble := _store_target(pos)
	if not meuble.is_empty():
		Net.request("store_move", [uid, meuble["poche"], meuble["x"], meuble["y"], _drag_rot])
	elif main != "":
		Net.request("store_take", [uid, main, 0, 0, false, Grid.PANTALON, 0])
	elif not cible.is_empty():
		if Grid.can_place(Net.inventory, it["type"], cible["dans"], cible["poche"], cible["x"], cible["y"], _drag_rot):
			Net.request("store_take", [uid, "poche", cible["x"], cible["y"], _drag_rot, cible["dans"], cible["poche"]])
	elif _worn_zone().has_point(pos) and Items.is_wearable(it["type"]):
		Net.request("store_take", [uid, "porte", 0, 0, false, Grid.PANTALON, 0])
	if Net.world != null:
		Net.world.sound("ramasse")


func press_right(pos: Vector2) -> void:
	_mouse = pos
	_drag = {}
	_menu = []
	if _sante_menu(pos):
		return
	var range_ := _store_item_at(pos)
	if not range_.is_empty():
		_menu_item = range_
		_menu = [{"label": "Prendre", "action": "take"}]
		_menu_pos = Vector2(minf(pos.x, size.x - MENU_W - 4.0), minf(pos.y, size.y - MENU_ROW - 4.0))
		queue_redraw()
		return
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
		if type == "telephone":
			_menu.append({"label": "Regarder", "action": "use"})
		if info.has("livre"):
			_menu.append({"label": "Lire", "action": "read"})
		if Provisions.USAGES.has(type):
			_menu.append({"label": Provisions.USAGES[type], "action": "use"})   # pêcher, tendre un collet, fendre du bois…
		if type == "alcool":
			_menu.append({"label": "Boire une rasade", "action": "sip"})
		if info.has("fume"):
			_menu.append({"label": "Fumer", "action": "use"})
		if info.has("feu") and Grid.striking(Net.inventory).get("uid", -1) == it["uid"]:
			_menu.append({"label": "Dégager" if it["etat"].get("enraye", false) else "Recharger", "action": "reload"})
		if Items.is_wearable(type):
			var mettre := "Mettre"
			if Items.is_bag(type):
				mettre = "Mettre sur le dos" if Items.CONTENANTS[type]["place"] == "dos" else "Mettre à la taille"
			_menu.append({"label": "Retirer" if it["slot"] == "porte" else mettre, "action": "use"})
		if Grid.MAINS.has(it["slot"]):
			_menu.append({"label": "Ranger", "action": "stow"})
		else:
			_menu.append({"label": "Prendre en main", "action": "equip"})
		if _fouille():
			_menu.append({"label": "Mettre dans %s" % Containers.MEUBLES[Net.store["genre"]]["invite"], "action": "store"})
		elif not bench.has(int(it["uid"])):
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
	if action.begins_with("soin|"):
		_sante_run(action)
		return
	var uid := int(it["uid"])
	match action:
		"use":
			Net.request_use(uid)
			if Net.world != null:
				var info: Dictionary = Items.TYPES[it["type"]]
				Net.world.sound("mange" if info.has("mange") else ("boit" if info.has("boit") else "tissu"))
		"read":
			_book = "aubrac" if it["type"] == "notes" else str(it["etat"].get("livre", ""))
			Net.request("read", [uid, true])   # lire prend du temps : l'hôte fait avancer les pages
			if Net.world != null:
				Net.world.sound("page")
		"reload":
			Net.request("reload")
		"sip":
			Net.request("sip", [uid])
			if Net.world != null:
				Net.world.sound("boit")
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
		"take":
			Net.request("store_take", [uid, "auto", 0, 0, false, Grid.PANTALON, 0])
			if Net.world != null:
				Net.world.sound("ramasse")
		"store":
			Net.request("store_put", [uid, -1, 0, 0, false])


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
	# Une main ou un bras blessé : il faut s'y reprendre.
	var blesse := float((Net.status.get("effets", {}) as Dictionary).get("gestes", 1.0))
	# … et ce que les mains ont appris à force de faire (rien pour un débutant).
	return Skills.strokes(Net.status.get("savoir", {}), rid, Recipes.RECIPES[rid], float(Recipes.RECIPES[rid]["effort"]) * Traits.factor(profil, "gestes") * (1.0 + 0.4 * tremble) * blesse)


## Referme le livre ouvert, et le dit à l'hôte : on ne lit plus.
func _close_book() -> void:
	if _book != "":
		Net.request("read", [0, false])
	_book = ""


## Ce qu'on sait d'un champignon en le regardant : rien, tant qu'on n'a ni l'habitude des bois
## ni lu jusqu'au bout le livre qui le décrit.
static func toxic_word(type: String) -> String:
	if not (Items.TYPES.get(type, {}).get("mange", {}) as Dictionary).has("toxique"):
		return ""
	var pages := Skills.pages_of(Recipes.LIVRES["foret"]["texte"]) if Recipes.LIVRES.has("foret") else 0
	return ", celui qui rend malade" if Skills.knows_toxic(Net.status.get("savoir", {}), pages) else ""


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
	return Rect2(_origin() + Vector2(0.0, 2.0 * HAND_H + 38.0 + index * WORN_H), Vector2(LEFT_W, WORN_H - 2.0))


## Là où l'on lâche un vêtement ou un sac pour l'enfiler.
func _worn_zone() -> Rect2:
	return Rect2(_origin() + Vector2(0.0, 2.0 * HAND_H + 12.0), Vector2(LEFT_W, 26.0 + maxi(_worn().size(), 1) * WORN_H))


## La zone du milieu, où sont dessinés les contenants.
func _middle_rect() -> Rect2:
	var p := _panel_rect()
	var o := _origin() + Vector2(LEFT_W + PAD, 0.0)
	return Rect2(o, Vector2(p.end.x - PAD - _right_w() - PAD - o.x, p.end.y - PAD - o.y))


## Largeur de la colonne de droite : l'établi, ou le meuble qu'on fouille.
func _right_w() -> float:
	return _store_w() if _fouille() else BENCH_W


## Colonne du meuble qu'on fouille : six cases de large.
func _store_w() -> float:
	return 6.0 * _cell + GAP


func bench_rect() -> Rect2:
	if _fouille():
		return Rect2()    # un meuble ouvert prend la place de l'établi
	var p := _panel_rect()
	return Rect2(Vector2(p.end.x - PAD - BENCH_W, _origin().y), Vector2(BENCH_W, BENCH_CELL))


## Le cadre où l'on fait les gestes.
func pad_rect() -> Rect2:
	if _fouille():
		return Rect2()
	var b := bench_rect()
	var top := b.end.y + 30.0
	return Rect2(Vector2(b.position.x, top), Vector2(BENCH_W, minf(380.0, _panel_rect().end.y - PAD - 30.0 - top)))


func _bench_index(pos: Vector2) -> int:
	var b := bench_rect()
	if not b.has_point(pos):
		return -1
	return int((pos.x - b.position.x) / BENCH_CELL)


# --- Le meuble qu'on fouille ---

func _fouille() -> bool:
	return not Net.store.is_empty()


## Un objet du meuble ouvert, tel qu'on le déplace : comme un objet de l'inventaire, slot "meuble".
func _store_item(uid: int) -> Dictionary:
	var e := Containers.find(Net.store.get("items", []), uid)
	if e.is_empty():
		return {}
	var it := e.duplicate()
	it["slot"] = "meuble"
	return it


## Cadres des compartiments du meuble ouvert, dans la colonne de droite.
func _store_comps() -> Array:
	if not _fouille():
		return []
	_layout()
	var p := _panel_rect()
	var o := Vector2(p.end.x - PAD - _store_w(), _origin().y)
	var out := []
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	for comp: Dictionary in Containers.pockets(Net.store["genre"]):
		var cases: Vector2i = comp["cases"]
		var w := cases.x * _cell
		if x > 0.0 and x + w > _store_w():
			x = 0.0
			y += row_h + GAP
			row_h = 0.0
		out.append(Rect2(o + Vector2(x, y + LABEL_H), Vector2(w, cases.y * _cell)))
		x += w + GAP
		row_h = maxf(row_h, cases.y * _cell + LABEL_H)
	return out


func _store_item_rect(e: Dictionary) -> Rect2:
	var comps := _store_comps()
	var poche := int(e.get("poche", 0))
	if poche < 0 or poche >= comps.size():
		return Rect2()
	var cells := Grid.footprint(e["type"], bool(e.get("rot", false)))
	return Rect2((comps[poche] as Rect2).position + Vector2(int(e["x"]), int(e["y"])) * _cell, Vector2(cells) * _cell)


func _store_item_at(pos: Vector2) -> Dictionary:
	for e: Dictionary in Net.store.get("items", []):
		if _store_item_rect(e).has_point(pos):
			return _store_item(int(e["uid"]))
	return {}


## Compartiment et case du meuble où tomberait l'objet déplacé : {poche, x, y, rect}, ou {}.
func _store_target(pos: Vector2) -> Dictionary:
	var comps := _store_comps()
	for i in comps.size():
		var r: Rect2 = comps[i]
		if r.has_point(pos):
			var top_left := pos - _grab - r.position
			var cases: Vector2i = Containers.pockets(Net.store["genre"])[i]["cases"]
			return {"poche": i, "rect": r, "x": clampi(roundi(top_left.x / _cell), 0, cases.x - 1), "y": clampi(roundi(top_left.y / _cell), 0, cases.y - 1)}
	return {}


## Centre d'une case du meuble ouvert (utile aux tests).
func store_cell_center(poche: int, x: int, y: int) -> Vector2:
	return (_store_comps()[poche] as Rect2).position + (Vector2(x, y) + Vector2(0.5, 0.5)) * _cell


## Ce qu'on voit d'un objet du meuble en le survolant ; son prix s'il est en rayon.
func _store_label(e: Dictionary) -> String:
	if e.is_empty():
		return ""
	var etat: Dictionary = e.get("etat", {})
	var titre := Recipes.book_title(str(etat.get("livre", ""))) if e["type"] == "livre" else ""
	var texte := "%s%s — %s" % [Items.label(e["type"], etat, Net.time, titre), toxic_word(e["type"]), Items.weight_word(Grid.weight_packed(e["type"], etat))]
	if e.get("vente", false) and Net.phase == "normal":
		texte += "  —  %d €" % int(Items.TYPES[e["type"]].get("prix", 0))
	return texte


## Le meuble ouvert : son nom, ses compartiments. Ce qu'on n'a pas encore découvert ne se voit pas.
func _draw_store(titre_y: float) -> void:
	var genre: String = Net.store["genre"]
	var comps := _store_comps()
	var poches := Containers.pockets(genre)
	var gauche := _panel_rect().end.x - PAD - _store_w()
	_titre(str(Containers.MEUBLES[genre]["nom"]).to_upper(), Vector2(gauche, titre_y))
	var bas := _origin().y
	for i in comps.size():
		var r: Rect2 = comps[i]
		var cases: Vector2i = poches[i]["cases"]
		draw_string(_font, r.position + Vector2(0.0, -4.0), poches[i]["nom"], HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x + GAP - 2.0, 30.0), 13, C_DIM)
		draw_rect(r, C_COLD if poches[i].has("froid") else C_CELL)
		for gx in range(1, cases.x):
			draw_line(r.position + Vector2(gx * _cell, 0.0), r.position + Vector2(gx * _cell, r.size.y), C_LINE)
		for gy in range(1, cases.y):
			draw_line(r.position + Vector2(0.0, gy * _cell), r.position + Vector2(r.size.x, gy * _cell), C_LINE)
		draw_rect(r, C_LINE, false, 1.0)
		bas = maxf(bas, r.end.y)
	if Net.store.get("reste", false):
		_text("Tu fouilles…", Vector2(gauche, bas + 26.0), 15, C_TEXT)
	elif (Net.store.get("items", []) as Array).is_empty():
		_text("Il n'y a rien.", Vector2(gauche, bas + 26.0), 15, C_DIM)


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
	# La colonne de gauche prend juste la place de ses poches ; le sac a tout le reste.
	var w_a := 0.0
	for cont: Dictionary in Grid.containers(Net.inventory):
		if not _au_dos(cont):
			w_a = maxf(w_a, (_flow(cont["type"], c, 6.0 * c + GAP)["size"] as Vector2).x)
	w_a = maxf(w_a, 2.0 * c + GAP)
	var w_b := zone.size.x - w_a - PAD
	var large := w_a
	var y_a := 0.0
	var y_b := 0.0
	var blocks := []
	for cont: Dictionary in Grid.containers(Net.inventory):
		var type: String = cont["type"]
		var a_droite := _au_dos(cont)
		var f := _flow(type, c, w_b if a_droite else w_a)
		if a_droite:
			large = maxf(large, w_a + PAD + (f["size"] as Vector2).x)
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
	return {"blocks": blocks, "ok": maxf(y_a, y_b) - BLOCK_GAP <= zone.size.y and large <= zone.size.x, "gauche": w_a}


## Vrai si ce contenant se dessine à droite : le sac à dos, et ce qu'on tient en main.
func _au_dos(cont: Dictionary) -> bool:
	var type: String = cont["type"]
	return Grid.MAINS.has(cont["slot"]) or (Items.is_bag(type) and Items.CONTENANTS[type]["place"] == "dos")


## Recalcule la disposition si l'inventaire ou la fenêtre a changé : la plus grande taille de
## case avec laquelle tout tient.
func _layout() -> Array:
	if not _stale:
		return _blocks
	_stale = false
	for c: float in CELLS:
		_cell = c    # la colonne du meuble en dépend, et donc la place qui reste
		var r := _arrange(c)
		_blocks = r["blocks"]
		_gauche_w = r["gauche"]
		var bas := 0.0
		for m: Rect2 in _store_comps():
			bas = maxf(bas, m.end.y)
		if r["ok"] and bas <= _panel_rect().end.y - PAD - 30.0:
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
	var texte := Items.label(it["type"], it["etat"], Net.time, titre) + toxic_word(it["type"])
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
	var fond := StyleBoxFlat.new()
	fond.bg_color = C_PANEL
	fond.border_color = C_LINE
	fond.set_border_width_all(1)
	fond.set_corner_radius_all(6)
	fond.shadow_color = Color(0, 0, 0, 0.5)
	fond.shadow_size = 18
	draw_style_box(fond, panel)
	var titre_y := panel.position.y + PAD + 14.0
	_titre("SUR TOI", Vector2(origin.x, titre_y))
	_titre("POCHES ET SACS", Vector2(milieu.position.x, titre_y))
	if _fouille():
		_draw_store(titre_y)
	else:
		_titre("ÉTABLI", Vector2(etabli.position.x, titre_y))
	var dragging := not _drag.is_empty()

	# Les deux mains.
	var noms := {"main": "MAIN DROITE", "main2": "MAIN GAUCHE"}
	for main: String in Grid.MAINS:
		var r := _hand_rect(main)
		draw_rect(r, C_CELL)
		draw_rect(r, C_LINE, false, 1.0)
		if Grid.held(Net.inventory, main).is_empty():
			_text(noms[main], r.position + Vector2(12.0, HAND_H / 2.0 + 5.0), 14, C_DIM)

	# Vêtements et sacs portés.
	_text("Sur le dos, sur les épaules", origin + Vector2(0.0, 2.0 * HAND_H + 30.0), 14, C_DIM)
	var portes := _worn()
	for i in portes.size():
		var r := _worn_rect(i)
		var deplace: bool = dragging and int(portes[i]["uid"]) == int(_drag["uid"])
		draw_rect(r, C_CELL)
		var mini_r := Rect2(r.position + Vector2(5.0, 2.0), Vector2(24.0, r.size.y - 4.0))
		if Items.is_bag(portes[i]["type"]):
			_draw_bag(portes[i]["type"], mini_r, 0.4 if deplace else 1.0)
		else:
			_draw_icon(portes[i]["type"], mini_r, 0.4 if deplace else 1.0)
		_text(Items.nom(portes[i]["type"]), r.position + Vector2(38.0, 18.0), 15, C_DIM if deplace else C_TEXT)
	if portes.is_empty():
		_text("Rien.", _worn_rect(0).position + Vector2(8.0, 18.0), 15, C_DIM)

	# Comment on se sent, en mots ; l'heure si on a de quoi la lire ; l'argent.
	var y := _worn_rect(maxi(portes.size(), 1)).position.y + 24.0
	var lignes := _state_lines()
	# Beaucoup à dire : on resserre plutôt que d'écrire sur l'aide du bas.
	var place := panel.end.y - PAD - 104.0 - y
	var corps := 15
	while corps > 12 and _haut_lignes(lignes, corps) > place:
		corps -= 1
	for ligne: String in lignes:
		draw_multiline_string(_font, Vector2(origin.x, y), ligne, HORIZONTAL_ALIGNMENT_LEFT, LEFT_W, corps, -1, C_TEXT)
		y += _font.get_multiline_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, LEFT_W, corps).y + 3.0
	y += 8.0
	_text(time_text(), Vector2(origin.x, y), 14, C_DIM)
	_text("Argent : %d €" % int(Net.status.get("argent", 0)), Vector2(origin.x, y + 20.0), 14, C_DIM)
	var help := ["Glisser : ranger, prendre, enfiler", "R : pivoter    Clic droit : actions", "Hors du panneau : jeter"]
	for i in help.size():
		_text(help[i], Vector2(origin.x, panel.end.y - PAD - 38.0 + i * 18.0), 13, C_DIM)

	# Les contenants : un titre, puis chaque compartiment avec son nom et sa grille.
	var a_droite := false
	for b: Dictionary in blocks:
		var br: Rect2 = b["rect"]
		a_droite = a_droite or br.position.x > milieu.position.x + 1.0
		_text(b["titre"], br.position + Vector2(0.0, 15.0), 16, C_TEXT)
		var poches := Grid.pockets(b["type"])
		var comps: Array = b["comps"]
		var fin_titre := br.position.x + _font.get_string_size(b["titre"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8.0
		if fin_titre < br.end.x:
			draw_line(Vector2(fin_titre, br.position.y + 10.0), Vector2(br.end.x, br.position.y + 10.0), C_LINE)
		for i in comps.size():
			var r: Rect2 = comps[i]
			var poche: Dictionary = poches[i]
			var cases: Vector2i = poche["cases"]
			draw_string(_font, r.position + Vector2(0.0, -4.0), poche["nom"], HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x + GAP - 2.0, 30.0), 13, C_DIM)
			draw_rect(r, C_STRAP if poche.get("sangle", false) else C_CELL)
			for gx in range(1, cases.x):
				draw_line(r.position + Vector2(gx * _cell, 0.0), r.position + Vector2(gx * _cell, r.size.y), C_LINE)
			if not poche.get("sangle", false):
				for gy in range(1, cases.y):
					draw_line(r.position + Vector2(0.0, gy * _cell), r.position + Vector2(r.size.x, gy * _cell), C_LINE)
			draw_rect(r, Color(0.42, 0.4, 0.33) if poche.get("sangle", false) else C_LINE, false, 1.0)
	if not a_droite:
		var vide := milieu.position + Vector2(_gauche_w + PAD, 16.0)
		_text("Rien sur le dos.", vide, 16, C_DIM)
		_text("Sans sac, tu n'as que tes poches et tes mains.", vide + Vector2(0.0, 22.0), 14, C_DIM)

	# Établi : ce qui est posé, puis le cadre où l'on travaille.
	if not _fouille():
		draw_rect(etabli, C_CELL)
		for x in BENCH_MAX + 1:
			draw_line(etabli.position + Vector2(x * BENCH_CELL, 0.0), etabli.position + Vector2(x * BENCH_CELL, BENCH_CELL), C_LINE)
		draw_rect(etabli, C_LINE, false, 1.0)
		for i in bench.size():
			var bit := _by_uid(int(bench[i]))
			if not bit.is_empty():
				_draw_item(Rect2(etabli.position + Vector2(i * BENCH_CELL, 0.0), Vector2(BENCH_CELL, BENCH_CELL)), bit["type"], 1.0)
		_text("Travaille ici, bouton enfoncé", cadre.position + Vector2(0.0, -8.0), 14, C_DIM)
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
			_text(_craft_msg, cadre.position + Vector2(12.0, 26.0), 16, C_TEXT)

	# Le panneau de santé, à la place de l'établi quand on l'a choisi ; ou ce qu'on sait faire.
	_sante_draw(titre_y)
	_savoir_draw(titre_y)

	# Surbrillance de l'endroit visé : vert si l'objet y tient, rouge sinon.
	if dragging:
		var main := _hand_at(_mouse)
		var cible := _target(_mouse)
		var meuble := _store_target(_mouse)
		if not meuble.is_empty():
			var mr: Rect2 = meuble["rect"]
			var mcells := Grid.footprint(_drag["type"], _drag_rot)
			var tient := Containers.can_place(Net.store["genre"], Net.store.get("items", []), _drag["type"], meuble["poche"], meuble["x"], meuble["y"], _drag_rot, int(_drag["uid"]))
			var mvise := Rect2(mr.position + Vector2(int(meuble["x"]), int(meuble["y"])) * _cell, Vector2(mcells) * _cell).intersection(mr)
			draw_rect(mvise if mvise.size.x > 0.0 and mvise.size.y > 0.0 else mr, C_OK if tient else C_BAD)
		elif main != "":
			var tenu := Grid.held(Net.inventory, main)
			draw_rect(_hand_rect(main), C_OK if tenu.is_empty() or int(tenu["uid"]) == int(_drag["uid"]) else C_BAD)
		elif sante_open() and _sante_col().has_point(_mouse):
			pass    # la silhouette montre elle-même où va le soin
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
	for e: Dictionary in Net.store.get("items", []):
		var er := _store_item_rect(e)
		if er.size != Vector2.ZERO:
			_draw_item(er, e["type"], 0.25 if dragging and int(e["uid"]) == int(_drag["uid"]) else 1.0)
	if dragging:
		var drag_size := Vector2(Grid.footprint(_drag["type"], _drag_rot)) * _cell
		_draw_item(Rect2(_mouse - _grab, drag_size), _drag["type"], 0.85)
	elif _menu.is_empty() and _book == "":
		# Ce qu'on voit de l'objet survolé : quantité, fraîcheur, titre, poids en un mot.
		var vise := _item_at(_mouse)
		var texte := _label_of(vise) if not vise.is_empty() else _store_label(_store_item_at(_mouse))
		if texte != "":
			var w := _font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16.0
			var coin := _mouse + Vector2(14.0, 14.0)
			coin.x = minf(coin.x, size.x - w - 4.0)
			var bulle := Rect2(coin, Vector2(w, 27.0))
			draw_rect(bulle, Color(0.05, 0.05, 0.06, 0.95))
			draw_rect(bulle, C_LINE, false, 1.0)
			_text(texte, bulle.position + Vector2(8.0, 19.0), 15, C_TEXT)

	# Menu contextuel
	if not _menu.is_empty():
		var rect := Rect2(_menu_pos, Vector2(MENU_W, _menu.size() * MENU_ROW))
		draw_rect(rect, Color(0.12, 0.125, 0.135))
		var hover := _menu_index(_mouse)
		for i in _menu.size():
			var row := Rect2(_menu_pos + Vector2(0.0, i * MENU_ROW), Vector2(MENU_W, MENU_ROW))
			if i == hover:
				draw_rect(row, Color(0.25, 0.27, 0.3))
			_text(_menu[i]["label"], row.position + Vector2(12.0, 21.0), 15, C_TEXT)
		draw_rect(rect, Color(0.45, 0.46, 0.5), false, 1.0)

	# Livre ouvert
	if _book != "" and Recipes.LIVRES.has(_book):
		# La page s'allonge pour un texte long ; s'il ne tient toujours pas, il est écrit plus petit.
		var livre: Dictionary = Recipes.LIVRES[_book]
		var corps_livre := 15
		var haut := _font.get_multiline_string_size(livre["texte"], HORIZONTAL_ALIGNMENT_LEFT, 560.0, corps_livre).y
		if haut + 110.0 > size.y - 24.0:
			corps_livre = 14
			haut = _font.get_multiline_string_size(livre["texte"], HORIZONTAL_ALIGNMENT_LEFT, 560.0, corps_livre).y
		var page_h := clampf(haut + 110.0, 560.0, maxf(560.0, size.y - 24.0))
		var page := Rect2((size - Vector2(620.0, page_h)) / 2.0, Vector2(620.0, page_h))
		draw_rect(page, Color(0.87, 0.83, 0.72))
		draw_rect(page, Color(0.3, 0.25, 0.2), false, 2.0)
		draw_string(_font, page.position + Vector2(30.0, 46.0), livre["titre"], HORIZONTAL_ALIGNMENT_LEFT, 560.0, 22, Color(0.15, 0.1, 0.08))
		# On ne voit que ce qu'on a déjà lu : les pages viennent avec le temps, s'il y a de quoi y voir.
		var lu := float(((Net.status.get("savoir", {}) as Dictionary).get("lu", {}) as Dictionary).get(_book, 0.0))
		var fini := lu >= float(Skills.pages_of(livre["texte"]))
		draw_multiline_string(_font, page.position + Vector2(30.0, 84.0), Skills.read_part(livre["texte"], lu), HORIZONTAL_ALIGNMENT_LEFT, 560.0, corps_livre, -1, Color(0.18, 0.14, 0.1))
		var pied := "Clic ou Échap : refermer" if fini else "Tu lis. Les pages viennent avec le temps.    Clic ou Échap : refermer"
		draw_string(_font, page.position + Vector2(30.0, page_h - 20.0), pied, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 0.35, 0.3))


## L'état du corps et de la charge, en mots.
func _state_lines() -> Array:
	var lignes: Array = []
	if Net.status.has("corps"):
		lignes = Body.describe(Net.status["corps"], float(Net.health), Net.status.get("precis", false), Net.status.get("profil", {}))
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
		if it["type"] == "montre" or (it["type"] == "telephone" and not Timeline.phone_dead(it["etat"], Net.time)):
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


func _haut_lignes(lignes: Array, corps: int) -> float:
	var h := 0.0
	for ligne: String in lignes:
		h += _font.get_multiline_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, LEFT_W, corps).y + 3.0
	return h


func _titre(text: String, pos: Vector2) -> void:
	draw_string(Interface.police(true), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Interface.C_ACCENT)


func _text(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _tuile(tile: Rect2, alpha: float) -> void:
	var boite := StyleBoxFlat.new()
	boite.bg_color = Color(0.175, 0.18, 0.195, alpha)
	boite.border_color = Color(0.4, 0.41, 0.43, alpha)
	boite.set_border_width_all(1)
	boite.set_corner_radius_all(3)
	draw_style_box(boite, tile)


func _draw_item(rect: Rect2, type: String, alpha: float) -> void:
	var tile := rect.grow(-2.0)
	_tuile(tile, alpha)
	# Le nom court ne s'écrit que s'il tient ; sinon le dessin seul, et l'infobulle dit le reste.
	var court: String = Items.TYPES[type]["court"]
	var petit := 13 if tile.size.y > 40.0 else 11
	var ecrit := _font.get_string_size(court, HORIZONTAL_ALIGNMENT_LEFT, -1, petit).x <= tile.size.x - 6.0
	var dessin := tile.grow(-5.0)
	if ecrit and tile.size.y > 30.0:
		dessin = Rect2(dessin.position + Vector2(0.0, 11.0), dessin.size - Vector2(0.0, 11.0))
	if Items.is_bag(type):
		_draw_bag(type, dessin, alpha)
	else:
		_draw_icon(type, dessin, alpha)
	if ecrit:
		_text(court, tile.position + Vector2(4.0, 14.0), petit, Color(0.88, 0.88, 0.82, alpha))


## Ce qu'on tient dans une main : le dessin à gauche, le nom en entier à côté.
func _draw_held(rect: Rect2, it: Dictionary, alpha: float) -> void:
	var tile := rect.grow(-2.0)
	_tuile(tile, alpha)
	var type: String = it["type"]
	var dessin := Rect2(tile.position + Vector2(6.0, 5.0), Vector2(64.0, tile.size.y - 10.0))
	if Items.is_bag(type):
		_draw_bag(type, dessin, alpha)
	else:
		_draw_icon(type, dessin, alpha)
	draw_string(_font, tile.position + Vector2(80.0, tile.size.y / 2.0 + 5.0), Items.nom(type), HORIZONTAL_ALIGNMENT_LEFT, tile.size.x - 86.0, 15, Color(0.88, 0.88, 0.82, alpha))


## L'image de l'objet (interface/icones/, rendue depuis sa forme), tournée d'un quart de tour si
## elle tient mieux ainsi dans la tuile. Faux s'il n'y a pas d'image : le petit dessin sert alors.
func _draw_image(type: String, r: Rect2, a: float) -> bool:
	var tex := Interface.icone(type)
	if tex == null:
		return false
	var s := tex.get_size()
	var tourne := (s.y > s.x * 1.25 and r.size.x > r.size.y * 1.25) or (s.x > s.y * 1.25 and r.size.y > r.size.x * 1.25)
	var boite := Vector2(r.size.y, r.size.x) if tourne else r.size
	var t := s * minf(boite.x / s.x, boite.y / s.y)
	if tourne:
		draw_set_transform(r.get_center(), -PI / 2.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-t * 0.5, t), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect(tex, Rect2(r.get_center() - t * 0.5, t), false, Color(1, 1, 1, a))
	return true


## Un sac : le corps, le rabat, la poche avant, les bretelles.
func _draw_bag(type: String, r: Rect2, a: float) -> void:
	if _draw_image(type, r, a):
		return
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
	if _draw_image(type, r, a):
		return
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
			if not _draw_family(type, r, h, c, a):
				draw_rect(_part(r, h, 0.15, 0.2, 0.7, 0.8), c)


## Polygone donné en (u, v) de la tuile : u le long de l'objet, v en travers.
func _poly(r: Rect2, h: bool, uv: Array, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, uv.size(), 2):
		pts.append(_pt(r, h, float(uv[i]), float(uv[i + 1])))
	draw_colored_polygon(pts, c)


func _rond(r: Rect2, h: bool, u: float, v: float, rayon: float, c: Color) -> void:
	draw_circle(_pt(r, h, u, v), rayon * minf(r.size.x, r.size.y), c)


## Les silhouettes par famille : une bouteille a un goulot, un outil un manche et une tête, un
## vêtement des manches… Renvoie faux si le genre n'a pas de famille (un simple pavé le dessine).
func _draw_family(type: String, r: Rect2, h: bool, c: Color, a: float) -> bool:
	var bois := Color(0.56, 0.4, 0.22, a)
	var fer := Color(0.62, 0.63, 0.66, a)
	var noir := Color(0.1, 0.1, 0.11, a)
	var white := Color(0.93, 0.93, 0.93, a)
	match type:
		"bouteille", "alcool", "filtre", "huile", "desinfectant", "reactif", "remede":
			draw_rect(_part(r, h, 0.05, 0.27, 0.6, 0.73), c)
			_poly(r, h, [0.6, 0.27, 0.74, 0.42, 0.74, 0.58, 0.6, 0.73], c.lightened(0.15))
			draw_rect(_part(r, h, 0.74, 0.42, 0.88, 0.58), c.lightened(0.15))
			draw_rect(_part(r, h, 0.88, 0.39, 0.97, 0.61), noir if type in ["alcool", "reactif", "huile"] else white)
			if type in ["alcool", "desinfectant", "reactif", "huile"]:
				draw_rect(_part(r, h, 0.2, 0.27, 0.45, 0.73), white)
		"conserve_ouverte", "boite_vide", "soda", "bocal", "bocal_legumes":
			draw_rect(_part(r, h, 0.12, 0.22, 0.78, 0.78), c)
			if type in ["bocal", "bocal_legumes"]:
				draw_rect(_part(r, h, 0.78, 0.2, 0.9, 0.8), Color(0.78, 0.6, 0.22, a))
			elif type == "soda":
				draw_rect(_part(r, h, 0.35, 0.22, 0.55, 0.78), white)
			else:
				draw_rect(_part(r, h, 0.7, 0.22, 0.78, 0.78), noir)
		"marteau", "hache", "pelle", "pied_de_biche":
			draw_rect(_part(r, h, 0.04, 0.45, 0.82, 0.55), c if type == "pied_de_biche" else bois)
			match type:
				"marteau":
					draw_rect(_part(r, h, 0.76, 0.22, 0.95, 0.78), fer.darkened(0.4))
				"hache":
					_poly(r, h, [0.72, 0.55, 0.74, 0.12, 0.97, 0.05, 0.94, 0.55], fer.darkened(0.3))
				"pelle":
					_poly(r, h, [0.68, 0.2, 0.9, 0.2, 0.98, 0.5, 0.9, 0.8, 0.68, 0.8], fer.darkened(0.25))
					draw_rect(_part(r, h, 0.0, 0.34, 0.07, 0.66), bois.darkened(0.3))
				_:
					_poly(r, h, [0.8, 0.45, 0.93, 0.45, 0.97, 0.75, 0.9, 0.78, 0.88, 0.55, 0.8, 0.55], c)
		"couteau", "scie", "lance_couteau":
			draw_rect(_part(r, h, 0.04, 0.4, 0.34 if type != "lance_couteau" else 0.7, 0.6), noir if type == "couteau" else bois)
			if type == "scie":
				_poly(r, h, [0.3, 0.2, 0.97, 0.36, 0.97, 0.62, 0.3, 0.8], fer)
			else:
				var u0 := 0.34 if type == "couteau" else 0.7
				_poly(r, h, [u0, 0.36, 0.86, 0.36, 0.98, 0.56, u0, 0.64], fer)
		"baton", "lance", "canne", "torche", "batte_cloutee":
			draw_rect(_part(r, h, 0.03, 0.46, 0.97, 0.54), c)
			if type == "lance":
				_poly(r, h, [0.86, 0.42, 0.99, 0.5, 0.86, 0.58], Color(0.85, 0.75, 0.55, a))
			elif type == "torche":
				draw_rect(_part(r, h, 0.74, 0.34, 0.97, 0.66), noir)
			elif type == "batte_cloutee":
				_poly(r, h, [0.4, 0.44, 0.97, 0.32, 0.97, 0.68, 0.4, 0.56], c)
				for u: float in [0.62, 0.74, 0.86]:
					draw_rect(_part(r, h, u, 0.2, u + 0.03, 0.8), fer)
			elif type == "canne":
				_rond(r, h, 0.16, 0.6, 0.09, fer.darkened(0.4))
		"planche":
			draw_rect(_part(r, h, 0.03, 0.3, 0.97, 0.7), c)
			draw_rect(_part(r, h, 0.08, 0.44, 0.92, 0.47), c.darkened(0.2))
		"fusil":
			_poly(r, h, [0.03, 0.3, 0.3, 0.42, 0.42, 0.42, 0.42, 0.6, 0.3, 0.62, 0.03, 0.72], Color(0.4, 0.24, 0.12, a))
			draw_rect(_part(r, h, 0.4, 0.42, 0.98, 0.52), noir.lightened(0.12))
			draw_rect(_part(r, h, 0.4, 0.52, 0.68, 0.6), Color(0.4, 0.24, 0.12, a))
		"pistolet":
			draw_rect(_part(r, h, 0.12, 0.25, 0.9, 0.5), noir.lightened(0.15))
			_poly(r, h, [0.14, 0.5, 0.4, 0.5, 0.32, 0.9, 0.08, 0.9], Color(0.3, 0.2, 0.12, a))
		"lampe":
			draw_rect(_part(r, h, 0.06, 0.38, 0.66, 0.62), noir.lightened(0.15))
			_poly(r, h, [0.66, 0.38, 0.8, 0.26, 0.94, 0.26, 0.94, 0.74, 0.8, 0.74, 0.66, 0.62], noir.lightened(0.15))
			draw_rect(_part(r, h, 0.9, 0.28, 0.96, 0.72), Color(1.0, 0.95, 0.7, a))
		"veste", "pull", "blouson_cuir", "impermeable":
			_poly(r, false, [0.1, 0.3, 0.72, 0.3, 0.9, 0.08, 1.0, 0.24, 0.8, 0.42, 0.8, 0.58, 1.0, 0.76, 0.9, 0.92, 0.72, 0.7, 0.1, 0.7], c.lightened(0.12))
			draw_rect(_part(r, false, 0.1, 0.485, 0.8, 0.515), c.darkened(0.3) if type != "pull" else c.lightened(0.12))
		"jean_epais":
			_poly(r, false, [0.05, 0.22, 0.95, 0.22, 0.95, 0.78, 0.05, 0.78, 0.05, 0.54, 0.7, 0.5, 0.05, 0.46], c.lightened(0.15))
		"bottes":
			for v: float in [0.08, 0.54]:
				_poly(r, false, [0.05, v, 0.9, v, 0.9, v + 0.2, 0.3, v + 0.22, 0.28, v + 0.38, 0.05, v + 0.38], c.lightened(0.15))
		"bonnet", "casque":
			_rond(r, h, 0.5, 0.5, 0.36, c.lightened(0.1))
			draw_rect(_part(r, false, 0.14, 0.12, 0.32, 0.88) if type == "bonnet" else _part(r, false, 0.34, 0.5, 0.56, 0.9), c.lightened(0.3) if type == "bonnet" else noir)
		"lunettes":
			for v: float in [0.3, 0.7]:
				draw_arc(_pt(r, false, 0.5, v), 0.16 * minf(r.size.x, r.size.y), 0.0, TAU, 14, white, 1.5)
		"gants":
			for v: float in [0.1, 0.55]:
				draw_rect(_part(r, false, 0.12, v, 0.85, v + 0.34), c)
				draw_rect(_part(r, false, 0.12, v, 0.3, v + 0.34), c.darkened(0.3))
		"pomme", "tomate", "chou", "pomme_de_terre", "pdt_cuite":
			_rond(r, h, 0.5, 0.5, 0.33 if type != "chou" else 0.4, c.lightened(0.08))
			if type in ["pomme", "tomate"]:
				draw_rect(_part(r, false, 0.82, 0.46, 0.95, 0.54), Color(0.25, 0.45, 0.18, a))
		"baies", "noisettes", "chataignes", "chataignes_grillees", "haricots", "charbon", "legumes":
			for p: Vector2 in [Vector2(0.3, 0.35), Vector2(0.6, 0.3), Vector2(0.45, 0.6), Vector2(0.72, 0.62), Vector2(0.25, 0.7)]:
				_rond(r, h, p.x, p.y, 0.14, c.lightened(0.18))
		"cepe", "amanite":
			draw_rect(_part(r, false, 0.1, 0.4, 0.55, 0.6), white.darkened(0.1))
			_poly(r, false, [0.5, 0.1, 0.78, 0.2, 0.9, 0.5, 0.78, 0.8, 0.5, 0.9], c.lightened(0.1))
		"carotte":
			_poly(r, h, [0.05, 0.5, 0.75, 0.34, 0.75, 0.66], c)
			draw_rect(_part(r, h, 0.75, 0.42, 0.97, 0.58), Color(0.25, 0.45, 0.18, a))
		"cle":
			draw_arc(_pt(r, h, 0.28, 0.5), 0.16 * minf(r.size.x, r.size.y), 0.0, TAU, 12, c, 2.0)
			draw_rect(_part(r, h, 0.42, 0.46, 0.92, 0.54), c)
			draw_rect(_part(r, h, 0.74, 0.54, 0.8, 0.7), c)
			draw_rect(_part(r, h, 0.86, 0.54, 0.92, 0.66), c)
		"livre", "notes":
			draw_rect(_part(r, h, 0.12, 0.15, 0.88, 0.85), c)
			if type == "livre":
				draw_rect(_part(r, h, 0.12, 0.15, 0.88, 0.24), c.darkened(0.3))
				draw_rect(_part(r, h, 0.55, 0.4, 0.75, 0.7), Color(0.78, 0.6, 0.22, a))
			else:
				for u: float in [0.3, 0.45, 0.6, 0.75]:
					draw_rect(_part(r, false, u, 0.25, u + 0.04, 0.75), Color(0.2, 0.2, 0.3, a))
		"corde", "tuyau", "fil_fer", "ruban", "collet":
			draw_arc(r.get_center(), 0.3 * minf(r.size.x, r.size.y), 0.0, TAU, 20, c.lightened(0.15), 1.5 if type in ["fil_fer", "collet"] else 5.0)
		"viande", "viande_cuite", "viande_salee", "viande_sechee":
			_poly(r, h, [0.12, 0.4, 0.35, 0.2, 0.7, 0.22, 0.9, 0.45, 0.8, 0.75, 0.4, 0.82, 0.15, 0.65], c.lightened(0.1))
			_rond(r, h, 0.6, 0.48, 0.07, white)
		"poisson", "poisson_cuit", "poisson_fume":
			_poly(r, h, [0.22, 0.5, 0.4, 0.3, 0.75, 0.3, 0.95, 0.5, 0.75, 0.7, 0.4, 0.7], c.lightened(0.12))
			_poly(r, h, [0.24, 0.5, 0.04, 0.25, 0.04, 0.75], c.darkened(0.1))
		"seau", "casserole", "casserole_eau", "soupe", "ragout", "riz_cuit":
			_poly(r, false, [0.12, 0.22, 0.7, 0.14, 0.7, 0.72 if type != "seau" else 0.86, 0.12, 0.64 if type != "seau" else 0.78], Color(0.4, 0.4, 0.42, a) if type != "seau" else c)
			if type != "seau":
				draw_rect(_part(r, false, 0.56, 0.72, 0.64, 1.0), noir)
				draw_rect(_part(r, false, 0.7, 0.14, 0.78, 0.72), c)
		"essence", "bidon", "jerrican", "jerrican_eau":
			draw_rect(_part(r, false, 0.08, 0.18, 0.74, 0.82), c)
			draw_rect(_part(r, false, 0.74, 0.22, 0.9, 0.3), c)
			draw_rect(_part(r, false, 0.84, 0.22, 0.92, 0.6), c)
			draw_rect(_part(r, false, 0.74, 0.52, 0.9, 0.6), c)
			draw_rect(_part(r, false, 0.74, 0.7, 0.86, 0.82), noir)
		"radio":
			draw_rect(_part(r, h, 0.1, 0.25, 0.9, 0.8), c.lightened(0.12))
			_rond(r, h, 0.32, 0.52, 0.16, noir)
			draw_rect(_part(r, h, 0.55, 0.34, 0.82, 0.46), white.darkened(0.15))
		"montre":
			draw_rect(_part(r, h, 0.05, 0.42, 0.95, 0.58), Color(0.3, 0.2, 0.12, a))
			_rond(r, h, 0.5, 0.5, 0.22, c)
			_rond(r, h, 0.5, 0.5, 0.15, white)
		"pain":
			_poly(r, h, [0.08, 0.5, 0.2, 0.3, 0.8, 0.3, 0.92, 0.5, 0.8, 0.7, 0.2, 0.7], c)
			for u: float in [0.32, 0.5, 0.68]:
				draw_rect(_part(r, h, u, 0.36, u + 0.04, 0.64), c.lightened(0.4))
		"groupe":
			# Un moteur noir et son réservoir dans un cadre de tubes.
			draw_rect(_part(r, true, 0.12, 0.3, 0.88, 0.86), c, false, 3.0)
			draw_rect(_part(r, true, 0.22, 0.42, 0.56, 0.8), noir)
			draw_rect(_part(r, true, 0.6, 0.5, 0.8, 0.8), fer)
			draw_rect(_part(r, true, 0.28, 0.34, 0.5, 0.42), Color(0.7, 0.12, 0.1, a))
		"alarme":
			# Trois boîtes pendues à une ficelle.
			draw_rect(_part(r, true, 0.06, 0.32, 0.94, 0.36), Color(0.72, 0.63, 0.42, a))
			for i in 3:
				draw_rect(_part(r, true, 0.16 + 0.26 * float(i), 0.36, 0.32 + 0.26 * float(i), 0.82), fer.darkened(0.12 * float(i)))
		"bache", "tissu":
			# Plié en quatre : un pli au milieu, un coin rabattu.
			draw_rect(_part(r, true, 0.14, 0.34, 0.86, 0.8), c)
			draw_rect(_part(r, true, 0.14, 0.55, 0.86, 0.59), c.darkened(0.35))
			_poly(r, true, [0.66, 0.34, 0.86, 0.34, 0.86, 0.5], c.lightened(0.3))
		"centrifugeuse":
			draw_rect(_part(r, true, 0.16, 0.4, 0.84, 0.86), c)
			draw_rect(_part(r, true, 0.22, 0.3, 0.78, 0.42), noir)
			_rond(r, true, 0.7, 0.68, 0.05, Color(0.2, 0.8, 0.3, a))
		_:
			return _draw_small(type, r, c, a)
	return true


## Les petits objets : chacun sa silhouette, dessinée droite dans la tuile (u de gauche à
## droite, v de haut en bas). Renvoie faux si le genre n'en a pas.
func _draw_small(type: String, r: Rect2, c: Color, a: float) -> bool:
	var bois := Color(0.56, 0.4, 0.22, a)
	var fer := Color(0.62, 0.63, 0.66, a)
	var noir := Color(0.1, 0.1, 0.11, a)
	var white := Color(0.93, 0.93, 0.93, a)
	var rouge := Color(0.75, 0.2, 0.15, a)
	var laiton := Color(0.8, 0.62, 0.25, a)
	var vert := Color(0.3, 0.55, 0.22, a)
	var epais := maxf(1.5, minf(r.size.x, r.size.y) * 0.07)
	match type:
		"barre":
			draw_rect(_part(r, true, 0.1, 0.36, 0.9, 0.66), c)
			draw_rect(_part(r, true, 0.1, 0.36, 0.2, 0.66), c.darkened(0.35))
			draw_rect(_part(r, true, 0.8, 0.36, 0.9, 0.66), c.darkened(0.35))
			draw_rect(_part(r, true, 0.3, 0.45, 0.7, 0.57), c.lightened(0.45))
		"riz", "croquettes":
			# Un sac : le haut replié, une étiquette.
			_poly(r, true, [0.22, 0.22, 0.78, 0.22, 0.84, 0.92, 0.16, 0.92], c)
			draw_rect(_part(r, true, 0.2, 0.12, 0.8, 0.24), c.darkened(0.3))
			if type == "riz":
				draw_rect(_part(r, true, 0.3, 0.45, 0.7, 0.72), rouge)
				draw_rect(_part(r, true, 0.36, 0.55, 0.64, 0.6), white)
			else:
				# Un os.
				draw_rect(_part(r, true, 0.34, 0.54, 0.66, 0.62), white)
				for u: float in [0.32, 0.68]:
					for v: float in [0.52, 0.64]:
						_rond(r, true, u, v, 0.06, white)
		"plantain":
			for f: Array in [[0.3, -0.5], [0.5, 0.0], [0.7, 0.5]]:
				var u := float(f[0])
				var p := float(f[1]) * 0.16
				_poly(r, true, [0.5, 0.92, u - 0.13 + p, 0.5, u + p * 1.6, 0.1, u + 0.13 + p, 0.5], vert.darkened(absf(float(f[1])) * 0.3))
				draw_line(_pt(r, true, 0.5, 0.92), _pt(r, true, u + p * 1.6, 0.16), vert.lightened(0.35), 1.0)
		"bandes", "bandes_sales":
			for i in 3:
				var v := 0.24 + 0.2 * float(i)
				draw_rect(_part(r, true, 0.1 + 0.05 * float(i), v, 0.82 + 0.05 * float(i), v + 0.15), c.darkened(0.12 * float(i)))
			if type == "bandes_sales":
				_rond(r, true, 0.45, 0.42, 0.11, Color(0.4, 0.1, 0.08, a))
				_rond(r, true, 0.62, 0.66, 0.07, Color(0.4, 0.1, 0.08, a))
		"thermometre":
			draw_line(_pt(r, true, 0.22, 0.8), _pt(r, true, 0.82, 0.18), white, epais * 1.4)
			draw_line(_pt(r, true, 0.22, 0.8), _pt(r, true, 0.5, 0.51), rouge, epais * 0.6)
			_rond(r, true, 0.2, 0.82, 0.09, rouge)
		"antidouleur":
			draw_rect(_part(r, true, 0.14, 0.24, 0.86, 0.78), fer)
			for i in 3:
				for j in 2:
					_rond(r, true, 0.3 + 0.2 * float(i), 0.39 + 0.24 * float(j), 0.075, white)
		"attelle":
			for u: float in [0.3, 0.58]:
				draw_rect(_part(r, true, u, 0.08, u + 0.14, 0.94), bois)
			for v: float in [0.24, 0.5, 0.76]:
				draw_rect(_part(r, true, 0.22, v - 0.03, 0.8, v + 0.03), white)
		"ouvre_boite":
			draw_line(_pt(r, true, 0.3, 0.38), _pt(r, true, 0.86, 0.2), noir, epais * 1.6)
			draw_line(_pt(r, true, 0.3, 0.5), _pt(r, true, 0.86, 0.72), noir, epais * 1.6)
			_rond(r, true, 0.28, 0.44, 0.17, fer)
			_rond(r, true, 0.28, 0.44, 0.07, noir)
			draw_rect(_part(r, true, 0.1, 0.62, 0.3, 0.8), fer.darkened(0.2))
		"cigarettes":
			for u: float in [0.4, 0.54]:
				draw_rect(_part(r, true, u, 0.1, u + 0.1, 0.4), white)
				draw_rect(_part(r, true, u, 0.1, u + 0.1, 0.18), Color(0.85, 0.55, 0.25, a))
			draw_rect(_part(r, true, 0.26, 0.3, 0.74, 0.92), c)
			draw_rect(_part(r, true, 0.26, 0.3, 0.74, 0.44), white)
		"briquet":
			draw_rect(_part(r, true, 0.36, 0.42, 0.66, 0.92), c)
			draw_rect(_part(r, true, 0.36, 0.3, 0.66, 0.42), fer)
			_rond(r, true, 0.58, 0.3, 0.06, noir)
			_poly(r, true, [0.44, 0.3, 0.38, 0.17, 0.46, 0.04, 0.54, 0.18], Color(1.0, 0.75, 0.2, a))
		"telephone":
			draw_rect(_part(r, true, 0.3, 0.08, 0.7, 0.92), noir.lightened(0.12))
			draw_rect(_part(r, true, 0.34, 0.16, 0.66, 0.74), Color(0.35, 0.45, 0.55, a))
			_rond(r, true, 0.5, 0.83, 0.04, fer)
		"clous":
			draw_rect(_part(r, true, 0.12, 0.42, 0.62, 0.86), c)
			draw_rect(_part(r, true, 0.12, 0.42, 0.62, 0.52), c.darkened(0.3))
			for i in 3:
				var de := _pt(r, true, 0.5 + 0.12 * float(i), 0.84 - 0.06 * float(i))
				var vers := _pt(r, true, 0.72 + 0.08 * float(i), 0.2 + 0.05 * float(i))
				draw_line(de, vers, fer, epais)
				draw_circle(vers, epais * 1.1, fer.lightened(0.2))
		"fil":
			draw_rect(_part(r, true, 0.24, 0.3, 0.62, 0.74), c.lightened(0.1))
			for v: float in [0.38, 0.5, 0.62]:
				draw_line(_pt(r, true, 0.24, v), _pt(r, true, 0.62, v + 0.05), c.darkened(0.3), 1.0)
			draw_rect(_part(r, true, 0.18, 0.22, 0.68, 0.3), bois)
			draw_rect(_part(r, true, 0.18, 0.74, 0.68, 0.82), bois)
			draw_line(_pt(r, true, 0.6, 0.92), _pt(r, true, 0.9, 0.12), fer.lightened(0.2), epais * 0.7)
		"balles", "cartouches":
			draw_rect(_part(r, true, 0.1, 0.4, 0.58, 0.88), c)
			draw_rect(_part(r, true, 0.1, 0.4, 0.58, 0.52), c.darkened(0.3))
			for i in 2:
				var u := 0.66 + 0.15 * float(i)
				if type == "balles":
					draw_rect(_part(r, true, u, 0.48, u + 0.1, 0.88), laiton)
					_poly(r, true, [u, 0.48, u + 0.05, 0.3, u + 0.1, 0.48], Color(0.72, 0.45, 0.3, a))
				else:
					draw_rect(_part(r, true, u, 0.36, u + 0.11, 0.76), rouge)
					draw_rect(_part(r, true, u, 0.76, u + 0.11, 0.88), laiton)
		"echantillon":
			for i in 3:
				var u := 0.22 + 0.21 * float(i)
				draw_rect(_part(r, true, u, 0.2, u + 0.13, 0.9), Color(0.75, 0.85, 0.9, a * 0.7))
				draw_rect(_part(r, true, u, 0.5, u + 0.13, 0.9), Color(0.55, 0.06, 0.08, a))
				draw_rect(_part(r, true, u - 0.015, 0.12, u + 0.145, 0.22), c)
		"graines_carotte", "graines_chou", "graines_tomate":
			# Un sachet de papier, le légume dessiné dessus.
			draw_rect(_part(r, true, 0.22, 0.12, 0.78, 0.9), Color(0.86, 0.82, 0.7, a))
			draw_rect(_part(r, true, 0.22, 0.12, 0.78, 0.24), Color(0.6, 0.55, 0.42, a))
			if type == "graines_carotte":
				_poly(r, true, [0.4, 0.44, 0.6, 0.44, 0.5, 0.82], Color(0.9, 0.5, 0.12, a))
				_poly(r, true, [0.42, 0.44, 0.5, 0.3, 0.58, 0.44], vert)
			elif type == "graines_chou":
				_rond(r, true, 0.5, 0.58, 0.19, vert)
				_rond(r, true, 0.5, 0.58, 0.1, vert.lightened(0.3))
			else:
				_rond(r, true, 0.5, 0.6, 0.17, rouge)
				_poly(r, true, [0.4, 0.42, 0.5, 0.5, 0.6, 0.42, 0.5, 0.38], vert)
		"sel":
			draw_rect(_part(r, true, 0.28, 0.26, 0.72, 0.92), white)
			draw_rect(_part(r, true, 0.28, 0.48, 0.72, 0.72), Color(0.2, 0.35, 0.6, a))
			draw_rect(_part(r, true, 0.26, 0.18, 0.74, 0.28), Color(0.2, 0.35, 0.6, a))
			_poly(r, true, [0.6, 0.18, 0.72, 0.06, 0.74, 0.18], fer)
		"lapin":
			# Couché sur le flanc : le corps, la tête, les longues oreilles, les pattes.
			_poly(r, true, [0.12, 0.62, 0.2, 0.44, 0.45, 0.36, 0.66, 0.42, 0.74, 0.6, 0.6, 0.74, 0.25, 0.76], c)
			_rond(r, true, 0.78, 0.48, 0.12, c.lightened(0.06))
			_poly(r, true, [0.74, 0.4, 0.6, 0.14, 0.68, 0.12, 0.8, 0.38], c.darkened(0.15))
			_poly(r, true, [0.8, 0.38, 0.76, 0.1, 0.84, 0.1, 0.86, 0.4], c)
			draw_rect(_part(r, true, 0.24, 0.72, 0.5, 0.82), c.darkened(0.15))
			_rond(r, true, 0.12, 0.6, 0.05, white)
			_rond(r, true, 0.83, 0.46, 0.018, noir)
		"hamecon":
			draw_line(_pt(r, true, 0.62, 0.14), _pt(r, true, 0.62, 0.62), fer, epais)
			draw_arc(_pt(r, true, 0.45, 0.62), 0.17 * minf(r.size.x, r.size.y), 0.0, PI, 10, fer, epais)
			draw_line(_pt(r, true, 0.28, 0.62), _pt(r, true, 0.28, 0.46), fer, epais)
			draw_line(_pt(r, true, 0.28, 0.46), _pt(r, true, 0.37, 0.56), fer, epais)
			draw_arc(_pt(r, true, 0.62, 0.11), epais * 1.2, 0.0, TAU, 8, fer, epais * 0.7)
		"vers":
			for i in 3:
				var pts := PackedVector2Array()
				for k in 9:
					var u := 0.12 + 0.76 * float(k) / 8.0
					pts.append(_pt(r, true, u, 0.3 + 0.2 * float(i) + 0.07 * sin(float(k) * 1.5 + float(i) * 2.0)))
				draw_polyline(pts, c.darkened(0.12 * float(i)), epais * 1.2)
		"savon":
			draw_rect(_part(r, true, 0.16, 0.42, 0.8, 0.82), c)
			draw_rect(_part(r, true, 0.24, 0.5, 0.72, 0.74), c.lightened(0.25))
			_rond(r, true, 0.7, 0.3, 0.08, Color(0.85, 0.92, 0.98, a * 0.8))
			_rond(r, true, 0.55, 0.2, 0.05, Color(0.85, 0.92, 0.98, a * 0.8))
			_rond(r, true, 0.84, 0.2, 0.035, Color(0.85, 0.92, 0.98, a * 0.8))
		"buche":
			draw_rect(_part(r, true, 0.24, 0.14, 0.76, 0.92), c)
			for u: float in [0.36, 0.52, 0.66]:
				draw_line(_pt(r, true, u, 0.3), _pt(r, true, u + 0.02, 0.88), c.darkened(0.35), 1.0)
			_rond(r, true, 0.5, 0.17, 0.26, Color(0.8, 0.66, 0.42, a))
			draw_arc(_pt(r, true, 0.5, 0.17), 0.14 * minf(r.size.x, r.size.y), 0.0, TAU, 12, bois.darkened(0.2), 1.0)
			_rond(r, true, 0.5, 0.17, 0.04, bois.darkened(0.3))
		_:
			return false
	return true


## Point de la tuile : u le long de l'objet (0 = bas ou gauche), v en travers.
func _pt(r: Rect2, horizontal: bool, u: float, v: float) -> Vector2:
	if horizontal:
		return r.position + Vector2(u, v) * r.size
	return r.position + Vector2(v, 1.0 - u) * r.size


func _part(r: Rect2, horizontal: bool, u0: float, v0: float, u1: float, v1: float) -> Rect2:
	var a := _pt(r, horizontal, u0, v0)
	var b := _pt(r, horizontal, u1, v1)
	return Rect2(a, b - a).abs()


# --- Le panneau de santé ---
# Une silhouette, à la place de l'établi quand on clique sur « SANTÉ ». Chaque partie du corps
# dit son état en mots ; on soigne en y glissant un objet de soin, ou par clic droit.
# Les règles sont dans sim/wounds.gd ; ici on ne fait que montrer et demander à l'hôte.

const C_SANTE := {
	"": Color(0.27, 0.28, 0.28), "bleu": Color(0.36, 0.34, 0.52), "plaie": Color(0.62, 0.33, 0.27),
	"sang": Color(0.78, 0.13, 0.1), "pansement": Color(0.86, 0.85, 0.77), "pansement_sale": Color(0.56, 0.45, 0.28),
	"infecte": Color(0.62, 0.64, 0.2), "os": Color(0.56, 0.32, 0.62), "attelle": Color(0.66, 0.54, 0.36),
}

var _sante := false              # le panneau de santé est affiché à la place de l'établi
var _sante_qui := 0              # qui l'on regarde : 0 = soi, sinon l'id réseau d'un joueur tout près


## Vrai si le panneau de santé est à l'écran (un meuble ouvert prend toute la colonne).
func sante_open() -> bool:
	return _sante and not _savoir and not _fouille()


## Affiche ou cache le panneau de santé (aussi appelé par les tests).
func show_sante(on: bool, qui := 0) -> void:
	_sante = on
	_savoir = false
	_sante_qui = qui
	_working = false
	queue_redraw()


## La colonne de droite, là où est l'établi.
func _sante_col() -> Rect2:
	var p := _panel_rect()
	return Rect2(Vector2(p.end.x - PAD - BENCH_W, _origin().y), Vector2(BENCH_W, p.end.y - PAD - _origin().y))


## Les deux titres de la colonne, qui servent d'onglets : [établi, santé].
func _sante_tabs() -> Array:
	var col := _sante_col()
	var y := _panel_rect().position.y + PAD - 4.0
	return [Rect2(col.position.x - 4.0, y, 86.0, 26.0), Rect2(col.end.x - 76.0, y, 80.0, 26.0)]


func sante_tab_center() -> Vector2:
	return (_sante_tabs()[1] as Rect2).get_center()


## Les joueurs qu'on peut soigner : soi d'abord, puis ceux qui sont à portée de main.
func _sante_gens() -> Array:
	var out := [{"id": 0, "nom": "Toi"}]
	var proches: Dictionary = Net.status.get("proches", {})
	for id: int in proches:
		out.append({"id": id, "nom": str(proches[id].get("nom", "?"))})
	return out


func _sante_gens_rect(index: int) -> Rect2:
	var col := _sante_col()
	return Rect2(col.position + Vector2(index * 80.0, 0.0), Vector2(76.0, 22.0))


## Le corps qu'on regarde : le sien, ou celui d'un joueur tout près (ce que l'hôte en montre).
func _sante_body() -> Dictionary:
	var proches: Dictionary = Net.status.get("proches", {})
	if _sante_qui != 0 and proches.has(_sante_qui):
		return proches[_sante_qui].get("corps", {})
	_sante_qui = 0
	return Net.status.get("corps", {})


## À qui va le soin : l'id réseau de celui qu'on regarde.
func _sante_cible() -> int:
	return _sante_qui if _sante_qui != 0 else Net.my_id()


## Les formes de la silhouette, vue comme dans un miroir : le bras gauche est à gauche.
func _sante_shapes() -> Dictionary:
	var col := _sante_col()
	var c := Vector2(col.get_center().x, col.position.y + (34.0 if _sante_gens().size() > 1 else 10.0))
	var formes := {}
	for part: String in SILHOUETTE:
		var trace: Array = SILHOUETTE[part]
		var pts := PackedVector2Array()
		if part in ["tete", "cou", "torse"]:
			for p: Vector2 in trace:
				pts.append(p)
			for n in range(trace.size() - 1, -1, -1):    # l'autre moitié, en miroir
				if (trace[n] as Vector2).x > 0.01:
					pts.append(Vector2(-(trace[n] as Vector2).x, (trace[n] as Vector2).y))
			formes[part] = _sante_lisse(pts, c, 1.0)
		else:
			for p: Vector2 in trace:
				pts.append(p)
			formes[part + "_g"] = _sante_lisse(pts, c, -1.0)
			formes[part + "_d"] = _sante_lisse(pts, c, 1.0)
	return formes


## Le contour de chaque partie du corps, vue de face : la moitié droite, en points d'écran
## depuis le sommet du crâne. Les membres sont tracés en entier.
const SILHOUETTE := {
	"tete": [Vector2(0, 0), Vector2(9, 1.5), Vector2(15.5, 8), Vector2(17, 18), Vector2(16, 28), Vector2(12, 38), Vector2(6, 44.5), Vector2(0, 46)],
	"cou": [Vector2(0, 47), Vector2(8, 45), Vector2(9, 52), Vector2(13, 57), Vector2(24, 61), Vector2(0, 62)],
	"torse": [Vector2(0, 63), Vector2(22, 62.5), Vector2(33, 66), Vector2(38, 76), Vector2(37, 92), Vector2(33, 108), Vector2(29, 124), Vector2(29, 138), Vector2(32, 151), Vector2(32, 160), Vector2(16, 164), Vector2(0, 168)],
	"bras": [Vector2(36, 67), Vector2(45, 70), Vector2(51, 79), Vector2(53, 94), Vector2(55, 108), Vector2(60, 122), Vector2(63, 138), Vector2(64, 152), Vector2(56, 154), Vector2(51, 140), Vector2(46, 124), Vector2(42, 110), Vector2(39.5, 94), Vector2(40, 78)],
	"main": [Vector2(56, 156), Vector2(64, 154.5), Vector2(69, 162), Vector2(71, 172), Vector2(69, 183), Vector2(64, 189), Vector2(59, 184), Vector2(57, 175), Vector2(52, 176), Vector2(51, 168)],
	"jambe": [Vector2(2, 169), Vector2(16, 166), Vector2(32, 163), Vector2(34, 180), Vector2(32, 202), Vector2(27, 224), Vector2(27, 242), Vector2(25, 262), Vector2(20, 286), Vector2(11, 286), Vector2(9, 264), Vector2(8, 244), Vector2(9, 226), Vector2(5, 202)],
	"pied": [Vector2(10, 288.5), Vector2(21, 288.5), Vector2(24, 296), Vector2(30, 305), Vector2(27, 311), Vector2(14, 311), Vector2(9, 304)],
}


## Un contour adouci (courbe de Catmull-Rom par ses points), posé à l'écran. "sens" -1 : en miroir.
func _sante_lisse(trace: PackedVector2Array, c: Vector2, sens: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := trace.size()
	for i in n:
		for t: float in [0.0, 0.25, 0.5, 0.75]:
			var p := trace[i].cubic_interpolate(trace[(i + 1) % n], trace[(i - 1 + n) % n], trace[(i + 2) % n], t)
			out.append(c + Vector2(p.x * sens, p.y))
	return out


## La partie du corps sous le curseur ("" si aucune). On vise large : la main est petite.
func _sante_part_at(pos: Vector2) -> String:
	if not sante_open():
		return ""
	var formes := _sante_shapes()
	for part: String in formes:
		if Geometry2D.is_point_in_polygon(pos, formes[part]):
			return part
	var best := ""
	var dmin := 14.0
	for part: String in formes:
		var pts: PackedVector2Array = formes[part]
		for i in pts.size():
			var d := Geometry2D.get_closest_point_to_segment(pos, pts[i], pts[(i + 1) % pts.size()]).distance_to(pos)
			if d < dmin:
				dmin = d
				best = part
	return best


## Centre d'une partie de la silhouette à l'écran (utile aux tests).
func sante_part_center(part: String) -> Vector2:
	var pts: PackedVector2Array = _sante_shapes()[part]
	var somme := Vector2.ZERO
	for p: Vector2 in pts:
		somme += p
	return somme / float(pts.size())


## Le milieu du haut (ou du bas) d'un membre.
func _sante_bout(pts: PackedVector2Array, en_bas: bool) -> Vector2:
	var y0 := INF
	var y1 := -INF
	for p: Vector2 in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var somme := Vector2.ZERO
	var n := 0
	for p: Vector2 in pts:
		if (en_bas and p.y > y1 - (y1 - y0) * 0.12) or (not en_bas and p.y < y0 + (y1 - y0) * 0.12):
			somme += p
			n += 1
	return somme / maxf(1.0, float(n))


## Clic gauche : changer d'onglet, choisir qui l'on regarde. Renvoie vrai si le clic est pris.
func _sante_press(pos: Vector2) -> bool:
	if _fouille():
		return false
	var onglets := _sante_tabs()
	if _savoir_tab().has_point(pos):
		show_savoir(true)
		return true
	if (onglets[1] as Rect2).has_point(pos) or (onglets[0] as Rect2).has_point(pos):
		show_sante((onglets[1] as Rect2).has_point(pos), _sante_qui)
		return true
	if _savoir:
		return _sante_col().has_point(pos)   # l'établi est caché dessous
	if not _sante:
		return false
	var gens := _sante_gens()
	if gens.size() > 1:
		for i in gens.size():
			if _sante_gens_rect(i).has_point(pos):
				_sante_qui = int(gens[i]["id"])
				queue_redraw()
				return true
	# Le reste de la colonne ne fait rien au clic gauche : l'établi est caché dessous.
	return _sante_col().has_point(pos)


## On lâche un objet sur la silhouette : s'il soigne, on demande à l'hôte. Renvoie vrai si
## l'objet a été lâché dans la colonne de santé (soigné ou non, il ne va pas ailleurs).
func _sante_drop(it: Dictionary, pos: Vector2) -> bool:
	if _savoir and not _fouille() and _sante_col().has_point(pos):
		return true   # rien à poser sur ce qu'on sait
	if not sante_open() or not _sante_col().has_point(pos) or it.get("slot", "") == "meuble":
		return false
	var soin: Dictionary = Wounds.care_of(it["type"], it.get("etat", {}))
	var part := _sante_part_at(pos)
	if soin.is_empty():
		Net.notice.emit("Ça ne soigne rien.")
	elif soin["action"] == "avaler" or part != "":
		Net.request("care", [int(it["uid"]), part, _sante_cible()])
		if Net.world != null:
			Net.world.sound("tissu")
	return true


## Clic droit sur une partie du corps : ce qu'on peut lui faire avec ce qu'on a sur soi.
func _sante_menu(pos: Vector2) -> bool:
	if not sante_open() or not _sante_col().has_point(pos):
		return false
	var part := _sante_part_at(pos)
	var corps := _sante_body()
	if part == "" or Wounds.on(corps, part).is_empty():
		queue_redraw()
		return true
	var o: Dictionary = Wounds.options(corps, part)
	var vus := {}
	for it: Dictionary in Net.inventory:
		var soin: Dictionary = Wounds.care_of(it["type"], it.get("etat", {}))
		var action: String = soin.get("action", "")
		if action == "" or action == "avaler" or vus.has(it["type"]):
			continue
		var verbe := ""
		match action:
			"panser":
				if o["changer"]:
					verbe = "Changer le pansement"
				elif o["panser"]:
					verbe = "Panser"
			"nettoyer":
				verbe = "Nettoyer" if o["nettoyer"] else ""
			"recoudre":
				verbe = "Recoudre" if o["recoudre"] else ""
			"attelle":
				verbe = "Poser l'attelle" if o["attelle"] else ""
			"garrot":
				verbe = "Serrer un garrot" if o["garrot"] else ""
		if verbe == "":
			continue
		vus[it["type"]] = true
		var avec := str(Items.TYPES[it["type"]]["court"]).to_lower()
		_menu.append({"label": verbe if action in ["recoudre", "attelle", "garrot"] else "%s : %s" % [verbe, avec], "action": "soin|care|%d|%s" % [int(it["uid"]), part]})
	if o["retirer_pansement"]:
		_menu.append({"label": "Retirer le pansement", "action": "soin|uncare|pansement|" + part})
	if o["retirer_garrot"]:
		_menu.append({"label": "Desserrer le garrot", "action": "soin|uncare|garrot|" + part})
	if o["retirer_eclat"]:
		_menu.append({"label": "Ôter l'éclat de verre", "action": "soin|uncare|eclat|" + part})
	if o["retirer_attelle"]:
		_menu.append({"label": "Défaire l'attelle", "action": "soin|uncare|attelle|" + part})
	if _menu.is_empty():
		_menu.append({"label": "Rien sur toi pour soigner ça", "action": "soin|rien"})
	_menu_item = {}
	_menu_pos = Vector2(minf(pos.x, size.x - MENU_W - 4.0), minf(pos.y, size.y - _menu.size() * MENU_ROW - 4.0))
	queue_redraw()
	return true


## Une ligne du menu de santé a été choisie.
func _sante_run(action: String) -> void:
	var m := action.split("|")
	if m.size() != 4:
		return
	if m[1] == "care":
		Net.request("care", [int(m[2]), m[3], _sante_cible()])
	elif m[1] == "uncare":
		Net.request("uncare", [m[2], m[3], _sante_cible()])
	if Net.world != null:
		Net.world.sound("tissu")


func _sante_draw(titre_y: float) -> void:
	if _fouille():
		return
	var col := _sante_col()
	var onglets := _sante_tabs()
	var corps_moi: Dictionary = Net.status.get("corps", {})
	if not _sante:
		# L'établi est là : on ajoute seulement le second onglet, marqué de rouge s'il y a à soigner.
		_text("SANTÉ", Vector2(col.end.x - 58.0, titre_y), 16, C_DIM)
		if not (corps_moi.get("plaies", []) as Array).is_empty():
			draw_circle(Vector2(col.end.x - 68.0, titre_y - 5.0), 3.5, C_SANTE["sang"])
		return
	# On recouvre l'établi, titres compris.
	var fond := Rect2(Vector2(col.position.x - 8.0, _panel_rect().position.y + 4.0), Vector2(col.size.x + 16.0, _panel_rect().size.y - 8.0))
	draw_rect(fond, Color(C_PANEL, 1.0))
	_text("ÉTABLI", Vector2(col.position.x, titre_y), 16, C_DIM)
	_text("SANTÉ", Vector2(col.end.x - 58.0, titre_y), 16, C_TEXT)
	draw_line(Vector2(col.end.x - 58.0, titre_y + 5.0), Vector2(col.end.x, titre_y + 5.0), C_TEXT, 1.0)
	var corps := _sante_body()
	var precis: bool = Net.status.get("precis", false)

	# Qui l'on regarde, s'il y a quelqu'un à portée de main.
	var gens := _sante_gens()
	if gens.size() > 1:
		for i in gens.size():
			var r := _sante_gens_rect(i)
			var choisi: bool = int(gens[i]["id"]) == _sante_qui
			draw_rect(r, C_CELL)
			draw_rect(r, C_TEXT if choisi else C_LINE, false, 1.0)
			draw_string(_font, r.position + Vector2(6.0, 16.0), gens[i]["nom"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10.0, 12, C_TEXT if choisi else C_DIM)

	# La silhouette : chaque partie prend la couleur de ce qu'on y voit.
	var formes := _sante_shapes()
	var vise := _sante_part_at(_mouse)
	var soin_tenu: Dictionary = Wounds.care_of(_drag["type"], _drag.get("etat", {})) if not _drag.is_empty() else {}
	for part: String in Wounds.PARTIES:
		var pts: PackedVector2Array = formes[part]
		var vu: String = Wounds.look(corps, part)
		draw_colored_polygon(pts, C_SANTE[vu])
		if vu == "attelle" or (vu != "" and Wounds.on(corps, part).any(func(w: Dictionary) -> bool: return w["attelle"])):
			# L'attelle : deux baguettes le long du membre.
			var haut := _sante_bout(pts, false)
			var bas := _sante_bout(pts, true)
			for dx: float in [-5.0, 5.0]:
				draw_line(haut + Vector2(dx, 4.0), bas + Vector2(dx, -4.0), Color(0.3, 0.22, 0.12), 2.5)
		var contour := pts.duplicate()
		contour.append(pts[0])
		var actif := part == vise
		draw_polyline(contour, C_TEXT if actif else Color(0.42, 0.43, 0.43), 2.0 if actif else 1.0, true)
		if actif and not soin_tenu.is_empty() and soin_tenu["action"] != "avaler":
			# On tient un soin au-dessus : vert s'il sert à quelque chose ici.
			var o: Dictionary = Wounds.options(corps, part)
			var sert: bool = (soin_tenu["action"] == "panser" and (o["panser"] or o["changer"])) or (soin_tenu["action"] != "panser" and o.get(soin_tenu["action"], false))
			draw_colored_polygon(pts, C_OK if sert else C_BAD)
	var pieds_y: float = _sante_bout(formes["pied_g"], true).y + 14.0
	_text("gauche", Vector2(col.get_center().x - 84.0, pieds_y), 13, C_DIM)
	_text("droite", Vector2(col.get_center().x + 48.0, pieds_y), 13, C_DIM)

	# L'état de chaque partie blessée, en mots.
	var y := pieds_y + 26.0
	var bas_max := col.end.y - 36.0
	# La plus grande écriture avec laquelle tout se lit.
	var petit := 14
	while petit > 11:
		var total := 0.0
		for part: String in Wounds.PARTIES:
			var t: String = Wounds.describe_part(corps, part, precis)
			if t != "":
				total += petit + 3.0 + _font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit).y + 5.0
		if y + total <= bas_max + 12.0:
			break
		petit -= 1
	var rien := true
	for part: String in Wounds.PARTIES:
		var texte: String = Wounds.describe_part(corps, part, precis)
		if texte == "":
			continue
		rien = false
		if y > bas_max:
			_text("…", Vector2(col.position.x, y), petit + 1, C_DIM)
			break
		var actif := part == vise
		_text(Wounds.NOMS[part], Vector2(col.position.x, y), petit + 1, C_TEXT)
		draw_rect(Rect2(col.position.x - 7.0, y - 9.0, 3.0, 9.0), C_SANTE[Wounds.look(corps, part)])
		y += petit + 3.0
		var h := _font.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit).y
		draw_multiline_string(_font, Vector2(col.position.x, y), texte, HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit, -1, C_TEXT if actif else C_DIM)
		y += h + 5.0
	if rien:
		_text("Aucune blessure." if _sante_qui == 0 else "Rien à soigner.", Vector2(col.position.x, y), 15, C_DIM)
	if float(corps.get("antidouleur", 0.0)) > 0.0:
		_text("Les comprimés endorment la douleur.", Vector2(col.position.x, col.end.y - 24.0), 13, C_DIM)
	_text("Glisser un soin sur la partie · clic droit", Vector2(col.position.x, col.end.y - 6.0), 13, C_DIM)



# --- Ce qu'on sait faire, et le moral : des mots, à la place de l'établi quand on l'a choisi ---

var _savoir := false             # l'encart des savoir-faire est affiché à la place de l'établi


## Le titre du milieu, entre ÉTABLI et SANTÉ, qui sert d'onglet.
func _savoir_tab() -> Rect2:
	var col := _sante_col()
	return Rect2(col.position.x + 102.0, _panel_rect().position.y + PAD - 4.0, 74.0, 26.0)


func savoir_tab_center() -> Vector2:
	return _savoir_tab().get_center()


## Affiche ou cache l'encart des savoir-faire (aussi appelé par les tests).
func show_savoir(on: bool) -> void:
	_savoir = on
	_working = false
	queue_redraw()


## Les lignes de l'encart : [[texte, vif]…] par chapitre, sans aucun chiffre.
func savoir_lines() -> Dictionary:
	var savoir: Dictionary = Net.status.get("savoir", {})
	var mains := []
	var mots := Skills.describe(savoir)
	for i in Skills.ORDRE.size():
		var id: String = Skills.ORDRE[i]
		var texte: String = mots[i]
		if Skills.studied(savoir, id):
			texte += " Ce que tu as lu ne demande qu'à servir."
		elif id in ["mecanique", "tir"] and Skills.rank(Skills.level(savoir, id)) == 0:
			continue    # ni capot ouvert ni arme tenue : rien à en dire, et l'encart n'a pas la place
		mains.append([texte, Skills.rank(Skills.level(savoir, id)) > 0])
	var tete := []
	for ligne: String in Mood.summary(Net.status.get("corps", {}), Net.status.get("profil", {})):
		tete.append([ligne, true])
	var lus := []
	var lu: Dictionary = savoir.get("lu", {})
	for livre: String in lu:
		if Recipes.LIVRES.has(livre) and float(lu[livre]) > 0.0:
			var fini := float(lu[livre]) >= float(Skills.pages_of(Recipes.LIVRES[livre]["texte"]))
			lus.append(["« %s » : %s" % [Recipes.book_title(livre), "lu jusqu'au bout" if fini else "commencé"], fini])
	return {"mains": mains, "tete": tete, "lus": lus}


func _savoir_draw(titre_y: float) -> void:
	if _fouille():
		return
	var col := _sante_col()
	var x_titre := col.position.x + 106.0
	if not _savoir:
		_text("SAVOIR", Vector2(x_titre, titre_y), 16, C_DIM)
		return
	# On recouvre l'établi (ou la santé), titres compris.
	var fond := Rect2(Vector2(col.position.x - 8.0, _panel_rect().position.y + 4.0), Vector2(col.size.x + 16.0, _panel_rect().size.y - 8.0))
	draw_rect(fond, Color(C_PANEL, 1.0))
	_text("ÉTABLI", Vector2(col.position.x, titre_y), 16, C_DIM)
	_text("SAVOIR", Vector2(x_titre, titre_y), 16, C_TEXT)
	draw_line(Vector2(x_titre, titre_y + 5.0), Vector2(x_titre + 60.0, titre_y + 5.0), C_TEXT, 1.0)
	_text("SANTÉ", Vector2(col.end.x - 58.0, titre_y), 16, C_DIM)
	var lignes := savoir_lines()
	var y := col.position.y + 12.0
	var bas := col.end.y - 8.0
	var petit := 14
	while petit > 12:
		var total := 0.0
		for quoi: String in lignes:
			if not (lignes[quoi] as Array).is_empty():
				total += 36.0
			for l: Array in lignes[quoi]:
				total += _font.get_multiline_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit).y + 4.0
		if y + total <= bas:
			break
		petit -= 1
	for chapitre: Array in [["Ce que tes mains savent", lignes["mains"]], ["Dans ta tête", lignes["tete"]], ["Ce que tu as lu", lignes["lus"]]]:
		var contenu: Array = chapitre[1]
		if contenu.is_empty() or y > bas - 30.0:
			continue
		_text(chapitre[0], Vector2(col.position.x, y), 14, C_DIM)
		draw_line(Vector2(col.position.x, y + 5.0), Vector2(col.end.x, y + 5.0), C_LINE)
		y += 22.0
		for ligne: Array in contenu:
			var h := _font.get_multiline_string_size(ligne[0], HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit).y
			if y + h > bas:
				break
			draw_multiline_string(_font, Vector2(col.position.x, y), ligne[0], HORIZONTAL_ALIGNMENT_LEFT, col.size.x, petit, -1, C_TEXT if ligne[1] else C_DIM)
			y += h + 4.0
		y += 14.0
