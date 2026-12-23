extends RefCounted
## Planches-contact pour juger les formes à l'œil : tous les objets du jeu posés en rangées sur
## une dalle claire, avec leur nom. Rien n'est vérifié : on regarde les images.
## Appelé par scripts/autotest.gd (scénarios « vue-objets », « vue-equipements »).
## Les dalles sont posées haut dans le ciel, au-dessus de la maison : rien n'y pousse, rien n'y
## passe, et le soleil y donne.

const Items := preload("res://scripts/items.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
const Layout := preload("res://scripts/layout.gd")
const Containers := preload("res://scripts/sim/containers.gd")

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
	if DisplayServer.get_name() == "headless":
		await test.get_tree().process_frame    # sans fenêtre, rien ne se dessine : on suit la scène sans image
		return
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
		# Un objet haut cache l'étiquette du rang de derrière : les rangs s'écartent d'autant.
		var haut := 0.0
		for type: String in lot:
			haut = maxf(haut, float((Items.TYPES[type]["taille"] as Vector3).y))
		await planche(lot, 6, Vector2(cote, maxf(cote * 1.35, cote * 0.85 + haut * 1.5)), str(n))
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

const Mains := preload("res://scripts/decor_mains.gd")
const Physique := preload("res://scripts/sim/physique.gd")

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
	p.mains = "cuisses" if assis else ""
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
		_personnage(place - Basis(Vector3.UP, float(auto["yaw"])) * Vector3(0.0, 0.0, 1.0) * 0.5, float(auto["yaw"]), true)
		if siege == 0:
			var conducteur: Node3D = _gens[_gens.size() - 1][0]
			conducteur.mains = "volant"
			conducteur.volant = Transform3D(Basis(Vector3.UP, float(auto["yaw"])), d + Vector3(5.0, 0.0, 0.0)) * Mains.volant()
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


# --- Mains, voiture, nuit, personnages : ce qui n'avait jamais été regardé ---

## L'image de l'écran telle qu'elle est (par les yeux du joueur), sous ce nom.
func _cliche(nom: String) -> void:
	if DisplayServer.get_name() == "headless":
		await test.get_tree().process_frame
		return
	for i in 6:
		await RenderingServer.frame_post_draw
	if str(test.screenshot) != "":
		var chemin := "%s-%s.png" % [str(test.screenshot).get_basename(), nom]
		test.get_viewport().get_texture().get_image().save_png(chemin)
		print("VUE ", chemin)


## Rend la main à la caméra du joueur après des prises de vue libres.
func _mes_yeux() -> void:
	if _cam != null:
		_cam.clear_current()
		_cam.queue_free()
		_cam = null
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	(moi._camera as Camera3D).make_current()


## Un autre joueur, tel que le jeu le montre (scripts/player.gd, marionnette) : planté là, avec
## ce que les autres voient de lui ("vu" : main, main2, sac, lampe, voiture).
var _factices: Array = []      # [joueur, {pos, yaw, pitch}]

func _joueur(numero: int, pos: Vector3, cap: float, vu: Dictionary, nom := "") -> Node3D:
	var p: CharacterBody3D = Joueur.new()
	p.peer_id = numero
	p.is_local = false
	p.position = pos
	p.rotation.y = cap
	Net.world.add_child(p)
	p.set_display_name(nom)
	p.set_look(vu)
	_factices.append([p, {"pos": pos, "yaw": cap, "pitch": 0.0}])
	return p


func _tenir_les_joueurs() -> void:
	while test.is_inside_tree():
		for f: Array in _factices:
			if is_instance_valid(f[0]):
				(f[0] as Node3D).apply_state(f[1], 0.016)
		await test.get_tree().process_frame


## Quatre images seulement, pour juger vite les personnages et les animaux : un groupe sur la
## route (morts, joueurs, habitant), les visages de près, un chien et un chat, la faune au bois.
func vue_portraits() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var dir := float(chez["dir"])
	await _wait(8.0)
	_cacher_hud()
	var pop = server.pop
	var dedans: Vector3 = Layout.standing_spot(chez, 1) + Vector3(0, 0.2, 0)
	test._goto(dedans)
	server.set_door(Layout.PLAYER_HOME, false)
	var d := Layout.doorstep(chez, 5.0) + Vector3(-17.0, 0.0, 0.0)
	var face := PI if dir > 0.0 else 0.0
	for i in 3:
		var z: Dictionary = pop.spawn_zombie(d + Vector3(-2.2 + 1.0 * float(i), 0.0, -dir * 0.8), float(20 + i * 30) * 3600.0, "traine")
		z["vue"] = 0.0
		z["ouie"] = 0.0
		z["yaw"] = face
	_joueur(91, d + Vector3(1.0, 0.0, 0.0), face, {"main": "", "main2": "", "sac": "sac_rando", "lampe": false})
	_joueur(92, d + Vector3(2.0, 0.0, 0.0), face - 0.3, {"main": "", "main2": "", "sac": "", "lampe": false})
	_tenir_les_joueurs()
	var civil: Dictionary = pop._new_actor("civil", d + Vector3(3.1, 0.0, 0.0))
	var chien: Dictionary = pop.add_pet("chien", "", d + Vector3(1.0, 0.0, dir * 1.6))
	var chat: Dictionary = pop.add_pet("chat", "", d + Vector3(1.9, 0.0, dir * 1.7))
	for a: Dictionary in [civil, chien, chat]:
		a["yaw"] = face
		pop.events.append({"type": "apparait", "id": a["id"]})
	await _wait(4.0)
	await prise(d + Vector3(0.4, 1.55, dir * 5.0), d + Vector3(0.4, 1.0, 0.0), 46.0, "groupe")
	await prise(d + Vector3(1.3, 1.66, dir * 1.25), d + Vector3(1.4, 1.58, 0.0), 40.0, "visages")
	await prise(d + Vector3(1.5, 0.75, dir * 3.3), d + Vector3(1.4, 0.3, dir * 1.6), 44.0, "animaux")
	await _faune_au_bois()
	_mes_yeux()


## La faune dans les bois : un chevreuil et une biche, un lapin, un rat, un corbeau posé et un
## autre en vol, et deux dépouilles au sol. Les bêtes ne pensent plus (elles fuiraient la caméra).
func _faune_au_bois() -> void:
	var server: Node = Net.server
	var pop = server.pop
	var Faune := preload("res://scripts/sim/faune.gd")
	var Forest := preload("res://scripts/sim/forest.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var ici := Vector3.INF
	for essai in 200:
		var p := Faune.forest_spot(rng)
		if p == Vector3.INF or absf(p.z) > Forest.LIMIT_Z - 25.0:
			continue
		var cote := signf(p.z)
		var cam := p + Vector3(0.0, 0.0, -cote * 6.5)
		var y := Forest.ground_y(cam.x, cam.z)
		var libre := Forest.in_forest(cam)
		for dx: float in [-2.5, 0.0, 2.5]:
			for dz: float in [-1.0, 1.5]:
				var q := p + Vector3(dx, 0.0, cote * dz)
				if libre and not Net.world.line_clear(cam + Vector3(0, y + 1.4, 0), Vector3(q.x, Forest.ground_y(q.x, q.z) + 0.4, q.z)):
					libre = false
		if libre:
			ici = p
			break
	if ici == Vector3.INF:
		print("TEST (pas de coin de bois degage pour la faune)")
		return
	var c := signf(ici.z)
	var places := [["chevreuil", Vector3(-1.4, 0, c * 1.6), 0.9], ["chevreuil", Vector3(0.3, 0, c * 2.4), 2.0],
		["lapin", Vector3(1.4, 0, c * -0.6), 4.0], ["rat", Vector3(-0.4, 0, c * -1.4), 0.4],
		["corbeau", Vector3(2.2, 0, c * 0.6), 2.6], ["corbeau", Vector3(0.9, 0, c * 1.2), 1.4]]
	for i in places.size():
		var e: Array = places[i]
		var a: Dictionary = pop.add_wild(e[0], ici + (e[1] as Vector3))
		a["pense"] = 1e9
		a["mode"] = "fly" if i == places.size() - 1 else "idle"
		a["yaw"] = float(e[2])
	for e: Array in [["chevreuil", Vector3(2.6, 0, c * 2.2)], ["lapin", Vector3(-2.2, 0, c * -0.3)]]:
		var q: Vector3 = ici + (e[1] as Vector3)
		var haut: float = (Items.TYPES[e[0]]["taille"] as Vector3).y
		server._add_world_item(server.next_id, e[0], Vector3(q.x, Forest.ground_y(q.x, q.z) + haut / 2.0, q.z), Items.new_state(e[0], server.time))
		server.next_id += 1
	test._goto(ici + Vector3(0.0, 0.2, -c * 30.0))
	await _wait(6.0)
	var y0 := Forest.ground_y(ici.x, ici.z)
	await prise(ici + Vector3(0.2, y0 + 1.5, -c * 6.5), ici + Vector3(0.3, y0 + 0.5, c * 0.6), 50.0, "faune")


## Ce qu'on voit de ses mains, par ses yeux : poings, outils, armes, charges, manches ; et les
## armes à feu posées au sol et sur la table.
func vue_mains() -> void:
	if Net.server == null:
		return
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = chez["c"]
	var dir := float(chez["dir"])
	await _wait(12.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	_cacher_hud()
	# Pistolet et fusil posés : sur la table de la cuisine et au sol, à côté d'une conserve.
	var meubles: Array = Layout.furniture(chez)
	for i in meubles.size():
		if str(meubles[i]["type"]) == "table":
			# Sur la table, comme le jeu pose (Containers.rest_on) : ce qui ne tient pas dessus
			# (le fusil, plus long que la table n'est large) reste au sol.
			var f: Dictionary = Net.furniture_now(int(chez["id"]) * 100 + i)["f"]
			var dessus: Vector3 = (f["pos"] as Vector3) + Vector3(0.0, float((f["size"] as Vector3).y) / 2.0, 0.0)
			var poses := []
			for v: Array in [["pistolet", Vector3(-0.3, 0.0, 0.1)], ["fusil", Vector3(0.25, 0.0, 0.0)], ["conserve", Vector3(-0.05, 0.0, -0.2)]]:
				var taille: Vector3 = Items.TYPES[v[0]]["taille"]
				var place := Containers.rest_on(f, dessus + v[1], taille, poses)
				if place.has("refus"):
					print("VUE %s : %s" % [v[0], place["refus"]])
					continue
				poses.append([taille, place["pos"]])
				poser(v[0], (place["pos"] as Vector3) - Vector3(0.0, taille.y / 2.0, 0.0))
			var sol := Vector3(dessus.x + 0.2, 0.0, dessus.z + dir * 1.3)
			sol = Net.world.place_on_ground(sol, Vector3.ZERO, 0.0)     # le plancher de la maison est au-dessus de zéro
			poser("pistolet", sol + Vector3(-0.35, 0.0, 0.0))
			poser("fusil", sol + Vector3(0.2, 0.0, 0.0))
			poser("conserve", sol + Vector3(-0.1, 0.0, 0.25))
			await _wait(1.0)
			await prise(dessus + Vector3(0.9, 0.75, dir * 1.3), dessus + Vector3(0.0, 0.0, dir * 0.1), 50.0, "armes-table")
			await prise(sol + Vector3(0.8, 1.0, dir * 1.1), sol, 50.0, "armes-sol")
			break
	_mes_yeux()
	test._goto(Layout.doorstep(chez, 4.0))
	moi.rotation.y = PI if dir > 0.0 else 0.0
	var charge := "caisse"
	for type: String in Items.TYPES:
		var info: Dictionary = Items.TYPES[type]
		if Items.two_handed(type) and not info.has("allonge") and not info.has("fixe") and not Items.is_bag(type):
			charge = type
			break
	var vues := [["poings", "", "", ""], ["poings-pull", "", "", "pull "], ["hache", "hache", "", ""], ["couteau-lampe", "couteau", "lampe", "veste "],
		["marteau-gants", "marteau", "", "blouson_cuir gants "], ["pistolet", "pistolet", "", ""], ["fusil", "fusil", "", "veste "],
		["conserve-bouteille", "conserve", "eau", ""], ["batte-gauche", "radio", "batte", "impermeable "], ["charge", charge, "", ""], ["pelle", "pelle", "", ""]]
	moi.set_meta("mains_figees", true)
	for v: Array in vues:
		moi._weapon = str(v[1])
		moi._fists = 60.0 if str(v[0]).begins_with("poings") else 0.0
		moi._show_hands(str(v[1]), str(v[2]), str(v[3]))
		moi._raise_fists(moi._fists > 0.0)
		await _wait(0.4)
		await _cliche("main-" + str(v[0]))
	# Le coup qui part : la hache à mi-course, puis le poing.
	moi._fists = 0.0
	moi._show_hands("hache", "", "")
	moi._hand.rotation_degrees = (moi.BAT_REST as Vector3).lerp(moi.BAT_STRIKE, 0.6)
	await _cliche("main-coup-hache")
	moi._weapon = ""
	moi._fists = 60.0
	moi._show_hands("", "", "")
	moi._raise_fists(true)
	moi._hand.position += Vector3(-0.08, 0.06, -0.3)
	await _cliche("main-coup-poing")
	moi._fists = 0.0
	moi._raise_fists(false)
	moi.remove_meta("mains_figees")


## Les objets refaits avec Blender (modeles/), à comparer avec --sans-modeles : posés côte à côte
## sur une dalle, de près, puis tenus en main.
const MODELES := ["hache", "couteau", "lampe", "pistolet", "fusil", "conserve"]

func vue_modeles() -> void:
	if Net.server == null:
		return
	await _wait(8.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	_cacher_hud()
	var c := dalle(1.6, 0.6)
	var x := -0.7
	for type: String in MODELES:
		var t: Vector3 = Items.TYPES[type]["taille"]
		var large := t.x if not Items.TYPES[type].has("allonge") else t.y
		poser(type, c + Vector3(x + large / 2.0, 0.0, 0.0))
		x += large + 0.12
	await _wait(1.5)
	await prise(c + Vector3(0.0, 0.75, 0.75), c + Vector3(0.0, 0.0, 0.03), 50.0, "dalle")
	await prise(c + Vector3(-0.45, 0.32, 0.32), c + Vector3(-0.45, 0.0, 0.0), 40.0, "dalle-pres")
	await prise(c + Vector3(0.35, 0.32, 0.32), c + Vector3(0.35, 0.0, 0.0), 40.0, "dalle-pres-2")
	_mes_yeux()
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	test._goto(Layout.doorstep(chez, 4.0))
	moi.rotation.y = PI if float(chez["dir"]) > 0.0 else 0.0
	moi.set_meta("mains_figees", true)
	for v: Array in [["hache", "hache", ""], ["couteau-lampe", "couteau", "lampe"], ["pistolet", "pistolet", ""], ["fusil", "fusil", ""], ["conserve", "conserve", ""]]:
		moi._weapon = str(v[1])
		moi._fists = 0.0
		moi._show_hands(str(v[1]), str(v[2]), "")
		await _wait(0.4)
		await _cliche("main-" + str(v[0]))
	moi.remove_meta("mains_figees")


## Le deuxième lot de modèles (19 décembre) : sacs au fond, boissons et bidons au milieu, outils
## couchés devant ; puis de près.
const MODELES_2 := [["sac_ecole", "sac_rando", "sac_militaire", "sac_sport"],
	["eau", "bouteille", "soda", "alcool", "essence", "bidon", "jerrican", "jerrican_eau"],
	["marteau", "pied_de_biche", "batte", "batte_cloutee"]]

func vue_modeles_2() -> void:
	if Net.server == null:
		return
	await _wait(8.0)
	_cacher_hud()
	var c := dalle(2.4, 1.4)
	var z := -0.45
	for rang: Array in MODELES_2:
		var largeur := 0.0
		for type: String in rang:
			largeur += _large(type) + 0.1
		var x := -largeur / 2.0
		for type: String in rang:
			poser(type, c + Vector3(x + _large(type) / 2.0, 0.0, z))
			x += _large(type) + 0.1
		z += 0.42 if z < -0.2 else 0.58
	await _wait(1.5)
	await prise(c + Vector3(0.0, 1.25, 1.55), c + Vector3(0.0, 0.0, -0.1), 50.0, "dalle")
	await prise(c + Vector3(-0.45, 0.55, 0.45), c + Vector3(-0.45, 0.2, -0.45), 45.0, "sacs")
	await prise(c + Vector3(0.25, 0.45, 0.4), c + Vector3(0.25, 0.08, -0.03), 45.0, "bidons")
	await prise(c + Vector3(0.95, 0.55, 0.6), c + Vector3(0.0, 0.0, 0.55), 45.0, "outils")


func _large(type: String) -> float:
	var t: Vector3 = Items.TYPES[type]["taille"]
	return t.x if not Items.TYPES[type].has("allonge") else maxf(t.x, 0.08)


## Une vraie voiture de ville : le conducteur par ses yeux (volant, tableau de bord, capot,
## passager), puis la voiture vue de dehors avec ses occupants.
func vue_voiture() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	await _wait(8.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	var hud_vu: bool = moi.hud.visible
	_cacher_hud()
	var cle := -1
	for k: int in Layout.vehicles():
		if str(Layout.vehicles()[k]["type"]) == "voiture":
			cle = k
			break
	if cle < 0:
		return
	var car: Dictionary = server._car(cle)
	var ou: Vector3 = car["pos"]
	var cap := float(car["yaw"])
	var b := Basis(Vector3.UP, cap)
	test._goto(Vehicles.exit_pos(car, 0))
	await _wait(14.0)    # le quartier s'habille autour
	# Dehors, vide : les vitres laissent voir les sièges.
	await prise(ou + b * Vector3(-3.2, 1.0, -3.4), ou + Vector3(0.0, 0.25, 0.0), 45.0, "voiture-vide")
	_mes_yeux()
	# Deux passagers (avant droit, arrière gauche), puis moi au volant.
	for siege: int in [1, 2]:
		car["occ"][siege] = 90 + siege
		_joueur(90 + siege, Vehicles.seat_pos(car, siege), cap, {"voiture": cle, "main": "", "main2": "", "sac": "sac_ecole" if siege == 2 else ""})
	_tenir_les_joueurs()
	car["occ"][0] = Net.my_id()
	server.voitures._seats[Net.my_id()] = cle
	server._car_changed(cle)
	await _wait(1.5)
	moi.rotation.y = cap
	moi._head.rotation.x = -0.12
	await _wait(0.5)
	await _cliche("volant")
	moi._head.rotation.x = -0.45
	await _wait(0.3)
	await _cliche("volant-bas")
	moi.rotation.y = cap - 0.95
	moi._head.rotation.x = -0.15
	await _wait(0.3)
	await _cliche("volant-passager")
	moi.rotation.y = cap + 1.2
	await _wait(0.3)
	await _cliche("volant-portiere")
	moi.rotation.y = cap
	moi.set_meta("mains_figees", true)
	moi._weapon = "pistolet"
	moi._show_hands("pistolet", "", "")
	await _wait(0.3)
	await _cliche("volant-pistolet")
	moi._weapon = ""
	moi._show_hands("", "", "")
	moi.remove_meta("mains_figees")
	# Je laisse le volant à un autre : la voiture vue de dehors, quatre côtés.
	server.voitures._seats.erase(Net.my_id())
	car["occ"][0] = 90
	_joueur(90, Vehicles.seat_pos(car, 0), cap, {"voiture": cle, "main": "", "main2": "", "sac": ""})
	server._car_changed(cle)
	test._goto(ou + b * Vector3(-6.0, 0.0, 0.0))
	await _wait(1.5)
	await prise(ou + b * Vector3(-2.6, 1.25, -3.6), ou + Vector3(0.0, 0.45, 0.0), 42.0, "voiture-avant")
	await prise(ou + b * Vector3(-4.2, 1.15, 0.1), ou + Vector3(0.0, 0.45, 0.0), 42.0, "voiture-cote")
	await prise(ou + b * Vector3(3.0, 1.5, 3.4), ou + Vector3(0.0, 0.4, 0.0), 42.0, "voiture-arriere")
	await prise(ou + b * Vector3(-1.4, 1.2, -1.9), ou + b * Vector3(-0.3, 0.6, -0.3) + Vector3(0.0, 0.5, 0.0), 50.0, "voiture-conducteur")
	_mes_yeux()
	moi.hud.visible = hud_vu


## La nuit : une rue de ville sous ses lampadaires, l'intérieur de la maison à la lampe, un
## coup de feu. À lancer avec --heure=22 (l'intérieur est vu sans courant, la rue avec).
func vue_nuit() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = chez["c"]
	var dir := float(chez["dir"])
	await _wait(10.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	_cacher_hud()
	# Dans la maison, à la lampe tenue de la main gauche (F4).
	var pdata: Dictionary = server.players[Net.my_name]
	server._give(pdata, "lampe", {}, Net.my_id())
	server._changed(Net.my_id(), pdata)
	await _wait(0.6)
	for it: Dictionary in Net.inventory:
		if it["type"] == "lampe":
			Net.request_move(int(it["uid"]), "main2", 0, 0, false)
	await _wait(0.6)
	# Plus de courant (comme après le bombardement) et la lampe éteinte : le noir de la maison.
	# La nuit tombée, le jeu allume la lampe de lui-même (Ambiance.lampe_voulue) : on l'éteint.
	server.flags["courant"] = false
	server._send_clock()
	if Net.world.decor != null:
		Net.world.decor._torche_voulue = false
	test._goto(Vector3(c.x + 0.8, 0.2, c.z - dir * 0.2))
	moi.rotation.y = (PI if dir < 0.0 else 0.0) + 0.9
	moi._head.rotation.x = -0.12
	await _wait(1.0)
	await _cliche("interieur-noir")
	if Net.world.decor != null:
		Net.world.decor._torche_voulue = true
	await _wait(1.5)
	await _cliche("interieur-lampe")
	moi.rotation.y = (PI if dir < 0.0 else 0.0) - 0.7
	await _wait(0.6)
	await _cliche("interieur-lampe-2")
	# Devant la maison : la route, la lampe, puis un coup de feu (l'éclair, figé pour l'image).
	test._goto(Layout.doorstep(chez, 4.0))
	moi.rotation.y = PI if dir > 0.0 else 0.0
	moi._head.rotation.x = 0.0
	await _wait(1.0)
	await _cliche("dehors-lampe")
	moi.set_meta("mains_figees", true)
	moi._weapon = "pistolet"
	moi._show_hands("pistolet", "lampe", "")
	await _wait(0.4)
	var oeil: Vector3 = (moi._camera as Camera3D).global_position
	var eclair := OmniLight3D.new()
	eclair.position = oeil - (moi._camera as Camera3D).global_transform.basis.z * 0.6
	eclair.light_color = Color(1.0, 0.85, 0.5)
	eclair.light_energy = 6.0
	eclair.omni_range = 9.0
	Net.world.add_child(eclair)
	Net.world.muzzle_flash(eclair.position, 60.0)
	await _cliche("tir")
	eclair.queue_free()
	# Le tir d'un autre, vu de côté, à huit mètres.
	var ami_pos := Layout.doorstep(chez, 4.0) + Vector3(5.0, 0.0, dir * 5.0)
	var ami := _joueur(95, ami_pos, PI / 2.0, {"main": "fusil", "main2": "", "sac": "sac_rando", "lampe": false}, "Ami")
	_tenir_les_joueurs()
	moi._weapon = ""
	moi._show_hands("", "lampe", "")
	await test._aim(ami_pos + Vector3(0.0, 1.3, 0.0))
	await _wait(1.0)
	# L'éclair sort du canon du fusil qu'il tient (tenu par la poignée, le canon vers le haut
	# de l'objet : voir player.gd, set_look).
	var bouche := ami_pos + Vector3(-0.6, 1.5, 0.0)
	var fusil: Node3D = ami._porte.get("main")
	if fusil != null:
		bouche = fusil.global_transform * Vector3(0.0, 0.74, 0.0)
	var e2 := OmniLight3D.new()
	e2.position = bouche
	e2.light_color = Color(1.0, 0.85, 0.5)
	e2.light_energy = 6.0
	e2.omni_range = 9.0
	Net.world.add_child(e2)
	Net.world.muzzle_flash(e2.position + Vector3(0.0, 0.22, 0.0), 60.0)    # muzzle_flash descend de 22 cm
	await _cliche("tir-autre")
	e2.queue_free()
	if Net.world.decor != null:
		Net.world.decor._torche_voulue = false
	# Une rue de ville : lampadaires, fenêtres éclairées, voitures garées. Le courant revient.
	server.flags["courant"] = true
	server._send_clock()
	for k: int in Layout.vehicles():
		if str(Layout.vehicles()[k]["type"]) == "voiture":
			var f: Dictionary = Layout.vehicles()[k]
			var ou: Vector3 = f["pos"]
			var b := Basis(Vector3.UP, float(f["yaw"]))
			test._goto(ou + b * Vector3(2.5, 0.0, 0.0))
			await _wait(16.0)
			await prise(ou + b * Vector3(2.6, 1.7, 9.0), ou + b * Vector3(0.5, 1.0, -8.0), 62.0, "rue")
			await prise(ou + b * Vector3(-2.6, 1.7, -9.0), ou + b * Vector3(0.0, 1.2, 8.0), 62.0, "rue-2")
			await prise(ou + b * Vector3(4.0, 14.0, 16.0), ou + b * Vector3(0.0, 0.0, -10.0), 62.0, "rue-haut")
			break
	_mes_yeux()


## Ceux qu'on croise : un autre joueur (sac au dos, hache ; fusil ; lampe), un habitant, un
## chien, un chat, une épave ; puis la foule devant la porte de la maison, et les corps au sol.
## À lancer avec --sans-habitants.
func vue_personnages() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = chez["c"]
	var dir := float(chez["dir"])
	await _wait(10.0)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	_cacher_hud()
	var pop = server.pop
	# Les habitants du quartier s'en vont : de jour, les morts leur couraient après sur la route
	# au lieu de venir à la porte (la scène était lancée sans --sans-habitants).
	for id: int in pop.actors.keys():
		var a: Dictionary = pop.actors[id]
		if a["kind"] == "civil" and c.distance_to(a["pos"]) < 90.0:
			pop.actors.erase(id)
	# La foule devant la porte fermée : je suis dedans, rideaux tirés ; ils n'ont que le bruit.
	server.set_door(Layout.PLAYER_HOME, false)
	server.doors[Layout.PLAYER_HOME]["hp"] = 100000.0
	for w: Dictionary in Windows.of_building(Layout.PLAYER_HOME):
		server._window_state(int(w["id"]))["rideau"] = true
		server._window_changed(int(w["id"]))
	var seuil := Layout.doorstep(chez, 0.0)
	var dedans: Vector3 = Layout.standing_spot(chez, 1) + Vector3(0, 0.2, 0)
	test._goto(dedans)
	await _wait(0.5)
	var morts := []
	var parvis := Layout.doorstep(chez, 7.0)
	for i in 9:
		var z: Dictionary = pop.spawn_zombie(parvis + Vector3(-4.0 + float(i), 0.0, float(i % 2) * 1.5), float(10 + i * 9) * 3600.0, "traine")
		z["vue"] = 1.0
		z["ouie"] = 1.0
		morts.append(z)
	for k in 22:
		server.noise(dedans, 30.0)
		await _wait(1.0)
	await prise(seuil + Vector3(3.6, 2.3, dir * 6.4), seuil + Vector3(0.0, 0.9, dir * 0.6), 50.0, "foule")
	server.noise(dedans, 30.0)
	await prise(seuil + Vector3(-0.4, 5.5, dir * 3.4), seuil + Vector3(0.0, 0.0, dir * 0.9), 55.0, "foule-haut")
	server.noise(dedans, 30.0)
	await prise(seuil + Vector3(-2.6, 1.5, dir * 1.2), seuil + Vector3(0.6, 1.1, dir * 0.9), 55.0, "foule-pres")
	# Ils tombent, frappés de divers côtés : les corps au sol.
	for i in morts.size():
		var z: Dictionary = morts[i]
		var n: Node = Net.world.actor_node(int(z["id"]))
		z["sonne"] = true
		if n != null:
			n.hurt(1000.0, (z["pos"] as Vector3) + Vector3([-2.0, 0.0, 2.0][i % 3], 0.0, dir * (2.0 if i % 2 == 0 else -2.0)), 0.0, 1, ["tete", "torse", "jambes"][i % 3])
	await _wait(Physique.CHUTE_SECONDES + 2.0)
	await prise(seuil + Vector3(3.2, 2.6, dir * 6.0), seuil + Vector3(0.0, 0.2, dir * 1.6), 50.0, "corps")
	await prise(seuil + Vector3(-1.5, 1.2, dir * 3.4), seuil + Vector3(0.3, 0.2, dir * 1.2), 55.0, "corps-pres")
	# Cinq joueurs sur la route, un peu plus loin, de face et de dos.
	var d := Layout.doorstep(chez, 5.0) + Vector3(-17.0, 0.0, 0.0)
	var face := PI if dir > 0.0 else 0.0          # tournés vers la caméra, qui est côté route
	_joueur(91, d + Vector3(-1.6, 0.0, 0.0), face, {"main": "hache", "main2": "", "sac": "sac_rando", "lampe": false}, "Hache")
	_joueur(92, d + Vector3(-0.5, 0.0, 0.0), face + PI + 0.5, {"main": "hache", "main2": "", "sac": "sac_rando", "lampe": false}, "De dos")
	_joueur(93, d + Vector3(0.6, 0.0, 0.0), face, {"main": "fusil", "main2": "", "sac": "sac_ecole", "lampe": false}, "Fusil")
	_joueur(94, d + Vector3(1.7, 0.0, 0.0), face - 0.4, {"main": "pistolet", "main2": "lampe", "sac": "sac_militaire", "lampe": false}, "Pistolet")
	_joueur(96, d + Vector3(2.8, 0.0, 0.0), face + PI - 0.4, {"main": "batte", "main2": "", "sac": "sac_sport", "lampe": false}, "Sac de sport")
	_tenir_les_joueurs()
	# Un habitant, un chien, un chat.
	var civil: Dictionary = pop._new_actor("civil", d + Vector3(4.2, 0.0, 0.0))
	var chien: Dictionary = pop.add_pet("chien", "", d + Vector3(5.4, 0.0, 0.3))
	var chat: Dictionary = pop.add_pet("chat", "", d + Vector3(6.3, 0.0, 0.3))
	var chien2: Dictionary = pop.add_pet("chien", "", d + Vector3(7.2, 0.0, 0.3))
	for a: Dictionary in [civil, chien, chat, chien2]:
		a["yaw"] = face
		pop.events.append({"type": "apparait", "id": a["id"]})
	await _wait(5.0)
	await prise(d + Vector3(0.6, 1.5, dir * 5.2), d + Vector3(0.6, 1.0, 0.0), 44.0, "joueurs")
	await prise(d + Vector3(0.6, 1.6, -dir * 4.6), d + Vector3(0.6, 1.0, 0.0), 44.0, "joueurs-dos")
	await prise(d + Vector3(0.4, 1.5, dir * 2.4), d + Vector3(0.4, 1.2, 0.0), 44.0, "joueurs-pres")
	for a: Dictionary in [civil, chien, chat, chien2]:
		var n: Node3D = Net.world.actor_node(int(a["id"]))
		if n != null:
			var p := n.global_position
			await prise(p + Vector3(0.9, 0.9 if a != civil else 1.5, dir * (1.9 if a != civil else 2.8)), p + Vector3(0.0, 0.3 if a != civil else 1.0, 0.0), 44.0, "proche-%s-%d" % [str(a["kind"]), int(a["id"])])
	# L'épave sur la route.
	await prise(Vector3(-9.6, 1.5, 4.6), Vector3(-6.0, 0.6, 1.6), 50.0, "epave")
	await prise(Vector3(-5.2, 1.3, 4.4), Vector3(-6.0, 0.8, 1.6), 50.0, "epave-pres")
	_mes_yeux()


## Les pièces éclairées : chez soi le jour et la nuit, une maison à plusieurs pièces, une
## supérette, l'hôpital, puis la rue le soir (à lancer avec --test=vue-lumieres).
func vue_lumieres() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	await _wait(3.0)
	_cacher_hud()
	if Net.world.decor != null:
		Net.world.decor._torche_voulue = false
	var chez := Layout.building(Layout.PLAYER_HOME)
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	var maison: Dictionary = Layout.buildings().filter(func(b: Dictionary) -> bool: return b.get("plan", "") == "m_moyenne")[0]
	server.time = 13.0 * 3600.0
	server.interrupteurs.tout()
	if not Net.options.has("gens"):
		await _dedans(Layout.nearest_building("superette", Vector3.ZERO), "superette")
	# Une famille chez elle, le soir : l'une assise, l'un à la cuisine, l'autre au lit.
	server.time = 20.5 * 3600.0
	for p: Dictionary in Lampes.of_building(int(maison["id"])):
		server.interrupteurs.leves[int(p["id"])] = true
		server.interrupteurs._voulu[int(p["id"])] = 1
	Net.broadcast_lamps([], [])
	var n := 0
	for quoi: String in ["canape", "cuisiniere"]:
		for p: Dictionary in test.Quotidien.places(int(maison["id"])):
			if p["quoi"] == quoi:
				var a: Dictionary = test._passant("Test %d" % n, "serviable", p["pos"], false, int(maison["id"]))
				a.merge({"etat": "maison", "attente": 1.0e9, "poste": p, "occupe": 1.0e9, "cap": p["yaw"], "but": p["pos"], "mode": p["mode"], "yaw": p["yaw"]}, true)
				n += 1
				break
	var lit: Dictionary = test.Quotidien.beds(int(maison["id"]))[0]
	if not Net.options.has("lit"):
		await _dedans(maison, "famille")
	for quoi: String in ([] if Net.options.has("lit") else ["canape", "cuisiniere"]):
		for p: Dictionary in test.Quotidien.places(int(maison["id"])):
			if p["quoi"] == quoi:
				_regarde_place(p, quoi == "canape")
				await _wait(0.6)
				await _cliche(quoi)
				break
	for id in Net.server.pop.actors.keys():
		server.pop.remove(int(id))
	server.time = 25.5 * 3600.0
	var dort: Dictionary = test._passant("Test lit", "serviable", lit["pos"], false, int(maison["id"]))
	lit = test.Quotidien.bed_of(int(maison["id"]), int(dort["id"]))
	dort["pos"] = lit["pos"]
	dort["mode"] = "sleep"
	_regarde_place(lit, true)
	await _wait(1.6)
	await _cliche("lit")
	if Net.options.has("gens"):
		return
	server.time = 20.5 * 3600.0
	moi_dehors(maison)
	await _wait(0.5)
	await _cliche("maison-dehors")
	# L'interrupteur de chez nous, éteint puis en face.
	var bouton: Dictionary = Lampes.of_building(Layout.PLAYER_HOME)[0]
	test._goto((bouton["inter"] as Vector3) * Vector3(1, 0, 1) + (bouton["n"] as Vector3) * 1.0 + Vector3(0, 0.2, 0))
	moi.look_at((bouton["inter"] as Vector3) * Vector3(1, 0, 1) + Vector3(0, moi.global_position.y, 0))
	moi._head.rotation.x = -0.4
	await _wait(0.4)
	await _cliche("interrupteur")


func moi_dehors(b: Dictionary) -> void:
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	test._goto(Layout.doorstep(b, 9.0) + Vector3(4.0, 0.2, 0))
	moi.look_at(Vector3((b["c"] as Vector3).x, moi.global_position.y, (b["c"] as Vector3).z))
	moi._head.rotation.x = 0.0


func _dedans(b: Dictionary, nom: String) -> void:
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	test._goto(Layout.doorstep(b, -0.9) + Vector3(0, 0.2, 0))
	var c: Vector3 = b["c"]
	moi.look_at(Vector3(c.x + 1.2, moi.global_position.y, c.z))
	moi._head.rotation.x = 0.08
	await _wait(0.5)
	await _cliche(nom)


## La caméra du joueur à trois pas de cette place, tournée vers elle.
func _regarde_place(p: Dictionary, devant: bool) -> void:
	var moi: Node3D = test.get_tree().get_first_node_in_group("local_player")
	var cible: Vector3 = p["pos"]
	var de: Vector3
	if p.has("lit"):
		cible = p["lit"]["place"]
		var cap := float(p["lit"]["cap"])
		de = cible + Vector3(-sin(cap), 0, -cos(cap)) * 1.9
	else:
		var cap := float(p["yaw"])
		de = cible + Vector3(-sin(cap), 0, -cos(cap)) * (1.8 if devant else -1.6) + (Vector3(cos(cap), 0, -sin(cap)) * 0.6 if not devant else Vector3.ZERO)
	test._goto(Vector3(de.x, 0.2, de.z))
	moi.look_at(Vector3(cible.x, moi.global_position.y, cible.z))
	moi._head.rotation.x = -0.35


## Les postes des autorités à l'entrée d'une ville, puis un joueur à terre, un autre penché sur
## lui, et le même qu'on traîne.
func vue_secours() -> void:
	if Net.server == null:
		return
	var server: Node = Net.server
	await _wait(2.0)
	_cacher_hud()
	server.time = 34.0 * 3600.0
	server.meteo = "couvert"
	server._send_clock()
	await _wait(1.0)
	var vus := {}
	for p: Dictionary in load("res://scripts/sim/autorites.gd").posts():
		if vus.has(p["genre"]) or Net.options.has("gens"):
			continue
		vus[p["genre"]] = true
		var c: Vector3 = p["pos"]
		test._goto(c + Vector3(9.0, 0.2, 0.0))
		await _wait(1.0)
		await prise(c + Vector3(6.5, 2.4, 6.0 if c.z < 8.0 else -7.0), c + Vector3(0, 0.9, 0), 60.0, str(p["genre"]))
	var ici := Vector3(0.0, 0.0, 0.0)
	test._goto(ici + Vector3(0, 0.2, 9.0))
	var a := _joueur(91, ici, 0.4, {}, "Ana")
	_joueur(92, ici + Vector3(1.5, 0, 0.9), 1.0, {"fouille": 1}, "Luc")
	_tenir_les_joueurs()
	await _wait(1.5)
	a.set_look({"terre": true})
	var t := 0.0    # sans carte graphique, la chute prend bien plus longtemps à se jouer
	while t < 40.0 and not a._model.mort:
		await _wait(0.5)
		t += 0.5
	print("chute finie en %.1f s (%s)" % [t, a._model.mort])
	await prise(ici + Vector3(3.2, 1.7, 3.0), ici + Vector3(0.4, 0.4, 0), 55.0, "terre")
	_factices[0][1]["pos"] = ici + Vector3(-2.0, 0, 0.5)
	await _wait(1.0)
	await prise(ici + Vector3(3.2, 1.7, 3.0), ici + Vector3(-0.4, 0.4, 0), 55.0, "traine")
