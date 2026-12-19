"""Fusil de chasse juxtaposé : crosse en noyer et sa plaque de couche, bascule, deux canons et
leur bande, devant en bois, pontet et deux détentes, guidon en laiton.
Même place que le dessin : debout sur la crosse, les canons vers le haut (bouches en y = 1,15),
le dessus vers +z, la détente vers -z."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

NOYER = (0.38, 0.22, 0.11)
BASCULE = (0.4, 0.4, 0.42)
CANON = (0.12, 0.12, 0.14)
NOIR = (0.05, 0.05, 0.06)
LAITON = (0.78, 0.6, 0.22)

vide()
# La crosse : la plaque de couche, la poignée plus fine, le nez qui rejoint la bascule.
cote([(0.012, -0.076), (0.012, 0.029), (0.03, 0.03), (0.27, 0.013), (0.33, 0.011), (0.415, 0.019), (0.415, -0.028),
	(0.36, -0.031), (0.3, -0.043), (0.24, -0.05), (0.03, -0.079)], 0.04, NOYER, "mat", 0.009, 3)
cote([(0.0, -0.077), (0.013, -0.077), (0.013, 0.03), (0.0, 0.03)], 0.041, NOIR, "mat", 0.003, 2)
# La bascule, et la clé d'ouverture dessus.
boite((0.04, 0.125, 0.05), (0.0, 0.475, -0.003), BASCULE, "metal", biseau=0.005, segments=2)
boite((0.012, 0.02, 0.006), (0.0, 0.43, 0.024), BASCULE, "metal", biseau=0.002)
# Les deux canons, la bande entre eux, les bouches.
for x in (-0.0105, 0.0105):
	tube((x, 0.53, 0.012), (x, 1.15, 0.012), 0.0108, CANON, "metal", 12, rayon_b=0.0098)
	tube((x, 1.149, 0.012), (x, 1.1505, 0.012), 0.0078, NOIR, "mat", 10)
boite((0.007, 0.62, 0.005), (0.0, 0.84, 0.0215), CANON, "metal")
tube((0.0, 1.138, 0.024), (0.0, 1.138, 0.029), 0.0025, LAITON, "metal", 8)
# Le devant, sous les canons.
cote([(0.545, -0.006), (0.79, -0.004), (0.8, 0.004), (0.8, 0.009), (0.545, 0.009)], 0.036, NOYER, "mat", 0.006, 2)
# Le pontet et les deux détentes.
for a, b in [((0.0, 0.405, -0.026), (0.0, 0.41, -0.052)), ((0.0, 0.41, -0.052), (0.0, 0.46, -0.052)), ((0.0, 0.46, -0.052), (0.0, 0.468, -0.028))]:
	tube(a, b, 0.0035, BASCULE, "metal", 8)
for y in (0.428, 0.442):
	cote([(y, -0.027), (y + 0.005, -0.027), (y + 0.003, -0.045), (y - 0.002, -0.043)], 0.005, BASCULE, "metal", 0.0008, 1)
usure(0.08, 25.0)
exporter("fusil")
