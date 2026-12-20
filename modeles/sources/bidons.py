"""Bidons de cinq litres (« essence » plein, « bidon » vide) et jerricans de vingt litres (« jerrican »,
« jerrican_eau ») en plastique moulé. Même place que les dessins : posés, le bec verseur vers +x.
Bidon : 0,2 × 0,3 × 0,12 ; jerrican : 0,3 × 0,42 × 0,18."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import bpy
import bmesh
from atelier import *
from atelier import _biseau

NOIR = (0.07, 0.07, 0.08)
BLANC = (0.93, 0.93, 0.9)
JAUNE = (0.88, 0.72, 0.15)


def bec(x, y, inclinaison, rayon, longueur, couleur, bouchon):
	"""Le bec verseur, penché vers +x, et son bouchon vissé."""
	rot = (0, 0, -inclinaison)
	tour([(-0.012, rayon), (longueur, rayon * 0.92)], couleur, "lisse", 12, centre=(x, y, 0), rot=rot)
	tour([(longueur, rayon * 1.18), (longueur + 0.024, rayon * 1.18), (longueur + 0.025, 0.0)], bouchon, "lisse", 12,
		centre=(x, y, 0), rot=rot, lisse=35)


def croix(cx, cy, a, b, w):
	"""Le X embouti des flancs d'un jerrican : un seul contour (pas de faces superposées au croisement)."""
	l = math.hypot(a, b)
	n1 = (-b / l, a / l)
	n2 = (b / l, a / l)
	pts = []
	for (ex, ey), n in (((a, b), n1), ((-a, -b), n1), ((-a, b), n2), ((a, -b), n2)):
		for s in (-1, 1):
			pts.append((ex + s * w * n[0], ey + s * w * n[1]))
	for s in (-1, 1):
		for t in (-1, 1):
			# p·n1 = s·w et p·n2 = t·w
			det = n1[0] * n2[1] - n1[1] * n2[0]
			px = (s * w * n2[1] - t * w * n1[1]) / det
			py = (n1[0] * t * w - n2[0] * s * w) / det
			pts.append((px, py))
	pts.sort(key=lambda p: math.atan2(p[1], p[0]))
	return [(cx + p[0], cy + p[1]) for p in pts]


def bidon(nom, k):
	vide()
	corps = boite((0.2, 0.24, 0.12), (0.0, 0.12, 0.0), k, "lisse", biseau=0.018, segments=3)
	# La poignée moulée d'une pièce avec le corps.
	anse = [(-0.075, 0.232), (-0.075, 0.282), (-0.066, 0.297), (0.03, 0.297), (0.04, 0.282), (0.04, 0.232),
		(0.018, 0.232), (0.018, 0.27), (0.012, 0.276), (-0.047, 0.276), (-0.053, 0.27), (-0.053, 0.232)]
	_biseau(plaque(anse, 0.034, k, "lisse"), 0.003, 1)
	bec(0.072, 0.225, 0.5, 0.02, 0.022, k, NOIR)
	# L'évent, au coin opposé.
	tour([(0.235, 0.008), (0.246, 0.008), (0.247, 0.0)], NOIR, "lisse", 8, centre=(-0.088, 0.0, 0.0))
	# L'étiquette jaune « inflammable » de chaque côté, passée sur le bidon vide.
	etiquette = JAUNE if nom == "essence" else (0.7, 0.62, 0.38)
	for z in (-0.0605, 0.0605):
		plaque([(-0.06, 0.05), (0.06, 0.05), (0.06, 0.17), (-0.06, 0.17)], 0.004, etiquette, "mat", z=z)
		s = 1 if z > 0 else -1
		plaque([(0.0, 0.08), (0.03, 0.11), (0.0, 0.14), (-0.03, 0.11)], 0.0008, NOIR, "mat", z=z + s * 0.0024)
	usure(0.08, 25.0)
	exporter(nom)


def jerrican(nom, k):
	vide()
	boite((0.3, 0.353, 0.18), (0.0, 0.1765, 0.0), k, "lisse", biseau=0.025, segments=3)
	# Le cordon de soudure tout autour, entre les deux coquilles.
	boite((0.303, 0.349, 0.008), (0.0, 0.1765, 0.0), k.__class__(c * 0.82 for c in k), "lisse", biseau=0.024, segments=3)
	# Les trois poignées côte à côte.
	for x in (-0.085, -0.025, 0.035):
		fil(courbe([(x, 0.34, -0.068), (x, 0.385, -0.064), (x, 0.4025, -0.04), (x, 0.4025, 0.04), (x, 0.385, 0.064), (x, 0.34, 0.068)], 3),
			0.0145, k, "lisse", 8)
	bec(0.1, 0.338, 0.5, 0.026, 0.034, k, BLANC if nom == "jerrican_eau" else NOIR)
	for z in (-0.0905, 0.0905):
		plaque(croix(0.0, 0.14, 0.115, 0.095, 0.014), 0.005, k.__class__(c * 0.9 for c in k), "lisse", z=z)
		if nom == "jerrican_eau":
			# « Eau potable » : une bande blanche au-dessus du X.
			plaque([(-0.1, 0.268), (0.1, 0.268), (0.1, 0.318), (-0.1, 0.318)], 0.004, BLANC, "mat", z=z)
	usure(0.08, 20.0)
	exporter(nom)


bidon("essence", (0.75, 0.15, 0.1))
bidon("bidon", (0.6, 0.2, 0.15))
jerrican("jerrican", (0.25, 0.4, 0.7))
jerrican("jerrican_eau", (0.25, 0.45, 0.85))
