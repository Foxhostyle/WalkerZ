"""Bouteille d'alcool fort : verre ambré épais, fond lourd, épaules, long goulot, alcool dedans, étiquette
crème à bande sombre, capsule noire. Même place que le dessin : posée, de y = 0 à 0,3, rayon 0,045."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

VERRE = (0.62, 0.4, 0.12)
CREME = (0.9, 0.86, 0.7)
SOMBRE = (0.12, 0.1, 0.1)

vide()
tour([(0.0, 0.036), (0.002, 0.041), (0.007, 0.043), (0.16, 0.043), (0.172, 0.041), (0.185, 0.034), (0.198, 0.022),
	(0.21, 0.016), (0.25, 0.0145), (0.262, 0.0145), (0.264, 0.0165), (0.268, 0.0165), (0.269, 0.0135)], VERRE, "verre", 18, lisse=50)
# L'alcool, aux deux tiers ; le fond épais du verre en dessous.
tour([(0.012, 0.034), (0.016, 0.039), (0.13, 0.039)], (0.7, 0.45, 0.1), "lisse", 18)
tour([(0.05, 0.0445), (0.075, 0.0445)], CREME, "mat", 18, ferme=False, lisse=80)
tour([(0.075, 0.045), (0.105, 0.045)], SOMBRE, "mat", 18, ferme=False, lisse=80)
tour([(0.105, 0.0445), (0.13, 0.0445)], CREME, "mat", 18, ferme=False, lisse=80)
# Le collier d'étiquette au goulot, la capsule.
tour([(0.225, 0.0158), (0.24, 0.0155)], CREME, "mat", 14, ferme=False, lisse=80)
tour([(0.258, 0.0), (0.258, 0.0172), (0.299, 0.0172), (0.3, 0.016), (0.3, 0.0)], SOMBRE, "lisse", 14, lisse=40)
usure(0.05, 40.0)
exporter("alcool")
