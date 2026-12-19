"""Marteau de charpentier : manche en bois ovale gainé de caoutchouc, tête forgée avec sa table de frappe
d'un côté et son arrache-clou fendu et recourbé de l'autre. Même place que le dessin : debout,
le manche de y = 0 à 0,3, la table vers +x, la panne vers -x."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *
from atelier import _biseau

BOIS = (0.56, 0.4, 0.22)
FER = (0.3, 0.31, 0.33)
ACIER = (0.72, 0.73, 0.76)
GAINE = (0.12, 0.12, 0.13)

vide()
manche = tour([(0.0, 0.0), (0.003, 0.012), (0.01, 0.0145), (0.1, 0.0125), (0.2, 0.0108), (0.27, 0.0102), (0.3, 0.0102), (0.304, 0.0)], BOIS, "mat", 12)
manche.scale = (1.0, 0.72, 1.0)
gaine = tour([(0.0, 0.0), (0.002, 0.0135), (0.012, 0.0155), (0.03, 0.0148), (0.05, 0.0152), (0.07, 0.0144), (0.09, 0.0133), (0.096, 0.0128)], GAINE, "lisse", 12)
gaine.scale = (1.0, 0.75, 1.0)
# L'œil : le bloc qui serre le manche ; le col et la table de frappe, ronde et un peu bombée.
oeil = boite((0.034, 0.038, 0.028), (0.003, 0.292, 0.0), FER, "metal", biseau=0.004)
table = tour([(0.0, 0.0118), (0.016, 0.0132), (0.018, 0.0158), (0.028, 0.016), (0.0295, 0.0148), (0.0305, 0.0)], FER, "metal", 14,
	centre=(0.02, 0.292, 0.0), rot=(0, 0, -1.5708), lisse=40)
# L'acier mis à nu là où il frappe.
colorer(table, lambda v: v.z > 0.0285, ACIER)
# L'arrache-clou : deux dents recourbées vers le bas, une fente entre elles.
dent = [(-0.012, 0.306), (-0.026, 0.304), (-0.038, 0.297), (-0.046, 0.287), (-0.044, 0.284), (-0.034, 0.29), (-0.022, 0.288), (-0.012, 0.28)]
for z in (-0.0072, 0.0072):
	d = plaque(dent, 0.0095, FER, "metal", z=z)
	_biseau(d, 0.0015, 1)
# Le haut du manche dans l'œil, avec son coin.
boite((0.02, 0.003, 0.002), (0.003, 0.3105, 0.0), (0.45, 0.33, 0.17), "mat")
usure(0.1, 30.0)
exporter("marteau")
