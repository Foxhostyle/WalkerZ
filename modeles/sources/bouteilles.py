"""Bouteilles en plastique (« eau » pleine, « bouteille » vide) : fond à pétales, anneaux de prise en main,
épaules, goulot à collerette, bouchon strié. Même place que le dessin : posée, de y = 0 à 0,298, rayon 0,056."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import bpy
import bmesh
from atelier import *

PLASTIQUE = (0.62, 0.8, 0.95)
BLANC = (0.93, 0.93, 0.9)


def bouteille(nom):
	vide()
	# Le flacon, mince et transparent : fond, anneaux de prise en main, épaules, goulot.
	p = [(0.0, 0.034), (0.003, 0.048), (0.01, 0.055), (0.02, 0.056), (0.045, 0.056)]
	for y in (0.05, 0.066):
		p += [(y, 0.0555), (y + 0.004, 0.0535), (y + 0.008, 0.0555)]
	p += [(0.085, 0.056), (0.19, 0.056), (0.205, 0.052), (0.222, 0.04), (0.236, 0.026), (0.246, 0.0195),
		(0.258, 0.0185), (0.259, 0.0235), (0.2625, 0.0235), (0.263, 0.018), (0.294, 0.018)]
	tour(p, PLASTIQUE, "verre", 16, lisse=50)
	if nom == "eau":
		# L'eau, jusqu'aux épaules ; l'étiquette blanche et sa bande bleue tout autour.
		tour([(0.008, 0.043), (0.014, 0.05), (0.048, 0.0505), (0.17, 0.0505)], (0.25, 0.55, 0.9), "lisse", 16)
		tour([(0.09, 0.0575), (0.105, 0.0575)], (0.92, 0.94, 0.98), "mat", 16, ferme=False, lisse=80)
		tour([(0.105, 0.0577), (0.135, 0.0577)], (0.15, 0.35, 0.75), "mat", 16, ferme=False, lisse=80)
		tour([(0.135, 0.0575), (0.15, 0.0575)], (0.92, 0.94, 0.98), "mat", 16, ferme=False, lisse=80)
	else:
		# Vide : il ne reste qu'un lambeau d'étiquette, déchiré de travers.
		tour([(0.1, 0.0575), (0.13, 0.0575)], (0.92, 0.94, 0.98), "mat", 16, ferme=False, lisse=80)
		ob = bpy.context.scene.objects[-1]
		for v in ob.data.vertices:
			if v.co.x < -0.01:
				v.co.z = 0.1 + (v.co.z - 0.1) * 0.3
	# Le bouchon strié (des côtes tout autour), sa bague d'inviolabilité.
	bouchon = (0.2, 0.4, 0.85) if nom == "eau" else BLANC
	stries = []
	for k in range(24):
		a = 2 * math.pi * k / 24
		r = 0.0212 if k % 2 == 0 else 0.0202
		stries.append((r * math.cos(a), r * math.sin(a)))
	plaque(stries, 0.0235, bouchon, "lisse", centre=(0, 0.2855, 0), rot=(math.pi / 2, 0, 0))
	tour([(0.272, 0.0), (0.274, 0.0196), (0.298, 0.0196), (0.298, 0.0)], bouchon, "lisse", 24, lisse=40)
	tour([(0.265, 0.0205), (0.27, 0.0205)], bouchon, "lisse", 16, ferme=True, lisse=40)
	usure(0.04, 40.0)
	exporter(nom)


for n in ("eau", "bouteille"):
	bouteille(n)
