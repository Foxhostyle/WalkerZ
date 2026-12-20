"""Personnages : survivants et civils (plusieurs tenues), morts-vivants (deux tenues).

Méthode (skill character-artist, et la construction par tranches mesurées de
HUNGPHAM789/claude-blender-lowpoly-humanoid) : le corps est une suite de « manches », des anneaux
de sommets posés le long des os, chacun avec ses poids sur le squelette. La silhouette vient du
vêtement ; seuls la tête et les mains sont de la peau. Le visage a ses volumes (nez, arcades,
pommettes, menton, oreilles) plutôt que des taches.

Le squelette est exactement celui du jeu (scripts/vitrine/perso_maillage.gd) : 18 os sans parent,
aux mêmes places, pour le gabarit de référence (graine 0). Le jeu déforme ensuite le corps selon la
taille et la corpulence de chacun, et choisit ses couleurs : chaque partie porte le nom de sa
« région » (peau, cheveux, haut, dessous, bas, chaussure, gants, detail) au lieu d'une matière.

Repère du jeu : y en haut, le personnage regarde vers -z, sa droite est +x, en mètres.
Écrit modeles/perso_<tenue>.glb (maillage, poids, squelette).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from atelier import vide, SORTIE
from atelier import _g, _srgb

NOMS = ["bassin", "ventre", "poitrine", "cou", "tete", "bras_g", "bras_d", "avant_g", "avant_d",
	"main_g", "main_d", "cuisse_g", "cuisse_d", "tibia_g", "tibia_d", "pied_g", "pied_d", "batte"]
(BASSIN, VENTRE, POITRINE, COU, TETE, BRAS_G, BRAS_D, AVANT_G, AVANT_D, MAIN_G, MAIN_D,
	CUISSE_G, CUISSE_D, TIBIA_G, TIBIA_D, PIED_G, PIED_D, BATTE) = range(18)
REGIONS = ["peau", "cheveux", "haut", "dessous", "bas", "chaussure", "gants", "detail", "lisse"]
V3 = Vector


# --- Le squelette du jeu (perso_maillage.gd : mesures, _poses_de_repos) ---

def mesures(zombie):
	s = 1.0
	c = 0.96 if zombie else 1.0
	m = {"s": s, "c": c, "cheville": 0.085 * s, "tibia": 0.425 * s, "cuisse": 0.43 * s,
		"hanche_x": 0.092 * s * c, "hanche_bas": 0.06 * s, "ventre": 0.12 * s, "poitrine": 0.16 * s,
		"cou": 0.25 * s, "tete": 0.07 * s, "epaule": V3((0.185 * s * c, 0.19 * s, 0.0)),
		"bras": 0.29 * s, "avant": 0.255 * s, "main": 0.08 * s}
	m["bassin_y"] = m["cheville"] + m["tibia"] + m["cuisse"] + m["hanche_bas"]
	return m


def base(y, vers):
	"""Repère d'un os (colonnes x, y, z) : son axe y suit « y », son axe z s'approche de « vers »."""
	y = y.normalized()
	x = y.cross(vers)
	if x.length < 1e-4:
		x = y.cross(V3((1, 0, 0)))
	x.normalize()
	return (x, y, x.cross(y))


def dir_bras(cote):
	return V3((cote * 0.1, -1.0, 0.0)).normalized()


def repos(m):
	r = [None] * len(NOMS)
	I = (V3((1, 0, 0)), V3((0, 1, 0)), V3((0, 0, 1)))
	by = m["bassin_y"]
	y = by
	r[BASSIN] = (V3((0, y, 0)), I)
	y += m["ventre"]
	r[VENTRE] = (V3((0, y, 0)), I)
	y += m["poitrine"]
	r[POITRINE] = (V3((0, y, 0)), I)
	py = y
	y += m["cou"]
	r[COU] = (V3((0, y, 0)), I)
	y += m["tete"]
	r[TETE] = (V3((0, y, 0)), I)
	for k in range(2):
		cote = -1.0 if k == 0 else 1.0
		ep = m["epaule"]
		epaule = V3((cote * ep.x, py + ep.y, 0))
		d = dir_bras(cote)
		bb = base(d, V3((0, 0, 1)))
		r[BRAS_G + k] = (epaule, bb)
		r[AVANT_G + k] = (epaule + d * m["bras"], bb)
		r[MAIN_G + k] = (epaule + d * (m["bras"] + m["avant"]), bb)
		hanche = V3((cote * m["hanche_x"], by - m["hanche_bas"], 0))
		bj = base(V3((0, -1, 0)), V3((0, 0, -1)))
		r[CUISSE_G + k] = (hanche, bj)
		r[TIBIA_G + k] = (hanche + V3((0, -1, 0)) * m["cuisse"], bj)
		r[PIED_G + k] = (V3((hanche.x, m["cheville"], 0)), I)
	r[BATTE] = (V3((0.5, 0.6, -0.5)), I)
	return r


# --- Le chantier : anneaux, manches, poids ---

def devant(theta):
	"""L'angle d'un sommet d'anneau compté depuis l'avant du personnage (-z), entre -pi et pi.
	Dans un anneau, theta = 0 est à droite (+x), pi / 2 derrière (+z), 3 pi / 2 devant (-z)."""
	return (theta - 1.5 * math.pi + math.pi) % (2 * math.pi) - math.pi


def mix(a, b, t):
	return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sombre(c, k):
	return tuple(x * (1.0 - k) for x in c)


class Corps:
	def __init__(self, graine):
		self.v = []        # positions (jeu)
		self.col = []      # couleurs (sRGB, comme le jeu)
		self.poids = []    # {os: poids}
		self.faces = []    # (indices, région)
		self.rng = random.Random(graine)

	def sommet(self, p, couleur, poids, grain=0.05):
		self.v.append(V3(p))
		f = 1.0 + self.rng.uniform(-grain, grain)
		self.col.append(tuple(min(1.0, x * f) for x in couleur))
		t = sum(poids.values())
		self.poids.append({k: w / t for k, w in poids.items()})
		return len(self.v) - 1

	def anneau(self, centre, ax, az, poids, couleur, region, n=12, carre=1.0, forme=None, frange=None, angles=None):
		"""Un anneau de n sommets autour de « centre » (demi-axes ax et az). « forme(theta, p) » renvoie
		(décalage le long de la normale, couleur ou None) ; theta = 0 du côté de -az... sert au visage,
		aux poches, aux fermetures. « frange » : ourlet déchiré, décalage au hasard le long de ce vecteur."""
		debut = len(self.v)
		axn = ax.normalized()
		azn = az.normalized()
		angles = angles or [2.0 * math.pi * k / n for k in range(n)]
		for a in angles:
			ca, sa = math.cos(a), math.sin(a)
			if carre != 1.0:
				ca = math.copysign(abs(ca) ** carre, ca)
				sa = math.copysign(abs(sa) ** carre, sa)
			p = centre + ax * ca + az * sa
			c = couleur
			if forme is not None:
				dn, cc = forme(a, p)
				nrm = (axn * ca * az.length + azn * sa * ax.length)
				if nrm.length > 1e-9:
					p = p + nrm.normalized() * dn
				if cc is not None:
					c = cc
			if frange is not None:
				p = p + frange * self.rng.uniform(-1.0, 1.0)
			self.sommet(p, c, poids)
		return {"debut": debut, "n": len(angles), "centre": V3(centre), "poids": poids, "couleur": couleur, "region": region}

	def peau(self, anneaux, bout0=False, bout1=False):
		for j in range(len(anneaux) - 1):
			a, b = anneaux[j], anneaux[j + 1]
			n = a["n"]
			milieu = (a["centre"] + b["centre"]) * 0.5
			reg = a["region"] if a["region"] == b["region"] else (a["region"] if j < len(anneaux) // 2 else b["region"])
			for k in range(n):
				k2 = (k + 1) % n
				q = [a["debut"] + k, a["debut"] + k2, b["debut"] + k2, b["debut"] + k]
				self.face(q, milieu, a["region"] if a["region"] == b["region"] else reg)
		if bout0:
			self.bouchon(anneaux[0], anneaux[0]["centre"] - anneaux[1]["centre"])
		if bout1:
			self.bouchon(anneaux[-1], anneaux[-1]["centre"] - anneaux[-2]["centre"])

	def bouchon(self, a, dehors):
		c = self.sommet(a["centre"] + dehors.normalized() * 0.002, a["couleur"], a["poids"], 0.0)
		n = a["n"]
		for k in range(n):
			self.face([c, a["debut"] + k, a["debut"] + (k + 1) % n], a["centre"] - dehors, a["region"])

	def face(self, q, interieur, region):
		"""Une face orientée vers l'extérieur (loin de « interieur »)."""
		p = [self.v[i] for i in q]
		nrm = (p[1] - p[0]).cross(p[2] - p[0])
		if len(p) == 4 and nrm.length < 1e-12:
			nrm = (p[2] - p[0]).cross(p[3] - p[0])
		ctr = sum(p, V3()) / len(p)
		if nrm.dot(ctr - interieur) < 0.0:
			q = list(reversed(q))
		self.faces.append((q, region))

	def manche(self, sections, n=12, pas=2, bout0=False, bout1=False, carre=1.0, forme=None):
		"""Une manche lissée : les sections (centre, ax, az, poids, couleur, région[, frange]) sont
		reliées par des anneaux intermédiaires (Catmull-Rom sur les centres et les demi-axes)."""
		def cr(p0, p1, p2, p3, t):
			t2, t3 = t * t, t * t * t
			return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
		anneaux = []
		N = len(sections)
		for i in range(N - 1):
			s0, s1 = sections[max(0, i - 1)], sections[i]
			s2, s3 = sections[i + 1], sections[min(N - 1, i + 2)]
			etapes = pas if i < N - 1 else 1
			for k in range(etapes):
				t = k / etapes
				c = cr(s0[0], s1[0], s2[0], s3[0], t)
				ax = cr(s0[1], s1[1], s2[1], s3[1], t)
				az = cr(s0[2], s1[2], s2[2], s3[2], t)
				pw = {}
				for o, w in s1[3].items():
					pw[o] = pw.get(o, 0.0) + w * (1 - t)
				for o, w in s2[3].items():
					pw[o] = pw.get(o, 0.0) + w * t
				pw = {o: w for o, w in pw.items() if w > 1e-4}
				col = mix(s1[4], s2[4], t)
				reg = s1[5] if t < 0.5 else s2[5]
				fr = s1[6] if (k == 0 and len(s1) > 6) else None
				anneaux.append(self.anneau(c, ax, az, pw, col, reg, n, carre, forme, fr))
		s = sections[-1]
		anneaux.append(self.anneau(s[0], s[1], s[2], s[3], s[4], s[5], n, carre, forme, s[6] if len(s) > 6 else None))
		self.peau(anneaux, bout0, bout1)
		return anneaux

	def tache(self, centre, rayon, couleur, force, os=None):
		for k, p in enumerate(self.v):
			d = (p - centre).length
			if d < rayon:
				if os is not None and max(self.poids[k], key=self.poids[k].get) != os:
					continue
				t = max(0.0, min(1.0, (rayon - d) / (rayon * 0.65)))
				t = t * t * (3 - 2 * t) * force
				self.col[k] = mix(self.col[k], couleur, t)


# --- Les parties du corps ---

def jambes(cp, m, R, coul, bas_coul, ample, frange, ourlet_region="bas"):
	by = m["bassin_y"]
	c = m["c"]
	X, Z = V3((1, 0, 0)), V3((0, 0, 1))
	# Le fond du pantalon, qui relie les deux jambes, et la ceinture.
	cp.manche([
		(V3((0, by - m["hanche_bas"] - 0.07, 0.005)), X * 0.135 * c, Z * 0.09, {BASSIN: 1}, coul, "bas"),
		(V3((0, by - 0.03, 0.01)), X * 0.172 * c, Z * 0.115 * c, {BASSIN: 1}, coul, "bas"),
		(V3((0, by + 0.07, 0.005)), X * 0.16 * c, Z * 0.108 * c, {BASSIN: 1}, coul, "bas"),
	], n=16, pas=2, bout0=True, bout1=True, carre=0.85)
	for k in range(2):
		cote = -1.0 if k == 0 else 1.0
		h = R[CUISSE_G + k][0]
		genou = h.y - m["cuisse"]
		chev = m["cheville"]
		cu, ti = CUISSE_G + k, TIBIA_G + k
		a = ample * c
		sec = [
			(h.y + 0.06, 0.08, 0.092, {BASSIN: 1}, coul),
			(h.y - 0.03, 0.088, 0.1, {BASSIN: 0.5, cu: 0.5}, coul),
			(h.y - 0.14, 0.082, 0.092, {cu: 1}, coul),
			(genou + 0.12, 0.068, 0.074, {cu: 1}, coul),
			(genou + 0.035, 0.063, 0.07, {cu: 0.72, ti: 0.28}, coul),
			(genou - 0.035, 0.061, 0.068, {cu: 0.28, ti: 0.72}, coul),
			(genou - 0.13, 0.058, 0.066, {ti: 1}, coul),
			(chev + 0.16, 0.051, 0.057, {ti: 1}, mix(coul, bas_coul, 0.5)),
			(chev + 0.045, 0.055, 0.061, {ti: 1}, bas_coul),
		]
		secs = []
		for j, (y, rx, rz, pw, col) in enumerate(sec):
			dx = -cote * 0.012 if y > genou else 0.0
			# Le genou ressort un peu devant ; le mollet derrière.
			dz = -0.006 if abs(y - genou) < 0.04 else (0.008 if genou - 0.2 < y < genou - 0.05 else 0.004)
			fr = V3((0, frange, 0)) if (j == len(sec) - 1 and frange > 0) else None
			s = (V3((h.x + dx, y, dz)), X * rx * a, Z * rz * a, pw, col, "bas")
			secs.append(s + ((fr,) if fr is not None else ()))
		cp.manche(secs, n=12, pas=1, bout0=True)


def chaussure(cp, m, R, k, coul, semelle, nu, region="chaussure"):
	a = R[PIED_G + k][0]
	p = PIED_G + k
	s = m["s"]
	g = 0.86 if nu else 1.0
	X, Y = V3((1, 0, 0)), V3((0, 1, 0))
	# Le pied, de l'arrière (talon, +z) vers la pointe (-z) : (z, hauteur du centre, demi-largeur, demi-hauteur).
	sec = [(0.078, 0.03, 0.028, 0.027), (0.052, 0.046, 0.041, 0.046), (0.0, 0.056, 0.046, 0.056),
		(-0.07, 0.043, 0.05, 0.043), (-0.14, 0.033, 0.052, 0.033), (-0.19, 0.026, 0.043, 0.026), (-0.207, 0.02, 0.026, 0.018)]
	def forme(theta, q):
		# La semelle : le bas de la chaussure, plus sombre (ou la plante du pied nu).
		return (0.0, semelle if (q.y < 0.012 and not nu) else None)
	secs = []
	for (z, yc, rx, ry) in sec:
		secs.append((V3((a.x, yc * s * g, z * s)), X * rx * s * g, Y * ry * s * g, {p: 1}, coul if not nu else coul, region if not nu else "peau"))
	cp.manche(secs, n=12, pas=2, bout0=True, bout1=True, carre=0.62, forme=forme)
	# La tige (ou la cheville nue), à cheval sur le pied et le tibia.
	Z = V3((0, 0, 1))
	cp.manche([
		(V3((a.x, a.y - 0.03, 0.005)), X * 0.043 * g, Z * 0.05 * g, {p: 1}, coul, region if not nu else "peau"),
		(V3((a.x, a.y + 0.03, 0.005)), X * 0.042 * g, Z * 0.046 * g, {p: 0.5, TIBIA_G + k: 0.5}, coul, region if not nu else "peau"),
		(V3((a.x, a.y + 0.1, 0.004)), X * 0.04 * g, Z * 0.044 * g, {TIBIA_G + k: 1}, coul, region if not nu else "peau"),
	], n=12, pas=1)
	if not nu:
		# Les lacets : trois barrettes claires sur le cou-de-pied.
		for i in range(3):
			zz = -0.035 - 0.028 * i
			yy = (0.085 - 0.012 * i) * s
			cp.tache(V3((a.x, yy, zz * s)), 0.014, sombre(coul, -0.8), 0.9, p)


def tronc(cp, m, R, coul, frange, ampleur, forme=None, col_coul=None, region="haut"):
	by = m["bassin_y"]
	vy, py, cy = R[VENTRE][0].y, R[POITRINE][0].y, R[COU][0].y
	c = m["c"] * ampleur
	X, Z = V3((1, 0, 0)), V3((0, 0, 1))
	fonce = sombre(coul, 0.18)
	cc = col_coul or fonce
	sec = [
		(by - 0.115, 0.004, 0.19, 0.138, {BASSIN: 1}, fonce, frange),
		(by + 0.0, 0.004, 0.182, 0.132, {BASSIN: 0.75, VENTRE: 0.25}, coul, 0),
		(vy, 0.002, 0.168, 0.122, {VENTRE: 0.8, BASSIN: 0.2}, coul, 0),
		(vy + 0.08, 0.0, 0.176, 0.126, {VENTRE: 0.5, POITRINE: 0.5}, coul, 0),
		(py + 0.02, -0.004, 0.19, 0.134, {POITRINE: 1}, coul, 0),
		(py + 0.12, 0.0, 0.196, 0.128, {POITRINE: 1}, coul, 0),
		(py + 0.175, 0.006, 0.212, 0.112, {POITRINE: 1}, coul, 0),
		(py + 0.225, 0.008, 0.13, 0.092, {POITRINE: 0.85, COU: 0.15}, coul, 0),
		(cy - 0.02, 0.01, 0.1, 0.088, {POITRINE: 0.6, COU: 0.4}, cc, 0),
		(cy + 0.025, 0.012, 0.066, 0.07, {COU: 1}, cc, 0),
	]
	secs = []
	for (y, z, rx, rz, pw, col, fr) in sec:
		s = (V3((0, y, z)), X * rx * c, Z * rz * c, pw, col, region)
		secs.append(s + ((V3((0, fr, 0)),) if fr else ()))
	return cp.manche(secs, n=16, pas=2, bout1=True, carre=0.85, forme=forme)


def bras(cp, m, R, k, manche_c, avant_c, main_c, ample, arrachee=False, gants=False, poignet=None):
	cote = -1.0 if k == 0 else 1.0
	ep, bb = R[BRAS_G + k]
	d = dir_bras(cote)
	lb, la = m["bras"], m["avant"]
	br, av, ma = BRAS_G + k, AVANT_G + k, MAIN_G + k
	c = m["c"] * ample
	bx, bz = bb[0], bb[2]
	sec = [
		(0.0, 0.028, {POITRINE: 0.75, br: 0.25}, manche_c, "haut"),
		(0.025, 0.047, {POITRINE: 0.55, br: 0.45}, manche_c, "haut"),
		(0.07, 0.054, {br: 0.75, POITRINE: 0.25}, manche_c, "haut"),
		(0.12, 0.053, {br: 1}, manche_c, "haut"),
		(lb - 0.06, 0.05, {br: 1}, manche_c, "haut"),
		(lb - 0.015, 0.048, {br: 0.65, av: 0.35}, manche_c, "haut"),
		(lb + 0.03, 0.047, {br: 0.25, av: 0.75}, avant_c, "peau" if arrachee else "haut"),
		(lb + 0.09, 0.045, {av: 1}, avant_c, "peau" if arrachee else "haut"),
		(lb + la - 0.05, 0.04, {av: 1}, poignet or avant_c, "peau" if arrachee else "haut"),
		(lb + la - 0.03, 0.034, {av: 0.8, ma: 0.2}, poignet or avant_c, "peau" if arrachee else "haut"),
	]
	secs = []
	for i, (t, r, pw, col, reg) in enumerate(sec):
		rr = r * c
		if arrachee and i >= 7:
			rr *= 0.72
		s = (ep + d * t, bx * rr, bz * rr, pw, col, reg)
		if arrachee and i == 6:
			s = s + (d * 0.03,)
		secs.append(s)
	cp.manche(secs, n=10, pas=1, bout0=True)
	main(cp, m, R, k, main_c, "gants" if gants else "peau")


def main(cp, m, R, k, coul, region):
	"""Une main détendue : la paume (dos vers l'extérieur), les quatre doigts serrés un peu fléchis,
	le pouce devant. Paume vers la cuisse."""
	cote = -1.0 if k == 0 else 1.0
	ep, bb = R[BRAS_G + k]
	d = dir_bras(cote)
	bx, bz = bb[0], bb[2]
	ma, av = MAIN_G + k, AVANT_G + k
	p = ep + d * (m["bras"] + m["avant"])
	# bx : l'épaisseur de la main (vers l'extérieur) ; bz : la largeur (vers l'arrière, +z).
	pts = [(-0.035, 0.019, 0.026, {av: 0.6, ma: 0.4}), (-0.005, 0.022, 0.036, {ma: 1}), (0.04, 0.02, 0.043, {ma: 1}),
		(0.078, 0.016, 0.042, {ma: 1})]
	secs = [(p + d * t, bx * e, bz * l, pw, coul, region) for (t, e, l, pw) in pts]
	# Les doigts : ils plient vers la paume (vers -bx, la cuisse) en descendant.
	for (t, e, l, f) in [(0.1, 0.013, 0.039, 0.004), (0.122, 0.011, 0.035, 0.011), (0.14, 0.009, 0.027, 0.02)]:
		secs.append((p + d * t - bx * f, bx * e, bz * l, {ma: 1}, coul, region))
	cp.manche(secs, n=10, pas=1, bout1=True, carre=0.7)
	# Le pouce, côté avant (-z), qui part de la base de la paume.
	b = p + d * 0.0 - bz * 0.03 - bx * 0.004
	cp.manche([
		(b, bx * 0.012, d * 0.012, {ma: 1}, coul, region),
		(b + d * 0.03 - bz * 0.018, bx * 0.011, d * 0.01, {ma: 1}, coul, region),
		(b + d * 0.058 - bz * 0.022 - bx * 0.006, bx * 0.009, d * 0.008, {ma: 1}, coul, region),
	], n=8, pas=1, bout0=True, bout1=True)


def tete(cp, m, R, peau, cheveux, levres, zombie, coupe="court", barbe=False, yeux=(0.28, 0.2, 0.12)):
	"""La tête : un crâne aux volumes du visage (grille fine devant), des globes oculaires,
	de vraies oreilles, les cheveux en épaisseur. Les creux (orbites, sous le nez, coins de la
	bouche) sont surtout assombris par l'ombre calculée (occlusion), pas peints."""
	t = R[TETE][0]
	cy = R[COU][0].y
	s = m["s"]
	X, Z = V3((1, 0, 0)), V3((0, 0, 1))
	# Le cou, avec la pomme d'Adam et les tendons devant.
	cp.manche([
		(V3((0, cy - 0.03, 0.014)), X * 0.06, Z * 0.058, {COU: 1}, peau, "peau"),
		(V3((0, cy + 0.02, 0.012)), X * 0.055, Z * 0.055, {COU: 1}, peau, "peau"),
		(V3((0, t.y + 0.03, 0.014)), X * 0.054, Z * 0.054, {COU: 0.5, TETE: 0.5}, peau, "peau"),
	], n=14, pas=2)
	centre = t + V3((0, 0.075 * s, -0.012))
	H, RX, RZ = 0.12 * s, 0.079 * s, 0.097 * s
	rng = random.Random(hash((coupe, barbe, zombie, peau)) % 10000)
	phase = rng.uniform(0, 6.28)

	def bosse(u, u0, du, v, v0, dv):
		x = ((u - u0) / du) ** 2 + ((v - v0) / dv) ** 2
		return math.exp(-x * 2.0)

	def paire(u, u0, du, v, v0, dv):
		return bosse(u, -u0, du, v, v0, dv) + bosse(u, u0, du, v, v0, dv)

	def menton_x(v):
		a = math.acos(max(-1.0, min(1.0, -v)))
		return 0.8 + 0.2 * min(1.0, a / (math.pi * 0.45))

	def ligne_cheveux(a):
		"""La hauteur (v) où commencent les cheveux, selon l'angle depuis l'avant."""
		aa = abs(a)
		if aa < 0.85:
			ligne = 0.4 - 0.08 * (aa / 0.85) ** 2
		elif aa < 1.2:
			ligne = 0.32 - (aa - 0.85) / 0.35 * 0.3
		elif aa < 1.55:
			ligne = -0.02 - 0.08 * (aa - 1.2) / 0.35                                # les pattes, devant l'oreille
		elif aa < 1.9:
			ligne = 0.14 - 0.25 * (aa - 1.55) / 0.35                                # au-dessus de l'oreille
		else:
			ligne = -0.12 - 0.33 * min(1.0, (aa - 1.9) / 0.6)                       # la nuque
		if coupe == "long":
			ligne -= 0.14 * min(1.0, max(0.0, (aa - 1.1) / 0.6))
			if aa < 0.85:
				ligne += 0.03                                                       # une mèche plus basse devant
		return ligne + 0.012 * math.sin(a * 7.0 + phase) + 0.006 * math.sin(a * 17.0 + phase * 2)

	def relief(a, v):
		"""Décalage (m) le long de la normale et couleur, pour un point du crâne."""
		u = a / 1.2
		dn = 0.0
		col = None
		# Le crâne : l'arrière bombé (occiput), les tempes plates, l'angle de la mâchoire.
		dn += bosse(abs(a), math.pi, 0.9, v, 0.15, 0.45) * 0.008
		dn -= bosse(abs(a), 1.45, 0.35, v, 0.3, 0.3) * 0.004
		dn += bosse(abs(a), 1.15, 0.3, v, -0.55, 0.18) * 0.005
		if abs(a) < 1.35:
			# Le nez : l'arête depuis le front, la pointe, les ailes et les narines.
			arete = bosse(u, 0, 0.09, v, -0.05, 0.3) * 0.010
			pointe = bosse(u, 0, 0.12, v, -0.3, 0.1) * 0.022
			ailes = paire(u, 0.12, 0.07, v, -0.34, 0.07) * 0.009
			narine = paire(u, 0.07, 0.04, v, -0.385, 0.035)
			sous_nez = bosse(u, 0, 0.18, v, -0.43, 0.04) * 0.004
			dn += arete + pointe + ailes - narine * 0.004 - sous_nez
			# Le front, les arcades, les orbites (profondes chez les morts), les paupières.
			dn += bosse(u, 0, 0.5, v, 0.45, 0.25) * 0.005
			dn += paire(u, 0.33, 0.25, v, 0.24, 0.06) * 0.006
			creux = 0.013 if zombie else 0.009
			orbite = paire(u, 0.34, 0.17, v, 0.1, 0.11)
			dn -= orbite * creux
			dn += paire(u, 0.34, 0.13, v, 0.165, 0.035) * creux * 0.55     # la paupière du haut
			dn += paire(u, 0.34, 0.14, v, 0.035, 0.03) * creux * 0.3       # la paupière du bas
			# Les pommettes, les joues (creuses chez les morts), le sillon du nez à la bouche.
			dn += paire(u, 0.62, 0.2, v, -0.1, 0.13) * (0.004 if zombie else 0.006)
			dn -= paire(u, 0.6, 0.22, v, -0.42, 0.14) * (0.007 if zombie else 0.002)
			dn -= paire(u, 0.24, 0.05, v, -0.43, 0.12) * 0.002
			# La bouche : lèvre du haut, lèvre du bas plus pleine, la fente, les coins rentrés.
			l_haut = bosse(u, 0, 0.26, v, -0.5, 0.045) * 0.0033
			l_bas = bosse(u, 0, 0.22, v, -0.6, 0.05) * 0.0042
			fente = bosse(u, 0, 0.27, v, -0.548, 0.018)
			coins = paire(u, 0.28, 0.05, v, -0.55, 0.05) * 0.003
			ouvert = zombie and abs(u) < 0.22 and -0.62 < v < -0.52
			dn += l_haut + l_bas - coins - fente * (0.004 if not ouvert else 0.009)
			# Le menton, la fossette au-dessus.
			dn += bosse(u, 0, 0.28, v, -0.82, 0.13) * 0.010
			dn -= bosse(u, 0, 0.2, v, -0.7, 0.04) * 0.002
			# Couleurs, en fondus (une couleur tranchée fait des escaliers sur la grille).
			if ouvert:
				col = (0.08, 0.02, 0.02) if v < -0.555 else (0.55, 0.5, 0.36)      # la gorge, les dents
			else:
				c = peau
				if not zombie:
					c = mix(c, (0.75, 0.45, 0.4), min(1.0, pointe / 0.022) * 0.2)        # le bout du nez rosé
				c = mix(c, sombre(peau, 0.3) if not zombie else (0.2, 0.19, 0.17), min(1.0, orbite) * (0.35 if not zombie else 0.75))
				lev = min(1.0, l_haut / 0.0027 + l_bas / 0.0034) * (1.0 if abs(u) < 0.3 else 0.0)
				c = mix(c, levres, max(0.0, lev - 0.2) / 0.8 * 0.85)
				c = mix(c, sombre(levres, 0.5), fente * 0.8 * (1.0 if abs(u) < 0.28 else 0.0))
				if not zombie and abs(u) > 0.1:
					sourcil = paire(u, 0.33, 0.24, v, 0.245, 0.032)
					c = mix(c, sombre(cheveux, -0.1), min(1.0, sourcil) * 0.85)
					dn += sourcil * 0.0015
				col = c
		# Sous les cheveux (faits à part, en coque), le crâne prend leur couleur ; rasé, une ombre bleutée.
		ligne = ligne_cheveux(a)
		if v > ligne - 0.06:
			k = min(1.0, (v - ligne + 0.06) / 0.1)
			base = col if col is not None else peau
			col = mix(base, cheveux, k * (0.85 if coupe != "rase" else 0.35))
		if barbe and abs(a) < 1.55:
			# La barbe courte : un fondu qui épargne la bouche, plus dense sous le menton.
			k = min(1.0, max(0.0, (-0.2 - v) / 0.26))
			if abs(u) < 0.32:
				k *= min(1.0, max(0.0, (abs(v + 0.55) - 0.06) / 0.05)) if v > -0.68 else 1.0
			k *= min(1.0, max(0.0, (1.55 - abs(a)) / 0.2))
			base = col if col is not None else peau
			col = mix(base, cheveux, k * 0.75)
			dn += 0.003 * k
		return dn, col

	def forme_de(v):
		def f(theta, p):
			return relief(devant(theta), v)
		return f

	# Plus de sommets devant (le visage) que derrière ; des anneaux serrés du menton au front.
	n = 36
	angles = []
	for k in range(n):
		x = (2 * math.pi * k / n - math.pi) / math.pi           # -1..1, 0 devant
		x = math.copysign(abs(x) ** 1.6, x)
		angles.append(1.5 * math.pi + x * math.pi)
	vs = [-1.0, -0.975, -0.93, -0.87, -0.81]
	v = -0.77
	while v < 0.36:
		vs.append(round(v, 3))
		v += 0.04
	vs += [0.42, 0.5, 0.59, 0.68, 0.77, 0.85, 0.91, 0.955, 0.985, 1.0]
	anneaux = []
	for v in vs:
		r = math.sqrt(max(0.0, 1.0 - v * v))
		if r < 1e-3:
			r = 0.02
		ring = cp.anneau(centre + V3((0, v * H, 0.01 * (1 - r))), X * (RX * r * menton_x(v) + 0.0005), Z * (RZ * r + 0.0005),
			{TETE: 1}, peau, "peau", forme=forme_de(v), angles=angles)
		anneaux.append(ring)
	cp.peau(anneaux, True, True)
	# Les cheveux : une coque posée sur le crâne, dont le bord suit la ligne d'implantation
	# (un bord net, sans escalier), mince au bord, épaisse au sommet.
	if coupe != "rase":
		W = 12
		lignes = []
		for k, theta in enumerate(angles):
			a = devant(theta)
			v0 = ligne_cheveux(a)
			rang = []
			for w in range(W + 1):
				t01 = w / W
				v = v0 + (0.992 - v0) * (1 - (1 - t01) ** 1.6)
				r = math.sqrt(max(0.0, 1.0 - v * v))
				ca, sa = math.cos(theta), math.sin(theta)
				ax = RX * r * menton_x(v) + 0.0005
				az = RZ * r + 0.0005
				pc = centre + V3((0, v * H, 0.01 * (1 - r)))
				p = pc + V3((ax * ca, 0, az * sa))
				dn_peau = relief(a, v)[0]
				epais = (0.010 if coupe == "court" else 0.016)
				bord = min(1.0, t01 * 3.0)
				bord = 0.15 + 0.85 * bord * bord * (3 - 2 * bord)
				if coupe == "long" and abs(a) > 1.4:
					epais += 0.012 * (1 - t01) ** 0.5                                    # le volume qui tombe derrière
				radial = (p - centre).normalized()
				pn = V3((ca * az, 0, sa * ax)).normalized() if r > 0.2 else radial
				d = (pn * r + radial * (1 - r)).normalized()
				ondule = 0.0018 * math.sin(theta * 13.0 + v * 21.0 + phase) + 0.0012 * math.sin(theta * 29.0 - v * 13.0)
				q = p + d * (dn_peau + 0.0015 + epais * bord + ondule)
				rang.append(cp.sommet(q, sombre(cheveux, 0.1 * (1 - t01)), {TETE: 1}, 0.12))
			lignes.append(rang)
		for k in range(len(lignes)):
			k2 = (k + 1) % len(lignes)
			for w in range(W):
				cp.face([lignes[k][w], lignes[k2][w], lignes[k2][w + 1], lignes[k][w + 1]], centre, "cheveux")
		haut = cp.sommet(centre + V3((0, H + 0.016 + (0.006 if coupe == "long" else 0.0), 0.0)), cheveux, {TETE: 1}, 0.0)
		for k in range(len(lignes)):
			cp.face([haut, lignes[k][W], lignes[(k + 1) % len(lignes)][W]], centre, "cheveux")
	# Les yeux : un globe dans chaque orbite, le blanc, l'iris, la pupille (tournés vers l'avant).
	blanc = (0.8, 0.78, 0.72) if not zombie else (0.62, 0.6, 0.48)
	iris = yeux if not zombie else (0.55, 0.55, 0.5)
	for cote in (-1.0, 1.0):
		a = cote * 0.34 * 1.2
		v = 0.1
		r = math.sqrt(1 - v * v)
		theta = 1.5 * math.pi + a
		pt = centre + V3((0, v * H, 0.01 * (1 - r))) + V3((math.cos(theta) * RX * r * menton_x(v), 0, math.sin(theta) * RZ * r))
		ext = V3((math.cos(theta) * 0.3, 0, -1.0)).normalized()
		creux = 0.013 if zombie else 0.009
		rg = 0.0122 * s
		c = pt - ext * (creux - 0.0042 + rg)        # le globe ne dépasse de l'orbite que de quelques millimètres
		ann = []
		for k in range(7):
			ph = math.pi * k / 6
			yy = -math.cos(ph)
			rr = max(math.sin(ph), 0.02)
			def coul_oeil(theta2, p, c=c):
				d = (p - c).normalized()
				face = d.dot(V3((0, 0, -1)))
				if face > 0.93:
					return (0.0, (0.02, 0.02, 0.02) if not zombie else (0.4, 0.4, 0.36))
				if face > 0.8:
					return (0.0, iris)
				return (0.0, blanc)
			ann.append(cp.anneau(c + V3((0, yy * rg, 0)), X * rg * rr, Z * rg * rr, {TETE: 1}, blanc, "lisse", n=10, forme=coul_oeil))
		cp.peau(ann, True, True)
	# Les oreilles : une coquille aplatie de chaque côté, un peu en arrière du milieu.
	for cote in (-1.0, 1.0):
		o = centre + V3((cote * 0.079 * s, 0.0, 0.012))
		cp.manche([
			(o - V3((cote * 0.006, 0.0, 0.0)), V3((0, 0.026, 0)), V3((0, 0, 0.012)), {TETE: 1}, sombre(peau, 0.05), "peau"),
			(o + V3((cote * 0.006, 0.002, 0.004)), V3((0, 0.029, 0)), V3((0, 0, 0.016)), {TETE: 1}, peau, "peau"),
			(o + V3((cote * 0.011, 0.003, 0.008)), V3((0, 0.025, 0)), V3((0, 0, 0.013)), {TETE: 1}, mix(peau, (0.7, 0.4, 0.35), 0.15), "peau"),
			(o + V3((cote * 0.013, 0.003, 0.009)), V3((0, 0.02, 0)), V3((0, 0, 0.009)), {TETE: 1}, sombre(peau, 0.2), "peau"),
		], n=10, pas=1, bout1=True)
	return centre


def _proche(a, b):
	return all(abs(a[i] - b[i]) < 0.12 for i in range(3))


def capuche(cp, m, R, coul):
	t = R[TETE][0]
	s = m["s"]
	cy = t.y + 0.07 * s
	X, Y = V3((1, 0, 0)), V3((0, 1, 0))
	sec = [(-0.128, cy + 0.016, 0.104, 0.134, sombre(coul, 0.25)), (-0.118, cy + 0.014, 0.109, 0.141, coul),
		(-0.06, cy + 0.006, 0.114, 0.148, coul), (0.03, cy + 0.0, 0.114, 0.15, coul), (0.1, cy - 0.016, 0.096, 0.128, coul),
		(0.142, cy - 0.04, 0.05, 0.07, coul)]
	secs = [(V3((0, y, z * s)), X * rx * s, Y * ry * s, {TETE: 0.85, COU: 0.15}, col, "haut") for (z, y, rx, ry, col) in sec]
	cp.manche(secs, n=16, pas=2, bout1=True)
	# Le cordon qui pend devant.
	for cote in (-1.0, 1.0):
		x = cote * 0.05
		b = V3((x, cy - 0.12, -0.115 * s))
		cp.manche([(b + V3((0, 0.08, 0)), V3((0.003, 0, 0)), V3((0, 0, 0.003)), {COU: 0.5, POITRINE: 0.5}, (0.75, 0.74, 0.7), "detail"),
			(b, V3((0.003, 0, 0)), V3((0, 0, 0.003)), {POITRINE: 1}, (0.75, 0.74, 0.7), "detail")], n=5, pas=1, bout1=True)


def bonnet(cp, m, R, coul):
	t = R[TETE][0]
	s = m["s"]
	c = t + V3((0, 0.075 * s, -0.012))
	X, Z = V3((1, 0, 0)), V3((0, 0, 1))
	cp.manche([
		(c + V3((0, 0.035, 0.004)), X * 0.086, Z * 0.104, {TETE: 1}, sombre(coul, 0.15), "haut"),
		(c + V3((0, 0.06, 0.004)), X * 0.086, Z * 0.104, {TETE: 1}, sombre(coul, 0.15), "haut"),
		(c + V3((0, 0.065, 0.004)), X * 0.083, Z * 0.1, {TETE: 1}, coul, "haut"),
		(c + V3((0, 0.1, 0.008)), X * 0.072, Z * 0.088, {TETE: 1}, coul, "haut"),
		(c + V3((0, 0.128, 0.012)), X * 0.04, Z * 0.05, {TETE: 1}, coul, "haut"),
		(c + V3((0, 0.136, 0.012)), X * 0.01, Z * 0.012, {TETE: 1}, coul, "haut"),
	], n=16, pas=2, bout1=True)


def taches_de_sang(cp, R, fort=1.0):
	sang = (0.2, 0.045, 0.04)
	py = R[POITRINE][0].y
	cp.tache(V3((0.07, py + 0.17, -0.12)), 0.1, sang, 0.8 * fort)
	cp.tache(V3((0.02, py + 0.06, -0.14)), 0.075, sang, 0.6 * fort)
	cp.tache(V3((0.1, py - 0.03, -0.13)), 0.06, sang, 0.45 * fort)
	cp.tache(V3((-0.1, py - 0.12, -0.12)), 0.09, (0.14, 0.13, 0.11), 0.6)
	cp.tache(R[MAIN_D][0] + V3((0, -0.05, 0)), 0.1, sang, 0.75 * fort)
	cp.tache(V3((-0.14, R[BASSIN][0].y + 0.05, -0.08)), 0.12, (0.12, 0.11, 0.09), 0.7)


# --- Les tenues ---

def fermeture(coul_fermeture, poches=True, by=1.0):
	"""Le devant d'une veste : la fermeture au milieu, deux poches plaquées en bas."""
	def f(theta, p):
		a = devant(theta)
		if abs(a) < 0.08 and p.y > by - 0.1:
			return (0.002, coul_fermeture)
		if poches and 0.45 < abs(a) < 1.05 and by - 0.03 < p.y < by + 0.12:
			return (0.006, None)
		return (0.0, None)
	return f


def survivant(cp, m, R):
	veste = (0.2, 0.205, 0.155)
	pantalon = (0.125, 0.135, 0.16)
	cuir = (0.085, 0.07, 0.058)
	peau = (0.62, 0.47, 0.38)
	jambes(cp, m, R, pantalon, sombre(pantalon, 0.25), 1.12, 0.0)
	for k in range(2):
		chaussure(cp, m, R, k, cuir, (0.04, 0.035, 0.03), False)
	tronc(cp, m, R, veste, 0.0, 1.0, forme=fermeture((0.08, 0.08, 0.08), True, m["bassin_y"]))
	for k in range(2):
		bras(cp, m, R, k, veste, veste, (0.11, 0.105, 0.1), 1.08, gants=True, poignet=sombre(veste, 0.3))
	tete(cp, m, R, peau, (0.12, 0.09, 0.06), sombre(peau, 0.25), False, "court")
	capuche(cp, m, R, sombre(veste, 0.12))


def civil_pull(cp, m, R):
	pull = (0.45, 0.16, 0.14)
	pantalon = (0.55, 0.48, 0.36)
	peau = (0.66, 0.5, 0.4)
	jambes(cp, m, R, pantalon, sombre(pantalon, 0.1), 1.05, 0.0)
	for k in range(2):
		chaussure(cp, m, R, k, (0.85, 0.85, 0.82), (0.25, 0.25, 0.26), False)
	def cotes(theta, p):
		# Les côtes du pull à la taille : des bandes plus sombres, un peu en relief.
		if p.y < m["bassin_y"] - 0.06:
			return (0.003, sombre(pull, 0.25))
		return (0.0, None)
	tronc(cp, m, R, pull, 0.0, 1.0, forme=cotes, col_coul=sombre(pull, 0.2))
	for k in range(2):
		bras(cp, m, R, k, pull, pull, peau, 1.02, poignet=sombre(pull, 0.25))
	tete(cp, m, R, peau, (0.22, 0.14, 0.08), sombre(peau, 0.2), False, "long")


def civil_veste(cp, m, R):
	veste = (0.12, 0.17, 0.3)
	chemise = (0.85, 0.85, 0.82)
	jean = (0.16, 0.22, 0.36)
	peau = (0.5, 0.36, 0.27)
	jambes(cp, m, R, jean, sombre(jean, 0.15), 1.06, 0.0)
	for k in range(2):
		chaussure(cp, m, R, k, (0.2, 0.12, 0.07), (0.05, 0.04, 0.03), False)
	def ouverte(theta, p):
		# Veste ouverte : la chemise au milieu, les pans de la veste qui ressortent sur les bords.
		a = devant(theta)
		if abs(a) < 0.3 and p.y < R[COU][0].y - 0.04:
			return (-0.004, chemise)
		if abs(a) < 0.5:
			return (0.004, sombre(veste, 0.15))
		return (0.0, None)
	tronc(cp, m, R, veste, 0.0, 1.03, forme=ouverte, col_coul=chemise)
	# Les faces de chemise deviennent la région « dessous ».
	for i, (q, reg) in enumerate(cp.faces):
		if reg == "haut" and sum(1 for x in q if _proche(cp.col[x], chemise)) * 2 >= len(q):
			cp.faces[i] = (q, "dessous")
	for k in range(2):
		bras(cp, m, R, k, veste, veste, peau, 1.05, poignet=chemise)
	tete(cp, m, R, peau, (0.05, 0.045, 0.04), sombre(peau, 0.2), False, "rase", barbe=True)
	bonnet(cp, m, R, (0.55, 0.12, 0.1))


def zombie(cp, m, R):
	peau = (0.45, 0.48, 0.41)
	chemise = (0.37, 0.38, 0.39)
	pantalon = (0.2, 0.185, 0.165)
	cuir = (0.1, 0.085, 0.075)
	jambes(cp, m, R, pantalon, sombre(pantalon, 0.4), 1.0, 0.035)
	chaussure(cp, m, R, 0, sombre(peau, 0.25), None, True)
	chaussure(cp, m, R, 1, cuir, (0.05, 0.04, 0.035), False)
	tronc(cp, m, R, chemise, 0.05, 0.97)   # assez ample pour couvrir la ceinture
	bras(cp, m, R, 0, chemise, sombre(peau, 0.0), sombre(peau, 0.1), 0.95, arrachee=True)
	bras(cp, m, R, 1, chemise, chemise, sombre(peau, 0.3), 0.95)
	tete(cp, m, R, peau, (0.085, 0.078, 0.07), (0.3, 0.2, 0.2), True, "court")
	taches_de_sang(cp, R)


def zombie_sweat(cp, m, R):
	peau = (0.5, 0.5, 0.44)
	sweat = (0.3, 0.33, 0.24)
	jean = (0.14, 0.18, 0.28)
	jambes(cp, m, R, jean, sombre(jean, 0.35), 1.04, 0.04)
	chaussure(cp, m, R, 0, (0.75, 0.74, 0.7), (0.3, 0.3, 0.3), False)
	chaussure(cp, m, R, 1, (0.75, 0.74, 0.7), (0.3, 0.3, 0.3), False)
	tronc(cp, m, R, sweat, 0.045, 1.02, forme=fermeture(sombre(sweat, 0.3), True, m["bassin_y"]))
	bras(cp, m, R, 0, sweat, sweat, sombre(peau, 0.15), 1.0)
	bras(cp, m, R, 1, sweat, sweat, sombre(peau, 0.2), 1.0, arrachee=True)
	tete(cp, m, R, peau, (0.3, 0.22, 0.12), (0.3, 0.2, 0.2), True, "long")
	capuche(cp, m, R, sombre(sweat, 0.1))
	taches_de_sang(cp, R, 1.2)


TENUES = {"survivant": (survivant, False), "civil_pull": (civil_pull, False), "civil_veste": (civil_veste, False),
	"zombie": (zombie, True), "zombie_sweat": (zombie_sweat, True)}


# --- Vers Blender et le fichier ---

def occlusion(me, rayons=48, portee=0.1):
	"""L'ombre des plis et des creux (aisselles, entrejambe, sous la capuche, entre les doigts) :
	la part du ciel que voit chaque sommet, par des rayons lancés sur le maillage lui-même.
	Rangée dans l'alpha de la couleur : le jeu l'utilise comme occlusion ambiante."""
	verts = [v.co.copy() for v in me.vertices]
	bvh = BVHTree.FromPolygons(verts, [list(p.vertices) for p in me.polygons], epsilon=0.0)
	# Directions sur la sphère (spirale de Fibonacci), les mêmes pour tous les sommets.
	dirs = []
	for i in range(rayons * 2):
		z = 1.0 - (i + 0.5) / rayons
		r = math.sqrt(max(0.0, 1.0 - z * z))
		a = i * 2.39996323
		dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
	out = []
	for v in me.vertices:
		n = v.normal
		o = v.co + n * 0.002
		vu, tot = 0.0, 0.0
		for d in dirs:
			c = d.dot(n)
			if c <= 0.05:
				continue
			tot += c
			hit = bvh.ray_cast(o, d, portee)
			if hit[0] is None:
				vu += c
			else:
				vu += c * min(1.0, hit[3] / portee) ** 2 * 0.6
		out.append(max(0.15, min(1.0, (vu / max(tot, 1e-6)) ** 0.8)))
	return out


def fabriquer(nom):
	vide()
	fn, est_zombie = TENUES[nom]
	m = mesures(est_zombie)
	R = repos(m)
	cp = Corps(hash(nom) % 1000)
	fn(cp, m, R)
	# Le maillage, en un seul objet ; une matière par région.
	me = bpy.data.meshes.new(nom)
	bm = bmesh.new()
	vs = [bm.verts.new(_g(p)) for p in cp.v]
	bm.verts.ensure_lookup_table()
	# Une matière par région présente, dans l'ordre de REGIONS (une matière vide coûte un appel de dessin).
	presentes = [r for r in REGIONS if any(reg == r for (_, reg) in cp.faces)]
	mats = {r: i for i, r in enumerate(presentes)}
	faces = []
	for (q, reg) in cp.faces:
		if len(set(q)) < len(q):
			continue
		try:
			f = bm.faces.new([vs[i] for i in q])
		except ValueError:
			continue
		f.material_index = mats[reg]
		faces.append(f)
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new(nom, me)
	bpy.context.scene.collection.objects.link(ob)
	for r in presentes:
		m_ = bpy.data.materials.get(r) or bpy.data.materials.new(r)
		me.materials.append(m_)
	attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
	ombre = occlusion(me)
	for poly in me.polygons:
		for li in poly.loop_indices:
			vi = me.loops[li].vertex_index
			c = _srgb(cp.col[vi])
			attr.data[li].color = (*c, ombre[vi])
	me.color_attributes.active_color = attr
	me.shade_smooth()
	me.set_sharp_from_angle(angle=math.radians(75))
	# Les poids sur les os.
	groupes = [ob.vertex_groups.new(name=n) for n in NOMS]
	for i, pw in enumerate(cp.poids):
		for o, w in sorted(pw.items(), key=lambda x: -x[1])[:4]:
			groupes[o].add([i], w, "REPLACE")
	# Le squelette du jeu.
	ad = bpy.data.armatures.new("squelette")
	arm = bpy.data.objects.new("squelette", ad)
	bpy.context.scene.collection.objects.link(arm)
	bpy.context.view_layer.objects.active = arm
	bpy.ops.object.mode_set(mode="EDIT")
	for k, n in enumerate(NOMS):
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
	chemin = os.path.join(SORTIE, "perso_%s.glb" % nom)
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=chemin, export_format="GLB", use_selection=True, export_yup=True,
		export_apply=False, export_skins=True, export_animations=False, export_vertex_color="ACTIVE",
		export_normals=True, export_texcoords=False, export_materials="EXPORT", export_extras=False)
	print("MODELE perso_%s : %d triangles, %d sommets -> %s" % (nom, tris, len(cp.v), chemin))
	return tris


if __name__ == "__main__":
	noms = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(TENUES)
	for n in noms:
		fabriquer(n)
