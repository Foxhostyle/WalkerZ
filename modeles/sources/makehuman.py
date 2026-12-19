"""Personnages faits à partir de MakeHuman (corps, vêtements, cheveux et chaussures sous licence CC0).

Le corps de base de MakeHuman (hm08) reçoit ses cibles (homme ou femme, jeune adulte, poids,
muscle), puis chaque vêtement est ajusté dessus comme le fait MakeHuman (fichiers .mhclo : chaque
sommet du vêtement suit trois sommets du corps). Le corps caché sous les vêtements est retiré.
Le tout est posé dans la pose de repos du jeu (bras le long du corps), recalé sur les 18 os du
squelette du jeu (scripts/vitrine/perso_maillage.gd), réduit à moins de 8000 triangles, puis
exporté comme les autres modeles/perso_<tenue>.glb : couleur par sommet (prise dans l'image du
vêtement), ombre ambiante dans l'alpha, une matière par région (peau, cheveux, haut, bas...).

Données : modeles/sources/makehuman/ (sous-ensemble des fichiers MakeHuman, CC0, voir LISEZMOI).
Usage : python makehuman.py [-- tenue ...]   (sans nom : toutes les tenues)
"""
import sys, os, gzip, json, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Vector
import personnages as P
from atelier import vide, _g, _srgb, SORTIE

ICI = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(ICI, "makehuman")

# genre (0 femme, 1 homme), poids, muscle (0..1, 0.5 = moyen), vêtements, cheveux, chaussures,
# peau et cheveux (sRGB), mort ou vivant.
TENUES = {
	"survivant": {"genre": 1.0, "poids": 0.5, "muscle": 0.6, "habits": ["male_casualsuit05"],
		"cheveux": "short04", "chaussures": "shoes03", "peau": (0.78, 0.58, 0.46), "teinte_cheveux": (0.22, 0.15, 0.10)},
	"civil_pull": {"genre": 1.0, "poids": 0.6, "muscle": 0.5, "habits": ["male_casualsuit03"],
		"cheveux": "short02", "chaussures": "shoes01", "peau": (0.80, 0.61, 0.49), "teinte_cheveux": (0.28, 0.19, 0.12)},
	"civil_veste": {"genre": 0.0, "poids": 0.5, "muscle": 0.5, "habits": ["female_elegantsuit01"],
		"cheveux": "ponytail01", "chaussures": "shoes04", "peau": (0.82, 0.63, 0.52), "teinte_cheveux": (0.33, 0.22, 0.13)},
	"zombie": {"genre": 1.0, "poids": 0.3, "muscle": 0.4, "habits": ["male_worksuit01"],
		"cheveux": "short01", "chaussures": "shoes02", "peau": (0.55, 0.58, 0.47), "teinte_cheveux": (0.2, 0.18, 0.15), "mort": True},
	"zombie_sweat": {"genre": 1.0, "poids": 0.35, "muscle": 0.4, "habits": ["male_casualsuit06"],
		"cheveux": "short03", "chaussures": "shoes05", "peau": (0.56, 0.57, 0.48), "teinte_cheveux": (0.25, 0.2, 0.15), "mort": True},
}
CIBLE_TRIANGLES = 7600
GONFLE_CHEVEUX = 0.004


def lire_obj(chemin):
	"""Sommets, coordonnées de texture, faces (indices de sommets, indices de texture, groupe)."""
	v, vt, f = [], [], []
	g = None
	for l in open(chemin):
		if l.startswith("v "):
			v.append([float(x) for x in l.split()[1:4]])
		elif l.startswith("vt "):
			vt.append([float(x) for x in l.split()[1:3]])
		elif l.startswith("g "):
			g = l.split()[1]
		elif l.startswith("f "):
			iv, it = [], []
			for t in l.split()[1:]:
				p = t.split("/")
				iv.append(int(p[0]) - 1)
				it.append(int(p[1]) - 1 if len(p) > 1 and p[1] else -1)
			f.append((iv, it, g))
	return v, vt, f


def lire_mhclo(chemin):
	"""Les liens de chaque sommet du vêtement au corps, les échelles et les sommets du corps à cacher."""
	ech, liens, cache = {}, [], set()
	section = None
	for l in open(chemin):
		l = l.split("#")[0].strip()
		if not l:
			continue
		m = l.split()
		if m[0] in ("x_scale", "y_scale", "z_scale"):
			ech[m[0][0]] = (int(m[1]), int(m[2]), float(m[3]))
			continue
		if m[0] == "verts":
			section = "verts"
			continue
		if m[0] == "delete_verts":
			section = "cache"
			continue
		if m[0][0].isalpha():
			# (un mot-clé comme « material » peut se glisser dans la liste des sommets)
			continue
		if section == "verts":
			if len(m) == 1:
				liens.append(((int(m[0]), 0, 0), (1.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
			else:
				liens.append(((int(m[0]), int(m[1]), int(m[2])), tuple(float(x) for x in m[3:6]),
					tuple(float(x) for x in m[6:9])))
		elif section == "cache":
			k = 0
			while k < len(m):
				if k + 2 < len(m) and m[k + 1] == "-":
					cache.update(range(int(m[k]), int(m[k + 2]) + 1))
					k += 3
				else:
					cache.add(int(m[k]))
					k += 1
	return ech, liens, cache


def image(chemin):
	"""Les pixels d'une image (liste à plat RGBA, linéaire) et sa taille."""
	im = bpy.data.images.load(chemin)
	im.colorspace_settings.name = "sRGB"
	px = list(im.pixels)
	return px, im.size[0], im.size[1]


def couleur_uv(img, u, v):
	px, w, h = img
	x = min(w - 1, max(0, int((u % 1.0) * w)))
	y = min(h - 1, max(0, int((v % 1.0) * h)))
	k = (y * w + x) * 4
	return (*_srgb(px[k:k + 3]), px[k + 3])


def trois(x, bas, moy, haut):
	if x < 0.5:
		return {bas: 1 - 2 * x, moy: 2 * x}
	return {moy: 2 - 2 * x, haut: 2 * x - 1}


def ss(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3 - 2 * t)


def fabriquer(nom):
	T = TENUES[nom]
	mort = T.get("mort", False)
	rng = random.Random(nom)
	vide()
	# --- Le corps et ses cibles ---
	V, _, F = lire_obj(os.path.join(DATA, "base.obj"))
	nb_base = len(V)
	groupes = {}
	for iv, _, g in F:
		groupes.setdefault(g, set()).update(iv)

	def cible(n, w):
		if w <= 0:
			return
		with gzip.open(os.path.join(DATA, "cibles", n + ".target.gz"), "rt") as f:
			for l in f:
				if not l.strip() or l.startswith("#"):
					continue
				i, dx, dy, dz = l.split()
				i = int(i)
				V[i][0] += w * float(dx); V[i][1] += w * float(dy); V[i][2] += w * float(dz)

	for gn, wg in (("female", 1 - T["genre"]), ("male", T["genre"])):
		if wg <= 0:
			continue
		for eth in ("african", "asian", "caucasian"):
			cible("%s-%s-young" % (eth, gn), wg / 3)
		for mu, wm in trois(T["muscle"], "minmuscle", "averagemuscle", "maxmuscle").items():
			for po, wp in trois(T["poids"], "minweight", "averageweight", "maxweight").items():
				cible("universal-%s-young-%s-%s" % (gn, mu, po), wg * wm * wp)

	# --- Les poids de MakeHuman sur ses os ---
	W = json.load(gzip.open(os.path.join(DATA, "poids.json.gz"), "rt"))["weights"]
	RIG = json.load(open(os.path.join(DATA, "squelette.json")))
	wv = [dict() for _ in V]
	for b, lst in W.items():
		for i, w in lst:
			wv[i][b] = wv[i].get(b, 0.0) + w

	# --- Les vêtements, ajustés sur le corps : leurs sommets rejoignent la liste ---
	pieces = []   # (sorte, début, faces, uv, image)
	cache = set()
	portes = [(h, "habit") for h in T["habits"]] + [(T["chaussures"], "chaussure"), (T["cheveux"], "cheveux")]
	for h, sorte in portes:
		d = os.path.join(DATA, "habits", h)
		ech, liens, cc = lire_mhclo(os.path.join(d, h + ".mhclo"))
		cache |= cc
		hv, hvt, hf = lire_obj(os.path.join(d, h + ".obj"))
		assert len(hv) == len(liens), (h, len(hv), len(liens))
		s = []
		for k, ax in enumerate("xyz"):
			a, b, r = ech[ax]
			s.append(abs(V[a][k] - V[b][k]) / r)
		debut = len(V)
		for (i, j, k), (wi, wj_, wk), off in liens:
			p = [wi * V[i][c] + wj_ * V[j][c] + wk * V[k][c] + off[c] * s[c] for c in range(3)]
			V.append(p)
			d_ = {}
			for idx, w in ((i, wi), (j, wj_), (k, wk)):
				for bb, x in wv[idx].items():
					d_[bb] = d_.get(bb, 0.0) + w * x
			wv.append(d_)
		pieces.append((sorte, debut, hf, hvt, image(os.path.join(d, "couleur.png"))))

	for d_ in wv:
		t = sum(d_.values())
		if t > 0:
			for b in d_:
				d_[b] /= t

	# --- Repère du jeu, échelle ---
	J = {}
	for gn, s in groupes.items():
		if gn.startswith("joint-"):
			c = [sum(V[i][k] for i in s) / len(s) for k in range(3)]
			J[gn] = Vector((-c[0], c[1], -c[2])) * 0.1
	P0 = [Vector((-v[0], v[1], -v[2])) * 0.1 for v in V]

	def tete_os(b):
		h = RIG[b]["head"]
		if h.get("strategy") == "CUBE":
			return J[h["cube_name"]].copy()
		return sum((P0[i] for i in h["vertex_indices"]), Vector()) / len(h["vertex_indices"])

	m = P.mesures(False)
	R = P.repos(m)
	hanche = (tete_os("thigh_l").y + tete_os("thigh_r").y) / 2
	sol = min(P0[i].y for i in groupes["body"])
	if pieces:
		sol = min(sol, min(P0[i].y for i in range(nb_base, len(P0))))
	ech = (m["bassin_y"] - m["hanche_bas"]) / (hanche - sol)
	for p in P0:
		p.y -= sol
		p *= ech
	for k in J:
		J[k].y -= sol
		J[k] *= ech

	# --- Pose de repos du jeu : bras et jambes tournés autour de leurs jointures ---
	def rot(a_, b_):
		return a_.normalized().rotation_difference(b_.normalized()).to_matrix()

	def poser(haut_, bas_, bout, dirv, d_haut, d_bas):
		h, mi, bo = tete_os(haut_), tete_os(bas_), tete_os(bout)
		R1 = rot(mi - h, dirv)
		mi2 = h + R1 @ (mi - h)
		R2 = rot((h + R1 @ (bo - h)) - mi2, dirv)

		def tr(p, b):
			if b in d_haut:
				return h + R1 @ (p - h)
			if b in d_bas:
				return mi2 + R2 @ (R1 @ (p - h) + h - mi2)
			return None
		return tr

	def doigts(s):
		return {"%s_0%d_%s" % (d, k, s) for d in ("thumb", "index", "middle", "ring", "pinky") for k in (1, 2, 3)}

	transfs = {}
	for cote, s in ((-1.0, "l"), (1.0, "r")):
		transfs["bras" + s] = poser("upperarm_" + s, "lowerarm_" + s, "hand_" + s, P.dir_bras(cote),
			{"upperarm_" + s}, {"lowerarm_" + s, "hand_" + s} | doigts(s))
		transfs["jambe" + s] = poser("thigh_" + s, "calf_" + s, "foot_" + s, Vector((0, -1, 0)),
			{"thigh_" + s}, {"calf_" + s})

	def pose_pt(p, b):
		for t in transfs.values():
			q = t(p, b)
			if q is not None:
				return q
		if b.startswith("foot") or b.startswith("ball"):
			s = b[-1]
			a_ = tete_os("foot_" + s)
			return p + (transfs["jambe" + s](a_, "calf_" + s) - a_)
		return p

	PO = []
	for i, p in enumerate(P0):
		acc, tw = Vector(), 0.0
		for b, w in wv[i].items():
			acc += pose_pt(p, b) * w
			tw += w
		PO.append(acc / tw if tw > 0 else p.copy())

	# --- Les os du jeu ---
	CORR = {"pelvis": {P.BASSIN: 1}, "spine_01": {P.VENTRE: 1}, "spine_02": {P.VENTRE: 0.5, P.POITRINE: 0.5},
		"spine_03": {P.POITRINE: 1}, "neck_01": {P.COU: 1}, "head": {P.TETE: 1}, "Root": {P.BASSIN: 1}}
	OU = {P.BASSIN: ("pelvis", None), P.VENTRE: ("spine_01", None), P.POITRINE: ("spine_03", None),
		P.COU: ("neck_01", None), P.TETE: ("head", None)}
	for s, k in (("l", 0), ("r", 1)):
		CORR["clavicle_" + s] = {P.POITRINE: 1}
		CORR["upperarm_" + s] = {P.BRAS_G + k: 1}
		CORR["lowerarm_" + s] = {P.AVANT_G + k: 1}
		CORR["hand_" + s] = {P.MAIN_G + k: 1}
		for d in doigts(s):
			CORR[d] = {P.MAIN_G + k: 1}
		CORR["thigh_" + s] = {P.CUISSE_G + k: 1}
		CORR["calf_" + s] = {P.TIBIA_G + k: 1}
		CORR["foot_" + s] = {P.PIED_G + k: 1}
		CORR["ball_" + s] = {P.PIED_G + k: 1}
		OU[P.BRAS_G + k] = ("upperarm_" + s, None)
		OU[P.AVANT_G + k] = ("lowerarm_" + s, "upperarm_" + s)
		OU[P.MAIN_G + k] = ("hand_" + s, "lowerarm_" + s)
		OU[P.CUISSE_G + k] = ("thigh_" + s, None)
		OU[P.TIBIA_G + k] = ("calf_" + s, "thigh_" + s)
		OU[P.PIED_G + k] = ("foot_" + s, "calf_" + s)
	decal = {}
	for o, (b, parent) in OU.items():
		decal[o] = R[o][0] - pose_pt(tete_os(b), parent or b)
	# Le tronc monte d'un bloc avec les épaules (sinon le cou s'écrase) ; le bassin suit les hanches.
	ep = (decal[P.BRAS_G] + decal[P.BRAS_D]) / 2
	ha = (decal[P.CUISSE_G] + decal[P.CUISSE_D]) / 2
	for o in (P.POITRINE, P.COU, P.TETE):
		decal[o] = Vector((0.0, ep.y, decal[o].z * 0.5))
	decal[P.BASSIN] = Vector((0.0, ha.y, ha.z))
	decal[P.VENTRE] = (decal[P.BASSIN] + decal[P.POITRINE]) / 2

	wj = []
	for i in range(len(V)):
		d = {}
		for b, w in wv[i].items():
			for o, f in CORR.get(b, {P.BASSIN: 1}).items():
				d[o] = d.get(o, 0.0) + w * f
		if not d:
			d = {P.BASSIN: 1.0}
		top = sorted(d.items(), key=lambda x: -x[1])[:4]
		t = sum(w for _, w in top)
		wj.append({o: w / t for o, w in top})
	PF = [p + sum((decal[o] * w for o, w in wj[i].items()), Vector()) for i, p in enumerate(PO)]

	# Ne cacher du corps que ce qu'un vêtement recouvre vraiment : un rayon partant de la peau
	# doit le rencontrer (sinon l'encolure ouverte laisserait voir l'intérieur du dos).
	from mathutils.bvhtree import BVHTree
	pf_h, ff_h = [], []
	for sorte, debut, hf, hvt, img in pieces:
		if sorte == "cheveux":
			continue
		for iv, _, _ in hf:
			ff_h.append([debut + i for i in iv])
	arbre = BVHTree.FromPolygons(PF, ff_h, epsilon=0.0)
	nrm = {}
	for iv, _, g in F:
		if g != "body":
			continue
		a, b, c = PF[iv[0]], PF[iv[1]], PF[iv[2]]
		n = (b - a).cross(c - a)
		for i in iv:
			nrm[i] = nrm.get(i, Vector()) + n
	for i in list(cache):
		n = nrm.get(i)
		if n is None or n.length == 0:
			continue
		n = n.normalized()
		if arbre.ray_cast(PF[i] + n * 0.001, n, 0.06)[0] is None:
			cache.discard(i)
	# La peau recouverte de près par un vêtement, même hors de sa liste, est cachée aussi :
	# une fois le maillage réduit, le tissu la laisserait percer.
	for i, n in nrm.items():
		if i in cache or n.length == 0:
			continue
		n = n.normalized()
		# Tout près au-dessus, ou juste en dessous (la manche pliée autrement que le bras passe
		# sous la peau de l'épaule).
		if arbre.ray_cast(PF[i] + n * 0.001, n, 0.012)[0] is not None \
				or arbre.ray_cast(PF[i] + n * 0.001, -n, 0.02)[0] is not None:
			cache.add(i)

	# --- Les faces gardées : le corps visible, les yeux, les pièces ---
	yeux = groupes["helper-l-eye"] | groupes["helper-r-eye"]
	faces = []    # (indices, région, couleurs par coin ou None)
	tete_c = R[P.TETE][0]
	TAILLE_Y = R[P.BASSIN][0].y + 0.02

	def f_cuir(p):
		"""Le cuir chevelu sous les cheveux : peint de leur couleur, pour boucher les trous."""
		r = p - tete_c
		devant = -r.z
		lim = 0.07 + 0.14 * ss(-0.03, 0.07, devant)
		return r.y - lim

	for iv, _, g in F:
		if g in ("helper-l-eye", "helper-r-eye"):
			faces.append((iv, "lisse", None))
		elif g == "body" and not any(i in cache for i in iv):
			c = sum((PF[i] for i in iv), Vector()) / len(iv)
			faces.append((iv, "cheveux" if f_cuir(c) > 0 else "peau", None))
	# Couleurs des pièces, prises dans leur image ; régions haut et bas des tenues.
	for sorte, debut, hf, hvt, img in pieces:
		cols = []
		for iv, it, _ in hf:
			cc = [couleur_uv(img, *hvt[t]) if t >= 0 else (0.5, 0.5, 0.5, 1.0) for t in it]
			cols.append(cc)
		if sorte == "habit":
			# Couleur type du haut (torse) et du bas (tibias) ; entre les deux, la plus proche.
			def moy(sel):
				acc, n = [0.0, 0.0, 0.0], 0
				for (iv, it, _), cc in zip(hf, cols):
					y = sum(PF[debut + i].y for i in iv) / len(iv)
					if sel(y):
						for c in cc:
							for k in range(3):
								acc[k] += c[k]
							n += 1
				return [x / max(1, n) for x in acc]
			ch = moy(lambda y: y > 1.2)
			cb = moy(lambda y: y < 0.6)
		for (iv, it, _), cc in zip(hf, cols):
			idx = [debut + i for i in iv]
			if sorte == "cheveux":
				r = "cheveux"
			elif sorte == "chaussure":
				r = "chaussure"
			else:
				y = sum(PF[i].y for i in idx) / len(idx)
				if y > TAILLE_Y + 0.05:
					r = "haut"
				elif y < 0.6:
					r = "bas"
				else:
					c = [sum(x[k] for x in cc) / len(cc) for k in range(3)]
					dh = sum((c[k] - ch[k]) ** 2 for k in range(3))
					db = sum((c[k] - cb[k]) ** 2 for k in range(3))
					r = "haut" if dh < db else "bas"
			faces.append((idx, r, cc))

	# --- Le maillage Blender ---
	utilises = sorted({i for iv, _, _ in faces for i in iv})
	nouv = {i: k for k, i in enumerate(utilises)}
	bm = bmesh.new()
	for i in utilises:
		bm.verts.new(_g(PF[i]))
	bm.verts.ensure_lookup_table()
	presentes = [r for r in P.REGIONS if r in {f[1] for f in faces}]
	gardees = []
	for iv, r, cc in faces:
		try:
			f = bm.faces.new([bm.verts[nouv[i]] for i in iv])
		except ValueError:
			continue
		f.material_index = presentes.index(r)
		gardees.append((r, cc))
	# Les cheveux, un peu décollés du crâne.
	bm.normal_update()
	for f, (r, cc) in zip(bm.faces, gardees):
		if r == "cheveux" and cc is not None:
			for v in f.verts:
				v.tag = True
	for v in bm.verts:
		if v.tag:
			v.co += v.normal * GONFLE_CHEVEUX
			v.tag = False
	me = bpy.data.meshes.new(nom)
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new(nom, me)
	bpy.context.scene.collection.objects.link(ob)
	for r in presentes:
		me.materials.append(bpy.data.materials.get(r) or bpy.data.materials.new(r))
	# Couleur par coin : l'image du vêtement, la peau, l'iris.
	peau = T["peau"]
	cheveux = T["teinte_cheveux"]
	col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
	for poly, (r, cc) in zip(me.polygons, gardees):
		for n_, li in enumerate(poly.loop_indices):
			if cc is not None:
				c = cc[n_][:3]
				if r == "cheveux":
					# Cheveux : la luminance de l'image sur la teinte voulue.
					lum = (c[0] + c[1] + c[2]) / 3
					c = tuple(x * (0.5 + lum * 1.4) for x in _srgb(cheveux))
			elif r == "lisse":
				c = _srgb((0.9, 0.9, 0.88))
			else:
				c = _srgb(cheveux if r == "cheveux" else peau)
			f = 1.0 + rng.uniform(-0.03, 0.03)
			col.data[li].color = (min(1.0, c[0] * f), min(1.0, c[1] * f), min(1.0, c[2] * f), 1.0)
	for gn in ("helper-l-eye", "helper-r-eye"):
		s = [nouv[i] for i in groupes[gn] if i in nouv]
		ymax = max(me.vertices[k].co.y for k in s)
		ymin = min(me.vertices[k].co.y for k in s)
		iris = {k for k in s if me.vertices[k].co.y > ymin + (ymax - ymin) * 0.78}
		for poly in me.polygons:
			for li in poly.loop_indices:
				if me.loops[li].vertex_index in iris:
					col.data[li].color = (*_srgb((0.22, 0.16, 0.1)), 1.0)
	# Les poids sur les os du jeu.
	grp = [ob.vertex_groups.new(name=n) for n in P.NOMS]
	for k, i in enumerate(utilises):
		for o, w in wj[i].items():
			if w > 1e-4:
				grp[o].add([k], w, "REPLACE")
	tris0 = sum(len(p.vertices) - 2 for p in me.polygons)
	# Réduction : les bords entre régions sont protégés.
	bord = ob.vertex_groups.new(name="bord")
	regv = {}
	for poly in me.polygons:
		for vi in poly.vertices:
			regv.setdefault(vi, set()).add(poly.material_index)
	bord.add([vi for vi, rs in regv.items() if len(rs) > 1], 1.0, "REPLACE")
	bpy.context.view_layer.objects.active = ob
	ob.select_set(True)
	if tris0 > CIBLE_TRIANGLES:
		dec = ob.modifiers.new("dec", "DECIMATE")
		dec.ratio = CIBLE_TRIANGLES / tris0
		dec.use_collapse_triangulate = True
		dec.vertex_group = "bord"
		dec.vertex_group_factor = 10.0
		dec.invert_vertex_group = True
		bpy.ops.object.modifier_apply(modifier="dec")
	me = ob.data
	ob.vertex_groups.remove(ob.vertex_groups["bord"])
	# L'ombre ambiante dans l'alpha.
	ombre = P.occlusion(me)
	attr = me.color_attributes["Col"]
	for poly in me.polygons:
		for li in poly.loop_indices:
			c = attr.data[li].color
			attr.data[li].color = (c[0], c[1], c[2], ombre[me.loops[li].vertex_index])
	me.color_attributes.active_color = attr
	me.shade_smooth()
	for v in me.vertices:
		gs = sorted([(x.group, x.weight) for x in v.groups], key=lambda x: -x[1])
		for gi, _ in gs[4:]:
			ob.vertex_groups[gi].remove([v.index])
		t = sum(w for _, w in gs[:4]) or 1.0
		for gi, w in gs[:4]:
			ob.vertex_groups[gi].add([v.index], w / t, "REPLACE")
	# Le squelette du jeu.
	ad = bpy.data.armatures.new("squelette")
	arm = bpy.data.objects.new("squelette", ad)
	bpy.context.scene.collection.objects.link(arm)
	bpy.context.view_layer.objects.active = arm
	bpy.ops.object.mode_set(mode="EDIT")
	for k, n in enumerate(P.NOMS):
		o, b = R[k]
		eb = ad.edit_bones.new(n)
		eb.head = _g(o)
		eb.tail = _g(o + b[1] * 0.08)
		eb.align_roll(_g(b[2]))
	bpy.ops.object.mode_set(mode="OBJECT")
	ob.parent = arm
	mod = ob.modifiers.new("squelette", "ARMATURE")
	mod.object = arm
	tris = sum(len(p.vertices) - 2 for p in me.polygons)
	if os.environ.get("ATELIER_BLEND"):
		chemin = os.environ["ATELIER_BLEND"].replace("{nom}", "perso_" + nom)
		bpy.ops.wm.save_as_mainfile(filepath=chemin)
		print("SCENE %s -> %s" % (nom, chemin))
		return tris
	chemin = os.environ.get("MH_SORTIE", SORTIE)
	chemin = os.path.join(chemin, "perso_%s.glb" % nom)
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=chemin, export_format="GLB", use_selection=True, export_yup=True,
		export_apply=False, export_skins=True, export_animations=False, export_vertex_color="ACTIVE",
		export_normals=True, export_texcoords=False, export_materials="EXPORT", export_extras=False)
	print("MODELE perso_%s : %d -> %d triangles -> %s" % (nom, tris0, tris, chemin))
	return tris


if __name__ == "__main__":
	noms = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(TENUES)
	for n in noms:
		fabriquer(n)
