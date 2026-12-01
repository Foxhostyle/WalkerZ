extends RefCounted
## La maison : une maison de moyenne montagne, crépi sur soubassement de pierre, pignons
## bardés de planches, toit pentu à débord. Cotes réelles (porte 0,95 x 2,08 m, murs de 35 cm).
## Repère local : centre de la maison au sol, façade (porte) vers +z.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Terrain := preload("res://scripts/vitrine/terrain.gd")

const L := Terrain.MAISON_L
const P := Terrain.MAISON_P
const E := 0.35          # épaisseur des murs
const H := 2.75          # hauteur des murs sous le toit
const PLANCHER := 0.18   # niveau du plancher au-dessus du sol
const PENTE := 40.0
const DEBORD := 0.6
const SOL_Y := 0.22

var origine := Transform3D(Basis.IDENTITY, Vector3(Terrain.MAISON.x, SOL_Y, Terrain.MAISON.z))
var solides: Array = []          # [taille, transform] des volumes qu'on ne traverse pas
var lampes: Array[Light3D] = []
var flammes: Array[Node3D] = []

var _g: Geo
var _rng := RandomNumberGenerator.new()


func construire(parent: Node3D) -> Node3D:
	_rng.seed = 11
	_g = Geo.new(3)
	_murs()
	_toit()
	_cheminee()
	_gouttiere()
	_sol_et_plafond()
	_meubles()
	_abords()
	var noeud := _g.poser(parent, "Maison")
	_lumieres(noeud)
	_collisions(noeud)
	return noeud


func monde(p: Vector3) -> Vector3:
	return origine * p


func _box(taille: Vector3, pos: Vector3, mat: String, teinte := Color.WHITE, rot := Basis.IDENTITY, chanfrein := 0.012, solide := false) -> void:
	var xf := origine * Transform3D(rot, pos)
	_g.boite(taille, xf, mat, teinte, chanfrein)
	if solide:
		solides.append([taille, xf])


# --- Murs ---

func _murs() -> void:
	var porte := {"u0": L / 2.0 - 0.475, "u1": L / 2.0 + 0.475, "v0": 0.0, "v1": PLANCHER + 2.08, "type": "porte"}
	var fen_g := {"u0": 1.3, "u1": 2.35, "v0": PLANCHER + 0.95, "v1": PLANCHER + 2.2, "type": "fenetre", "volets": [1.0, 0.92]}
	var fen_d := {"u0": L - 2.35, "u1": L - 1.3, "v0": PLANCHER + 0.95, "v1": PLANCHER + 2.2, "type": "fenetre", "volets": [0.35, 1.0], "lampe": true}
	var facade := origine * Transform3D(Basis.IDENTITY, Vector3(-L / 2.0, 0, P / 2.0 - E / 2.0))
	_mur(facade, L, [fen_g, porte, fen_d])
	var arriere := origine * Transform3D(Basis(Vector3.UP, PI), Vector3(L / 2.0, 0, -P / 2.0 + E / 2.0))
	_mur(arriere, L, [{"u0": 5.6, "u1": 6.5, "v0": PLANCHER + 1.0, "v1": PLANCHER + 2.1, "type": "fenetre", "volets": [0.0, 0.0]}])
	var est := origine * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(L / 2.0 - E / 2.0, 0, P / 2.0 - E))
	_mur(est, P - 2.0 * E, [{"u0": 1.5, "u1": 2.5, "v0": PLANCHER + 0.95, "v1": PLANCHER + 2.2, "type": "fenetre", "volets": [1.0, 1.0]}])
	var ouest := origine * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-L / 2.0 + E / 2.0, 0, -P / 2.0 + E))
	_mur(ouest, P - 2.0 * E, [{"u0": 3.4, "u1": 4.2, "v0": PLANCHER + 1.2, "v1": PLANCHER + 2.1, "type": "fenetre", "volets": [0.0, 0.0]}])
	_pignon(1.0)
	_pignon(-1.0)


## Un mur le long de l'axe x du repère "w" (extérieur vers +z), percé d'ouvertures.
func _mur(w: Transform3D, longueur: float, ouvertures: Array) -> void:
	var u := 0.0
	for o: Dictionary in ouvertures:
		_pan(w, u, o["u0"], 0.0, H)
		if o["v0"] > 0.0:
			_pan(w, o["u0"], o["u1"], 0.0, o["v0"])
		_pan(w, o["u0"], o["u1"], o["v1"], H)
		u = o["u1"]
		if o["type"] == "porte":
			_porte(w, o)
		else:
			_fenetre(w, o)
	_pan(w, u, longueur, 0.0, H)


func _pan(w: Transform3D, u0: float, u1: float, v0: float, v1: float) -> void:
	if u1 - u0 < 0.01 or v1 - v0 < 0.01:
		return
	var c := Vector3((u0 + u1) / 2.0, (v0 + v1) / 2.0, 0.0)
	var taille := Vector3(u1 - u0, v1 - v0, E - 0.02)
	_g.boite(taille, w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.01)), "crepi", Color.WHITE, 0.02)
	_g.boite(Vector3(u1 - u0, v1 - v0, 0.02), w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, -E / 2.0 + 0.01)), "platre", Color.WHITE, 0.003)
	solides.append([Vector3(u1 - u0, v1 - v0, E), w * Transform3D(Basis.IDENTITY, c)])
	# Soubassement de pierre, un peu en avant de l'enduit.
	if v0 < 0.01:
		var hs := minf(0.62, v1)
		_g.boite(Vector3(u1 - u0 + 0.06, hs, 0.08), w * Transform3D(Basis.IDENTITY, Vector3(c.x, hs / 2.0, E / 2.0 + 0.012)), "pierre", Color.WHITE, 0.025)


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
	_g.boite(Vector3(larg + 0.5, 0.2, 0.1), w * Transform3D(Basis.IDENTITY, Vector3(cu, v1 + 0.1, E / 2.0 - 0.035)), "bois_charpente", Color.WHITE, 0.015)
	_g.boite(Vector3(larg + 0.16, 0.07, E + 0.12), w * Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(cu, v0 - 0.025, 0.05)), "beton", Color.WHITE, 0.012)
	# Dormant et croisillons, en retrait dans l'épaisseur du mur.
	var zf := 0.02
	for side: float in [-1.0, 1.0]:
		_g.boite(Vector3(0.055, haut, 0.06), w * Transform3D(Basis.IDENTITY, Vector3(cu + side * (larg / 2.0 - 0.027), cv, zf)), "peint", blanc, 0.006)
		_g.boite(Vector3(larg, 0.055, 0.06), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv + side * (haut / 2.0 - 0.027), zf)), "peint", blanc, 0.006)
	_g.boite(Vector3(0.05, haut - 0.1, 0.05), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv, zf)), "peint", blanc, 0.006)
	_g.boite(Vector3(larg - 0.1, 0.03, 0.035), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv + haut * 0.17, zf)), "peint", blanc, 0.004)
	_g.boite(Vector3(larg - 0.1, haut - 0.1, 0.006), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv, zf)), "verre", Color.WHITE, 0.0)
	solides.append([Vector3(larg, haut, 0.06), w * Transform3D(Basis.IDENTITY, Vector3(cu, cv, zf))])
	# Volets : 1 = ouvert, plaqué contre la façade ; valeurs plus basses = entrebâillé ; 0 = pas de volet.
	var volets: Array = o["volets"]
	for k in 2:
		var ouverture: float = volets[k]
		if ouverture <= 0.0:
			continue
		var side := -1.0 if k == 0 else 1.0
		var gond := Vector3(cu + side * (larg / 2.0 + 0.01), cv, E / 2.0 + 0.03)
		var angle := side * (PI - ouverture * PI) * -1.0
		var affaisse := 0.0
		if ouverture < 0.9:
			affaisse = 0.05 * side   # un gond a lâché : le volet pend
		var base := w * Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.FORWARD, affaisse), gond)
		_volet(base, side, larg / 2.0, haut + 0.04)
	if o.has("lampe"):
		o["pos"] = w * Vector3(cu, v0 + 0.02, -0.1)
		_lampe_fenetre = o["pos"]


var _lampe_fenetre := Vector3.ZERO


## Un volet de planches avec ses barres en Z. Il part du gond et s'étend vers l'extérieur de la baie.
func _volet(base: Transform3D, side: float, larg: float, haut: float) -> void:
	var n := 4
	var lp := larg / float(n)
	var teinte := Color(0.8 + _rng.randf() * 0.3, 0.9 + _rng.randf() * 0.2, 1.0)
	for i in n:
		var x := side * (lp * (float(i) + 0.5))
		var dh := _rng.randf() * 0.012
		_g.boite(Vector3(lp - 0.006, haut - dh, 0.026), base * Transform3D(Basis.IDENTITY, Vector3(x, -dh / 2.0, 0.0)), "bois_volet", teinte * (0.85 + _rng.randf() * 0.3), 0.004)
	for v: float in [-0.32, 0.32]:
		_g.boite(Vector3(larg - 0.04, 0.09, 0.022), base * Transform3D(Basis.IDENTITY, Vector3(side * larg / 2.0, v * haut, -0.024)), "bois_volet", teinte * 0.9, 0.004)
	var diag := Vector2(larg - 0.08, 0.64 * haut).length()
	_g.boite(Vector3(diag, 0.08, 0.02), base * Transform3D(Basis(Vector3.BACK, side * atan2(0.64 * haut, larg - 0.08)), Vector3(side * larg / 2.0, 0.0, -0.023)), "bois_volet", teinte * 0.9, 0.004)
	for v: float in [-0.32, 0.32]:
		_g.boite(Vector3(0.22, 0.03, 0.006), base * Transform3D(Basis.IDENTITY, Vector3(side * 0.1, v * haut, 0.016)), "fer", Color.WHITE, 0.002)


func _porte(w: Transform3D, o: Dictionary) -> void:
	var cu: float = (o["u0"] + o["u1"]) / 2.0
	var larg: float = o["u1"] - o["u0"]
	var haut: float = o["v1"] - PLANCHER
	_g.boite(Vector3(larg + 0.55, 0.22, 0.12), w * Transform3D(Basis.IDENTITY, Vector3(cu, o["v1"] + 0.11, E / 2.0 - 0.04)), "bois_charpente", Color.WHITE, 0.015)
	# Seuil et marche de pierre.
	_g.boite(Vector3(larg, PLANCHER, E), w * Transform3D(Basis.IDENTITY, Vector3(cu, PLANCHER / 2.0, 0.0)), "beton", Color(0.9, 0.88, 0.84), 0.01)
	_g.boite(Vector3(larg + 0.5, 0.11, 0.5), w * Transform3D(Basis(Vector3.UP, 0.03), Vector3(cu, 0.045, E / 2.0 + 0.25)), "beton", Color(0.85, 0.83, 0.8), 0.02)
	solides.append([Vector3(larg + 0.5, 0.11, 0.5), w * Transform3D(Basis.IDENTITY, Vector3(cu, 0.045, E / 2.0 + 0.25))])
	solides.append([Vector3(larg, PLANCHER, E), w * Transform3D(Basis.IDENTITY, Vector3(cu, PLANCHER / 2.0, 0.0))])
	# Huisserie.
	for side: float in [-1.0, 1.0]:
		_g.boite(Vector3(0.06, haut, 0.1), w * Transform3D(Basis.IDENTITY, Vector3(cu + side * (larg / 2.0 - 0.03), PLANCHER + haut / 2.0, -0.05)), "bois_charpente", Color.WHITE, 0.006)
	_g.boite(Vector3(larg, 0.06, 0.1), w * Transform3D(Basis.IDENTITY, Vector3(cu, PLANCHER + haut - 0.03, -0.05)), "bois_charpente", Color.WHITE, 0.006)
	# Battant entrouvert vers l'intérieur, gond à gauche (vu de dehors).
	var gond := w * Transform3D(Basis(Vector3.UP, 1.05), Vector3(cu - larg / 2.0 + 0.06, PLANCHER, -0.09))
	var lb := larg - 0.12
	var n := 5
	for i in n:
		var lp := lb / float(n)
		_g.boite(Vector3(lp - 0.004, haut - 0.08, 0.04), gond * Transform3D(Basis.IDENTITY, Vector3(lp * (float(i) + 0.5), (haut - 0.08) / 2.0 + 0.01, 0.0)), "bois_volet", Color(0.75, 0.8, 0.85) * (0.85 + _rng.randf() * 0.3), 0.004)
	for v: float in [0.25, 1.0, 1.75]:
		_g.boite(Vector3(lb, 0.11, 0.025), gond * Transform3D(Basis.IDENTITY, Vector3(lb / 2.0, v, -0.03)), "bois_volet", Color(0.7, 0.75, 0.8), 0.004)
	_g.boite(Vector3(0.13, 0.025, 0.05), gond * Transform3D(Basis.IDENTITY, Vector3(lb - 0.1, 1.02, 0.045)), "fer", Color.WHITE, 0.006)
	solides.append([Vector3(lb, haut, 0.05), gond * Transform3D(Basis.IDENTITY, Vector3(lb / 2.0, haut / 2.0, 0.0))])


## Pignon (est ou ouest) : triangle de maçonnerie couvert d'un bardage de planches verticales.
func _pignon(cote: float) -> void:
	var hf := (P / 2.0) * tan(deg_to_rad(PENTE))
	var x := cote * (L / 2.0 - E / 2.0)
	var profil := PackedVector2Array([Vector2(-P / 2.0, 0), Vector2(P / 2.0, 0), Vector2(0, hf)])
	_g.extrusion(profil, E - 0.04, origine * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, H, 0)), "platre")
	var lp := 0.15
	var n := int(P / lp)
	for i in n:
		var z := -P / 2.0 + lp * (float(i) + 0.5)
		var h := hf * (1.0 - absf(z) / (P / 2.0)) + 0.12
		var bas := -0.1 - _rng.randf() * 0.05
		if h - bas < 0.08:
			continue
		var t := Color(1, 1, 1) * (0.75 + _rng.randf() * 0.45)
		var ecart := (_rng.randf() - 0.5) * 0.012
		_box(Vector3(0.026, h - bas, lp - 0.008), Vector3(cote * (L / 2.0 + 0.016) + ecart * cote, H + (h + bas) / 2.0, z), "bois_gris", t, Basis.IDENTITY, 0.004)
	# Planche de rive basse et petite ouverture de grenier.
	_box(Vector3(0.05, 0.14, P + 0.1), Vector3(cote * (L / 2.0 + 0.03), H - 0.14, 0), "bois_charpente", Color.WHITE, Basis.IDENTITY, 0.008)
	_box(Vector3(0.05, 0.6, 0.5), Vector3(cote * (L / 2.0 + 0.035), H + hf * 0.42, 0), "bois_volet", Color(0.8, 0.85, 0.9), Basis.IDENTITY, 0.006)


# --- Toit ---

func _toit() -> void:
	var a := deg_to_rad(PENTE)
	var hf := (P / 2.0) * tan(a)
	var faite := Vector3(0, H + hf + 0.1, 0)
	var dx := L / 2.0 + 0.55
	var rampant := (P / 2.0 + DEBORD) / cos(a)
	for cote: float in [1.0, -1.0]:
		var pente_dir := Vector3(0, -sin(a), cote * cos(a))
		var nrm := Vector3(0, cos(a), cote * sin(a))
		var p0 := faite + Vector3(-dx, 0, 0)
		var p1 := faite + Vector3(dx, 0, 0)
		var p2 := p1 + pente_dir * rampant
		var p3 := p0 + pente_dir * rampant
		var up := nrm * 0.045
		_g.plaque(PackedVector3Array([monde(p0 + up), monde(p1 + up), monde(p2 + up), monde(p3 + up)]), nrm, "tuiles", Color.WHITE, Vector3.RIGHT, pente_dir)
		_g.plaque(PackedVector3Array([monde(p0 - up), monde(p1 - up), monde(p2 - up), monde(p3 - up)]), -nrm, "bois_charpente", Color.WHITE, pente_dir, Vector3.RIGHT)
		# Rives et bandeau d'égout.
		var rot := Basis(Vector3.RIGHT, cote * a)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(0.035, 0.16, rampant), faite + Vector3(sx * dx, -0.02, 0) + pente_dir * rampant / 2.0, "bois_gris", Color(0.8, 0.8, 0.8), rot, 0.006)
		_box(Vector3(2.0 * dx, 0.14, 0.03), faite + pente_dir * rampant + Vector3(0, -0.02, 0), "bois_gris", Color(0.75, 0.75, 0.75), rot, 0.006)
		# Chevrons visibles sous le débord.
		var n := 15
		for i in n:
			var x := -dx + 0.2 + (2.0 * dx - 0.4) * float(i) / float(n - 1)
			_box(Vector3(0.07, 0.11, rampant - 0.1), faite + Vector3(x, 0, 0) - nrm * 0.1 + pente_dir * (rampant / 2.0), "bois_charpente", Color.WHITE, rot, 0.008)
	# Faîtière, légèrement affaissée au milieu comme sur une vieille charpente.
	var pts := PackedVector3Array()
	var rayons := PackedFloat32Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(monde(faite + Vector3(lerpf(-dx, dx, t), 0.05 - 0.05 * sin(t * PI), 0)))
		rayons.append(0.1)
	_g.tube(pts, rayons, 8, "tuiles", Color(0.8, 0.8, 0.8))


func _cheminee() -> void:
	var hf := (P / 2.0) * tan(deg_to_rad(PENTE))
	var base := Vector3(-2.3, H + hf - 0.75, -0.55)
	_box(Vector3(0.62, 1.75, 0.62), base + Vector3(0, 0.8, 0), "crepi", Color.WHITE, Basis.IDENTITY, 0.03)
	_box(Vector3(0.8, 0.09, 0.8), base + Vector3(0, 1.7, 0), "beton", Color(0.8, 0.8, 0.8), Basis.IDENTITY, 0.02)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.2, 0.5), base + Vector3(sx * 0.2, 1.84, 0), "beton", Color(0.7, 0.7, 0.7), Basis.IDENTITY, 0.01)
	_box(Vector3(0.66, 0.05, 0.66), base + Vector3(0, 1.96, 0), "beton", Color(0.75, 0.75, 0.75), Basis(Vector3.RIGHT, 0.04), 0.01)


## Gouttière de zinc sous l'égout de la façade : elle s'est décrochée d'un côté et pend.
func _gouttiere() -> void:
	var a := deg_to_rad(PENTE)
	var y := H + 0.1 - DEBORD * tan(a) - 0.05
	var z := P / 2.0 + DEBORD + 0.07
	var dx := L / 2.0 + 0.5
	var pts := PackedVector3Array()
	var ray := PackedFloat32Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / float(n)
		var x := lerpf(dx, -dx, t)
		# Pente normale vers la descente (à l'est), puis la partie ouest qui s'affaisse.
		var chute := 0.04 * t + maxf(0.0, t - 0.68) * maxf(0.0, t - 0.68) * 5.2
		pts.append(monde(Vector3(x, y - chute, z + maxf(0.0, t - 0.68) * 0.25)))
		ray.append(0.065)
	_g.tube(pts, ray, 8, "zinc")
	# Descente à l'angle est, avec son coude.
	var d0 := Vector3(L / 2.0 - 0.2, y - 0.05, z)
	var d1 := Vector3(L / 2.0 - 0.2, y - 0.25, z - 0.1)
	var d2 := Vector3(dx - 0.6, 0.35, P / 2.0 + 0.09)
	var d2b := Vector3(L / 2.0 - 0.2, 0.35, P / 2.0 + 0.09)
	_g.tube(PackedVector3Array([monde(d0), monde(d1), monde(Vector3(d2b.x, y - 0.55, d2b.z)), monde(d2b), monde(d2b + Vector3(0.05, -0.2, 0.18))]), PackedFloat32Array([0.045, 0.045, 0.045, 0.045, 0.045]), 8, "zinc")
	for i in 5:
		var x := lerpf(dx - 0.6, -dx * 0.3, float(i) / 4.0)
		_box(Vector3(0.025, 0.2, 0.025), Vector3(x, y + 0.06 - 0.04 * float(i) / 8.0, z - 0.03), "fer", Color.WHITE, Basis(Vector3.RIGHT, -0.5), 0.003)


# --- Intérieur ---

func _sol_et_plafond() -> void:
	var li := L - 2.0 * E
	var pi := P - 2.0 * E
	var lp := 0.145
	var n := int(pi / lp) + 1
	for i in n:
		var z := -pi / 2.0 + lp * (float(i) + 0.5)
		if z > pi / 2.0:
			break
		_box(Vector3(li, 0.03, lp - 0.004), Vector3(0, PLANCHER - 0.015 + (_rng.randf() - 0.5) * 0.003, z), "plancher", Color(1, 1, 1) * (0.8 + _rng.randf() * 0.4), Basis.IDENTITY, 0.003)
	_box(Vector3(li, PLANCHER - 0.03, pi), Vector3(0, (PLANCHER - 0.03) / 2.0, 0), "beton", Color(0.5, 0.5, 0.5), Basis.IDENTITY, 0.0)
	solides.append([Vector3(li, PLANCHER, pi), origine * Transform3D(Basis.IDENTITY, Vector3(0, PLANCHER / 2.0, 0))])
	# Plafond : solives apparentes et planches.
	_box(Vector3(L - 0.1, 0.04, P - 0.1), Vector3(0, H + 0.02, 0), "bois_charpente", Color(0.9, 0.9, 0.9), Basis.IDENTITY, 0.0)
	var ns := 8
	for i in ns:
		var x := -li / 2.0 + li * (float(i) + 0.5) / float(ns)
		_box(Vector3(0.11, 0.18, pi), Vector3(x, H - 0.09, 0), "bois_charpente", Color(1, 1, 1) * (0.8 + _rng.randf() * 0.3), Basis.IDENTITY, 0.012)
	# Plinthes.
	for sz: float in [-1.0, 1.0]:
		_box(Vector3(li, 0.1, 0.018), Vector3(0, PLANCHER + 0.05, sz * (pi / 2.0 - 0.009)), "bois_meuble", Color.WHITE, Basis.IDENTITY, 0.004)


## Position de la table (monde), pour la mise en scène.
func table_monde() -> Vector3:
	return monde(Vector3(2.4, PLANCHER + 0.76, -0.4))


func _meubles() -> void:
	var y0 := PLANCHER
	# Table de ferme et ses objets : ce qu'on vient chercher dans les maisons.
	var t := Vector3(2.4, y0, -0.4)
	var rt := Basis(Vector3.UP, 0.12)
	for i in 5:
		_box(Vector3(1.7, 0.035, 0.168), t + rt * Vector3(0, 0.74, -0.34 + 0.17 * float(i)), "bois_meuble", Color(1, 1, 1) * (0.85 + _rng.randf() * 0.3), rt, 0.005)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.07, 0.72, 0.07), t + rt * Vector3(sx * 0.75, 0.36, sz * 0.33), "bois_meuble", Color.WHITE, rt, 0.008)
		_box(Vector3(0.03, 0.09, 0.62), t + rt * Vector3(sx * 0.75, 0.66, 0), "bois_meuble", Color.WHITE, rt, 0.004)
	for sz: float in [-1.0, 1.0]:
		_box(Vector3(1.46, 0.09, 0.03), t + rt * Vector3(0, 0.66, sz * 0.33), "bois_meuble", Color.WHITE, rt, 0.004)
	solides.append([Vector3(1.7, 0.76, 0.85), origine * Transform3D(rt, t + Vector3(0, 0.38, 0))])
	_objets_table(t + Vector3(0, 0.758, 0), rt)
	_chaise(t + rt * Vector3(-0.4, 0, 0.75), Basis(Vector3.UP, 0.3), false)
	_chaise(t + rt * Vector3(0.75, 0, -0.95), Basis(Vector3.UP, 2.4), true)
	# Buffet contre le mur du fond.
	var b := Vector3(-0.6, y0, -P / 2.0 + E + 0.26)
	_box(Vector3(1.5, 0.9, 0.48), b + Vector3(0, 0.45, 0), "bois_meuble", Color(0.8, 0.75, 0.7), Basis.IDENTITY, 0.012, true)
	_box(Vector3(1.56, 0.035, 0.52), b + Vector3(0, 0.915, 0), "bois_meuble", Color(0.9, 0.85, 0.8), Basis.IDENTITY, 0.008)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.66, 0.7, 0.02), b + Vector3(sx * 0.36, 0.42, 0.245), "bois_meuble", Color(0.7, 0.66, 0.6), Basis(Vector3.UP, -0.5 if sx > 0.0 else 0.0), 0.006)
		_box(Vector3(0.03, 1.0, 0.3), b + Vector3(sx * 0.72, 1.43, -0.08), "bois_meuble", Color(0.8, 0.75, 0.7), Basis.IDENTITY, 0.006)
	for k in 3:
		_box(Vector3(1.44, 0.025, 0.3), b + Vector3(0, 1.25 + 0.34 * float(k), -0.08), "bois_meuble", Color(0.85, 0.8, 0.75), Basis.IDENTITY, 0.005)
	for k in 5:
		var px := -0.55 + 0.26 * float(k) + _rng.randf() * 0.05
		_assiette(b + Vector3(px, 1.27, -0.1))
	_bocal(b + Vector3(-0.4, 1.6, -0.08), Color(0.5, 0.42, 0.25))
	_bocal(b + Vector3(-0.18, 1.6, -0.06), Color(0.35, 0.3, 0.2))
	_bocal(b + Vector3(0.45, 1.6, -0.1), Color(0.45, 0.4, 0.3))
	# Étagère murale, cadre et calendrier au-dessus de la table ; caisse de pommes dessous.
	var mur_z := -P / 2.0 + E
	_box(Vector3(1.3, 0.03, 0.2), Vector3(3.0, y0 + 1.55, mur_z + 0.1), "bois_meuble", Color(0.9, 0.85, 0.8), Basis(Vector3.BACK, -0.015), 0.005)
	for sx: float in [-0.5, 0.5]:
		_box(Vector3(0.025, 0.16, 0.16), Vector3(3.0 + sx, y0 + 1.46, mur_z + 0.09), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	_bocal(Vector3(2.55, y0 + 1.565, mur_z + 0.1), Color(0.42, 0.3, 0.16))
	_bocal(Vector3(2.7, y0 + 1.565, mur_z + 0.11), Color(0.3, 0.33, 0.22))
	_bocal(Vector3(2.9, y0 + 1.565, mur_z + 0.09), Color(0.5, 0.45, 0.3))
	_box(Vector3(0.2, 0.13, 0.12), Vector3(3.25, y0 + 1.63, mur_z + 0.1), "peint", Color(0.3, 0.33, 0.4), Basis(Vector3.UP, 0.2), 0.006)
	_box(Vector3(0.11, 0.2, 0.11), Vector3(3.5, y0 + 1.665, mur_z + 0.1), "fer_blanc", Color(0.55, 0.55, 0.5), Basis(Vector3.UP, -0.3), 0.01)
	_box(Vector3(0.52, 0.4, 0.025), Vector3(4.6, y0 + 1.6, mur_z + 0.014), "bois_meuble", Color(0.7, 0.65, 0.6), Basis(Vector3.BACK, 0.035), 0.006)
	_box(Vector3(0.44, 0.32, 0.008), Vector3(4.6, y0 + 1.6, mur_z + 0.028), "peint", Color(0.42, 0.44, 0.4), Basis(Vector3.BACK, 0.035), 0.0)
	_box(Vector3(0.24, 0.34, 0.006), Vector3(5.35, y0 + 1.5, mur_z + 0.005), "peint", Color(0.66, 0.62, 0.52), Basis(Vector3.BACK, -0.02), 0.0)
	var caisse := Vector3(3.6, y0, mur_z + 0.32)
	for k in 3:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.5, 0.07, 0.012), caisse + Vector3(0, 0.05 + 0.09 * float(k), sz * 0.17), "bois_gris", Color(1.2, 1.1, 1.0), Basis.IDENTITY, 0.003)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(0.012, 0.07, 0.34), caisse + Vector3(sx * 0.25, 0.05 + 0.09 * float(k), 0), "bois_gris", Color(1.2, 1.1, 1.0), Basis.IDENTITY, 0.003)
	_box(Vector3(0.5, 0.012, 0.34), caisse + Vector3(0, 0.012, 0), "bois_gris", Color(1.1, 1.0, 0.9), Basis.IDENTITY, 0.003)
	# Rideau tiré à moitié sur la fenêtre est.
	_box(Vector3(0.03, 1.45, 0.42), Vector3(L / 2.0 - E - 0.03, y0 + 1.58, 0.42), "tissu", Color(0.3, 0.28, 0.24), Basis(Vector3.RIGHT, 0.02), 0.012)
	# Poêle à bois et son tuyau, dans l'angle ouest.
	var p := Vector3(-L / 2.0 + E + 0.55, y0, -1.9)
	_box(Vector3(0.9, 0.03, 0.9), p + Vector3(0, 0.015, 0), "fer", Color(0.8, 0.8, 0.8), Basis.IDENTITY, 0.004)
	_box(Vector3(0.5, 0.68, 0.56), p + Vector3(0, 0.46, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.03, true)
	_box(Vector3(0.56, 0.04, 0.62), p + Vector3(0, 0.82, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.012)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.05, 0.13, 0.05), p + Vector3(sx * 0.2, 0.065, sz * 0.23), "fer", Color.WHITE, Basis.IDENTITY, 0.01)
	_box(Vector3(0.02, 0.26, 0.3), p + Vector3(0.255, 0.48, 0), "fer", Color(0.6, 0.6, 0.6), Basis.IDENTITY, 0.006)
	_g.tube(PackedVector3Array([monde(p + Vector3(0, 0.84, -0.12)), monde(p + Vector3(0, 1.9, -0.12)), monde(p + Vector3(-0.1, 2.15, -0.2)), monde(p + Vector3(-0.1, H, -0.2))]), PackedFloat32Array([0.07, 0.07, 0.07, 0.07]), 10, "fer")
	# Tapis usé devant le poêle, banc sous la fenêtre, manteau accroché près de la porte.
	_box(Vector3(1.9, 0.012, 1.3), Vector3(-1.6, y0 + 0.008, 0.7), "tissu", Color(0.3, 0.2, 0.17), Basis(Vector3.UP, 0.2), 0.004)
	_box(Vector3(1.5, 0.008, 0.9), Vector3(-1.6, y0 + 0.016, 0.7), "tissu", Color(0.38, 0.33, 0.25), Basis(Vector3.UP, 0.2), 0.003)
	var fa := Vector3(-2.9, y0, 1.25)
	_box(Vector3(0.85, 0.42, 0.8), fa + Vector3(0, 0.3, 0), "tissu", Color(0.3, 0.32, 0.27), Basis(Vector3.UP, 0.5), 0.07, true)
	_box(Vector3(0.85, 0.6, 0.2), fa + Basis(Vector3.UP, 0.5) * Vector3(0, 0.62, -0.32), "tissu", Color(0.28, 0.3, 0.25), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.15), 0.07)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.16, 0.3, 0.8), fa + Basis(Vector3.UP, 0.5) * Vector3(sx * 0.45, 0.52, 0), "tissu", Color(0.28, 0.3, 0.25), Basis(Vector3.UP, 0.5), 0.06)
	# Patère et manteau à droite de la porte.
	var pat := Vector3(1.4, y0 + 1.7, P / 2.0 - E - 0.02)
	_box(Vector3(0.7, 0.09, 0.025), pat, "bois_meuble", Color.WHITE, Basis.IDENTITY, 0.005)
	_box(Vector3(0.42, 0.95, 0.09), pat + Vector3(0.1, -0.52, -0.06), "tissu", Color(0.2, 0.22, 0.2), Basis(Vector3.FORWARD, 0.03), 0.04)
	_box(Vector3(0.12, 0.7, 0.08), pat + Vector3(-0.15, -0.46, -0.07), "tissu", Color(0.2, 0.22, 0.2), Basis(Vector3.FORWARD, -0.08), 0.035)
	# La batte, posée contre le mur à droite en entrant (comme dans le prototype).
	var bt := Vector3(0.95, y0, P / 2.0 - E - 0.12)
	var haut_b := bt + Vector3(0.06, 0.82, 0.07)
	_g.tube(PackedVector3Array([monde(bt), monde(bt.lerp(haut_b, 0.35)), monde(bt.lerp(haut_b, 0.7)), monde(haut_b)]), PackedFloat32Array([0.017, 0.018, 0.03, 0.033]), 10, "buche", Color(1.1, 1.0, 0.85))


func _chaise(pos: Vector3, rot: Basis, renversee: bool) -> void:
	var r := rot
	var p := pos
	if renversee:
		r = rot * Basis(Vector3.RIGHT, -PI / 2.0 + 0.06)
		p = pos + Vector3(0, 0.21, 0)
	_box(Vector3(0.42, 0.03, 0.4), p + r * Vector3(0, 0.45, 0), "bois_meuble", Color(0.9, 0.85, 0.8), r, 0.006)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.04, 0.45, 0.04), p + r * Vector3(sx * 0.18, 0.225, 0.17), "bois_meuble", Color.WHITE, r, 0.006)
		_box(Vector3(0.04, 0.95, 0.04), p + r * Vector3(sx * 0.18, 0.475, -0.18), "bois_meuble", Color.WHITE, r * Basis(Vector3.RIGHT, -0.05), 0.006)
	for v: float in [0.62, 0.78, 0.92]:
		_box(Vector3(0.36, 0.05, 0.018), p + r * Vector3(0, v, -0.2 - (v - 0.45) * 0.05), "bois_meuble", Color(0.9, 0.85, 0.8), r, 0.005)
	if not renversee:
		solides.append([Vector3(0.42, 0.9, 0.42), origine * Transform3D(rot, pos + Vector3(0, 0.45, 0))])


func _assiette(pos: Vector3) -> void:
	_g.tube(PackedVector3Array([monde(pos), monde(pos + Vector3(0, 0.012, 0)), monde(pos + Vector3(0, 0.022, 0))]), PackedFloat32Array([0.05, 0.085, 0.105]), 14, "email", Color(0.72, 0.7, 0.64))


func _bocal(pos: Vector3, teinte: Color) -> void:
	_g.cylindre(monde(pos), monde(pos + Vector3(0, 0.16, 0)), 0.05, 12, "email", teinte)
	_g.cylindre(monde(pos + Vector3(0, 0.16, 0)), monde(pos + Vector3(0, 0.18, 0)), 0.045, 12, "fer_blanc", Color(0.5, 0.5, 0.5))


## Les objets à ramasser du prototype, posés sur la table : conserves, eau, bandage, piles,
## antibiotiques, allumettes. Et une bougie.
func _objets_table(t: Vector3, rt: Basis) -> void:
	# Conserves : corps de fer blanc, étiquette de papier.
	for k: Array in [[-0.45, 0.1, Color(0.42, 0.36, 0.2)], [-0.3, -0.05, Color(0.3, 0.36, 0.3)], [-0.52, -0.12, Color(0.5, 0.45, 0.35)]]:
		var c := t + rt * Vector3(k[0], 0, k[1])
		_g.cylindre(monde(c), monde(c + Vector3(0, 0.11, 0)), 0.037, 14, "fer_blanc", Color(0.62, 0.62, 0.6))
		_g.cylindre(monde(c + Vector3(0, 0.012, 0)), monde(c + Vector3(0, 0.098, 0)), 0.0378, 14, "peint", k[2])
	# Une conserve ouverte, couchée.
	var c2 := t + rt * Vector3(-0.1, 0.037, 0.22)
	_g.cylindre(monde(c2), monde(c2 + rt * Vector3(0.11, 0, 0.02)), 0.037, 14, "fer_blanc", Color(0.6, 0.6, 0.58))
	# Bouteilles d'eau.
	for k: Array in [[0.15, -0.15], [0.26, -0.05]]:
		var c := t + rt * Vector3(k[0], 0, k[1])
		_g.tube(PackedVector3Array([monde(c), monde(c + Vector3(0, 0.17, 0)), monde(c + Vector3(0, 0.215, 0)), monde(c + Vector3(0, 0.245, 0))]), PackedFloat32Array([0.035, 0.035, 0.014, 0.014]), 12, "email", Color(0.16, 0.25, 0.22))
		_g.cylindre(monde(c + Vector3(0, 0.245, 0)), monde(c + Vector3(0, 0.262, 0)), 0.016, 10, "peint", Color(0.25, 0.3, 0.4))
	# Bandage roulé, boîte d'antibiotiques, piles, allumettes.
	var bd := t + rt * Vector3(0.52, 0.03, 0.12)
	_g.cylindre(monde(bd + rt * Vector3(-0.035, 0, 0)), monde(bd + rt * Vector3(0.035, 0, 0)), 0.03, 12, "tissu", Color(0.78, 0.76, 0.7))
	_box(Vector3(0.1, 0.03, 0.06), t + rt * Vector3(0.5, 0.015, -0.2), "peint", Color(0.75, 0.76, 0.74), rt * Basis(Vector3.UP, 0.5), 0.003)
	_box(Vector3(0.055, 0.014, 0.036), t + rt * Vector3(0.02, 0.007, 0.05), "peint", Color(0.5, 0.42, 0.2), rt * Basis(Vector3.UP, -0.7), 0.002)
	for i in 3:
		var pl := t + rt * Vector3(0.3 + 0.03 * float(i), 0.0075, 0.26 + 0.01 * float(i))
		_g.cylindre(monde(pl + rt * Vector3(0, 0, -0.025)), monde(pl + rt * Vector3(0.006 * float(i), 0, 0.025)), 0.0075, 8, "peint", Color(0.25, 0.25, 0.22))
	# Bougie plantée dans une soucoupe.
	var bg := t + rt * Vector3(-0.05, 0, -0.18)
	_assiette(bg)
	_g.cylindre(monde(bg + Vector3(0, 0.01, 0)), monde(bg + Vector3(0, 0.12, 0)), 0.012, 8, "email", Color(0.78, 0.74, 0.62))
	_bougie = monde(bg + Vector3(0, 0.14, 0))


var _bougie := Vector3.ZERO


# --- Abords ---

func _abords() -> void:
	# Tas de bois contre le mur est, sous le débord du toit.
	var x0 := L / 2.0 + 0.05
	for rang in 6:
		var n := 11 - (rang % 2)
		var z := -P / 2.0 + 0.5
		for i in n:
			var r := 0.075 + _rng.randf() * 0.04
			z += r
			if rang % 2 == 1 and i == 0:
				z += 0.08
			var y := 0.09 + float(rang) * 0.165 + _rng.randf() * 0.015
			var a := Vector3(x0 + 0.02 + _rng.randf() * 0.05, y, z)
			var bb := a + Vector3(0.42 + _rng.randf() * 0.06, (_rng.randf() - 0.5) * 0.02, (_rng.randf() - 0.5) * 0.03)
			_g.tube(PackedVector3Array([monde(a), monde(bb)]), PackedFloat32Array([r, r * (0.9 + _rng.randf() * 0.15)]), 7, "buche", Color(1, 1, 1) * (0.7 + _rng.randf() * 0.5))
			z += r
	solides.append([Vector3(0.55, 1.05, 2.3), origine * Transform3D(Basis.IDENTITY, Vector3(x0 + 0.28, 0.5, -P / 2.0 + 1.6))])
	# Billot et hache de fendage, près du tas.
	var bl := Vector3(x0 + 1.5, 0, -1.0)
	_g.tube(PackedVector3Array([monde(bl), monde(bl + Vector3(0, 0.42, 0))]), PackedFloat32Array([0.24, 0.22]), 12, "buche", Color(0.8, 0.75, 0.7))
	solides.append([Vector3(0.44, 0.42, 0.44), origine * Transform3D(Basis.IDENTITY, bl + Vector3(0, 0.21, 0))])
	# Banc de planches à gauche de la porte, seau de zinc renversé.
	var bc := Vector3(-1.75, 0, P / 2.0 + 0.3)
	_box(Vector3(1.3, 0.04, 0.3), bc + Vector3(0, 0.44, 0), "bois_gris", Color.WHITE, Basis(Vector3.FORWARD, 0.02), 0.006)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.04, 0.44, 0.28), bc + Vector3(sx * 0.52, 0.21, 0), "bois_gris", Color.WHITE, Basis(Vector3.FORWARD, sx * 0.06), 0.006)
	solides.append([Vector3(1.3, 0.46, 0.3), origine * Transform3D(Basis.IDENTITY, bc + Vector3(0, 0.23, 0))])
	var se := Vector3(-3.2, 0.13, P / 2.0 + 0.75)
	_g.tube(PackedVector3Array([monde(se), monde(se + Vector3(0.3, 0.02, 0.08))]), PackedFloat32Array([0.11, 0.145]), 12, "zinc", Color.WHITE, false)
	# Paillasson.
	_box(Vector3(0.7, 0.02, 0.42), Vector3(0.0, 0.11, P / 2.0 + 0.26), "tissu", Color(0.22, 0.18, 0.13), Basis(Vector3.UP, 0.08), 0.004)


# --- Lumières de la maison ---

func _lumieres(noeud: Node3D) -> void:
	# Bougie sur la table.
	var b := OmniLight3D.new()
	b.position = _bougie
	b.light_color = Color(1.0, 0.6, 0.28)
	b.light_energy = 0.55
	b.set_meta("energie", 0.55)
	b.omni_range = 6.5
	b.omni_attenuation = 1.4
	b.shadow_enabled = true
	b.shadow_bias = 0.03
	b.light_volumetric_fog_energy = 0.4
	noeud.add_child(b)
	lampes.append(b)
	flammes.append(b)
	# Lampe-tempête sur l'appui de la fenêtre de droite : c'est elle qu'on voit de la route.
	var l := OmniLight3D.new()
	l.position = _lampe_fenetre + Vector3(0, 0.22, -0.12)
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 4.0
	l.set_meta("energie", 4.0)
	l.omni_range = 8.0
	l.omni_attenuation = 1.2
	l.shadow_enabled = true
	l.shadow_bias = 0.03
	l.light_volumetric_fog_energy = 1.5
	noeud.add_child(l)
	lampes.append(l)
	flammes.append(l)
	var g := Geo.new(5)
	var lp := _lampe_fenetre + Vector3(0, 0.0, -0.12)
	g.cylindre(lp, lp + Vector3(0, 0.07, 0), 0.055, 10, "fer", Color(0.6, 0.6, 0.6))
	g.cylindre(lp + Vector3(0, 0.3, 0), lp + Vector3(0, 0.34, 0), 0.04, 10, "fer", Color(0.6, 0.6, 0.6))
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		g.cylindre(lp + Vector3(cos(a) * 0.05, 0.07, sin(a) * 0.05), lp + Vector3(cos(a) * 0.04, 0.3, sin(a) * 0.04), 0.004, 4, "fer")
	g.tube(PackedVector3Array([lp + Vector3(0, 0.1, 0), lp + Vector3(0, 0.17, 0), lp + Vector3(0, 0.26, 0)]), PackedFloat32Array([0.006, 0.018, 0.002]), 6, "flamme", Color.WHITE, false)
	g.tube(PackedVector3Array([_bougie - Vector3(0, 0.02, 0), _bougie + Vector3(0, 0.005, 0), _bougie + Vector3(0, 0.035, 0)]), PackedFloat32Array([0.003, 0.008, 0.001]), 6, "flamme", Color.WHITE, false)
	var lueurs := g.poser(noeud, "Flammes", false)
	flammes.append(lueurs)


func _collisions(noeud: Node3D) -> void:
	var corps := StaticBody3D.new()
	corps.name = "Collisions"
	for s: Array in solides:
		var forme := BoxShape3D.new()
		forme.size = s[0]
		var col := CollisionShape3D.new()
		col.shape = forme
		col.transform = s[1]
		corps.add_child(col)
	noeud.add_child(corps)
