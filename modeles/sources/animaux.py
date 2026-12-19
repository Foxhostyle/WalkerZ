"""Le chien et le chat, en trois pièces chacun, comme le jeu les anime (scripts/actor.gd) :
« corps » (tronc, cou, tête), « patte » (une seule, qui tourne autour de sa hanche : l'origine)
et « queue » (qui part de l'origine vers l'arrière, +z). L'avant regarde vers -z, y vers le haut,
en mètres, aux mesures du dessin qu'ils remplacent.

Le pelage est gris neutre : le jeu le teint à la robe de chaque animal (région « poil »), le
poitrail et le ventre plus clairs (« poil_long »). Truffe, yeux et griffes : « lisse ».
L'alpha des couleurs porte l'ombre des creux (occlusion), comme pour les personnages.

	python modeles/sources/animaux.py            # écrit modeles/anim_chien_*.glb, anim_chat_*.glb
"""
import os
import sys
import math
sys.path.insert(0, os.path.dirname(__file__))
import bpy
import bmesh
from mathutils import Vector
from atelier import vide, SORTIE, _g, _srgb
from personnages import Corps, occlusion, mix, sombre

V3 = Vector
X = V3((1, 0, 0))
POIL = (0.5, 0.5, 0.5)       # teint par le jeu
CLAIR = (0.62, 0.62, 0.62)   # teint par le jeu, plus clair
NOIR = (0.03, 0.028, 0.027)
REGIONS = ["poil", "poil_long", "lisse", "peau"]

ESPECES = {
	# l : longueur, h : hauteur des hanches, e : épaisseur (les mesures de actor.gd)
	"chien": {"l": 0.7, "h": 0.5, "e": 0.24},
	"chat": {"l": 0.42, "h": 0.26, "e": 0.14},
}


def chemin(cp, sections, n=14, pas=2, bout0=True, bout1=True, forme=None):
	"""Un tube le long d'un chemin dans le plan de symétrie (x = 0) : sections (pos, rx, ry, région).
	Chaque anneau est perpendiculaire au chemin ; rx en largeur, ry dans le plan."""
	secs = []
	for i, (p, rx, ry, reg) in enumerate(sections):
		a = sections[max(0, i - 1)][0]
		b = sections[min(len(sections) - 1, i + 1)][0]
		t = (b - a).normalized()
		nrm = X.cross(t).normalized()
		col = POIL if reg == "poil" else (CLAIR if reg == "poil_long" else NOIR)
		secs.append((p, X * rx, nrm * ry, {0: 1}, col, reg))
	return cp.manche(secs, n=n, pas=pas, bout0=bout0, bout1=bout1, forme=forme)


def boule(cp, c, r, col, reg, n=10, j=6, ecrase=(1.0, 1.0, 1.0)):
	ann = []
	for k in range(j + 1):
		ph = math.pi * k / j
		yy = -math.cos(ph)
		rr = max(math.sin(ph), 0.03)
		ann.append(cp.anneau(c + V3((0, yy * r * ecrase[1], 0)), X * r * rr * ecrase[0], V3((0, 0, 1)) * r * rr * ecrase[2], {0: 1}, col, reg, n=n))
	cp.peau(ann, True, True)


def ventre_clair(seuil):
	"""Le dessous (ventre, poitrail, gorge) plus clair : au-dessous de la hauteur « seuil » du tube."""
	def f(theta, p):
		# theta : 0 côté +x ; pi / 2 côté « dessus » ou « dessous » selon le sens du chemin.
		return (0.0, CLAIR if math.sin(theta) < seuil else None)
	return f


def corps_chien(cp, e, l, h, chat=False):
	z = lambda k: k * l
	if not chat:
		secs = [
			(V3((0, h + 0.035, z(0.52))), 0.03, 0.035, "poil"),
			(V3((0, h + 0.03, z(0.45))), 0.08, 0.095, "poil"),
			(V3((0, h + 0.025, z(0.31))), 0.098, 0.11, "poil"),
			(V3((0, h + 0.03, z(0.12))), 0.085, 0.095, "poil"),
			(V3((0, h + 0.005, z(-0.08))), 0.102, 0.13, "poil"),
			(V3((0, h - 0.005, z(-0.26))), 0.107, 0.145, "poil"),
			(V3((0, h + 0.03, z(-0.38))), 0.095, 0.125, "poil"),
			(V3((0, h + 0.08, z(-0.46))), 0.075, 0.09, "poil"),
			(V3((0, h + 0.13, z(-0.51))), 0.064, 0.072, "poil"),
		]
	else:
		secs = [
			(V3((0, h + 0.03, z(0.5))), 0.022, 0.025, "poil"),
			(V3((0, h + 0.01, z(0.43))), 0.056, 0.075, "poil"),
			(V3((0, h + 0.005, z(0.28))), 0.064, 0.09, "poil"),
			(V3((0, h - 0.005, z(0.08))), 0.06, 0.088, "poil"),
			(V3((0, h - 0.005, z(-0.12))), 0.062, 0.09, "poil"),
			(V3((0, h + 0.0, z(-0.3))), 0.058, 0.085, "poil"),
			(V3((0, h + 0.04, z(-0.42))), 0.045, 0.056, "poil"),
			(V3((0, h + 0.075, z(-0.5))), 0.04, 0.045, "poil"),
		]
	chemin(cp, secs, n=16, pas=2, forme=ventre_clair(-0.45))
	tete(cp, secs[-1][0], e, chat)


def tete(cp, nuque, e, chat):
	"""Le crâne, le museau (long chez le chien, court chez le chat), la truffe, les yeux, les oreilles."""
	k = e / 0.24
	if not chat:
		secs = [
			(nuque + V3((0, 0.0, 0.03)), 0.035, 0.04, "poil"),
			(nuque + V3((0, 0.02, 0.0)), 0.066, 0.066, "poil"),
			(nuque + V3((0, 0.025, -0.05)), 0.072, 0.068, "poil"),
			(nuque + V3((0, 0.012, -0.1)), 0.058, 0.055, "poil"),
			(nuque + V3((0, -0.012, -0.14)), 0.04, 0.042, "poil"),
			(nuque + V3((0, -0.022, -0.2)), 0.034, 0.034, "poil"),
			(nuque + V3((0, -0.026, -0.245)), 0.024, 0.026, "poil"),
		]
	else:
		secs = [
			(nuque + V3((0, 0.0, 0.02)), 0.025, 0.028, "poil"),
			(nuque + V3((0, 0.014, -0.008)), 0.054, 0.05, "poil"),
			(nuque + V3((0, 0.014, -0.04)), 0.06, 0.052, "poil"),
			(nuque + V3((0, 0.0, -0.07)), 0.042, 0.038, "poil"),
			(nuque + V3((0, -0.01, -0.088)), 0.024, 0.022, "poil"),
		]

	def museau(theta, p):
		# Le dessous du museau et la gorge clairs ; la babine sombre.
		s = math.sin(theta)
		if s < -0.55:
			return (0.0, CLAIR)
		return (0.0, None)
	chemin(cp, secs, n=16, pas=2, forme=museau)
	bout = secs[-1][0]
	# La truffe.
	boule(cp, bout + V3((0, 0.006 * k, -0.012 * k)), 0.018 * k if not chat else 0.008, NOIR, "lisse", n=10, j=5, ecrase=(1.2, 0.85, 0.9))
	# Les yeux : sur les côtés du front, un peu en avant.
	crane = secs[2][0]
	for cote in (-1.0, 1.0):
		if not chat:
			o = crane + V3((cote * 0.05, 0.018, -0.04))
			boule(cp, o, 0.011, (0.06, 0.04, 0.03), "lisse", n=8, j=5)
		else:
			o = crane + V3((cote * 0.033, 0.012, -0.034))
			boule(cp, o, 0.0085, (0.42, 0.45, 0.12), "lisse", n=8, j=5)
	# Les oreilles : une coquille épaisse, la pointe vers le haut (couchée vers l'arrière chez le chien).
	for cote in (-1.0, 1.0):
		if not chat:
			base = crane + V3((cote * 0.045, 0.05, 0.02))
			pointe = base + V3((cote * 0.03, 0.07, 0.03))
			larg, ep = 0.032, 0.012
		else:
			base = crane + V3((cote * 0.036, 0.038, 0.012))
			pointe = base + V3((cote * 0.008, 0.042, 0.006))
			larg, ep = 0.02, 0.007
		d = (pointe - base)
		secs_o = []
		for i, t in enumerate([0.0, 0.35, 0.7, 1.0]):
			c = base + d * t
			r = larg * (1.0 - t * 0.85)
			secs_o.append((c, V3((0, 0, 1)) * r, X * ep * (1.0 - t * 0.6) * (1 if cote > 0 else 1), {0: 1}, POIL, "poil"))
		cp.manche(secs_o, n=8, pas=1, bout0=True, bout1=True)


def patte(cp, e, h, chat):
	"""Une patte, de la hanche (l'origine) au sol : cuisse épaisse, jarret, canon fin, pied ovale."""
	long = h - e * 0.1
	k = e / 0.24
	secs = [
		(V3((0, 0.02, 0.0)), 0.026 * k, 0.05 * k, "poil"),
		(V3((0, -long * 0.22, 0.012 * k)), 0.03 * k, 0.052 * k, "poil"),
		(V3((0, -long * 0.48, 0.02 * k)), 0.026 * k, 0.03 * k, "poil"),
		(V3((0, -long * 0.72, 0.008 * k)), 0.019 * k, 0.021 * k, "poil"),
		(V3((0, -long + 0.035 * k, -0.004 * k)), 0.02 * k, 0.022 * k, "poil_long"),
	]
	chemin(cp, secs, n=12, pas=2, bout0=True, bout1=False)
	# Le pied : des anneaux horizontaux empilés, la pelote sombre dessous.
	anneaux = []
	for i, (c, ax, az, pw, col, reg) in enumerate([
		(V3((0, -long + 0.004 * k, -0.005 * k)), X * 0.022 * k, V3((0, 0, 1)) * 0.03 * k, {0: 1}, NOIR, "lisse"),
		(V3((0, -long + 0.012 * k, -0.008 * k)), X * 0.027 * k, V3((0, 0, 1)) * 0.036 * k, {0: 1}, CLAIR, "poil_long"),
		(V3((0, -long + 0.03 * k, -0.002 * k)), X * 0.023 * k, V3((0, 0, 1)) * 0.028 * k, {0: 1}, CLAIR, "poil_long"),
		(V3((0, -long + 0.045 * k, 0.002 * k)), X * 0.019 * k, V3((0, 0, 1)) * 0.02 * k, {0: 1}, CLAIR, "poil_long"),
	]):
		anneaux.append(cp.anneau(c, ax, az, pw, col, reg, n=12))
	cp.peau(anneaux, True, False)


def queue(cp, e, l, chat):
	k = e / 0.24
	if not chat:
		pts = [(V3((0, 0, -0.01)), 0.03), (V3((0, 0.05, 0.1)), 0.028), (V3((0, 0.14, 0.17)), 0.024), (V3((0, 0.24, 0.18)), 0.016), (V3((0, 0.27, 0.17)), 0.006)]
	else:
		pts = [(V3((0, 0, -0.01)), 0.016), (V3((0, -0.012, 0.1)), 0.015), (V3((0, 0.03, 0.2)), 0.014), (V3((0, 0.12, 0.26)), 0.013), (V3((0, 0.18, 0.24)), 0.011), (V3((0, 0.195, 0.225)), 0.005)]
	secs = [(p, r, r, "poil") for (p, r) in pts]
	chemin(cp, secs, n=10, pas=2, bout0=True, bout1=True)


def exporter(cp, nom):
	vide()
	me = bpy.data.meshes.new(nom)
	bm = bmesh.new()
	vs = [bm.verts.new(_g(p)) for p in cp.v]
	presentes = [r for r in REGIONS if any(reg == r for (_, reg) in cp.faces)]
	mats = {r: i for i, r in enumerate(presentes)}
	for (q, reg) in cp.faces:
		if len(set(q)) < len(q):
			continue
		try:
			f = bm.faces.new([vs[i] for i in q])
		except ValueError:
			continue
		f.material_index = mats[reg]
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new(nom, me)
	bpy.context.scene.collection.objects.link(ob)
	for r in presentes:
		me.materials.append(bpy.data.materials.get(r) or bpy.data.materials.new(r))
	attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
	ombre = occlusion(me, portee=0.12)
	for poly in me.polygons:
		for li in poly.loop_indices:
			vi = me.loops[li].vertex_index
			attr.data[li].color = (*_srgb(cp.col[vi]), ombre[vi])
	me.color_attributes.active_color = attr
	me.shade_smooth()
	tris = sum(len(p.vertices) - 2 for p in me.polygons)
	if os.environ.get("ATELIER_BLEND"):
		bpy.ops.wm.save_as_mainfile(filepath=os.environ["ATELIER_BLEND"].replace("{nom}", nom))
		return tris
	sortie = os.path.join(SORTIE, nom + ".glb")
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=sortie, export_format="GLB", use_selection=True, export_yup=True,
		export_apply=False, export_animations=False, export_vertex_color="ACTIVE",
		export_normals=True, export_texcoords=False, export_materials="EXPORT", export_extras=False)
	print("MODELE %s : %d triangles -> %s" % (nom, tris, sortie))
	return tris


def fabriquer(espece):
	m = ESPECES[espece]
	e, l, h = m["e"], m["l"], m["h"]
	chat = espece == "chat"
	for piece in ("corps", "patte", "queue"):
		cp = Corps(hash((espece, piece)) % 1000)
		if piece == "corps":
			corps_chien(cp, e, l, h, chat)
		elif piece == "patte":
			patte(cp, e, h, chat)
		else:
			queue(cp, e, l, chat)
		exporter(cp, "anim_%s_%s" % (espece, piece))


if __name__ == "__main__":
	especes = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ESPECES)
	for n in especes:
		fabriquer(n)
