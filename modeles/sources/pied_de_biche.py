"""Pied-de-biche : barre d'acier hexagonale laquée bleue, col de cygne recourbé terminé par une griffe
fendue, l'autre bout aplati en biseau et coudé. Même place que le dessin : debout, de y = 0 à 0,62,
la crosse recourbée vers -x."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import bpy
import bmesh
from atelier import *
from atelier import _biseau

BLEU = (0.16, 0.2, 0.42)
ACIER = (0.72, 0.73, 0.76)

vide()
# La barre et le col de cygne : une ligne droite, puis un arc qui revient vers le bas.
pts = [(0.0, 0.055, 0.0), (0.0, 0.08, 0.0), (0.0, 0.092, 0.0), (0.0, 0.3, 0.0), (0.0, 0.52, 0.0)]
for k in range(1, 15):
	a = math.radians(190.0 * k / 14)
	pts.append((-0.031 + 0.031 * math.cos(a), 0.52 + 0.088 * math.sin(a), 0.0))
barre = ruban(pts, 0.021, 0.021, BLEU, "lisse", segments=6, lisse=40)
# La griffe : deux dents aplaties, écartées pour prendre un clou ; l'acier y est à nu.
for z in (-0.0062, 0.0062):
	g = plaque([(-0.054, 0.53), (-0.066, 0.53), (-0.07, 0.505), (-0.066, 0.49), (-0.06, 0.492)], 0.0085, ACIER, "metal", z=z)
	_biseau(g, 0.0012, 1)
# L'autre bout : aplati, coudé, affûté en biseau.
b = plaque([(-0.0085, 0.075), (0.0085, 0.075), (0.0115, 0.02), (0.0135, 0.0), (0.006, 0.0), (-0.004, 0.02)], 0.024, ACIER, "metal")
amincir(b, 1, 0.04, -0.044, 2, 0.25)
_biseau(b, 0.0015, 1)
# La laque partie aux bouts, à force de servir.
colorer(barre, lambda v: v.z < 0.085 or v.x < -0.05, ACIER)
usure(0.12, 30.0)
exporter("pied_de_biche")
