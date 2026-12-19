"""Boîte de conserve : bords sertis, nervures du fer-blanc, couvercle à cercles, étiquette rouge et crème.
Même place que le dessin : posée, de y = 0 à 0,13, rayon 0,055."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from atelier import *

ACIER = (0.72, 0.73, 0.76)
ROUGE = (0.72, 0.16, 0.1)
CREME = (0.93, 0.88, 0.7)

vide()
# Le fer-blanc : fond embouti, bord serti, nervures, bord serti, couvercle à cercles.
p = [(0.0015, 0.0), (0.0015, 0.04), (0.003, 0.046), (0.0025, 0.05), (0.0, 0.0525), (0.001, 0.0552), (0.004, 0.0556), (0.006, 0.0538)]
# Les nervures ne se voient qu'au-dessus et au-dessous de l'étiquette.
for y in (0.009, 0.115):
	p += [(y, 0.0538), (y + 0.002, 0.0545), (y + 0.004, 0.0538)]
p += [(0.124, 0.0538), (0.127, 0.0556), (0.13, 0.0552), (0.1305, 0.0525), (0.128, 0.05), (0.1265, 0.046),
	(0.1275, 0.038), (0.1265, 0.026), (0.1275, 0.014), (0.1272, 0.0)]
tour(p, ACIER, "metal", 20, ferme=False, lisse=45)
# Le dessous, fermé.
tour([(0.0015, 0.0), (0.0015, 0.0001)], ACIER, "metal", 20, ferme=True)
# L'étiquette, collée un peu au-dessus du fer (jamais dans le même plan : pas de scintillement) : rouge, une bande crème au milieu.
tour([(0.016, 0.0562), (0.045, 0.0562)], ROUGE, "mat", 20, ferme=False, lisse=80)
tour([(0.045, 0.0563), (0.085, 0.0563)], CREME, "mat", 20, ferme=False, lisse=80)
tour([(0.085, 0.0562), (0.114, 0.0562)], ROUGE, "mat", 20, ferme=False, lisse=80)
usure(0.05, 50.0)
exporter("conserve")
