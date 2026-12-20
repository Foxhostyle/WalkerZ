"""Les animaux, d'après des modèles libres (CC0, voir animaux_libres/LISEZMOI.md) : un Jack
Russell et un chevreuil gréés (crownjoshua), le chat de Quaternius, un lapin (cdmir), un rat
(djonvincent) et un corbeau (tehbucket), celui-ci en deux poses : posé (ailes repliées) et en vol.
Pour le corbeau, « patte_0 » et « patte_2 » sont les ailes, « patte_1 » et « patte_3 » les pattes.

Chaque animal devient un seul maillage souple, lié à sept os sans parent que le jeu anime
(scripts/actor.gd) : « corps », « tete », « patte_0 » à « patte_3 » (avant gauche, arrière gauche,
avant droite, arrière droite) et « queue ». Chaque os n'est qu'un pivot : hanche ou épaule pour
une patte, base du cou, naissance de la queue. Les pattes sont redressées sous leur pivot (le chat
du modèle marche), le maillage arrondi d'une subdivision puis réduit.

Repère du jeu : y en haut, l'animal regarde vers -z, sa gauche en -x, en mètres.
Le pelage principal est gris neutre (« poil », teint par le jeu à la robe), les marques plus
claires (« poil_long »), la truffe et les yeux « lisse », l'intérieur des oreilles « peau ».
L'alpha des couleurs porte l'ombre des creux.

	python modeles/sources/animaux_libres.py            # tous
	python modeles/sources/animaux_libres.py -- lapin   # un seul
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
	"chevreuil": {"longueur": 1.15, "triangles": 3400},
	"lapin": {"longueur": 0.34, "triangles": 3000},
	"rat": {"longueur": 0.2, "triangles": 2400},
	"corbeau": {"longueur": 0.36, "triangles": 3000},
	"corbeau_vol": {"longueur": 0.36, "triangles": 3000},
}

# Les modèles gréés : fichier, maillage, squelette, quart de tour pour regarder vers +y,
# os du modèle -> nos os (le premier préfixe qui convient), pivots (os du modèle), pattes à redresser.
GREES = {
	"chevreuil": {"fichier": "chevreuil_crownjoshua.blend", "maillage": "Deer", "squelette": "Deer Rig",
		"tour": math.pi / 2,
		"regles": [("Head", {"tete": 1.0}), ("Neck Base", {"tete": 0.35, "corps": 0.65}), ("Neck", {"tete": 1.0}),
			("Front Thigh.L", {"patte_0": 1.0}), ("Front Sheen.L", {"patte_0": 1.0}),
			("Front Thigh.R", {"patte_2": 1.0}), ("Front Sheen.R", {"patte_2": 1.0}),
			("Back Thigh.L", {"patte_1": 1.0}), ("Back Sheen.L", {"patte_1": 1.0}), ("Back Leg Pol Target.L", {"patte_1": 1.0}),
			("Back Thigh.R", {"patte_3": 1.0}), ("Back Sheen.R", {"patte_3": 1.0}), ("Back Leg Pol Target.R", {"patte_3": 1.0})],
		"pivots": {"corps": "Back Spine", "tete": "Neck Base", "patte_0": "Front Thigh.L", "patte_2": "Front Thigh.R",
			"patte_1": "Back Thigh.L", "patte_3": "Back Thigh.R"},
		"couleurs": {"deer skin": ("poil", POIL), "deer horn": ("lisse", (0.62, 0.55, 0.44)), "Deer hoaves": ("lisse", (0.08, 0.07, 0.06))},
		"redresser": [0, 1, 2, 3]},
	"lapin": {"fichier": "lapin_cdmir.blend", "maillage": "Rabbit", "squelette": "Armature", "tour": math.pi,
		"regles": [("Head", {"tete": 1.0}), ("Ear", {"tete": 1.0}), ("Neck", {"tete": 0.5, "corps": 0.5}),
			("Front", None), ("Back", None), ("Tail", {"queue": 1.0})],
		"pivots": {"corps": "Spine", "tete": "Neck", "patte_0": "FrontUpLeg_L", "patte_2": "FrontUpLeg_R",
			"patte_1": "BackUpLeg_L", "patte_3": "BackUpLeg_R", "queue": "Tail"},
		"couleurs": {}, "redresser": []},
	"corbeau": {"fichier": "corbeau_tehbucket.blend", "maillage": "raven_mesh", "squelette": "raven_armature", "tour": 0.0,
		"regles": [("beak", {"tete": 1.0}), ("Bone.001_", None), ("leg", None), ("toe", None),
			("Bone.004", {"queue": 1.0}), ("Bone.005", {"queue": 1.0}), ("Bone.00", {"corps": 1.0}), ("Bone", {"tete": 1.0})],
		"pivots": {"corps": "Bone.002", "tete": "Bone", "patte_0": "Bone.001_R", "patte_2": "Bone.001_L",
			"patte_1": "leg.R", "patte_3": "leg.L", "queue": "Bone.004"},
		"couleurs": {}, "redresser": [], "ailes": True},
}
GREES["corbeau_vol"] = dict(GREES["corbeau"], replier=False)
GREES["corbeau"]["replier"] = True
REGION_GROUPE = {"corbeau": {"beak": ("lisse", (0.05, 0.05, 0.055))}, "corbeau_vol": {"beak": ("lisse", (0.05, 0.05, 0.055))}}


def _patte(nom):
	"""Os d'une patte d'après son nom : avant ou arrière, gauche ou droite (corrigé plus tard si
	le modèle appelle « gauche » ce qui est à sa droite). Ailes du corbeau : patte_0 et patte_2."""
	gauche = nom.endswith(("_L", ".L")) or "_L." in nom
	if nom.startswith("Bone.001_"):
		return {"patte_0" if gauche else "patte_2": 1.0}
	avant = nom.startswith("Front")
	k = (0 if avant else 1) + (0 if gauche else 2)
	return {"patte_%d" % k: 1.0}


def charger_gree(espece):
	"""Un modèle gréé : maillage (miroir appliqué), poids reportés sur nos os, pivots."""
	g = GREES[espece]
	with bpy.data.libraries.load(os.path.join(ICI, g["fichier"]), link=False) as (src, dst):
		dst.objects = [n for n in src.objects if n in (g["maillage"], g["squelette"])]
	for o in dst.objects:
		bpy.context.scene.collection.objects.link(o)
	bpy.context.view_layer.update()
	ob = bpy.data.objects[g["maillage"]]
	rig = bpy.data.objects[g["squelette"]]
	bpy.context.view_layer.objects.active = ob
	for m in list(ob.modifiers):
		if m.type == "MIRROR":
			bpy.ops.object.modifier_apply(modifier=m.name)
		elif m.type != "ARMATURE":
			ob.modifiers.remove(m)
	me = ob.data
	tour = Matrix.Rotation(g["tour"], 4, "Z")
	mw = ob.matrix_world.copy()
	pos = [tour @ mw @ v.co for v in me.vertices]
	vers = {}
	for vg in ob.vertex_groups:
		for prefixe, cible in g["regles"]:
			if vg.name.startswith(prefixe):
				vers[vg.index] = cible if cible is not None else _patte(vg.name)
				break
		else:
			vers[vg.index] = {"corps": 1.0}
	poids = []
	for v in me.vertices:
		d = {}
		for x in v.groups:
			for o, f in vers.get(x.group, {"corps": 1.0}).items():
				d[o] = d.get(o, 0.0) + x.weight * f
		t = sum(d.values())
		poids.append({k: w / t for k, w in d.items()} if t > 0 else {"corps": 1.0})
	pivots = {k: tour @ rig.matrix_world @ rig.data.bones[n].head_local for k, n in g["pivots"].items()}
	couleurs = g["couleurs"]
	faces = []
	par_groupe = REGION_GROUPE.get(espece, {})
	gidx = {vg.index: vg.name for vg in ob.vertex_groups}
	for p in me.polygons:
		nom = me.materials[p.material_index].name if me.materials else ""
		reg = couleurs.get(nom, ("poil", POIL))
		for gn, rc in par_groupe.items():
			if all(any(gidx.get(x.group) == gn and x.weight > 0.5 for x in me.vertices[vi].groups) for vi in p.vertices):
				reg = rc
		faces.append((list(p.vertices), reg))
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o)
	# La gauche du modèle doit être en -x (la gauche du jeu) : sinon on échange les côtés.
	gx = [pos[i].x for i, d in enumerate(poids) if d.get("patte_1", 0) > 0.5]
	if gx and sum(gx) / len(gx) > 0:
		ech = {"patte_0": "patte_2", "patte_2": "patte_0", "patte_1": "patte_3", "patte_3": "patte_1"}
		poids = [{ech.get(k, k): w for k, w in d.items()} for d in poids]
		pivots = {ech.get(k, k): v for k, v in pivots.items()}
	if "queue" not in pivots:
		queue_par_forme(pos, poids, pivots)
	if g.get("replier"):
		replier_ailes(pos, poids, pivots)
	return pos, faces, poids, pivots


def queue_par_forme(pos, poids, pivots):
	"""Pas d'os de queue (le chevreuil) : la queue est le haut de l'arrière du tronc."""
	corps = [p for i, p in enumerate(pos) if poids[i].get("corps", 0) > 0.5]
	ymin = min(p.y for p in corps)
	ymax = max(p.y for p in corps)
	L = ymax - ymin
	dos = max(p.z for p in corps)
	pivots["queue"] = Vector((0, ymin + L * 0.06, dos * 0.93))
	for i, p in enumerate(pos):
		w = ss(ymin + L * 0.06, ymin + L * 0.01, p.y) * ss(dos * 0.8, dos * 0.88, p.z) * poids[i].get("corps", 0)
		if w > 0:
			d = poids[i]
			d["corps"] = d["corps"] - w
			d["queue"] = d.get("queue", 0) + w


def replier_ailes(pos, poids, pivots):
	"""Le corbeau du modèle a les ailes ouvertes : on les replie le long du corps. L'envergure
	part vers l'arrière, la corde (l'avant de l'aile) monte, l'aile se plaque contre le flanc."""
	larg = max((abs(p.x) for i, p in enumerate(pos) if poids[i].get("corps", 0) > 0.9 and abs(p.z - pivots["patte_0"].z) < 0.15), default=0.2)
	for k, signe in (("patte_0", -1.0), ("patte_2", 1.0)):
		pv = pivots[k]
		for i, p in enumerate(pos):
			w = poids[i].get(k, 0.0)
			if w <= 0:
				continue
			envergure = max(0.0, (p.x - pv.x) * signe)
			corde = p.y - pv.y
			epais = p.z - pv.z
			pli = Vector((signe * (larg * 0.95 + epais * 0.4 + envergure * 0.03), pv.y - envergure * 0.52 + corde * 0.25,
				pv.z + corde * 0.55 - envergure * 0.12))
			pos[i] = p.lerp(pli, min(1.0, w))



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


def charger_rat():
	"""Le rat (djonvincent) : des groupes de sommets sans squelette. On les reconnaît à leur place
	(tête devant, queue derrière, pattes aux quatre coins) ; les pivots sont pris sur les groupes.
	La queue, longue et nue, est peinte en peau."""
	with bpy.data.libraries.load(os.path.join(ICI, "rat_djonvincent.blend"), link=False) as (src, dst):
		dst.objects = list(src.objects)
	ob = [o for o in dst.objects if o is not None and o.type == "MESH"][0]
	me = ob.data
	# Pas lié à la scène : sa matrice « monde » n'est pas calculée, on part de sa pose propre.
	pos = [ob.matrix_basis @ v.co for v in me.vertices]
	zmin = min(p.z for p in pos)
	pos = [p - Vector((0, 0, zmin)) for p in pos]
	vers = {}
	for vg in ob.vertex_groups:
		n = vg.name
		if n in ("Bone", "Bone.001", "Bone.002", "Bone.003", "Bone.004", "Bone.005"):
			vers[vg.index] = "queue"
		elif n in ("Bone.008", "Bone.009", "Bone.016"):
			vers[vg.index] = "tete"
		elif n in ("Bone.018", "Bone.020", "Bone.022"):
			vers[vg.index] = "patte_0"
		elif n in ("Bone.017", "Bone.019", "Bone.021"):
			vers[vg.index] = "patte_2"
		elif n in ("Bone.010", "Bone.012", "Bone.014"):
			vers[vg.index] = "patte_1"
		elif n in ("Bone.011", "Bone.013", "Bone.015"):
			vers[vg.index] = "patte_3"
		else:
			vers[vg.index] = "corps"
	poids = []
	for v in me.vertices:
		d = {}
		for x in v.groups:
			o = vers.get(x.group, "corps")
			d[o] = d.get(o, 0.0) + x.weight
		t = sum(d.values())
		poids.append({k: w / t for k, w in d.items()} if t > 0.05 else {"corps": 1.0})

	def centre(nom, seuil=0.9):
		sel = [pos[i] for i, d in enumerate(poids) if d.get(nom, 0) > seuil]
		return sum(sel, Vector()) / len(sel)

	dos = max(p.z for p, d in zip(pos, poids) if d.get("corps", 0) > 0.5)
	pivots = {"corps": centre("corps")}
	for k in ("patte_0", "patte_1", "patte_2", "patte_3"):
		sel = [pos[i] for i, d in enumerate(poids) if d.get(k, 0) > 0.5]
		haut = max(p.z for p in sel)
		c = centre(k, 0.5)
		pivots[k] = Vector((c.x * 0.8, c.y, haut))
	sel_t = [p for p, d in zip(pos, poids) if d.get("tete", 0) > 0.5]
	pivots["tete"] = Vector((0, min(p.y for p in sel_t), dos * 0.75))
	sel_q = [p for p, d in zip(pos, poids) if d.get("queue", 0) > 0.5]
	pivots["queue"] = Vector((0, max(p.y for p in sel_q), sum(p.z for p in sel_q) / len(sel_q)))
	faces = []
	for p in me.polygons:
		q = all(poids[vi].get("queue", 0) > 0.5 for vi in p.vertices)
		faces.append((list(p.vertices), ("peau", (0.7, 0.55, 0.52)) if q else ("poil", POIL)))
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o)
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


def redresser(pos, poids, pivots, quelles=(0, 1, 2, 3)):
	"""Chaque patte tourne autour de son pivot pour que la patte tombe droit dessous."""
	for k in quelles:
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
	if espece == "chien":
		pos, faces, poids, pivots = charger_chien()
		redresser(pos, poids, pivots)
	elif espece == "chat":
		pos, faces, poids, pivots = charger_chat()
		redresser(pos, poids, pivots)
	elif espece == "rat":
		pos, faces, poids, pivots = charger_rat()
	else:
		pos, faces, poids, pivots = charger_gree(espece)
		redresser(pos, poids, pivots, GREES[espece]["redresser"])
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
	# Symétrie gauche-droite des pivots des pattes (les modèles ne sont pas tout à fait centrés).
	for a, b in (("patte_0", "patte_2"), ("patte_1", "patte_3")):
		x = (abs(pivots[a].x) + abs(pivots[b].x)) / 2
		y = (pivots[a].y + pivots[b].y) / 2
		z = (pivots[a].z + pivots[b].z) / 2
		pivots[a] = Vector((-x, y, z))
		pivots[b] = Vector((x, y, z))
	# Le pivot du corps au milieu des quatre pattes (les modèles le mettent où ils veulent).
	if espece not in ("chien", "chat"):
		ps = [pivots["patte_%d" % k] for k in range(4)]
		pivots["corps"] = Vector((0, sum(p.y for p in ps) / 4, sum(p.z for p in ps) / 4))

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
	ombre = occlusion(me, portee=0.1 * ESPECES[espece]["longueur"])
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
