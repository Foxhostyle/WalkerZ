"""Le chien et le chat, d'après deux modèles libres (CC0, voir animaux_libres/LISEZMOI.md) :
un Jack Russell gréé (crownjoshua) et le chat de Quaternius.

Chaque animal devient un seul maillage souple, lié à sept os sans parent que le jeu anime
(scripts/actor.gd) : « corps », « tete », « patte_0 » à « patte_3 » (avant gauche, arrière gauche,
avant droite, arrière droite) et « queue ». Chaque os n'est qu'un pivot : hanche ou épaule pour
une patte, base du cou, naissance de la queue. Les pattes sont redressées sous leur pivot (le chat
du modèle marche), le maillage arrondi d'une subdivision puis réduit.

Repère du jeu : y en haut, l'animal regarde vers -z, sa gauche en -x, en mètres.
Le pelage principal est gris neutre (« poil », teint par le jeu à la robe), les marques plus
claires (« poil_long »), la truffe et les yeux « lisse », l'intérieur des oreilles « peau ».
L'alpha des couleurs porte l'ombre des creux.

	python modeles/sources/animaux_libres.py     # écrit modeles/anim_chien.glb, anim_chat.glb
"""
import os
import sys
import math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector, Matrix, Quaternion
from atelier import vide, SORTIE, _srgb
from personnages import occlusion

ICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "animaux_libres")
OS = ["corps", "tete", "patte_0", "patte_1", "patte_2", "patte_3", "queue"]
REGIONS = ["poil", "poil_long", "lisse", "peau"]
POIL = (0.5, 0.5, 0.5)
CLAIR = (0.62, 0.62, 0.62)

# longueur du museau à la croupe (sans la queue), triangles visés
ESPECES = {
	"chien": {"longueur": 0.78, "triangles": 5200},
	"chat": {"longueur": 0.47, "triangles": 4000},
}


def ss(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3 - 2 * t)


def charger_chien():
	"""Le Jack Russell : maillage, poids de son squelette reportés sur nos sept os, pivots."""
	chemin = os.path.join(ICI, "chien_jack_russell.blend")
	with bpy.data.libraries.load(chemin, link=False) as (src, dst):
		dst.objects = [n for n in src.objects if n in ("Dog", "Dog RIG")]
	for o in dst.objects:
		bpy.context.scene.collection.objects.link(o)
	bpy.context.view_layer.update()
	ob = bpy.data.objects["Dog"]
	rig = bpy.data.objects["Dog RIG"]
	me = ob.data
	mw = ob.matrix_world.copy()
	# Le chien regarde vers -y : demi-tour pour regarder vers +y (le -z du jeu), sa gauche en -x.
	demi = Matrix.Rotation(math.pi, 4, "Z")
	pos = [demi @ mw @ v.co for v in me.vertices]

	def os_monde(n):
		return demi @ rig.matrix_world @ rig.data.bones[n].head_local

	vers = {}
	for g in ob.vertex_groups:
		n = g.name
		cote = 0 if n.endswith(".L") else 2      # .L : la gauche du chien
		if n in ("Head", "neck Top") or n.startswith("Eyebrow"):
			vers[g.index] = {"tete": 1.0} if n != "neck Top" else {"tete": 0.5, "corps": 0.5}
		elif n.startswith("sacrum."):
			vers[g.index] = {"queue": 1.0}
		elif n.startswith(("front humerus", "front metacarpals", "front paw")):
			vers[g.index] = {"patte_%d" % cote: 1.0}
		elif n.startswith(("femur", "tarsals", "back metacarpals", "back paw")):
			vers[g.index] = {"patte_%d" % (cote + 1): 1.0}
		else:
			vers[g.index] = {"corps": 1.0}
	poids = []
	for v in me.vertices:
		d = {}
		for g in v.groups:
			for o, f in vers.get(g.group, {"corps": 1.0}).items():
				d[o] = d.get(o, 0.0) + g.weight * f
		poids.append(d or {"corps": 1.0})
	pivots = {
		"corps": os_monde("thoracic"),
		"tete": os_monde("neck Top"),
		"patte_0": os_monde("front humerus.L"), "patte_2": os_monde("front humerus.R"),
		"patte_1": os_monde("femur.L"), "patte_3": os_monde("femur.R"),
		"queue": os_monde("sacrum.001"),
	}
	couleurs = {"Brown": ("poil", POIL), "Dog White": ("poil_long", CLAIR),
		"Dog Eye White": ("lisse", (0.82, 0.8, 0.76)), "Dog Eye Black": ("lisse", (0.03, 0.028, 0.027))}
	faces = []
	for p in me.polygons:
		nom = me.materials[p.material_index].name if me.materials else "Dog White"
		faces.append((list(p.vertices), couleurs.get(nom, ("poil", POIL))))
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o)
	return pos, faces, poids, pivots


def charger_chat():
	"""Le chat de Quaternius : pas de squelette, les poids viennent de la forme."""
	bpy.ops.wm.obj_import(filepath=os.path.join(ICI, "chat_quaternius.obj"))
	ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
	me = ob.data
	# Il regarde vers +x : quart de tour pour regarder vers +y.
	quart = Matrix.Rotation(math.pi / 2, 4, "Z")
	pos = [quart @ ob.matrix_world @ v.co for v in me.vertices]
	couleurs = {"Grey": ("poil", POIL), "White": ("poil_long", CLAIR), "Pink": ("peau", (0.78, 0.55, 0.55))}
	faces = []
	for p in me.polygons:
		faces.append((list(p.vertices), couleurs.get(me.materials[p.material_index].name, ("poil", POIL))))
	bpy.data.objects.remove(ob)
	poids, pivots = poids_par_forme(pos)
	return pos, faces, poids, pivots


def poids_par_forme(pos):
	"""Pattes sous le ventre (quatre quarts), queue derrière la croupe, tête devant le cou."""
	zs = [p.z for p in pos]
	h = max(zs)
	ymin = min(p.y for p in pos)
	ymax = max(p.y for p in pos)
	L = ymax - ymin
	# Le dos : le plus haut du milieu du corps.
	ymid = (ymin + ymax) / 2
	dos = max(p.z for p in pos if abs(p.y - ymid) < L * 0.12)
	ventre = dos * 0.6
	# La croupe : l'arrière du tronc, là où il est encore large (la queue est fine, au milieu).
	larg = max(abs(p.x) for p in pos if ventre < p.z < dos)
	croupe = min(p.y for p in pos if ventre < p.z < dos * 0.95 and abs(p.x) > larg * 0.45)
	avant_corps = max(p.y for p in pos if ventre < p.z < dos * 0.95 and abs(p.x) > larg * 0.45)
	pattes = [p for p in pos if p.z < ventre]
	ycen = sum(p.y for p in pattes) / len(pattes)
	pivots = {}
	cles = {(-1, 1): "patte_0", (-1, -1): "patte_1", (1, 1): "patte_2", (1, -1): "patte_3"}
	for (sx, sy), nom in cles.items():
		sel = [p for p in pattes if (p.x > 0) == (sx > 0) and (p.y > ycen) == (sy > 0) and p.z > ventre * 0.7]
		cx = sum(p.x for p in sel) / len(sel)
		cy = sum(p.y for p in sel) / len(sel)
		pivots[nom] = Vector((cx, cy, ventre + (dos - ventre) * 0.35))
	cou_y = pivots["patte_0"].y + L * 0.08
	pivots["tete"] = Vector((0, cou_y, dos))
	pivots["queue"] = Vector((0, croupe, dos * 0.92))
	pivots["corps"] = Vector((0, ycen, (ventre + dos) / 2))
	poids = []
	for p in pos:
		d = {}
		# Patte : sous le ventre, du côté et du bout de sa colonne ; un fondu jusqu'au pivot.
		wl = ss(pivots["patte_0"].z, ventre - (dos - ventre) * 0.15, p.z)
		if wl > 0:
			nom = cles[(1 if p.x > 0 else -1, 1 if p.y > ycen else -1)]
			d[nom] = wl
		# Queue : derrière la croupe.
		wq = ss(croupe + L * 0.01, croupe - L * 0.03, p.y) * (1.0 if p.z > ventre else 0.0)
		if wq > 0:
			d["queue"] = wq
		# Tête : devant le cou.
		wt = ss(cou_y, cou_y + L * 0.07, p.y) * (1.0 if p.z > ventre * 0.9 else 0.0)
		if wt > 0:
			d["tete"] = wt
		reste = max(0.0, 1.0 - sum(d.values()))
		if reste > 0:
			d["corps"] = reste
		t = sum(d.values())
		poids.append({k: w / t for k, w in d.items()})
	return poids, pivots


def redresser(pos, poids, pivots):
	"""Chaque patte tourne autour de son pivot pour que la patte tombe droit dessous."""
	for k in range(4):
		nom = "patte_%d" % k
		pv = pivots[nom]
		sel = [(i, p) for i, p in enumerate(pos) if poids[i].get(nom, 0) > 0.95]
		if not sel:
			continue
		zb = min(p.z for _, p in sel)
		bas = [p for _, p in sel if p.z < zb + 0.06 * (pv.z - zb)]
		pied = sum(bas, Vector()) / len(bas)
		a = pied - pv
		b = Vector((0, 0, -a.length))
		q = a.rotation_difference(b)
		for i, p in enumerate(pos):
			w = poids[i].get(nom, 0.0)
			if w > 0:
				qi = Quaternion().slerp(q, min(1.0, max(0.0, w)))
				pos[i] = pv + qi @ (p - pv)


def fabriquer(espece):
	vide()
	pos, faces, poids, pivots = charger_chien() if espece == "chien" else charger_chat()
	redresser(pos, poids, pivots)
	# Mise au sol, au centre, à la taille voulue (sans la queue).
	corps = [p for i, p in enumerate(pos) if poids[i].get("queue", 0) < 0.5]
	ymin = min(p.y for p in corps)
	ymax = max(p.y for p in corps)
	zmin = min(p.z for p in pos)
	ech = ESPECES[espece]["longueur"] / (ymax - ymin)
	xmil = (min(p.x for p in corps) + max(p.x for p in corps)) / 2
	origine = Vector((xmil, (ymin + ymax) / 2, zmin))
	pos = [(p - origine) * ech for p in pos]
	pivots = {k: (v - origine) * ech for k, v in pivots.items()}
	pivots = {k: Vector((0 if k in ("corps", "tete", "queue") else v.x, v.y, v.z)) for k, v in pivots.items()}

	me = bpy.data.meshes.new(espece)
	me.from_pydata([tuple(p) for p in pos], [], [f for f, _ in faces])
	ob = bpy.data.objects.new("anim_" + espece, me)
	bpy.context.scene.collection.objects.link(ob)
	presentes = [r for r in REGIONS if any(reg == r for _, (reg, _) in faces)]
	for r in presentes:
		me.materials.append(bpy.data.materials.get(r) or bpy.data.materials.new(r))
	col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
	coul = [None] * len(pos)
	for poly, (_, (reg, c)) in zip(me.polygons, faces):
		poly.material_index = presentes.index(reg)
		for vi in poly.vertices:
			if coul[vi] is None or reg == "lisse":
				coul[vi] = c
	for i, c in enumerate(coul):
		col.data[i].color = (*_srgb(c or POIL), 1.0)
	groupes = {n: ob.vertex_groups.new(name=n) for n in OS}
	for i, d in enumerate(poids):
		for n, w in d.items():
			if w > 1e-4:
				groupes[n].add([i], w, "REPLACE")
	# Arrondir, puis réduire (les bords entre régions protégés).
	bpy.context.view_layer.objects.active = ob
	ob.select_set(True)
	sub = ob.modifiers.new("sub", "SUBSURF")
	sub.levels = 1
	sub.render_levels = 1
	bpy.ops.object.modifier_apply(modifier="sub")
	me = ob.data
	bord = ob.vertex_groups.new(name="bord")
	regv = {}
	for poly in me.polygons:
		for vi in poly.vertices:
			regv.setdefault(vi, set()).add(poly.material_index)
	bord.add([vi for vi, rs in regv.items() if len(rs) > 1], 1.0, "REPLACE")
	tris0 = sum(len(p.vertices) - 2 for p in me.polygons)
	cible = ESPECES[espece]["triangles"]
	if tris0 > cible:
		dec = ob.modifiers.new("dec", "DECIMATE")
		dec.ratio = cible / tris0
		dec.use_collapse_triangulate = True
		dec.vertex_group = "bord"
		dec.vertex_group_factor = 10.0
		dec.invert_vertex_group = True
		bpy.ops.object.modifier_apply(modifier="dec")
	me = ob.data
	ob.vertex_groups.remove(ob.vertex_groups["bord"])
	# Couleur au coin, ombre des creux dans l'alpha.
	ombre = occlusion(me, portee=0.08 if espece == "chien" else 0.05)
	src = [tuple(me.color_attributes["Col"].data[k].color) for k in range(len(me.vertices))]
	me.color_attributes.remove(me.color_attributes["Col"])
	attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
	for poly in me.polygons:
		reg = presentes[poly.material_index]
		for li in poly.loop_indices:
			vi = me.loops[li].vertex_index
			c = src[vi]
			if reg != "lisse":
				c = _srgb(dict(poil=POIL, poil_long=CLAIR, peau=(0.78, 0.55, 0.55))[reg])
			attr.data[li].color = (c[0], c[1], c[2], ombre[vi])
	me.color_attributes.active_color = attr
	me.shade_smooth()
	# Quatre os au plus par sommet, poids normalisés.
	for v in me.vertices:
		gs = sorted([(x.group, x.weight) for x in v.groups], key=lambda x: -x[1])
		for gi, _ in gs[4:]:
			ob.vertex_groups[gi].remove([v.index])
		t = sum(w for _, w in gs[:4]) or 1.0
		for gi, w in gs[:4]:
			ob.vertex_groups[gi].add([v.index], w / t, "REPLACE")
	# Les sept os : des pivots, tous orientés pareil.
	ad = bpy.data.armatures.new("squelette")
	arm = bpy.data.objects.new("squelette", ad)
	bpy.context.scene.collection.objects.link(arm)
	bpy.context.view_layer.objects.active = arm
	bpy.ops.object.mode_set(mode="EDIT")
	for n in OS:
		eb = ad.edit_bones.new(n)
		eb.head = pivots[n]
		eb.tail = pivots[n] + Vector((0, 0, 0.05))
		eb.roll = 0.0
	bpy.ops.object.mode_set(mode="OBJECT")
	ob.parent = arm
	mod = ob.modifiers.new("squelette", "ARMATURE")
	mod.object = arm
	tris = sum(len(p.vertices) - 2 for p in me.polygons)
	nom = "anim_" + espece
	if os.environ.get("ATELIER_BLEND"):
		bpy.ops.wm.save_as_mainfile(filepath=os.environ["ATELIER_BLEND"].replace("{nom}", nom))
		return tris
	sortie = os.path.join(os.environ.get("ANIM_SORTIE", SORTIE), nom + ".glb")
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=sortie, export_format="GLB", use_selection=True, export_yup=True,
		export_apply=False, export_skins=True, export_animations=False, export_vertex_color="ACTIVE",
		export_normals=True, export_texcoords=False, export_materials="EXPORT", export_extras=False)
	print("MODELE %s : %d triangles, pivots %s -> %s" % (nom, tris,
		{k: tuple(round(x, 3) for x in (v.x, v.z, -v.y)) for k, v in pivots.items()}, sortie))
	return tris


if __name__ == "__main__":
	noms = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ESPECES)
	for n in noms:
		fabriquer(n)
