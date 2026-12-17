extends RefCounted
## Planches-contact pour juger les formes à l'œil : tous les objets du jeu posés en rangées sur
## une dalle claire, avec leur nom. Rien n'est vérifié : on regarde les images.
## Appelé par scripts/autotest.gd (scénarios « vue-objets », « vue-equipements »).
## Les dalles sont posées haut dans le ciel, au-dessus de la maison : rien n'y pousse, rien n'y
## passe, et le soleil y donne.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")

var test: Node          # le scénario qui nous appelle (ses attentes, son fichier de capture)
var _cam: Camera3D
var _etage := 0


func _wait(secondes: float) -> void:
	await test.get_tree().create_timer(secondes).timeout


## Une image prise d'un point vers un autre ; le nom s'ajoute à celui du fichier demandé.
func prise(de: Vector3, vers: Vector3, fov: float, nom: String) -> void:
	if _cam == null:
		var ancienne := test.get_viewport().get_camera_3d()
		_cam = Camera3D.new()
		if ancienne != null:
			_cam.attributes = ancienne.attributes
			_cam.environment = ancienne.environment
		_cam.far = 2500.0
		_cam.near = 0.03
		test.add_child(_cam)
	_cam.fov = fov
	_cam.look_at_from_position(de, vers)
	_cam.make_current()
	for i in 8:
		await RenderingServer.frame_post_draw
		_cam.make_current()
	if str(test.screenshot) != "":
		var chemin := "%s-%s.png" % [str(test.screenshot).get_basename(), nom]
		test.get_viewport().get_texture().get_image().save_png(chemin)
		print("VUE ", chemin)


func _cacher_hud() -> void:
	var moi: Node = test.get_tree().get_first_node_in_group("local_player")
	if moi != null and moi.get("hud") != null and moi.hud is CanvasItem:
		(moi.hud as CanvasItem).visible = false
	elif moi != null and moi.get("hud") != null and moi.hud is CanvasLayer:
		(moi.hud as CanvasLayer).visible = false


## Une dalle claire de cette taille, dans le ciel. Renvoie le centre de son dessus.
func dalle(largeur: float, profondeur: float) -> Vector3:
	var chez: Vector3 = Layout.building(Layout.PLAYER_HOME)["c"]
	_etage += 1
	var centre := Vector3(chez.x, 30.0 + 14.0 * float(_etage), chez.z)
	var sol := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(largeur * 3.0 + 6.0, 0.2, profondeur * 3.0 + 6.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.73, 0.7)
	mat.roughness = 0.95
	boite.material = mat
	sol.mesh = boite
	sol.position = centre - Vector3(0.0, 0.1, 0.0)
	Net.world.add_child(sol)
	return centre


func etiquette(texte: String, pos: Vector3, largeur: float) -> void:
	var l := Label3D.new()
	l.text = texte
	l.font_size = 48
	l.pixel_size = largeur / 520.0
	l.modulate = Color(0.1, 0.1, 0.12)
	l.outline_size = 0
	l.rotation.x = -PI / 2.0
	l.position = pos + Vector3(0.0, 0.002, 0.0)
	Net.world.add_child(l)


func poser(type: String, pos: Vector3, etat := {}) -> void:
	var server: Node = Net.server
	var taille: Vector3 = Items.TYPES[type]["taille"]
	var e: Dictionary = Items.new_state(type, Net.time) if etat.is_empty() else etat
	server._add_world_item(server.next_id, type, pos + Vector3(0.0, taille.y / 2.0, 0.0), e)
	server.next_id += 1


## Pose ces objets en grille et prend l'image. "pas" : côté d'une case (x, z).
func planche(types: Array, colonnes: int, pas: Vector2, nom: String) -> void:
	var rangs := int(ceil(float(types.size()) / float(colonnes)))
	var largeur := float(colonnes) * pas.x
	var profondeur := float(rangs) * pas.y
	var c := dalle(largeur, profondeur)
	for i in types.size():
		var p := c + Vector3((float(i % colonnes) + 0.5) * pas.x - largeur / 2.0, 0.0, (float(i / colonnes) + 0.5) * pas.y - profondeur / 2.0)
		poser(types[i], p - Vector3(0.0, 0.0, pas.y * 0.08))
		etiquette(types[i], p + Vector3(0.0, 0.0, pas.y * 0.42), pas.x * 0.92)
	await _wait(1.5)
	# De face, d'assez haut : la rangée de devant doit tenir en largeur.
	var recul := maxf((largeur / 2.0 + pas.x * 0.25) / 0.54 + profondeur * 0.32, profondeur * 1.55)
	await prise(c + Vector3(0.0, recul * 0.77, recul * 0.64 + profondeur * 0.04), c + Vector3(0.0, 0.0, profondeur * 0.04), 34.0, nom)


## Tous les objets du catalogue : d'abord les longs, côte à côte, puis les autres du plus petit
## au plus gros, vingt-quatre par image.
func vue_objets() -> void:
	if Net.server == null:
		return
	_cacher_hud()
	await _wait(12.0)
	var longs := []
	var autres := []
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		if info.has("fixe"):
			continue
		if info.has("allonge"):
			longs.append(type)
		else:
			autres.append(type)
	var grandeur := func(type: String) -> float:
		var t: Vector3 = Items.TYPES[type]["taille"]
		return maxf(t.x, maxf(t.y, t.z))
	autres.sort_custom(func(a: String, b: String) -> bool: return grandeur.call(a) < grandeur.call(b))
	longs.sort_custom(func(a: String, b: String) -> bool: return grandeur.call(a) < grandeur.call(b))
	var seule := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--planche="):
			seule = arg.trim_prefix("--planche=")
	var n := 0
	var i := 0
	while i < autres.size():
		var lot: Array = autres.slice(i, i + 24)
		i += 24
		n += 1
		if seule != "" and seule != str(n):
			continue
		var cote := maxf(0.17, float(grandeur.call(lot[lot.size() - 1])) * 1.3)
		await planche(lot, 6, Vector2(cote, cote * 1.35), str(n))
	n += 1
	if seule == "" or seule == str(n):
		await planche(longs.slice(0, 8), 8, Vector2(0.3, 1.0), str(n))
	n += 1
	if seule == "" or seule == str(n):
		await planche(longs.slice(8), 8, Vector2(0.36, 1.75), str(n))


# --- Équipements, pièces du décor, personnages qui portent ou sont assis ---

const Personnage := preload("res://scripts/vitrine/personnage.gd")
const DecorObjets := preload("res://scripts/decor_objets.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Joueur := preload("res://scripts/player.gd")
const Windows := preload("res://scripts/sim/windows.gd")

var _gens: Array = []       # [personnage, place, cap] : ils sont tenus à leur place à chaque image
var _portes: Array = []     # [personnage, os, objet] : ce qu'ils tiennent suit leur main


func _piece(mesh: Mesh, xf: Transform3D, echelle := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.scale = echelle
	Net.world.add_child(mi)


func _personnage(pos: Vector3, cap: float, assis: bool, tient := "") -> void:
	var p: Node3D = Personnage.new()
	p.type = "survivant"
	p.graine = 3 + _gens.size()
	p.avec_sac = false
	p.batte_visible = false
	Net.world.add_child(p)
	p.assis = 1.0 if assis else 0.0
	p.suivre(pos, cap)
	_gens.append([p, pos, cap])
	if tient != "":
		var visual: MeshInstance3D = Items.make_mesh(tient, true)
		var taille: Vector3 = Items.TYPES[tient]["taille"]
		var pivot := Node3D.new()
		if Items.TYPES[tient].has("feu"):
			pivot.set_meta("feu", true)
			visual.position.y = 0.16 if Items.TYPES[tient].has("allonge") else 0.03
		elif Items.TYPES[tient].has("allonge"):
			visual.position.y = maxf(taille.x, maxf(taille.y, taille.z)) / 2.0 - 0.1
		pivot.top_level = true
		Net.world.add_child(pivot)
		pivot.add_child(visual)
		_portes.append([p, "batte", pivot])


## À chaque image : les personnages restent où on les a mis, ce qu'ils tiennent suit leur main.
func _tenir_les_gens() -> void:
	while test.is_inside_tree():
		for g: Array in _gens:
			(g[0] as Node3D).suivre(g[1], g[2])
		for t: Array in _portes:
			var os: Transform3D = (t[0] as Node3D).os_monde(t[1])
			var cap := 0.0
			for g: Array in _gens:
				if g[0] == t[0]:
					cap = g[2]
			(t[2] as Node3D).global_transform = Joueur.held_pose(os, Basis(Vector3.UP, cap) * Vector3.FORWARD, (t[2] as Node3D).has_meta("feu"))
		await test.get_tree().process_frame


func vue_equipements() -> void:
	if Net.server == null:
		return
	_cacher_hud()
	await _wait(12.0)
	# Ce qui s'installe : poêle éteint et allumé, pompe, groupe, collet, feu, collecteur, parcelles.
	var c := dalle(15.5, 4.0)
	var rang := [["poele", {"q": 0}], ["poele", {"q": 120}], ["pompe_main", {}], ["groupe", {"q": 4.0, "marche": true}], ["collet_pose", {}],
		["feu", {"q": 240}], ["collecteur", {"q": 0}], ["parcelle", {"plante": "", "eau": 0.2}],
		["parcelle", {"plante": "chou", "pousse": 1.05, "eau": 0.5, "sante": 1.0}], ["parcelle", {"plante": "tomate", "pousse": 1.1, "eau": 0.6, "sante": 1.0}]]
	for i in rang.size():
		var p := c + Vector3(-6.3 + 1.4 * float(i), 0.0, 0.0)
		var etat: Dictionary = rang[i][1]
		poser(rang[i][0], p, etat if not etat.is_empty() else {"q": 0})
		etiquette(str(rang[i][0]), p + Vector3(0.0, 0.0, 1.0), 1.2)
	await _wait(1.5)
	await prise(c + Vector3(0.0, 6.4, 11.6), c + Vector3(0.0, 0.5, 0.0), 40.0, "equipements")
	await prise(c + Vector3(-3.5, 2.4, 5.6), c + Vector3(-3.5, 0.8, 0.0), 40.0, "equipements-poele")
	# Le battant de porte, les planches, et trois personnages : un fusil, un pistolet, assis.
	var d := dalle(8.0, 3.0)
	_piece(DecorObjets.porte(Layout.DOOR_W - 0.04, Layout.DOOR_H - 0.03), Transform3D(Basis.IDENTITY, d + Vector3(-3.4, Layout.DOOR_H / 2.0, 0.0)))
	for k in 2:
		_piece(DecorObjets.planche(true), Transform3D(Basis(Vector3.BACK, [0.08, -0.06][k]), d + Vector3(-3.4, 0.5 + 0.55 * float(k), 0.09)), Vector3(Layout.DOOR_W + 0.5, 1.0, 1.0))
	_piece(DecorObjets.planche(false), Transform3D(Basis(Vector3.RIGHT, -0.14), d + Vector3(-2.2, 0.72, 0.1)), Vector3(1.0, Layout.DOOR_W + 0.5, 1.0))
	_personnage(d + Vector3(-0.8, 0.0, 0.0), PI, false, "fusil")
	_personnage(d + Vector3(0.6, 0.0, 0.0), PI, false, "pistolet")
	_personnage(d + Vector3(2.0, 0.0, 0.0), PI - 0.9, true)
	_personnage(d + Vector3(-1.9, 0.0, 1.2), PI + 0.5, false, "hache")
	# Une voiture, son conducteur et un passager assis dedans : rien ne doit dépasser.
	var auto := {"pos": d + Vector3(5.0, Vehicles.HAUT / 2.0, 0.0), "yaw": PI - 0.7}
	if Net.world.decor != null and Net.world.decor.has_method("_voiture"):
		var g := Geo.new(11)
		Net.world.decor._voiture(g, Transform3D(Basis(Vector3.UP, float(auto["yaw"])), d + Vector3(5.0, 0.0, 0.0)), Color(0.5, 0.2, 0.15))
		g.poser(Net.world, "VoitureDeLaPlanche")
	for siege in 2:
		var place: Vector3 = Vehicles.seat_pos(auto, siege)
		_personnage(place - Basis(Vector3.UP, float(auto["yaw"])) * Vector3(0.0, 0.0, 1.0) * 0.3, float(auto["yaw"]), true)
	_tenir_les_gens()
	await _wait(4.0)
	await prise(d + Vector3(0.6, 2.6, 8.6), d + Vector3(0.9, 0.9, 0.0), 40.0, "pieces")
	await prise(d + Vector3(0.3, 1.5, 3.6), d + Vector3(0.6, 1.0, 0.0), 40.0, "personnages")
	await prise(d + Vector3(8.2, 0.5, 3.2), d + Vector3(5.0, 0.7, 0.0), 40.0, "voiture")


## Dans le vrai décor : la cuisine de la maison, sa porte barricadée, puis ce qu'on tient, vu
## par ses propres yeux.
func vue_scenes() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = chez["c"]
	var dir := float(chez["dir"])
	await _wait(12.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	var hud_vu: bool = moi.hud.visible
	_cacher_hud()
	# La cuisine : cuisinière, évier, placard, frigo, le long du mur du fond.
	await prise(Vector3(c.x - 0.6, 1.55, c.z - dir * 1.0), Vector3(c.x - 2.0, 0.75, c.z - dir * 3.6), 62.0, "cuisine")
	await prise(Vector3(c.x + 1.6, 1.55, c.z - dir * 1.6), Vector3(c.x + 3.4, 0.9, c.z - dir * 3.5), 62.0, "frigo")
	# La porte, de dedans : deux planches clouées, une posée contre.
	var porte: Dictionary = server.doors[Layout.PLAYER_HOME]
	porte["open"] = false
	porte["planches"] = 2
	porte["posees"] = 1
	Net.broadcast_door(Layout.PLAYER_HOME, porte)
	await _wait(1.0)
	var seuil := Layout.doorstep(chez, 0.0)
	await prise(Vector3(seuil.x + 0.9, 1.5, seuil.z - dir * 3.0), Vector3(seuil.x, 1.0, seuil.z), 62.0, "porte-dedans")
	porte["planches"] = 0
	porte["posees"] = 0
	Net.broadcast_door(Layout.PLAYER_HOME, porte)
	await _wait(0.5)
	await prise(Vector3(seuil.x + 0.7, 1.5, seuil.z + dir * 3.2), Vector3(seuil.x, 1.0, seuil.z), 62.0, "porte-dehors")
	# Les fenêtres de la façade, de dedans : rideau tiré, vitre brisée (éclats au sol) ; celles
	# des pignons : barricadée de trois planches, et une planche clouée plus une posée.
	var facade := []
	var pignons := []
	for w: Dictionary in Windows.of_building(Layout.PLAYER_HOME):
		if w["le_long"] == "x" and float((w["n"] as Vector3).z) == dir:
			facade.append(w)
		elif w["le_long"] == "z":
			pignons.append(w)
	var reglages := [{"rideau": true}, {"etat": "brisee", "eclats": true}]
	for i in mini(facade.size(), 2):
		var id := int(facade[i]["id"])
		server._window_state(id).merge(reglages[i], true)
		server._window_changed(id)
	var planches := [{"planches": Windows.PLANCHES_MAX}, {"planches": 1, "posees": 1, "etat": "brisee"}]
	for i in mini(pignons.size(), 2):
		var id := int(pignons[i]["id"])
		server._window_state(id).merge(planches[i], true)
		server._window_changed(id)
	await _wait(1.0)
	for i in mini(facade.size(), 2):
		var fp: Vector3 = facade[i]["pos"]
		await prise(Vector3(fp.x + 0.5, 1.5, fp.z - dir * 2.4), Vector3(fp.x, 1.2, fp.z), 62.0, "fenetre-%s" % ["rideau", "brisee"][i])
	for i in mini(pignons.size(), 2):
		var fp: Vector3 = pignons[i]["pos"]
		var vers_dedans := signf(c.x - fp.x)
		await prise(Vector3(fp.x + vers_dedans * 2.4, 1.5, fp.z + 0.5), Vector3(fp.x, 1.2, fp.z), 62.0, "fenetre-%s" % ["barricadee", "planches"][i])
	# Ce qu'on tient, par ses yeux : fusil, pistolet, hache, lampe.
	_cam.clear_current()
	_cam.queue_free()
	_cam = null
	test._goto(Layout.doorstep(chez, 4.0))
	moi.rotation.y = PI if dir > 0.0 else 0.0
	for type: String in ["fusil", "pistolet", "hache", "pied_de_biche"]:
		# Seulement l'image : on ne passe pas par l'inventaire (un fusil ne se range pas en poche).
		moi.set_weapon(type)
		await _wait(0.5)
		for i in 6:
			await RenderingServer.frame_post_draw
		if str(test.screenshot) != "":
			var chemin := "%s-main-%s.png" % [str(test.screenshot).get_basename(), type]
			test.get_viewport().get_texture().get_image().save_png(chemin)
			print("VUE ", chemin)
	moi.set_weapon("")
	moi.hud.visible = hud_vu
	await vue_icones()


## Toutes les tuiles de l'inventaire sur un seul écran, dessinées par l'inventaire lui-même.
func vue_icones() -> void:
	# Une toile qui hérite de l'inventaire pour dessiner avec ses propres fonctions, sans ses panneaux.
	var source := GDScript.new()
	source.source_code = """extends "res://scripts/inventory_ui.gd"

func _ready() -> void:
	_font = ThemeDB.fallback_font

func _process(_d: float) -> void:
	pass

func _draw() -> void:
	var ecran := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, ecran), Color(0.08, 0.085, 0.09))
	var x := 12.0
	var y := 12.0
	var haut := 0.0
	for type: String in Items.TYPES:
		if Items.TYPES[type].has("fixe"):
			continue
		var cases: Vector2i = Items.TYPES[type]["cases"]
		var taille := Vector2(cases.x, cases.y) * 40.0
		if x + taille.x > ecran.x - 12.0:
			x = 12.0
			y += haut + 6.0
			haut = 0.0
		_draw_item(Rect2(Vector2(x, y), taille), type, 1.0)
		x += taille.x + 6.0
		haut = maxf(haut, taille.y)
"""
	if source.reload() != OK:
		print("VUE icônes : la toile ne se charge pas")
		return
	var toile: Control = source.new()
	toile.set_anchors_preset(Control.PRESET_FULL_RECT)
	toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toile.set_process_input(false)
	toile.set_process_unhandled_input(false)
	var ui: Control = Net.world.hud.inventory
	ui.get_parent().add_child(toile)
	toile.size = toile.get_viewport_rect().size
	toile.queue_redraw()
	await _wait(0.5)
	for i in 4:
		await RenderingServer.frame_post_draw
	if str(test.screenshot) != "":
		var chemin := "%s-icones.png" % str(test.screenshot).get_basename()
		test.get_viewport().get_texture().get_image().save_png(chemin)
		print("VUE ", chemin)
	toile.queue_free()
