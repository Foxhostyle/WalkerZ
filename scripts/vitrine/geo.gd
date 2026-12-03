extends RefCounted
## Chantier de géométrie : on y empile des pièces (boîtes chanfreinées, tubes, extrusions),
## rangées par matière, puis "poser" crée un seul maillage par matière.
## Couleur de sommet : rgb = teinte de la pièce, a = nombre au hasard propre à la pièce.

const Matieres := preload("res://scripts/vitrine/matieres.gd")

var _surfaces: Dictionary = {}  # nom de matière -> {v, n, uv, c, i}
var _rng := RandomNumberGenerator.new()


func _init(graine: int = 1) -> void:
	_rng.seed = graine


## Un calque range à part ce qu'on empile tant qu'il est posé : "int:" + la matière, par exemple.
## Cela permet de traiter autrement l'intérieur d'une maison (on ne le dessine pas de loin).
var calque := ""


## La matière d'une surface, sans son calque.
static func matiere_de(nom: String) -> String:
	return nom.get_slice(":", 1) if nom.contains(":") else nom


func _surface(mat: String) -> Dictionary:
	mat = calque + mat
	if not _surfaces.has(mat):
		_surfaces[mat] = {
			"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"c": PackedColorArray(), "i": PackedInt32Array(),
		}
	return _surfaces[mat]


func _teinte(teinte: Color) -> Color:
	return Color(teinte.r, teinte.g, teinte.b, _rng.randf())


## Boîte aux arêtes chanfreinées (les normales adoucies accrochent la lumière sur les arêtes).
## "xf" place le centre de la boîte. UV en mètres : u le long du plus grand côté.
func boite(taille: Vector3, xf: Transform3D, mat: String, teinte := Color.WHITE, chanfrein := 0.012) -> void:
	var s := _surface(mat)
	var h := taille * 0.5
	var b := minf(chanfrein, minf(h.x, minf(h.y, h.z)) * 0.45)
	var col := _teinte(teinte)
	var base: int = s.v.size()
	var long_axis := 0
	if taille.y >= taille.x and taille.y >= taille.z:
		long_axis = 1
	elif taille.z >= taille.x and taille.z >= taille.y:
		long_axis = 2
	var du := _rng.randf() * 7.0
	var nb := xf.basis.orthonormalized()
	# 8 coins x 3 axes : le sommet (coin, axe) appartient à la face perpendiculaire à l'axe.
	for corner in 8:
		var sg := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
		for axis in 3:
			var p := Vector3(sg.x * (h.x - b), sg.y * (h.y - b), sg.z * (h.z - b))
			p[axis] = sg[axis] * h[axis]
			var n := Vector3.ZERO
			n[axis] = sg[axis]
			s.v.append(xf * p)
			s.n.append(nb * n)
			var across := p[(long_axis + 1) % 3] + p[(long_axis + 2) % 3] * 0.37
			s.uv.append(Vector2(p[long_axis] + du, across + du * 0.31))
			s.c.append(col)
	var local_center := xf.origin
	# Faces
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for sign_bit in 2:
			var corners: Array[int] = []
			for k: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var c := 0
				if sign_bit == 1:
					c |= 1 << axis
				if k[0] == 1:
					c |= 1 << a1
				if k[1] == 1:
					c |= 1 << a2
				corners.append(base + c * 3 + axis)
			_quad(s, corners[0], corners[1], corners[2], corners[3], local_center)
	# Arêtes : deux coins qui diffèrent sur l'axe d, partagés par les faces a1 et a2.
	for d in 3:
		var a1 := (d + 1) % 3
		var a2 := (d + 2) % 3
		for k in 4:
			var c0 := 0
			if k & 1:
				c0 |= 1 << a1
			if k & 2:
				c0 |= 1 << a2
			var c1 := c0 | (1 << d)
			_quad(s, base + c0 * 3 + a1, base + c1 * 3 + a1, base + c1 * 3 + a2, base + c0 * 3 + a2, local_center)
	# Coins
	for corner in 8:
		_tri(s, base + corner * 3, base + corner * 3 + 1, base + corner * 3 + 2, local_center)


func _quad(s: Dictionary, a: int, b: int, c: int, d: int, center: Vector3) -> void:
	_tri(s, a, b, c, center)
	_tri(s, a, c, d, center)


## Ajoute un triangle orienté vers l'extérieur (à l'opposé de "center").
func _tri(s: Dictionary, a: int, b: int, c: int, center: Vector3) -> void:
	var pa: Vector3 = s.v[a]
	var pb: Vector3 = s.v[b]
	var pc: Vector3 = s.v[c]
	var n := (pb - pa).cross(pc - pa)
	# Godot : face avant = sens horaire, donc normale géométrique = -(ab x ac).
	if n.dot((pa + pb + pc) / 3.0 - center) > 0.0:
		s.i.append(a); s.i.append(c); s.i.append(b)
	else:
		s.i.append(a); s.i.append(b); s.i.append(c)


## Tube le long d'une ligne brisée, de rayon variable. Normales lisses. UV : u le long, v autour.
func tube(points: PackedVector3Array, rayons: PackedFloat32Array, cotes: int, mat: String, teinte := Color.WHITE, bouchons := true) -> void:
	var s := _surface(mat)
	var col := _teinte(teinte)
	var base: int = s.v.size()
	var n_pts := points.size()
	var ref := Vector3.UP
	var first_dir := (points[1] - points[0]).normalized()
	if absf(first_dir.dot(ref)) > 0.9:
		ref = Vector3.RIGHT
	var side := first_dir.cross(ref).normalized()
	var length := 0.0
	for i in n_pts:
		var dir: Vector3
		if i == 0:
			dir = first_dir
		elif i == n_pts - 1:
			dir = (points[i] - points[i - 1]).normalized()
		else:
			dir = (points[i + 1] - points[i - 1]).normalized()
		# Transport du repère le long du tube, sans vrille.
		side = (side - dir * side.dot(dir)).normalized()
		var up := dir.cross(side)
		if i > 0:
			length += points[i].distance_to(points[i - 1])
		for k in cotes + 1:
			var ang := TAU * float(k) / float(cotes)
			var nrm := side * cos(ang) + up * sin(ang)
			s.v.append(points[i] + nrm * rayons[i])
			s.n.append(nrm)
			s.uv.append(Vector2(length, float(k) / float(cotes) * TAU * rayons[i]))
			s.c.append(col)
	var ring := cotes + 1
	for i in n_pts - 1:
		for k in cotes:
			var a := base + i * ring + k
			var b := a + 1
			var c := a + ring
			var d := c + 1
			s.i.append(a); s.i.append(c); s.i.append(b)
			s.i.append(b); s.i.append(c); s.i.append(d)
	if bouchons:
		for end in 2:
			var idx := 0 if end == 0 else n_pts - 1
			var dir := (points[1] - points[0]).normalized() if end == 0 else (points[n_pts - 1] - points[n_pts - 2]).normalized()
			if end == 0:
				dir = -dir
			var cbase: int = s.v.size()
			s.v.append(points[idx]); s.n.append(dir); s.uv.append(Vector2.ZERO); s.c.append(col)
			for k in cotes:
				s.v.append(s.v[base + idx * ring + k]); s.n.append(dir); s.uv.append(Vector2.ZERO); s.c.append(col)
			for k in cotes:
				var a := cbase + 1 + k
				var b := cbase + 1 + (k + 1) % cotes
				if end == 0:
					s.i.append(cbase); s.i.append(a); s.i.append(b)
				else:
					s.i.append(cbase); s.i.append(b); s.i.append(a)


## Cylindre droit entre deux points.
func cylindre(a: Vector3, b: Vector3, rayon: float, cotes: int, mat: String, teinte := Color.WHITE) -> void:
	tube(PackedVector3Array([a, b]), PackedFloat32Array([rayon, rayon]), cotes, mat, teinte)


## Polygone plan convexe (points dans le sens où la face doit regarder "normale").
func plaque(pts: PackedVector3Array, normale: Vector3, mat: String, teinte := Color.WHITE, uv_u := Vector3.ZERO, uv_v := Vector3.ZERO) -> void:
	var s := _surface(mat)
	var col := _teinte(teinte)
	var base: int = s.v.size()
	var u := uv_u
	var v := uv_v
	if u == Vector3.ZERO:
		u = (pts[1] - pts[0]).normalized()
		v = normale.cross(u).normalized()
	for p in pts:
		s.v.append(p); s.n.append(normale); s.uv.append(Vector2(p.dot(u), p.dot(v))); s.c.append(col)
	for k in range(1, pts.size() - 1):
		var a := base
		var b := base + k
		var c := base + k + 1
		var n: Vector3 = (s.v[b] - s.v[a]).cross(s.v[c] - s.v[a])
		if n.dot(normale) > 0.0:
			s.i.append(a); s.i.append(c); s.i.append(b)
		else:
			s.i.append(a); s.i.append(b); s.i.append(c)


## Profil 2D (plan x,y, convexe ou non : triangulé) extrudé sur l'épaisseur z, puis placé par xf.
func extrusion(profil: PackedVector2Array, epaisseur: float, xf: Transform3D, mat: String, teinte := Color.WHITE) -> void:
	var tris := Geometry2D.triangulate_polygon(profil)
	var s := _surface(mat)
	var col := _teinte(teinte)
	var nb := xf.basis.orthonormalized()
	for face in 2:
		var z := epaisseur * 0.5 if face == 0 else -epaisseur * 0.5
		var nrm := nb * Vector3(0, 0, 1 if face == 0 else -1)
		var base: int = s.v.size()
		for p in profil:
			s.v.append(xf * Vector3(p.x, p.y, z)); s.n.append(nrm); s.uv.append(p); s.c.append(col)
		for t in range(0, tris.size(), 3):
			var a := base + tris[t]
			var b := base + tris[t + 1]
			var c := base + tris[t + 2]
			var n: Vector3 = (s.v[b] - s.v[a]).cross(s.v[c] - s.v[a])
			if n.dot(nrm) > 0.0:
				s.i.append(a); s.i.append(c); s.i.append(b)
			else:
				s.i.append(a); s.i.append(b); s.i.append(c)
	# Tranche
	var centre := Vector2.ZERO
	for p in profil:
		centre += p
	centre /= float(profil.size())
	var perim := 0.0
	for k in profil.size():
		var p0 := profil[k]
		var p1 := profil[(k + 1) % profil.size()]
		var edge := p1 - p0
		var n2 := Vector2(edge.y, -edge.x).normalized()
		if Geometry2D.is_polygon_clockwise(profil):
			n2 = -n2
		var nrm := nb * Vector3(n2.x, n2.y, 0)
		var pts := PackedVector3Array([
			xf * Vector3(p0.x, p0.y, epaisseur * 0.5), xf * Vector3(p1.x, p1.y, epaisseur * 0.5),
			xf * Vector3(p1.x, p1.y, -epaisseur * 0.5), xf * Vector3(p0.x, p0.y, -epaisseur * 0.5),
		])
		var base: int = s.v.size()
		var len := edge.length()
		var uvs := [Vector2(perim, epaisseur * 0.5), Vector2(perim + len, epaisseur * 0.5), Vector2(perim + len, -epaisseur * 0.5), Vector2(perim, -epaisseur * 0.5)]
		for q in 4:
			s.v.append(pts[q]); s.n.append(nrm); s.uv.append(uvs[q]); s.c.append(col)
		perim += len
		var n := (pts[1] - pts[0]).cross(pts[2] - pts[0])
		if n.dot(nrm) > 0.0:
			s.i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			s.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## Crée les maillages (un par matière) sous "parent". Renvoie le noeud qui les regroupe.
func poser(parent: Node3D, nom: String, ombres := true) -> Node3D:
	var groupe := Node3D.new()
	groupe.name = nom
	for mat: String in _surfaces:
		var s: Dictionary = _surfaces[mat]
		if s.v.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, Matieres.get_mat(matiere_de(mat)))
		var mi := MeshInstance3D.new()
		mi.name = mat
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		groupe.add_child(mi)
	parent.add_child(groupe)
	return groupe


## Maillage seul pour une matière (pour les MultiMesh).
func maillage(mat: String) -> ArrayMesh:
	var s: Dictionary = _surfaces[mat]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.v
	arrays[Mesh.ARRAY_NORMAL] = s.n
	arrays[Mesh.ARRAY_TEX_UV] = s.uv
	arrays[Mesh.ARRAY_COLOR] = s.c
	arrays[Mesh.ARRAY_INDEX] = s.i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat(matiere_de(mat)))
	return mesh
