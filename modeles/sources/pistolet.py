"""Pistolet semi-automatique : culasse à stries et fenêtre d'éjection, carcasse en polymère,
plaquettes de crosse, pontet, détente, guidon et hausse.
Même place que le dessin : le canon le long de y (bouche en y = 0,2), le dessus vers +z,
la crosse vers -z."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

ACIER_NOIR = (0.14, 0.14, 0.16)
POLYMERE = (0.09, 0.09, 0.1)
BOIS = (0.2, 0.13, 0.08)
NOIR = (0.04, 0.04, 0.045)
METAL = (0.45, 0.45, 0.47)

vide()
# La culasse.
cote([(0.004, -0.016), (0.2, -0.016), (0.2, 0.011), (0.195, 0.017), (0.012, 0.017), (0.004, 0.012)], 0.026, ACIER_NOIR, "metal", 0.0018, 2)
for i in range(7):
	y = 0.014 + 0.0055 * i
	boite((0.0268, 0.0016, 0.0236), (0.0, y, 0.0005), NOIR, "metal")    # les stries, sans toucher le dessus ni le dessous
boite((0.004, 0.036, 0.011), (0.0118, 0.137, 0.0095), NOIR, "mat")
boite((0.003, 0.03, 0.008), (0.0118, 0.137, 0.0085), (0.72, 0.6, 0.3), "metal")    # le canon, laiton, dans la fenêtre
tube((0.0, 0.1995, 0.0), (0.0, 0.2007, 0.0), 0.0048, NOIR, "mat", 12)
boite((0.004, 0.007, 0.005), (0.0, 0.19, 0.0193), NOIR, "metal")    # le guidon, un peu enfoncé dans la culasse
boite((0.017, 0.006, 0.005), (0.0, 0.013, 0.0193), NOIR, "metal")
# La carcasse et la crosse.
cote([(0.03, -0.0155), (0.193, -0.0155), (0.193, -0.028), (0.13, -0.03), (0.07, -0.03), (0.062, -0.027)], 0.022, POLYMERE, "mat", 0.0015, 2)
cote([(0.002, -0.015), (0.064, -0.015), (0.062, -0.03), (0.054, -0.128), (0.01, -0.13), (0.0, -0.115), (0.004, -0.06), (-0.002, -0.02)],
	0.026, POLYMERE, "mat", 0.003, 2)
cote([(0.01, -0.038), (0.054, -0.038), (0.049, -0.115), (0.014, -0.117), (0.008, -0.08)], 0.0305, BOIS, "mat", 0.003, 2)
boite((0.028, 0.05, 0.006), (0.0, 0.032, -0.131), NOIR, "metal", biseau=0.0015)
# Le pontet et la détente.
for a, b in [((0.0, 0.066, -0.028), (0.0, 0.07, -0.055)), ((0.0, 0.07, -0.055), (0.0, 0.118, -0.055)), ((0.0, 0.118, -0.055), (0.0, 0.123, -0.029))]:
	tube(a, b, 0.0034, POLYMERE, "mat", 8)
cote([(0.084, -0.029), (0.092, -0.029), (0.089, -0.05), (0.082, -0.047)], 0.006, METAL, "metal", 0.0008, 1)
usure(0.07, 60.0)
exporter("pistolet")
