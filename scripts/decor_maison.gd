extends RefCounted
## Habillage d'une maison du jeu. Les murs qu'on ne traverse pas restent ceux de world.gd
## (mêmes cotes : scripts/layout.gd) ; ici on ne fabrique que ce qui se voit.
## Chaque maison varie selon sa graine : teinte du crépi, volets, fenêtres condamnées.
## Repère local : centre de la maison au sol, façade (porte) vers +z.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Layout := preload("res://scripts/layout.gd")

const E := Layout.WALL
## Teintes d'enduit des maisons du bourg (elles multiplient le crépi de base) et de leurs volets.
const ENDUITS := [Color(1.45, 1.25, 0.9), Color(1.2, 1.15, 1.05), Color(1.5, 1.1, 0.7), Color(0.85, 0.88, 0.92), Color(1.4, 1.35, 1.15), Color(1.3, 0.9, 0.7), Color(0.95, 0.85, 0.7), Color(1.55, 1.45, 1.2)]
const VOLETS := [Color(0.75, 0.95, 1.3), Color(0.8, 1.15, 0.8), Color(1.5, 0.6, 0.5), Color(1.2, 1.15, 0.95), Color(0.6, 0.7, 0.9), Color(1.0, 0.8, 0.55)]

var L := Layout.HOUSE_W    # largeur de façade
var P := Layout.HOUSE_D    # profondeur
var H := Layout.HOUSE_H    # hauteur du rez-de-chaussée
var _niveaux := 1
var HT := Layout.HOUSE_H   # hauteur des murs sous le toit (avec l'étage)
var PENTE := 36.0
const DEBORD := 0.55

var lampes: Array[Vector3] = []   # où accrocher la lumière de chaque maison (monde)

var _g: Geo
var _o := Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()
var _crepi := Color.WHITE
var _volets := Color.WHITE
var _genre := "pavillon"
var _soubassement := true
var _cloison := false      # on est en train de monter la cloison intérieure
var _mur_mat := "crepi"
var _bardage := true
var _dedans := ""
var _details := ""


## "dedans" : le calque où ranger l'intérieur (plancher, plafond, plâtre, meubles), pour pouvoir
## ne pas le dessiner de loin. Vide : tout va ensemble.
## "details" : le calque des menus détails de façade (fenêtres, volets, gouttières, chevrons).
func construire(g: Geo, index: int, dedans := "", details := "") -> void:
	var b: Dictionary = Layout.batiments()[index]
	_g = g
	_dedans = dedans
	_details = details
	_rng.seed = 100 + index * 17
	_o = Layout.repere_bat(index)
	_genre = b["genre"]
	L = b["w"]
	P = b["d"]
	H = b["h"]
	_niveaux = maxi(1, int(b["niveaux"]))
	HT = H + 2.8 * float(_niveaux - 1)
	# Dans une rue de bourg, aucune maison n'a tout à fait la hauteur de sa voisine.
	if _genre != "pavillon" and _genre != "eglise" and int(b["niveaux"]) > 1:
		HT += [0.0, 0.35, 0.7, 1.1][_rng.randi() % 4]
	_mur_mat = "crepi"
	_bardage = _genre == "pavillon"
	PENTE = 36.0 if _genre == "pavillon" else _rng.randf_range(30.0, 38.0)
	var k := _rng.randf_range(0.82, 1.12)
	if _genre == "pavillon":
		_crepi = Color(k * _rng.randf_range(0.94, 1.06), k, k * _rng.randf_range(0.88, 1.04))
		var teintes := [Color(0.8, 1.0, 1.0), Color(1.25, 0.75, 0.6), Color(0.75, 0.85, 1.25), Color(1.1, 1.05, 0.8)]
		_volets = teintes[index % teintes.size()]
	else:
		_crepi = ENDUITS[_rng.randi() % ENDUITS.size()] * _rng.randf_range(0.9, 1.08)
		_volets = VOLETS[_rng.randi() % VOLETS.size()]
	if _genre == "eglise":
		_mur_mat = "pierre"
		_crepi = Color(1.25, 1.2, 1.1)
		PENTE = 50.0
	if _genre == "mairie":
		_crepi = Color(1.3, 1.25, 1.12)
		_volets = Color(1.2, 1.2, 1.15)
	_murs(index)
	if HT > H:
		_etage(index)
	_toit()
	_g.calque = _dedans
	_sol_et_plafond()
	_g.calque = ""
	if _genre == "pavillon":
		var centre: Vector3 = b["c"]
		var table := _o.affine_inverse() * Layout.table_pos(centre)
		var etagere := _o.affine_inverse() * Layout.shelf_pos(centre)
		_cheminee(-signf(etagere.x) * 2.3)
		_g.calque = _details
		_gouttiere(index % 3 == 1)
		_g.calque = ""
		_g.calque = _dedans
		_table(Vector3(table.x, 0, table.z))
		_etagere(Vector3(etagere.x, 0, etagere.z))
		_lanterne(Vector3(0, 2.52, 0))
		_g.calque = ""
		return
	var devant := Layout.profondeur_devant(b)
	if _genre == "eglise":
		_clocher()
		_g.calque = _dedans
		_lanterne(Vector3(0, 3.2, 2.0))
		_lanterne(Vector3(0, 3.2, -5.0))
		_g.calque = ""
	else:
		_cheminee(_rng.randf_range(-L / 2.0 + 1.0, L / 2.0 - 1.0))
		_g.calque = _details
		_gouttiere(_rng.randf() < 0.25)
		_g.calque = ""
		_g.calque = _dedans
		_lanterne(Vector3(0, 2.52, P / 2.0 - devant / 2.0))
		_lanterne(Vector3(0, 2.52, (-P / 2.0 + P / 2.0 - devant) / 2.0))
		_g.calque = ""
	if Layout.ENSEIGNES.has(_genre):
		# Le bandeau de l'enseigne, au-dessus de la porte ; le texte est posé par decor.gd.
		_box(Vector3(minf(L - 1.0, 4.6), 0.55, 0.05), Vector3(0, 2.72, P / 2.0 + E / 2.0 + 0.03), "bois_volet", _volets * 0.55, Basis.IDENTITY, 0.01)
	if _genre == "pharmacie":
		for taille: Vector3 in [Vector3(0.6, 0.2, 0.06), Vector3(0.2, 0.6, 0.06)]:
			_box(taille, Vector3(L / 2.0 - 0.6, 3.9, P / 2.0 + E / 2.0 + 0.35), "croix_verte", Color.WHITE, Basis.IDENTITY, 0.01)
		_box(Vector3(0.04, 0.04, 0.4), Vector3(L / 2.0 - 0.6, 3.9, P / 2.0 + E / 2.0 + 0.17), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	if _genre == "mairie":
		# Le mât et son drapeau, au-dessus de la porte.
		var pied := Vector3(0, 3.1, P / 2.0 + E / 2.0 + 0.05)
		_g.cylindre(_monde(pied), _monde(pied + Vector3(0, 1.3, 1.5)), 0.02, 6, "fer")
		for k3 in 3:
			_box(Vector3(0.012, 0.6, 0.3), pied + Vector3(0, 0.95, 1.05 + 0.3 * float(k3)), "tissu", [Color(0.1, 0.15, 0.5), Color(0.85, 0.85, 0.85), Color(0.7, 0.1, 0.1)][k3], Basis(Vector3.RIGHT, -0.72), 0.002)
	_g.calque = _dedans
	for m: Dictionary in Layout.meubles(index):
		_meuble(m)
	_g.calque = ""


func _monde(p: Vector3) -> Vector3:
	return _o * p


func _box(taille: Vector3, pos: Vector3, mat: String, teinte := Color.WHITE, rot := Basis.IDENTITY, chanfrein := 0.012) -> void:
	_g.boite(taille, _o * Transform3D(rot, pos), mat, teinte, chanfrein)


# --- Murs ---

## Les murs suivent le plan de layout.gd : mêmes ouvertures que les murs qu'on ne traverse pas.
## Le battant de la porte, les vitres et les planches bougent : c'est decor.gd qui les pose.
func _murs(index: int) -> void:
	var toutes := Layout.ouvertures(index)
	for mur: String in Layout.murs(index):
		var liste := []
		for o: Dictionary in toutes:
			if o["mur"] == mur:
				var baie := o.duplicate()
				baie["volets"] = _volets_au_sort() if o["type"] == "fenetre" and float(o["u1"]) - float(o["u0"]) < 1.5 else [0.0, 0.0]
				baie["dedans"] = mur == "cloison"
				baie["dalle"] = mur == "facade"
				liste.append(baie)
		_cloison = mur == "cloison"
		# Entre deux maisons mitoyennes, pas de soubassement : il traverserait chez le voisin.
		_soubassement = _genre == "pavillon" or mur == "facade" or mur == "fond"
		_mur(Layout.repere_mur(index, mur), Layout.longueur_mur(index, mur), liste, 0.0, H)
	_cloison = false
	_pignon(1.0)
	_pignon(-1.0)


## L'étage : on ne le visite pas encore, mais il fait la silhouette d'une maison de bourg.
## Ses fenêtres ont leur vitre et leurs volets ; rien n'y bouge.
func _etage(index: int) -> void:
	# Un étage, ou plusieurs pour un immeuble : le dernier monte jusque sous le toit.
	for etage in range(1, _niveaux):
		var bas := H + 2.8 * float(etage - 1)
		var haut := HT if etage == _niveaux - 1 else bas + 2.8
		for mur: String in ["facade", "fond", "est", "ouest"]:
			var longueur := Layout.longueur_mur(index, mur)
			var liste := []
			if mur == "facade" or mur == "fond":
				var n := 2 if longueur < 7.5 else maxi(3, roundi(longueur / 3.4))
				for i in n:
					var u := longueur * (float(i) + 0.5) / float(n) - 0.5
					var volets := _volets_au_sort()
					if _genre == "mairie" or volets == [0.0, 0.0]:
						volets = [1.0, 1.0]
					liste.append({"type": "fenetre", "u0": u, "u1": u + 1.0, "v0": bas + 0.85, "v1": bas + 2.15, "volets": volets, "vitre_fixe": true})
			_mur(Layout.repere_mur(index, mur), longueur, liste, bas, haut)


## Volets d'une fenêtre : absents, ouverts, ou l'un des deux qui pend.
func _volets_au_sort() -> Array:
	var tirage := _rng.randf()
	if tirage < 0.4:
		return [0.0, 0.0]
	if tirage < 0.7:
		return [1.0, 1.0]
	return [1.0, _rng.randf_range(0.3, 0.9)] if _rng.randf() < 0.5 else [_rng.randf_range(0.3, 0.9), 1.0]


## Un mur le long de l'axe x du repère "w" (extérieur vers +z), percé d'ouvertures.
func _mur(w: Transform3D, longueur: float, ouvertures: Array, bas: float, haut: float) -> void:
	var u := 0.0
	for o: Dictionary in ouvertures:
		_pan(w, u, o["u0"], bas, haut)
		if o["v0"] > bas:
			_pan(w, o["u0"], o["u1"], bas, o["v0"])
		_pan(w, o["u0"], o["u1"], o["v1"], haut)
		u = o["u1"]
		if o["type"] == "porte":
			_g.calque = _details
			_porte(w, o)
			_g.calque = ""
		else:
			_g.calque = _details
			_fenetre(w, o)
			_g.calque = ""
	_pan(w, u, longueur, bas, haut)


func _pan(w: Transform3D, u0: float, u1: float, v0: float, v1: float) -> void:
	if u1 - u0 < 0.01 or v1 - v0 < 0.01:
		return
	var c := Vector3((u0 + u1) / 2.0, (v0 + v1) / 2.0, 0.0)
	if _cloison:
		_g.calque = _dedans
		_g.boite(Vector3(u1 - u0, v1 - v0, E - 0.04), w * Transform3D(Basis.IDENTITY, c), "platre", Color.WHITE, 0.004)
		_g.calque = ""
		return
	_g.boite(Vector3(u1 - u0, v1 - v0, E - 0.02), w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.01)), _mur_mat, _crepi, 0.015)
	# Le plâtre dépasse un peu vers l'intérieur : il cache le mur du voisin, collé au nôtre.
	_g.calque = _dedans
	_g.boite(Vector3(u1 - u0, v1 - v0, 0.03), w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, -E / 2.0 - 0.01)), "platre", Color.WHITE, 0.003)
	_g.calque = ""
	# Soubassement de pierre, un peu en avant de l'enduit.
	if v0 < 0.01 and _mur_mat == "crepi" and _soubassement:
		var hs := minf(0.62, v1)
		_g.boite(Vector3(u1 - u0 + 0.06, hs, 0.07), w * Transform3D(Basis.IDENTITY, Vector3(c.x, hs / 2.0, E / 2.0 + 0.012)), "pierre", Color.WHITE, 0.02)


func _fenetre(w: Transform3D, o: Dictionary) -> void:
	var u0: float = o["u0"]
	var u1: float = o["u1"]
	var v0: float = o["v0"]
	var v1: float = o["v1"]
	var cu := (u0 + u1) / 2.0
	var cv := (v0 + v1) / 2.0
	var larg := u1 - u0
	var haut := v1 - v0
	var blanc := Color(0.62, 0.6, 0.55)
	# Linteau de bois et appui de pierre.
	_g.boite(Vector3(larg + 0.5, 0.2, 0.08), w * Transform3D(Basis.IDENTITY, Vector3(cu, v1 + 0.1, E / 2.0 - 0.02)), "bois_charpente", Color.WHITE, 0.015)
	_g.boite(Vector3(larg + 0.16, 0.07, E + 0.12), w * Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(cu, v0 - 0.025, 0.05)), "beton", Color.WHITE, 0.012)
	# Dormant, croisillons et vitre.
	var zf := 0.0
	for side: float in [-1.0, 1.0]:
		_g.boite(Vector3(0.055, haut, 0.06), w * Transform3D(Basis.IDENTITY, Vector3(cu + side * (larg / 2.0 - 0.027), cv, zf)), "peint", blanc, 0.006)
		_g.boite(Vector3(larg, 0.055, 0.06), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv + side * (haut / 2.0 - 0.027), zf)), "peint", blanc, 0.006)
	# Les croisillons et la vitre d'une fenêtre qu'on peut casser sont posés par decor.gd :
	# ils disparaissent avec elle. Ici, seulement ceux de l'étage.
	if o.get("vitre_fixe", false):
		_g.boite(Vector3(0.05, haut - 0.1, 0.05), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv, zf)), "peint", blanc, 0.006)
		_g.boite(Vector3(larg - 0.1, 0.03, 0.035), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv + haut * 0.17, zf)), "peint", blanc, 0.004)
		_g.boite(Vector3(larg - 0.1, haut - 0.1, 0.006), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv, zf)), "verre_sale", Color(0.5, 0.55, 0.6), 0.0)
	# Volets : 1 = ouvert, plaqué contre la façade ; plus bas = entrebâillé ; 0 = pas de volet.
	var volets: Array = o["volets"]
	for k in 2:
		var ouverture: float = volets[k]
		if ouverture <= 0.0:
			continue
		var side := -1.0 if k == 0 else 1.0
		var gond := Vector3(cu + side * (larg / 2.0 + 0.01), cv, E / 2.0 + 0.03)
		var angle := side * (PI - ouverture * PI) * -1.0
		var affaisse := 0.0
		if ouverture < 0.95:
			affaisse = 0.05 * side   # un gond a lâché : le volet pend
		var base := w * Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.FORWARD, affaisse), gond)
		_volet(base, side, larg / 2.0, haut + 0.04)


## Un volet de planches avec ses barres en Z. Il part du gond et s'étend vers l'extérieur de la baie.
func _volet(base: Transform3D, side: float, larg: float, haut: float) -> void:
	var n := 4
	var lp := larg / float(n)
	for i in n:
		var x := side * (lp * (float(i) + 0.5))
		var dh := _rng.randf() * 0.012
		_g.boite(Vector3(lp - 0.006, haut - dh, 0.026), base * Transform3D(Basis.IDENTITY, Vector3(x, -dh / 2.0, 0.0)), "bois_volet", _volets * (0.85 + _rng.randf() * 0.3), 0.004)
	for v: float in [-0.32, 0.32]:
		_g.boite(Vector3(larg - 0.04, 0.09, 0.022), base * Transform3D(Basis.IDENTITY, Vector3(side * larg / 2.0, v * haut, -0.024)), "bois_volet", _volets * 0.9, 0.004)
	var diag := Vector2(larg - 0.08, 0.64 * haut).length()
	_g.boite(Vector3(diag, 0.08, 0.02), base * Transform3D(Basis(Vector3.BACK, side * atan2(0.64 * haut, larg - 0.08)), Vector3(side * larg / 2.0, 0.0, -0.023)), "bois_volet", _volets * 0.9, 0.004)
	for v: float in [-0.32, 0.32]:
		_g.boite(Vector3(0.22, 0.03, 0.006), base * Transform3D(Basis.IDENTITY, Vector3(side * 0.1, v * haut, 0.016)), "fer", Color.WHITE, 0.002)


func _porte(w: Transform3D, o: Dictionary) -> void:
	var cu: float = (o["u0"] + o["u1"]) / 2.0
	var larg: float = o["u1"] - o["u0"]
	var haut: float = o["v1"]
	_g.boite(Vector3(larg + 0.55, 0.22, 0.1), w * Transform3D(Basis.IDENTITY, Vector3(cu, haut + 0.11, E / 2.0 - 0.02)), "bois_charpente", Color.WHITE, 0.015)
	# Seuil et dalle de pierre devant la porte, au ras du sol : on ne bute pas dessus.
	_g.boite(Vector3(larg, 0.04, E + 0.04), w * Transform3D(Basis.IDENTITY, Vector3(cu, 0.012, 0.0)), "beton", Color(0.9, 0.88, 0.84), 0.008)
	if o.get("dalle", true):
		_g.boite(Vector3(larg + 0.5, 0.05, 0.6), w * Transform3D(Basis(Vector3.UP, 0.03), Vector3(cu, 0.0, E / 2.0 + 0.3)), "beton", Color(0.85, 0.83, 0.8), 0.015)
	# Huisserie.
	for side: float in [-1.0, 1.0]:
		_g.boite(Vector3(0.05, haut, E + 0.03), w * Transform3D(Basis.IDENTITY, Vector3(cu + side * (larg / 2.0 - 0.025), haut / 2.0, 0.0)), "bois_charpente", Color.WHITE, 0.006)
	_g.boite(Vector3(larg, 0.05, E + 0.03), w * Transform3D(Basis.IDENTITY, Vector3(cu, haut - 0.025, 0.0)), "bois_charpente", Color.WHITE, 0.006)


## Pignon (est ou ouest) : triangle de maçonnerie couvert d'un bardage de planches verticales.
func _pignon(cote: float) -> void:
	var pe := P + E
	var hf := (pe / 2.0) * tan(deg_to_rad(PENTE))
	var profil := PackedVector2Array([Vector2(-pe / 2.0, 0), Vector2(pe / 2.0, 0), Vector2(0, hf)])
	_g.extrusion(profil, E - 0.04, _o * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(cote * L / 2.0, HT, 0)), "platre" if _bardage else _mur_mat, Color.WHITE if _bardage else _crepi)
	if not _bardage:
		return
	var lp := 0.15
	var n := int(pe / lp)
	for i in n:
		var z := -pe / 2.0 + lp * (float(i) + 0.5)
		var h := hf * (1.0 - absf(z) / (pe / 2.0)) + 0.1
		var bas := -0.1 - _rng.randf() * 0.05
		if h - bas < 0.08:
			continue
		var t := Color(1, 1, 1) * (0.75 + _rng.randf() * 0.45)
		var ecart := (_rng.randf() - 0.5) * 0.012
		_box(Vector3(0.026, h - bas, lp - 0.008), Vector3(cote * (L / 2.0 + E / 2.0 + 0.016 + ecart), HT + (h + bas) / 2.0, z), "bois_gris", t, Basis.IDENTITY, 0.004)
	_box(Vector3(0.05, 0.14, pe + 0.1), Vector3(cote * (L / 2.0 + E / 2.0 + 0.03), HT - 0.14, 0), "bois_charpente", Color.WHITE, Basis.IDENTITY, 0.008)
	_box(Vector3(0.05, 0.6, 0.5), Vector3(cote * (L / 2.0 + E / 2.0 + 0.035), HT + hf * 0.42, 0), "bois_volet", _volets * 0.9, Basis.IDENTITY, 0.006)


# --- Toit ---

func _toit() -> void:
	var a := deg_to_rad(PENTE)
	var pe := P + E
	var hf := (pe / 2.0) * tan(a)
	var faite := Vector3(0, HT + hf + 0.1, 0)
	var dx := L / 2.0 + E / 2.0 + 0.5
	var rampant := (pe / 2.0 + DEBORD) / cos(a)
	for cote: float in [1.0, -1.0]:
		var pente_dir := Vector3(0, -sin(a), cote * cos(a))
		var nrm := Vector3(0, cos(a), cote * sin(a))
		var p0 := faite + Vector3(-dx, 0, 0)
		var p1 := faite + Vector3(dx, 0, 0)
		var p2 := p1 + pente_dir * rampant
		var p3 := p0 + pente_dir * rampant
		var up := nrm * 0.045
		var nb := _o.basis
		_g.plaque(PackedVector3Array([_monde(p0 + up), _monde(p1 + up), _monde(p2 + up), _monde(p3 + up)]), nb * nrm, "tuiles", Color.WHITE, nb * Vector3.RIGHT, nb * pente_dir)
		_g.plaque(PackedVector3Array([_monde(p0 - up), _monde(p1 - up), _monde(p2 - up), _monde(p3 - up)]), nb * -nrm, "bois_charpente", Color.WHITE, nb * pente_dir, nb * Vector3.RIGHT)
		# Rives et bandeau d'égout.
		var rot := Basis(Vector3.RIGHT, cote * a)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(0.035, 0.16, rampant), faite + Vector3(sx * dx, -0.02, 0) + pente_dir * rampant / 2.0, "bois_gris", Color(0.8, 0.8, 0.8), rot, 0.006)
		_box(Vector3(2.0 * dx, 0.14, 0.03), faite + pente_dir * rampant + Vector3(0, -0.02, 0), "bois_gris", Color(0.75, 0.75, 0.75), rot, 0.006)
		# Chevrons visibles sous le débord.
		var n := 13
		_g.calque = _details
		for i in n:
			var x := -dx + 0.2 + (2.0 * dx - 0.4) * float(i) / float(n - 1)
			_box(Vector3(0.07, 0.11, rampant - 0.1), faite + Vector3(x, 0, 0) - nrm * 0.1 + pente_dir * (rampant / 2.0), "bois_charpente", Color.WHITE, rot, 0.008)
		_g.calque = ""
	# Faîtière, légèrement affaissée au milieu comme sur une vieille charpente.
	var pts := PackedVector3Array()
	var rayons := PackedFloat32Array()
	var creux := _rng.randf_range(0.02, 0.09)
	for i in 9:
		var t := float(i) / 8.0
		pts.append(_monde(faite + Vector3(lerpf(-dx, dx, t), 0.05 - creux * sin(t * PI), 0)))
		rayons.append(0.1)
	_g.tube(pts, rayons, 8, "tuiles", Color(0.8, 0.8, 0.8))


func _cheminee(x: float) -> void:
	var hf := ((P + E) / 2.0) * tan(deg_to_rad(PENTE))
	var base := Vector3(x, HT + hf - 0.75, -0.55)
	_box(Vector3(0.62, 1.75, 0.62), base + Vector3(0, 0.8, 0), "crepi", _crepi, Basis.IDENTITY, 0.03)
	_box(Vector3(0.8, 0.09, 0.8), base + Vector3(0, 1.7, 0), "beton", Color(0.8, 0.8, 0.8), Basis.IDENTITY, 0.02)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.2, 0.5), base + Vector3(sx * 0.2, 1.84, 0), "beton", Color(0.7, 0.7, 0.7), Basis.IDENTITY, 0.01)
	_box(Vector3(0.66, 0.05, 0.66), base + Vector3(0, 1.96, 0), "beton", Color(0.75, 0.75, 0.75), Basis(Vector3.RIGHT, 0.04), 0.01)


## Gouttière de zinc sous l'égout de la façade. "decrochee" : elle pend d'un côté.
func _gouttiere(decrochee: bool) -> void:
	var a := deg_to_rad(PENTE)
	var y := HT + 0.1 - (DEBORD + E / 2.0) * tan(a) - 0.05
	var z := P / 2.0 + E / 2.0 + DEBORD + 0.07
	var dx := L / 2.0 + E / 2.0 + 0.45
	var pts := PackedVector3Array()
	var ray := PackedFloat32Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / float(n)
		var x := lerpf(dx, -dx, t)
		var lache := maxf(0.0, t - 0.68) if decrochee else 0.0
		pts.append(_monde(Vector3(x, y - 0.04 * t - lache * lache * 5.2, z + lache * 0.25)))
		ray.append(0.065)
	_g.tube(pts, ray, 8, "zinc")
	# Descente à l'angle est.
	var xd := L / 2.0 + E / 2.0 - 0.2
	var zm := P / 2.0 + E / 2.0 + 0.09
	_g.tube(PackedVector3Array([_monde(Vector3(xd, y - 0.05, z)), _monde(Vector3(xd, y - 0.25, z - 0.1)), _monde(Vector3(xd, y - 0.55, zm)), _monde(Vector3(xd, 0.35, zm)), _monde(Vector3(xd + 0.05, 0.15, zm + 0.18))]), PackedFloat32Array([0.045, 0.045, 0.045, 0.045, 0.045]), 8, "zinc")
	for i in 5:
		var x := lerpf(dx - 0.6, -dx * 0.3, float(i) / 4.0)
		_box(Vector3(0.025, 0.2, 0.025), Vector3(x, y + 0.06 - 0.04 * float(i) / 8.0, z - 0.03), "fer", Color.WHITE, Basis(Vector3.RIGHT, -0.5), 0.003)


# --- Intérieur ---

func _sol_et_plafond() -> void:
	var li := L - E
	var pi := P - E
	var lp := 0.145
	var n := int(pi / lp) + 1
	for i in n:
		var z := -pi / 2.0 + lp * (float(i) + 0.5)
		if z > pi / 2.0:
			break
		_box(Vector3(li, 0.03, lp - 0.004), Vector3(0, 0.015 + (_rng.randf() - 0.5) * 0.003, z), "plancher", Color(1, 1, 1) * (0.8 + _rng.randf() * 0.4), Basis.IDENTITY, 0.003)
	# Plafond : planches et solives apparentes.
	_box(Vector3(L + E - 0.02, 0.04, P + E - 0.02), Vector3(0, H + 0.02, 0), "bois_charpente", Color(0.9, 0.9, 0.9), Basis.IDENTITY, 0.0)
	var ns := 7
	for i in ns:
		var x := -li / 2.0 + li * (float(i) + 0.5) / float(ns)
		_box(Vector3(0.11, 0.18, pi), Vector3(x, H - 0.09, 0), "bois_charpente", Color(1, 1, 1) * (0.8 + _rng.randf() * 0.3), Basis.IDENTITY, 0.012)
	for sz: float in [-1.0, 1.0]:
		_box(Vector3(li, 0.1, 0.018), Vector3(0, 0.08, sz * (pi / 2.0 - 0.009)), "bois_meuble", Color.WHITE, Basis.IDENTITY, 0.004)
		_box(Vector3(0.018, 0.1, pi), Vector3(sz * (li / 2.0 - 0.009), 0.08, 0), "bois_meuble", Color.WHITE, Basis.IDENTITY, 0.004)


## Table de ferme, dans le volume exact de la table du jeu (1,6 x 0,8 x 0,8 m).
func _table(c: Vector3) -> void:
	_box(Vector3(1.6, 0.045, 0.8), c + Vector3(0, 0.7775, 0), "bois_meuble", Color(1.05, 1.0, 0.95), Basis.IDENTITY, 0.008)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.075, 0.755, 0.075), c + Vector3(sx * 0.7, 0.3775, sz * 0.31), "bois_meuble", Color(0.9, 0.9, 0.9), Basis.IDENTITY, 0.008)
		_box(Vector3(0.022, 0.1, 0.56), c + Vector3(sx * 0.7, 0.69, 0), "bois_meuble", Color(0.85, 0.85, 0.85), Basis.IDENTITY, 0.004)
	for sz: float in [-1.0, 1.0]:
		_box(Vector3(1.34, 0.1, 0.022), c + Vector3(0, 0.69, sz * 0.31), "bois_meuble", Color(0.85, 0.85, 0.85), Basis.IDENTITY, 0.004)


## Étagère adossée au mur du fond, dans le volume exact de celle du jeu (2 x 1,8 x 0,4 m).
func _etagere(c: Vector3) -> void:
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.04, 1.76, 0.4), c + Vector3(sx * 0.98, 0.88, 0), "bois_meuble", Color(0.8, 0.8, 0.8), Basis.IDENTITY, 0.006)
	_box(Vector3(2.0, 0.04, 0.4), c + Vector3(0, 1.78, 0), "bois_meuble", Color(0.9, 0.9, 0.9), Basis.IDENTITY, 0.006)
	for y: float in [0.1, 0.55, 0.98, 1.4]:
		_box(Vector3(1.92, 0.032, 0.37), c + Vector3(0, y, 0.005), "bois_meuble", Color(1, 1, 1) * _rng.randf_range(0.8, 1.05), Basis.IDENTITY, 0.004)
	_box(Vector3(1.94, 1.7, 0.014), c + Vector3(0, 0.9, -0.19), "bois_meuble", Color(0.6, 0.6, 0.6), Basis.IDENTITY, 0.0)
	# Quelques bocaux et boîtes oubliés sur les rayons : du décor, pas du butin.
	for y: float in [0.116, 0.566, 0.996]:
		var nb := _rng.randi() % 4
		for i in nb:
			var x := _rng.randf_range(-0.85, 0.85)
			var hb := _rng.randf_range(0.1, 0.2)
			if _rng.randf() < 0.5:
				_g.cylindre(_monde(c + Vector3(x, y, 0.02)), _monde(c + Vector3(x, y + hb, 0.02)), 0.045, 8, "verre_sale", Color(0.8, 0.9, 0.8))
			else:
				_box(Vector3(0.12, hb * 0.7, 0.1), c + Vector3(x, y + hb * 0.35, 0.02), "fer_blanc", Color(0.6, 0.58, 0.55), Basis(Vector3.UP, _rng.randf()), 0.006)


## Lanterne pendue à une solive, au milieu de la pièce.
func _lanterne(p: Vector3) -> void:
	_g.cylindre(_monde(p + Vector3(0, 0.12, 0)), _monde(Vector3(p.x, H - 0.1, p.z)), 0.006, 4, "fer")
	_box(Vector3(0.13, 0.02, 0.13), p + Vector3(0, 0.12, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	_box(Vector3(0.11, 0.02, 0.11), p + Vector3(0, -0.1, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.008, 0.22, 0.008), p + Vector3(sx * 0.05, 0.01, sz * 0.05), "fer", Color.WHITE, Basis.IDENTITY, 0.0)
	_box(Vector3(0.035, 0.07, 0.035), p + Vector3(0, -0.03, 0), "flamme", Color.WHITE, Basis.IDENTITY, 0.012)
	lampes.append(_monde(p + Vector3(0, -0.2, 0)))


# --- Le bourg ---

## Clocher-porche de l'église : une tour de pierre au-dessus de l'entrée, sa flèche d'ardoise,
## ses abat-sons, sa croix. Et de hautes fenêtres étroites le long de la nef.
func _clocher() -> void:
	var cote := 4.4
	var bas := HT - 0.4
	var haut := 15.0
	var c := Vector3(0, 0, P / 2.0 - cote / 2.0 + 0.3)
	_box(Vector3(cote, haut - bas, cote), c + Vector3(0, (haut + bas) / 2.0, 0), "pierre", _crepi, Basis.IDENTITY, 0.03)
	_box(Vector3(cote + 0.3, 0.25, cote + 0.3), c + Vector3(0, haut, 0), "pierre", _crepi * 0.9, Basis.IDENTITY, 0.03)
	var sommet := c + Vector3(0, haut + 5.5, 0)
	var d := cote / 2.0 + 0.2
	var coins := [Vector3(-d, haut + 0.12, d), Vector3(d, haut + 0.12, d), Vector3(d, haut + 0.12, -d), Vector3(-d, haut + 0.12, -d)]
	for i in 4:
		var a: Vector3 = c + coins[i]
		var b: Vector3 = c + coins[(i + 1) % 4]
		var n := (b - a).cross(sommet - a).normalized()
		if n.dot((a + b) / 2.0 - c) < 0.0:
			n = -n
		_g.plaque(PackedVector3Array([_monde(a), _monde(b), _monde(sommet)]), _o.basis * n, "tuiles", Color(0.55, 0.6, 0.7))
	_g.cylindre(_monde(sommet), _monde(sommet + Vector3(0, 1.4, 0)), 0.03, 6, "fer")
	_box(Vector3(0.7, 0.06, 0.06), sommet + Vector3(0, 1.0, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.01)
	# Abat-sons : deux baies sombres par face, sous la flèche.
	for face in 4:
		var rot := Basis(Vector3.UP, float(face) * PI / 2.0)
		for sx: float in [-0.8, 0.8]:
			_box(Vector3(0.9, 2.2, 0.08), c + rot * Vector3(sx, haut - 2.2, cote / 2.0 + 0.01), "plastique_noir", Color.WHITE, rot, 0.01)
	# Fenêtres hautes de la nef, de chaque côté.
	for cote_nef: float in [-1.0, 1.0]:
		for i in 4:
			var z := P / 2.0 - 6.0 - float(i) * 3.4
			for face: float in [1.0, -1.0]:
				_box(Vector3(0.03, 2.4, 0.8), Vector3(cote_nef * (L / 2.0 + face * (E / 2.0 + 0.01)), 3.6, z), "verre_sale", Color(0.35, 0.4, 0.6), Basis.IDENTITY, 0.005)


## Un meuble du bourg, dans le volume exact de celui qu'on ne traverse pas (voir Layout.meubles).
func _meuble(m: Dictionary) -> void:
	var t: Vector3 = m["taille"]
	var xf := _o * Transform3D(Basis(Vector3.UP, m["yaw"]), m["pos"])
	var bois := Color(1, 1, 1) * _rng.randf_range(0.75, 1.1)
	match m["genre"]:
		"table":
			_g.boite(Vector3(t.x, 0.045, t.z), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y - 0.0225, 0)), "bois_meuble", bois, 0.008)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					_g.boite(Vector3(0.07, t.y - 0.045, 0.07), xf * Transform3D(Basis.IDENTITY, Vector3(sx * (t.x / 2.0 - 0.1), (t.y - 0.045) / 2.0, sz * (t.z / 2.0 - 0.09))), "bois_meuble", bois * 0.9, 0.008)
		"banc":
			_g.boite(Vector3(t.x, 0.05, t.z - 0.1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.05)), "bois_meuble", bois, 0.008)
			_g.boite(Vector3(t.x, t.y - 0.45, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45 + (t.y - 0.45) / 2.0, -t.z / 2.0 + 0.03)), "bois_meuble", bois * 0.9, 0.008)
			for sx: float in [-1.0, 0.0, 1.0]:
				_g.boite(Vector3(0.05, 0.45, t.z - 0.1), xf * Transform3D(Basis.IDENTITY, Vector3(sx * (t.x / 2.0 - 0.05), 0.225, 0.05)), "bois_meuble", bois * 0.85, 0.006)
		"lit":
			# Un sommier de bois, un matelas, un oreiller, une couverture défaite.
			_g.boite(Vector3(t.x, 0.3, t.z), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), "bois_meuble", bois * 0.8, 0.012)
			_g.boite(Vector3(t.x - 0.04, 0.16, t.z - 0.06), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.38, 0)), "tissu", Color(0.75, 0.72, 0.65), 0.04)
			_g.boite(Vector3(t.x - 0.2, 0.1, 0.4), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.5, -t.z / 2.0 + 0.3)), "tissu", Color(0.85, 0.83, 0.78), 0.04)
			_g.boite(Vector3(t.x + 0.02, 0.06, t.z * 0.55), xf * Transform3D(Basis(Vector3.BACK, 0.03), Vector3(0, 0.48, t.z * 0.2)), "tissu", Color(0.4, 0.28, 0.25), 0.02)
			_g.boite(Vector3(t.x, 0.75, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.375, -t.z / 2.0 + 0.025)), "bois_meuble", bois, 0.012)
		"evier":
			# Un meuble bas, une cuve d'inox et son robinet.
			_g.boite(Vector3(t.x, t.y - 0.04, t.z - 0.02), xf * Transform3D(Basis.IDENTITY, Vector3(0, (t.y - 0.04) / 2.0, 0)), "bois_meuble", bois * 0.9, 0.01)
			_g.boite(Vector3(t.x + 0.02, 0.04, t.z + 0.02), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y - 0.02, 0)), "fer_blanc", Color(0.75, 0.75, 0.75), 0.008)
			_g.boite(Vector3(t.x * 0.55, 0.02, t.z * 0.6), xf * Transform3D(Basis.IDENTITY, Vector3(-t.x * 0.12, t.y + 0.002, 0.02)), "plastique_noir", Color.WHITE, 0.0)
			_g.tube(PackedVector3Array([xf * Vector3(-t.x * 0.12, t.y, -t.z / 2.0 + 0.07), xf * Vector3(-t.x * 0.12, t.y + 0.25, -t.z / 2.0 + 0.07), xf * Vector3(-t.x * 0.12, t.y + 0.25, -t.z / 2.0 + 0.22)]), PackedFloat32Array([0.014, 0.014, 0.012]), 6, "fer_blanc", Color(0.8, 0.8, 0.8))
		"frigo":
			_g.boite(t - Vector3(0.02, 0.02, 0.02), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y / 2.0, 0)), "email", Color(0.78, 0.78, 0.74), 0.03)
			_g.boite(Vector3(0.03, 0.4, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(t.x / 2.0 - 0.1, t.y * 0.62, t.z / 2.0 + 0.01)), "fer_blanc", Color(0.7, 0.7, 0.7), 0.008)
			_g.boite(Vector3(t.x - 0.02, 0.012, 0.02), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y * 0.36, t.z / 2.0)), "plastique_noir", Color.WHITE, 0.0)
		"rayon":
			# Des rayonnages ouverts : on voit les planches, pas ce qu'il y a tout au fond.
			for sx: float in [-1.0, 1.0]:
				_g.boite(Vector3(0.04, t.y, t.z), xf * Transform3D(Basis.IDENTITY, Vector3(sx * (t.x / 2.0 - 0.02), t.y / 2.0, 0)), "bois_meuble", bois * 0.85, 0.006)
			_g.boite(Vector3(t.x - 0.06, t.y - 0.04, 0.014), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y / 2.0, -t.z / 2.0 + 0.01)), "bois_meuble", bois * 0.6, 0.0)
			for i in 5:
				_g.boite(Vector3(t.x - 0.08, 0.03, t.z - 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.1 + float(i) * (t.y - 0.14) / 4.0, 0.01)), "bois_meuble", bois, 0.004)
		"comptoir":
			_g.boite(Vector3(t.x, t.y - 0.05, t.z - 0.06), xf * Transform3D(Basis.IDENTITY, Vector3(0, (t.y - 0.05) / 2.0, 0)), "bois_meuble", bois * 0.8, 0.01)
			_g.boite(Vector3(t.x + 0.06, 0.05, t.z + 0.04), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y - 0.025, 0)), "bois_meuble", bois * 1.1, 0.012)
		_:
			# Buffet, placard, armoire : une caisse et ses deux portes.
			_g.boite(t - Vector3(0.0, 0.0, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(0, t.y / 2.0, -0.015)), "bois_meuble", bois * 0.85, 0.012)
			for sx: float in [-1.0, 1.0]:
				_g.boite(Vector3(t.x / 2.0 - 0.03, t.y - 0.12, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(sx * t.x / 4.0, t.y / 2.0, t.z / 2.0 - 0.012)), "bois_meuble", bois, 0.008)
				_g.boite(Vector3(0.02, 0.1, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.06, t.y * 0.52, t.z / 2.0 + 0.015)), "fer", Color.WHITE, 0.004)
