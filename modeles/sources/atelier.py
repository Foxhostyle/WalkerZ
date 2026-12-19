"""Atelier commun aux modèles de Walker Z, fabriqués avec Blender (module Python « bpy »).

Chaque modèle se décrit dans le repère des dessins de scripts/decor_objets.gd : y vers le haut,
l'objet posé sur y = 0, mêmes dimensions que le dessin qu'il remplace. L'atelier passe au repère
de Blender (z vers le haut) et l'export glTF revient au repère de Godot.

Chaque pièce porte une des cinq matières des objets du jeu (« mat », « lisse », « metal »,
« verre », « lueur ») et sa couleur dans les sommets : le jeu garde ses cinq matières communes.

Lancer : python modeles/sources/<objet>.py (avec bpy installé) ; écrit modeles/<objet>.glb.
"""
import math
import os
import random

import bpy
import bmesh
from mathutils import Matrix, Vector

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.dirname(ICI)
MATIERES = ["mat", "lisse", "metal", "verre", "lueur"]


def vide():
	"""Repart d'une scène vide."""
	bpy.ops.wm.read_factory_settings(use_empty=True)
	random.seed(7)


def _g(v):
	"""Du repère du jeu (y en haut) à celui de Blender (z en haut)."""
	return Vector((v[0], -v[2], v[1]))


def _matiere(nom):
	m = bpy.data.materials.get(nom)
	if m is None:
		m = bpy.data.materials.new(nom)
	return m


def _objet(nom, bm, couleur, matiere, lisse_angle):
	me = bpy.data.meshes.new(nom)
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new(nom, me)
	bpy.context.scene.collection.objects.link(ob)
	me.materials.append(_matiere(matiere))
	attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
	for poly in me.polygons:
		for li in poly.loop_indices:
			attr.data[li].color = (*couleur, 1.0)
	if lisse_angle is not None:
		# Lisse sur les courbes, net sur les arêtes vives.
		me.shade_smooth()
		me.set_sharp_from_angle(angle=math.radians(lisse_angle))
	return ob


def _srgb(c):
	"""Couleur donnée comme dans le jeu (sRGB) -> linéaire, ce que stocke Blender."""
	def un(x):
		return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
	return tuple(un(x) for x in c)


def _biseau(ob, largeur, segments):
	if largeur <= 0.0:
		return
	mod = ob.modifiers.new("biseau", "BEVEL")
	mod.width = largeur
	mod.segments = segments
	mod.limit_method = "ANGLE"
	mod.angle_limit = math.radians(40)
	mod.harden_normals = False


def boite(taille, centre, couleur, matiere="mat", rot=(0, 0, 0), biseau=0.0, segments=2):
	"""Une boîte de « taille » (x, y, z du jeu) centrée en « centre », tournée de « rot » (radians, x y z du jeu)."""
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	s = Vector((taille[0], taille[2], taille[1]))
	bmesh.ops.scale(bm, vec=s, verts=bm.verts)
	ob = _objet("boite", bm, _srgb(couleur), matiere, 30 if biseau > 0 else None)
	_place(ob, centre, rot)
	_biseau(ob, biseau, segments)
	return ob


def tour(profil, couleur, matiere="mat", segments=16, centre=(0, 0, 0), rot=(0, 0, 0), ferme=True, lisse=60):
	"""Un solide de révolution autour de l'axe y du jeu. « profil » : [(y, rayon), …] de bas en haut."""
	bm = bmesh.new()
	anneaux = []
	for (y, r) in profil:
		anneau = []
		for i in range(segments):
			a = 2.0 * math.pi * i / segments
			anneau.append(bm.verts.new((r * math.cos(a), r * math.sin(a), y)))
		anneaux.append(anneau)
	for k in range(len(anneaux) - 1):
		for i in range(segments):
			j = (i + 1) % segments
			bm.faces.new((anneaux[k][i], anneaux[k][j], anneaux[k + 1][j], anneaux[k + 1][i]))
	if ferme:
		if profil[0][1] > 0.0:
			bm.faces.new(list(reversed(anneaux[0])))
		if profil[-1][1] > 0.0:
			bm.faces.new(anneaux[-1])
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	ob = _objet("tour", bm, _srgb(couleur), matiere, lisse)
	_place(ob, centre, rot)
	return ob


def tube(a, b, rayon, couleur, matiere="mat", segments=10, rayon_b=None):
	"""Un cylindre de « a » à « b » (points du jeu)."""
	a = Vector(a)
	b = Vector(b)
	longueur = (b - a).length
	rb = rayon if rayon_b is None else rayon_b
	ob = tour([(0.0, rayon), (longueur, rb)], couleur, matiere, segments)
	# L'axe y du jeu, porté de a vers b.
	d = (b - a).normalized()
	haut = Vector((0, 1, 0))
	q = haut.rotation_difference(d)
	ob.matrix_world = Matrix.Translation(_g(a)) @ _base_jeu(q.to_matrix().to_4x4())
	return ob


def plaque(points, epaisseur, couleur, matiere="mat", biseau=0.0, segments=2, centre=(0, 0, 0), rot=(0, 0, 0), z=0.0):
	"""Un contour [(x, y), …] du jeu, extrudé sur l'épaisseur (le long de z du jeu, centré sur « z »)."""
	bm = bmesh.new()
	vs = [bm.verts.new((x, z - epaisseur / 2.0, y)) for (x, y) in points]
	f = bm.faces.new(vs)
	r = bmesh.ops.extrude_face_region(bm, geom=[f])
	nouveaux = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
	bmesh.ops.translate(bm, vec=(0, epaisseur, 0), verts=nouveaux)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	ob = _objet("plaque", bm, _srgb(couleur), matiere, 30 if biseau > 0 else None)
	_place(ob, centre, rot)
	_biseau(ob, biseau, segments)
	return ob


def boule(centre, rayons, couleur, matiere="mat", segments=12):
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=max(4, segments // 2), radius=1.0)
	bmesh.ops.scale(bm, vec=(rayons[0], rayons[2], rayons[1]), verts=bm.verts)
	ob = _objet("boule", bm, _srgb(couleur), matiere, 80)
	_place(ob, centre, (0, 0, 0))
	return ob


def _base_jeu(m):
	"""Une rotation exprimée dans le repère du jeu, passée dans celui de Blender."""
	p = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
	return p @ m @ p.inverted()


def _place(ob, centre, rot):
	r = Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[2], 4, "Z")
	ob.matrix_world = Matrix.Translation(_g(centre)) @ _base_jeu(r)


def usure(force=0.12, echelle=18.0):
	"""Un peu de vie dans les couleurs : des taches plus sombres ou plus claires, par endroits.
	Rien d'aléatoire d'un lancement à l'autre (graine fixe)."""
	for ob in bpy.context.scene.objects:
		if ob.type != "MESH" or "Col" not in ob.data.color_attributes:
			continue
		me = ob.data
		attr = me.color_attributes["Col"]
		m = ob.matrix_world
		for poly in me.polygons:
			for li in poly.loop_indices:
				v = m @ me.vertices[me.loops[li].vertex_index].co
				n = math.sin(v.x * echelle + 1.3) * math.sin(v.y * echelle * 1.7 + 0.4) * math.sin(v.z * echelle * 0.8 + 2.1)
				k = 1.0 + force * n
				c = attr.data[li].color
				attr.data[li].color = (c[0] * k, c[1] * k, c[2] * k, 1.0)


def exporter(nom):
	"""Applique les modificateurs, réunit les pièces et écrit modeles/<nom>.glb. Renvoie le nombre de triangles."""
	if os.environ.get("ATELIER_BLEND"):
		# Pour le contrôle pièce par pièce (skill blender-asset-qa) : la scène telle quelle, sans export.
		# « {nom} » dans le chemin : un fichier par modèle, quand une source en fait plusieurs.
		chemin = os.environ["ATELIER_BLEND"].replace("{nom}", nom)
		bpy.ops.wm.save_as_mainfile(filepath=chemin)
		print("SCENE %s -> %s" % (nom, chemin))
		return 0
	bpy.ops.object.select_all(action="DESELECT")
	obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
	for ob in obs:
		ob.select_set(True)
	bpy.context.view_layer.objects.active = obs[0]
	bpy.ops.object.convert(target="MESH")
	bpy.ops.object.join()
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	ob = bpy.context.view_layer.objects.active
	ob.name = nom
	# Nettoyage (skill blender-game-optimization) : les faces sans surface qu'un biseau ou un
	# amincissement a pu laisser.
	bm = bmesh.new()
	bm.from_mesh(ob.data)
	bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges[:])
	bm.to_mesh(ob.data)
	bm.free()
	ob.data.color_attributes.active_color = ob.data.color_attributes["Col"]
	tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
	chemin = os.path.join(SORTIE, nom + ".glb")
	bpy.ops.export_scene.gltf(filepath=chemin, export_format="GLB", use_selection=False,
		export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_normals=True,
		export_texcoords=False, export_materials="EXPORT", export_extras=False)
	print("MODELE %s : %d triangles -> %s" % (nom, tris, chemin))
	return tris


def cote(points, epaisseur, couleur, matiere="mat", biseau=0.0, segments=2, x=0.0):
	"""Un profil vu de côté : [(y, z), …] du jeu (z : le dessus d'une arme), extrudé en épaisseur le long de x."""
	pts = [(-z, y) for (y, z) in points]
	ob = plaque(pts, epaisseur, couleur, matiere, biseau, segments, centre=(x, 0, 0), rot=(0, math.pi / 2.0, 0))
	return ob


def amincir(ob, axe_test, seuil, vers, axe_ep, mini):
	"""Amincit une plaque vers un bord (un tranchant) : au-delà de « seuil » sur l'axe « axe_test »
	(0 x, 1 y, 2 z du jeu) et jusqu'à « seuil + vers », l'épaisseur (axe « axe_ep ») tombe à « mini »."""
	b = {0: 0, 1: 2, 2: 1}     # axe du jeu -> axe de Blender (avant la pose, l'objet est au repère du jeu tourné)
	me = ob.data
	for v in me.vertices:
		t = (v.co[b[axe_test]] - seuil) / vers
		if t > 0.0:
			t = min(1.0, t)
			v.co[b[axe_ep]] *= 1.0 - (1.0 - mini) * t


def colorer(ob, test, couleur):
	"""Recolore les coins dont le sommet (coordonnées propres de l'objet, Blender) vérifie « test »."""
	me = ob.data
	attr = me.color_attributes["Col"]
	c = _srgb(couleur)
	for poly in me.polygons:
		for li in poly.loop_indices:
			if test(me.vertices[me.loops[li].vertex_index].co):
				attr.data[li].color = (*c, 1.0)


def courbe(points, pas=4):
	"""Lisse une ligne brisée [(x, y, z), …] du jeu (Catmull-Rom) : « pas » points par segment."""
	pts = [Vector(p) for p in points]
	if len(pts) < 3:
		return [tuple(p) for p in pts]
	out = []
	for i in range(len(pts) - 1):
		p0 = pts[max(0, i - 1)]
		p1 = pts[i]
		p2 = pts[i + 1]
		p3 = pts[min(len(pts) - 1, i + 2)]
		for k in range(pas):
			t = k / pas
			t2 = t * t
			t3 = t2 * t
			q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
			out.append(tuple(q))
	out.append(tuple(pts[-1]))
	return out


def ruban(points, largeur, epaisseur, couleur, matiere="mat", haut=(0, 0, 1), segments=4, lisse=None, bouts=True):
	"""Une section balayée le long d'une ligne [(x, y, z), …] du jeu : sangle plate (4 côtés : largeur le long
	de « tangente × haut », épaisseur le long de « haut ») ou fil rond (davantage de côtés)."""
	bm = bmesh.new()
	pts = [_g(p) for p in points]
	h = _g(haut).normalized()
	anneaux = []
	for i, p in enumerate(pts):
		t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
		n = h - t * h.dot(t)
		if n.length < 1e-6:
			n = t.orthogonal()
		n.normalize()
		b = t.cross(n).normalized()
		if segments == 4:
			coins = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
		else:
			coins = [(math.cos(2 * math.pi * k / segments), math.sin(2 * math.pi * k / segments)) for k in range(segments)]
		anneaux.append([bm.verts.new(p + b * (largeur / 2.0) * u + n * (epaisseur / 2.0) * v) for (u, v) in coins])
	m = len(anneaux[0])
	for k in range(len(anneaux) - 1):
		for i in range(m):
			j = (i + 1) % m
			bm.faces.new((anneaux[k][i], anneaux[k][j], anneaux[k + 1][j], anneaux[k + 1][i]))
	if bouts:
		bm.faces.new(list(reversed(anneaux[0])))
		bm.faces.new(anneaux[-1])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return _objet("ruban", bm, _srgb(couleur), matiere, lisse if lisse is not None else (30 if segments == 4 else 70))


def fil(points, rayon, couleur, matiere="mat", segments=8, lisse=70):
	"""Un fil rond (poignée, fermeture, barre tordue) le long d'une ligne du jeu."""
	return ruban(points, 2 * rayon, 2 * rayon, couleur, matiere, segments=segments, lisse=lisse)


def _coussin_point(taille, rayon, bombe, plis, q, decoupes):
	"""Un point du cube [-1, 1]³ (x, y, z du jeu) porté sur le volume souple, relatif à son centre."""
	h = (taille[0] / 2.0, taille[1] / 2.0, taille[2] / 2.0)
	moitie = (decoupes + 1) / 2.0
	rr = min(rayon, min(h) * 0.9)
	p = []
	for a in range(3):
		j = round(abs(q[a]) * moitie)
		# Plus de sommets près des arêtes, là où la toile s'arrondit.
		if j == 0:
			w = 0.0
		elif j >= moitie:
			w = h[a]
		elif j >= moitie - 1:
			w = h[a] - rr * 0.6
		else:
			w = (h[a] - rr) * j / (moitie - 1)
		p.append(math.copysign(w, q[a]))
	c = [max(-(h[a] - rr), min(h[a] - rr, p[a])) for a in range(3)]
	d = Vector((p[0] - c[0], p[1] - c[1], p[2] - c[2]))
	if d.length > 1e-9:
		d = d.normalized() * rr
		p = [c[a] + d[a] for a in range(3)]
	# Les faces gonflées.
	for cle, f in (bombe or {}).items():
		a = "xyz".index(cle[1])
		s = 1.0 if cle[0] == "+" else -1.0
		if p[a] * s > 0.0:
			o = [i for i in range(3) if i != a]
			k = max(0.0, 1.0 - (p[o[0]] / h[o[0]]) ** 2) * max(0.0, 1.0 - (p[o[1]] / h[o[1]]) ** 2)
			p[a] += s * f * k
	if plis > 0.0:
		n = math.sin(p[0] * 41.0 + 0.7) * math.sin(p[1] * 37.0 + 1.9) + 0.6 * math.sin(p[2] * 53.0 + p[1] * 23.0)
		l = math.sqrt(p[0] ** 2 + p[1] ** 2 + p[2] ** 2) or 1.0
		p = [p[a] + plis * n * p[a] / l for a in range(3)]
	return p


def sur_coussin(taille, centre, q, rayon=0.03, bombe=None, plis=0.0, decoupes=5):
	"""Le point du volume souple qui correspond au point « q » du cube [-1, 1]³ (un sommet si chaque
	valeur est un multiple de 2 / (decoupes + 1)) : pour y poser une fermeture, une sangle."""
	p = _coussin_point(taille, rayon, bombe, plis, q, decoupes)
	return (centre[0] + p[0], centre[1] + p[1], centre[2] + p[2])


def coussin(taille, centre, couleur, matiere="mat", rayon=0.03, bombe=None, plis=0.0, rot=(0, 0, 0), lisse=70, decoupes=5):
	"""Un volume souple (sac, toile rembourrée) : boîte de « taille » aux arêtes arrondies de « rayon ».
	« bombe » : {"+z": 0.02, …} gonfle le milieu d'une face (x, y, z du jeu) ; « plis » : froissé de la toile.
	« decoupes » (impair) : finesse, 3 pour une petite poche, 5 pour le corps d'un sac."""
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=2.0)
	bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=decoupes, use_grid_fill=True)
	for v in bm.verts:
		q = (v.co.x, v.co.z, -v.co.y)
		v.co = _g(_coussin_point(taille, rayon, bombe, plis, q, decoupes))
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	ob = _objet("coussin", bm, _srgb(couleur), matiere, lisse)
	_place(ob, centre, rot)
	return ob
