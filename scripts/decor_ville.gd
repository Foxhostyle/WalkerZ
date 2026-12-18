extends RefCounted
## L'habillage des quatre villes : sols, rues, façades, toits, intérieurs, clôtures, mobilier de
## rue. Seulement pour l'œil : tout ce qui compte pour la partie (murs, meubles, clôtures,
## voitures) vient de layout.gd et towns.gd, et les collisions sont posées par world.gd.
## Une ville = un seul maillage par matière (Geo.poser), plus les arbres et les enseignes.

const DecorMeubles := preload("res://scripts/decor_meubles.gd")
const Layout := preload("res://scripts/layout.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const Towns := preload("res://scripts/towns.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Vegetation := preload("res://scripts/vitrine/vegetation.gd")

const H := Layout.HOUSE_H
const ETAGE := 2.8
## Couleurs ternes des façades de maisons.
const FACADES := [Color(0.6, 0.57, 0.48), Color(0.55, 0.55, 0.53), Color(0.58, 0.47, 0.32), Color(0.56, 0.44, 0.39),
	Color(0.44, 0.5, 0.43), Color(0.42, 0.48, 0.54), Color(0.64, 0.62, 0.58), Color(0.45, 0.29, 0.24)]
const FACADES_GENRE := {"hopital": Color(0.68, 0.7, 0.71), "usine": Color(0.42, 0.28, 0.23), "universite": Color(0.56, 0.5, 0.4),
	"caserne": Color(0.38, 0.41, 0.31), "ecole": Color(0.62, 0.55, 0.4), "mairie": Color(0.62, 0.6, 0.55),
	"police": Color(0.5, 0.53, 0.58), "entrepot": Color(0.4, 0.42, 0.44), "garage": Color(0.6, 0.6, 0.58),
	"superette": Color(0.6, 0.58, 0.52), "immeuble": Color(0.55, 0.53, 0.5)}
## Couleur de l'enseigne et du store, par genre de commerce.
const ENSEIGNES := {"magasin": Color(0.5, 0.2, 0.12), "superette": Color(0.15, 0.3, 0.5), "pharmacie": Color(0.1, 0.42, 0.2),
	"quincaillerie": Color(0.55, 0.35, 0.08), "garage": Color(0.6, 0.12, 0.1), "bar": Color(0.35, 0.12, 0.14),
	"police": Color(0.12, 0.18, 0.4), "mairie": Color(0.3, 0.3, 0.32), "ecole": Color(0.45, 0.33, 0.12),
	"entrepot": Color(0.25, 0.27, 0.3), "hopital": Color(0.75, 0.75, 0.75), "usine": Color(0.2, 0.22, 0.25),
	"universite": Color(0.35, 0.25, 0.18), "caserne": Color(0.22, 0.26, 0.18)}
const NOMS_BARS := {"sarcy": "Café de l'Hôpital", "bremont": "Bar de l'Usine", "aurele": "Le Petit Zinc", "valdor": "Chez Lulu"}
## Teintes des carrosseries (la matière est sombre : on la relève).
const CARROSSERIES := [Color(1.9, 0.5, 0.42), Color(0.85, 1.0, 1.5), Color(1.6, 1.6, 1.55), Color(0.5, 0.5, 0.55),
	Color(0.7, 1.2, 0.8), Color(1.5, 1.3, 0.6), Color(0.9, 0.9, 0.95), Color(1.3, 0.75, 0.4), Color(2.6, 2.6, 2.6), Color(0.75, 0.85, 0.55)]
const SOLS := {"chaussee": ["sol_jeu", Color(1, 0, 0)], "herbe": ["sol_jeu", Color(0, 0, 0)], "cour": ["sol_jeu", Color(0, 1, 0)],
	"trottoir": ["sol_ville", Color(0.36, 0.35, 0.33)], "dalle": ["sol_ville", Color(0.3, 0.28, 0.25)],
	"herbe2": ["sol_ville", Color(0.13, 0.19, 0.08)]}
const BLANC := Color(0.75, 0.75, 0.72)
const VITRE := Color(0.5, 0.56, 0.6)
const VITRE_JOUR := Color(0.62, 0.7, 0.74)

var _monde: Node3D
var _decor: Node3D
var _veg := Vegetation.new()
var _arbres: Array = []     # [Transform3D]


func construire(monde: Node3D, decor: Node3D) -> void:
	_monde = monde
	_decor = decor
	for z: Dictionary in Layout.ZONES:
		if Towns.est_ville(z["id"]):
			_ville(z)
	# Les arbres de toutes les villes : quatre modèles, répétés.
	if not _arbres.is_empty():
		var listes: Array = [[], [], [], []]
		for i in _arbres.size():
			listes[i % 4].append(_arbres[i])
		for k in 4:
			var g := Geo.new(60 + k)
			_veg._arbre(g, 170 + k * 7, 1.0, "chene" if k % 2 == 0 else "frene", 4)
			# Par dalles : chaque ville ne dessine que ses arbres, et seulement ceux qu'on voit.
			_veg._multi_dalles(_monde, "ArbresVille%d" % k, g.maillage("ecorce"), listes[k], true, 70.0)


func _ville(z: Dictionary) -> void:
	var id: String = z["id"]
	var g := Geo.new(300 + int(float(z["cx"]) / 10.0))
	var plan: Dictionary = Layout.street_plan(id)
	for s: Dictionary in plan["sols"]:
		var r: Rect2 = s["r"]
		var def: Array = SOLS[s["g"]]
		var y: float = s["y"]
		g.boite(Vector3(r.size.x, 0.2, r.size.y), Transform3D(Basis.IDENTITY, Vector3(r.position.x + r.size.x / 2.0, y - 0.1, r.position.y + r.size.y / 2.0)), def[0], def[1], 0.0)
	_marquages(g, z)
	for c: Dictionary in plan["clotures"]:
		_cloture(g, c)
	for o: Dictionary in plan["objets"]:
		# Une voiture garée se conduit : world.gd la dessine à part, sur son volume.
		if o["t"] == "voiture" and not o.get("epave", false) and not o.get("ambulance", false):
			continue
		_objet(g, o)
	for b: Dictionary in Layout.buildings():
		if b["zone"] == id:
			_batiment(g, b)
	g.poser(_monde, "Ville_%s" % id)


## Passages pour piétons au débouché des rues transversales.
func _marquages(g: Geo, z: Dictionary) -> void:
	var cx: float = z["cx"]
	# La ligne discontinue au milieu de la grand-rue.
	var lx := -Towns.DEMI + 2.0
	while lx < Towns.DEMI - 2.0:
		g.boite(Vector3(2.0, 0.012, 0.14), Transform3D(Basis.IDENTITY, Vector3(cx + lx, 0.026, 0.0)), "peint", BLANC, 0.0)
		lx += 5.0
	for r: Array in Towns.VILLES[z["id"]]["rues"]:
		var x: float = cx + float(r[0])
		var cote: float = r[1]
		for k in 6:
			g.boite(Vector3(0.45, 0.012, 2.2), Transform3D(Basis.IDENTITY, Vector3(x - 2.1 + 0.84 * k, 0.026, cote * 4.8)), "peint", BLANC, 0.0)
		for k in 7:
			g.boite(Vector3(2.4, 0.012, 0.45), Transform3D(Basis.IDENTITY, Vector3(x + 4.6, 0.026, -2.8 + 0.93 * k)), "peint", BLANC, 0.0)


# --- Bâtiments ---

func _teinte(b: Dictionary, rng: RandomNumberGenerator) -> Color:
	var genre: String = b["kind"]
	if FACADES_GENRE.has(genre):
		return FACADES_GENRE[genre]
	var t: Color = FACADES[rng.randi() % FACADES.size()]
	# Brémont, la ville ouvrière : de la brique et du gris.
	if b["zone"] == "bremont" and rng.randf() < 0.6:
		t = FACADES[7] if rng.randf() < 0.6 else FACADES[1]
	return t


## Une boîte dans le repère du bâtiment : (u, v) son centre, y le bas.
func _bb(g: Geo, b: Dictionary, u: float, v: float, y: float, su: float, sy: float, sv: float, mat: String, teinte := Color.WHITE, chanfrein := 0.012) -> void:
	g.boite(Vector3(su, sy, sv), Transform3D(Basis.IDENTITY, Towns.monde(b, u, v, y + sy / 2.0)), mat, teinte, chanfrein)


## Comme _bb, pour un pan de mur ou d'enduit : percé là où il y a une fenêtre (sim/windows.gd).
func _bbp(g: Geo, b: Dictionary, u: float, v: float, y: float, su: float, sy: float, sv: float, mat: String, teinte: Color, fenetres: Array) -> void:
	for piece: Array in Windows.split_wall(Vector3(su, sy, sv), Towns.monde(b, u, v, y + sy / 2.0), fenetres, 0.2):
		g.boite(piece[0], Transform3D(Basis.IDENTITY, piece[1]), mat, teinte, 0.0)


## L'encadrement d'une vraie fenêtre : appui, linteau, montants. La vitre, elle, change d'état
## (intacte, ouverte, brisée, barricadée) : c'est le monde qui la pose (world.gd).
func _cadre(g: Geo, f: Dictionary, teinte: Color) -> void:
	var p: Vector3 = f["pos"]
	var n: Vector3 = f["n"]
	var l: float = f["l"]
	var h: float = f["h"]
	var y0: float = f["y0"]
	var en_x: bool = f["le_long"] == "x"
	var axe := Vector3(1, 0, 0) if en_x else Vector3(0, 0, 1)
	var cadre := BLANC if l < 1.5 else teinte.darkened(0.5)
	var e := Layout.WALL
	var boite := func(long: float, haut: float, epais: float, centre: Vector3, mat: String, couleur: Color) -> void:
		g.boite(Vector3(long, haut, epais) if en_x else Vector3(epais, haut, long), Transform3D(Basis.IDENTITY, centre), mat, couleur, 0.005)
	boite.call(l + 0.2, 0.07, e + 0.16, Vector3(p.x, y0 - 0.035, p.z) + n * 0.04, "beton", Color(0.95, 0.95, 0.95))
	boite.call(l + 0.14, 0.07, e + 0.06, Vector3(p.x, y0 + h + 0.035, p.z), "peint", cadre)
	for cote: float in [-1.0, 1.0]:
		boite.call(0.07, h, e + 0.06, Vector3(p.x, y0 + h / 2.0, p.z) + axe * (cote * (l / 2.0 + 0.035)), "peint", cadre)


func _batiment(g: Geo, b: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["id"]) * 97 + 13
	var plan: Dictionary = Towns.PLANS[b["plan"]]
	var genre: String = b["kind"]
	var w: float = b["w"]
	var d: float = b["d"]
	var c: Vector3 = b["c"]
	var teinte := _teinte(b, rng)
	var logement: bool = genre in Towns.LOGEMENTS
	var platre := Color(0.6, 0.58, 0.52) if logement else Color(0.62, 0.62, 0.6)
	var boites := Layout.building_boxes(b)
	var cloisons := Layout.partitions(b).size()
	# Murs, cloisons, plafond, sol.
	var fenetres := Windows.of_building(int(b["id"]))
	for i in 6:
		for piece: Array in (Windows.split_wall(boites[i][0], boites[i][1], fenetres) if i < 5 else [boites[i]]):
			g.boite(piece[0], Transform3D(Basis.IDENTITY, piece[1]), "mur_ville", teinte, 0.02)
	for f: Dictionary in fenetres:
		_cadre(g, f, teinte)
	for i in range(6, 6 + cloisons):
		g.boite(boites[i][0], Transform3D(Basis.IDENTITY, boites[i][1]), "platre_ville", platre, 0.01)
	_bb(g, b, w / 2.0, d / 2.0, H, w - 0.1, 0.12, d - 0.1, "platre_ville", Color(0.66, 0.65, 0.62), 0.0)
	if logement:
		_bb(g, b, w / 2.0, d / 2.0, -0.06, w - 0.2, 0.08, d - 0.2, "plancher", Color.WHITE, 0.0)
	else:
		var sol := Color(0.3, 0.3, 0.3) if genre in ["usine", "entrepot", "garage", "caserne"] else Color(0.42, 0.4, 0.36)
		_bb(g, b, w / 2.0, d / 2.0, -0.06, w - 0.2, 0.08, d - 0.2, "sol_ville", sol, 0.0)
	# L'intérieur des murs : un enduit clair, la porte laissée libre.
	var porte: float = plan["porte"]
	_bbp(g, b, w / 2.0, d - 0.11, 0.0, w - 0.2, H, 0.02, "platre_ville", platre, fenetres)
	_bbp(g, b, 0.11, d / 2.0, 0.0, 0.02, H, d - 0.2, "platre_ville", platre, fenetres)
	_bbp(g, b, w - 0.11, d / 2.0, 0.0, 0.02, H, d - 0.2, "platre_ville", platre, fenetres)
	var g0 := porte - 0.6 - 0.1
	var g1 := w - 0.1 - (porte + 0.6)
	_bbp(g, b, 0.1 + g0 / 2.0, 0.11, 0.0, g0, H, 0.02, "platre_ville", platre, fenetres)
	_bbp(g, b, w - 0.1 - g1 / 2.0, 0.11, 0.0, g1, H, 0.02, "platre_ville", platre, fenetres)
	_bb(g, b, porte, 0.11, Layout.DOOR_H, 1.2, H - Layout.DOOR_H, 0.02, "platre_ville", platre, 0.0)
	# L'encadrement de la porte et son seuil.
	var cadre := teinte.darkened(0.45)
	for cote: float in [-1.0, 1.0]:
		_bb(g, b, porte + cote * 0.66, -0.12, 0.0, 0.12, Layout.DOOR_H + 0.1, 0.08, "peint", cadre)
	_bb(g, b, porte, -0.12, Layout.DOOR_H, 1.44, 0.12, 0.08, "peint", cadre)
	_bb(g, b, porte, -0.35, 0.0, 1.5, 0.07, 0.5, "beton", Color(0.9, 0.9, 0.9))
	_fenetres(g, b, plan, teinte, rng)
	var etages := int(plan.get("etages", 0))
	var haut := H + 0.2
	if etages > 0:
		_bb(g, b, w / 2.0, d / 2.0, haut, w + 0.2, ETAGE * etages, d + 0.2, "mur_ville", teinte, 0.02)
		_bb(g, b, w / 2.0, d / 2.0, haut - 0.1, w + 0.34, 0.14, d + 0.34, "beton", Color(0.9, 0.9, 0.9), 0.02)
		for e in etages:
			var y := haut + ETAGE * e + 0.9
			var n := maxi(2, int(w / 2.6))
			for i in n:
				var u := w * (float(i) + 0.5) / float(n)
				_fenetre(g, b, u, -0.2, y, 1.0, 1.3, true, teinte, false)
				_fenetre(g, b, u, d + 0.2, y, 1.0, 1.3, true, teinte, false)
			var m := maxi(1, int(d / 3.4))
			for i in m:
				var v := d * (float(i) + 0.5) / float(m)
				_fenetre(g, b, -0.2, v, y, 1.0, 1.3, false, teinte, false)
				_fenetre(g, b, w + 0.2, v, y, 1.0, 1.3, false, teinte, false)
		haut += ETAGE * etages
	_toit(g, b, plan, haut, teinte, rng)
	_facade(g, b, plan, teinte, rng)
	for f: Dictionary in Layout.furniture(b):
		if not Physique.movable(f):    # ceux qui se poussent sont dessinés à part, avec leur volume (world.gd)
			_meuble(g, f, b)


## Une fenêtre : vitre sombre et cadre dehors, vitre claire dedans. (u, v) : sur le mur.
func _fenetre(g: Geo, b: Dictionary, u: float, v: float, y: float, l: float, h: float, sur_facade: bool, teinte: Color, dedans := true, grande := false) -> void:
	var cadre := BLANC if not grande else teinte.darkened(0.5)
	var su := l if sur_facade else 0.06
	var sv := 0.06 if sur_facade else l
	_bb(g, b, u, v, y, su, h, sv, "verre_sale", VITRE, 0.0)
	# Cadre, traverse et appui.
	var ou := 0.0 if sur_facade else 0.01
	var ov := 0.01 if sur_facade else 0.0
	_bb(g, b, u, v, y + h, su + (0.14 if sur_facade else ou), 0.07, sv + (ov if sur_facade else 0.14), "peint", cadre, 0.005)
	_bb(g, b, u, v, y - 0.07, su + (0.2 if sur_facade else 0.1), 0.07, sv + (0.1 if sur_facade else 0.2), "beton", Color(0.95, 0.95, 0.95), 0.01)
	for cote: float in [-1.0, 1.0]:
		if sur_facade:
			_bb(g, b, u + cote * (l / 2.0 + 0.03), v, y, 0.07, h, 0.08, "peint", cadre, 0.005)
		else:
			_bb(g, b, u, v + cote * (l / 2.0 + 0.03), y, 0.08, h, 0.07, "peint", cadre, 0.005)
	if not grande:
		if sur_facade:
			_bb(g, b, u, v, y, 0.05, h, 0.08, "peint", cadre, 0.005)
		else:
			_bb(g, b, u, v, y, 0.08, h, 0.05, "peint", cadre, 0.005)
	if not dedans:
		return
	# Côté intérieur : décalé de l'épaisseur du mur.
	var w: float = b["w"]
	var d: float = b["d"]
	var ui := u
	var vi := v
	if sur_facade:
		vi = 0.125 if v < d / 2.0 else d - 0.125
	else:
		ui = 0.125 if u < w / 2.0 else w - 0.125
	_bb(g, b, ui, vi, y, su if sur_facade else 0.02, h, 0.02 if sur_facade else sv, "email", VITRE_JOUR, 0.0)
	_bb(g, b, ui, vi, y + h, (su + 0.12) if sur_facade else 0.04, 0.06, 0.04 if sur_facade else (sv + 0.12), "peint", BLANC, 0.0)
	_bb(g, b, ui, vi, y - 0.06, (su + 0.12) if sur_facade else 0.1, 0.06, 0.1 if sur_facade else (sv + 0.12), "peint", BLANC, 0.0)


## Les fenêtres du rez-de-chaussée sont de vraies fenêtres (voir _cadre, et sim/windows.gd). Il
## ne reste ici que les impostes des entrepôts et de l'usine, trop hautes pour qu'on y passe.
func _fenetres(g: Geo, b: Dictionary, _plan: Dictionary, teinte: Color, _rng: RandomNumberGenerator) -> void:
	var w: float = b["w"]
	var d: float = b["d"]
	if not (b["kind"] in ["entrepot", "usine"]):
		return
	var k := int(w / 4.0)
	for i in k:
		var u := w * (float(i) + 0.5) / float(k)
		_fenetre(g, b, u, -0.1, 2.2, 1.8, 0.5, true, teinte, true, true)
		_fenetre(g, b, u, d + 0.1, 2.2, 1.8, 0.5, true, teinte, true, true)


func _toit(g: Geo, b: Dictionary, plan: Dictionary, y: float, teinte: Color, rng: RandomNumberGenerator) -> void:
	var w: float = b["w"]
	var d: float = b["d"]
	var c: Vector3 = b["c"]
	var genre: String = plan["toit"]
	match genre:
		"pignon", "long":
			# Deux pans de tuiles ; "long" : faîtage le long de la rue.
			var long: bool = genre == "long"
			var portee := (d if long else w) / 2.0 + 0.45
			var longueur := (w if long else d) + 0.8
			var montee := portee * (0.5 if w * d < 150.0 else 0.32)
			var pan := sqrt(portee * portee + montee * montee)
			var angle := atan2(montee, portee)
			for cote: float in [-1.0, 1.0]:
				if long:
					g.boite(Vector3(longueur, 0.1, pan), Transform3D(Basis(Vector3.RIGHT, cote * angle), Vector3(c.x, y + montee / 2.0, c.z + cote * portee / 2.0)), "tuiles", Color.WHITE, 0.0)
				else:
					g.boite(Vector3(pan, 0.1, longueur), Transform3D(Basis(Vector3.BACK, -cote * angle), Vector3(c.x + cote * portee / 2.0, y + montee / 2.0, c.z)), "tuiles", Color.WHITE, 0.0)
			# Les pignons, de la couleur des murs.
			var base := (d if long else w) / 2.0 + 0.1
			var profil := PackedVector2Array([Vector2(-base, 0.0), Vector2(base, 0.0), Vector2(0.0, montee * base / portee)])
			var tourne := Basis(Vector3.UP, PI / 2.0) if long else Basis.IDENTITY
			g.extrusion(profil, (w if long else d) + 0.2, Transform3D(tourne, Vector3(c.x, y - 0.06, c.z)), "mur_ville", teinte)
			# Une cheminée.
			if b["kind"] in Towns.LOGEMENTS or b["kind"] == "bar":
				var u := w * rng.randf_range(0.2, 0.8)
				_bb(g, b, u, d * 0.5 + (0.0 if not long else 0.8), y + montee * 0.35, 0.5, montee * 0.65 + 0.7, 0.5, "mur_ville", Color(0.4, 0.27, 0.22), 0.02)
		"plat":
			_bb(g, b, w / 2.0, d / 2.0, y - 0.05, w + 0.5, 0.3, d + 0.5, "beton", Color(0.6, 0.6, 0.6), 0.03)
			_bb(g, b, w / 2.0, d / 2.0, y + 0.25, w + 0.1, 0.05, d + 0.1, "zinc", Color(0.6, 0.6, 0.6), 0.0)
			_bb(g, b, w * rng.randf_range(0.25, 0.75), d * rng.randf_range(0.3, 0.7), y + 0.25, 1.2, 0.7, 0.9, "zinc", Color(1.2, 1.2, 1.2), 0.03)
		"tole":
			var portee := d / 2.0 + 0.4
			var montee := portee * 0.18
			var pan := sqrt(portee * portee + montee * montee)
			for cote: float in [-1.0, 1.0]:
				g.boite(Vector3(w + 0.6, 0.08, pan), Transform3D(Basis(Vector3.RIGHT, cote * atan2(montee, portee)), Vector3(c.x, y + montee / 2.0, c.z + cote * portee / 2.0)), "zinc", Color(1.3, 1.3, 1.35), 0.0)
			var profil := PackedVector2Array([Vector2(-d / 2.0 - 0.1, 0.0), Vector2(d / 2.0 + 0.1, 0.0), Vector2(0.0, montee)])
			g.extrusion(profil, w + 0.2, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(c.x, y - 0.06, c.z)), "mur_ville", teinte)
		"sheds":
			# Le toit en dents de scie d'une usine, et sa cheminée.
			var n := 5
			var pas := (w + 0.4) / float(n)
			var profil := PackedVector2Array([Vector2(0.0, 0.0), Vector2(pas, 0.0), Vector2(0.0, 2.4)])
			for i in n:
				g.extrusion(profil, d + 0.4, Transform3D(Basis.IDENTITY, Vector3(c.x - w / 2.0 - 0.2 + pas * i, y - 0.05, c.z)), "zinc", Color(1.1, 1.1, 1.15))
				g.boite(Vector3(0.06, 1.9, d - 0.6), Transform3D(Basis.IDENTITY, Vector3(c.x - w / 2.0 - 0.21 + pas * i, y + 1.1, c.z)), "verre_sale", VITRE, 0.0)
			var pied := Towns.monde(b, w - 2.0, d + 1.6)
			g.tube(PackedVector3Array([pied, pied + Vector3(0, 9.0, 0), pied + Vector3(0, 18.0, 0)]), PackedFloat32Array([1.0, 0.8, 0.65]), 12, "mur_ville", Color(0.42, 0.27, 0.22))


## Ce qui fait reconnaître le lieu : enseigne, store, croix, rideau de fer.
func _facade(g: Geo, b: Dictionary, plan: Dictionary, teinte: Color, rng: RandomNumberGenerator) -> void:
	var genre: String = b["kind"]
	var w: float = b["w"]
	var porte: float = plan["porte"]
	if genre == "maison":
		# Des volets, parfois : la couleur de la porte les accompagne.
		return
	if genre == "immeuble":
		_bb(g, b, porte, -0.5, Layout.DOOR_H + 0.25, 2.2, 0.1, 1.0, "beton", Color(0.9, 0.9, 0.9))
		return
	var couleur: Color = ENSEIGNES.get(genre, Color(0.3, 0.3, 0.3))
	var texte: String = Layout.building_name(b)
	match genre:
		"bar":
			texte = NOMS_BARS.get(b["zone"], "Bar")
		"magasin":
			texte = "ÉPICERIE"
		"hopital":
			texte = "HÔPITAL"
		"usine":
			texte = "NOVALYS"
		"entrepot":
			texte = "ENTREPÔTS RÉUNIS"
		"garage":
			texte = "GARAGE  ·  ESSENCE"
		_:
			texte = texte.to_upper()
	var etages := int(plan.get("etages", 0))
	var large := minf(w - 0.6, maxf(3.4, 0.36 * texte.length() + 1.0))
	var y := H - 0.62 if etages == 0 else H + 0.35
	var u := w / 2.0 if (etages > 0 or genre in ["usine", "entrepot", "caserne", "ecole"]) else clampf(porte, large / 2.0 + 0.3, w - large / 2.0 - 0.3)
	_bb(g, b, u, -0.14, y, large, 0.55, 0.08, "peint", couleur, 0.01)
	var e := Label3D.new()
	e.text = texte
	e.font_size = 56
	e.pixel_size = 0.0075
	e.modulate = Color(0.92, 0.9, 0.84) if couleur.get_luminance() < 0.45 else Color(0.1, 0.1, 0.1)
	e.outline_size = 0
	e.position = Towns.monde(b, u, -0.19, y + 0.275)
	e.rotation.y = 0.0 if float(b["dir"]) > 0.0 else PI
	e.double_sided = false
	_monde.add_child(e)
	match genre:
		"magasin", "bar", "quincaillerie", "pharmacie":
			# Un store de toile au-dessus de la vitrine.
			var cote := 1.0 if porte < w / 2.0 else -1.0
			var su := w / 2.0 - 0.8
			var pos := Towns.monde(b, w / 2.0 + cote * (w / 4.0 - 0.1), -0.65, 2.2)
			g.boite(Vector3(su, 0.05, 1.2), Transform3D(Basis(Vector3.RIGHT, -float(b["dir"]) * 0.32), pos), "tissu", couleur.lightened(0.15), 0.0)
			if genre == "pharmacie":
				_croix(g, b, w - 0.9, H + 0.5, Color(0.1, 0.6, 0.25), 0.28)
		"hopital":
			_croix(g, b, 3.0, H + 1.2, Color(0.7, 0.1, 0.08), 0.5)
			_croix(g, b, w - 3.0, H + 1.2, Color(0.7, 0.1, 0.08), 0.5)
			_bb(g, b, porte, -1.1, Layout.DOOR_H + 0.35, 5.0, 0.14, 2.2, "beton", Color(0.95, 0.95, 0.95))
			for cote: float in [-1.0, 1.0]:
				_bb(g, b, porte + cote * 2.3, -2.0, 0.0, 0.16, Layout.DOOR_H + 0.35, 0.16, "peint", BLANC)
		"universite":
			# Un fronton sur quatre colonnes.
			for k in 4:
				var p := Towns.monde(b, porte - 3.0 + 2.0 * k, -1.2)
				g.cylindre(p, p + Vector3(0, H + 0.2, 0), 0.22, 12, "beton", Color(1.3, 1.25, 1.1))
			_bb(g, b, porte, -0.75, H + 0.2, 7.4, 0.3, 1.5, "beton", Color(1.3, 1.25, 1.1))
		"entrepot", "usine", "garage", "caserne":
			# Un rideau de fer à côté de la porte.
			var cote := 1.0 if porte < w / 2.0 else -1.0
			var ur := porte + cote * 3.6 if genre != "usine" else porte - 6.0
			_bb(g, b, ur, -0.12, 0.0, 3.4, 2.7, 0.06, "zinc", Color(1.2, 1.2, 1.25), 0.0)
			for k in 8:
				_bb(g, b, ur, -0.16, 0.2 + 0.32 * k, 3.4, 0.04, 0.03, "zinc", Color(0.7, 0.7, 0.7), 0.0)
		"police":
			_bb(g, b, w / 2.0, -0.12, 0.35, w - 0.1, 0.18, 0.04, "peint", Color(0.12, 0.18, 0.4), 0.0)
		"mairie", "ecole":
			var p := Towns.monde(b, porte + 1.2, -0.25, 2.5)
			g.cylindre(p, p + Vector3(0, 0.9, -float(b["dir"]) * -0.9), 0.02, 5, "fer")
			g.boite(Vector3(0.7, 0.45, 0.02), Transform3D(Basis.IDENTITY, p + Vector3(0.38, 0.6, float(b["dir"]) * 0.75)), "tissu", Color(0.25, 0.3, 0.6), 0.0)


func _croix(g: Geo, b: Dictionary, u: float, y: float, couleur: Color, t: float) -> void:
	_bb(g, b, u, -0.24, y - t * 0.5, t * 3.0, t, 0.06, "peint", couleur, 0.0)
	_bb(g, b, u, -0.24, y - t * 1.5, t, t * 3.0, 0.06, "peint", couleur, 0.0)


# --- Meubles ---

func _meuble(g: Geo, f: Dictionary, b: Dictionary) -> void:
	var s: Vector3 = f["size"]
	var p: Vector3 = f["pos"]
	var sol := Vector3(p.x, 0.0, p.z)
	var enx: bool = s.x >= s.z            # le grand côté est le long de x
	var long := Vector3(1, 0, 0) if enx else Vector3(0, 0, 1)
	var l := maxf(s.x, s.z)
	var xf := Transform3D(Basis.IDENTITY, p)
	# Le côté tourné vers le mur le plus proche (pour un dossier, une tête de lit).
	var c: Vector3 = b["c"]
	var vers_mur := Vector3(signf(p.x - c.x), 0, 0) if enx == false else Vector3(0, 0, signf(p.z - c.z))
	if f["var"] in ["lit", "lit2", "lit_hopital"]:
		vers_mur = long * (signf((p - c).dot(long)) if absf((p - c).dot(long)) > 0.01 else 1.0)
	var bois := Color.WHITE
	match f["var"]:
		"table", "bureau", "etabli", "pupitre":
			var mat := "bois_meuble" if f["var"] != "etabli" else "bois_gris"
			g.boite(Vector3(s.x, 0.06, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y - 0.03, 0)), mat, bois)
			for dx: float in [-1.0, 1.0]:
				for dz: float in [-1.0, 1.0]:
					g.boite(Vector3(0.07, s.y - 0.06, 0.07), Transform3D(Basis.IDENTITY, sol + Vector3(dx * (s.x / 2.0 - 0.08), (s.y - 0.06) / 2.0, dz * (s.z / 2.0 - 0.08))), mat, bois)
			if f["var"] == "bureau":
				g.boite(Vector3(0.4 if enx else s.x - 0.1, s.y - 0.2, s.z - 0.1 if enx else 0.4), Transform3D(Basis.IDENTITY, sol + long * (l / 2.0 - 0.25) + Vector3(0, (s.y - 0.2) / 2.0 + 0.1, 0)), "bois_meuble", bois)
			elif f["var"] == "etabli":
				g.boite(Vector3(s.x - 0.1, 0.04, s.z - 0.1), Transform3D(Basis.IDENTITY, sol + Vector3(0, 0.25, 0)), mat, bois)
				g.boite(Vector3(0.18, 0.16, 0.14), Transform3D(Basis.IDENTITY, sol + long * (l / 2.0 - 0.2) + Vector3(0, s.y + 0.08, 0)), "fer", Color(2.5, 2.5, 2.6))
		"etagere", "rayon":
			var mat := "bois_meuble" if f["var"] == "etagere" else "peint"
			var col := bois if f["var"] == "etagere" else Color(0.62, 0.62, 0.6)
			for k in 4:
				g.boite(Vector3(s.x, 0.04, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, 0.05 + (s.y - 0.07) * k / 3.0, 0)), mat, col)
			for cote: float in [-1.0, 1.0]:
				g.boite(Vector3(0.04 if enx else s.x, s.y, s.z if enx else 0.04), Transform3D(Basis.IDENTITY, sol + long * cote * (l / 2.0 - 0.02) + Vector3(0, s.y / 2.0, 0)), mat, col)
			if f["var"] == "rayon":
				g.boite(Vector3(s.x if enx else 0.03, s.y, 0.03 if enx else s.z), xf, mat, col.darkened(0.2))
		"lit", "lit2", "lit_hopital":
			var hopital: bool = f["var"] == "lit_hopital"
			var pieds := 0.3 if not hopital else 0.42
			if hopital:
				for dx: float in [-1.0, 1.0]:
					for dz: float in [-1.0, 1.0]:
						g.boite(Vector3(0.04, pieds, 0.04), Transform3D(Basis.IDENTITY, sol + Vector3(dx * (s.x / 2.0 - 0.04), pieds / 2.0, dz * (s.z / 2.0 - 0.04))), "fer_blanc")
			else:
				g.boite(Vector3(s.x, pieds, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, pieds / 2.0, 0)), "bois_meuble", bois)
			var drap: Color = Color(0.75, 0.78, 0.8) if hopital else [Color(0.55, 0.6, 0.7), Color(0.7, 0.62, 0.55), Color(0.6, 0.68, 0.58), Color(0.72, 0.7, 0.66)][int(absf(p.x * 7.0 + p.z * 3.0)) % 4]
			g.boite(Vector3(s.x - 0.06, s.y - pieds + 0.06, s.z - 0.06), Transform3D(Basis.IDENTITY, sol + Vector3(0, (s.y + pieds) / 2.0 + 0.03, 0)), "tissu", drap, 0.05)
			var tete := sol + vers_mur * (l / 2.0 - 0.28)
			g.boite(Vector3(0.4 if not enx else 0.4, 0.12, 0.4) + (Vector3(s.x - 0.6, 0, 0) if not enx else Vector3(0, 0, s.z - 0.6)), Transform3D(Basis.IDENTITY, tete + Vector3(0, s.y + 0.1, 0)), "tissu", Color(0.9, 0.9, 0.86), 0.05)
			g.boite(Vector3(0.06 if enx else s.x, 0.95, s.z if enx else 0.06), Transform3D(Basis.IDENTITY, sol + vers_mur * (l / 2.0 - 0.03) + Vector3(0, 0.475, 0)), "fer_blanc" if hopital else "bois_meuble", bois)
		"evier":
			g.boite(s, xf, "bois_meuble", Color(0.9, 0.9, 0.88))
			g.boite(Vector3(s.x * 0.6, 0.06, s.z * 0.6), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y + 0.01, 0)), "email")
			var robinet := sol + vers_mur * (minf(s.x, s.z) * 0.3)
			g.cylindre(robinet + Vector3(0, s.y, 0), robinet + Vector3(0, s.y + 0.25, 0), 0.02, 6, "fer_blanc")
		"comptoir":
			g.boite(Vector3(s.x, s.y - 0.05, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, (s.y - 0.05) / 2.0, 0)), "bois_meuble", Color(0.8, 0.7, 0.55))
			g.boite(Vector3(s.x + 0.06, 0.05, s.z + 0.06), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y - 0.025, 0)), "bois_meuble", Color(0.5, 0.45, 0.4))
		"frigo":
			g.boite(s, xf, "email", Color(0.8, 0.8, 0.78), 0.03)
			g.boite(Vector3(s.x + 0.01, 0.015, s.z + 0.01), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y * 0.68, 0)), "plastique_noir")
		"placard", "cuisiniere":
			var blanc := Color(0.74, 0.72, 0.66) if f["var"] == "placard" else Color(0.8, 0.8, 0.8)
			g.boite(Vector3(s.x, s.y - 0.04, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, (s.y - 0.04) / 2.0, 0)), "email" if f["var"] == "cuisiniere" else "peint", blanc)
			g.boite(Vector3(s.x + 0.02, 0.04, s.z + 0.02), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y - 0.02, 0)), "beton" if f["var"] == "placard" else "plastique_noir", Color(0.8, 0.8, 0.8))
		"armoire", "casier":
			var metal: bool = f["var"] == "casier"
			g.boite(s, xf, "peint" if metal else "bois_meuble", Color(0.4, 0.46, 0.5) if metal else bois, 0.02)
			g.boite(Vector3(0.012 if enx else s.x + 0.01, s.y - 0.2, s.z + 0.01 if enx else 0.012), xf, "plastique_noir")
		"canape":
			var tissu: Color = [Color(0.42, 0.3, 0.25), Color(0.3, 0.36, 0.42), Color(0.4, 0.42, 0.3)][int(absf(p.x * 3.0 + p.z)) % 3]
			var prof := minf(s.x, s.z)
			g.boite(Vector3(s.x, 0.42, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, 0.21, 0)), "tissu", tissu, 0.06)
			g.boite(Vector3(s.x if enx else 0.22, s.y, 0.22 if enx else s.z), Transform3D(Basis.IDENTITY, sol + vers_mur * (prof / 2.0 - 0.11) + Vector3(0, s.y / 2.0, 0)), "tissu", tissu, 0.06)
			for cote: float in [-1.0, 1.0]:
				g.boite(Vector3(0.18 if enx else s.x, 0.6, s.z if enx else 0.18), Transform3D(Basis.IDENTITY, sol + long * cote * (l / 2.0 - 0.09) + Vector3(0, 0.3, 0)), "tissu", tissu, 0.06)
		"caisse":
			g.boite(s, xf, "bois_gris", Color(1.5, 1.3, 1.0), 0.02)
			for k in 2:
				g.boite(Vector3(s.x + 0.03, 0.08, s.z + 0.03), Transform3D(Basis.IDENTITY, sol + Vector3(0, 0.2 + 0.6 * k, 0)), "bois_gris", Color(1.2, 1.0, 0.8))
		"chevet":
			g.boite(s, xf, "bois_meuble", bois, 0.02)
		"machine":
			g.boite(Vector3(s.x, s.y * 0.6, s.z), Transform3D(Basis.IDENTITY, sol + Vector3(0, s.y * 0.3, 0)), "peint", Color(0.25, 0.38, 0.32), 0.04)
			g.boite(Vector3(s.x * 0.5, s.y * 0.4, s.z * 0.7), Transform3D(Basis.IDENTITY, sol + Vector3(-s.x * 0.2, s.y * 0.8, 0)), "peint", Color(0.3, 0.42, 0.36), 0.04)
			g.cylindre(sol + Vector3(s.x * 0.25, s.y * 0.6, 0), sol + Vector3(s.x * 0.25, s.y * 0.95, 0), 0.25, 10, "fer", Color(2.0, 2.0, 2.0))
		_:
			g.boite(s, xf, "bois_meuble", bois)
	DecorMeubles.details(g, f["var"], sol, s, DecorMeubles.face(p, s, b))


# --- Clôtures ---

func _cloture(g: Geo, c: Dictionary) -> void:
	var s: Vector3 = c["size"]
	var p: Vector3 = c["pos"]
	var enx := s.x >= s.z
	var long := Vector3(1, 0, 0) if enx else Vector3(0, 0, 1)
	var l := maxf(s.x, s.z)
	match c["g"]:
		"haie":
			g.boite(Vector3(s.x, s.y, s.z), Transform3D(Basis.IDENTITY, p), "feuillage", Color(0.1, 0.15, 0.07), 0.18)
		"muret":
			g.boite(s, Transform3D(Basis.IDENTITY, p), "mur_ville", Color(0.5, 0.48, 0.44), 0.02)
			g.boite(Vector3(s.x + 0.08, 0.07, s.z + 0.08), Transform3D(Basis.IDENTITY, Vector3(p.x, s.y + 0.035, p.z)), "beton", Color(0.9, 0.9, 0.9), 0.02)
		"cloture":
			g.boite(Vector3(s.x, s.y - 0.15, s.z) - long * 0.0 - (Vector3(0, 0, 0.08) if enx else Vector3(0.08, 0, 0)), Transform3D(Basis.IDENTITY, Vector3(p.x, (s.y - 0.15) / 2.0 + 0.1, p.z)), "bois_gris", Color(1.1, 1.0, 0.9), 0.0)
			var n := maxi(1, int(l / 2.2))
			for k in n + 1:
				var q := p + long * (-l / 2.0 + l * float(k) / float(n))
				g.boite(Vector3(0.1, s.y, 0.1), Transform3D(Basis.IDENTITY, Vector3(q.x, s.y / 2.0, q.z)), "bois_gris", Color(0.9, 0.85, 0.8))
		"grillage":
			var n := maxi(1, int(l / 2.5))
			for k in n + 1:
				var q := p + long * (-l / 2.0 + l * float(k) / float(n))
				g.boite(Vector3(0.07, s.y, 0.07), Transform3D(Basis.IDENTITY, Vector3(q.x, s.y / 2.0, q.z)), "zinc", Color(0.9, 0.9, 0.9), 0.0)
			for k in 7:
				g.boite(Vector3(l if enx else 0.02, 0.02, 0.02 if enx else l), Transform3D(Basis.IDENTITY, Vector3(p.x, 0.12 + (s.y - 0.16) * float(k) / 6.0, p.z)), "zinc", Color(0.9, 0.9, 0.9), 0.0)


# --- Mobilier de rue ---

func _objet(g: Geo, o: Dictionary) -> void:
	var p: Vector3 = o["pos"]
	var rot := int(o["rot"])
	var tourne := Basis(Vector3.UP, rot * PI / 2.0)
	var xf := Transform3D(tourne, p)
	var vers_route := -signf(p.z) if absf(p.z) < 12.0 else 0.0
	match o["t"]:
		"lampadaire":
			g.tube(PackedVector3Array([p, p + Vector3(0, 2.0, 0), p + Vector3(0, 4.3, 0)]), PackedFloat32Array([0.08, 0.06, 0.05]), 8, "fer", Color(1.6, 1.7, 1.7))
			g.boite(Vector3(0.3, 0.1, 1.1), Transform3D(Basis.IDENTITY, p + Vector3(0, 4.3, vers_route * 0.45)), "fer", Color(1.6, 1.7, 1.7), 0.03)
			g.boite(Vector3(0.22, 0.03, 0.5), Transform3D(Basis.IDENTITY, p + Vector3(0, 4.24, vers_route * 0.7)), "email", Color(0.9, 0.9, 0.8), 0.0)
		"voiture":
			if _decor != null and _decor.has_method("_voiture"):
				_decor._voiture(g, Transform3D(Basis(Vector3.UP, PI / 2.0 + rot * PI / 2.0 + float(o.get("cap", 0.0))), p), CARROSSERIES[int(o.get("teinte", 0)) % CARROSSERIES.size()], bool(o.get("epave", false)))
			if o.get("ambulance", false):
				var a := Transform3D(Basis(Vector3.UP, float(o.get("cap", 0.0))), p)
				g.boite(Vector3(2.3, 0.75, 1.62), a * Transform3D(Basis.IDENTITY, Vector3(-0.85, 1.4, 0)), "carrosserie", CARROSSERIES[8], 0.06)
				g.boite(Vector3(2.32, 0.16, 1.64), a * Transform3D(Basis.IDENTITY, Vector3(-0.85, 1.25, 0)), "peint", Color(0.7, 0.1, 0.08), 0.0)
				g.boite(Vector3(0.3, 0.12, 0.9), a * Transform3D(Basis.IDENTITY, Vector3(0.1, 1.84, 0)), "email", Color(0.2, 0.3, 0.8), 0.02)
		"camion":
			var teinte: Color = CARROSSERIES[int(o.get("teinte", 0)) % CARROSSERIES.size()]
			g.boite(Vector3(4.6, 2.2, 2.4), xf * Transform3D(Basis.IDENTITY, Vector3(-1.1, 1.75, 0)), "carrosserie", Color(1.8, 1.8, 1.75) if int(o.get("teinte", 0)) != 9 else teinte, 0.05)
			g.boite(Vector3(2.0, 1.9, 2.3), xf * Transform3D(Basis.IDENTITY, Vector3(2.4, 1.45, 0)), "carrosserie", teinte, 0.12)
			g.boite(Vector3(0.05, 0.7, 2.0), xf * Transform3D(Basis.IDENTITY, Vector3(3.41, 1.85, 0)), "verre_sale", Color(0.25, 0.27, 0.28), 0.0)
			g.boite(Vector3(6.6, 0.25, 1.2), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), "plastique_noir")
			for dx: float in [-2.6, -1.4, 2.3]:
				for dz: float in [-1.0, 1.0]:
					g.cylindre(xf * Vector3(dx, 0.48, dz * 0.85), xf * Vector3(dx, 0.48, dz * 1.2), 0.48, 12, "pneu")
		"banc":
			g.boite(Vector3(1.6, 0.06, 0.42), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), "bois_gris", Color(1.2, 1.0, 0.8))
			g.boite(Vector3(1.6, 0.36, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.72, -0.2)), "bois_gris", Color(1.2, 1.0, 0.8))
			for dx: float in [-0.65, 0.65]:
				g.boite(Vector3(0.07, 0.9, 0.42), xf * Transform3D(Basis.IDENTITY, Vector3(dx, 0.45, -0.02)), "fer", Color(1.5, 1.5, 1.5))
		"poubelle":
			g.cylindre(p, p + Vector3(0, 0.85, 0), 0.24, 10, "peint", Color(0.16, 0.3, 0.2))
			g.cylindre(p + Vector3(0, 0.85, 0), p + Vector3(0, 0.92, 0), 0.27, 10, "plastique_noir")
		"abribus":
			var dos := -signf(p.z) * -1.0    # le fond est du côté des façades
			g.boite(Vector3(3.2, 1.9, 0.05), Transform3D(Basis.IDENTITY, p + Vector3(0, 1.25, 0)), "verre_sale", Color(0.8, 0.85, 0.9), 0.0)
			for dx: float in [-1.6, 1.6]:
				g.boite(Vector3(0.08, 2.4, 0.08), Transform3D(Basis.IDENTITY, p + Vector3(dx, 1.2, 0)), "fer", Color(1.6, 1.6, 1.6))
				g.boite(Vector3(0.05, 1.9, 0.9), Transform3D(Basis.IDENTITY, p + Vector3(dx, 1.25, -dos * 0.45)), "verre_sale", Color(0.8, 0.85, 0.9), 0.0)
			g.boite(Vector3(3.5, 0.08, 1.3), Transform3D(Basis.IDENTITY, p + Vector3(0, 2.42, -dos * 0.5)), "zinc", Color(0.8, 0.8, 0.8), 0.02)
			g.boite(Vector3(2.2, 0.06, 0.35), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.48, -dos * 0.3)), "bois_gris", Color(1.2, 1.0, 0.8))
		"arbre":
			var h: float = o.get("h", 8.0)
			_arbres.append(Transform3D(Basis(Vector3.UP, float(int(o.get("graine", 0)) % 628) / 100.0).scaled(Vector3(h, h, h)), p + Vector3(0, -0.1, 0)))
		"buisson":
			var h: float = o.get("h", 1.0)
			g.boite(Vector3(h * 1.3, h, h * 1.1), Transform3D(Basis(Vector3.UP, p.x), p + Vector3(0, h * 0.45, 0)), "feuillage", Color(0.1, 0.14, 0.06), h * 0.35)
			g.boite(Vector3(h * 0.8, h * 0.7, h * 0.9), Transform3D(Basis(Vector3.UP, p.z), p + Vector3(h * 0.5, h * 0.3, h * 0.2)), "feuillage", Color(0.13, 0.16, 0.07), h * 0.3)
		"panneau", "totem":
			var totem: bool = o["t"] == "totem"
			var hh := 4.0 if totem else 2.4
			g.cylindre(p, p + Vector3(0, hh, 0), 0.05, 6, "fer", Color(1.8, 1.8, 1.8))
			var fond: Color = o.get("fond", Color(0.6, 0.12, 0.1))
			var texte: String = o.get("texte", "ESSENCE")
			var lw := maxf(0.7, 0.22 * texte.length() + 0.3)
			g.boite(Vector3(lw, 1.4 if totem else 0.6, 0.06), Transform3D(Basis.IDENTITY, p + Vector3(0, hh - (0.7 if totem else 0.3), 0)), "peint", fond, 0.01)
			for face: float in [-1.0, 1.0]:
				var e := Label3D.new()
				e.text = texte
				e.font_size = 48
				e.pixel_size = 0.006
				e.outline_size = 0
				e.modulate = Color(0.95, 0.94, 0.9)
				e.position = p + Vector3(0, hh - (0.7 if totem else 0.3), face * 0.04)
				e.rotation.y = 0.0 if face > 0.0 else PI
				e.double_sided = false
				_monde.add_child(e)
		"pompe":
			g.boite(Vector3(0.7, 1.5, 0.5), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.75, 0)), "peint", Color(0.65, 0.65, 0.62), 0.03)
			g.boite(Vector3(0.5, 0.35, 0.52), xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.15, 0)), "plastique_noir")
			g.boite(Vector3(0.72, 0.18, 0.52), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), "peint", Color(0.6, 0.12, 0.1), 0.0)
			g.boite(Vector3(1.6, 0.15, 1.1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.075, 0)), "beton", Color(0.9, 0.9, 0.9))
		"poteau":
			g.boite(Vector3(0.3, 3.4, 0.3), Transform3D(Basis.IDENTITY, p + Vector3(0, 1.7, 0)), "peint", Color(0.7, 0.7, 0.68), 0.03)
		"auvent":
			var la: float = o.get("l", 8.0)
			var pa: float = o.get("p", 4.6)
			g.boite(Vector3(la, 0.5, pa), Transform3D(Basis.IDENTITY, p + Vector3(0, 3.65, 0)), "peint", Color(0.72, 0.72, 0.7), 0.03)
			g.boite(Vector3(la + 0.04, 0.16, pa + 0.04), Transform3D(Basis.IDENTITY, p + Vector3(0, 3.65, 0)), "peint", Color(0.6, 0.12, 0.1), 0.0)
		"benne":
			g.boite(Vector3(1.8, 1.05, 1.0), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), "peint", Color(0.14, 0.26, 0.18), 0.04)
			g.boite(Vector3(1.86, 0.08, 1.06), xf * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 1.17, 0)), "plastique_noir", Color.WHITE, 0.02)
		"palettes":
			var h: float = o.get("h", 1.0)
			var n := maxi(1, int(h / 0.16))
			for k in n:
				g.boite(Vector3(1.2, 0.1, 1.2), Transform3D(Basis(Vector3.UP, 0.04 * float(k % 3)), p + Vector3(0, 0.07 + 0.16 * k, 0)), "bois_gris", Color(1.3, 1.15, 0.9), 0.0)
		"fontaine":
			g.cylindre(p, p + Vector3(0, 0.6, 0), 1.3, 20, "beton", Color(1.2, 1.2, 1.15))
			g.cylindre(p + Vector3(0, 0.5, 0), p + Vector3(0, 0.56, 0), 1.12, 20, "email", Color(0.12, 0.2, 0.22))
			g.tube(PackedVector3Array([p + Vector3(0, 0.5, 0), p + Vector3(0, 1.3, 0), p + Vector3(0, 1.9, 0)]), PackedFloat32Array([0.28, 0.2, 0.32]), 10, "beton", Color(1.2, 1.2, 1.15))
		"mat":
			g.tube(PackedVector3Array([p, p + Vector3(0, 3.0, 0), p + Vector3(0, 6.0, 0)]), PackedFloat32Array([0.06, 0.05, 0.035]), 8, "fer_blanc", Color(0.8, 0.8, 0.8))
			g.boite(Vector3(1.2, 0.75, 0.02), Transform3D(Basis.IDENTITY, p + Vector3(0.64, 5.5, 0)), "tissu", Color(0.25, 0.3, 0.55), 0.0)
		"guerite":
			g.boite(Vector3(1.6, 2.2, 1.6), Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0)), "peint", Color(0.36, 0.4, 0.3), 0.03)
			g.boite(Vector3(1.9, 0.12, 1.9), Transform3D(Basis.IDENTITY, p + Vector3(0, 2.3, 0)), "zinc", Color(0.8, 0.8, 0.8), 0.02)
			g.boite(Vector3(1.0, 0.6, 1.62), Transform3D(Basis.IDENTITY, p + Vector3(0, 1.5, 0)), "verre_sale", VITRE, 0.0)
		"boite_lettres":
			g.boite(Vector3(0.5, 0.7, 0.4), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.85, 0)), "peint", Color(0.75, 0.6, 0.1), 0.04)
			g.boite(Vector3(0.12, 0.5, 0.12), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.25, 0)), "fer", Color(1.5, 1.5, 1.5))
		"jardiniere":
			g.boite(Vector3(1.6, 0.45, 0.5), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.225, 0)), "beton", Color(1.1, 1.1, 1.05), 0.03)
			g.boite(Vector3(1.4, 0.4, 0.4), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.6, 0)), "feuillage", Color(0.12, 0.17, 0.07), 0.15)
