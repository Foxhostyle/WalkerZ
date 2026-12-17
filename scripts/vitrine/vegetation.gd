extends RefCounted
## La végétation de fin d'automne : feuillus nus aux branches générées par récurrence,
## résineux sombres sur les pentes, herbe jaunie, ronciers, feuilles mortes en amas.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Terrain := preload("res://scripts/vitrine/terrain.gd")
const Matieres := preload("res://scripts/vitrine/matieres.gd")

## Arbres du premier plan : [x, z, hauteur, graine, style]
const PROCHES := [
	[-10.5, -8.0, 13.5, 21, "chene"],
	[15.5, 10.5, 11.5, 34, "chene"],
	[-3.5, -24.0, 12.0, 8, "chene"],
	[17.0, -9.0, 5.2, 5, "pommier"],
	[-17.5, -15.5, 4.6, 13, "pommier"],
	[11.5, -22.0, 5.0, 17, "pommier"],
	[-24.0, 9.0, 12.5, 55, "chene"],
	[30.0, -7.0, 12.0, 61, "chene"],
]

var herbe: MultiMeshInstance3D
var troncs: Array = []   # [position, rayon] des troncs proches, pour les collisions

var _rng := RandomNumberGenerator.new()


func construire(parent: Node3D) -> void:
	_rng.seed = 4
	_arbres_proches(parent)
	_foret(parent)
	_ronciers(parent)
	_herbe(parent)
	_feuilles(parent)


# --- Arbres ---

## Un feuillu nu, dans le repère local (pied à l'origine).
func _arbre(g: Geo, graine: int, hauteur: float, style: String, niveaux: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	var tronc := hauteur * (0.34 if style == "chene" else 0.3)
	var rayon := hauteur * (0.026 if style == "chene" else 0.034)
	var dir := Vector3(r.randf_range(-0.08, 0.08), 1.0, r.randf_range(-0.08, 0.08)).normalized()
	_branche(g, r, Vector3.ZERO, dir, tronc, rayon, 0, niveaux, style, hauteur)


func _branche(g: Geo, r: RandomNumberGenerator, base: Vector3, dir: Vector3, longueur: float, rayon: float, niveau: int, niveaux: int, style: String, hauteur: float) -> void:
	var segs := 5 if niveau == 0 else (4 if niveau < 3 else 3)
	var cotes := [10, 7, 5, 4, 3, 3, 3][mini(niveau, 6)] as int
	var pts := PackedVector3Array([base])
	var rayons := PackedFloat32Array([rayon * (1.35 if niveau == 0 else 1.0)])
	var dirs: Array[Vector3] = [dir]
	var d := dir
	var p := base
	var tortueux := 0.22 if style == "chene" else 0.34
	var fin := rayon * (0.62 if niveau < niveaux else 0.25)
	for s in segs:
		var alea := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * tortueux
		# Les branches cherchent la lumière, les rameaux fins retombent un peu.
		var tend := Vector3.UP * (0.16 if niveau < 3 else -0.1)
		if style == "pommier" and niveau >= 1:
			tend = Vector3.UP * -0.06 + Vector3(d.x, 0, d.z) * 0.2
		d = (d + alea + tend).normalized()
		p += d * longueur / float(segs)
		pts.append(p)
		rayons.append(lerpf(rayon, fin, float(s + 1) / float(segs)))
		dirs.append(d)
	g.tube(pts, rayons, cotes, "ecorce", Color(1, 1, 1) * r.randf_range(0.8, 1.15), niveau >= niveaux)
	if niveau >= niveaux:
		return
	var enfants := r.randi_range(4, 5) if niveau == 0 else r.randi_range(2, 4)
	if niveau >= 3:
		enfants = r.randi_range(2, 3)
	for k in enfants:
		var t := r.randf_range(0.45, 1.0) if niveau > 0 else r.randf_range(0.72, 1.0)
		if k == 0:
			t = 1.0   # la branche se prolonge
		var fi := t * float(segs)
		var i0 := mini(int(fi), segs - 1)
		var q := pts[i0].lerp(pts[i0 + 1], fi - float(i0))
		var rq := lerpf(rayons[i0], rayons[i0 + 1], fi - float(i0))
		var axe := dirs[mini(i0 + 1, segs)]
		var ecart := r.randf_range(0.45, 1.05) if k > 0 else r.randf_range(0.1, 0.3)
		if niveau == 0:
			ecart = r.randf_range(0.5, 0.95)
		var perp := axe.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized()
		if niveau == 0:
			# Les charpentières partent en couronne régulière autour du tronc.
			var az := TAU * (float(k) + r.randf_range(-0.25, 0.25)) / float(enfants)
			perp = Vector3(cos(az), 0, sin(az))
		var nd := (axe * cos(ecart) + perp * sin(ecart)).normalized()
		var nl := longueur * r.randf_range(0.58, 0.8)
		if niveau == 0:
			nl = hauteur * r.randf_range(0.3, 0.42)
		var nr := rq * (0.55 if k > 0 else 0.8)
		if niveau == 0:
			nr = rayon * r.randf_range(0.42, 0.58)
		_branche(g, r, q, nd, nl, maxf(nr, 0.006), niveau + 1, niveaux, style, hauteur)


func _arbres_proches(parent: Node3D) -> void:
	var groupe := Node3D.new()
	groupe.name = "Arbres"
	parent.add_child(groupe)
	for a: Array in PROCHES:
		var g := Geo.new(a[3])
		_arbre(g, a[3], a[2], a[4], 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.maillage("ecorce")
		var x: float = a[0]
		var z: float = a[1]
		mi.position = Vector3(x, Terrain.hauteur(x, z) - 0.15, z)
		groupe.add_child(mi)
		troncs.append([mi.position, a[2] * 0.035])


## La forêt : bosquets et haies d'arbres au second plan, puis les pentes boisées qui se
## perdent dans la brume. Trois plans de profondeur.
func _foret(parent: Node3D) -> void:
	var modeles: Array[ArrayMesh] = []
	for k in 6:
		var g := Geo.new(40 + k)
		_arbre(g, 70 + k, 1.0, "chene", 3 if k < 4 else 2)
		modeles.append(g.maillage("ecorce"))
	var listes: Array = [[], [], [], [], [], []]
	var sapins: Array[Transform3D] = []
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 34000:
		var x := r.randf_range(-390.0, 390.0)
		var z := r.randf_range(-390.0, 390.0)
		var e := absf(Terrain.ecart_route(x, z))
		var loin := Vector2(x - 2.0, z + 6.0).length()
		if loin < 34.0 or e < 9.0:
			continue
		# Densité : des haies le long des limites de champs, des bois sur les pentes.
		var bois := Terrain.bruit(x, z, 0.006) * 0.5 + 0.5
		var pente := smoothstep(34.0, 95.0, absf(z))
		var haie := 1.0 - smoothstep(0.0, 4.0, absf(fposmod(x + Terrain.bruit(z, 0.0, 0.02) * 18.0, 62.0) - 31.0))
		var ruisseau := 1.0 - smoothstep(0.0, 6.0, absf(z - 34.0 - Terrain.bruit(x, 0.0, 0.015) * 8.0))
		var dens := maxf(pente * smoothstep(0.25, 0.5, bois), maxf(haie * 0.25, ruisseau * 0.35) * (1.0 - pente))
		if r.randf() > dens:
			continue
		var y := Terrain.hauteur(x, z)
		var resineux := smoothstep(60.0, 170.0, absf(z)) * 0.9 + 0.08 * pente
		if r.randf() < resineux:
			var s := r.randf_range(12.0, 22.0)
			sapins.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.8, 1.1), s, s * r.randf_range(0.8, 1.1))), Vector3(x, y - 0.3, z)))
		else:
			var s := r.randf_range(8.0, 15.0)
			var k := r.randi() % 4 if loin < 115.0 else 4 + r.randi() % 2
			listes[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.85, 1.1), s)), Vector3(x, y - 0.2, z)))
	for k in 6:
		_multi(parent, "Bois%d" % k, modeles[k], listes[k], [], k < 4)
	_multi(parent, "Sapins", _sapin(), sapins, [], false)
	print("foret : %d sapins, %d feuillus" % [sapins.size(), listes[0].size() + listes[1].size() + listes[2].size() + listes[3].size() + listes[4].size() + listes[5].size()])


## Un résineux : un tronc et des étages de branches tombantes, pour la silhouette.
func _sapin() -> ArrayMesh:
	var g := Geo.new(6)
	g.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 1.0, 0)]), PackedFloat32Array([0.035, 0.004]), 5, "sapin", Color(0.5, 0.42, 0.35))
	var etages := 6
	for e in etages:
		var t := float(e) / float(etages - 1)
		var y := lerpf(0.2, 0.93, t)
		var rayon := lerpf(0.24, 0.035, pow(t, 0.8)) * (0.9 + 0.2 * fmod(float(e) * 0.37, 1.0))
		var pts := PackedVector3Array()
		var n := 7
		var centre := Vector3(0, y + 0.1, 0)
		for k in n:
			var a := TAU * float(k) / float(n) + float(e) * 0.7
			var rr := rayon * (1.0 if k % 2 == 0 else 0.62)
			pts.append(Vector3(cos(a) * rr, y - 0.06 * (1.0 - t) - (0.03 if k % 2 == 0 else 0.0), sin(a) * rr))
		for k in n:
			var a := pts[k]
			var b := pts[(k + 1) % n]
			var nrm := (b - centre).cross(a - centre).normalized()
			g.plaque(PackedVector3Array([centre, a, b]), nrm if nrm.y > 0.0 else -nrm, "sapin", Color(1, 1, 1) * (0.8 + 0.4 * fmod(float(k) * 0.61, 1.0)))
	return g.maillage("sapin")


func _multi(parent: Node3D, nom: String, mesh: Mesh, xfs: Array, couleurs: Array, ombres: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not couleurs.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, couleurs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


## Les mêmes instances que _multi, réparties en dalles carrées de "cote" mètres : le moteur ne
## dessine que les dalles en vue (et, pour les ombres, celles qui sont à portée), au lieu de
## tout le lot dès qu'un seul arbre se voit. Rien ne change à l'image.
func _multi_dalles(parent: Node3D, nom: String, mesh: Mesh, xfs: Array, ombres: bool, cote: float) -> Node3D:
	var groupe := Node3D.new()
	groupe.name = nom
	parent.add_child(groupe)
	var par_dalle := {}
	for xf: Transform3D in xfs:
		var cle := Vector2i(floori(xf.origin.x / cote), floori(xf.origin.z / cote))
		if not par_dalle.has(cle):
			par_dalle[cle] = []
		par_dalle[cle].append(xf)
	for cle: Vector2i in par_dalle:
		_multi(groupe, "%s_%d_%d" % [nom, cle.x, cle.y], mesh, par_dalle[cle], [], ombres)
	return groupe


## Ronciers et haie nue : des gerbes de tiges arquées, le long du fossé et en limite du terrain.
func _ronciers(parent: Node3D) -> void:
	var modeles: Array[ArrayMesh] = []
	for k in 3:
		var g := Geo.new(80 + k)
		var r := RandomNumberGenerator.new()
		r.seed = 300 + k
		for tige in 26:
			var az := r.randf() * TAU
			var base := Vector3(cos(az), 0, sin(az)) * r.randf_range(0.0, 0.45)
			var d := Vector3(cos(az) * r.randf_range(0.2, 0.9), 1.0, sin(az) * r.randf_range(0.2, 0.9)).normalized()
			var pts := PackedVector3Array([base])
			var ray := PackedFloat32Array([0.011])
			var p := base
			var long := r.randf_range(0.9, 2.0)
			for s in 6:
				d = (d + Vector3(r.randf_range(-0.2, 0.2), -0.3, r.randf_range(-0.2, 0.2))).normalized()
				p += d * long / 6.0
				pts.append(p)
				ray.append(lerpf(0.011, 0.003, float(s + 1) / 6.0))
				if s >= 1 and r.randf() < 0.7:
					var d2 := (d + Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-0.1, 0.7), r.randf_range(-0.9, 0.9))).normalized()
					var l2 := r.randf_range(0.2, 0.55)
					g.tube(PackedVector3Array([p, p + d2 * l2 * 0.5 + Vector3(0, 0.03, 0), p + d2 * l2]), PackedFloat32Array([0.005, 0.004, 0.002]), 3, "ecorce", Color(0.9, 0.75, 0.6), false)
			g.tube(pts, ray, 3, "ecorce", Color(1.0, 0.8, 0.65) * r.randf_range(0.7, 1.1), false)
		modeles.append(g.maillage("ecorce"))
	var listes: Array = [[], [], []]
	var r := RandomNumberGenerator.new()
	r.seed = 17
	var places: Array[Vector2] = []
	# Haie en limite ouest du terrain, et le long du fossé côté pré.
	for i in 22:
		places.append(Vector2(-16.5 + r.randf_range(-0.6, 0.6), -2.5 - float(i) * 1.05))
	for i in 46:
		var x := -48.0 + float(i) * 2.1 + r.randf_range(-0.8, 0.8)
		if r.randf() < 0.62:
			places.append(Vector2(x, Terrain.route_z(x) + Terrain.ROUTE_LARGEUR * 0.5 + 3.3 + r.randf_range(-0.3, 0.5)))
	for i in 16:
		places.append(Vector2(8.0 + float(i) * 1.2 + r.randf_range(-0.4, 0.4), -18.5 + r.randf_range(-0.5, 0.5)))
	for q in places:
		var s := r.randf_range(0.8, 1.35)
		listes[r.randi() % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.8, 1.2), s)), Vector3(q.x, Terrain.hauteur(q.x, q.y) - 0.03, q.y)))
	for k in 3:
		_multi(parent, "Ronces%d" % k, modeles[k], listes[k], [], true)


# --- Herbe ---

## Une touffe : quelques brins effilés et courbés. UV.y = hauteur le long du brin (pour le vent).
func _touffe(brins: int, largeur: float, etale: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var r := RandomNumberGenerator.new()
	r.seed = 2 + brins
	for b in brins:
		var az := r.randf() * TAU
		var base := Vector3(cos(az), 0, sin(az)) * r.randf_range(0.0, etale)
		var out := Vector3(cos(az + r.randf_range(-0.8, 0.8)), 0, sin(az + r.randf_range(-0.8, 0.8)))
		var side := out.cross(Vector3.UP).normalized() * r.randf_range(largeur * 0.6, largeur)
		var h := r.randf_range(0.45, 1.0)
		var courbe := r.randf_range(0.15, 0.7)
		var i0 := v.size()
		for s in 4:
			var t := float(s) / 3.0
			var c := base + Vector3.UP * h * (t - 0.25 * courbe * t * t) + out * courbe * t * t * h * 0.5
			var w := 1.0 - t * 0.85
			var nrm := (out * -0.5 + Vector3.UP).normalized()
			if s < 3:
				v.append(c - side * w); v.append(c + side * w)
				n.append(nrm); n.append(nrm)
				uv.append(Vector2(0, t)); uv.append(Vector2(1, t))
			else:
				v.append(c); n.append(nrm); uv.append(Vector2(0.5, 1))
		for s in 2:
			var a := i0 + s * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		idx.append_array([i0 + 4, i0 + 5, i0 + 6])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat("herbe"))
	return mesh


## Vrai si de l'herbe peut pousser ici (pas sur la route, la terre battue ni sous la maison).
func _herbe_possible(x: float, z: float) -> float:
	var m := Terrain.masques(x, z)
	if m.r > 0.25 or m.g > 0.55:
		return 0.0
	if absf(x - Terrain.MAISON.x) < Terrain.MAISON_L * 0.5 + 0.15 and absf(z - Terrain.MAISON.z) < Terrain.MAISON_P * 0.5 + 0.15:
		return 0.0
	return 1.0 - m.g * 1.2


func _herbe(parent: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var paille := Color(0.33, 0.28, 0.14)
	var olive := Color(0.15, 0.17, 0.07)
	var brun := Color(0.2, 0.15, 0.08)
	var centre := Vector2(5.0, -3.0)
	# Deux couronnes : près du tableau, des touffes fines et serrées ; plus loin, des touffes
	# plus grosses et plus rares. Les tirages vont du centre vers l'extérieur.
	for couronne in 2:
		var xfs: Array = []
		var cols: Array = []
		var total := 52000 if couronne == 0 else 16000
		for i in total:
			var rayon := 24.0 * sqrt(r.randf()) if couronne == 0 else lerpf(22.0, 70.0, pow(r.randf(), 0.8))
			var az := r.randf() * TAU
			var x := centre.x + cos(az) * rayon
			var z := centre.y + sin(az) * rayon
			var ok := _herbe_possible(x, z)
			if ok <= 0.0 or r.randf() > ok:
				continue
			# Herbe haute là où personne ne passe : le long de la clôture, du fossé, au pied des murs.
			var e := Terrain.ecart_route(x, z)
			var friche := Terrain.bruit(x, z, 0.09) * 0.5 + 0.5
			var h := lerpf(0.14, 0.42, friche) * r.randf_range(0.6, 1.3)
			h += 0.3 * (1.0 - smoothstep(0.0, 1.0, absf(e + Terrain.ROUTE_LARGEUR * 0.5 + 1.75)))
			h += 0.25 * (1.0 - smoothstep(0.0, 1.5, absf(e - Terrain.ROUTE_LARGEUR * 0.5 - 2.1)))
			var large := r.randf_range(0.8, 1.5) if couronne == 0 else r.randf_range(2.0, 3.6)
			if couronne == 1:
				h *= 1.25
			var basis := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(large, h, large))
			xfs.append(Transform3D(basis, Vector3(x, Terrain.hauteur(x, z) - 0.01, z)))
			var c := paille.lerp(olive, clampf(Terrain.bruit(x, z, 0.05) * 0.8 + 0.45 + r.randf_range(-0.25, 0.25), 0.0, 1.0))
			c = c.lerp(brun, r.randf() * 0.4)
			cols.append(c * r.randf_range(0.75, 1.2))
		var mesh := _touffe(11, 0.006, 0.11) if couronne == 0 else _touffe(8, 0.013, 0.2)
		var mmi := _multi(parent, "Herbe%d" % couronne, mesh, xfs, cols, false)
		if couronne == 0:
			herbe = mmi
		print("herbe %d : %d touffes" % [couronne, xfs.size()])


# --- Feuilles mortes ---

func _feuille() -> ArrayMesh:
	# Une feuille légèrement pliée le long de sa nervure.
	var v := PackedVector3Array([
		Vector3(0, 0, -0.5), Vector3(-0.32, 0.06, -0.15), Vector3(0, 0, -0.1), Vector3(0.32, 0.06, -0.15),
		Vector3(-0.26, 0.05, 0.25), Vector3(0, 0.0, 0.3), Vector3(0.26, 0.05, 0.25), Vector3(0, 0.02, 0.5),
	])
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	for p in v:
		uv.append(Vector2(p.x + 0.5, p.z + 0.5))
		n.append(Vector3(-p.x * 0.4, 1.0, 0.0).normalized())
	var idx := PackedInt32Array([0, 2, 1, 0, 3, 2, 1, 2, 4, 2, 5, 4, 2, 3, 6, 2, 6, 5, 4, 5, 7, 5, 6, 7])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat("feuille"))
	return mesh


## Combien de feuilles s'accumulent ici : au pied des murs, sous les arbres, dans le fossé,
## contre la clôture et les bords de la route. Le vent les pousse là où quelque chose les arrête.
func _amas(x: float, z: float) -> float:
	var d := 0.05
	var dx := absf(x - Terrain.MAISON.x) - Terrain.MAISON_L * 0.5
	var dz := absf(z - Terrain.MAISON.z) - Terrain.MAISON_P * 0.5
	if dx < 0.0 and dz < 0.0:
		return 0.0
	var mur := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()
	d += 1.0 - smoothstep(0.0, 1.1, mur)
	for a: Array in PROCHES:
		var da := Vector2(x - a[0], z - a[1]).length()
		d += 0.75 * (1.0 - smoothstep(0.0, a[2] * 0.55, da))
	var e := Terrain.ecart_route(x, z)
	d += 0.9 * (1.0 - smoothstep(0.0, 0.8, absf(e - Terrain.ROUTE_LARGEUR * 0.5 - 2.1)))
	d += 0.5 * (1.0 - smoothstep(0.0, 0.5, absf(absf(e) - Terrain.ROUTE_LARGEUR * 0.5 - 0.1)))
	d += 0.6 * (1.0 - smoothstep(0.0, 0.5, absf(e + Terrain.ROUTE_LARGEUR * 0.5 + 1.75)))
	d *= 0.55 + 0.9 * (Terrain.bruit(x, z, 0.35) * 0.5 + 0.5)
	if absf(e) < Terrain.ROUTE_LARGEUR * 0.5 - 0.3:
		d *= 0.22
	return d


func _feuilles(parent: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var xfs: Array = []
	var cols: Array = []
	var teintes := [Color(0.38, 0.24, 0.08), Color(0.22, 0.13, 0.06), Color(0.11, 0.075, 0.045), Color(0.42, 0.33, 0.11), Color(0.3, 0.19, 0.08)]
	for i in 150000:
		if xfs.size() >= 22000:
			break
		var rayon := 40.0 * pow(r.randf(), 0.7)
		var az := r.randf() * TAU
		var x := 3.0 + cos(az) * rayon
		var z := -4.0 + sin(az) * rayon
		if r.randf() * 1.6 > _amas(x, z):
			continue
		var s := r.randf_range(0.05, 0.1)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, r.randf_range(-0.35, 0.35))
		var nrm := Terrain.normale(x, z)
		var pos := Vector3(x, Terrain.hauteur(x, z) + 0.012 + r.randf() * 0.02, z)
		xfs.append(Transform3D(basis.scaled(Vector3(s, s, s)), pos + nrm * 0.0))
		var c: Color = teintes[r.randi() % teintes.size()]
		cols.append(c * r.randf_range(0.7, 1.25))
	_multi(parent, "Feuilles", _feuille(), xfs, cols, false)
