extends RefCounted
## Habillage d'une maison du jeu. Les murs qu'on ne traverse pas restent ceux de world.gd
## (mêmes cotes : scripts/layout.gd) ; ici on ne fabrique que ce qui se voit.
## Chaque maison varie selon sa graine : teinte du crépi, volets, fenêtres condamnées.
## Repère local : centre de la maison au sol, façade (porte) vers +z.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Layout := preload("res://scripts/layout.gd")
const Windows := preload("res://scripts/sim/windows.gd")

const L := Layout.HOUSE_W
const P := Layout.HOUSE_D
const H := Layout.HOUSE_H
const E := Layout.WALL
const PENTE := 36.0
const DEBORD := 0.55

var lampes: Array[Vector3] = []   # où accrocher la lumière de chaque maison (monde)

var _g: Geo
var _o := Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()
var _crepi := Color.WHITE
var _volets := Color.WHITE
var _fenetres: Array = []      # les vraies fenêtres de cette maison (sim/windows.gd)


func construire(g: Geo, centre: Vector3, graine: int) -> void:
	_g = g
	_rng.seed = 100 + graine * 17
	var dir := Layout.street_dir(centre)
	_o = Transform3D(Basis.IDENTITY if dir > 0.0 else Basis(Vector3.UP, PI), centre)
	var k := _rng.randf_range(0.82, 1.12)
	_crepi = Color(k * _rng.randf_range(0.94, 1.06), k, k * _rng.randf_range(0.88, 1.04))
	var teintes := [Color(0.8, 1.0, 1.0), Color(1.25, 0.75, 0.6), Color(0.75, 0.85, 1.25), Color(1.1, 1.05, 0.8)]
	_volets = teintes[graine % teintes.size()]
	var etagere := _o.affine_inverse() * Layout.shelf_pos(centre)
	_fenetres = Windows.of_building(int(Layout.building_at(centre).get("id", -1)))
	_murs()
	_toit()
	_cheminee(-signf(etagere.x) * 2.3)
	_gouttiere(graine % 3 == 1)
	_sol_et_plafond()
	# La table se pousse : elle est dessinée à part, avec son volume (world.gd, table_seule).
	_etagere(Vector3(etagere.x, 0, etagere.z))
	_lanterne()


func _monde(p: Vector3) -> Vector3:
	return _o * p


func _box(taille: Vector3, pos: Vector3, mat: String, teinte := Color.WHITE, rot := Basis.IDENTITY, chanfrein := 0.012) -> void:
	_g.boite(taille, _o * Transform3D(rot, pos), mat, teinte, chanfrein)


# --- Murs ---

## Les ouvertures sont celles du jeu (sim/windows.gd) : on y passe, on les brise, on les cloue.
func _murs() -> void:
	var lf := L + E
	var ls := P - E
	var porte := {"u0": lf / 2.0 - Layout.DOOR_W / 2.0, "u1": lf / 2.0 + Layout.DOOR_W / 2.0, "v0": 0.0, "v1": Layout.DOOR_H, "type": "porte"}
	var facade := _o * Transform3D(Basis.IDENTITY, Vector3(-lf / 2.0, 0, P / 2.0))
	_mur(facade, lf, _baies(Vector3(0, 0, 1), lf / 2.0, 1.0, 0.0, [porte]))
	var arriere := _o * Transform3D(Basis(Vector3.UP, PI), Vector3(lf / 2.0, 0, -P / 2.0))
	_mur(arriere, lf, _baies(Vector3(0, 0, -1), lf / 2.0, -1.0, 0.0, []))
	var est := _o * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(L / 2.0, 0, ls / 2.0))
	_mur(est, ls, _baies(Vector3(1, 0, 0), ls / 2.0, 0.0, -1.0, []))
	var ouest := _o * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-L / 2.0, 0, -ls / 2.0))
	_mur(ouest, ls, _baies(Vector3(-1, 0, 0), ls / 2.0, 0.0, 1.0, []))
	_pignon(1.0)
	_pignon(-1.0)


## Les ouvertures d'un mur, de gauche à droite : ses fenêtres (celles dont la normale, dans le
## repère de la maison, est "normale") et ce qu'on lui ajoute (la porte). L'abscisse le long du
## mur vaut milieu + kx * x + kz * z, x et z étant pris dans le repère de la maison.
func _baies(normale: Vector3, milieu: float, kx: float, kz: float, autres: Array) -> Array:
	var out := autres.duplicate()
	var inv := _o.affine_inverse()
	for f: Dictionary in _fenetres:
		if (inv.basis * (f["n"] as Vector3)).distance_to(normale) > 0.1:
			continue
		var p: Vector3 = inv * (f["pos"] as Vector3)
		var u := milieu + kx * p.x + kz * p.z
		var o := _baie(u - float(f["l"]) / 2.0, float(f["l"]))
		o["v0"] = float(f["y0"])
		o["v1"] = float(f["y0"]) + float(f["h"])
		out.append(o)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["u0"] < b["u0"])
	return out


## Une fenêtre tirée au sort : volets ouverts, volet qui pend, ou planches clouées.
func _baie(u0: float, largeur: float) -> Dictionary:
	var o := {"u0": u0, "u1": u0 + largeur, "v0": 0.95, "v1": 2.15, "type": "fenetre", "volets": [0.0, 0.0], "planches": false}
	var tirage := _rng.randf()
	if tirage < 0.35:
		pass    # autrefois des planches peintes : clouer une fenêtre est maintenant un geste du jeu
	elif tirage < 0.6:
		o["volets"] = [1.0, 1.0]
	elif tirage < 0.85:
		o["volets"] = [1.0, _rng.randf_range(0.3, 0.9)] if _rng.randf() < 0.5 else [_rng.randf_range(0.3, 0.9), 1.0]
	return o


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
	_g.boite(Vector3(u1 - u0, v1 - v0, E - 0.02), w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.01)), "crepi", _crepi, 0.015)
	_g.boite(Vector3(u1 - u0, v1 - v0, 0.02), w * Transform3D(Basis.IDENTITY, c + Vector3(0, 0, -E / 2.0 + 0.01)), "platre", Color.WHITE, 0.003)
	# Soubassement de pierre, un peu en avant de l'enduit.
	if v0 < 0.01:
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
	# Ni croisillon ni vitre ici : la vitre change d'état, c'est le monde qui la pose (world.gd).
	if o["planches"]:
		# Fenêtre condamnée : des planches clouées de travers par-dessus.
		var n := 3 + _rng.randi() % 2
		for i in n:
			var y := v0 + haut * (float(i) + 0.5) / float(n) + _rng.randf_range(-0.05, 0.05)
			var rot := Basis(Vector3.BACK, _rng.randf_range(-0.14, 0.14))
			var lp := larg + _rng.randf_range(0.35, 0.6)
			_g.boite(Vector3(lp, _rng.randf_range(0.13, 0.19), 0.025), w * Transform3D(rot, Vector3(cu + _rng.randf_range(-0.06, 0.06), y, E / 2.0 + 0.03 + 0.012 * float(i % 2))), "bois_gris", Color(1, 1, 1) * _rng.randf_range(0.75, 1.2), 0.004)
		return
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
	_g.boite(Vector3(larg + 0.5, 0.05, 0.6), w * Transform3D(Basis(Vector3.UP, 0.03), Vector3(cu, 0.0, E / 2.0 + 0.3)), "beton", Color(0.85, 0.83, 0.8), 0.015)
	# Huisserie.
	for side: float in [-1.0, 1.0]:
		_g.boite(Vector3(0.05, haut, E + 0.03), w * Transform3D(Basis.IDENTITY, Vector3(cu + side * (larg / 2.0 - 0.025), haut / 2.0, 0.0)), "bois_charpente", Color.WHITE, 0.006)
	_g.boite(Vector3(larg, 0.05, E + 0.03), w * Transform3D(Basis.IDENTITY, Vector3(cu, haut - 0.025, 0.0)), "bois_charpente", Color.WHITE, 0.006)
	# Pas de battant ici : c'est celui du jeu (scripts/world.gd) qui s'ouvre, se ferme et se barricade.


## Pignon (est ou ouest) : triangle de maçonnerie couvert d'un bardage de planches verticales.
func _pignon(cote: float) -> void:
	var pe := P + E
	var hf := (pe / 2.0) * tan(deg_to_rad(PENTE))
	var profil := PackedVector2Array([Vector2(-pe / 2.0, 0), Vector2(pe / 2.0, 0), Vector2(0, hf)])
	_g.extrusion(profil, E - 0.04, _o * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(cote * L / 2.0, H, 0)), "platre")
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
		_box(Vector3(0.026, h - bas, lp - 0.008), Vector3(cote * (L / 2.0 + E / 2.0 + 0.016 + ecart), H + (h + bas) / 2.0, z), "bois_gris", t, Basis.IDENTITY, 0.004)
	_box(Vector3(0.05, 0.14, pe + 0.1), Vector3(cote * (L / 2.0 + E / 2.0 + 0.03), H - 0.14, 0), "bois_charpente", Color.WHITE, Basis.IDENTITY, 0.008)
	_box(Vector3(0.05, 0.6, 0.5), Vector3(cote * (L / 2.0 + E / 2.0 + 0.035), H + hf * 0.42, 0), "bois_volet", _volets * 0.9, Basis.IDENTITY, 0.006)


# --- Toit ---

func _toit() -> void:
	var a := deg_to_rad(PENTE)
	var pe := P + E
	var hf := (pe / 2.0) * tan(a)
	var faite := Vector3(0, H + hf + 0.1, 0)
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
		for i in n:
			var x := -dx + 0.2 + (2.0 * dx - 0.4) * float(i) / float(n - 1)
			_box(Vector3(0.07, 0.11, rampant - 0.1), faite + Vector3(x, 0, 0) - nrm * 0.1 + pente_dir * (rampant / 2.0), "bois_charpente", Color.WHITE, rot, 0.008)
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
	var base := Vector3(x, H + hf - 0.75, -0.55)
	_box(Vector3(0.62, 1.75, 0.62), base + Vector3(0, 0.8, 0), "crepi", _crepi, Basis.IDENTITY, 0.03)
	_box(Vector3(0.8, 0.09, 0.8), base + Vector3(0, 1.7, 0), "beton", Color(0.8, 0.8, 0.8), Basis.IDENTITY, 0.02)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.2, 0.5), base + Vector3(sx * 0.2, 1.84, 0), "beton", Color(0.7, 0.7, 0.7), Basis.IDENTITY, 0.01)
	_box(Vector3(0.66, 0.05, 0.66), base + Vector3(0, 1.96, 0), "beton", Color(0.75, 0.75, 0.75), Basis(Vector3.RIGHT, 0.04), 0.01)


## Gouttière de zinc sous l'égout de la façade. "decrochee" : elle pend d'un côté.
func _gouttiere(decrochee: bool) -> void:
	var a := deg_to_rad(PENTE)
	var y := H + 0.1 - (DEBORD + E / 2.0) * tan(a) - 0.05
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


## La même table, seule, centrée sur l'origine : pour un meuble qui se déplace.
func table_seule(g: Geo) -> void:
	_g = g
	_o = Transform3D.IDENTITY
	_table(Vector3.ZERO)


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
			var genre := _rng.randf()
			var pied := c + Vector3(x, y, 0.02)
			if genre < 0.45:
				# Un bocal : ce qu'il contient se voit (confiture, cornichons, miel, tomates), l'épaule, le couvercle.
				var dedans: Color = [Color(0.5, 0.08, 0.1), Color(0.3, 0.42, 0.14), Color(0.85, 0.58, 0.12), Color(0.7, 0.2, 0.1), Color(0.75, 0.7, 0.5)][_rng.randi() % 5]
				_g.tube(PackedVector3Array([_monde(pied), _monde(pied + Vector3(0, hb * 0.72, 0)), _monde(pied + Vector3(0, hb * 0.84, 0)), _monde(pied + Vector3(0, hb * 0.9, 0))]),
					PackedFloat32Array([0.043, 0.045, 0.034, 0.034]), 9, "email", dedans)
				_g.cylindre(_monde(pied + Vector3(0, hb * 0.9, 0)), _monde(pied + Vector3(0, hb, 0)), 0.038, 9, "fer_blanc", [Color(0.75, 0.6, 0.25), Color(0.6, 0.15, 0.12), Color(0.7, 0.7, 0.68)][_rng.randi() % 3])
			elif genre < 0.75:
				# Une boîte de conserve : le fer-blanc, et son étiquette de couleur.
				var etiquette: Color = [Color(0.7, 0.16, 0.12), Color(0.2, 0.4, 0.2), Color(0.85, 0.7, 0.2), Color(0.2, 0.3, 0.55)][_rng.randi() % 4]
				var hc := minf(hb, 0.13)
				_g.cylindre(_monde(pied), _monde(pied + Vector3(0, hc, 0)), 0.04, 9, "fer_blanc", Color(0.75, 0.74, 0.72))
				_g.tube(PackedVector3Array([_monde(pied + Vector3(0, hc * 0.14, 0)), _monde(pied + Vector3(0, hc * 0.86, 0))]), PackedFloat32Array([0.0412, 0.0412]), 9, "peint", etiquette, false)
			else:
				# Une boîte de carton (biscuits, pâtes, lessive), un bandeau clair en travers.
				var carton: Color = [Color(0.75, 0.55, 0.3), Color(0.25, 0.4, 0.6), Color(0.7, 0.25, 0.2), Color(0.8, 0.78, 0.7)][_rng.randi() % 4]
				var tourne := Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4))
				_box(Vector3(0.13, hb, 0.07), pied + Vector3(0, hb * 0.5, 0), "peint", carton, tourne, 0.004)
				_box(Vector3(0.134, hb * 0.3, 0.074), pied + Vector3(0, hb * 0.6, 0), "peint", carton.lightened(0.45), tourne, 0.002)


## Lanterne pendue à une solive, au milieu de la pièce.
func _lanterne() -> void:
	var p := Vector3(0, 2.52, 0)
	_g.cylindre(_monde(p + Vector3(0, 0.12, 0)), _monde(Vector3(0, H - 0.1, 0)), 0.006, 4, "fer")
	_box(Vector3(0.13, 0.02, 0.13), p + Vector3(0, 0.12, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	_box(Vector3(0.11, 0.02, 0.11), p + Vector3(0, -0.1, 0), "fer", Color.WHITE, Basis.IDENTITY, 0.004)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.008, 0.22, 0.008), p + Vector3(sx * 0.05, 0.01, sz * 0.05), "fer", Color.WHITE, Basis.IDENTITY, 0.0)
	_box(Vector3(0.035, 0.07, 0.035), p + Vector3(0, -0.03, 0), "flamme", Color.WHITE, Basis.IDENTITY, 0.012)
	lampes.append(_monde(p + Vector3(0, -0.2, 0)))
