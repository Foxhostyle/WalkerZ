extends RefCounted
## Ce qui meuble les abords : clôture qui penche, portillon, boîte aux lettres, poteaux
## électriques et leurs fils, camionnette garée dans la cour.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Terrain := preload("res://scripts/vitrine/terrain.gd")

var solides: Array = []   # [taille, transform]

var _g: Geo
var _rng := RandomNumberGenerator.new()


func construire(parent: Node3D) -> Node3D:
	_rng.seed = 23
	_g = Geo.new(9)
	_cloture()
	_poteaux()
	_camionnette(Transform3D(Basis(Vector3.UP, PI - 0.25) * Basis(Vector3.BACK, 0.022), Vector3(12.3, Terrain.hauteur(12.3, -12.6), -12.6)))
	var noeud := _g.poser(parent, "Accessoires")
	var corps := StaticBody3D.new()
	for s: Array in solides:
		var forme := BoxShape3D.new()
		forme.size = s[0]
		var col := CollisionShape3D.new()
		col.shape = forme
		col.transform = s[1]
		corps.add_child(col)
	noeud.add_child(corps)
	return noeud


func _sol(x: float, z: float) -> Vector3:
	return Vector3(x, Terrain.hauteur(x, z), z)


# --- Clôture ---

func _cloture() -> void:
	# Le long de la route, côté maison. Un passage devant l'allée, un autre pour la cour.
	var sommets: Array[Vector3] = []
	var penche: Array[Basis] = []
	var x := -16.5
	var portillon := Vector2(1.05, 2.95)
	while x < 5.6:
		if x > portillon.x - 0.3 and x < portillon.y:
			x = portillon.y
			sommets.append(Vector3.INF)   # coupure : pas de lisse à travers le passage
			penche.append(Basis.IDENTITY)
		var z := Terrain.route_z(x) - Terrain.ROUTE_LARGEUR * 0.5 - 1.75
		var b := Basis(Vector3.RIGHT, _rng.randf_range(-0.09, 0.09)) * Basis(Vector3.BACK, _rng.randf_range(-0.07, 0.07))
		if _rng.randf() < 0.18:
			b = Basis(Vector3.RIGHT, _rng.randf_range(0.12, 0.28)) * b   # celui-ci a vraiment lâché
		var h := _rng.randf_range(1.05, 1.2)
		var pied := _sol(x, z)
		_g.boite(Vector3(0.09, h + 0.3, 0.09), Transform3D(b, pied + b * Vector3(0, h / 2.0 - 0.15, 0)), "bois_gris", Color(1, 1, 1) * _rng.randf_range(0.75, 1.1), 0.012)
		solides.append([Vector3(0.12, h, 0.12), Transform3D(Basis.IDENTITY, pied + Vector3(0, h / 2.0, 0))])
		sommets.append(pied)
		penche.append(b)
		x += _rng.randf_range(1.9, 2.25)
		if absf(x - portillon.x) < 0.9:
			x = portillon.x - 0.25
	for i in sommets.size() - 1:
		if sommets[i] == Vector3.INF or sommets[i + 1] == Vector3.INF:
			continue
		for niveau: float in [0.42, 0.9]:
			var a := sommets[i] + penche[i] * Vector3(0, niveau, 0.06)
			var c := sommets[i + 1] + penche[i + 1] * Vector3(0, niveau, 0.06)
			if _rng.randf() < 0.12:
				c = sommets[i + 1].lerp(sommets[i], 0.25) + Vector3(0, 0.04, 0.2)   # lisse tombée d'un bout
			elif _rng.randf() < 0.07:
				continue
			var d := c - a
			var bx := d.normalized()
			var bz := bx.cross(Vector3.UP).normalized()
			var by := bz.cross(bx)
			_g.boite(Vector3(d.length() + 0.14, 0.1, 0.022), Transform3D(Basis(bx, by, bz), (a + c) / 2.0), "bois_gris", Color(1, 1, 1) * _rng.randf_range(0.7, 1.15), 0.004)
		var dir := sommets[i + 1] - sommets[i]
		var ax := Vector3(dir.x, 0, dir.z).normalized()
		solides.append([Vector3(dir.length(), 1.0, 0.1), Transform3D(Basis(ax, Vector3.UP, ax.cross(Vector3.UP)), (sommets[i] + sommets[i + 1]) / 2.0 + Vector3(0, 0.5, 0))])
	# Portillon resté ouvert, tourné vers la cour, qui touche terre par un coin.
	var zp := Terrain.route_z(portillon.x) - Terrain.ROUTE_LARGEUR * 0.5 - 1.75
	var gond := Transform3D(Basis(Vector3.UP, 1.9) * Basis(Vector3.BACK, -0.05), _sol(portillon.x - 0.25, zp) + Vector3(0, 0.08, 0))
	for k in 7:
		var hp := 0.95 + 0.06 * sin(float(k) * 1.1)
		_g.boite(Vector3(0.085, hp, 0.02), gond * Transform3D(Basis.IDENTITY, Vector3(0.12 + 0.125 * float(k), hp / 2.0, 0)), "bois_gris", Color(1, 1, 1) * _rng.randf_range(0.8, 1.15), 0.004)
	for v: float in [0.22, 0.75]:
		_g.boite(Vector3(0.95, 0.08, 0.022), gond * Transform3D(Basis.IDENTITY, Vector3(0.5, v, -0.022)), "bois_gris", Color(0.9, 0.9, 0.9), 0.004)
	_g.boite(Vector3(1.05, 0.07, 0.02), gond * Transform3D(Basis(Vector3.BACK, 0.52), Vector3(0.5, 0.48, -0.024)), "bois_gris", Color(0.9, 0.9, 0.9), 0.004)
	# Boîte aux lettres sur son piquet, de l'autre côté du passage.
	var bl := _sol(portillon.y + 0.25, zp + 0.15)
	var bb := Basis(Vector3.BACK, 0.07) * Basis(Vector3.UP, 0.2)
	_g.boite(Vector3(0.07, 1.15, 0.07), Transform3D(bb, bl + bb * Vector3(0, 0.5, 0)), "bois_gris", Color.WHITE, 0.01)
	_g.boite(Vector3(0.26, 0.2, 0.38), Transform3D(bb, bl + bb * Vector3(0, 1.17, 0.05)), "peint", Color(0.2, 0.27, 0.22), 0.025)
	_g.boite(Vector3(0.2, 0.012, 0.01), Transform3D(bb, bl + bb * Vector3(0, 1.2, 0.243)), "fer", Color.WHITE, 0.002)


# --- Poteaux électriques ---

func _poteaux() -> void:
	var xs := [-94.0, -62.0, -30.0, 2.5, 34.0, 66.0, 98.0]
	var tetes: Array = []
	for i in xs.size():
		var x: float = xs[i]
		var z := Terrain.route_z(x) + Terrain.ROUTE_LARGEUR * 0.5 + 4.6
		var pied := _sol(x, z) - Vector3(0, 0.3, 0)
		var b := Basis(Vector3.RIGHT, _rng.randf_range(-0.03, 0.03)) * Basis(Vector3.BACK, _rng.randf_range(-0.035, 0.035))
		if i == 2:
			b = Basis(Vector3.BACK, 0.085) * Basis(Vector3.RIGHT, 0.04)
		var h := 8.3
		var haut := pied + b * Vector3(0, h, 0)
		_g.tube(PackedVector3Array([pied, pied.lerp(haut, 0.5), haut]), PackedFloat32Array([0.14, 0.115, 0.09]), 8, "bois_gris", Color(0.75, 0.7, 0.62))
		var bras := Transform3D(b, pied + b * Vector3(0, h - 0.45, 0))
		_g.boite(Vector3(0.09, 0.11, 1.7), bras, "bois_gris", Color(0.8, 0.75, 0.7), 0.01)
		var liste: Array[Vector3] = []
		for k in 3:
			var p := bras * Vector3(0, 0.055, -0.72 + 0.72 * float(k))
			_g.cylindre(p, p + b * Vector3(0, 0.13, 0), 0.03, 6, "email", Color(0.5, 0.55, 0.52))
			liste.append(p + b * Vector3(0, 0.13, 0))
		tetes.append(liste)
		if absf(x) < 40.0:
			solides.append([Vector3(0.3, 4.0, 0.3), Transform3D(Basis.IDENTITY, pied + Vector3(0, 2.0, 0))])
	for i in tetes.size() - 1:
		for k in 3:
			var a: Vector3 = tetes[i][k]
			var c: Vector3 = tetes[i + 1][k]
			if i == 4 and k == 0:
				# Un fil a cédé : il pend du poteau jusqu'au sol.
				var sol := _sol(a.x + 3.5, a.z - 1.2)
				_fil(a, sol + Vector3(0, 0.03, 0), 0.4, true)
				continue
			_fil(a, c, _rng.randf_range(0.5, 0.75), false)
	# Branchement de la maison : du poteau d'en face jusqu'au pignon est.
	var depart: Vector3 = tetes[3][0]
	_fil(depart, Vector3(Terrain.MAISON.x + Terrain.MAISON_L * 0.5 + 0.05, 0.22 + 3.9, Terrain.MAISON.z + 0.6), 0.55, false)


func _fil(a: Vector3, c: Vector3, fleche: float, tombe: bool) -> void:
	var pts := PackedVector3Array()
	var ray := PackedFloat32Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(c, t)
		if tombe:
			p = a.lerp(c, pow(t, 2.2))
			p.y = lerpf(a.y, c.y, pow(t, 0.75))
		else:
			p.y -= fleche * 4.0 * t * (1.0 - t)
		pts.append(p)
		ray.append(0.011)
	_g.tube(pts, ray, 3, "fil", Color.WHITE, false)


# --- Camionnette ---

## Une fourgonnette anguleuse des années 90, sale, un pneu à plat. Repère local : avant vers -z,
## origine au sol sous le centre.
func _camionnette(xf: Transform3D) -> void:
	var larg := 1.62
	var teinte := Color(1.0, 1.0, 1.0)
	# Profil de la caisse (plan z vers l'arrière = x du profil, y la hauteur).
	var profil := PackedVector2Array([
		Vector2(-2.0, 0.34), Vector2(-2.03, 0.62), Vector2(-1.98, 0.86), Vector2(-1.18, 0.98),
		Vector2(-0.62, 1.56), Vector2(-0.45, 1.74), Vector2(1.98, 1.78), Vector2(2.05, 1.7),
		Vector2(2.07, 0.5), Vector2(2.0, 0.34),
	])
	var cote := xf * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
	_g.extrusion(profil, larg, cote, "carrosserie", teinte)
	solides.append([Vector3(larg, 1.75, 4.1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0))])
	# Vitres : pare-brise, vitres de portes, lunettes arrière.
	var noir := Color(0.25, 0.27, 0.28)
	var pb_a := Vector3(0, 1.0, -1.15)
	var pb_b := Vector3(0, 1.54, -0.63)
	var pente := (pb_b - pb_a)
	var ang := atan2(pente.y, pente.z)
	_g.boite(Vector3(larg - 0.2, 0.012, pente.length() - 0.08), xf * Transform3D(Basis(Vector3.RIGHT, -ang), (pb_a + pb_b) / 2.0 + Vector3(0, 0.012, -0.012)), "verre_sale", noir, 0.004)
	for s: float in [-1.0, 1.0]:
		var vit := PackedVector2Array([Vector2(-1.02, 1.03), Vector2(-0.56, 1.52), Vector2(0.2, 1.54), Vector2(0.2, 1.03)])
		_g.extrusion(vit, 0.012, xf * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(s * (larg / 2.0 + 0.004), 0, 0)), "verre_sale", noir)
		# Joints de portes, poignée, rétroviseur, baguette.
		_g.boite(Vector3(0.008, 0.95, 0.012), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.002), 0.82, 0.24)), "plastique_noir", Color.WHITE, 0.0)
		_g.boite(Vector3(0.008, 0.6, 0.012), xf * Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(s * (larg / 2.0 + 0.002), 1.12, -1.0)), "plastique_noir", Color.WHITE, 0.0)
		_g.boite(Vector3(0.02, 0.03, 0.13), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.01), 0.95, 0.1)), "plastique_noir", Color.WHITE, 0.004)
		_g.boite(Vector3(0.1, 0.14, 0.05), xf * Transform3D(Basis(Vector3.UP, s * 0.3), Vector3(s * (larg / 2.0 + 0.09), 1.12, -0.98)), "plastique_noir", Color.WHITE, 0.015)
		_g.boite(Vector3(0.014, 0.07, 3.3), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 + 0.007), 0.6, 0.15)), "plastique_noir", Color.WHITE, 0.004)
		# Passages de roue et roues. La roue avant gauche est à plat : la caisse penche déjà (voir xf).
		for z: float in [-1.32, 1.3]:
			_g.cylindre(xf * Vector3(s * (larg / 2.0 - 0.22), 0.36, z), xf * Vector3(s * (larg / 2.0 + 0.012), 0.36, z), 0.37, 14, "plastique_noir")
			var plat := 0.045 if (s < 0.0 and z < 0.0) else 0.0
			_g.cylindre(xf * Vector3(s * (larg / 2.0 - 0.2), 0.3 - plat, z), xf * Vector3(s * (larg / 2.0 + 0.02), 0.3 - plat, z), 0.3, 16, "pneu")
			_g.cylindre(xf * Vector3(s * (larg / 2.0 + 0.0), 0.3 - plat, z), xf * Vector3(s * (larg / 2.0 + 0.03), 0.3 - plat, z), 0.17, 10, "zinc", Color(0.7, 0.7, 0.7))
		# Phares, clignotants, feux arrière (éteints : des cabochons ternes).
		_g.boite(Vector3(0.3, 0.17, 0.04), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.56, 0.72, -2.02)), "email", Color(0.62, 0.64, 0.62), 0.015)
		_g.boite(Vector3(0.12, 0.34, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.7, 1.05, 2.065)), "email", Color(0.34, 0.12, 0.1), 0.01)
		_g.boite(Vector3(0.6, 0.5, 0.012), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.38, 1.36, 2.062)), "verre_sale", noir, 0.004)
	# Calandre, pare-chocs, plaque, essuie-glace, galerie de toit.
	_g.boite(Vector3(0.7, 0.15, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.74, -2.015)), "plastique_noir", Color.WHITE, 0.008)
	_g.boite(Vector3(larg + 0.06, 0.2, 0.14), xf * Transform3D(Basis(Vector3.BACK, 0.03), Vector3(0, 0.44, -2.04)), "plastique_noir", Color.WHITE, 0.04)
	_g.boite(Vector3(larg + 0.06, 0.2, 0.14), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 2.07)), "plastique_noir", Color.WHITE, 0.04)
	_g.boite(Vector3(0.5, 0.11, 0.01), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.44, -2.115)), "email", Color(0.6, 0.6, 0.55), 0.002)
	_g.boite(Vector3(0.012, 0.012, 0.5), xf * Transform3D(Basis(Vector3.RIGHT, -ang) * Basis(Vector3.UP, 1.1), Vector3(-0.2, 1.1, -1.08)), "plastique_noir", Color.WHITE, 0.002)
	for z: float in [0.1, 1.0, 1.8]:
		_g.boite(Vector3(larg - 0.05, 0.025, 0.04), xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.86, z)), "fer", Color.WHITE, 0.006)
		for s: float in [-1.0, 1.0]:
			_g.boite(Vector3(0.025, 0.09, 0.03), xf * Transform3D(Basis.IDENTITY, Vector3(s * (larg / 2.0 - 0.06), 1.82, z)), "fer", Color.WHITE, 0.004)
