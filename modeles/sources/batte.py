"""Batte de baseball en frêne : pommeau, manche fin gainé de ruban, fût qui s'évase, bout arrondi.
La batte cloutée est la même, traversée de clous. Même place que le dessin : debout, de y = 0 à 0,85."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import bpy
import bmesh
from atelier import *

BOIS = (0.72, 0.55, 0.32)
RUBAN = (0.14, 0.14, 0.15)
ACIER = (0.72, 0.73, 0.76)


def batte(nom):
	vide()
	tour([(0.0, 0.0), (0.002, 0.016), (0.006, 0.022), (0.012, 0.024), (0.018, 0.021), (0.026, 0.0158), (0.1, 0.0155),
		(0.3, 0.017), (0.42, 0.022), (0.52, 0.028), (0.62, 0.0335), (0.74, 0.036), (0.81, 0.036), (0.835, 0.033),
		(0.846, 0.025), (0.85, 0.012), (0.8505, 0.0)], BOIS, "mat", 12, lisse=60)
	# Le ruban enroulé, ses spires en léger relief.
	p = []
	for k in range(9):
		y = 0.03 + 0.024 * k
		r = 0.0155 + (0.017 - 0.0155) * max(0.0, (y - 0.1) / 0.2) + 0.0011
		p += [(y, r), (y + 0.012, r + 0.0005)]
	tour(p, RUBAN, "mat", 12, lisse=60)
	if nom == "batte_cloutee":
		# Des clous plantés à travers le fût, la pointe qui ressort de l'autre côté.
		for i in range(7):
			y = 0.6 + 0.032 * i
			a = i * 1.9
			d = (math.cos(a), 0.0, math.sin(a))
			fil([(-d[0] * 0.05, y, -d[2] * 0.05), (d[0] * 0.058, y + 0.01, d[2] * 0.058)], 0.0028, ACIER, "metal", 6)
			tour([(0.0, 0.0055), (0.0015, 0.0055)], ACIER, "metal", 8, centre=(-d[0] * 0.05, y, -d[2] * 0.05),
				rot=(0, -a, 1.5708))
	usure(0.1, 18.0)
	exporter(nom)


for n in ("batte", "batte_cloutee"):
	batte(n)
