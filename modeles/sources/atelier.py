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
		bpy.ops.wm.save_as_mainfile(filepath=os.environ["ATELIER_BLEND"])
		print("SCENE %s -> %s" % (nom, os.environ["ATELIER_BLEND"]))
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
